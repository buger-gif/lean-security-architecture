# Lean Security Architecture

[![CI](https://github.com/OWNER/lean-security-architecture/actions/workflows/ci.yml/badge.svg)](https://github.com/OWNER/lean-security-architecture/actions/workflows/ci.yml)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-compatible-4B5563)](SKILL.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Lean](https://img.shields.io/badge/Lean-4.36.0-5E5086)](assets/lean/lean-toolchain)

**Turn a security architecture decision into a reviewable case: an explicit model, a machine-checked Lean 4 argument, an assumption ledger, and a decision record.**

[简体中文](README.zh-CN.md) · [Skill definition](SKILL.md) · [Changelog](CHANGELOG.md) · [Host support](docs/hosts.md)

## Honest positioning

- **Ceiling: L2 (model level).** The Lean model is not bound to production code: there is no refinement proof and no differential random testing. L3 is out of scope.
- **This is not a certification, an audit opinion, or a compliance conclusion.** It does not prove that a system is secure. It produces model-level evidence, with assumptions and coverage stated explicitly.
- **No warranty.** The repository is a methodology plus a small verified model; its validity depends on the model being faithful and the assumptions being true.

What the project does claim: *under model M and assumptions A, proposition P is machine-checked; coverage is k/n; the decision grade is B (conditional).* Every output is phrased this way.

**Contents:** [Why](#why-this-exists) · [What you get](#what-you-get) · [Install](#install) · [Prerequisites](#prerequisites) · [Quickstart](#quickstart-10-minutes) · [Workflow](#workflow-at-a-glance) · [Docs](#documentation-index) · [Examples](#examples) · [Boundaries](#model-boundary-and-non-goals)

## Why this exists

Security architecture reviews usually fail in one of four ways. This repository addresses each with a concrete artifact instead of a process promise.

| Common failure | What this repository does instead |
|---|---|
| The conclusion is a slide: "we discussed it and it is fine" | A case file with claim status, decision, deficits, and a proof certificate whose claims can be falsified |
| An argued invariant ("no cross-tenant writes") is never checked, or is checked only by tests | A Lean 4 model of the invariant, compiled in CI, with an axiom audit and a non-vacuity witness |
| A proof is presented without its assumptions | A 10-column assumption ledger with owner, evidence level, expiry date, and failure consequence |
| The review cannot be repeated or challenged | Every case records options, gates, lane results, evidence pointers, and the exact commands used |

## What you get

A generated case is a self-contained directory (18 files; 22 with `--lean`):

```text
cases/<case-id>/
├── meta.json                  # machine-readable: lane_mode, claim_status, decision, grade
├── decision-brief.md          # W0: question, constraints, owner, kill criteria
├── threat-model.md
├── assumptions.md             # assumption ledger seed
├── decision-matrix.md         # W3: hard constraints first, then weights
├── tradeoff.md
├── adr.md                     # architecture decision record
├── lanes/{logic,attack,evidence,ops,governance}.md
├── options/{O0-status-quo,O1-minimal,O2-target}/option-card.md
├── proof-certificate.md       # 14 fixed sections, conclusion card first
├── review.md
├── decision.md                # one-page decision card
└── lean/                      # only with --lean
    ├── lakefile.toml
    ├── lean-toolchain
    ├── Contract.lean
    └── Proof.lean
```

Every generated file is a template with placeholders; the scaffold replaces the case id, title, owner, and date, and the case validator refuses leftover double-brace placeholders. The full contract is in [SKILL.md](SKILL.md) and [references/meta-schema.md](references/meta-schema.md).

## Install

A skill is a directory with `SKILL.md` at its root. Install means copying the whole repository into the host's skills directory; do not copy `SKILL.md` alone, because `references/`, `assets/`, and `scripts/` are part of the skill.

**Placeholders.** URLs in this file use `OWNER` for the GitHub account or organization that hosts the repository. Replace it before publishing a fork or mirror; [docs/release-checklist.md](docs/release-checklist.md) lists every location.

| Host | User-level directory | Project-level directory | Status |
|---|---|---|---|
| DeepSeek Harness (DSH) | `~/.dsh/skills/` | `.dsh/skills/` | Verified |
| Claude Code | `~/.claude/skills/` | `.claude/skills/` | Expected to work |
| Codex | the skills directory of your Codex version, or reference `SKILL.md` from `AGENTS.md` | same | Expected to work |
| Cursor | `.cursor/skills/` where the host supports it, otherwise add `SKILL.md` to `.cursor/rules` | same | Expected to work |
| Gemini CLI | the skills directory of your Gemini CLI version, or reference `SKILL.md` from `GEMINI.md` | same | Expected to work |
| Copilot / OpenCode / other agents | no native skill loading: add a one-line pointer to `SKILL.md` in the agent instructions (for example `AGENTS.md`) | same | Generic |

Status legend: **Verified** = exercised end to end while preparing this release; **Expected to work** = follows the same directory + `SKILL.md` convention but is not end-to-end tested here; **Generic** = no native skill loading. Details and limitations: [docs/hosts.md](docs/hosts.md).

User-level install (DSH shown; replace the destination with your host's directory):

```bash
git clone https://github.com/OWNER/lean-security-architecture.git
mkdir -p ~/.dsh/skills
cp -R lean-security-architecture ~/.dsh/skills/
```

Project-level install, recommended when a repository pins one version:

```bash
git clone https://github.com/OWNER/lean-security-architecture.git
mkdir -p .claude/skills
cp -R lean-security-architecture .claude/skills/
```

Some hosts also accept a third-party installer (`npx skills add OWNER/lean-security-architecture`); that path is not verified by this repository.

Verify the install: the host lists `lean-security-architecture` as a skill, and the skill directory contains `SKILL.md`, `references/`, `assets/`, and `scripts/` at the same level.

## Prerequisites

| Requirement | Needed for | Without it |
|---|---|---|
| Python 3.9+ | case scaffolding, contract checks, coverage | the scripts do not run; read the templates manually |
| Lean 4.36.0 + elan | machine-checked model (lane V1, L2 evidence) | use `--no-lean`; structure is still validated; the case cannot exceed grade C |
| bash 3.2+ | `scripts/check.sh` | run the Python scripts individually |
| git | cloning and versioning cases | download the archive instead |

Install Lean with elan (the repository pins `leanprover/lean4:v4.36.0` in `lean-toolchain`):

```bash
curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
source "$HOME/.elan/env"
lean --version   # 4.36.0
```

The first `lake build` downloads the pinned toolchain and may take a few minutes. This project has no mathlib dependency.

## Quickstart (10 minutes)

```bash
git clone https://github.com/OWNER/lean-security-architecture.git
cd lean-security-architecture

# 1) Scaffold a case (structure only; no Lean required)
python3 scripts/new_case.py --id tenant-isolation --title "Tenant-isolated object storage" --owner architecture --out ./cases

# 2) Validate the case contract
./scripts/check.sh --case cases/tenant-isolation

# 3) Optional: scaffold and build the Lean proof entry
python3 scripts/new_case.py --id tenant-isolation-lean --title "Tenant-isolated object storage" --owner architecture --out ./cases --lean
(cd cases/tenant-isolation-lean/lean && lake build)

# 4) Repository self-check without a Lean toolchain
./scripts/check.sh --no-lean
```

Expected behavior:

- Step 1 prints `created .../cases/tenant-isolation`, the 18 generated file paths, and a next-step hint.
- Step 2 prints a contract report for the file inventory, `meta.json` fields and enums, leftover placeholders, and the 14 certificate sections. Exit code 0 means pass.
- Step 3 compiles `Contract.lean` and `Proof.lean`; the first run downloads the pinned Lean toolchain.
- Step 4 validates the skill frontmatter, relative links, templates, and repository layout; Lean steps are skipped with an install hint.

Without Lean: step 3 cannot run (`lake` is missing; the scripts print an install hint rather than a bare `command not found`). Run steps 1, 2, and 4 with `--no-lean`. A case without a compiled model keeps `claim_status` at `unknown` or `conditional` and its `decision_grade` at C or below. Install Lean before a Type 1 decision.

## Workflow at a glance

Six stages, five gates. A gate is a review checkpoint; failing it returns to the previous stage.

| Stage | Question | Output | Gate |
|---|---|---|---|
| W0 Intake | What decision is this, and is it worth formalizing? | `decision-brief.md` | G0: question, hard constraints, owner, kill criteria, reversibility, scope |
| W1 Options | Which mechanisms differ materially? | option cards O0–O3 | G1: at least 3 mechanism-different options including baseline O0; falsifiable kill criteria |
| W2 Verification | Where does each option hold or fail? | `lanes/*.md`, `lean/Proof.lean` | G2: per option × lane `pass`/`conditional`/`fail`/`inconclusive` plus an evidence pointer; missing evidence is `inconclusive` |
| W3 Convergence | Which option wins under hard constraints, and why? | `decision-matrix.md`, `tradeoff.md` | G3: elimination reasons, sourced scores, weight sensitivity, dominance check, problem restatement, flip conditions, exceptions |
| W4 Decision and proof | What do we commit to, and on what assumptions? | `adr.md`, `proof-certificate.md`, `decision.md` | G4: conclusion card, 14 sections, grade matching evidence, diagram-to-theorem table, assumption ledger, axiom audit, coverage, residual risk, non-author review |
| W5 Change review | What would invalidate the conclusion? | `review.md` | Triggers: evidence expiry, model or assumption change, incident |

Five verification lanes run inside W2: V1 logic (Lean), V2 attack (counterexamples), V3 evidence (configuration, telemetry, third party), V4 delivery, V5 governance. Execution mode is recorded in `meta.json` as `lane_mode`: `solo`, `team`, or `independent`. A single agent does not run five independent parallel lanes; the mode is recorded honestly and grade A requires non-author verification.

## Repository layout

```text
lean-security-architecture/
├── SKILL.md                       # agent entry point (frontmatter + operating instructions)
├── README.md / README.zh-CN.md
├── LICENSE                        # MIT
├── CHANGELOG.md / CONTRIBUTING.md / CODE_OF_CONDUCT.md / SECURITY.md / CITATION.cff
├── references/                    # loaded on demand, not up front
├── assets/lean/                   # Contract.lean, BusinessRules.lean, Scenarios/, Audit.lean
├── assets/templates/case/         # case templates (18 files, plus lean/ for --lean)
├── assets/vectors/                # k8s-escape.yaml: 18 escape vectors, 6 modeled
├── assets/schemas/                # meta.schema.json
├── scripts/                       # new_case.py, check_case.py, check.sh, and helpers
├── examples/tenant-isolation/     # complete case with a compiling Lean proof
├── tests/negative/                # cheat.lean, empty proof, fake theorem
├── docs/hosts.md, docs/release-checklist.md
├── evals/description-queries.jsonl
└── .github/workflows/ci.yml, release.yml
```

## Documentation index

Load files only when the task needs them; `SKILL.md` contains the routing table and the default reading path.

| Document | Content |
|---|---|
| [references/workflows.md](references/workflows.md) | W0–W5 details, entry types I1–I5, routes R1–R5, gates G0–G4, execution modes, stop rules |
| [references/lanes.md](references/lanes.md) | Verification lanes V1–V5, independence levels, verdicts, merge and arbitration |
| [references/method.md](references/method.md) | Modeling, the five proof obligations, evidence levels, model boundary, when not to use Lean |
| [references/certificate-template.md](references/certificate-template.md) | The 14-section proof certificate and its conclusion card |
| [references/review-checklist.md](references/review-checklist.md) | Reviewer checklist for gates and certificates |
| [references/decision-matrix-template.md](references/decision-matrix-template.md) | Hard constraints first, weighted scores second |
| [references/business-constraints.md](references/business-constraints.md) | Business-constraint track (EB0–EB3); not a security proof |
| [references/lean-patterns.md](references/lean-patterns.md) | Reusable Lean modeling patterns for architectural invariants |
| [references/examples.md](references/examples.md) | Worked examples A–D, including the Kubernetes admission case |
| [references/glossary.md](references/glossary.md) | Terms and a mapping to standards concepts (positioning only, not compliance) |
| [references/meta-schema.md](references/meta-schema.md) | Field-by-field `meta.json` reference and schema pointer |
| [assets/lean/README.md](assets/lean/README.md) | Lean model boundary, namespaces, build and copy instructions |
| [docs/hosts.md](docs/hosts.md) | Host compatibility matrix and verification status |
| [docs/release-checklist.md](docs/release-checklist.md) | What is checked before a release |

## Examples

### Tenant isolation (compiles)

A cross-tenant object storage design with a compiling Lean proof and a certificate that states its boundary.

```bash
(cd examples/tenant-isolation/lean && lake build)
./scripts/check.sh --case examples/tenant-isolation
```

The certificate conclusion is B: cross-tenant writes are impossible in the model, while read isolation, returned content, error codes, and timing are not covered. The Lean theorem names used in the certificate exist in `assets/lean`.

### Kubernetes admission (measured coverage)

A plain-text case in `examples/k8s-admission/` (18 files, no Lean project of its own). The model is `assets/lean/Scenarios/K8sAdmission.lean`; the escape-vector inventory is `assets/vectors/k8s-escape.yaml` (18 vectors, 6 modeled, the rest recorded as out of scope with reasons).

```bash
python3 scripts/check_case.py --case examples/k8s-admission
python3 scripts/coverage.py --check            # asserts meta.coverage matches the inventory
python3 scripts/coverage.py --case examples/k8s-admission   # prints 6/18 and the inventory SHA-256
```

Coverage is reported as 6/18. Do not read that number as "the policy is 33% safe": it means 6 of 18 listed vectors have a model-level argument, and the other 12 have no machine-checked argument. The tenant-isolation case does not claim measured coverage (0/0, never rendered as 100%).

## Model boundary and non-goals

- **Level.** Evidence is L2: the Lean model is checked, but it is not proven equivalent to the implementation. L3 (refinement, extraction, differential random testing) is out of scope.
- **Not covered.** Read semantics, returned content, error codes, existence, timing, and size side channels; kernel 0-days; supply chain; configuration drift; human operations.
- **Not a certificate.** No security certification, audit opinion, compliance conclusion, or legal advice. No warranty of any kind.
- **Human responsibility.** Model fidelity, assumption truth, and review honesty are not automated. The tooling validates structure and evidence pointers, not the truth of the evidence.
- **Forbidden wording.** The repository and its outputs must not say "proven secure", "the system is safe", "certifiable", or "mathematically proven that system X is secure". Allowed: "under model M and assumptions A, proposition P is machine-checked".

## Versioning and compatibility

- **Version 0.1.0** (see [CHANGELOG.md](CHANGELOG.md)). Releases follow Semantic Versioning. The case contract — the 18-file inventory, `meta.json` fields, and the 14-section certificate — is a versioned interface; a breaking change bumps the minor version before 1.0 and is listed in the changelog.
- **Lean** is pinned to `leanprover/lean4:v4.36.0` in `assets/lean/lean-toolchain`; generated cases copy the same pin.
- **Python** scripts use the standard library and target Python 3.9+; CI runs them on Python 3.12.
- **Platforms:** CI covers Linux and macOS. Windows is not tested; Git Bash with Python and elan is expected to work but unverified.
- **Hosts:** see [docs/hosts.md](docs/hosts.md). "Expected to work" is not the same as "verified".

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). Before opening a pull request, run `./scripts/check.sh --no-lean` (and `--full` if you have Lean). Examples and certificates must reference theorem names that exist in `assets/lean`, and must not include personal paths, internal hostnames, or claims that go beyond L2. Security reports: see [SECURITY.md](SECURITY.md). Participation is covered by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## License

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 lean-security-architecture contributors.

## Acknowledgements

The method draws on established work and maps to it by positioning only; this project is not certified against any of these standards:

- Complete mediation and the reference-monitor concept: Saltzer and Schroeder, *The Protection of Information in Computer Systems* (1975).
- Noninterference: Goguen and Meseguer (1982).
- Architecture decision records: Nygard (2011).
- Architecture tradeoff analysis: ATAM, Software Engineering Institute.
- Assurance cases: Goal Structuring Notation (GSN) and OMG SACM.
- Architecture description: ISO/IEC/IEEE 42010. Assurance-case concepts: ISO/IEC 15026-2. Systems security engineering: NIST SP 800-160. Evaluation levels: Common Criteria (EAL).
- Lean 4 and elan: the Lean FRO and the Lean community.

Kubernetes, Cilium, Istio, OPA, Cedar, SPIRE and other product names belong to their respective owners; their appearance here is not an endorsement.
