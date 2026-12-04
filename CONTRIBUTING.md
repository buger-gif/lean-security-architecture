# Contributing

Thanks for considering a contribution. This repository is an Agent Skill plus a
small, dependency-free Lean 4 model, so the bar for contributions is high on
correctness and low on ceremony.

## Before you start

- Read [`SKILL.md`](SKILL.md) and skim [`references/workflows.md`](references/workflows.md).
  If they disagree, that is a bug — report or fix it.
- Open an issue for anything larger than a typo fix or a broken link. Describe
  the user-visible problem, not just the desired edit.
- Security issues go through [`SECURITY.md`](SECURITY.md), **not** public issues.

## Ground rules

1. **No internal or personal identifiers.** Do not add organization names,
   hostnames, domains, IPs, employee names, ticket IDs, screenshots of internal
   systems, or absolute paths pointing at a user's home directory.
   Use placeholders (`<case-id>`, `example.com`, `owner@example.com`).
2. **No unproved claims.** `assets/lean/` must build with no `sorry`. The only
   allowed axioms are `propext`, `Classical.choice` and `Quot.sound`
   (`scripts/check.sh` enforces this).
3. **Relative paths only.** All links and asset references are repository-relative.
4. **One source of truth per rule.** Gates, conclusion levels, section counts
   and file inventories are defined once and referenced elsewhere; if you change
   one definition, update every reference in the same pull request.
5. **Examples must run.** A new or changed example must be executable exactly as
   documented (`scripts/new_case.py` + `lake build`).

## Development setup

Requirements: Python 3.9+; git. Lean 4.36.0 is needed only for the model, the
Lean part of `check.sh`, and `examples/`.

```bash
# Python only (most documentation/script changes)
python3 scripts/new_case.py --id my-case --title "Demo" --out /tmp/my-case

# Lean (once per machine)
curl -sSfL https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh \
  | sh -s -- -y --default-toolchain none
echo 'export PATH="$HOME/.elan/bin:$PATH"' >> ~/.profile
cd assets/lean && lake build && lake env lean Audit.lean
```

## Checks

Run these before opening a pull request:

```bash
./scripts/check.sh                  # frontmatter, inventory, links, risky paths, Lean, axioms
python3 scripts/check_case.py --case examples/tenant-isolation   # case contract
python3 -m py_compile scripts/*.py
```

`check.sh` skips the Lean build with `--no-lean` when no `lake` is installed, but
CI always runs the full check.

## Pull requests

- Keep pull requests focused; one logical change per PR.
- Use [Conventional Commits](https://www.conventionalcommits.org/) style
  (`docs: …`, `fix(scripts): …`, `feat(lean): …`).
- Update [`CHANGELOG.md`](CHANGELOG.md) under `[Unreleased]` for user-visible changes.
- State which checks you ran and paste their final status line.
- AI-assisted changes are welcome, but you are responsible for compiling and
  verifying every theorem, command and link you submit; hallucinated lemma names
  are treated as broken code.
- By submitting a pull request you agree to license your contribution under the
  repository's [MIT License](LICENSE), and you confirm you have the right to do so.

## Review criteria

Maintainers check:

1. correctness (does it build/run as documented?);
2. consistency with the single-source-of-truth rules;
3. no leakage (identifiers, paths, secrets);
4. progressive disclosure (does `SKILL.md` stay small? long detail belongs in
   `references/`);
5. user impact (does it make a real workflow easier or safer?).

## Release process (maintainers)

1. Ensure `main` is green (CI).
2. Move `[Unreleased]` entries in `CHANGELOG.md` to a dated version section.
3. Bump `metadata.version` in `SKILL.md` if the frontmatter carries one.
4. Tag `vX.Y.Z` and publish release notes from the changelog.
5. Attach a source archive and its SHA-256 to the release.
