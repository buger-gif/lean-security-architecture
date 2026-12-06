#!/usr/bin/env python3
"""Compute and enforce k8s escape-vector coverage for a case.

Usage:
    python3 scripts/coverage.py --case <case-dir> [--vectors <yaml>]
    python3 scripts/coverage.py --check [--case <case-dir>] [--vectors <yaml>]
    python3 scripts/coverage.py --update-vectors-sha   # 审核 diff 后更新钉死的 SHA-256

The vector list is parsed from assets/vectors/k8s-escape.yaml with a small
line-oriented parser (no PyYAML dependency):
  * the file must declare `version: "<semver>"` and a top-level `vectors:` list;
  * each `- id:` item starts a vector; keys `modeled` (true/false),
    `modeled_by`, `reason`, `source`, `name` are read from the item body.
The SHA-256 of the raw file bytes is printed so proof certificates can cite it.

不可自证约束（防"删向量降口径"）：

* 默认向量清单的 SHA-256 钉死在 `EXPECTED_VECTORS_SHA256`。`--check` 先比对
  哈希；不一致直接失败，并提示审核 diff 后运行 `--update-vectors-sha`
  更新常量（更新动作必须 diff 审阅），防止"把 18 条删成 6 条再宣称 6/6"。
* `decision_grade == "S"` 要求：`coverage.measured == true`、
  `modeled == total > 0`、`out_of_scope == []`；任何 `out_of_scope` 存在时
  等级最高 A，若 meta 仍写 S 即失败。
* `out_of_scope` 中每一项都必须能在向量清单里找到对应 id，且该条
  `modeled: false`；对象形式还必须包含非空的 `id/reason/owner/due`
  （字符串形式兼容旧数据，只校验 id，并提示补齐字段）。
* `modeled: true` 的向量若声明了 `modeled_by`，其构造子名必须出现在
  `assets/lean/Scenarios/K8sAdmission.lean` 的 `inductive EscapeVector`
  构造子集合中（防止把 modeled_by 改成不存在的 Lean 构造子）。

`--check` 失败项：
  * 默认向量文件哈希与钉死值不一致；
  * 向量文件缺失/格式错误/`modeled_by` 指向不存在的构造子；
  * case meta.coverage.modeled/total 与向量文件不一致；
  * case meta.coverage.vectors 未指向扫描的文件；
  * `out_of_scope` 条目非法（id 不存在、指向 modeled:true、对象缺字段）；
  * `decision_grade == "S"` 但不满足上述 S 档口径（measured/全覆盖/无 out_of_scope）。
Without --case, every `<repo>/examples/*/meta.json` and `<repo>/cases/*/meta.json`
is checked; if no case exists it fails instead of passing silently.

Exit codes: 0 = OK, 1 = mismatch, 2 = usage error.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_VECTORS = "assets/vectors/k8s-escape.yaml"
#: 默认向量清单的 SHA-256（钉死，防止"删向量降口径"）。更新必须审阅 diff：
#: python3 scripts/coverage.py --update-vectors-sha
EXPECTED_VECTORS_SHA256 = "b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4"
#: `modeled_by` 构造子的权威来源：EscapeVector 归纳类型。
ESCAPE_MODEL_FILE = "assets/lean/Scenarios/K8sAdmission.lean"
ESCAPE_INDUCTIVE_NAME = "EscapeVector"
OUT_OF_SCOPE_REQUIRED_FIELDS = ("id", "reason", "owner", "due")

VERSION_RE = re.compile(r'^\s{0,2}version\s*:\s*(.+?)\s*$')
ITEM_RE = re.compile(r"^\s{2,}-\s+id\s*:\s*(.+?)\s*$")
KEY_RE = re.compile(r"^\s{4,}([A-Za-z_][A-Za-z0-9_-]*)\s*:\s*(.*?)\s*$")
TOP_KEY_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_-]*)\s*:\s*(.*?)\s*$")


class CoverageError(Exception):
    """Problem with the vector file itself (not a case mismatch)."""


@dataclass
class Vector:
    vector_id: str
    name: str
    modeled: bool
    modeled_by: str | None
    reason: str
    source: str


@dataclass
class VectorData:
    path: Path
    version: str
    vectors: list[Vector]

    @property
    def total(self) -> int:
        return len(self.vectors)

    @property
    def modeled(self) -> int:
        return sum(1 for vector in self.vectors if vector.modeled)

    @property
    def unmodeled(self) -> list[Vector]:
        return [vector for vector in self.vectors if not vector.modeled]

    def percent(self) -> float:
        return 100.0 * self.modeled / self.total if self.total else 0.0

    @property
    def digest(self) -> str:
        return hashlib.sha256(self.path.read_bytes()).hexdigest()


def _strip_quotes(value: str) -> str:
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in {'"', "'"}:
        return value[1:-1]
    return value


def _strip_comment(value: str) -> str:
    """Drop a trailing ` # comment` that is not inside quotes."""
    quote: str | None = None
    for index, character in enumerate(value):
        if quote:
            if character == quote:
                quote = None
            continue
        if character in {'"', "'"}:
            quote = character
            continue
        if character == "#" and (index == 0 or value[index - 1] in " \t"):
            return value[:index].strip()
    return value.strip()


def parse_vectors(path: Path) -> VectorData:
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        raise CoverageError(f"cannot read vector file {path}: {exc}") from exc

    version: str | None = None
    seen_vectors_key = False
    raw_items: list[dict[str, str]] = []
    current: dict[str, str] | None = None
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        top = TOP_KEY_RE.match(line)
        item = ITEM_RE.match(line)
        if item is not None:
            current = {"id": _strip_quotes(_strip_comment(item.group(1)))}
            raw_items.append(current)
            continue
        key = KEY_RE.match(line)
        if key is not None and current is not None:
            current[key.group(1)] = _strip_quotes(_strip_comment(key.group(2)))
            continue
        if top is not None and not line.startswith(" "):
            name = top.group(1)
            value = _strip_quotes(_strip_comment(top.group(2)))
            if name == "version":
                version = value
            elif name == "vectors":
                seen_vectors_key = True
                current = None

    if version is None:
        raise CoverageError(f"{path}: missing top-level 'version' key")
    if not seen_vectors_key:
        raise CoverageError(f"{path}: missing top-level 'vectors' key")
    if not raw_items:
        raise CoverageError(f"{path}: no vectors found under 'vectors:'")

    vectors: list[Vector] = []
    seen_ids: set[str] = set()
    for item in raw_items:
        vector_id = item.get("id", "")
        if not vector_id:
            raise CoverageError(f"{path}: vector entry without an id")
        if vector_id in seen_ids:
            raise CoverageError(f"{path}: duplicate vector id {vector_id!r}")
        seen_ids.add(vector_id)
        modeled_text = item.get("modeled", "").lower()
        if modeled_text not in {"true", "false"}:
            raise CoverageError(
                f"{path}: vector {vector_id!r} must declare modeled: true|false"
            )
        modeled = modeled_text == "true"
        vectors.append(
            Vector(
                vector_id=vector_id,
                name=item.get("name", ""),
                modeled=modeled,
                modeled_by=item.get("modeled_by"),
                reason=item.get("reason", ""),
                source=item.get("source", ""),
            )
        )
    return VectorData(path=path, version=version, vectors=vectors)


# --------------------------------------------------------------------------- #
# 默认向量清单哈希钉死
# --------------------------------------------------------------------------- #
def is_default_vectors(path: Path) -> bool:
    return path.resolve() == (REPO_ROOT / DEFAULT_VECTORS).resolve()


def verify_vectors_pin(data: VectorData) -> list[str]:
    """默认向量清单必须与钉死的 SHA-256 一致；返回错误列表。"""
    if not is_default_vectors(data.path):
        return []
    actual = data.digest
    if actual == EXPECTED_VECTORS_SHA256:
        return []
    return [
        f"默认向量清单 {_relative_display(data.path)} 的 SHA-256 与钉死值不一致：\n"
        f"  期望: {EXPECTED_VECTORS_SHA256}\n"
        f"  实际: {actual}\n"
        "  若确为有意修改，审核 diff 后运行 "
        "`python3 scripts/coverage.py --update-vectors-sha` 更新常量并提交"
    ]


def update_vectors_sha() -> int:
    vectors_path = REPO_ROOT / DEFAULT_VECTORS
    if not vectors_path.is_file():
        print(f"FAIL: 找不到 {DEFAULT_VECTORS}", file=sys.stderr)
        return 1
    actual = hashlib.sha256(vectors_path.read_bytes()).hexdigest()
    source_path = Path(__file__).resolve()
    source = source_path.read_text(encoding="utf-8")
    pattern = re.compile(r'(?m)^EXPECTED_VECTORS_SHA256 = "[0-9a-f]{64}"$')
    matches = pattern.findall(source)
    if len(matches) != 1:
        print(
            "FAIL: scripts/coverage.py 中 EXPECTED_VECTORS_SHA256 常量不是唯一一行，"
            "拒绝自动改写",
            file=sys.stderr,
        )
        return 1
    if matches[0] == f'EXPECTED_VECTORS_SHA256 = "{actual}"':
        print(f"OK: EXPECTED_VECTORS_SHA256 已是最新（{actual}）")
        return 0
    print(
        "警告: 正在更新钉死的向量清单哈希（必须审阅 diff 后提交）：\n"
        f"  旧: {matches[0]}\n  新: EXPECTED_VECTORS_SHA256 = \"{actual}\"",
        file=sys.stderr,
    )
    source_path.write_text(
        pattern.sub(f'EXPECTED_VECTORS_SHA256 = "{actual}"', source, count=1),
        encoding="utf-8",
    )
    print(f"OK: 已更新 {_relative_display(source_path)}（{actual}）")
    return 0


# --------------------------------------------------------------------------- #
# modeled_by 必须指向真实 Lean 构造子
# --------------------------------------------------------------------------- #
def parse_escape_constructors() -> set[str] | None:
    """从 K8sAdmission.lean 静态解析 `inductive EscapeVector where` 的构造子集合。

    返回 None 表示模型文件不存在（无法校验 modeled_by）。
    """
    path = REPO_ROOT / ESCAPE_MODEL_FILE
    if not path.is_file():
        return None
    text = path.read_text(encoding="utf-8")
    match = re.search(
        rf"(?m)^(?:[ \t]*@\[[^\n]*\][ \t]*\n[ \t]*)*"
        rf"(?:private[ \t]+|protected[ \t]+|noncomputable[ \t]+)*"
        rf"inductive[ \t]+{re.escape(ESCAPE_INDUCTIVE_NAME)}\b",
        text,
    )
    if match is None:
        raise CoverageError(
            f"{_relative_display(path)}: 找不到 `inductive {ESCAPE_INDUCTIVE_NAME}` 定义"
        )
    body_lines: list[str] = []
    seen_where = False
    for line in text[match.end():].splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        if not seen_where:
            # `inductive EscapeVector where`：where 可能出现在同一行或下一行。
            if stripped == "where":
                seen_where = True
                continue
            if stripped.startswith(("|", "deriving")):
                seen_where = True
            else:
                continue
        if stripped.startswith(("|", "deriving")):
            body_lines.append(stripped)
            continue
        break
    constructors: set[str] = set()
    for line in body_lines:
        if not line.startswith("|"):
            continue
        match_ctor = re.match(r"\|\s*([A-Za-z_][\w']*)", line)
        if match_ctor is not None:
            constructors.add(match_ctor.group(1))
    if not constructors:
        raise CoverageError(
            f"{_relative_display(path)}: `inductive {ESCAPE_INDUCTIVE_NAME}` "
            "没有解析到任何构造子"
        )
    return constructors


def modeled_by_constructor(modeled_by: str) -> str:
    """`EscapeVector.privileged` / `privileged` -> `privileged`（取最后一段）。"""
    return modeled_by.strip().split(".")[-1]


def verify_modeled_by(data: VectorData) -> list[str]:
    errors: list[str] = []
    with_by = [vector for vector in data.vectors if vector.modeled and vector.modeled_by]
    if not with_by:
        return errors
    constructors = parse_escape_constructors()
    if constructors is None:
        return [
            f"向量清单声明了 modeled_by，但找不到模型文件 {ESCAPE_MODEL_FILE}，"
            "无法校验构造子是否存在"
        ]
    for vector in with_by:
        constructor = modeled_by_constructor(vector.modeled_by or "")
        if constructor not in constructors:
            errors.append(
                f"{_relative_display(data.path)}: 向量 {vector.vector_id!r} 的 "
                f"modeled_by={vector.modeled_by!r} 不是 "
                f"{ESCAPE_MODEL_FILE} 中 {ESCAPE_INDUCTIVE_NAME} 的构造子"
                f"（现有：{', '.join(sorted(constructors))}）"
            )
    return errors


# --------------------------------------------------------------------------- #
# case 校验
# --------------------------------------------------------------------------- #
def resolve_vectors(value: str | None) -> Path:
    candidate = Path(value) if value else REPO_ROOT / DEFAULT_VECTORS
    if not candidate.is_absolute():
        for base in (Path.cwd(), REPO_ROOT):
            resolved = (base / candidate).resolve()
            if resolved.exists():
                return resolved
        return (REPO_ROOT / candidate).resolve()
    return candidate.resolve()


def resolve_cases(case_arg: str | None) -> list[Path]:
    if case_arg:
        return [Path(case_arg).resolve()]
    cases: list[Path] = []
    for parent in ("examples", "cases"):
        root = REPO_ROOT / parent
        if not root.is_dir():
            continue
        for meta in sorted(root.glob("*/meta.json")):
            cases.append(meta.parent)
    return cases


def _relative_display(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO_ROOT).as_posix()
    except ValueError:
        return str(path)


def load_meta(case_dir: Path) -> dict:
    meta_path = case_dir / "meta.json"
    if not meta_path.is_file():
        raise ValueError(f"{case_dir}: meta.json is missing")
    try:
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        raise ValueError(f"{meta_path}: invalid JSON: {exc}") from exc
    if not isinstance(meta, dict):
        raise ValueError(f"{meta_path}: top-level JSON value must be an object")
    return meta


def _normalize_out_of_scope(raw: object) -> tuple[list[object], list[str]]:
    if raw is None:
        return [], []
    if not isinstance(raw, list):
        return [], ["meta.coverage.out_of_scope must be a list"]
    return list(raw), []


def _check_out_of_scope(
    case_dir: Path, raw: object, data: VectorData
) -> list[str]:
    entries, errors = _normalize_out_of_scope(raw)
    if errors:
        return [f"{case_dir}: {error}" for error in errors]
    vectors_by_id = {vector.vector_id: vector for vector in data.vectors}
    hints: list[str] = []
    for index, entry in enumerate(entries):
        label = f"{case_dir}: meta.coverage.out_of_scope[{index}]"
        if isinstance(entry, str):
            vector_id = entry.strip()
            if not vector_id:
                errors.append(f"{label}: 空字符串不是合法向量 id")
                continue
            hints.append("字符串形式只校验 id")
        elif isinstance(entry, dict):
            vector_id = entry.get("id")
            if not isinstance(vector_id, str) or not vector_id.strip():
                errors.append(f"{label}: 对象缺少非空 id")
                continue
            for field in OUT_OF_SCOPE_REQUIRED_FIELDS:
                value = entry.get(field)
                if not isinstance(value, str) or not value.strip():
                    errors.append(
                        f"{label} (id={vector_id!r}): 缺少非空字段 {field!r}"
                        f"（理论档口径要求记录 reason/owner/due）"
                    )
        else:
            errors.append(f"{label}: 必须是字符串 id 或对象 {{id,reason,owner,due}}")
            continue
        vector = vectors_by_id.get(vector_id)
        if vector is None:
            errors.append(
                f"{label}: 向量 id {vector_id!r} 不在 "
                f"{_relative_display(data.path)} 中"
            )
        elif vector.modeled:
            errors.append(
                f"{label}: 向量 {vector_id!r} 是 modeled: true，不能列入 out_of_scope"
            )
    if hints:
        print(
            f"INFO: {case_dir}: out_of_scope 有 {len(hints)} 条为字符串 id 形式"
            "（仅校验 id 存在）；建议补 reason/owner/due（对象形式）"
        )
    return errors


def check_case(case_dir: Path, data: VectorData) -> tuple[list[str], bool]:
    """Return (errors, measured). measured=False means meta says "not measured"."""
    errors: list[str] = []
    try:
        meta = load_meta(case_dir)
    except ValueError as exc:
        return [str(exc)], True

    coverage = meta.get("coverage")
    if not isinstance(coverage, dict):
        return [f"{case_dir}: meta.coverage is missing or not an object"], True
    modeled = coverage.get("modeled")
    total = coverage.get("total")
    if isinstance(modeled, bool) or not isinstance(modeled, int):
        errors.append(f"{case_dir}: meta.coverage.modeled must be an integer")
    if isinstance(total, bool) or not isinstance(total, int):
        errors.append(f"{case_dir}: meta.coverage.total must be an integer")
    if errors:
        return errors, True

    measured_value = coverage.get("measured")
    measured_missing = "measured" not in coverage
    if measured_missing:
        measured = False
        print(
            f"INFO: {case_dir}: meta.coverage.measured 缺失，按 false 处理"
            "（建议显式补 measured 字段）"
        )
    elif isinstance(measured_value, bool):
        measured = measured_value
    else:
        errors.append(f"{case_dir}: meta.coverage.measured must be a boolean")
        return errors, True

    decision_grade = meta.get("decision_grade")

    if coverage.get("vectors") is None and (modeled, total) == (0, 0):
        # Explicit "not measured" state: never rendered as 100%, never compared
        # against the shipped vector list.
        if decision_grade == "S":
            errors.append(
                f"{case_dir}: decision_grade is S 但 coverage 未测量"
                "（vectors=null 且 modeled/total=0/0）；S 级必须有实测覆盖"
            )
        return errors, False

    if (modeled, total) != (data.modeled, data.total):
        errors.append(
            f"{case_dir}: meta.coverage says {modeled}/{total} but "
            f"{_relative_display(data.path)} has {data.modeled}/{data.total}"
        )

    vectors_ref = coverage.get("vectors")
    if isinstance(vectors_ref, str) and vectors_ref:
        expected = (REPO_ROOT / vectors_ref).resolve()
        if expected != data.path.resolve():
            errors.append(
                f"{case_dir}: meta.coverage.vectors points at {vectors_ref!r}, "
                f"but --vectors resolved to {_relative_display(data.path)}"
            )
    elif (data.modeled, data.total) != (0, 0):
        errors.append(f"{case_dir}: meta.coverage.vectors is required")

    out_of_scope = coverage.get("out_of_scope")
    errors.extend(_check_out_of_scope(case_dir, out_of_scope, data))
    normalized_oos = out_of_scope if isinstance(out_of_scope, list) else []

    if decision_grade == "S":
        if measured is not True:
            errors.append(
                f"{case_dir}: decision_grade is S 但 coverage.measured 不是 true"
            )
        if modeled != total or total <= 0:
            errors.append(
                f"{case_dir}: decision_grade is S 但覆盖不是全覆盖"
                f"（{modeled}/{total}）；S 级要求 modeled==total>0"
            )
        if normalized_oos:
            errors.append(
                f"{case_dir}: decision_grade is S 但 out_of_scope 非空"
                f"（{len(normalized_oos)} 条）；有 out_of_scope 时等级最高 A"
            )
    elif normalized_oos and decision_grade not in {"A", "B", "C"}:
        errors.append(
            f"{case_dir}: 存在 out_of_scope 但 decision_grade={decision_grade!r}，"
            "需要显式降为 A/B/C"
        )
    return errors, measured


def print_report(case_dir: Path | None, data: VectorData) -> None:
    percent = data.percent()
    label = f"{_relative_display(case_dir)}: " if case_dir else ""
    print(f"{label}coverage: {data.modeled}/{data.total} ({percent:.1f}%)")
    print(f"vectors: {_relative_display(data.path)} (version {data.version})")
    print(f"vectors_sha256: {data.digest}")
    if is_default_vectors(data.path):
        state = "OK" if data.digest == EXPECTED_VECTORS_SHA256 else "MISMATCH"
        print(f"vectors_sha256_pinned: {state}")
    unmodeled = data.unmodeled
    if unmodeled:
        print(f"out_of_scope: {len(unmodeled)} vector(s)")
        for vector in unmodeled:
            name = f" ({vector.name})" if vector.name else ""
            modeled_by = f" [{vector.modeled_by}]" if vector.modeled_by else ""
            reason = ""
            if vector.reason:
                reason = vector.reason if len(vector.reason) <= 80 else vector.reason[:77] + "..."
                reason = f" - {reason}"
            print(f"  - {vector.vector_id}{name}{modeled_by}{reason}")
    else:
        print("out_of_scope: none")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="k8s escape-vector coverage checker")
    parser.add_argument("--case", default=None, help="case directory to check")
    parser.add_argument("--vectors", default=None, help=f"vector YAML (default: {DEFAULT_VECTORS})")
    parser.add_argument("--check", action="store_true", help="assert case meta agrees with vectors")
    parser.add_argument(
        "--update-vectors-sha",
        action="store_true",
        help="审核 diff 后更新 EXPECTED_VECTORS_SHA256 常量（仅默认向量清单）",
    )
    args = parser.parse_args(argv)

    if args.update_vectors_sha:
        if args.vectors:
            print(
                "FAIL: --update-vectors-sha 只用于默认向量清单 "
                f"{DEFAULT_VECTORS}，不接受 --vectors",
                file=sys.stderr,
            )
            return 2
        if args.case:
            print("FAIL: --update-vectors-sha 不接受 --case", file=sys.stderr)
            return 2
        return update_vectors_sha()
    vectors_path = resolve_vectors(args.vectors)
    try:
        data = parse_vectors(vectors_path)
        modeled_by_errors = verify_modeled_by(data)
    except CoverageError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    if modeled_by_errors:
        for error in modeled_by_errors:
            print(f"FAIL: {error}", file=sys.stderr)
        print(f"FAILED: coverage（{len(modeled_by_errors)} 个 modeled_by 问题）", file=sys.stderr)
        return 1

    if not args.check:
        case_dir = Path(args.case).resolve() if args.case else None
        if case_dir is not None and args.vectors is None:
            try:
                ref = load_meta(case_dir)["coverage"].get("vectors")
            except (CoverageError, KeyError):
                ref = None
            if isinstance(ref, str) and ref:
                ref_path = (REPO_ROOT / ref).resolve()
                if ref_path != data.path:
                    data = parse_vectors(ref_path)
        print_report(case_dir, data)
        return 0

    failures: list[str] = []
    failures.extend(verify_vectors_pin(data))
    for failure in failures:
        print(f"FAIL: {failure}", file=sys.stderr)

    cases = resolve_cases(args.case)
    if not cases:
        print(
            "FAIL: --check found no case to verify "
            "(pass --case <dir> or create examples/*/meta.json)",
            file=sys.stderr,
        )
        return 1
    measured = 0
    unmeasured: list[Path] = []
    per_case_vectors: dict[Path, VectorData] = {}
    for case_dir in cases:
        case_data = data
        if args.vectors is None:
            try:
                ref = load_meta(case_dir)["coverage"].get("vectors")
            except (CoverageError, KeyError):
                ref = None
            if isinstance(ref, str) and ref:
                ref_path = (REPO_ROOT / ref).resolve()
                if ref_path != data.path:
                    if ref_path not in per_case_vectors:
                        try:
                            per_case_vectors[ref_path] = parse_vectors(ref_path)
                        except CoverageError as exc:
                            failures.append(str(case_dir))
                            print(f"FAIL: {exc}", file=sys.stderr)
                            continue
                    case_data = per_case_vectors[ref_path]
        errors, is_measured = check_case(case_dir, case_data)
        if errors:
            failures.extend(errors)
            for error in errors:
                print(f"FAIL: {error}", file=sys.stderr)
            continue
        if not is_measured:
            unmeasured.append(case_dir)
            print(f"INFO: {_relative_display(case_dir)} coverage not measured (skipped)")
            continue
        measured += 1
        meta = load_meta(case_dir)
        coverage = meta["coverage"]
        print(
            f"OK: {_relative_display(case_dir)} coverage "
            f"{coverage['modeled']}/{coverage['total']} matches vectors"
        )
    if failures:
        print(f"FAILED: coverage --check ({len(failures)} issue(s))", file=sys.stderr)
        return 1
    if measured == 0:
        print(
            f"OK: coverage --check (0 measured, {len(unmeasured)} unmeasured; "
            "no case claims measured coverage)"
        )
    else:
        print(f"OK: coverage --check ({measured} measured, {len(unmeasured)} unmeasured)")
    return 0


if __name__ == "__main__":
    sys.exit(main())