#!/usr/bin/env python3
"""Build a deterministic release archive for the skill package.

Usage:
    python3 scripts/build_release.py [--version X.Y.Z] [--out dist]

Produces:
  dist/lean-security-architecture-<version>.zip
  dist/SHA256SUMS

Determinism rules:
  * files are sorted by their archive path;
  * every entry is written with a fixed timestamp (1980-01-01 00:00:00) and
    fixed Unix permissions (0644, or 0755 for executable scripts);
  * deflate compression uses a fixed level and the same Python/zlib build.

Excluded from the archive: .git/, dist/, cases/, .lake/, __pycache__/,
*.pyc, *.olean, *.ilean, .DS_Store, *.zip, .sensitive-terms, tmp/, .audit/.

Exit codes: 0 = built, 1 = failure, 2 = usage error.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKAGE_NAME = "lean-security-architecture"
SKILL_NAME = PACKAGE_NAME
FIXED_DATE_TIME = (1980, 1, 1, 0, 0, 0)
EXCLUDE_DIRS = {
    ".git",
    ".lake",
    "__pycache__",
    "dist",
    "cases",
    "tmp",
    ".audit",
    "node_modules",
    ".venv",
}
EXCLUDE_SUFFIXES = {".pyc", ".pyo", ".olean", ".ilean", ".zip"}
EXCLUDE_NAMES = {".DS_Store", ".sensitive-terms"}
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$")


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
        version_match = re.search(r"^\s+version\s*:\s*[\"']?([^\"'\s]+)", block, re.MULTILINE)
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


def should_skip(relative: Path) -> bool:
    parts = relative.parts
    if any(part in EXCLUDE_DIRS for part in parts):
        return True
    if relative.name in EXCLUDE_NAMES:
        return True
    # `lake` writes a dependency manifest next to a case/example's lakefile;
    # the shipped example contract is exactly four Lean files, so drop it.
    if relative.name == "lake-manifest.json" and "examples" in parts:
        return True
    if relative.suffix.lower() in EXCLUDE_SUFFIXES:
        return True
    if relative.name.endswith(".zip"):
        return True
    return False


def collect_files() -> list[Path]:
    files: list[Path] = []
    for path in REPO_ROOT.rglob("*"):
        if not path.is_file():
            continue
        relative = path.relative_to(REPO_ROOT)
        if should_skip(relative):
            continue
        files.append(relative)
    files.sort(key=lambda item: item.as_posix())
    return files


def archive_name(relative: Path) -> str:
    """Top-level directory in the archive equals the skill directory name."""
    return f"{SKILL_NAME}/{relative.as_posix()}"


def write_zip(archive_path: Path, files: list[Path]) -> None:
    with zipfile.ZipFile(
        archive_path,
        "w",
        compression=zipfile.ZIP_DEFLATED,
        compresslevel=9,
    ) as archive:
        for relative in files:
            source = REPO_ROOT / relative
            info = zipfile.ZipInfo(archive_name(relative), date_time=FIXED_DATE_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3  # Unix
            mode = 0o755 if os.access(source, os.X_OK) and relative.suffix == ".sh" else 0o644
            info.external_attr = (0o100000 | mode) << 16
            archive.writestr(info, source.read_bytes())


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build a deterministic release zip")
    parser.add_argument("--version", default=None, help="release version (default: SKILL.md metadata.version)")
    parser.add_argument("--out", default="dist", help="output directory (default: dist)")
    args = parser.parse_args(argv)

    try:
        version = resolve_version(args.version)
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    out_dir = Path(args.out)
    if not out_dir.is_absolute():
        out_dir = (Path.cwd() / out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    files = collect_files()
    if not files:
        print("FAIL: no files to package", file=sys.stderr)
        return 1

    archive_path = out_dir / f"{PACKAGE_NAME}-{version}.zip"
    digest_path = out_dir / "SHA256SUMS"
    if archive_path.exists():
        archive_path.unlink()

    handle, temporary_name = tempfile.mkstemp(prefix=f".{PACKAGE_NAME}-", suffix=".zip.tmp", dir=out_dir)
    os.close(handle)
    temporary_path = Path(temporary_name)
    try:
        write_zip(temporary_path, files)
        os.chmod(temporary_path, 0o644)
        os.replace(temporary_path, archive_path)
    except Exception as exc:  # noqa: BLE001 - report and keep the tree clean
        temporary_path.unlink(missing_ok=True)
        print(f"FAIL: cannot build archive: {exc}", file=sys.stderr)
        return 1

    digest = sha256_file(archive_path)
    sums_line = f"{digest}  {archive_path.name}\n"
    handle, temporary_name = tempfile.mkstemp(prefix=".SHA256SUMS-", suffix=".tmp", dir=out_dir)
    with os.fdopen(handle, "w", encoding="utf-8", newline="\n") as temporary_sums:
        temporary_sums.write(sums_line)
    os.chmod(temporary_name, 0o644)
    os.replace(temporary_name, digest_path)

    print(f"OK: wrote {archive_path.relative_to(Path.cwd()) if out_dir.is_relative_to(Path.cwd()) else archive_path}")
    print(f"files: {len(files)}")
    print(f"sha256: {digest}")
    print(f"sums: {digest_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())