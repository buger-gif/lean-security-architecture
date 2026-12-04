# Release checklist

Use this list before tagging a release. Every item is verifiable by a command or a
file in the repository; "looks fine" is not a check.

## Version and content

- [ ] Every `OWNER` placeholder is replaced (README badges and clone URLs, CHANGELOG compare links, CITATION.cff, `.claude-plugin/marketplace.json`, `.github/CODEOWNERS`, issue-template URLs).

- [ ] `SKILL.md` frontmatter `metadata.version` equals the version in
      `CHANGELOG.md`, `.claude-plugin/marketplace.json`, and `CITATION.cff`.
- [ ] `CHANGELOG.md` has a dated section for the release and an `Unreleased` section
      for the next one.
- [ ] Every file referenced from `SKILL.md` and `README.md` exists (link check).
- [ ] No `{{placeholder}}` remains outside `assets/templates/` (templates are
      allowed to keep placeholders; generated cases are not).
- [ ] No example references a theorem that does not exist in `assets/lean/`.

## Checks

- [ ] `./scripts/check.sh --full` passes on a machine with Lean 4.36 installed.
- [ ] `./scripts/check.sh --no-lean` passes on a machine without Lean.
- [ ] `python3 scripts/new_case.py --id smoke --title "Smoke" --owner ci --out /tmp/smoke --lean` then `python3 scripts/check_case.py --case /tmp/smoke/smoke` passes.
- [ ] `python3 scripts/gen_axiom_audit.py --check` passes and `assets/lean/Audit.lean`
      covers every theorem.
- [ ] Negative tests fail as designed: `python3 tests/run_negative.py` exits 0 while
      injecting an axiom backdoor and a `sorry`.
- [ ] GitHub Actions CI is green on the release commit.

## Hygiene and safety

- [ ] `git log -1 --format='%an <%ae>'` uses the neutral project identity, not a
      personal or internal address.
- [ ] `git ls-files | xargs grep -l "/Users/\|/home/\|C:\\\\Users"` is empty (the
      check script also scans).
- [ ] `git ls-files | xargs grep -li "internal-tool-name\|internal-org-name"` is empty.
- [ ] `LICENSE` exists, `README.md` states the license, and the license matches
      `CITATION.cff` and `package` metadata.
- [ ] The README disclaimer is present: not a certification, not an audit opinion,
      no warranty, not a proof that a system is secure.
- [ ] No personal data, customer names, hostnames, or secret-looking strings.

## Packaging

- [ ] `python3 scripts/build_release.py` produces `dist/lean-security-architecture-<version>.zip`
      and `dist/SHA256SUMS`.
- [ ] The archive contains `SKILL.md`, `README.md`, `LICENSE`, `references/`,
      `assets/`, `scripts/`, and does not contain `.git/`, `cases/`, `.lake/`, or
      `dist/`.
- [ ] The archive checksum is posted with the release.

## After publishing

- [ ] Tag matches the version (`v0.1.0`).
- [ ] Release notes link the changelog and repeat the scope limits.
- [ ] Update the marketplace metadata if the description changed.
- [ ] Announce with the exact assurance level (L2, model-level) and the non-goals —
      do not describe the project as "proving a system secure".
