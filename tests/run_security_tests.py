#!/usr/bin/env python3
"""Minimal security regression tests for the repository gates.

Every case damages a temporary copy only; the working tree is never modified.

1. `gen_axiom_audit.py --check --dir` must reject `theorem bad : False := by admit`
   (static forbidden-token scan, the documented axiom-audit promise).
2. `coverage.py --check` must reject a grade-A case that still has
   `out_of_scope` vectors (no self-certified A grade).

Usage: python3 tests/run_security_tests.py
Exit codes: 0 = all PASSED, 1 = a security expectation failed.
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PYTHON = sys.executable
COPY_EXCLUDE = {".git", ".lake", "dist", "__pycache__", "tmp", ".audit"}


def run(command, cwd: Path):
    proc = subprocess.run(
        [str(part) for part in command],
        cwd=str(cwd),
        capture_output=True,
        text=True,
        timeout=600,
    )
    return proc.returncode, (proc.stdout or "") + (proc.stderr or "")


def check_admit_backdoor(work: Path) -> str:
    lean_dir = work / "assets" / "lean"
    shutil.copytree(REPO_ROOT / "assets" / "lean", lean_dir,
                    ignore=shutil.ignore_patterns(*COPY_EXCLUDE))
    with (lean_dir / "Contract.lean").open("a", encoding="utf-8") as handle:
        handle.write("\ntheorem bad_admit : False := by admit\n")
    rc, output = run(
        [PYTHON, "scripts/gen_axiom_audit.py", "--check", "--dir", lean_dir],
        cwd=REPO_ROOT,
    )
    if rc == 0:
        raise AssertionError("gen_axiom_audit.py accepted `by admit`\n" + output)
    if "admit" not in output:
        raise AssertionError("static audit failed without naming the admit token\n" + output)
    return "injected `by admit` → FAIL"


def check_grade_a_out_of_scope(work: Path) -> str:
    case_dir = work / "cases" / "k8s-admission"
    shutil.copytree(REPO_ROOT / "examples" / "k8s-admission", case_dir)
    meta_path = case_dir / "meta.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    meta["decision_grade"] = "A"
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    rc, output = run(
        [PYTHON, "scripts/coverage.py", "--check", "--case", case_dir],
        cwd=REPO_ROOT,
    )
    if rc == 0:
        raise AssertionError("coverage.py accepted grade A with out_of_scope entries\n" + output)
    if "out_of_scope" not in output:
        raise AssertionError("coverage gate failed without explaining out_of_scope\n" + output)
    return "grade A + out_of_scope → FAIL"


def main() -> int:
    work = Path(tempfile.mkdtemp(prefix="lean-security-tests-"))
    failures = 0
    try:
        for name, func in (
            ("axiom audit rejects `by admit`", check_admit_backdoor),
            ("coverage rejects grade A with out_of_scope", check_grade_a_out_of_scope),
        ):
            try:
                detail = func(work)
            except Exception as exc:  # noqa: BLE001 - report any error as FAIL
                failures += 1
                print(f"FAIL {name}")
                print(str(exc))
            else:
                print(f"PASS {name} ({detail})")
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print(f"security tests: {'PASS' if failures == 0 else 'FAIL'} ({2 - failures}/2 passed)")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())