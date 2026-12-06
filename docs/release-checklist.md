# Release checklist

Use this list before tagging a release. Every item is verifiable by a command or a
file in the repository; "looks fine" is not a check.

## Version and content

- [ ] (Forks and mirrors only) the maintainer handle is replaced everywhere:
      `git grep -n 'github.com/buger-gif'` then points only at your own
      repository. Check the bilingual READMEs, `SKILL.md`, `CHANGELOG.md`,
      `CITATION.cff`, `.claude-plugin/marketplace.json`, `.github/CODEOWNERS`,
      and the issue templates. On the upstream repository this item is n/a.

- [ ] `SKILL.md` frontmatter `metadata.version` equals the version in
      `CHANGELOG.md`, `.claude-plugin/marketplace.json`, and `CITATION.cff`.
- [ ] `CHANGELOG.md` has a dated section for the release and an `Unreleased` section
      for the next one.
- [ ] Every file referenced from `SKILL.md` and `README.md` exists (link check).
- [ ] No `{{placeholder}}` remains outside `assets/templates/` (templates are
      allowed to keep placeholders; generated cases are not).
- [ ] No example references a theorem that does not exist in `assets/lean/`.

## Checks

- [ ] `[Unreleased]` items are either folded into the dated release section or explicitly deferred; no unrecorded functional change ships.
- [ ] `./scripts/check.sh --full` passes on a machine with Lean 4.36 installed.
- [ ] `./scripts/check.sh --no-lean` passes on a machine without Lean.
- [ ] `python3 scripts/new_case.py --id smoke --title "Smoke" --owner ci --out /tmp/smoke --lean` then `python3 scripts/check_case.py --case /tmp/smoke/smoke` passes.
- [ ] Every example's `decision.md` either follows the current decision-page template or is explicitly marked as legacy in the README and the example directory; no decision page (legacy included) carries `decision_grade` — it stays in `meta.json` and the proof certificate.
- [ ] `python3 scripts/new_case.py --id smoke-light --title "Smoke light" --owner ci --out /tmp/smoke-light --light` then `python3 scripts/check_case.py --case /tmp/smoke-light/smoke-light` passes (light 2-file contract; templates keep placeholders by design).
- [ ] `python3 scripts/gen_axiom_audit.py --check` passes and `assets/lean/Audit.lean`
      covers every theorem.
- [ ] The theorem pack skeleton builds and audits:
      `cd assets/templates/lean-theorem-pack && lake build && lake env lean Audit.lean`;
      `grep -rn 'sorry\|admit' ExampleTheoremPack` returns nothing.
- [ ] Theorem pack docs are reachable from all three indexes: the `SKILL.md` navigation
      table, the README documentation index, and `references/theorem-taxonomy.md`.
- [ ] `references/theorem-taxonomy.md` has no stale rows: every listed pack/version
      exists, and the TOML reference implementation is still marked as not citable.
- [ ] No standalone theorem-pack validator or TOML/JSON entry mirror was added; the Lean
      source under `assets/templates/lean-theorem-pack/` is the single source of truth.
- [ ] Negative tests fail as designed: `python3 tests/run_negative.py` exits 0 while
      injecting an axiom backdoor and a `sorry`.
- [ ] GitHub Actions CI is green on the release commit.

## Hygiene and safety

- [ ] `git log -1 --format='%an <%ae>'` uses the neutral project identity, not a
      personal or internal address.
- [ ] `./scripts/check.sh --full --require-terms` passes with a private
      `SENSITIVE_TERMS` list (organization, product, host and people names from
      your deployment context). The term list is never committed.
- [ ] A second, independent scan with that same private list finds nothing:
      `git grep -inE "$SENSITIVE_TERMS" -- .` returns no match.
- [ ] The built-in scan is clean as well:
      `./scripts/check.sh --no-lean` reports no personal paths or secrets.
- [ ] `LICENSE` exists, `README.md` states the license, and the license matches
      `CITATION.cff` and `package` metadata.
- [ ] The README disclaimer is present: not a certification, not an audit opinion,
      no warranty, not a proof that a system is secure.
- [ ] No personal data, customer names, hostnames, or secret-looking strings.
- [ ] No internal design-record paths or design numbers: `validate_skill.py`
      rejects them (design records are internal provenance, not skill content).

## Packaging

- [ ] `python3 scripts/build_release.py` produces `dist/lean-security-architecture-<version>.zip`
      and `dist/SHA256SUMS`.
- [ ] The archive contains `SKILL.md`, `README.md`, `LICENSE`, `references/`,
      `assets/`, `scripts/`, and does not contain `.git/`, `cases/`, `.lake/`, or
      `dist/`.
- [ ] The archive checksum is posted with the release.

## Repository settings (one-time, GitHub UI or `gh`)

- [ ] Private vulnerability reporting enabled (`SECURITY.md` points to it).
- [ ] Discussions enabled if `config.yml` links to it; otherwise remove the link.
- [ ] Labels `bug`, `triage`, `enhancement` exist (issue templates use them).
- [ ] Description, topics, and homepage set; the repository is public.
- [ ] Branch protection on `main`: require the CI checks before merge.

## After publishing

- [ ] Tag matches the version (`v<version>`, e.g. `v0.5.0`) and was created **after** all items
      above passed; the tag-triggered release workflow packages the archive.
- [ ] Release notes link the changelog and repeat the scope limits.
- [ ] Update the marketplace metadata if the description changed.
- [ ] Announce with the exact assurance level (L2, model-level) and the non-goals —
      do not describe the project as "proving a system secure".
