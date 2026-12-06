# Host compatibility

This skill is a directory that contains `SKILL.md` plus supporting files. Any host
that understands the Agent Skills convention (a directory with `SKILL.md` in it) can
load it; hosts that do not support skills can still use the workflow as a set of
documents.

Install means: copy the whole repository into the host's skills directory (user-level
or project-level), keeping `SKILL.md` at the directory root. Do not copy only
`SKILL.md`: the references, templates, and Lean assets are part of the skill.

## Status legend

| Status | Meaning |
| --- | --- |
| Verified | Exercised end to end while preparing this release. |
| Expected | Follows the same directory + `SKILL.md` format; not end-to-end tested in CI. |
| Generic | No native skill support; use the files as documents or paste `SKILL.md` into the agent's instructions. |

## Matrix

| Host | Recommended install | Status |
| --- | --- | --- |
| DeepSeek Harness (DSH) | `~/.dsh/skills/lean-security-architecture/` (user) or `<project>/.dsh/skills/lean-security-architecture/` | Verified |
| Claude Code | `~/.claude/skills/lean-security-architecture/` (user) or `<project>/.claude/skills/lean-security-architecture/` | Expected |
| Codex | copy into the skills/instructions directory documented by your Codex version, or reference `SKILL.md` from `AGENTS.md` | Expected |
| Cursor | `.cursor/skills/lean-security-architecture/` where supported, otherwise add `SKILL.md` to `.cursor/rules` | Expected |
| Gemini CLI | copy into the skills directory documented by your Gemini CLI version, or reference `SKILL.md` from `GEMINI.md` | Expected |
| Copilot / OpenCode / other agents | no native skill loading: add a one-line pointer to `SKILL.md` in the repository's agent instructions (e.g. `AGENTS.md`, `.github/copilot-instructions.md`) | Generic |

## Install commands

User-level install (replace the destination with your host's skills directory):

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p ~/.claude/skills
cp -R lean-security-architecture ~/.claude/skills/lean-security-architecture
```

Project-level install (recommended when a team pins one version in a repository):

```bash
mkdir -p .claude/skills
cp -R lean-security-architecture .claude/skills/lean-security-architecture
```

Verify the install: the host should list the skill and resolve
`SKILL.md` plus `references/`, `assets/`, and `scripts/` inside the same directory.

## Prerequisites

| Requirement | Needed for | Missing means |
| --- | --- | --- |
| Python 3.9+ | case scaffolding, checks, coverage | you can still read the templates; `new_case.py`/`check.sh` will not run |
| Lean 4.36 + elan | machine-checked model (L2) | use `--no-lean`; the workflow still produces B-level design evidence at most (no model-level proof), never A/S |
| bash 3.2+ | `scripts/check.sh` | run the Python scripts individually |
| git | versioned cases | keep the case directory under your own VCS |

## Known limits

- The skill runs a local Lean model. It does not run your production system, so its
  evidence is model-level (L2), not code-bound (L3).
- The step-by-step workflow assumes a human or agent that can run shell commands.
  Never treat generated files or script output as evidence without reading them.
- The install layout above is a directory copy; there is no package manager contract
  and no automatic update path. Pin a version and re-copy to upgrade.

See [release-checklist.md](release-checklist.md) for the release gate, and the
README's Install section for archive install, upgrade, and uninstall.
