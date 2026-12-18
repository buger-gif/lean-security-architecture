#!/usr/bin/env python3
"""Scaffold a new decision case from assets/templates/.

Usage:
    python3 scripts/new_case.py --id tenant-isolation \
        --title 'Do we enforce tenant isolation in the admission PEP?' \
        --owner platform-security [--out cases] [--lean] [--force] \
        [--allow-tracked]

    python3 scripts/new_case.py --id <id> --title '<reversible decision>' \
        --owner <role> --out cases --light

Full mode generates the 18 contracted files (22 with --lean). Every {{CASE_ID}},
{{TITLE}}, {{OWNER}} and {{DATE}} placeholder is substituted safely: meta.json is
edited as JSON (a quote/backslash in the title can never corrupt it), the
remaining files are plain-text substitutions.

Light mode (`--light`, Type2 reversible decisions only) generates the independent
2-file contract: meta.json + decision.md, with meta.light=true,
reversibility=type2 and lean_proof=null. It never creates lanes/, option cards,
the 14-section certificate or a Lean project; the generated case must pass
`scripts/check_case.py` immediately. --light and --lean are mutually exclusive.

Both modes also create the `html/` report slot (with a .gitkeep so the
directory survives version control). It is not one of the hand-written contract
files. Once decision.md is final, `scripts/check.sh --case <case>` automatically
runs `scripts/render_case_report.py --case-dir <case>` and validates the
resulting single-file HTML report with `scripts/check_report_html.py`; no
opt-in or user confirmation is involved. The HTML is derived only from the
final decision documents and meta.json and is refreshed when they change.

Safety rules:
  * refuses to write anywhere inside the skill package except <repo>/cases/<id>
    (and only when .gitignore already covers cases/), or <repo>/examples/<id>
    when a maintainer explicitly passes --allow-tracked;
  * refuses to overwrite existing directories unless --force is given;
  * writes into a temporary sibling directory and atomically renames it, so a
    failed run never leaves a half-built case behind.

Exit codes: 0 = created, 1 = generation/validation error, 2 = usage/refusal.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import sys
import tempfile
from datetime import date
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_DIR = REPO_ROOT / "assets" / "templates" / "case"
LIGHT_TEMPLATE_DIR = REPO_ROOT / "assets" / "templates" / "light"
LEAN_SOURCE_DIR = REPO_ROOT / "assets" / "lean"

CASE_ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,63}$")
PLACEHOLDER_RE = re.compile(r"\{\{(CASE_ID|TITLE|OWNER|DATE)\}\}")
LIGHT_TOKEN_RE = re.compile(r"<(case_id|title|owner|date)>")

CASE_FILES = [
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

LEAN_ARTIFACTS = [
    "lean/lakefile.toml",
    "lean/lean-toolchain",
    "lean/Contract.lean",
    "lean/Proof.lean",
]

TEXT_SUFFIXES = {".md", ".json", ".toml", ".lean", ".yml", ".yaml", ".txt"}

# Contract theorem names that a generated Proof.lean may reference. New names
# come first; the legacy aliases are kept so older Contract.lean revisions also
# produce a buildable scaffold.
PROOF_SYMBOLS = [
    "step_iff_raw_authorized",
    "wellformed_step_authorized",
    "read_only_same_tenant",
    "cross_tenant_write_impossible",
    "reference_contract",
    "step_authorized",
]

# Every case gets the slot up front so the derived output location is stable:
# html/.gitkeep now; check.sh --case fills html/index.html automatically after
# the decision is final (and regenerates it when sources or the template change).
REPORT_SLOT_KEEP = Path("html") / ".gitkeep"


class GenerationError(Exception):
    """A case could not be generated; nothing has been committed to disk."""


# --------------------------------------------------------------------------- #
# Target directory policy
# --------------------------------------------------------------------------- #

def _gitignore_covers_cases() -> bool:
    gitignore = REPO_ROOT / ".gitignore"
    if not gitignore.is_file():
        return False
    for line in gitignore.read_text(encoding="utf-8").splitlines():
        entry = line.strip()
        if not entry or entry.startswith("#"):
            continue
        if entry in {"cases/", "/cases/", "cases", "/cases", "cases/**", "/cases/**"}:
            return True
    return False


def _refusal(dest: Path, allow_tracked: bool = False) -> str | None:
    try:
        relative = dest.relative_to(REPO_ROOT)
    except ValueError:
        return None  # outside the skill package: allowed
    parts = relative.parts
    if not parts:
        return "refusing to write to the skill repository root; use --out <dir outside the repo>"
    if parts[0] == "cases" and len(parts) >= 2:
        if not _gitignore_covers_cases():
            return (
                "refusing to write generated cases into the package: .gitignore does not cover cases/\n"
                "  add 'cases/' to .gitignore (maintainer decision) or use --out <dir outside the repo>"
            )
        return None
    if parts[0] == "examples" and len(parts) >= 2:
        if allow_tracked:
            return None
        return (
            f"refusing to write a tracked example inside the skill package: {relative.as_posix()}\n"
            "  examples/ is shipped with the repository; rerun with --allow-tracked if you are "
            "a maintainer intentionally updating a shipped example"
        )
    return (
        f"refusing to write inside the skill package: {relative.as_posix()}\n"
        "  allowed: <repo>/cases/<case-id> (gitignored scratch cases) and, with "
        "--allow-tracked, <repo>/examples/<case-id>; otherwise use --out <dir outside the repo>"
    )


# --------------------------------------------------------------------------- #
# Placeholder substitution
# --------------------------------------------------------------------------- #

def _mapping(case_id: str, title: str, owner: str, today: str) -> dict[str, str]:
    title_one_line = " ".join(title.split())
    return {
        "CASE_ID": case_id,
        "TITLE": title_one_line,
        "OWNER": owner,
        "DATE": today,
    }


def _substitute_text(text: str, mapping: dict[str, str]) -> str:
    return PLACEHOLDER_RE.sub(lambda match: mapping[match.group(1)], text)


def _substitute_tree(value: object, mapping: dict[str, str]) -> object:
    if isinstance(value, str):
        return _substitute_text(value, mapping)
    if isinstance(value, list):
        return [_substitute_tree(item, mapping) for item in value]
    if isinstance(value, dict):
        return {key: _substitute_tree(item, mapping) for key, item in value.items()}
    return value


# --------------------------------------------------------------------------- #
# Lean scaffold
# --------------------------------------------------------------------------- #

def _lean_name(case_id: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "_", case_id).strip("_")
    return f"case_{slug}"


def _namespace_at(text: str, offset: int) -> str:
    """Innermost open namespace at a byte offset (simple, linear scan)."""
    stack: list[str] = []
    position = 0
    for line in text.splitlines(keepends=True):
        if position > offset:
            break
        opened = re.match(r"^\s*namespace\s+([A-Za-z0-9_.']+)\s*$", line)
        if opened:
            stack.append(opened.group(1))
        else:
            closed = re.match(r"^\s*end\s+([A-Za-z0-9_.']+)\s*$", line)
            if closed:
                if stack and stack[-1] == closed.group(1):
                    stack.pop()
                elif closed.group(1) in stack:
                    while stack and stack[-1] != closed.group(1):
                        stack.pop()
                    if stack:
                        stack.pop()
            elif re.match(r"^\s*end\s*$", line) and stack:
                stack.pop()
        position += len(line)
    return ".".join(stack)


def _qualified_symbols(contract_text: str) -> list[str]:
    found: list[str] = []
    for name in PROOF_SYMBOLS:
        match = re.search(rf"(?m)^\s*(?:theorem|lemma)\s+{re.escape(name)}\b", contract_text)
        if match is None:
            continue
        namespace = _namespace_at(contract_text, match.start())
        found.append(f"{namespace}.{name}" if namespace else name)
    return found


def _proof_lean(case_id: str, contract_text: str) -> str:
    symbols = _qualified_symbols(contract_text)
    check_lines = []
    if symbols:
        check_lines.append("-- 关键契约定理可被引用（Contract 升级后若改名，请同步本行）。")
        check_lines.append(f"#check {symbols[0]}")
        if len(symbols) > 1:
            check_lines.append(f"#check {symbols[1]}")
        check_lines.append("")
    else:
        check_lines.append("-- 未在 Contract.lean 中找到预期的定理名；请在此处补 #check <实际定理>。")
        check_lines.append("")

    axioms_target = next(
        (symbol for symbol in symbols if symbol.rsplit(".", 1)[-1] == "reference_contract"),
        symbols[0] if symbols else None,
    )
    if axioms_target:
        check_lines.append("-- 公理审计（取消注释后执行 `lake env lean Proof.lean` 查看）：")
        check_lines.append(f"-- #print axioms {axioms_target}")
    else:
        check_lines.append("-- 公理审计（定理名确认后取消注释）：")
        check_lines.append("-- #print axioms <Namespace.theorem>")

    return "\n".join(
        [
            "import Contract",
            "",
            "/-!",
            f"# {case_id} · 证明入口（Proof Entry）",
            "",
            "本文件是本 case 的评审入口：只放 PO 对照表与公理审计，不复制模型本身。",
            "",
            "- 模型来源：`assets/lean/Contract.lean`（构建时复制到本目录，二者应保持一致）",
            "- 允许公理：`propext`、`Classical.choice`、`Quot.sound`（仅此三类）",
            "- 不允许：`sorry`（构建或公理审计会失败）；证不出来就标 `pending` 并登记残余风险",
            "- 完整证明义务见 `../proof-certificate.md` §8",
            "-/",
            "",
            "-- 最小可编译检查：Contract 资产可导入。",
            "example : True := trivial",
            "",
            *check_lines,
            "",
        ]
    )


def _write_lean_project(lean_dir: Path, case_id: str) -> None:
    contract_source = LEAN_SOURCE_DIR / "Contract.lean"
    toolchain_source = LEAN_SOURCE_DIR / "lean-toolchain"
    for source in (contract_source, toolchain_source):
        if not source.is_file():
            raise GenerationError(
                f"missing Lean asset {source.relative_to(REPO_ROOT).as_posix()}; "
                "the repository's assets/lean/ is incomplete"
            )
    lean_dir.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(contract_source, lean_dir / "Contract.lean")

    toolchain = toolchain_source.read_text(encoding="utf-8").strip()
    (lean_dir / "lean-toolchain").write_text(toolchain + "\n", encoding="utf-8")

    lakefile = (
        f'name = "{_lean_name(case_id)}"\n'
        'version = "0.1.0"\n'
        'defaultTargets = ["Proof"]\n'
        "\n"
        "[[lean_lib]]\n"
        'name = "Contract"\n'
        "\n"
        "[[lean_lib]]\n"
        'name = "Proof"\n'
    )
    (lean_dir / "lakefile.toml").write_text(lakefile, encoding="utf-8")

    contract_text = contract_source.read_text(encoding="utf-8")
    (lean_dir / "Proof.lean").write_text(_proof_lean(case_id, contract_text), encoding="utf-8")


# --------------------------------------------------------------------------- #
# Case generation
# --------------------------------------------------------------------------- #

def _write_report_slot(target: Path) -> None:
    """Create the html/ report slot; check.sh --case fills index.html automatically."""
    slot = target / REPORT_SLOT_KEEP.parent
    slot.mkdir(parents=True, exist_ok=True)
    (target / REPORT_SLOT_KEEP).write_text("", encoding="utf-8")


def _write_case(
    target: Path,
    *,
    case_id: str,
    title: str,
    owner: str,
    today: str,
    lean: bool,
) -> None:
    mapping = _mapping(case_id, title, owner, today)

    for relative in CASE_FILES:
        source = TEMPLATE_DIR / relative
        if not source.is_file():
            raise GenerationError(f"missing template {source.relative_to(REPO_ROOT).as_posix()}")
        destination = target / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        if relative == "meta.json":
            try:
                meta = json.loads(source.read_text(encoding="utf-8"))
            except json.JSONDecodeError as exc:
                raise GenerationError(f"template meta.json is not valid JSON: {exc}") from exc
            meta = _substitute_tree(meta, mapping)  # type: ignore[assignment]
            assert isinstance(meta, dict)
            meta["case_id"] = case_id
            meta["title"] = title
            meta["owner"] = owner
            meta["created_at"] = today
            meta["updated_at"] = today
            meta["lean_proof"] = bool(lean)
            artifacts = [entry for entry in meta.get("artifacts", []) if entry not in LEAN_ARTIFACTS]
            if lean:
                artifacts.extend(LEAN_ARTIFACTS)
            meta["artifacts"] = artifacts
            destination.write_text(
                json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
        else:
            destination.write_text(
                _substitute_text(source.read_text(encoding="utf-8"), mapping), encoding="utf-8"
            )

    if lean:
        _write_lean_project(target / "lean", case_id)

    _write_report_slot(target)


def _validate_generated(target: Path, lean: bool) -> None:
    expected = list(CASE_FILES) + (LEAN_ARTIFACTS if lean else [])
    missing = [relative for relative in expected if not (target / relative).is_file()]
    if missing:
        raise GenerationError(f"generated case is incomplete; missing: {', '.join(missing)}")

    leaked: list[str] = []
    for path in sorted(target.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in TEXT_SUFFIXES:
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        if "{{" in text or "}}" in text:
            leaked.append(path.relative_to(target).as_posix())
    if leaked:
        raise GenerationError(
            "unreplaced placeholder(s) remain after generation in: " + ", ".join(leaked)
            + " (check --title/--owner for '{{' or '}}')"
        )

    meta_path = target / "meta.json"
    try:
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        raise GenerationError(f"generated meta.json is invalid JSON: {exc}") from exc

    sys.path.insert(0, str(REPO_ROOT / "scripts"))
    try:
        from check_case import load_schema, validate_instance  # local import; same repo
    except ImportError as exc:  # pragma: no cover - only when checkout is broken
        raise GenerationError(f"cannot load the meta schema validator: {exc}") from exc
    errors = validate_instance(meta, load_schema())
    if errors:
        raise GenerationError("generated meta.json violates the schema:\n  " + "\n  ".join(errors[:20]))


# --------------------------------------------------------------------------- #
# Light mode: the independent 2-file Type2 contract
# --------------------------------------------------------------------------- #

def _light_mapping(case_id: str, title: str, owner: str, today: str) -> dict[str, str]:
    return {
        "case_id": case_id,
        "title": " ".join(title.split()),
        "owner": owner,
        "date": today,
    }


def _write_light_case(
    target: Path,
    *,
    case_id: str,
    title: str,
    owner: str,
    today: str,
) -> None:
    """Write meta.json + decision.md from assets/templates/light/.

    The light templates use <case_id>/<title>/<owner>/<date> tokens (never
    {{...}}) and are complete records: no fill-in blanks survive generation.
    """
    mapping = _light_mapping(case_id, title, owner, today)
    for relative in ("meta.json", "decision.md"):
        source = LIGHT_TEMPLATE_DIR / relative
        if not source.is_file():
            raise GenerationError(
                f"missing light template {source.relative_to(REPO_ROOT).as_posix()}; "
                "reinstalling the skill package restores assets/templates/light/"
            )
        text = LIGHT_TOKEN_RE.sub(lambda match: mapping[match.group(1)],
                                  source.read_text(encoding="utf-8"))
        destination = target / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        if relative == "meta.json":
            try:
                meta = json.loads(text)
            except json.JSONDecodeError as exc:
                raise GenerationError(
                    f"light template meta.json is not valid JSON after substitution: {exc}"
                ) from exc
            if not isinstance(meta, dict):
                raise GenerationError("light template meta.json must be a JSON object")
            if meta.get("reversibility") != "type2":
                raise GenerationError(
                    "light cases are Type2-only: template reversibility must be 'type2'"
                )
            meta["case_id"] = case_id
            meta["title"] = title
            meta["owner"] = owner
            meta["created_at"] = today
            meta["updated_at"] = today
            meta["lean_proof"] = None
            meta["light"] = True
            meta["artifacts"] = ["meta.json", "decision.md"]
            destination.write_text(
                json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
        else:
            leftovers = sorted(set(LIGHT_TOKEN_RE.findall(text)))
            if leftovers:
                raise GenerationError(
                    "unreplaced light placeholder(s) remain in decision.md: "
                    + ", ".join(leftovers)
                )
            destination.write_text(text, encoding="utf-8")

    _write_report_slot(target)


def _validate_light_generated(target: Path, case_id: str) -> None:
    """Fail generation unless the fresh light case passes check_case.py."""
    expected = ["meta.json", "decision.md"]
    missing = [relative for relative in expected if not (target / relative).is_file()]
    if missing:
        raise GenerationError(
            "generated light case is incomplete; missing: " + ", ".join(missing)
        )
    forbidden = [name for name in ("lanes", "options", "lean") if (target / name).exists()]
    if forbidden:
        raise GenerationError(
            "light case must not contain " + ", ".join(forbidden) + "/ (2-file contract)"
        )

    sys.path.insert(0, str(REPO_ROOT / "scripts"))
    try:
        from check_case import run_checks  # local import; same repo
    except ImportError as exc:  # pragma: no cover - only when checkout is broken
        raise GenerationError(f"cannot load the case checker: {exc}") from exc
    ok, lines = run_checks(target, require_lean=False, expected_name=case_id)
    if not ok:
        failures = [line for line in lines if line.startswith("FAIL:")]
        raise GenerationError(
            "generated light case does not pass scripts/check_case.py:\n  "
            + "\n  ".join(failures)
        )


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #

def _resolve_case_id(parser: argparse.ArgumentParser, args: argparse.Namespace) -> str:
    if args.case_id and args.case_id_opt and args.case_id != args.case_id_opt:
        parser.error("positional case id and --id disagree")
    case_id = args.case_id_opt or args.case_id
    if not case_id:
        parser.error("case id is required: --id <kebab-case-id>")
    if CASE_ID_RE.fullmatch(case_id) is None:
        parser.error(
            f"invalid case id {case_id!r}: use kebab-case (a-z0-9, '-'), "
            "2..64 chars, starting with a letter or digit"
        )
    return case_id


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Scaffold a new decision case (18 files, 22 with --lean; "
                    "2 files with --light for Type2 reversible decisions).",
        epilog="Examples:\n"
               "  python3 scripts/new_case.py --id tenant-isolation \\\n"
               "      --title 'Do we enforce tenant isolation?' --owner platform-security\n"
               "  python3 scripts/new_case.py --id tenant-isolation --title '...' \\\n"
               "      --owner platform-security --lean --out /tmp/cases\n"
               "  python3 scripts/new_case.py --id reversible-config --title '...' \\\n"
               "      --owner platform-security --light --out /tmp/cases\n"
               "  python3 scripts/new_case.py --id tenant-isolation --title '...' \\\n"
               "      --owner platform-security --lean --out examples --allow-tracked",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("case_id", nargs="?", help="case id (alias of --id)")
    parser.add_argument("--id", dest="case_id_opt", help="case id, kebab-case")
    parser.add_argument("--title", default=None, help="decision title (may contain quotes)")
    parser.add_argument("--owner", default=None, help="accountable role (default: architecture)")
    parser.add_argument("--out", "--root", dest="out", default="cases",
                        help="output parent directory (default: ./cases)")
    parser.add_argument("--lean", action="store_true",
                        help="also generate lean/ (lakefile, toolchain, Contract.lean, Proof.lean)")
    parser.add_argument("--light", action="store_true",
                        help="generate the lightweight Type2 contract (meta.json + decision.md only; "
                             "no lanes/, certificate or Lean project); exclusive with --lean")
    parser.add_argument("--force", action="store_true", help="replace an existing case directory")
    parser.add_argument(
        "--allow-tracked",
        "--examples",
        dest="allow_tracked",
        action="store_true",
        help="allow writing a maintained example to <repo>/examples/<case-id> (default: refused)",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = _build_parser()
    args = parser.parse_args(argv)
    case_id = _resolve_case_id(parser, args)

    title = args.title if args.title is not None else case_id
    title = title.strip()
    if not title:
        parser.error("--title must not be empty")
    owner = (args.owner or "architecture").strip()
    if not owner:
        parser.error("--owner must not be empty")

    if args.light and args.lean:
        parser.error(
            "--light and --lean are mutually exclusive: the light Type2 contract has no Lean project"
        )

    template_dir = LIGHT_TEMPLATE_DIR if args.light else TEMPLATE_DIR
    if not template_dir.is_dir():
        print(f"ERROR: template directory not found: {template_dir}", file=sys.stderr)
        return 2

    out_dir = Path(args.out).expanduser()
    if not out_dir.is_absolute():
        out_dir = Path.cwd() / out_dir
    out_dir = out_dir.resolve()
    destination = out_dir / case_id

    refusal = _refusal(destination, allow_tracked=args.allow_tracked)
    if refusal:
        print(f"ERROR: {refusal}", file=sys.stderr)
        return 2

    if destination.exists() and not args.force:
        print(
            f"ERROR: target already exists: {destination}\n"
            "  use --force to replace it (the old directory is backed up until the new one is in place)",
            file=sys.stderr,
        )
        return 2

    today = date.today().isoformat()
    try:
        out_dir.mkdir(parents=True, exist_ok=True)
        staging = Path(tempfile.mkdtemp(prefix=f".{case_id}.tmp-", dir=str(out_dir)))
    except OSError as exc:
        print(f"ERROR: cannot create staging directory under {out_dir}: {exc}", file=sys.stderr)
        return 2

    backup: Path | None = None
    try:
        if args.light:
            _write_light_case(
                staging, case_id=case_id, title=title, owner=owner, today=today
            )
            _validate_light_generated(staging, case_id=case_id)
        else:
            _write_case(staging, case_id=case_id, title=title, owner=owner, today=today, lean=args.lean)
            _validate_generated(staging, args.lean)

        if destination.exists():
            backup = destination.with_name(f"{destination.name}.bak-{os.getpid()}")
            if backup.exists():
                shutil.rmtree(backup)
            os.replace(destination, backup)
        os.replace(staging, destination)
    except GenerationError as exc:
        shutil.rmtree(staging, ignore_errors=True)
        if backup is not None and backup.exists() and not destination.exists():
            os.replace(backup, destination)
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    except OSError as exc:
        shutil.rmtree(staging, ignore_errors=True)
        if backup is not None and backup.exists() and not destination.exists():
            os.replace(backup, destination)
        print(f"ERROR: filesystem error while creating {destination}: {exc}", file=sys.stderr)
        return 1

    if backup is not None:
        shutil.rmtree(backup, ignore_errors=True)

    print(f"created case: {destination}")
    print("html slot: html/ (auto-generated and strictly validated by scripts/check.sh --case <case>)")
    if args.light:
        print("files: 2")
        print("mode: light")
        script = Path(__file__).resolve().parent / "check.sh"
        print(f"next: {shlex.quote(str(script))} --case {shlex.quote(str(destination))}")
        return 0

    count = len(CASE_FILES) + (len(LEAN_ARTIFACTS) if args.lean else 0)
    print(f"files: {count}")
    # 用绝对路径：从 case 目录里用相对路径调脚本会找不到（README/FAQ 已写明），
    # 这里直接给可直接粘贴的命令。
    check_case = Path(__file__).resolve().parent / "check_case.py"
    print("next:")
    print(f"  python3 {shlex.quote(str(check_case))} --case {shlex.quote(str(destination))}")
    if args.lean:
        print(f"  python3 {shlex.quote(str(check_case))} --case {shlex.quote(str(destination))} --lean")
        print('  # Lean: `source "$HOME/.elan/env"` 或 export LEAN_TOOLCHAIN_BIN=<toolchain>/bin')
        print(f"  # 手动构建：cd {destination}/lean && \\")
        print('  #   "$LEAN_TOOLCHAIN_BIN/lake" build   # elan shim 可能挂起，优先直连')
    return 0


if __name__ == "__main__":
    sys.exit(main())
