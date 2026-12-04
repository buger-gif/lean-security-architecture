#!/usr/bin/env python3
"""Build a deterministic, release-gated archive for the skill package.

Usage:
    python3 scripts/build_release.py [--version X.Y.Z] [--out dist] [--allow-dirty]

Release gates (all run before a single byte is written):
  * the git worktree must be clean (`git status --porcelain` empty); a dirty
    tree is a hard failure (exit 2) because the archive would not correspond to
    any reviewable commit. `--allow-dirty` downgrades that to a loud warning
    for local experiments and still prints the commit, never for a release;
  * the file list is exactly `git ls-files -z` (plus the generated
    `SHA256SUMS`), so untracked build products, `.lake/`, `__pycache__/`,
    `dist/`, `cases/` and local note files can never leak into the archive;
  * no archive entry may be a symlink (a symlink can carry content from
    outside the repository), and build artefacts or test scratch directories
    must not be tracked;
  * sensitive file names are rejected (`*.env`, `.env*`, `credentials*`,
    `*.pem`, `id_rsa*`, `*.key`);
  * every shipped byte is scanned for secrets (private-key headers, cloud
    access-key ids, GitHub/Slack tokens) and absolute personal paths (Unix
    home directories and Windows user profiles).

Determinism rules:
  * entries are sorted by archive path; every entry uses a fixed timestamp
    (1980-01-01 00:00:00) and fixed Unix permissions (0644, or 0755 for
    executable `.sh` scripts);
  * the archive is built twice in-process and compared byte-for-byte before it
    is published; a mismatch is a hard failure;
  * the zip's entry-name set is compared with the git file list (plus
    `SHA256SUMS`), so nothing can be added or dropped silently.

Output:
  dist/lean-security-architecture-<version>.zip
  dist/SHA256SUMS

Exit codes: 0 = built, 1 = security/content failure, 2 = dirty tree or usage
error.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKAGE_NAME = "lean-security-architecture"
SKILL_NAME = PACKAGE_NAME
FIXED_DATE_TIME = (1980, 1, 1, 0, 0, 0)
FIXED_FILE_MODE = 0o644
EXECUTABLE_FILE_MODE = 0o755
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$")

# Tracked paths that must never enter a release: if git records one of these,
# somebody force-added a build product or scratch directory.
FORBIDDEN_ARCHIVE_PARTS = {
    ".git",
    ".lake",
    "__pycache__",
    "dist",
    "cases",
    "tmp",
    "node_modules",
    ".venv",
    ".audit",
}
FORBIDDEN_ARCHIVE_SUFFIXES = {".pyc", ".pyo", ".olean", ".ilean", ".zip", ".log"}
FORBIDDEN_FILE_NAMES = {".DS_Store", ".sensitive-terms"}
SENSITIVE_FILE_PATTERNS = (
    re.compile(r"^\.env(?:\..*)?$"),        # .env, .env.local, ...
    re.compile(r"^.*\.env$"),               # foo.env
    re.compile(r"^credentials.*$"),
    re.compile(r"^.*\.pem$"),
    re.compile(r"^id_rsa.*$"),
    re.compile(r"^.*\.key$"),
)

# Patterns are built by concatenation so this file does not match its own scan.
_PERSONAL_PATH_PATTERNS = [
    "/Use" + "rs/[A-Za-z0-9_.-]",
    "/ho" + "me/[A-Za-z0-9_.-]",
    "/ro" + "ot/[A-Za-z0-9_.-]",
    "C:" + "\\\\" + "Use" + "rs" + "\\\\",
]
_SECRET_PATTERNS = [
    "-----BEGIN [A-Z0-9 ]*PRIVATE" + " KEY-----",
    "AK" + "IA[0-9A-Z]{16}",
    "AS" + "IA[0-9A-Z]{16}",
    "gh" + "[pousr]_[A-Za-z0-9]{36}",
    "github" + "_pat_[A-Za-z0-9_]{22,}",
    "xo" + "x[baprs]-[A-Za-z0-9-]{10,}",
]
SENSITIVE_CONTENT_RE = re.compile("|".join(_PERSONAL_PATH_PATTERNS + _SECRET_PATTERNS))

# Scanner/checker sources legitimately contain the detection patterns and test
# fixtures. They are still shipped, but content scanning would only match their
# own patterns, not a leak, so they are exempt from the byte scan (same
# documented exception as scripts/check.sh's path scan).
CONTENT_SCAN_EXEMPTIONS = {
    "scripts/check.sh",
    "scripts/validate_skill.py",
    "scripts/build_release.py",
    "tests/run_security_tests.py",
}

VERSION_SKILL_RE = re.compile(r"^\s+version\s*:\s*[\"']?([^\"'\s]+)", re.MULTILINE)


class DirtyTreeError(ValueError):
    """The working tree has uncommitted changes and --allow-dirty was not given."""


def run_git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", "-C", str(REPO_ROOT), *args],
        capture_output=True,
        text=True,
    )


def resolve_version(explicit: str | None) -> str:
    if explicit:
        if VERSION_RE.fullmatch(explicit) is None:
            raise ValueError(f"--version {explicit!r} is not a valid semver")
        return explicit
    skill = REPO_ROOT / "SKILL.md"
    try:
        text = skill.read_text(encoding="utf-8")
    except OSError as exc:
        raise ValueError(f"cannot read SKILL.md to determine version: {exc}") from exc
    match = re.search(r"^metadata:\s*$", text, re.MULTILINE)
    if match:
        tail = text[match.end():]
        stop = re.search(r"^[A-Za-z0-9_.-]+\s*:", tail, re.MULTILINE)
        block = tail[: stop.start()] if stop else tail
        version_match = VERSION_SKILL_RE.search(block)
        if version_match:
            return version_match.group(1)
    package = REPO_ROOT / ".claude-plugin" / "marketplace.json"
    try:
        marketplace = json.loads(package.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        marketplace = {}
    metadata = marketplace.get("metadata") if isinstance(marketplace, dict) else None
    if isinstance(metadata, dict) and isinstance(metadata.get("version"), str):
        return metadata["version"]
    raise ValueError("cannot determine version: pass --version together with --out")


def commit_sha() -> str:
    proc = run_git("rev-parse", "HEAD")
    if proc.returncode != 0:
        raise ValueError(f"not a git repository: {proc.stderr.strip()}")
    return proc.stdout.strip()


def check_clean_tree(allow_dirty: bool) -> list[str]:
    """Return warnings; raise ValueError for a fatal dirty tree."""
    proc = run_git("status", "--porcelain")
    if proc.returncode != 0:
        raise ValueError(f"git status failed: {proc.stderr.strip()}")
    dirty = [line for line in proc.stdout.splitlines() if line.strip()]
    if not dirty:
        return []
    preview = "\n".join(f"  {line}" for line in dirty[:10])
    if len(dirty) > 10:
        preview += f"\n  ... ({len(dirty) - 10} more)"
    if not allow_dirty:
        raise DirtyTreeError(
            "working tree is dirty; refusing to build a release archive from "
            "unreviewed changes. Commit/stash them first, or pass --allow-dirty "
            "for a local experiment (never for an actual release).\n" + preview
        )
    warning = (
        "WARNING: --allow-dirty given; the archive does NOT correspond to a clean "
        "commit and must not be published.\n" + preview
    )
    return [warning]


def manifest_files() -> list[Path]:
    proc = run_git("ls-files", "-z")
    if proc.returncode != 0:
        raise ValueError(f"git ls-files failed: {proc.stderr.strip()}")
    files: list[Path] = []
    for raw in proc.stdout.split("\0"):
        if not raw:
            continue
        relative = Path(raw)
        files.append(relative)
    files.sort(key=lambda item: item.as_posix())
    if not files:
        raise ValueError("git ls-files returned no files")
    return files


def check_manifest_entry(relative: Path) -> str | None:
    """Return a human-readable error, or None when the entry is acceptable."""
    as_posix = relative.as_posix()
    parts = set(relative.parts)
    forbidden_parts = parts & FORBIDDEN_ARCHIVE_PARTS
    if forbidden_parts:
        return (
            f"{as_posix}: build artefact or scratch directory is tracked "
            f"({', '.join(sorted(forbidden_parts))}); it must never be committed or packaged"
        )
    if relative.suffix.lower() in FORBIDDEN_ARCHIVE_SUFFIXES:
        return f"{as_posix}: build artefact suffix is tracked; it must never be packaged"
    if relative.name in FORBIDDEN_FILE_NAMES:
        return f"{as_posix}: local-only file is tracked; it must never be packaged"
    source = REPO_ROOT / relative
    if source.is_symlink():
        return (
            f"{as_posix}: symlink is forbidden in a release archive "
            "(it can carry content from outside the repository)"
        )
    if not source.is_file():
        return f"{as_posix}: tracked entry is missing from the working tree"
    return None


def check_sensitive_file_name(relative: Path) -> str | None:
    name = relative.name.lower()
    for pattern in SENSITIVE_FILE_PATTERNS:
        if pattern.fullmatch(name):
            return f"{relative.as_posix()}: sensitive file name is forbidden in a release"
    return None


def scan_file_content(relative: Path) -> str | None:
    as_posix = relative.as_posix()
    if as_posix in CONTENT_SCAN_EXEMPTIONS:
        return None
    try:
        text = (REPO_ROOT / relative).read_bytes().decode("utf-8", "replace")
    except OSError as exc:
        return f"{as_posix}: cannot read file for scanning: {exc}"
    for line_number, line in enumerate(text.splitlines(), start=1):
        if SENSITIVE_CONTENT_RE.search(line):
            return (
                f"{as_posix}:{line_number}: secret-looking string or absolute "
                "personal path is forbidden in a release archive"
            )
    return None


def verify_manifest(files: list[Path]) -> None:
    errors: list[str] = []
    for relative in files:
        for check in (check_manifest_entry, check_sensitive_file_name, scan_file_content):
            error = check(relative)
            if error:
                errors.append(error)
    if errors:
        raise ValueError("\n".join(errors))


def archive_name(relative: Path) -> str:
    """Top-level directory in the archive equals the skill directory name."""
    return f"{SKILL_NAME}/{relative.as_posix()}"


def entry_mode(relative: Path, source: Path) -> int:
    """Preserve the executable bit for shebang scripts (0755), everything else 0644."""
    try:
        with source.open("rb") as handle:
            shebang = handle.read(2) == b"#!"
    except OSError:
        shebang = False
    if (relative.suffix == ".sh" or shebang) and os.access(source, os.X_OK):
        return EXECUTABLE_FILE_MODE
    return FIXED_FILE_MODE


def _add_entry(archive: zipfile.ZipFile, name: str, payload: bytes, mode: int) -> None:
    info = zipfile.ZipInfo(name, date_time=FIXED_DATE_TIME)
    info.compress_type = zipfile.ZIP_DEFLATED
    info.create_system = 3  # Unix
    info.external_attr = (stat.S_IFREG | mode) << 16
    archive.writestr(info, payload)


def per_file_sums(files: list[Path]) -> bytes:
    """Deterministic `sha256  path` manifest for every shipped file."""
    lines = []
    for relative in files:
        digest = hashlib.sha256((REPO_ROOT / relative).read_bytes()).hexdigest()
        lines.append(f"{digest}  {relative.as_posix()}\n")
    return "".join(lines).encode("utf-8")


def build_archive_bytes(files: list[Path]) -> bytes:
    sums = per_file_sums(files)
    buffer = io.BytesIO()
    with zipfile.ZipFile(
        buffer,
        "w",
        compression=zipfile.ZIP_DEFLATED,
        compresslevel=9,
    ) as archive:
        for relative in files:
            source = REPO_ROOT / relative
            _add_entry(archive, archive_name(relative), source.read_bytes(), entry_mode(relative, source))
        # 包内 SHA256SUMS 记录每个文件的哈希；包本身的外层哈希写在 dist/SHA256SUMS。
        _add_entry(archive, f"{SKILL_NAME}/SHA256SUMS", sums, FIXED_FILE_MODE)
    return buffer.getvalue()


def verify_archive_contents(archive_bytes: bytes, files: list[Path], sums_name: str) -> None:
    with zipfile.ZipFile(io.BytesIO(archive_bytes)) as archive:
        names = archive.namelist()
        expected = sorted(archive_name(relative) for relative in files)
        expected.append(sums_name)
        if sorted(names) != sorted(expected):
            missing = sorted(set(expected) - set(names))
            extra = sorted(set(names) - set(expected))
            raise ValueError(
                "archive entry set does not match the git file list "
                f"(missing: {missing[:5]}, extra: {extra[:5]})"
            )
        for info in archive.infolist():
            mode = (info.external_attr >> 16) & 0o777
            if mode not in {FIXED_FILE_MODE, EXECUTABLE_FILE_MODE}:
                raise ValueError(f"{info.filename}: unexpected permission bits {mode:o}")
            if info.date_time != FIXED_DATE_TIME:
                raise ValueError(f"{info.filename}: unexpected timestamp {info.date_time}")
            if info.filename.startswith("/") or ".." in Path(info.filename).parts:
                raise ValueError(f"{info.filename}: unsafe archive path")


def write_archive(path: Path, archive_bytes: bytes) -> None:
    handle, temporary_name = tempfile.mkstemp(
        prefix=f".{PACKAGE_NAME}-", suffix=".zip.tmp", dir=path.parent
    )
    os.close(handle)
    temporary_path = Path(temporary_name)
    try:
        temporary_path.write_bytes(archive_bytes)
        os.chmod(temporary_path, FIXED_FILE_MODE)
        os.replace(temporary_path, path)
    except OSError:
        temporary_path.unlink(missing_ok=True)
        raise


def write_sums(path: Path, archive_path: Path, digest: str) -> None:
    payload = f"{digest}  {archive_path.name}\n".encode("utf-8")
    handle, temporary_name = tempfile.mkstemp(prefix=".SHA256SUMS-", suffix=".tmp", dir=path.parent)
    with os.fdopen(handle, "wb") as temporary_sums:
        temporary_sums.write(payload)
    os.chmod(temporary_name, FIXED_FILE_MODE)
    os.replace(temporary_name, path)


def build(version: str, out_dir: Path, allow_dirty: bool) -> int:
    warnings: list[str] = []
    try:
        warnings.extend(check_clean_tree(allow_dirty))
        sha = commit_sha()
        files = manifest_files()
        verify_manifest(files)
    except DirtyTreeError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 2
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    for warning in warnings:
        print(warning, file=sys.stderr)

    out_dir.mkdir(parents=True, exist_ok=True)
    archive_path = out_dir / f"{PACKAGE_NAME}-{version}.zip"
    sums_path = out_dir / "SHA256SUMS"
    sums_name = f"{SKILL_NAME}/SHA256SUMS"

    try:
        first = build_archive_bytes(files)
        second = build_archive_bytes(files)
        if first != second:
            raise ValueError("non-deterministic archive: two builds differ byte-for-byte")
        verify_archive_contents(first, files, sums_name)
        archive_bytes = first
        write_archive(archive_path, archive_bytes)
        write_sums(sums_path, archive_path, hashlib.sha256(archive_bytes).hexdigest())
    except (OSError, ValueError) as exc:
        print(f"FAIL: cannot build archive: {exc}", file=sys.stderr)
        return 1

    final_digest = hashlib.sha256(archive_bytes).hexdigest()
    try:
        displayed = archive_path.relative_to(Path.cwd())
    except ValueError:
        displayed = archive_path
    print(f"OK: wrote {displayed}")
    print(f"files: {len(files)} (+SHA256SUMS)  commit: {sha}")
    print(f"deterministic: OK ({final_digest})")
    print(f"archive sha256: {final_digest}")
    print(f"sums: {sums_path}")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build a deterministic release zip")
    parser.add_argument("--version", default=None, help="release version (default: SKILL.md metadata.version)")
    parser.add_argument("--out", default="dist", help="output directory (default: dist)")
    parser.add_argument(
        "--allow-dirty",
        action="store_true",
        help="build from a dirty working tree (local experiments only; never release)",
    )
    args = parser.parse_args(argv)

    try:
        version = resolve_version(args.version)
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    out_dir = Path(args.out)
    if not out_dir.is_absolute():
        out_dir = (Path.cwd() / out_dir).resolve()
    return build(version, out_dir, args.allow_dirty)


if __name__ == "__main__":
    sys.exit(main())