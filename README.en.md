# Lean Security Architecture

[![CI](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml/badge.svg)](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-compatible-4B5563)](SKILL.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Lean](https://img.shields.io/badge/Lean-4.36.0-5E5086)](assets/lean/lean-toolchain)

**Security architecture reviews rarely fail because someone missed an attack. They fail because the conclusion cannot be checked:** invariants live in slide decks, proofs arrive without premises, reviews cannot be reproduced, and six months later nobody can say why the decision was approved. This repository turns each decision into a reviewable case: an explicit model, a machine-checked Lean 4 argument, an assumption ledger, and a decision record.

_English translation. The default README is [Simplified Chinese](README.md)._

> **[Read the conclusions online](https://buger-gif.github.io/lean-security-architecture/)** · [中文](README.md) · [Skill definition](SKILL.md) · [Changelog](CHANGELOG.md) · [Host support](docs/hosts.md)
>
> The nine example cases ship the new HTML decision report: a dark Hero with the recommendation, its strength boundary/premises and data-driven vitals; then the option comparison (approach, benefit, cost/risk, recommended or not) and the full plain-language six blocks; only then security Q&A, model/Lean/scoring and evidence. Light paper cards, sticky scroll-spy contents, reading progress, back-to-top, dark code/ASCII figures, horizontally scrollable tables with the recommended row highlighted, print/export and responsive mobile layout. Everything is assembled from each case's decision documents and `meta.json`; single-file, zero external assets, offline at `reports/index.html`.

**Contents:** [What it solves](#what-it-solves) · [How it thinks](#how-it-thinks-classify-first-then-decide-what-you-may-claim) · [What you get](#what-you-get) · [Honest positioning](#honest-positioning) · [Install](#install) · [Prerequisites](#prerequisites) · [Quickstart](#quickstart-10-minutes) · [Workflow](#workflow-at-a-glance) · [Docs](#documentation-index) · [Examples](#examples) · [Boundaries](#model-boundary-and-non-goals)

## What it solves

Security architecture reviews usually fail in one of four ways. This repository answers each with an artifact you can open and check, not a process promise.

| Common failure | What this repository does instead |
|---|---|
| The conclusion is a slide: "we discussed it and it is fine" | A case file with claim status, decision, deficits, and a proof certificate whose claims can be falsified |
| An argued invariant ("no cross-tenant writes") is never checked, or is checked only by tests | A Lean 4 model of the invariant, compiled in CI, with an axiom audit and a non-vacuity witness |
| A proof is presented without its assumptions | A 10-column assumption ledger with owner, evidence level, expiry date, and failure consequence |
| The review cannot be repeated or challenged | Every case records options, gates, lane results, evidence pointers, and the exact commands used |

What you get is not the phrase "broadly acceptable". It is a directory that answers four questions: **what the claim is and on what basis, which premises must hold, how far coverage reaches, and what would invalidate the decision.**

A real use: the WorkBuddy enterprise edition appeared to buy more — managed policy, cloud runtime detection, central audit. Once modelled, every increment depended on "the managed config read by the CLI is trustworthy", and that assumption was refuted by the Lean counterexample `env_tamper_disables_runtime`. The decision is therefore not "enterprise is safer" but `go-with-controls` (see [examples/workbuddy-edition-security/](examples/workbuddy-edition-security/README.md)).

## How it thinks: classify first, then decide what you may claim

What you may conclude is capped by the **failure class**, not by how deep the proof goes. Classify F1–F4 first:

| Failure class | Typical scene | What the model can prove (ceiling) | Trust root |
|---|---|---|---|
| **F1 Unauthorized intrusion** | privilege escalation, boundary bypass | In-model unreachability of access classes: `proved`, but only up to the model; the implementation is not bound | Mechanism: cryptography + reference monitor |
| **F2 In-scope abuse** | insiders or valid accounts bulk-exporting, scraping, over-viewing | Only "bounded effect; high-risk actions need separation". Never `proved`; overall max `conditional` | Institution: business rules + risk control + audit + legal |
| **F3 Deceptive authorization** | phishing, account takeover, payment fraud | Only "channel separation, out-of-band confirmation, time/scope-bound actions". Never `proved`; max `conditional` | Institution: verification + evidence + disposition + loss bearing |
| **F4 Unintended behavior** | misjudgment, cascades, misconfiguration, mistakes | Only "bounded actions, rollback, idempotency". Never `proved`; max `conditional` | Engineering discipline + drills + rollback |

Three hard rules follow:

- **Three claim types never impersonate each other**: a proof claim answers "is the path reachable"; an adversarial claim answers "what does one bypass cost, how fast is it caught, who accepts the residue"; a governance claim answers "what is the loss cap, how fast do we know, can we attribute it, who pays".
- **Two kinds of trust root**: F1 rests on cryptography and the reference monitor; F2–F4 rest on the **four institutional questions** — executable rules, admissible evidence, feasible disposition, bearable loss. Lean cannot prove the latter four; they go into the assumption ledger with an expiry.
- **Governance scenes are written as "police-style operations"** (in-scope abuse, fraud, mistakes): do not promise "no crime"; promise "incidents can be reported, cases can be investigated, losses can be pursued, dispositions can be executed". Seven rings — prevention/admission → damage limiting → detection → attribution → disposition → remedy → improvement. A missing ring is a break and goes into `deficit`; metrics must report detection, disposition and loss together — never just block counts, rule counts, or "zero incidents".

In-model proof and real-world evidence are two conditions: Lean proves "logically impossible"; evidence proves "the premises hold in reality"; without both you cannot write `proved` (see [references/method.md](references/method.md) §2). Full classification and governance criteria: [references/method.md](references/method.md) §17 and [references/governance-assurance.md](references/governance-assurance.md).

## What you get

A generated case is a self-contained directory (18 files; 22 with `--lean`) covering the W0–W5 outputs:

```text
cases/<case-id>/
├── meta.json, decision-brief.md, threat-model.md, assumptions.md
├── lanes/{logic,attack,evidence,ops,governance}.md
├── options/{O0-status-quo,O1-minimal,O2-target}/option-card.md
├── decision-matrix.md, tradeoff.md, adr.md, review.md
├── decision.md                # one-page decision: decision bar + six questions + (1)-(6) + appendices A-D
├── proof-certificate.md       # 14 fixed sections; section 0 = machine fields + theorem digest
├── html/                      # report slot; index.html is generated automatically after decision.md is final
└── lean/                      # only with --lean: lakefile.toml, lean-toolchain, Contract.lean, Proof.lean
```

Every case also gets the `html/` slot up front. HTML is the default delivery, not opt-in: after `decision.md` is final, `check.sh --case <case>` automatically runs `render_case_report.py --case-dir <case>` to create or refresh `html/index.html`, then checks freshness and validates it with `check_report_html.py --case-dir <case>`. Do not ask the user whether to render it; a render or validation failure exits non-zero. The offline single-file report links back to the Markdown source of truth.

Every generated file is a template with placeholders; the scaffold replaces the case id, title, owner, and date, and the case validator refuses leftover double-brace placeholders. The full contract is in [references/workflows.md](references/workflows.md) §6, [references/meta-schema.md](references/meta-schema.md), and [assets/templates/case/](assets/templates/case/); [SKILL.md](SKILL.md) is the entry index.

## Honest positioning

- **Ceiling: L2 (model level).** The Lean model is not bound to production code: there is no refinement proof and no differential random testing. L3 is out of scope.
- **This is not a certification, an audit opinion, or a compliance conclusion.** It does not prove that a system is secure. It produces model-level evidence, with assumptions and coverage stated explicitly.
- **No warranty.** The repository is a methodology plus a small verified model; its validity depends on the model being faithful and the assumptions being true.

What the project does claim: *under model M and assumptions A, proposition P is machine-checked; coverage is k/n; the conclusion state is `evidenced` (not verified in deployment).* The legacy grade field is an internal ledger and legacy-case migration field only, never part of an external claim.

### Conclusion wording

External conclusions carry only: `claim_status` (truth), `decision` (action), and the conclusion/evidence ladder (`asserted / evidenced / independently_verified / certified`), plus validity date, uncovered k/N, cheapest-bypass cost/half-life, response p90, and the acceptance record.

`decision_grade` is a legacy 0.3.0 internal evidence ledger. It lives only in `meta.json`, proof certificates, and legacy-case migration fields; it does not appear on the decision page, in external reports, or in approval material. See `references/method.md` sections 1.3-1.6 for definitions and migration. Net benefit is gated separately (section 1.6).

## Install

A skill is a directory with `SKILL.md` at its root. Install means copying the whole repository into the host's skills directory; do not copy `SKILL.md` alone, because `references/`, `assets/`, and `scripts/` are part of the skill.

**Maintainer URLs.** Clone and badge URLs point at
`github.com/buger-gif/lean-security-architecture`. Forks and mirrors must replace
the maintainer handle in the bilingual READMEs, `SKILL.md`, `CHANGELOG.md`,
`CITATION.cff`, `.claude-plugin/marketplace.json`, `.github/CODEOWNERS`, and the
issue templates; [docs/release-checklist.md](docs/release-checklist.md) has the gate.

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
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p ~/.dsh/skills
cp -R lean-security-architecture ~/.dsh/skills/
```

Project-level install, recommended when a repository pins one version:

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p .claude/skills
cp -R lean-security-architecture .claude/skills/
```

Archive install (no git history in the skill directory):

```bash
# Download lean-security-architecture-0.10.0.zip and SHA256SUMS from the releases page,
# verify the checksum, then unpack it into your host's skills directory.
shasum -a 256 -c SHA256SUMS
mkdir -p ~/.dsh/skills
unzip -q lean-security-architecture-0.10.0.zip -d ~/.dsh/skills/
```

Upgrade: re-run the install command for the new version (remove the old directory
first, or let `cp -R` merge and then delete stale files you no longer want), and read
`CHANGELOG.md` for breaking changes. Pin one version per project when reproducibility
matters. Uninstall: delete the skill directory (`rm -rf ~/.dsh/skills/lean-security-architecture`);
nothing is installed outside it.

If you installed from a `git clone`, delete the clone's `.git/` directory inside the
skills directory to save space and avoid exposing repository internals to the host.

Some hosts also accept a third-party installer (`npx skills add buger-gif/lean-security-architecture`); that path is not verified by this repository.

Verify the install: the host lists `lean-security-architecture` as a skill, and the skill directory contains `SKILL.md`, `references/`, `assets/`, and `scripts/` at the same level.

## Prerequisites

| Requirement | Needed for | Without it |
|---|---|---|
| Python 3.9+ (CI: 3.9 on Ubuntu 22.04, 3.12 on ubuntu-latest) | case scaffolding, contract checks, coverage | the scripts do not run; read the templates manually |
| Lean 4.36.0 + elan | machine-checked model (lane V1, L2 evidence) | use `--no-lean`; structure is still validated; no reusable theorem caps at the unverified level, citing an existing machine-checked theorem allows the theoretical-maximum level |
| bash 3.2+ | `scripts/check.sh` | run the Python scripts individually |
| git | cloning and versioning cases | download the archive instead |

Install Lean with elan (the repository pins `leanprover/lean4:v4.36.0` in `lean-toolchain`):

```bash
curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
source "$HOME/.elan/env"
lean --version   # 4.36.0
```

The first `lake build` downloads the pinned toolchain and may take a few minutes. This project has no mathlib dependency.

**How the toolchain is found (the elan shim does not need to be on `PATH`)**

`check.sh`, `check_case.py`, `gen_axiom_audit.py` and `tests/run_negative.py` share `scripts/lean_env.py`, which reads `lean-toolchain` (pinned `v4.36.0`) and then executes `$HOME/.elan/toolchains/<toolchain>/bin/lake` directly, falling back to `lake` on `PATH` only last. Reason: the elan shim can hang while downloading or self-updating (measured: `~/.elan/bin/lean --version` did not return for 20s, while the toolchain binary returned 4.36.0 in 0.3s). Every probe/build has a timeout, so nothing hangs silently.

```bash
# print the resolved toolchain
python3 scripts/lean_env.py --request-dir assets/lean

# pin explicitly (CI, unusual installs, or to freeze a toolchain)
export LEAN_TOOLCHAIN_BIN="$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin"
export LEAN_BUILD_TIMEOUT=3600      # seconds; defaults: build 1800, audit 900
```

If `lean-toolchain` names a version that is not installed, the newest installed toolchain is used and flagged `[version mismatch]`; if there is none at all, the scripts print install / explicit-path / `--no-lean` instructions instead of starting a build that cannot succeed.

**`--lean` vs `--no-lean` (do not be fooled by a false pass)**

- `./scripts/check.sh` (default, `--lean`) actually runs `lake build` plus `lake env lean Audit.lean` and fails when a proof or the axiom audit fails.
- `./scripts/check.sh --no-lean` only validates the structural contract. A case with `lean/` still PASSes, but it prints `WARNING: Lean build skipped (--no-lean): ... NOT compiled`. Treat that line as "the proof was not verified", not as acceptance evidence.
- Calling the scripts with a relative path from inside a case directory fails; run from the repository root or use absolute script paths (`new_case.py` prints absolute `next` commands).

## Quickstart (10 minutes)

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
cd lean-security-architecture

# 1) Default for reversible (Type 2) decisions: lightweight case (2 files; no Lean)
python3 scripts/new_case.py --id svc-mesh-pilot --title "Service mesh pilot" --owner architecture --out ./cases --light
./scripts/check.sh --case cases/svc-mesh-pilot --no-lean
python3 scripts/report_metrics.py cases/svc-mesh-pilot/decision.md --budget   # first-screen / full-text budget (incl. bare-ID, trust-root and residual-handling checks)

# 2) Upgrade to the full contract when adversarial validation is needed (18 files; 22 with Lean)
python3 scripts/new_case.py --id tenant-isolation --title "Tenant-isolated object storage" --owner architecture --out ./cases
python3 scripts/new_case.py --id tenant-isolation-lean --title "Tenant-isolated object storage" --owner architecture --out ./cases --lean
(cd cases/tenant-isolation-lean/lean && lake build)
./scripts/check.sh --case cases/tenant-isolation

# 3) Repository self-check without a Lean toolchain
./scripts/check.sh --no-lean   # includes the attention-budget step (templates + example reports)
```

Upgrade from light to full (default is light only for Type 2 reversible decisions):

- the decision crosses a trust boundary, involves tenant isolation/keys/data egress, or needs an "any execution sequence" invariant → Type 1, no light;
- you need adversarial validation: counterexample search, non-author review, or any A/S "proved" claim;
- reviewers must audit the five lanes or the 14-section certificate.

Expected behavior:

- Step 1 prints `created .../cases/svc-mesh-pilot` and `files: 2` (`meta.json` + `decision.md`; `meta.light=true`, `reversibility=type2`, `lean_proof=null`); its check verifies the light contract. Light cases keep `claim_status` at `conditional`/`unknown` and never claim implementation-level verification (reusable theorems/evidence reach the theoretical level at most).
- Step 2 prints `files: 18`, and the check reports file inventory, `meta.json` fields and enums, leftover placeholders, and the 14 certificate sections. Exit code 0 means pass.
- Step 3 validates the skill frontmatter, relative links, templates, and repository layout; Lean steps are skipped with an install hint.

Without Lean: skip the `lake build` line. A case can still cite an existing machine-checked theorem in `assets/lean/` as evidence (the theoretical maximum is allowed); with no reusable theorem it stays at the unverified level. Light cases follow the same cap.

## Verifying the HTML reports

The report CSS is inlined into every rendered page, so **any CSS change makes all rendered pages stale**; re-render and verify with:

```bash
python3 scripts/render_case_report.py            # re-render reports/*.html
python3 scripts/render_case_report.py --check    # expect "up to date (N files)"
python3 scripts/check_report_html.py --self-test # new layout/data-driven/read-order/first-look/automatic-render guard self-test
python3 scripts/check_report_html.py             # strict check of every reports/ page; no legacy exemption
```

`scripts/check.sh --case <case>` is the machine gate for automatic delivery: after the case contract and budget checks pass it invokes the renderer, verifies freshness, and runs the strict HTML checker. Missing output is created, stale output is refreshed from the final sources; a render or validation failure makes the whole check fail. The renderer (`scripts/render_case_report.py` + `assets/templates/report/case-report.css`) is a layout-only pass over `decision.md` and `meta.json`: the dark Hero quotes the document's recommendation, strength boundary/premises and derived vitals, with interactive evidence chips and four quick-figure controls that jump to the recommendation, comparison rows or named claims; the first `.first-look` region leads with an isolated dark verdict box, then source-derived plain-language option cards and the five-column comparison table before the six questions/model/proof; all six plain-language blocks remain. Each card's approach is the same text as its table row's method cell, and both the highlighted recommended row and recommended card are derived from the unique recommended option matching the conclusion id, never hard-coded to O2. `check_report_html.py --self-test` mutates the new CSS and report structure (dark verdict/card styling, chip/quick-figure navigation, mixed prose in the verdict box, missing/reordered cards, fabricated card copy, mislabelled recommendation, conclusion/order, data derivation) and the delivery regression suite asserts that the automatic-render gate fails closed. The old cockpit/dossier/workbench template and its `--legacy-gallery` exemption are retired.

`check_case.py` enforces the plain-language-first gate by default for new full/light cases and `cases/`. The nine shipped examples under `examples/` have been backfilled with the six-block `## 先看这一页（人话版）`, and their HTML has been regenerated in the new template; no gallery exemption remains. The explicit migration switch for pre-existing examples is not a precedent for new reports.

Markdown-to-HTML generation is built in: `python3 scripts/render_case_report.py --case-dir <case>` reads `<case>/decision.md` (plus `meta.json` for structured facts) and lays out the single-file report. No custom build script is needed.

Full skill docs and checklists are in Chinese (`README.md`, `SKILL.md`, `references/`); this English README is kept for the installer/developer quickstart.

Do not use `tidy -q -e` as the acceptance gate: it reports many bogus `invalid character code` errors on UTF-8 Chinese. Use `render_case_report.py --check` + `check_report_html.py`, or record tidy's known false positives separately instead of failing CI on them.

**Python environment:** the scripts use the standard library only (Python 3.9+). If the machine has several virtualenvs, confirm which interpreter `python3` resolves to (`python3 -c 'import sys; print(sys.executable)'`); create an isolated venv when needed rather than relying on a PATH that happens to hit another workspace's `.venv`.

## Workflow at a glance

Six stages, five gates: W0 intake → W1 options → W2 verification → W3 convergence → W4 decision and proof → W5 change review. Failing a gate returns to the previous stage.

- **Criteria and outputs**: the single source of truth for stage outputs and G0–G4 gate criteria is [references/workflows.md](references/workflows.md) §2 (G4 includes the S1–S9 upgrades and the net-benefit gate); see the one-page execution spine in [SKILL.md](SKILL.md).
- **Five verification lanes inside W2**: V1 logic (Lean), V2 attack (counterexamples), V3 evidence (configuration, telemetry, third party), V4 delivery, V5 governance. The execution mode is recorded in `meta.json` as `lane_mode`: `solo`, `team`, or `independent`. A single agent does not run five independent parallel lanes; implementation-level verification requires non-author verification (I>=I2); the theoretical level has no independent-review threshold but must disclose independence honestly.

## Theorem packs (out-of-the-box Lean facts)

A theorem pack is a **Lean 4 project**: statements, proofs, the versions and open standards of the upstream components they depend on, configuration prerequisites, and entry metadata all live in Lean. Consume a pack through a Lake dependency plus `import`; verify it with `lake build` and the `#print axioms` audit in `Audit.lean`. This repository keeps no separate TOML/JSON entry mirror and no extra checker.

`packs/` contains **20 landed packs** (1 core + 9 theory + 6 adapters + 4 scenarios): 169 entries / 1070 theorems, in **format v1.3**; `secarch-identity-binding`, `secarch-audit-integrity` and `secarch-governance` are candidates (below the ≥2-adapter consumption bar).

- **Pack catalog (start here)**: [references/theorem-pack-catalog.md](references/theorem-pack-catalog.md) (20-pack overview, dependency graph, citation strings)
- **Usage and authoring**: [references/theorem-pack-guide.md](references/theorem-pack-guide.md)
- **Format spec v1.3**: [references/theorem-pack-format.md](references/theorem-pack-format.md)
- **Correctness semantics and gates**: [references/theorem-pack-correctness.md](references/theorem-pack-correctness.md) (three premises, P0–P4, parsing-difference modeling)
- **Version-threshold matrix**: [references/open-source-version-matrix.md](references/open-source-version-matrix.md) (§5.1 capability ids, §13 parsing differences)
- **Architecture taxonomy**: [references/theorem-taxonomy.md](references/theorem-taxonomy.md)
- **Integration spec (condensed)**: [packs/SPEC.md](packs/SPEC.md); **buildable skeleton**: [assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md)

When reviewing, start from the question → pack → checks table in [theorem-pack-guide.md](references/theorem-pack-guide.md) §1.5, then apply the seven pre-citation checks in §6.2. Cite an entry as `<pack-id>@<pack-version>#<entry-id>`; a `gate` constraint only states that a mechanism exists, not that a property holds. Pack versions are independent of the skill version: cite the pack's own version and `reviewedAt`, never the skill version.

## Repository layout

```text
lean-security-architecture/
├── SKILL.md                       # agent entry point (frontmatter + operating instructions)
├── README.md / README.en.md
├── LICENSE                        # MIT
├── CHANGELOG.md / CONTRIBUTING.md / CODE_OF_CONDUCT.md / SECURITY.md / CITATION.cff
├── references/                    # loaded on demand, not up front
├── packs/                         # 20 theorem packs (Lean 4 projects) + SPEC.md integration spec
├── assets/lean/                   # 141 theorems/lemmas across 13 theorem-bearing modules (checked by --check)
├── assets/templates/case/         # case templates (18 files; every case also gets an html/ report slot, plus lean/ for --lean)
├── assets/templates/lean-theorem-pack/  # theorem pack skeleton (Lean 4, validated by lake build)
├── assets/templates/report/       # generic HTML decision-report template docs (one data-driven visual system, no internal demos)
├── assets/vectors/                # k8s-escape.yaml: 18 escape vectors, 6 modeled
├── assets/schemas/                # meta.schema.json
├── scripts/                       # new_case.py, check_case.py, check.sh, and helpers
├── examples/tenant-isolation/     # complete case with a compiling Lean proof
├── examples/workbuddy-edition-security/  # desktop-agent editions review with compiling Lean
├── examples/qwenwork-desktop-agent-security/  # desktop-agent three-edition review with compiling Lean
├── examples/mcp-delegation-grant/       # MCP delegation-boundary demo (pilot, re-runnable Lean)
├── examples/browser-agent-session/      # browser-agent session boundary demo (go-with-controls)
├── examples/nonhuman-identity-oidc/     # non-human-identity CI/CD OIDC demo (go-with-controls)
├── examples/coding-agent-merge/         # coding-agent merge/deploy demo (pilot)
├── examples/agent-memory-boundary/      # agent memory boundary demo (go-with-controls)
├── tests/negative/                # cheat.lean, empty proof, fake theorem
├── docs/hosts.md, docs/release-checklist.md
├── evals/description-queries.jsonl   # trigger/no-trigger queries for the skill description
└── .github/workflows/ci.yml, release.yml
```

## Documentation index

Load files only when the task needs them; `SKILL.md` contains the routing table and the default reading path.

| Document | Content |
|---|---|
| [references/workflows.md](references/workflows.md) | W0–W5 details, entry types I1–I5, routes R1–R5, gates G0–G4, execution modes, stop rules |
| [references/lanes.md](references/lanes.md) | Verification lanes V1–V5, independence levels, verdicts, merge and arbitration |
| [references/method.md](references/method.md) | Modeling, the five proof obligations, evidence levels, model boundary, reporting standard (§12: every count needs a technical phrase; §13: six security questions), when not to use Lean |
| [references/governance-assurance.md](references/governance-assurance.md) | Governance assurance: failure classes for authorized abuse, fraud/phishing and unintended behavior; loss-control chain, institutional trust root and claim limits |
| [references/certificate-template.md](references/certificate-template.md) | The 14-section proof certificate, diagram rules, and attention budget |
| [references/review-checklist.md](references/review-checklist.md) | Reviewer checklist for gates and certificates; §0 first-principles question card (16 gate questions with default actions when unanswered) |
| [references/decision-matrix-template.md](references/decision-matrix-template.md) | Hard constraints first, weighted scores second |
| [references/business-constraints.md](references/business-constraints.md) | Business-constraint track (EB0–EB3); not a security proof |
| [references/lean-patterns.md](references/lean-patterns.md) | Reusable Lean modeling patterns for architectural invariants |
| [references/lean-landscape.md](references/lean-landscape.md) | Lean security-formalization asset map: reusable projects, four reusable artifacts, scenario MVPs, and boundaries |
| [references/links.md](references/links.md) | Public Lean/security project and specification links (Cedar, LNSym, seLe4n, Cilium, NIST, etc.) |
| [references/theorem-pack-format.md](references/theorem-pack-format.md) | Theorem pack format v1.3 (Lean-native: structs, statuses, version constraints, citation strings, extension rules) |
| [references/theorem-pack-correctness.md](references/theorem-pack-correctness.md) | Theorem pack correctness semantics and gates (three premises, P0–P4, parsing-difference modeling) |
| [references/theorem-pack-catalog.md](references/theorem-pack-catalog.md) | 20 landed packs: overview, dependency graph, and citation strings |
| [references/open-source-version-matrix.md](references/open-source-version-matrix.md) | Open-source baseline/version-threshold matrix (§0 counts, §5.1 capability ids, §13 parsing differences) |
| [references/theorem-pack-guide.md](references/theorem-pack-guide.md) | How to consume, author, maintain, and cite theorem packs, including review checklists |
| [references/theorem-taxonomy.md](references/theorem-taxonomy.md) | Architecture categories, reusable theorem families, and the pack index |
| [references/examples.md](references/examples.md) | Worked examples A–K, including the desktop-agent cases plus MCP-delegation, browser-session, non-human-identity OIDC, coding-agent-merge and memory-boundary demos |
| [references/threat-scenarios.md](references/threat-scenarios.md) | Threat-scenario library: 12 scenarios (MCP delegation, browser/computer-use agents, non-human identity OIDC, coding-agent merge, agent memory) with must-test bypasses, telemetry floors and bounded acceptance |
| [references/computer-use-agents.md](references/computer-use-agents.md) | Agents operating computers directly: 12 products / 7 frameworks / 7 cloud-isolation options, nine attack surfaces, control matrix, red-team bypasses and procurement questions |
| [references/glossary.md](references/glossary.md) | Terms and a mapping to standards concepts (positioning only, not compliance) |
| [references/meta-schema.md](references/meta-schema.md) | Field-by-field `meta.json` reference and schema pointer |
| [assets/lean/README.md](assets/lean/README.md) | Lean model boundary, namespaces, build and copy instructions; covers the `SecurityArch` scenario package (6 theorem-bearing modules, 68 theorems) and 141 theorems across `assets/lean` |
| [assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md) | Theorem pack skeleton: layout, build, and rename steps |
| [assets/templates/report/README.md](assets/templates/report/README.md) | Generic HTML decision-report template: structure, data sources, recommendation highlight/vitals rules, render and validation commands |
| [docs/hosts.md](docs/hosts.md) | Host compatibility matrix and verification status |
| [docs/release-checklist.md](docs/release-checklist.md) | What is checked before a release |

## Examples

### Tenant isolation (compiles)

A cross-tenant object storage design with a compiling Lean proof and a certificate that states its boundary.

```bash
(cd examples/tenant-isolation/lean && lake build)
./scripts/check.sh --case examples/tenant-isolation
```

The certificate conclusion is the theoretical maximum (not verified in deployment): cross-tenant writes are impossible in the model; read isolation, returned content, error codes, and timing are not covered, and nothing is validated on a live system, so it is not implementation-level verification. The Lean theorem names used in the certificate exist in `assets/lean`; the conclusion card also lists the missing S1/S4/S5/S6/S7/S8/S9 items. Its `decision.md` keeps the 0.3.0 legacy body as a proof/audit-chain example and now starts with the complete six-block `## 先看这一页（人话版）` required by the current delivery gate; the grade stays only in `meta.json` and the proof certificate. It is not a style exemplar for new decision pages (use the current template; see `examples/tenant-isolation/README.md`), but its HTML report uses the new universal template.

### Kubernetes admission (measured coverage)

A plain-text case in `examples/k8s-admission/` (18 files, no Lean project of its own). The model is `assets/lean/Scenarios/K8sAdmission.lean`; the escape-vector inventory is `assets/vectors/k8s-escape.yaml` (18 vectors, 6 modeled, the rest recorded as out of scope with reasons).

```bash
python3 scripts/check_case.py --case examples/k8s-admission
python3 scripts/coverage.py --check            # asserts meta.coverage matches the inventory
python3 scripts/coverage.py --case examples/k8s-admission   # prints 6/18 and the inventory SHA-256
```

Its `decision.md` likewise keeps the 0.3.0 legacy body and now starts with the six plain-language blocks required by the current delivery gate. It documents a plain-document case and measured coverage, not a new-page exemplar; new cases should use the current decision-page template.

Coverage is reported as 6/18. Do not read that number as "the policy is 33% safe": it means 6 of 18 listed vectors have a model-level argument, and the other 12 have no machine-checked argument. The tenant-isolation case does not claim measured coverage (0/0, never rendered as 100%).

### WorkBuddy standard / enterprise (design review, re-runnable)

A model-level review of WorkBuddy desktop agent 5.12.3: the standard edition (local SBPL sandbox) and the enterprise edition (managed policy + cloud runtime inspection + central audit). The decision is `go-with-controls`, not "enterprise is safer": every enterprise increment assumes the managed configuration read by the CLI is trustworthy, and `env_tamper_disables_runtime` refutes that assumption.

```bash
(cd examples/workbuddy-edition-security/lean && lake build)
./scripts/check.sh --case examples/workbuddy-edition-security
python3 scripts/coverage.py --case examples/workbuddy-edition-security   # 13/19 and inventory SHA-256
```

Coverage is 13/19 (6 out of scope: detection efficacy, AutoGrant, SSO tenant policy, injection semantics, data gateway, backup). It is a static design review of a public distribution, not a penetration test or certification; see [examples/workbuddy-edition-security/README.md](examples/workbuddy-edition-security/README.md).

### QwenWork standard / enterprise / ultimate (design review, re-runnable)

A model-level review of QwenWork desktop agent 2.4.4: the personal edition (local toggles + two built-in rules), the enterprise standard edition (central toggles + enforced QXC + three log types), and the enterprise ultimate edition (custom Starlark, sensitive-data rules, trusted devices, Hooks, AI logs). The decision is `go-with-controls`: all three share one local execution point, and the enterprise tiers buy governance and attribution, not a new isolation boundary; the standard schema strips custom rules.

```bash
(cd examples/qwenwork-desktop-agent-security/lean && lake build)
./scripts/check.sh --case examples/qwenwork-desktop-agent-security
python3 scripts/coverage.py --case examples/qwenwork-desktop-agent-security   # 14/18 and inventory SHA-256
```

Coverage is 14/18 (4 out of scope: sensitive detection, policy integrity, MCP/GUI, audit reconstruction). QXC confines writes outside the workspace but leaves workspace reads and outbound network open by default; ultimate custom rules can change the decision, yet Hooks/review fail open, the profile is unsigned, and AI logs are metadata-only. See [examples/qwenwork-desktop-agent-security/README.md](examples/qwenwork-desktop-agent-security/README.md).

### Five new demos: MCP delegation, browser session, non-human identity OIDC, coding-agent merge, memory boundary (re-runnable)

`examples/` also ships five authorization/delegation demos, each with a compiling Lean project, adaptive claims, a coverage-vector inventory and a decision page: MCP delegation (`pilot`, 4/10), browser-agent session (`go-with-controls`, 9/20), non-human identity OIDC (`go-with-controls`, 4/11), coding-agent merge/deploy (`pilot`, 13/18), and agent memory boundary (`go-with-controls`, 2/10). See [references/examples.md](references/examples.md) examples G–K, threat sources in [references/threat-scenarios.md](references/threat-scenarios.md) §8–§12, and the computer-use taxonomy in [references/computer-use-agents.md](references/computer-use-agents.md).

```bash
for c in mcp-delegation-grant browser-agent-session nonhuman-identity-oidc coding-agent-merge agent-memory-boundary; do
  ./scripts/check.sh --case examples/$c
  python3 scripts/coverage.py --check --case examples/$c
done
```

## Model boundary and non-goals

- **Level.** Evidence is L2: the Lean model is checked, but it is not proven equivalent to the implementation. L3 (refinement, extraction, differential random testing) is out of scope.
- **Not covered.** Read semantics, returned content, error codes, existence, timing, and size side channels; kernel 0-days; supply chain; configuration drift; human operations.
- **No "it cannot happen".** Authorized abuse, deceptive authorization (phishing/fraud), and unintended behavior are failure classes F2–F4: claims are limited to bounded loss / detection / attribution / remedy, never prevention (see [references/method.md](references/method.md) §17 and [references/governance-assurance.md](references/governance-assurance.md)).
- **Not a certificate.** No security certification, audit opinion, compliance conclusion, or legal advice. No warranty of any kind.
- **Human responsibility.** Model fidelity, assumption truth, and review honesty are not automated. The tooling validates structure and evidence pointers, not the truth of the evidence.
- **Forbidden wording.** The repository and its outputs must not say "proven secure", "the system is safe", "certifiable", or "mathematically proven that system X is secure". Allowed: "under model M and assumptions A, proposition P is machine-checked".

## Versioning and compatibility

- **Version 0.10.0** (see [CHANGELOG.md](CHANGELOG.md)). Releases follow Semantic Versioning. The case contract — the 18-file inventory, `meta.json` fields, and the 14-section certificate — is a versioned interface; a breaking change bumps the minor version before 1.0 and is listed in the changelog.
- **Theorem pack format v1.3** (Lean-native): a pack declares compatibility in its `formatVersion`; 1.x only makes backward-compatible extensions (new fields with defaults, new enum values), and a breaking change bumps 2.0 with migration notes. The 20 packs carry independent pack versions (currently 0.1.0); cite the pack version, not the skill version. See [references/theorem-pack-format.md](references/theorem-pack-format.md).
- **Lean** is pinned to `leanprover/lean4:v4.36.0` in `assets/lean/lean-toolchain`; generated cases copy the same pin.
- **Python** scripts use the standard library and target Python 3.9+; CI runs them on Python 3.9 (Ubuntu 22.04) and 3.12 (ubuntu-latest).
- **Platforms:** CI covers Linux and macOS. Windows is not tested; Git Bash with Python and elan is expected to work but unverified.
- **Hosts:** see [docs/hosts.md](docs/hosts.md). "Expected to work" is not the same as "verified".

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). Before opening a pull request, run `./scripts/check.sh --no-lean` (and `--full` if you have Lean). Examples and certificates must reference theorem names that exist in `assets/lean`, and must not include personal paths, internal hostnames, or claims that go beyond L2. A theorem pack must pass `lake build` and the `Audit.lean` axiom audit, and must not add a TOML/JSON entry mirror or an extra checker (the Lean source is the single source of truth). Security reports: see [SECURITY.md](SECURITY.md). Participation is covered by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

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
