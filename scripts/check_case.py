#!/usr/bin/env python3
"""Validate one decision case directory against the case contract.

Usage:
    python3 scripts/check_case.py --case cases/<case-id>
    python3 scripts/check_case.py --case <dir> --lean      # require + build the Lean project
    python3 scripts/check_case.py --case <dir> --no-lean   # skip `lake build`

Exit codes: 0 = PASS, 1 = FAIL, 2 = bad invocation / missing tooling
(`--lean` without `lake` on PATH exits 2 with an elan install hint).

Two contracts are auto-detected from meta.json:
  * light case (`"light": true`): the 2-file contract (meta.json + decision.md;
    no lanes/, no 14-section certificate, no Lean project). decision.md must
    carry the six fixed `##` headings, an O0 baseline option, a decision
    matrix table and the three dimensions claim_status / decision / deficit.
  * full case (light absent/false): the 18 contracted files (22 when the Lean
    project is present/required).

In both modes the check never rewrites the case. Additional checks:
  * meta.json against assets/schemas/meta.schema.json (stdlib-only subset),
  * enum values / option cards / artifacts consistency,
  * no unreplaced {{...}} placeholders; unfilled <...> placeholders are rejected
    when decision is go/go-with-controls and allowed as scaffolding when it is
    defer/unknown,
  * content is non-empty (full files carry substantive bodies, not headers only),
  * proof-certificate.md has sections 1..14 and a conclusion card placed before
    the first `## 1` section (a numbered `# 1.` heading is rejected),
  * decision.md states the three dimensions separately,
  * meta <-> certificate consistency and the claim_status / decision_grade
    semantics (proved needs a Lean proof, S needs measured 100% coverage and
    implementation-level verification, refuted needs C + no-go/defer,
    no model cannot be graded A/S),
  * adaptive claim ledger semantics (required for ungraded go/go-with-controls:
    claim ids, control_class, assurance_state, valid_until, bypass_cost,
    denominator, fingerprint-as-auth rejection, response p90 and acceptance
    bounds, decision card conclusion-state line),
  * light case semantics (Type2, lean_proof=null, claim_status not proved,
    decision_grade not S),
  * the Lean project builds when lean/ exists (skipped with a warning if lake
    is absent; `--lean` without lake is an environment error, exit 2).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import unicodedata
from datetime import date
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

# Lean toolchain resolution lives in a sibling script so check_case.py,
# gen_axiom_audit.py and check.sh all agree on which binary to use (the elan
# shim can hang; see lean_env.py). Running `python3 /abs/path/scripts/check_case.py`
# puts this directory on sys.path, so the import works from any cwd.
try:
    from lean_env import LeanEnvError, resolve_lean_env
except ImportError:  # pragma: no cover - only when the checkout is incomplete
    LeanEnvError = RuntimeError  # type: ignore[assignment,misc]

    def resolve_lean_env(*_args, **_kwargs):  # type: ignore[misc]
        raise LeanEnvError("scripts/lean_env.py is missing from this checkout")
from first_look import first_look_failures
SCHEMA_PATH = REPO_ROOT / "assets" / "schemas" / "meta.schema.json"

CASE_REQUIRED_FILES = [
    "meta.json",
    "decision-brief.md",
    "threat-model.md",
    "assumptions.md",
    "decision-matrix.md",
    "tradeoff.md",
    "adr.md",
    "lanes/logic.md",
    "lanes/attack.md",
    "lanes/evidence.md",
    "lanes/ops.md",
    "lanes/governance.md",
    "options/O0-status-quo/option-card.md",
    "options/O1-minimal/option-card.md",
    "options/O2-target/option-card.md",
    "proof-certificate.md",
    "review.md",
    "decision.md",
]

LEAN_REQUIRED_FILES = [
    "lean/lakefile.toml",
    "lean/lean-toolchain",
    "lean/Contract.lean",
    "lean/Proof.lean",
]

# Light mode (meta.light=true) is the independent 2-file Type2 contract.
LIGHT_REQUIRED_FILES = [
    "meta.json",
    "decision.md",
]

# Fixed second-level headings of a light decision.md. Order is not enforced
# (the record may be reordered), but every heading must be present verbatim.
LIGHT_REQUIRED_HEADINGS = [
    "## 1 决策问题与范围",
    "## 2 选项",
    "## 3 五线要点",
    "## 4 决策矩阵",
    "## 5 结论",
    "## 6 复审触发",
]

# Placeholders that must not survive into a generated light case. The light
# templates are complete records; only the full templates keep <...> blanks.
LIGHT_PLACEHOLDER_RE = re.compile(
    r"<\s*(?:TODO|TBD|FIXME|FILL|fill[_ -]?me|case[_ -]?id|title|owner|date|"
    r"proved|conditional|refuted|unknown|decision|decision_grade|claim_status|"
    r"status|value|待填|待定|补全)[^<>\n]{0,64}>",
    re.IGNORECASE,
)

LIGHT_ALLOWED_CLAIM_STATUS = {"conditional", "unknown"}

# Decision pages must not smuggle an empirical result in as a proof. A line that
# explicitly negates the phrase (e.g. "不得写‘已解决’") is allowed: the check is
# about claims, not about quoting the ban.
BANNED_DECISION_PHRASES = (
    "不可伪造", "绝对安全", "零风险", "已证明安全", "已解决", "unforgeable",
    "无法伪造", "不可攻破", "不可绕过", "已闭环", "无风险", "彻底解决",
    "100% 覆盖", "零信任已实现", "绝对隔离",
)
NEGATION_MARKERS = ("不得", "禁止", "不要", "避免", "严禁")
ADAPTIVE_CONTROL_CLASSES = {"formal", "empirical", "hybrid"}
ADAPTIVE_ASSURANCE_STATES = {
    "asserted", "evidenced", "independently_verified", "certified",
}
ADAPTIVE_THREAT_SCENARIOS = {
    "browser-malicious-site", "office-malware-download", "agent-supply-chain",
    "agent-context-poisoning", "server-rce", "desktop-token-theft",
    "internal-lateral", "mcp-delegation", "browser-agent-session",
    "nonhuman-identity-oidc", "coding-agent-merge", "agent-memory-boundary",
    "other",
}


def _banned_decision_hits(text: str) -> list[str]:
    hits: list[str] = []
    text = unicodedata.normalize("NFKC", text)
    text = re.sub(r"[\u200b-\u200f\u2060\ufeff]", "", text)
    for line in text.splitlines():
        lowered = line.lower()
        for phrase in BANNED_DECISION_PHRASES:
            start = 0
            while True:
                index = lowered.find(phrase.lower(), start)
                if index < 0:
                    break
                prefix = lowered[max(0, index - 12):index]
                if not any(marker in prefix for marker in NEGATION_MARKERS):
                    hits.append(phrase)
                start = index + len(phrase)
    return sorted(set(hits))


def _has_positive_phrase(text: str, phrases: tuple[str, ...], window: int = 10) -> bool:
    """True when a phrase appears without a nearby negation."""
    text = text.lower()
    for phrase in phrases:
        start = 0
        while True:
            index = text.find(phrase.lower(), start)
            if index < 0:
                break
            prefix = text[max(0, index - window):index]
            if not any(marker in prefix for marker in
                       ("不", "非", "未", "勿", "别", "没有", "无", "not ", "no ")):
                return True
            start = index + len(phrase)
    return False


def _check_adaptive(meta: dict, decision_text: str, record) -> None:
    adaptive = meta.get("adaptive")
    decision = meta.get("decision")
    if not isinstance(adaptive, dict):
        if decision in {"go", "go-with-controls"} and meta.get("decision_grade") is None:
            record(False,
                   "adaptive: ungraded go/go-with-controls requires an adaptive claim ledger")
        return
    required = bool(adaptive.get("required")) or decision in {"go", "go-with-controls"}
    claims = adaptive.get("claims") or []
    if required:
        record(bool(claims), "adaptive.required: claim ledger is non-empty")
        scenarios = adaptive.get("threat_scenarios") or []
        record(
            bool(scenarios) and all(item in ADAPTIVE_THREAT_SCENARIOS for item in scenarios),
            "adaptive.required: threat_scenarios is non-empty and from the fixed vocabulary",
        )
    claim_ids = [str(claim.get("id")) for claim in claims if isinstance(claim, dict)]
    record(len(claim_ids) == len(set(claim_ids)),
           "adaptive: claim ids are unique")
    for claim in claims:
        if not isinstance(claim, dict):
            record(False, "adaptive claim is an object")
            continue
        cid = str(claim.get("id") or "?")
        record(claim.get("control_class") in ADAPTIVE_CONTROL_CLASSES,
               f"adaptive claim {cid}: control_class in formal/empirical/hybrid")
        record(claim.get("assurance_state") in ADAPTIVE_ASSURANCE_STATES,
               f"adaptive claim {cid}: assurance_state is one of the four states")
        record(bool(claim.get("valid_until")),
               f"adaptive claim {cid}: valid_until is set (assurance expires)")
        valid_until = claim.get("valid_until")
        if isinstance(valid_until, str):
            try:
                days = (date.fromisoformat(valid_until) - date.today()).days
                record(0 < days <= 1826,
                       f"adaptive claim {cid}: valid_until {valid_until} is future and <= 5 years")
            except ValueError:
                record(False, f"adaptive claim {cid}: valid_until {valid_until!r} is an ISO date")
        else:
            record(False, f"adaptive claim {cid}: valid_until is an ISO date string")
        bypass = claim.get("bypass_cost") or {}
        record(
            all(isinstance(bypass.get(key), str) and bypass.get(key).strip()
                for key in ("floor", "slope", "half_life")),
            f"adaptive claim {cid}: bypass_cost has floor/slope/half_life",
        )
        floor_text = str(bypass.get("floor") or "")
        floor_nums = re.findall(r"\d+(?:\.\d+)?", floor_text)
        record(bool(floor_nums) and float(floor_nums[0]) > 0
               and not any(word in floor_text for word in ("未测", "未知", "unknown", "x", "高", "低")),
               f"adaptive claim {cid}: bypass_cost.floor is a positive amount (not x/高/低/未测)")
        if claim.get("control_class") == "empirical":
            denominator = claim.get("denominator") or {}
            n = denominator.get("n")
            k = denominator.get("k")
            record(
                isinstance(n, int) and isinstance(k, int) and 0 <= k <= n and n >= 5,
                f"adaptive claim {cid}: empirical claim has denominator 0 <= k <= n, n >= 5",
            )
            if k == 0:
                claim_text = str(claim.get("evidence") or "") + str(claim.get("statement") or "")
                record(not re.search(r"\d+(?:\.\d+)?\s*%", claim_text),
                       f"adaptive claim {cid}: k=0 does not report a detection rate")
            record(bool(re.fullmatch(r"[0-9a-f]{64}", str(denominator.get("scope_hash") or ""))),
                   f"adaptive claim {cid}: denominator names a 64-hex scope_hash")
        auth = claim.get("auth_factor")
        if auth in {"yes", "step-up"}:
            record(bool(str(claim.get("statement") or "").strip()),
                   f"adaptive claim {cid}: auth factor names the factor in statement")
        if auth == "yes":
            record(claim.get("control_class") in {"formal", "hybrid"},
                   f"adaptive claim {cid}: auth factor is proof/hybrid, not an empirical signal")
        raw = json.dumps(claim, ensure_ascii=False).lower()
        mentions_fingerprint = any(
            word in raw for word in
            ("fingerprint", "device_id", "device id", "设备 id", "设备id", "指纹",
             "touchid", "faceid", "biometric")
        )
        if mentions_fingerprint and not any(
                word in raw for word in ("not used", "未使用", "不作为", "not an auth", "not a factor")):
            record(auth != "yes",
                   f"adaptive claim {cid}: fingerprint/device ID is not used as an auth factor")
            record(not _has_positive_phrase(raw, ("作为认证", "当认证", "认证因子", "as auth", "as a factor")),
                   f"adaptive claim {cid}: claim does not assert fingerprint as an auth factor")
        if claim.get("control_class") == "formal":
            record(meta.get("lean_proof") is True and bool(str(claim.get("theorem") or "").strip()),
                   f"adaptive claim {cid}: formal claim is backed by lean_proof and names theorem")
            record(
                all(isinstance(bypass.get(key), str) and bypass.get(key).strip()
                    for key in ("assumption_failure_cost", "maintenance_cost")),
                f"adaptive claim {cid}: formal claim prices assumption failure and maintenance",
            )
        if claim.get("assurance_state") in {"evidenced", "independently_verified", "certified"}:
            record(bool(str(claim.get("evidence") or "").strip()),
                   f"adaptive claim {cid}: {claim.get('assurance_state')} claim has evidence")
        if claim.get("assurance_state") == "independently_verified":
            record(str(claim.get("verified_by") or "").strip().lower()
                   != str(meta.get("owner") or "").strip().lower(),
                   f"adaptive claim {cid}: independently_verified is not self-signed")
        if claim.get("assurance_state") == "certified":
            record(claim.get("control_class") in {"empirical", "hybrid"},
                   f"adaptive claim {cid}: certified applies to empirical/hybrid third-party attestation")
            record(bool(claim.get("certificate_id")),
                   f"adaptive claim {cid}: certified claim names a certificate_id")
        if claim.get("assurance_state") in {"independently_verified", "certified"}:
            record(bool(str(claim.get("verified_by") or "").strip()),
                   f"adaptive claim {cid}: independent/certified claim names verified_by")
    if claims and meta.get("decision") == "go":
        record(all(claim.get("assurance_state") != "asserted" for claim in claims),
               "adaptive: decision=go requires every claim beyond 'asserted'")
    if required:
        response = adaptive.get("response") or {}
        acceptance = adaptive.get("acceptance") or {}
        if meta.get("decision") == "go":
            record(
                all(isinstance(response.get(key), str) and response.get(key).strip()
                    for key in ("mttd_p90", "mttc_p90", "rollback_p90", "kill_switch_tested_at")),
                "adaptive.response: decision=go requires mttd/mttc/rollback p90 + tested kill switch",
            )
        record(
            all(isinstance(acceptance.get(key), str) and acceptance.get(key).strip()
                for key in ("owner", "limit", "expiry", "compensating")),
            "adaptive.acceptance: owner/limit/expiry/compensating are set",
        )
        expiry = acceptance.get("expiry")
        if isinstance(expiry, str):
            try:
                days = (date.fromisoformat(expiry) - date.today()).days
                record(0 < days <= 366,
                       f"adaptive.acceptance: expiry {expiry} is within 12 months")
            except ValueError:
                record(False, f"adaptive.acceptance: expiry {expiry!r} is an ISO date")
        else:
            record(False, "adaptive.acceptance: expiry is an ISO date")
        visible = re.sub(r"<!--.*?-->", "", decision_text, flags=re.S)
        if meta.get("light"):
            record(all(marker in visible for marker in ("结论状态", "有效至", "未覆盖")),
                   "adaptive.required: light decision card states 结论状态 / 有效至 / 未覆盖")
        else:
            head = "\n".join(visible.splitlines()[:20])
            status = re.search(r"结论状态\*{0,2}\s*[:：=]\s*(有证据|独立验证|认证)", head)
            valid = re.search(r"有效至\*{0,2}\s*[:：=]?\s*`?(\d{4}-\d{2}-\d{2})`?", head)
            uncovered = re.search(r"未覆盖\*{0,2}\s*[:：=]?\s*(\d+)\s*/\s*(\d+)", visible)
            ok_date = False
            if valid:
                try:
                    ok_date = date.fromisoformat(valid.group(1)) >= date.today()
                except ValueError:
                    ok_date = False
            record(bool(status) and ok_date and bool(uncovered)
                   and int(uncovered.group(1)) <= int(uncovered.group(2)),
                   "adaptive.required: decision page has 结论状态/有效至(date)/未覆盖 k<=N in its top block")

# Substantive-content floors (characters left after dropping heading lines and
# all whitespace). These reject header-only shells that pass the file-presence
# check while saying nothing.
CONTENT_MIN_DEFAULT = 120
CONTENT_MIN_BY_FILE = {
    "proof-certificate.md": 800,
}
CONTENT_MIN_LANES = 200
CONTENT_MIN_OPTION_CARD = 150
CONTENT_MIN_LIGHT_DECISION = 400

# Tolerant section matcher: index -> keyword that may appear in a heading instead
# of the canonical number (SPEC F allows rewording the title, not dropping it).
CERT_SECTIONS = {
    1: "主张",
    2: "前置条件",
    3: "设计图",
    4: "目标映射",
    5: "现行条件",
    6: "模型与边界",
    7: "假设账本",
    8: "证明义务",
    9: "覆盖性论证",
    10: "反例",
    11: "证据",
    12: "残余风险",
    13: "结论",
    14: "复审条件",
}

SKIP_DIRS = {".lake", ".git", "__pycache__", "node_modules"}
TEXT_SUFFIXES = {
    ".md",
    ".json",
    ".toml",
    ".lean",
    ".yml",
    ".yaml",
    ".txt",
    ".sh",
    ".py",
    ".html",
}


# --------------------------------------------------------------------------- #
# Minimal JSON Schema (draft-07 subset) validator
# --------------------------------------------------------------------------- #

def _type_ok(instance: object, js_type: str) -> bool:
    if js_type == "object":
        return isinstance(instance, dict)
    if js_type == "array":
        return isinstance(instance, list)
    if js_type == "string":
        return isinstance(instance, str)
    if js_type == "integer":
        return isinstance(instance, int) and not isinstance(instance, bool)
    if js_type == "number":
        return isinstance(instance, (int, float)) and not isinstance(instance, bool)
    if js_type == "boolean":
        return isinstance(instance, bool)
    if js_type == "null":
        return instance is None
    return True


def validate_instance(instance: object, schema: dict, path: str = "$") -> list[str]:
    """Return a list of human-readable schema violations (empty == valid)."""
    errors: list[str] = []
    if not isinstance(schema, dict):
        return errors

    # draft-07 combinators used by meta.schema.json to switch the file-count
    # contract for light cases (allOf + if/then/else).
    if "allOf" in schema:
        for subschema in schema["allOf"]:
            errors.extend(validate_instance(instance, subschema, path))
    if "if" in schema:
        condition_errors = validate_instance(instance, schema["if"], path)
        branch = "then" if not condition_errors else "else"
        if isinstance(schema.get(branch), dict):
            errors.extend(validate_instance(instance, schema[branch], path))

    if "const" in schema and instance != schema["const"]:
        errors.append(f"{path}: expected const {schema['const']!r}, got {instance!r}")

    if "enum" in schema:
        enum = schema["enum"]
        if not any(
            instance == candidate and type(instance) is type(candidate)
            for candidate in enum
        ):
            errors.append(f"{path}: {instance!r} not in allowed values {enum!r}")

    if "type" in schema:
        allowed = schema["type"]
        if isinstance(allowed, str):
            allowed = [allowed]
        if not any(_type_ok(instance, js_type) for js_type in allowed):
            errors.append(f"{path}: expected type {schema['type']!r}, got {type(instance).__name__}")
            return errors  # do not descend with the wrong type

    if isinstance(instance, str):
        if "minLength" in schema and len(instance) < schema["minLength"]:
            errors.append(f"{path}: string shorter than {schema['minLength']}")
        if "maxLength" in schema and len(instance) > schema["maxLength"]:
            errors.append(f"{path}: string longer than {schema['maxLength']}")
        if "pattern" in schema and re.search(schema["pattern"], instance) is None:
            errors.append(f"{path}: {instance!r} does not match {schema['pattern']!r}")
        if schema.get("format") == "date":
            try:
                date.fromisoformat(instance)
            except ValueError:
                errors.append(f"{path}: {instance!r} is not an ISO date (YYYY-MM-DD)")

    if isinstance(instance, (int, float)) and not isinstance(instance, bool):
        if "minimum" in schema and instance < schema["minimum"]:
            errors.append(f"{path}: {instance} < minimum {schema['minimum']}")
        if "maximum" in schema and instance > schema["maximum"]:
            errors.append(f"{path}: {instance} > maximum {schema['maximum']}")

    if isinstance(instance, list):
        if "minItems" in schema and len(instance) < schema["minItems"]:
            errors.append(f"{path}: has {len(instance)} item(s), minimum {schema['minItems']}")
        if "maxItems" in schema and len(instance) > schema["maxItems"]:
            errors.append(f"{path}: has {len(instance)} item(s), maximum {schema['maxItems']}")
        item_schema = schema.get("items")
        if isinstance(item_schema, dict):
            for index, item in enumerate(instance):
                errors.extend(validate_instance(item, item_schema, f"{path}[{index}]"))

    if isinstance(instance, dict):
        required = schema.get("required", [])
        for key in required:
            if key not in instance:
                errors.append(f"{path}: missing required property {key!r}")
        properties = schema.get("properties", {})
        for key, value in instance.items():
            if key in properties:
                errors.extend(validate_instance(value, properties[key], f"{path}.{key}"))
                continue
            additional = schema.get("additionalProperties", True)
            if additional is False:
                errors.append(f"{path}: unexpected property {key!r}")
            elif isinstance(additional, dict):
                errors.extend(validate_instance(value, additional, f"{path}.{key}"))

    return errors


def load_schema() -> dict:
    with SCHEMA_PATH.open("r", encoding="utf-8") as handle:
        return json.load(handle)


# --------------------------------------------------------------------------- #
# Helpers
# --------------------------------------------------------------------------- #

def _iter_case_text_files(case_dir: Path):
    for path in sorted(case_dir.rglob("*")):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.relative_to(case_dir).parts):
            continue
        if path.suffix.lower() in TEXT_SUFFIXES:
            yield path


def _read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except UnicodeDecodeError:
        return ""


def _headings(lines: list[str]) -> list[str]:
    return [line[2:].strip() for line in lines if re.match(r"^#{1,3}\s", line)]


def _has_section(headings: list[str], number: int, keyword: str) -> bool:
    numbered = re.compile(rf"^\s*{number}[.、,，:：\s]")
    for heading in headings:
        if numbered.match(heading):
            return True
    return any(keyword in heading for heading in headings)


def _standalone_token(text: str, token: str) -> bool:
    return re.search(rf"(?<![_A-Za-z0-9]){re.escape(token)}(?![_A-Za-z0-9])", text) is not None


def _lake_binary(lean_dir: Path | None = None) -> str | None:
    """Return the resolved lake path, or None when no toolchain is usable."""
    try:
        return resolve_lean_env(lean_dir).lake
    except LeanEnvError:
        return None


def _lean_build_timeout() -> int:
    try:
        value = int(os.environ.get("LEAN_BUILD_TIMEOUT", ""))
    except ValueError:
        return 900
    return value if value > 0 else 900


def _check_lean_build(case_dir: Path) -> tuple[bool, str]:
    lean_dir = case_dir / "lean"
    try:
        env = resolve_lean_env(lean_dir)
    except LeanEnvError as exc:
        return True, f"SKIPPED (Lean toolchain not found: {exc})"
    try:
        result = subprocess.run(
            [env.lake, "build"],
            cwd=str(lean_dir),
            capture_output=True,
            text=True,
            timeout=_lean_build_timeout(),
            env=env.subprocess_env(),
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return False, f"{env.lake} build could not run: {exc}"
    if result.returncode != 0:
        tail = "\n".join((result.stdout + result.stderr).strip().splitlines()[-12:])
        return False, f"lake build failed (exit {result.returncode}):\n{tail}"
    return True, f"lake build passed ({env.source})"


# --------------------------------------------------------------------------- #
# Content / semantic helpers
# --------------------------------------------------------------------------- #

def _body_chars(text: str) -> int:
    """Characters left after dropping heading lines and all whitespace."""
    body = "\n".join(
        line for line in text.splitlines() if re.match(r"^#{1,6}\s", line) is None
    )
    return len(re.sub(r"\s+", "", body))


def _content_minimum(relative: str) -> int:
    if relative.startswith("lanes/"):
        return CONTENT_MIN_LANES
    if relative.startswith("options/"):
        return CONTENT_MIN_OPTION_CARD
    return CONTENT_MIN_BY_FILE.get(relative, CONTENT_MIN_DEFAULT)


def _coverage_measured(case_dir: Path) -> bool | None:
    """Return coverage.py's measured flag, or None when it cannot be computed.

    The "not measured" definition (coverage.vectors == null with modeled==total==0)
    lives in scripts/coverage.py; reuse it instead of copying the tuple rule.
    """
    try:
        scripts_dir = str(REPO_ROOT / "scripts")
        if scripts_dir not in sys.path:
            sys.path.insert(0, scripts_dir)
        import coverage as coverage_engine  # local module, not the PyPI package
        data = coverage_engine.parse_vectors(coverage_engine.resolve_vectors(None))
        _errors, measured = coverage_engine.check_case(case_dir, data)
        return bool(measured)
    except (OSError, ValueError, ImportError, AttributeError):
        return None


_DIMENSION_ALIASES = {
    "claim_status": {
        "proved": ("已证明", "证明成立"),
        "conditional": ("有条件", "条件成立", "条件下"),
        "refuted": ("已反驳", "反驳"),
        "unknown": ("未知", "未验证"),
    },
    "decision": {
        "go": ("采用",),
        "go-with-controls": ("带控制", "控制后"),
        "pilot": ("试点",),
        "no-go": ("不采用", "否决", "不上线"),
        "defer": ("推迟", "延期", "暂缓"),
    },
    "decision_grade": {
        grade: (f"{grade} 级", f"{grade}级") for grade in ("S", "A", "B", "C")
    },
}


def _has_table_row(text: str) -> bool:
    """True when the text carries a markdown table row (the card is a table)."""
    return any(line.strip().startswith("|") for line in text.splitlines())


def _dimension_value(text: str, dimension: str, value: object) -> bool:
    """Fuzzy-match a meta dimension value in free text (English token or CN alias)."""
    if value is None:
        return True
    token = str(value)
    if re.search(rf"(?<![_A-Za-z0-9-]){re.escape(token)}(?![_A-Za-z0-9-])", text):
        return True
    for alias in _DIMENSION_ALIASES.get(dimension, {}).get(token, ()):
        if alias in text:
            return True
    return False


_MACHINE_VALUE_RE = re.compile(
    r"(?<![_A-Za-z0-9])(claim_status|decision_grade|decision)"
    r"\s*=\s*`?([A-Za-z][A-Za-z0-9-]*)`?"
)


def _machine_values(text: str) -> dict[str, str]:
    """Parse `key = value` lines/fields from a decision page machine row."""
    values: dict[str, str] = {}
    for match in _MACHINE_VALUE_RE.finditer(text):
        values.setdefault(match.group(1), match.group(2))
    return values


def _check_light_decision(decision_text: str, meta: dict | None, record, info) -> None:
    """The 2-file contract for decision.md (light mode)."""
    body = _body_chars(decision_text)
    record(body >= CONTENT_MIN_LIGHT_DECISION,
           f"light decision.md has substantive content ({body} >= {CONTENT_MIN_LIGHT_DECISION} chars)")
    normalized = [re.sub(r"\s+", " ", line.strip()) for line in decision_text.splitlines()]
    missing_headings = [
        heading for heading in LIGHT_REQUIRED_HEADINGS if heading not in normalized
    ]
    record(not missing_headings,
           "light decision.md has the six fixed headings"
           + (f"; missing: {missing_headings}" if missing_headings else ""))
    record(re.search(r"(?<![A-Za-z0-9])O0(?![A-Za-z0-9])", decision_text) is not None,
           "light decision.md names the baseline option O0 (or O0-status-quo)")
    option_ids = sorted(set(
        re.findall(r"(?<![A-Za-z0-9])(O[0-9])(?![A-Za-z0-9])", decision_text)
    ))
    record("O0" in option_ids and len(option_ids) >= 3,
           "light decision.md lists at least 3 mechanism-distinct options including O0"
           + f" (found: {', '.join(option_ids) if option_ids else 'none'})")
    matrix_rows = sum(
        1 for line in decision_text.splitlines() if line.strip().startswith("|")
    )
    record(matrix_rows >= 3,
           f"light decision.md contains a decision-matrix table ({matrix_rows} '|' row(s) >= 3)")
    record("claim_status" in decision_text
           and _standalone_token(decision_text, "decision")
           and "deficit" in decision_text,
           "light decision.md states claim_status / decision / deficit separately")
    if meta is not None:
        claim = meta.get("claim_status")
        decision = meta.get("decision")
        grade = meta.get("decision_grade")
        record(_dimension_value(decision_text, "claim_status", claim),
               f"light decision.md states claim_status={claim!r} matching meta")
        record(_dimension_value(decision_text, "decision", decision),
               f"light decision.md states decision={decision!r} matching meta")
        if grade is not None:
            info(f"light decision.md does not carry decision_grade={grade!r} (internal ledger only)")


# --------------------------------------------------------------------------- #
# Checks
# --------------------------------------------------------------------------- #

def run_checks(case_dir: Path, require_lean: bool, skip_lean_build: bool = False,
               expected_name: str | None = None,
               legacy_decision: bool = False) -> tuple[bool, list[str]]:
    lines: list[str] = []
    failures = 0

    def record(ok: bool, message: str) -> None:
        nonlocal failures
        lines.append(("PASS: " if ok else "FAIL: ") + message)
        if not ok:
            failures += 1

    def info(message: str) -> None:
        lines.append("INFO: " + message)

    def warn(message: str) -> None:
        lines.append("WARN: " + message)

    if not case_dir.is_dir():
        lines.append(f"FAIL: case directory not found: {case_dir}")
        return False, lines

    # Read meta first: it selects the light 2-file contract vs the full one.
    meta_path = case_dir / "meta.json"
    meta: dict | None = None
    meta_problem = ""
    if meta_path.is_file():
        try:
            loaded = json.loads(_read_text(meta_path))
            if isinstance(loaded, dict):
                meta = loaded
            else:
                meta_problem = "top-level JSON value must be an object"
        except json.JSONDecodeError as exc:
            meta_problem = str(exc)
    light_mode = meta is not None and meta.get("light") is True

    if light_mode:
        required = list(LIGHT_REQUIRED_FILES)
        lean_mode = False
        info("light case (meta.light=true): 2-file contract; lanes/, 14-section certificate and lean/ are not required")
    else:
        lean_mode = (case_dir / "lean").is_dir() or require_lean
        required = list(CASE_REQUIRED_FILES)
        if lean_mode:
            required += LEAN_REQUIRED_FILES

    missing = [rel for rel in required if not (case_dir / rel).is_file()]
    record(not missing, "required files present "
           f"({len(required) - len(missing)}/{len(required)})"
           + (f"; missing: {', '.join(missing)}" if missing else ""))

    if not light_mode:
        if lean_mode and not (case_dir / "lean").is_dir():
            record(False, "lean/ directory is required but missing")
        if not lean_mode:
            info("no lean/ project (plain-text case, 18 files)")
        review_path = case_dir / "review.md"
        if review_path.is_file():
            review_text = _read_text(review_path)
            if "第一性提问" not in review_text:
                warn("review.md lacks §3.0 first-principles question card answers "
                     "(legacy review record; backfill at next W5 review)")

    # --- meta.json ---------------------------------------------------------
    if meta is not None:
        record(True, "meta.json parses as JSON")
    elif meta_path.is_file():
        record(False, f"meta.json is not valid JSON: {meta_problem}")
    else:
        record(False, "meta.json present")
    if meta is not None:
        try:
            schema_errors = validate_instance(meta, load_schema())
        except (OSError, json.JSONDecodeError) as exc:
            schema_errors = [f"cannot load schema: {exc}"]
        record(not schema_errors, "meta.json matches meta.schema.json"
               + ("" if not schema_errors else ":\n    " + "\n    ".join(schema_errors[:20])))
        case_name = expected_name or case_dir.name
        record(meta.get("case_id") == case_name,
               f"meta.case_id == directory name ({meta.get('case_id')!r} vs {case_name!r})")
        declared_lean = bool(meta.get("lean_proof"))
        record(declared_lean == bool((case_dir / "lean").is_dir()),
               f"meta.lean_proof ({declared_lean}) matches lean/ present ({(case_dir / 'lean').is_dir()})")
        coverage = meta.get("coverage") or {}
        modeled, total = coverage.get("modeled"), coverage.get("total")
        record(
            isinstance(modeled, int) and not isinstance(modeled, bool)
            and isinstance(total, int) and not isinstance(total, bool)
            and 0 <= modeled <= total,
            f"meta.coverage modelled={modeled!r} total={total!r} is consistent",
        )
        record(
            meta.get("created_at", "") <= meta.get("updated_at", "9999-99-99"),
            "meta.created_at <= meta.updated_at",
        )

    # --- light-mode semantics (P0: the 2-file contract) -------------------
    decision_path = case_dir / "decision.md"
    decision_text = _read_text(decision_path) if decision_path.is_file() else ""
    if meta is not None and light_mode:
        record(meta.get("lean_proof") is None, "light case declares lean_proof=null (no Lean project)")
        record(meta.get("reversibility") == "type2",
               f"light case reversibility is type2 (got {meta.get('reversibility')!r})")
        claim = meta.get("claim_status")
        record(claim in LIGHT_ALLOWED_CLAIM_STATUS,
               f"light case claim_status is conditional/unknown (got {claim!r}; "
               "proved needs the full contract)")
        grade = meta.get("decision_grade")
        record(grade != "S", f"light case decision_grade is not S (got {grade!r})")
        record(not (case_dir / "lanes").is_dir() and not (case_dir / "options").is_dir()
               and not (case_dir / "lean").is_dir(),
               "light case has no lanes/, options/ or lean/ project")

    # --- options (full contract) ------------------------------------------
    if not light_mode:
        option_cards = sorted(
            path.relative_to(case_dir).as_posix()
            for path in (case_dir / "options").rglob("option-card.md")
        ) if (case_dir / "options").is_dir() else []
        record(len(option_cards) >= 3, f"at least 3 option cards on disk ({len(option_cards)} found)")
        record(any("O0" in card for card in option_cards), "baseline option O0 exists on disk")
        empty_option_dirs = sorted(
            path.name for path in (case_dir / "options").iterdir()
            if path.is_dir() and not (path / "option-card.md").is_file()
        ) if (case_dir / "options").is_dir() else []
        record(not empty_option_dirs,
               "every options/<O*> directory has an option-card.md"
               + (f"; missing: {empty_option_dirs}" if empty_option_dirs else ""))
        if meta is not None:
            declared_options = meta.get("options") or []
            record(sorted(declared_options) == option_cards,
                   "meta.options matches option cards on disk"
                   + ("" if sorted(declared_options) == option_cards
                      else f"; declared={declared_options} disk={option_cards}"))

    # --- artifacts ---------------------------------------------------------
    if meta is not None:
        artifacts = meta.get("artifacts") or []
        bad_paths = [a for a in artifacts if not isinstance(a, str) or a.startswith("/")
                     or re.match(r"^[A-Za-z]:[\\/]", a) or ".." in Path(a).parts]
        record(not bad_paths, "meta.artifacts are relative paths" + (f"; bad: {bad_paths}" if bad_paths else ""))
        absent = [a for a in artifacts if isinstance(a, str) and not (case_dir / a).exists()]
        record(not absent, "every meta.artifacts entry exists on disk"
               + (f"; missing: {absent}" if absent else ""))
        not_listed = [rel for rel in required if rel not in artifacts]
        record(not not_listed, "required files are listed in meta.artifacts"
               + (f"; not listed: {not_listed}" if not_listed else ""))

    # --- placeholders ------------------------------------------------------
    leaked: list[str] = []
    for path in _iter_case_text_files(case_dir):
        text = _read_text(path)
        if "{{" in text or "}}" in text:
            leaked.append(path.relative_to(case_dir).as_posix())
    record(not leaked, "no unreplaced {{...}} placeholders"
           + (f"; files: {leaked}" if leaked else ""))

    # --- proof certificate / conclusion card (full contract only) ---------
    card_text = ""
    if not light_mode:
        cert_path = case_dir / "proof-certificate.md"
        if cert_path.is_file():
            cert_text = _read_text(cert_path)
            cert_lines = cert_text.splitlines()
            headings = _headings(cert_lines)
            missing_sections = [
                number for number, keyword in CERT_SECTIONS.items()
                if not _has_section(headings, number, keyword)
            ]
            record(not missing_sections,
                   "proof-certificate.md has sections 1..14"
                   + (f"; missing/unnumbered: {missing_sections}" if missing_sections else ""))
            missing_upgrade = [
                label for label, pattern in (
                    ("§13.1 A→S 升级验收清单", r"13\.1"),
                    ("§13.2 净收益与目标达成", r"13\.2"),
                )
                if not re.search(pattern, cert_text)
            ]
            record(not missing_upgrade,
                   "proof-certificate.md carries §13.1/§13.2 (A→S checklist + net benefit)"
                   + (f"; missing: {missing_upgrade}" if missing_upgrade else ""))
            h1_numbered = [
                index for index, line in enumerate(cert_lines)
                if re.match(r"^#\s+1[.、,，:：\s]", line.strip())
            ]
            record(not h1_numbered,
                   "numbered certificate sections use '## 1' (a '# 1.' heading is not allowed)")
            card_end = len(cert_lines)
            for index, line in enumerate(cert_lines):
                if re.match(r"^##\s+1[.、,，:：\s]", line.strip()):
                    card_end = index
                    break
            card_text = "\n".join(cert_lines[:card_end])
            record("claim_status" in card_text, "certificate conclusion card states claim_status")
            record(_standalone_token(card_text, "decision"), "certificate conclusion card states decision")
            record("decision_grade" in card_text, "certificate conclusion card states decision_grade")
            record(
                card_end < len(cert_lines) and "claim_status" in card_text
                and _standalone_token(card_text, "decision")
                and "decision_grade" in card_text
                and _has_table_row(card_text),
                "conclusion card (three-dimension table row) appears before the first '## 1' section",
            )
        else:
            record(False, "proof-certificate.md present")

    # --- decision page -----------------------------------------------------
    if decision_path.is_file():
        if legacy_decision:
            info("legacy example decision: 人话先行 gate skipped (--legacy-decision; "
                 "historical examples/ only, backfill at next review)")
        else:
            first_look_problems = first_look_failures(decision_text)
            record(not first_look_problems,
                   "decision.md has 人话先行『先看这一页』六块：产品需求+来源 / 一句话威胁 / "
                   "硬约束红线+来源 / 成立前提+不成立会怎样 / 各选项人话版 / 推荐结论+强度边界"
                   + (f"; {len(first_look_problems)} missing: " + "；".join(first_look_problems[:3])
                      if first_look_problems else ""))
        if light_mode:
            _check_light_decision(decision_text, meta, record, info)
        else:
            record("claim_status" in decision_text, "decision.md states claim_status")
            record(_standalone_token(decision_text, "decision"), "decision.md states decision")
            if "decision_grade" not in decision_text:
                info("decision.md does not carry decision_grade (internal ledger)")
            # 只把 `<英文或汉字开头的短文本>` 当占位符；`<90%`、`>2%`
            # 这类比较/方向表述不是占位符。
            fills = [item for item in re.findall(
                         r"<(?![/!])(?=[A-Za-z\u4e00-\u9fff])([^<>\n]{1,40})>",
                         decision_text)
                     if not item.lower().startswith("http")]
            if fills and meta is not None and meta.get("decision") in {"go", "go-with-controls"}:
                record(False, "decision.md has no unfilled <...> placeholders"
                       + f"; found: {fills[:3]}")
            elif fills:
                info("decision.md has unfilled <...> placeholders (allowed while decision is pilot/defer/unknown)")
            else:
                record(True, "decision.md has no unfilled <...> placeholders")
            # machine row values must match meta.json (the other two copies are
            # checked against the certificate card above; this is the third).
            if meta is not None:
                stated = _machine_values(decision_text)
                for key in ("claim_status", "decision"):
                    expected = meta.get(key)
                    got = stated.get(key)
                    if expected is None or not got or got.startswith("<"):
                        if meta.get("decision") in {"go", "go-with-controls"} or \
                                meta.get("claim_status") not in (None, "unknown"):
                            record(False,
                                   f"decision.md {key} machine value is filled and comparable")
                        else:
                            info(f"decision.md {key} machine value not comparable (placeholder/missing)")
                        continue
                    record(
                        str(got).lower() == str(expected).lower(),
                        f"decision.md {key}={got!r} matches meta ({expected!r})",
                    )
    else:
        record(False, "decision.md present")

    # --- light-mode placeholders (generated light cases are complete) -----
    if light_mode and decision_path.is_file():
        leftovers = sorted({match.group(0) for match in LIGHT_PLACEHOLDER_RE.finditer(decision_text)})
        record(not leftovers,
               "light decision.md has no unfilled <...> placeholders"
               + (f"; found: {leftovers[:5]}" if leftovers else ""))

    # --- full-case content depth (P0: reject header-only shells) ----------
    if not light_mode:
        thin: list[str] = []
        for relative in CASE_REQUIRED_FILES:
            path = case_dir / relative
            if not path.is_file():
                continue
            size = _body_chars(_read_text(path))
            minimum = _content_minimum(relative)
            if size < minimum:
                thin.append(f"{relative} ({size} < {minimum})")
        record(not thin,
               "required case files carry substantive content"
               + (f"; too thin: {', '.join(thin)}" if thin else "")
               + " (>=120 chars; proof-certificate >=800; lanes >=200; option cards >=150)")

    # --- meta <-> certificate consistency (full cases) --------------------
    if not light_mode and meta is not None and card_text:
        claim = meta.get("claim_status")
        decision = meta.get("decision")
        grade = meta.get("decision_grade")
        record(_dimension_value(card_text, "claim_status", claim),
               f"certificate card claim_status matches meta ({claim!r})")
        record(_dimension_value(card_text, "decision", decision),
               f"certificate card decision matches meta ({decision!r})")
        if grade is not None:
            record(_dimension_value(card_text, "decision_grade", grade),
                   f"certificate card decision_grade matches meta ({grade!r})")

    # --- semantic consistency of the three dimensions ---------------------
    if not light_mode and meta is not None:
        claim = meta.get("claim_status")
        decision = meta.get("decision")
        grade = meta.get("decision_grade")
        lean_declared = meta.get("lean_proof")
        proof_entry = (case_dir / "lean" / "Proof.lean").is_file()
        coverage = meta.get("coverage") or {}
        modeled = coverage.get("modeled")
        total = coverage.get("total")
        out_of_scope = coverage.get("out_of_scope") or []

        if claim == "proved":
            record(lean_declared is True and proof_entry,
                   "claim_status=proved requires lean_proof=true and lean/Proof.lean")
        else:
            record(True, f"claim_status={claim!r}: proved-requires-Lean rule not triggered")
        if grade == "S":
            measured = _coverage_measured(case_dir)
            covered = (
                measured is True
                and isinstance(modeled, int) and not isinstance(modeled, bool)
                and isinstance(total, int) and not isinstance(total, bool)
                and total > 0 and modeled == total and not out_of_scope
            )
            record(claim == "proved" and lean_declared is True and proof_entry and covered,
                   "decision_grade=S requires proved + Lean proof + measured 100% coverage "
                   "(modeled==total>0, no out_of_scope vectors)")
        else:
            record(True, f"decision_grade={grade!r}: S-grade coverage rule not triggered")
        if claim == "refuted":
            record(grade == "C" and decision in {"no-go", "defer"},
                   "claim_status=refuted requires decision_grade=C and decision in {no-go, defer}")
        else:
            record(True, f"claim_status={claim!r}: refuted rule not triggered")
        allowed_decisions = {
            "S": {"go"},
            "A": {"go-with-controls", "pilot"},
            "B": {"pilot", "defer"},
            "C": {"no-go"},
        }
        if grade in allowed_decisions:
            record(
                decision in allowed_decisions[grade],
                f"decision_grade={grade} 只允许 decision="
                f"{'/'.join(sorted(allowed_decisions[grade]))}"
                f"（现状 {decision!r}），见 references/method.md §1.3 约束 1",
            )
        else:
            record(True, f"decision_grade={grade!r}: 等级-决策相容规则未触发")
        if grade == "A":
            record(claim in {"proved", "conditional"},
                   "decision_grade=A (theoretical maximum) requires claim_status in "
                   "{proved, conditional} (a proven/conditionally-proven model-level result)")
        else:
            record(True, f"decision_grade={grade!r}: A-grade claim rule not triggered")
        if lean_declared is None and grade in {"S", "A"}:
            record(False, f"lean_proof is null but decision_grade={grade!r}: "
                          "no model => no A/S grade (use B, C or null)")
        else:
            record(True, f"lean_proof={lean_declared!r} / decision_grade={grade!r}: "
                         "no-model grade rule not triggered")

    # --- adaptive assurance / banned claims --------------------------------
    if meta is not None and decision_path.is_file():
        _check_adaptive(meta, decision_text, record)
        banned = _banned_decision_hits(decision_text)
        record(
            not banned,
            "decision.md avoids banned absolute claims"
            + (f"; found: {', '.join(banned)}" if banned else ""),
        )

    # --- lean project ------------------------------------------------------
    if lean_mode and (case_dir / "lean").is_dir():
        lakefile = case_dir / "lean" / "lakefile.toml"
        if lakefile.is_file():
            lakefile_text = _read_text(lakefile)
            record("Proof" in lakefile_text, "lean/lakefile.toml defines the Proof target")
        if skip_lean_build:
            warn(
                "lake build skipped (--no-lean): this is a STRUCTURE-ONLY pass; "
                "lean/Proof.lean was NOT compiled or axiom-audited"
            )
        else:
            ok, message = _check_lean_build(case_dir)
            if message.startswith("SKIPPED"):
                warn(message + " — the Lean proof was NOT compiled")
            else:
                record(ok, message)

    return failures == 0, lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate one decision case directory.")
    parser.add_argument("--case", required=True, help="case directory")
    parser.add_argument("--lean", action="store_true",
                        help="require the Lean project even if lean/ is absent")
    parser.add_argument("--no-lean", action="store_true",
                        help="do not build lean/ even when it exists")
    parser.add_argument("--legacy-decision", action="store_true",
                        help="legacy audit-only escape hatch: skip the 人话先行 gate only for an "
                             "example under this repository's examples/ directory; never valid "
                             "for new cases, cases/, or deliverable reports (all shipped "
                             "examples are backfilled; delivery paths do not use this flag)")
    args = parser.parse_args(argv)

    if args.lean and args.no_lean:
        print("ERROR: --lean and --no-lean are mutually exclusive", file=sys.stderr)
        return 2

    case_dir = Path(args.case).expanduser().resolve()
    if args.legacy_decision:
        examples_root = (REPO_ROOT / "examples").resolve()
        try:
            case_dir.relative_to(examples_root)
        except ValueError:
            print(
                "ERROR: --legacy-decision is only valid for historical examples under "
                f"{examples_root}; new cases and cases/ must pass the 人话先行 gate",
                file=sys.stderr,
            )
            return 2
    lean_project = (case_dir / "lean").is_dir()

    if args.lean and _lake_binary(case_dir / "lean") is None:
        print(
            "ERROR: --lean requires the Lean toolchain, but no usable "
            "lean/lake was found.\n"
            "  install elan (https://github.com/leanprover/elan):\n"
            "    curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y\n"
            "    source \"$HOME/.elan/env\"\n"
            "  or pin the real toolchain (the elan shim may hang):\n"
            "    export LEAN_TOOLCHAIN_BIN=\"$HOME/.elan/toolchains/<toolchain>/bin\"\n"
            "  or rerun with --no-lean to skip the Lean build",
            file=sys.stderr,
        )
        return 2

    ok, lines = run_checks(case_dir, args.lean, skip_lean_build=args.no_lean,
                           legacy_decision=args.legacy_decision)
    print("\n".join(lines))
    if ok:
        if args.no_lean and lean_project:
            print(
                "WARNING: Lean build skipped (--no-lean): this PASS covers the "
                "file/section contract only.\n"
                "         lean/Proof.lean was NOT compiled; re-run with --lean "
                "for a proof-verified pass."
            )
        print(f"OK: check_case {case_dir.name}")
        return 0
    print(f"FAILED: check_case {case_dir.name}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
