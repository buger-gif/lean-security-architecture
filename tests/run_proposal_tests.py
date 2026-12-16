#!/usr/bin/env python3
"""Snapshot tests for ``scripts/check_proposal.py``.

Each fixture under ``tests/fixtures/proposal/`` declares its expected outcome
in an HTML comment::

    <!-- expect: pass -->
    <!-- expect: fail: 翻转条件 -->

A pass fixture must exit 0.  A fail fixture must exit 1 **and** mention the
stated reason on stderr, so a fixture cannot silently start failing for an
unrelated reason (e.g. a broken table parser).

Usage: python3 tests/run_proposal_tests.py
Exit codes: 0 all fixtures match, 1 mismatch, 2 usage or IO error.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHECKER = ROOT / "scripts" / "check_proposal.py"
FIXTURES = Path(__file__).resolve().parent / "fixtures" / "proposal"
EXPECT_RE = re.compile(r"<!--\s*expect:\s*(pass|fail)\s*(?::\s*(.+?))?\s*-->", re.IGNORECASE)


def _expectation(path: Path, text: str) -> tuple[str, str]:
    match = EXPECT_RE.search(text)
    if match is None:
        raise SystemExit(f"error: {path} has no <!-- expect: pass|fail[: reason] --> header")
    return match.group(1).lower(), (match.group(2) or "").strip()


def main() -> int:
    if not CHECKER.is_file():
        print(f"error: checker not found: {CHECKER}", file=sys.stderr)
        return 2
    fixtures = sorted(FIXTURES.glob("*.md"))
    if not fixtures:
        print(f"error: no fixtures under {FIXTURES}", file=sys.stderr)
        return 2

    failures = 0
    for path in fixtures:
        try:
            text = path.read_text(encoding="utf-8")
        except OSError as exc:
            print(f"FAIL: {path.name}: cannot read: {exc}", file=sys.stderr)
            failures += 1
            continue
        kind, reason = _expectation(path, text)
        proc = subprocess.run(
            [sys.executable, str(CHECKER), str(path)],
            capture_output=True,
            text=True,
        )
        if kind == "pass":
            ok = proc.returncode == 0
            detail = "" if ok else (proc.stderr.strip().splitlines() or ["no stderr"])[0]
        else:
            ok = proc.returncode == 1 and reason in proc.stderr
            if proc.returncode != 1:
                detail = f"expected exit 1, got {proc.returncode}"
            elif reason not in proc.stderr:
                detail = f"failed for the wrong reason (missing {reason!r})"
            else:
                detail = ""
        print(f"{'PASS' if ok else 'FAIL'}: {path.name} (expect {kind}{': ' + reason if reason else ''})")
        if not ok:
            failures += 1
            print(f"  {detail}", file=sys.stderr)
            if proc.stdout:
                print(proc.stdout, file=sys.stderr, end="")
            if proc.stderr:
                print(proc.stderr, file=sys.stderr, end="")

    if failures:
        print(f"FAILED: {failures}/{len(fixtures)} fixture(s) did not match their expectation", file=sys.stderr)
        return 1
    print(f"OK: {len(fixtures)} proposal fixture(s) matched their expectation")
    return 0


if __name__ == "__main__":
    sys.exit(main())
