# Security Policy

## What this repository is

This repository is a **methodology and toolkit** (an Agent Skill) for producing
reviewable security-architecture decisions with Lean 4. It is not a security
product, it does not enforce anything at runtime, and its conclusions are only
as strong as the assumptions recorded in the generated proof certificates.

## Supported versions

| Version | Supported          |
|---------|--------------------|
| 0.5.x   | Yes (current)      |
| < 0.5   | No                 |

## Reporting a vulnerability

This repository ships scripts, templates and Lean models. Relevant reports
include, for example:

- a script that can write outside the directory it is given;
- a template or check script that silently passes when it should fail;
- a security claim in the documentation that is wrong or misleading.

Please report such issues **privately** through GitHub Security Advisories
("Report a vulnerability" on the repository's Security tab) instead of a public
issue, and include:

1. affected file(s) and version/commit;
2. a minimal reproduction (command or case directory);
3. impact: what a user could be misled into doing.

We aim to acknowledge reports within 7 days and to publish a fix or a documented
decision within 30 days. Do not include secrets or other people's personal data
in a report.

## Out of scope

- Real-world vulnerability findings about third-party products mentioned in the
  documentation (report those to the affected vendor);
- Missing hardening in a user's own deployment (this repository cannot know your
  platform, network or identity setup);
- The security of a design that a user produced with this skill: responsibility
  stays with that design's decision owner.
