#!/usr/bin/env python3
"""Compute and enforce k8s escape-vector coverage for a case.

Usage:
    python3 scripts/coverage.py --case <case-dir> [--vectors <yaml>]
    python3 scripts/coverage.py --check [--case <case-dir>] [--vectors <yaml>]

The vector list is parsed from assets/vectors/k8s-escape.yaml with a small
line-oriented parser (no PyYAML dependency):
  * the file must declare `version: "<semver>"` and a top-level `vectors:` list;
  * each `- id:` item starts a vector; keys `modeled` (true/false),
    `modeled_by`, `reason`, `source`, `name` are read from the item body.
The SHA-256 of the raw file bytes is printed so proof certificates can cite it.

`--check` fails when:
  * the vector file is missing or malformed;
  * case meta.coverage.modeled/total disagree with the vector file;
  * case meta.coverage.vectors does not point at the scanned file;
  * coverage < 100% while decision_grade is A (a fixed policy rule).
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
    if coverage.get("vectors") is None and (modeled, total) == (0, 0):
        # Explicit "not measured" state: never rendered as 100%, never compared
        # against the shipped vector list.
        return [], False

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

    decision_grade = meta.get("decision_grade")
    if decision_grade == "A" and data.total and data.modeled < data.total:
        errors.append(
            f"{case_dir}: decision_grade is A while coverage is "
            f"{data.modeled}/{data.total} (<100%); grade A requires full coverage"
        )
    return errors, True


def print_report(case_dir: Path | None, data: VectorData) -> None:
    percent = data.percent()
    label = f"{_relative_display(case_dir)}: " if case_dir else ""
    print(f"{label}coverage: {data.modeled}/{data.total} ({percent:.1f}%)")
    print(f"vectors: {_relative_display(data.path)} (version {data.version})")
    print(f"vectors_sha256: {data.digest}")
    unmodeled = data.unmodeled
    if unmodeled:
        print(f"out_of_scope: {len(unmodeled)} vector(s)")
        for vector in unmodeled:
            name = f" ({vector.name})" if vector.name else ""
            reason = ""
            if vector.reason:
                reason = vector.reason if len(vector.reason) <= 80 else vector.reason[:77] + "..."
                reason = f" - {reason}"
            print(f"  - {vector.vector_id}{name}{reason}")
    else:
        print("out_of_scope: none")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="k8s escape-vector coverage checker")
    parser.add_argument("--case", default=None, help="case directory to check")
    parser.add_argument("--vectors", default=None, help=f"vector YAML (default: {DEFAULT_VECTORS})")
    parser.add_argument("--check", action="store_true", help="assert case meta agrees with vectors")
    args = parser.parse_args(argv)

    vectors_path = resolve_vectors(args.vectors)
    try:
        data = parse_vectors(vectors_path)
    except CoverageError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    if not args.check:
        case_dir = Path(args.case).resolve() if args.case else None
        print_report(case_dir, data)
        return 0

    cases = resolve_cases(args.case)
    if not cases:
        print(
            "FAIL: --check found no case to verify "
            "(pass --case <dir> or create examples/*/meta.json)",
            file=sys.stderr,
        )
        return 1
    failures: list[str] = []
    measured = 0
    unmeasured: list[Path] = []
    for case_dir in cases:
        errors, is_measured = check_case(case_dir, data)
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