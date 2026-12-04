#!/usr/bin/env python3
"""Self-check the Agent Skill package (SKILL.md, references, links, paths, versions).

Usage:
    python3 scripts/validate_skill.py [--terms <file>] [--require-terms]

    --terms <file>   read a private, never-committed term list (one regular
                     expression per line) and fail if any shipped file matches
                     it (real names, org names, product names, host names);
                     .sensitive-terms in the repository root is used by
                     default, SENSITIVE_TERMS is accepted as a fallback
    --require-terms  fail closed (exit 2) when no term list is configured;
                     release gates should pass this flag

Checks:
  * SKILL.md YAML frontmatter: name (kebab-case, <= 64 chars, equals the
    directory name, or starts it for GitHub archive directories such as
    `lean-security-architecture-main`), description (200..500 characters),
    license, metadata.version;
  * version consistency: SKILL.md == CHANGELOG.md latest release == marketplace
    metadata/plugin versions (and package.json when present);
  * every markdown relative link resolves inside the repository;
  * every `references/...`, `scripts/...`, `assets/...`, `tests/...`,
    `examples/...` path shown in code blocks / inline code exists (placeholders
    such as `<dir>` are ignored);
  * no unreplaced double-brace placeholders outside assets/templates/ (a bare
    `{{...}}` in shipped documentation is an unreplaced template placeholder;
    GitHub Actions `${{ ... }}` and inline-code examples are ignored);
  * no absolute personal paths (/Users/<name>, /home/<name>, /root/<name>,
    C:\\Users\\<name>);
  * no secret-looking strings (private-key headers, cloud access-key ids,
    GitHub/Slack tokens) anywhere in the package, including fenced code blocks;
  * no internal design reference (design-record paths or design numbers):
    design records are internal provenance, not skill content;
  * no match for the private term list (names, organizations, hosts) when one
    is configured.

Exit codes: 0 = OK, 1 = errors, 2 = usage or term-list environment problem.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SKILL_PATH = REPO_ROOT / "SKILL.md"
CHANGELOG_PATH = REPO_ROOT / "CHANGELOG.md"
MARKETPLACE_PATH = REPO_ROOT / ".claude-plugin" / "marketplace.json"
PACKAGE_PATH = REPO_ROOT / "package.json"
CITATION_PATH = REPO_ROOT / "CITATION.cff"

SKIP_DIRS = {
    ".git",
    ".lake",
    "__pycache__",
    "node_modules",
    ".venv",
    "dist",
    "cases",
    "tmp",
}
TEXT_SUFFIXES = {
    ".md",
    ".json",
    ".toml",
    ".yml",
    ".yaml",
    ".txt",
    ".sh",
    ".py",
    ".lean",
    ".html",
    ".css",
    ".js",
    ".mjs",
    ".cjs",
    ".ts",
}
DOC_SUFFIXES = {".md", ".json", ".yml", ".yaml", ".txt", ".html"}
DOC_EXCLUDE_PREFIXES = ("scripts/", "tests/", "assets/templates/", "__pycache__/")
PLACEHOLDER_SCAN_FILES = {"SKILL.md", "README.md", "README.en.md"}
PLACEHOLDER_SCAN_PREFIXES = ("references/",)
PATH_PREFIXES = ("references/", "scripts/", "assets/", "tests/", "examples/", "docs/")
PATH_TOKEN_RE = re.compile(
    r"(?<![\w./-])((?:references|scripts|assets|tests|examples|docs)/"
    r"[A-Za-z0-9_./-]*[A-Za-z0-9_-])"
)
MARKDOWN_LINK_RE = re.compile(r"!?\[[^\]]*\]\(\s*([^)\s]+)\s*\)")
FENCE_RE = re.compile(r"^\s*(```|~~~)")
INLINE_CODE_RE = re.compile(r"`[^`\n]*`")

# Built by concatenation so this file does not match its own scan.
PERSONAL_PATH_PATTERNS = [
    "/Use" + "rs/[A-Za-z0-9_.-]",
    "/ho" + "me/[A-Za-z0-9_.-]",
    "/ro" + "ot/[A-Za-z0-9_.-]",
    "C:" + "\\\\" + "Use" + "rs" + "\\\\",
]
PERSONAL_PATH_RE = re.compile("|".join(PERSONAL_PATH_PATTERNS))
SECRET_PATTERNS = [
    "-----BEGIN [A-Z0-9 ]*PRIVATE" + " KEY-----",
    "AK" + "IA[0-9A-Z]{16}",
    "AS" + "IA[0-9A-Z]{16}",
    "gh" + "[pousr]_[A-Za-z0-9]{36}",
    "github" + "_pat_[A-Za-z0-9_]{22,}",
    "xo" + "x[baprs]-[A-Za-z0-9-]{10,}",
]
SECRET_RE = re.compile("|".join(SECRET_PATTERNS))
# Split literals so this file does not match its own scan.
INTERNAL_DESIGN_RE = re.compile(
    r"(?i)(?:\bdesig" + r"ns/|\bdesig" + r"n\s+0\d{3}\b)"
)
# GitHub Actions uses "${{ ... }}"; only bare double-brace placeholders are errors.
PLACEHOLDER_RE = re.compile(r"(?<!\$)\{\{[^}]*\}\}")
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$")
CHANGELOG_VERSION_RE = re.compile(r"^##\s+\[(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?)\]", re.MULTILINE)
NAME_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


class TermError(RuntimeError):
    """The term list is required but missing/invalid (environment problem)."""


def load_terms(explicit: str | None) -> list[re.Pattern[str]]:
    """Load the private term list (one regular expression per line).

    Sources, in order: --terms file, .sensitive-terms, SENSITIVE_TERMS env.
    Empty lines and lines starting with '#' are ignored. Raises TermError for
    an unreadable file or an invalid regular expression.
    """
    patterns: list[str] = []
    if explicit:
        try:
            text = Path(explicit).read_text(encoding="utf-8")
        except OSError as exc:
            raise TermError(f"cannot read --terms file {explicit}: {exc}") from exc
        patterns.extend(text.splitlines())
    else:
        local = REPO_ROOT / ".sensitive-terms"
        if local.is_file():
            patterns.extend(local.read_text(encoding="utf-8", errors="replace").splitlines())
        env = os.environ.get("SENSITIVE_TERMS", "")
        if env:
            patterns.extend(env.replace(",", "\n").splitlines())
    compiled: list[re.Pattern[str]] = []
    for pattern in patterns:
        stripped = pattern.strip()
        if not stripped or stripped.startswith("#"):
            continue
        try:
            compiled.append(re.compile(stripped))
        except re.error as exc:
            raise TermError(f"invalid regular expression in term list: {stripped!r} ({exc})") from exc
    return compiled


class Checker:
    def __init__(self, terms: list[re.Pattern[str]] | None = None) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []
        self.terms = terms or []

    def error(self, message: str) -> None:
        self.errors.append(message)

    def warn(self, message: str) -> None:
        self.warnings.append(message)

    # ------------------------------------------------------------------ #
    # scanning helpers
    # ------------------------------------------------------------------ #
    def iter_text_files(self):
        for path in sorted(REPO_ROOT.rglob("*")):
            if not path.is_file():
                continue
            relative = path.relative_to(REPO_ROOT)
            if any(part in SKIP_DIRS for part in relative.parts):
                continue
            if path.suffix.lower() in TEXT_SUFFIXES:
                yield relative, path

    @staticmethod
    def read(path: Path) -> str:
        try:
            return path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            return ""

    # ------------------------------------------------------------------ #
    # frontmatter
    # ------------------------------------------------------------------ #
    @staticmethod
    def parse_frontmatter(text: str) -> tuple[dict | None, str | None]:
        lines = text.splitlines()
        if not lines or lines[0].strip() != "---":
            return None, "SKILL.md must start with a YAML frontmatter block delimited by '---'"
        end = None
        for index in range(1, len(lines)):
            if lines[index].strip() == "---":
                end = index
                break
        if end is None:
            return None, "SKILL.md frontmatter is not closed with '---'"

        data: dict = {}
        current: str | None = None
        index = 0
        block = lines[1:end]
        while index < len(block):
            raw = block[index]
            index += 1
            if not raw.strip() or raw.lstrip().startswith("#"):
                continue
            match = re.match(r"^(\s*)([A-Za-z0-9_.-]+)\s*:\s*(.*)$", raw)
            if match is None:
                continue
            indent = len(match.group(1))
            key = match.group(2)
            value = match.group(3).strip()
            if indent == 0:
                if value in {"|", ">", "|-", ">-"}:
                    collected: list[str] = []
                    while index < len(block):
                        candidate = block[index]
                        if candidate.strip() and len(candidate) - len(candidate.lstrip(" ")) == 0:
                            break
                        collected.append(candidate.strip())
                        index += 1
                    data[key] = (" " if value.startswith(">") else "\n").join(
                        item for item in collected if item
                    )
                    current = None
                else:
                    data[key] = strip_quotes(value)
                    current = key
            else:
                container = data.get(current) if current else None
                if not isinstance(container, dict):
                    container = {}
                    if current:
                        data[current] = container
                container[key] = strip_quotes(value)
        return data, None

    # ------------------------------------------------------------------ #
    # individual checks
    # ------------------------------------------------------------------ #
    def check_frontmatter(self) -> dict | None:
        if not SKILL_PATH.is_file():
            self.error("SKILL.md is missing")
            return None
        text = self.read(SKILL_PATH)
        frontmatter, error = self.parse_frontmatter(text)
        if error:
            self.error(error)
            return None
        assert frontmatter is not None

        name = frontmatter.get("name")
        if not isinstance(name, str) or not name:
            self.error("SKILL.md frontmatter: 'name' is required")
        else:
            if len(name) > 64:
                self.error(f"SKILL.md frontmatter: name is {len(name)} chars (max 64)")
            if NAME_RE.fullmatch(name) is None:
                self.error(f"SKILL.md frontmatter: name {name!r} is not kebab-case")
            if name != REPO_ROOT.name:
                self.warn(
                    f"SKILL.md frontmatter: name {name!r} differs from directory name "
                    f"{REPO_ROOT.name!r}; hosts address skills by the frontmatter name, so "
                    f"this is fine, but renaming the directory to {name!r} keeps installs "
                    "canonical (archive names such as "
                    f"{name}-main are common)."
                )

        description = frontmatter.get("description")
        if not isinstance(description, str) or not description.strip():
            self.error("SKILL.md frontmatter: 'description' is required")
        elif not 200 <= len(description) <= 500:
            self.error(
                f"SKILL.md frontmatter: description is {len(description)} chars (must be 200..500)"
            )

        license_value = frontmatter.get("license")
        if not isinstance(license_value, str) or not license_value.strip():
            self.error("SKILL.md frontmatter: 'license' is required")

        metadata = frontmatter.get("metadata")
        version = metadata.get("version") if isinstance(metadata, dict) else None
        if not isinstance(version, str) or not version.strip():
            self.error("SKILL.md frontmatter: 'metadata.version' is required")
        elif VERSION_RE.fullmatch(version) is None:
            self.error(f"SKILL.md frontmatter: metadata.version {version!r} is not semver")
        return frontmatter

    def check_versions(self, frontmatter: dict | None) -> str | None:
        version = None
        if isinstance(frontmatter, dict):
            metadata = frontmatter.get("metadata")
            if isinstance(metadata, dict) and isinstance(metadata.get("version"), str):
                version = metadata["version"].strip()
        if not version:
            return None

        changelog = self.read(CHANGELOG_PATH) if CHANGELOG_PATH.is_file() else ""
        if not changelog:
            self.error("CHANGELOG.md is missing or empty")
        else:
            match = CHANGELOG_VERSION_RE.search(changelog)
            if match is None:
                self.error("CHANGELOG.md has no released version heading (## [x.y.z] ...)")
            elif match.group(1) != version:
                self.error(
                    f"version mismatch: SKILL.md metadata.version={version!r} "
                    f"but CHANGELOG.md latest release={match.group(1)!r}"
                )

        if MARKETPLACE_PATH.is_file():
            try:
                marketplace = json.loads(self.read(MARKETPLACE_PATH))
            except json.JSONDecodeError as exc:
                self.error(f".claude-plugin/marketplace.json is not valid JSON: {exc}")
                marketplace = {}
            metadata = marketplace.get("metadata") if isinstance(marketplace, dict) else None
            if isinstance(metadata, dict) and "version" in metadata:
                if metadata["version"] != version:
                    self.error(
                        f"version mismatch: marketplace metadata.version={metadata['version']!r} "
                        f"!= {version!r}"
                    )
            plugins = marketplace.get("plugins") if isinstance(marketplace, dict) else None
            for plugin in plugins or []:
                if isinstance(plugin, dict) and "version" in plugin and plugin["version"] != version:
                    self.error(
                        f"version mismatch: marketplace plugin "
                        f"{plugin.get('name')!r} version={plugin['version']!r} != {version!r}"
                    )

        if PACKAGE_PATH.is_file():
            try:
                package = json.loads(self.read(PACKAGE_PATH))
            except json.JSONDecodeError as exc:
                self.error(f"package.json is not valid JSON: {exc}")
                package = {}
            if isinstance(package, dict) and "version" in package and package["version"] != version:
                self.error(
                    f"version mismatch: package.json version={package['version']!r} != {version!r}"
                )

        if CITATION_PATH.is_file():
            citation = self.read(CITATION_PATH)
            match = re.search(r"^version:\s*['\"]?([0-9]+\.[0-9]+\.[0-9]+)", citation, re.MULTILINE)
            if match is None:
                self.error("CITATION.cff has no 'version:' field")
            elif match.group(1) != version:
                self.error(
                    f"version mismatch: CITATION.cff version={match.group(1)!r} != {version!r}"
                )

        for readme_name in ("README.md", "README.en.md"):
            readme_path = REPO_ROOT / readme_name
            if not readme_path.is_file():
                continue
            readme = self.read(readme_path)
            if version not in readme:
                self.error(
                    f"version mismatch: {readme_name} does not mention current version {version!r}"
                )
        return version

    def check_markdown_links(self) -> None:
        for relative, path in self.iter_text_files():
            if path.suffix.lower() != ".md":
                continue
            if relative.parts and relative.parts[0] in {"assets"} and len(relative.parts) > 1 \
                    and relative.parts[1] == "templates":
                continue
            text = self.read(path)
            in_fence = False
            for line in text.splitlines():
                if FENCE_RE.match(line):
                    in_fence = not in_fence
                    continue
                if in_fence:
                    continue
                for target in MARKDOWN_LINK_RE.findall(line):
                    target = target.strip().strip("'\"")
                    if not target or target.startswith(("#", "/", "//")):
                        continue
                    if re.match(r"^[A-Za-z][A-Za-z0-9+.-]*:", target):
                        continue  # http:, https:, mailto: ...
                    if "{{" in target or "<" in target or ">" in target:
                        continue
                    candidate = (path.parent / target.split("#", 1)[0]).resolve()
                    try:
                        candidate.relative_to(REPO_ROOT)
                    except ValueError:
                        self.error(
                            f"{relative}: link target {target!r} escapes the repository"
                        )
                        continue
                    if not candidate.exists():
                        self.error(f"{relative}: broken relative link {target!r}")

    def check_code_paths(self) -> None:
        seen: set[tuple[str, str]] = set()
        for relative, path in self.iter_text_files():
            if path.suffix.lower() not in DOC_SUFFIXES:
                continue
            if any(relative.as_posix().startswith(prefix) for prefix in DOC_EXCLUDE_PREFIXES):
                continue
            text = self.read(path)
            code_chunks: list[str] = []
            in_fence = False
            for line in text.splitlines():
                if FENCE_RE.match(line):
                    in_fence = not in_fence
                    continue
                code_chunks.append(line if in_fence else "")
            code_chunks.extend(re.findall(r"`([^`\n]+)`", text))
            for chunk in code_chunks:
                for token in PATH_TOKEN_RE.findall(chunk):
                    token = token.rstrip(".,;:)")
                    if "..." in token or "*" in token or token.endswith("/.."):
                        continue
                    if any(character in token for character in "<>{}$") or "//" in token:
                        continue
                    if token.startswith(PATH_PREFIXES) is False:
                        continue
                    if (relative.as_posix(), token) in seen:
                        continue
                    seen.add((relative.as_posix(), token))
                    if not (REPO_ROOT / token).exists():
                        self.error(f"{relative}: code block references missing path {token!r}")

    def check_placeholders(self) -> None:
        # Templates are the only place where `{{...}}` is allowed: every other
        # shipped text document must contain fully substituted content. Inline
        # code is stripped first because documentation may legitimately explain
        # the placeholder syntax with `{{...}}`; `${{ ... }}` (GitHub Actions)
        # is not a bare placeholder.
        for relative, path in self.iter_text_files():
            if path.suffix.lower() not in DOC_SUFFIXES:
                continue
            as_posix = relative.as_posix()
            if as_posix.startswith("assets/templates/"):
                continue
            for line_number, line in enumerate(self.read(path).splitlines(), start=1):
                bare = INLINE_CODE_RE.sub("", line)
                if PLACEHOLDER_RE.search(bare):
                    self.error(
                        f"{as_posix}:{line_number}: unreplaced {{{{...}}}} placeholder "
                        "outside assets/templates/"
                    )
                    break

    def check_terms(self) -> None:
        """Fail if any shipped text file matches the private term list."""
        for relative, path in self.iter_text_files():
            text = self.read(path)
            if not text:
                continue
            for line_number, line in enumerate(text.splitlines(), start=1):
                for pattern in self.terms:
                    if pattern.search(line):
                        self.error(
                            f"{relative.as_posix()}:{line_number}: matches the private "
                            f"term list ({pattern.pattern!r}); words/names on that list "
                            "must not appear in the package"
                        )
                        break

    def check_forbidden_content(self) -> None:
        for relative, path in self.iter_text_files():
            text = self.read(path)
            for line_number, line in enumerate(text.splitlines(), start=1):
                if PERSONAL_PATH_RE.search(line):
                    self.error(
                        f"{relative.as_posix()}:{line_number}: absolute personal path is forbidden"
                    )
                if SECRET_RE.search(line):
                    self.error(
                        f"{relative.as_posix()}:{line_number}: "
                        "secret-looking string is forbidden"
                    )
                if (
                    INTERNAL_DESIGN_RE.search(line)
                    and not relative.as_posix().startswith("tests/")
                ):
                    self.error(
                        f"{relative.as_posix()}:{line_number}: internal design "
                        "reference is forbidden; design records are internal "
                        "provenance, not skill content"
                    )

    # ------------------------------------------------------------------ #
    def run(self) -> int:
        frontmatter = self.check_frontmatter()
        self.check_versions(frontmatter)
        self.check_markdown_links()
        self.check_code_paths()
        self.check_placeholders()
        self.check_terms()
        self.check_forbidden_content()
        for warning in self.warnings:
            print(f"WARN: {warning}")
        if self.errors:
            for error in self.errors:
                print(f"ERROR: {error}")
            print(f"FAILED: validate_skill ({len(self.errors)} error(s))", file=sys.stderr)
            return 1
        print("OK: validate_skill")
        return 0


def strip_quotes(value: str) -> str:
    if len(value) >= 2 and value[0] == value[-1] and value[0] in {'"', "'"}:
        return value[1:-1]
    return value


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Self-check the Agent Skill package")
    parser.add_argument(
        "--terms",
        default=None,
        help="private term list file (one regex per line; never commit it)",
    )
    parser.add_argument(
        "--require-terms",
        action="store_true",
        help="fail closed (exit 2) when no private term list is configured",
    )
    args = parser.parse_args(argv)
    try:
        terms = load_terms(args.terms)
    except TermError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    if not terms and not os.environ.get("SENSITIVE_TERMS") and not (REPO_ROOT / ".sensitive-terms").is_file():
        if args.require_terms:
            print(
                "error: --require-terms was given but neither --terms, "
                ".sensitive-terms nor SENSITIVE_TERMS provides a term list",
                file=sys.stderr,
            )
            return 2
        print(
            "warning: no private term list configured; names/organizations cannot be "
            "checked. Release gates must pass --require-terms with a term list.",
            file=sys.stderr,
        )
    return Checker(terms).run()


if __name__ == "__main__":
    sys.exit(main())