# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[Unreleased]: https://github.com/OWNER/lean-security-architecture/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/OWNER/lean-security-architecture/releases/tag/v0.1.0
