# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed (post-review hardening)

- The default README is now Simplified Chinese (`README.md`); the English
  translation moved to `README.en.md`. Both stay in sync and are link-checked.
- Added a lightweight contract for reversible (Type 2) decisions: `new_case.py
  --light` produces just `meta.json` + `decision.md`, and `check_case.py`
  validates the 2-file contract (six headings, O0 baseline, decision matrix,
  three dimensions, no `proved`/`A`). Quickstarts are now light-first.
- `check_case.py` now enforces semantic consistency: `proved` requires Lean,
  grade `A` requires measured 100% coverage with no out-of-scope vectors,
  `refuted` requires grade `D` and a `no-go`/`defer` decision, and cases without
  Lean cannot be graded above `C`. Empty files and conclusion cards placed after
  section 1 are rejected. `--lean` fails with an actionable message when Lean is
  not installed.
- `gen_axiom_audit.py` now parses `#print axioms` output, enforces the axiom
  whitelist, forbids `sorry`/`admit`/`axiom`/`#eval`/`IO` in sources, and
  records theorem statements in `assets/lean/statements.lock` so silently
  weakened statements fail the audit. The audit runs on the kit and on every
  example/case Lean project.
- `check.sh --full` snapshots protected files before and after Lean builds to
  detect build-time tampering, and keeps scanning secrets inside fenced code.
- `coverage.py` pins the shipped vector inventory by SHA-256 and rejects `A`
  for unmeasured or partially covered decisions.
- `build_release.py` requires a clean tracked tree, uses `git ls-files` as the
  archive manifest, and refuses symlinks and credential-like files.
- Documentation: unified the three result dimensions (`claim_status`,
  `decision`, `deficit`), redefined decision grades A–D as decision grades rather
  than truth values, fixed Type 1/Type 2 semantics, removed layer letters that
  collided with proof strength L0–L3, and rewrote the tenant-isolation
  certificate's five obligations.
- `SKILL.md` gained an "AI-native usage principles" section: the workflow is a
  default path, not a mandatory pipeline; agents scale it to the decision's
  reversibility and risk, and hard gates only guard outward security claims.
- Install docs no longer assume a single host path: per-host matrix, archive
  install, upgrade/uninstall steps, and a release-time maintainer-handle gate.

### Planned

- Host adapters verified for Claude Code, Codex, and Cursor (only DSH is verified
  end to end in 0.1.0).
- Windows support: scripts are POSIX-shell based and untested on Windows; use WSL,
  git-bash, or run the Python scripts directly.
- Code binding (refinement/DRT) to move model evidence from L2 to L3; out of scope
  for 0.1.0.
- Policy translators for common engines (Cedar, OPA/Rego) that map model predicates
  to enforceable configuration.

## [0.1.0] - 2026-12-04

Initial public release.

### Added

- `SKILL.md` — the Agent Skill entry point: scope, inputs/outputs, W0–W5
  workflow, G0–G4 gates, A–D conclusion levels, and file routing.
- `references/` — workflow details, five-line verification lanes, proof
  method, certificate template, review checklist, decision matrix, business
  rules, and Lean patterns.
- `assets/lean/` — a self-contained, dependency-free Lean 4 (v4.36.0) model
  of architectural invariants (`Contract.lean`), business rules
  (`BusinessRules.lean`) and an axiom audit (`Audit.lean`).
- `assets/templates/case/` — case workspace templates (decision brief, threat
  model, assumptions, options, decision matrix, ADR, proof certificate,
  `meta.json`).
- `scripts/new_case.py` — scaffold a new case workspace.
- `scripts/check.sh` — repository self-check (Lean build, axiom audit,
  `sorry` scan, risky-path/secret scan, template and link checks).
- `scripts/check_case.py` — validate a generated case against the skill's
  file inventory and proof-certificate contract.
- `scripts/validate_skill.py`, `scripts/coverage.py`, `scripts/gen_axiom_audit.py`,
  `scripts/build_release.py` — frontmatter/link validation, coverage accounting
  against the shipped vector inventory, full axiom-audit generation, and a
  deterministic release archive.
- `assets/schemas/meta.schema.json` and `assets/vectors/k8s-escape.yaml` —
  machine-readable case metadata schema and the 18-vector escape inventory
  (6 modeled, 12 out of scope with reasons).
- `examples/tenant-isolation/` — a compiling 22-file example case: Lean proof,
  proof certificate, assumption ledger, decision record.
- `examples/k8s-admission/` — a plain-text 18-file example case with measured
  coverage (6/18) and compensating controls for the unmodeled vectors.
- `tests/run_negative.py` — negative tests proving the axiom audit and `sorry`
  scan fail closed.
- MIT license, contribution guide, security policy, code of conduct and CI.

[Unreleased]: https://github.com/buger-gif/lean-security-architecture/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.1.0
