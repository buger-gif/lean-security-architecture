#!/usr/bin/env python3
"""Negative tests for the Lean axiom audit (no repository files are modified).

Usage:
    python3 tests/run_negative.py [--repo <dir>]

Scenarios (all executed against throw-away copies of the repository assets):
  1. Baseline: unmodified assets/lean must pass `gen_axiom_audit.py --check`.
  2. Axiom backdoor: tests/negative/cheat_axiom.lean copied into the temporary
     assets/lean must make the audit fail.
  3. `sorry` cheat: tests/negative/cheat_sorry.lean copied into the temporary
     assets/lean must make the audit fail (static scan / lake env lean).
  4. Repository assets/lean is byte-identical before and after the run.
  5. A light case (--light, 2-file contract) with claim_status=proved must fail
     check_case.py: the light contract can only claim conditional/unknown.
  6. A light case with decision_grade=S must fail check_case.py: light cases
     never carry an S-grade decision.
  7. A full case with lean_proof=null and decision_grade=A must fail
     check_case.py: no Lean model cannot be graded A/S.
  8. A --lean case with claim_status=refuted but decision_grade=A must fail
     check_case.py (refuted requires grade C and decision no-go/defer).

Exit codes: 0 = all scenarios passed, 1 = failure.
"""

from __future__ import annotations

import argparse
import filecmp
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    from lean_env import LeanEnvError, resolve_lean_env
except ImportError:  # running as a plain script from another cwd
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
    try:
        from lean_env import LeanEnvError, resolve_lean_env
    except ImportError:  # pragma: no cover - only when the checkout is incomplete
        LeanEnvError = RuntimeError  # type: ignore[assignment,misc]

        def resolve_lean_env(*_args, **_kwargs):  # type: ignore[misc]
            raise LeanEnvError("scripts/lean_env.py is missing from this checkout")

FAIL = "FAIL"
PASS = "PASS"
WHITELIST = {"propext", "Classical.choice", "Quot.sound"}


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def tree_hashes(root: Path) -> dict[str, str]:
    hashes: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if path.is_file():
            hashes[path.relative_to(root).as_posix()] = sha256_file(path)
    return hashes


def copy_audit_assets(repo: Path, copy_root: Path) -> None:
    """Copy assets/lean plus the audit script into a throw-away repository root."""
    shutil.copytree(
        repo / "assets" / "lean",
        copy_root / "assets" / "lean",
        ignore=shutil.ignore_patterns(".lake", "__pycache__", "*.olean", "*.ilean"),
    )
    scripts_dir = copy_root / "scripts"
    scripts_dir.mkdir(exist_ok=True)
    shutil.copyfile(repo / "scripts" / "gen_axiom_audit.py", scripts_dir / "gen_axiom_audit.py")
    # gen_axiom_audit.py imports the shared toolchain resolver from a sibling file.
    shutil.copyfile(repo / "scripts" / "lean_env.py", scripts_dir / "lean_env.py")


def run_audit(repo_copy: Path) -> subprocess.CompletedProcess[str]:
    script = repo_copy / "scripts" / "gen_axiom_audit.py"
    return subprocess.run(
        [sys.executable, str(script), "--check"],
        cwd=str(repo_copy),
        capture_output=True,
        text=True,
    )


def run_lean_file(lean_dir: Path, file_path: Path) -> subprocess.CompletedProcess[str] | None:
    """Return `lake env lean <file>` result, or None when Lean is unavailable."""
    try:
        env = resolve_lean_env(lean_dir)
    except LeanEnvError:
        return None
    return subprocess.run(
        [env.lake, "env", "lean", str(file_path)],
        cwd=str(lean_dir),
        capture_output=True,
        text=True,
        env=env.subprocess_env(),
    )


