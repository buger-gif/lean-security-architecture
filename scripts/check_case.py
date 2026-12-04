#!/usr/bin/env python3
"""Validate one decision case directory against the case contract.

Usage:
    python3 scripts/check_case.py --case cases/<case-id>
    python3 scripts/check_case.py --case <dir> --lean      # require the Lean project
    python3 scripts/check_case.py --case <dir> --no-lean   # skip `lake build`

Exit codes: 0 = PASS, 1 = FAIL, 2 = bad invocation / missing tooling.
The check never rewrites the case. It validates:
  * the 18 contracted files (22 when the Lean project is present/required),
  * meta.json against assets/schemas/meta.schema.json (stdlib-only subset),
  * enum values / option cards / artifacts consistency,
  * no unreplaced {{...}} placeholders,
  * proof-certificate.md has sections 1..14 and a conclusion card,
  * decision.md states the three dimensions separately,
  * the Lean project builds when lean/ exists (skipped with a warning if lake is absent).
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from datetime import date
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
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


def _lake_available() -> bool:
    return shutil.which("lake") is not None


def _check_lean_build(case_dir: Path) -> tuple[bool, str]:
    lean_dir = case_dir / "lean"
    if not _lake_available():
        return True, "SKIPPED (lake not installed; install via https://leanprover-community.github.io/get_started.html)"
    try:
        result = subprocess.run(
            ["lake", "build"],
            cwd=str(lean_dir),
            capture_output=True,
            text=True,
            timeout=900,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return False, f"lake build could not run: {exc}"
    if result.returncode != 0:
        tail = "\n".join((result.stdout + result.stderr).strip().splitlines()[-12:])
        return False, f"lake build failed (exit {result.returncode}):\n{tail}"
    return True, "lake build passed"


# --------------------------------------------------------------------------- #
# Checks
# --------------------------------------------------------------------------- #

def run_checks(case_dir: Path, require_lean: bool, skip_lean_build: bool = False) -> tuple[bool, list[str]]:
    lines: list[str] = []
    failures = 0

    def record(ok: bool, message: str) -> None:
        nonlocal failures
        lines.append(("PASS: " if ok else "FAIL: ") + message)
        if not ok:
            failures += 1

    if not case_dir.is_dir():
        lines.append(f"FAIL: case directory not found: {case_dir}")
        return False, lines

    lean_mode = (case_dir / "lean").is_dir() or require_lean
    required = list(CASE_REQUIRED_FILES)
    if lean_mode:
        required += LEAN_REQUIRED_FILES

    missing = [rel for rel in required if not (case_dir / rel).is_file()]
    record(not missing, "required files present "
           f"({len(required) - len(missing)}/{len(required)})"
           + (f"; missing: {', '.join(missing)}" if missing else ""))

    if lean_mode and not (case_dir / "lean").is_dir():
        record(False, "lean/ directory is required but missing")
    if not lean_mode:
        lines.append("INFO: no lean/ project (plain-text case, 18 files)")

    # --- meta.json ---------------------------------------------------------
    meta_path = case_dir / "meta.json"
    meta: dict | None = None
    if not meta_path.is_file():
        record(False, "meta.json present")
    else:
        try:
            meta = json.loads(_read_text(meta_path))
            record(True, "meta.json parses as JSON")
        except json.JSONDecodeError as exc:
            record(False, f"meta.json is not valid JSON: {exc}")
    if meta is not None:
        try:
            schema_errors = validate_instance(meta, load_schema())
        except (OSError, json.JSONDecodeError) as exc:
            schema_errors = [f"cannot load schema: {exc}"]
        record(not schema_errors, "meta.json matches meta.schema.json"
               + ("" if not schema_errors else ":\n    " + "\n    ".join(schema_errors[:20])))
        record(meta.get("case_id") == case_dir.name,
               f"meta.case_id == directory name ({meta.get('case_id')!r} vs {case_dir.name!r})")
        declared_lean = bool(meta.get("lean_proof"))
        record(declared_lean == bool((case_dir / "lean").is_dir()),
               f"meta.lean_proof ({declared_lean}) matches lean/ present ({(case_dir / 'lean').is_dir()})")
        coverage = meta.get("coverage") or {}
        modeled, total = coverage.get("modeled"), coverage.get("total")
        record(
            isinstance(modeled, int) and isinstance(total, int) and 0 <= modeled <= total,
            f"meta.coverage modelled={modeled!r} total={total!r} is consistent",
        )
        record(
            meta.get("created_at", "") <= meta.get("updated_at", "9999-99-99"),
            "meta.created_at <= meta.updated_at",
        )

    # --- options -----------------------------------------------------------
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

    # --- proof certificate -------------------------------------------------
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
        card_end = len(cert_lines)
        for index, line in enumerate(cert_lines):
            if re.match(r"^##\s+1[.、,，:：\s]", line.strip()):
                card_end = index
                break
        card_text = "\n".join(cert_lines[:card_end])
        record("claim_status" in card_text, "certificate conclusion card states claim_status")
        record(_standalone_token(card_text, "decision"), "certificate conclusion card states decision")
        record("decision_grade" in card_text, "certificate conclusion card states decision_grade")
    else:
        record(False, "proof-certificate.md present")

    # --- decision page -----------------------------------------------------
    decision_path = case_dir / "decision.md"
    if decision_path.is_file():
        decision_text = _read_text(decision_path)
        record("claim_status" in decision_text, "decision.md states claim_status")
        record(_standalone_token(decision_text, "decision"), "decision.md states decision")
        record("decision_grade" in decision_text, "decision.md states decision_grade")
    else:
        record(False, "decision.md present")

    # --- lean project ------------------------------------------------------
    if lean_mode and (case_dir / "lean").is_dir():
        lakefile = case_dir / "lean" / "lakefile.toml"
        if lakefile.is_file():
            lakefile_text = _read_text(lakefile)
            record("Proof" in lakefile_text, "lean/lakefile.toml defines the Proof target")
        if skip_lean_build:
            lines.append("INFO: lake build skipped (--no-lean)")
        else:
            ok, message = _check_lean_build(case_dir)
            record(ok, message)

    return failures == 0, lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate one decision case directory.")
    parser.add_argument("--case", required=True, help="case directory")
    parser.add_argument("--lean", action="store_true",
                        help="require the Lean project even if lean/ is absent")
    parser.add_argument("--no-lean", action="store_true",
                        help="do not build lean/ even when it exists")
    args = parser.parse_args(argv)

    case_dir = Path(args.case).expanduser().resolve()
    ok, lines = run_checks(case_dir, args.lean, skip_lean_build=args.no_lean)
    print("\n".join(lines))
    if ok:
        print(f"OK: check_case {case_dir.name}")
        return 0
    print(f"FAILED: check_case {case_dir.name}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())