## What changed

<!-- One or two sentences. Link the issue if there is one. -->

## Why

<!-- User-visible problem this solves. -->

## Checks

- [ ] `./scripts/check.sh` passes (paste the final line)
- [ ] `python3 scripts/check_case.py --case examples/tenant-isolation` and `--case examples/k8s-admission` pass (if templates/case contract changed)
- [ ] `cd assets/lean && lake build && lake env lean Audit.lean` passes (if Lean assets changed)
- [ ] No new organization names, hostnames, personal data, secrets, or absolute paths
- [ ] `CHANGELOG.md` updated under `[Unreleased]` (user-visible changes)
- [ ] Documentation updated where the rule is defined (and only references elsewhere)