def run_python(script: Path, arguments: list[str], cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    """Run a repository script with the current interpreter (PATH-independent)."""
    return subprocess.run(
        [sys.executable, str(script), *arguments],
        cwd=str(cwd) if cwd is not None else None,
        capture_output=True,
        text=True,
    )


def scaffold_case(repo: Path, out_dir: Path, case_id: str, *extra: str) -> Path:
    """Create a throw-away case with scripts/new_case.py; return its directory."""
    result = run_python(
        repo / "scripts" / "new_case.py",
        ["--id", case_id, "--title", f"negative {case_id}", "--owner", "negative",
         "--out", str(out_dir), *extra],
    )
    case_dir = out_dir / case_id
    if result.returncode != 0 or not case_dir.is_dir():
        raise RuntimeError(
            "new_case.py failed for " + case_id + ": "
            + (result.stderr or result.stdout).strip()[-500:]
        )
    return case_dir


def read_meta(case_dir: Path) -> dict:
    return json.loads((case_dir / "meta.json").read_text(encoding="utf-8"))


def write_meta(case_dir: Path, meta: dict) -> None:
    (case_dir / "meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def mutate_meta(case_dir: Path, **updates: object) -> None:
    """Change fields in a copied case; keep case_id equal to the copy's name."""
    meta = read_meta(case_dir)
    meta.update(updates)
    meta["case_id"] = case_dir.name
    write_meta(case_dir, meta)


def axiom_names_from_output(output: str) -> set[str]:
    names: set[str] = set()
    marker = "depends on axioms: ["
    for line in output.splitlines():
        index = line.find(marker)
        if index == -1:
            continue
        payload = line[index + len(marker):]
        closing = payload.find("]")
        if closing != -1:
            payload = payload[:closing]
        for name in payload.split(","):
            name = name.strip()
            if name:
                names.add(name)
    return names


class Reporter:
    def __init__(self) -> None:
        self.failures = 0
        self.skips = 0

    def line(self, status: str, message: str) -> None:
        if status == FAIL:
            self.failures += 1
        if status == "SKIP":
            self.skips += 1
        print(f"{status}: {message}")

    def check(self, condition: bool, name: str, detail: str = "") -> None:
        if condition:
            self.line(PASS, name)
        else:
            self.line(FAIL, name + (f" ({detail})" if detail else ""))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Negative tests for the Lean axiom audit")
    parser.add_argument("--repo", default=None, help="repository root (default: parent of tests/)")
    args = parser.parse_args(argv)

    repo = Path(args.repo).resolve() if args.repo else Path(__file__).resolve().parent.parent
    repo = repo.resolve()
    reporter = Reporter()

    audit_script = repo / "scripts" / "gen_axiom_audit.py"
    negatives = repo / "tests" / "negative"
    lean_assets = repo / "assets" / "lean"
    for required in (audit_script, negatives / "cheat_axiom.lean", negatives / "cheat_sorry.lean"):
        if not required.exists():
            reporter.line(FAIL, f"required file is missing: {required.relative_to(repo)}")
    if reporter.failures:
        return 1

    before = tree_hashes(lean_assets)

    with tempfile.TemporaryDirectory(prefix="negative-audit-") as temporary:
        temporary_path = Path(temporary)
        baseline = temporary_path / "baseline"
        baseline.mkdir()

        # scenario 1: pristine assets must pass the audit
        copy_audit_assets(repo, baseline)
        result = run_audit(baseline)
        reporter.check(
            result.returncode == 0,
            "baseline assets/lean passes gen_axiom_audit.py --check",
            f"exit={result.returncode} stderr={(result.stderr or result.stdout).strip()[-300:]}",
        )

        # scenario 2: axiom backdoor must be rejected
        axiom_copy = temporary_path / "axiom"
        axiom_copy.mkdir()
        copy_audit_assets(repo, axiom_copy)
        shutil.copyfile(negatives / "cheat_axiom.lean", axiom_copy / "assets" / "lean" / "cheat_axiom.lean")
        result = run_audit(axiom_copy)
        reporter.check(
            result.returncode != 0,
            "cheat_axiom.lean makes gen_axiom_audit.py --check fail",
            f"exit={result.returncode}",
        )
        lean_result = run_lean_file(axiom_copy / "assets" / "lean", axiom_copy / "assets" / "lean" / "cheat_axiom.lean")
        if lean_result is None:
            reporter.line("SKIP", "lake unavailable: skipping compiled axiom-set assertion for cheat_axiom.lean")
        else:
            axioms = axiom_names_from_output(lean_result.stdout + lean_result.stderr)
            unexpected = axioms - WHITELIST
            reporter.check(
                bool(axioms) and bool(unexpected),
                "cheat_axiom.lean compiled axiom set leaves the whitelist",
                f"axioms={sorted(axioms)}",
            )

        # scenario 3: sorry cheat must be rejected (static scan, plus compiled fallback)
        sorry_copy = temporary_path / "sorry"
        sorry_copy.mkdir()
        copy_audit_assets(repo, sorry_copy)
        shutil.copyfile(negatives / "cheat_sorry.lean", sorry_copy / "assets" / "lean" / "cheat_sorry.lean")
        result = run_audit(sorry_copy)
        reporter.check(
            result.returncode != 0,
            "cheat_sorry.lean makes gen_axiom_audit.py --check fail (static scan)",
            f"exit={result.returncode}",
        )
        lean_result = run_lean_file(sorry_copy / "assets" / "lean", sorry_copy / "assets" / "lean" / "cheat_sorry.lean")
        if lean_result is None:
            reporter.line("SKIP", "lake unavailable: skipping compiled axioms assertion for cheat_sorry.lean")
        else:
            combined = lean_result.stdout + lean_result.stderr
            axioms = axiom_names_from_output(combined)
            reporter.check(
                "sorryAx" in axioms or "uses 'sorry'" in combined,
                "cheat_sorry.lean reports sorryAx when compiled",
                f"axioms={sorted(axioms)} exit={lean_result.returncode}",
            )

    # scenario 4: the repository was not modified by the test run
    after = tree_hashes(lean_assets)
    reporter.check(
        before == after,
        "repository assets/lean is unchanged by negative tests",
        "files added/removed/modified",
    )

    # scenarios 5-8: check_case.py semantic rejections (throw-away case copies)
    check_case = repo / "scripts" / "check_case.py"
    with tempfile.TemporaryDirectory(prefix="negative-case-") as temporary:
        temporary_path = Path(temporary)

        def check_rejected(case_dir: Path, expected: str, name: str, *extra: str) -> None:
            result = run_python(check_case, ["--case", str(case_dir), *extra])
            combined = (result.stdout or "") + (result.stderr or "")
            reporter.check(
                result.returncode != 0 and expected in combined,
                name,
                f"exit={result.returncode} expected={expected!r}",
            )

        # scenario 5: a light case cannot claim "proved"
        light_source = scaffold_case(repo, temporary_path / "light-src", "light-claim", "--light")
        reporter.check(
            (light_source / "html" / ".gitkeep").is_file(),
            "new_case.py reserves the empty html/ report slot (light)",
        )
        light_proved = temporary_path / "light-claim-proved"
        shutil.copytree(light_source, light_proved)
        mutate_meta(light_proved, claim_status="proved")
        check_rejected(
            light_proved,
            "light case claim_status is conditional/unknown",
            "light case with claim_status=proved is rejected",
        )

        # scenario 6: a light case cannot carry an S-grade decision
        light_grade = temporary_path / "light-claim-grade-a"
        shutil.copytree(light_source, light_grade)
        mutate_meta(light_grade, decision_grade="S")
        check_rejected(
            light_grade,
            "light case decision_grade is not S",
            "light case with decision_grade=S is rejected",
        )

        # scenario 7: no Lean model => no A/S grade
        full_source = scaffold_case(repo, temporary_path / "full-src", "full-no-model")
        reporter.check(
            (full_source / "html" / ".gitkeep").is_file(),
            "new_case.py reserves the empty html/ report slot (full)",
        )
        render = repo / "scripts" / "render_case_report.py"
        result = run_python(render, ["--case-dir", str(full_source)])
        page = full_source / "html" / "index.html"
        reporter.check(
            result.returncode == 0
            and page.is_file()
            and 'href="../decision.md"' in page.read_text(encoding="utf-8"),
            "render_case_report.py --case-dir writes <case>/html/index.html",
            f"exit={result.returncode}",
        )
        result = run_python(render, ["--case-dir", str(full_source), "--check"])
        reporter.check(
            result.returncode == 0,
            "local HTML report passes --check",
            f"exit={result.returncode}",
        )
        full_copy = temporary_path / "full-no-model-copy"
        shutil.copytree(full_source, full_copy)
        mutate_meta(
            full_copy,
            lean_proof=None,
            claim_status="conditional",
            decision="go-with-controls",
            decision_grade="A",
        )
        check_rejected(
            full_copy,
            "no model => no A/S grade",
            "full case with lean_proof=null and decision_grade=A is rejected",
        )

        # scenario 8: refuted requires grade C and decision no-go/defer
        lean_source = scaffold_case(repo, temporary_path / "lean-src", "lean-refuted", "--lean")
        lean_copy = temporary_path / "lean-refuted-case"
        shutil.copytree(lean_source, lean_copy)
        mutate_meta(
            lean_copy,
            claim_status="refuted",
            decision="go-with-controls",
            decision_grade="A",
            lean_proof=True,
        )
        check_rejected(
            lean_copy,
            "claim_status=refuted requires decision_grade=C",
            "--lean case with claim_status=refuted but decision_grade=A is rejected",
            "--no-lean",
        )

    if reporter.failures:
        print(f"FAILED: {reporter.failures} negative test(s) failed", file=sys.stderr)
        return 1
    skipped = f" ({reporter.skips} skipped)" if reporter.skips else ""
    print(f"OK: negative tests passed{skipped}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
