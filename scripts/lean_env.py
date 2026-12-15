#!/usr/bin/env python3
"""Resolve a usable Lean 4 toolchain without relying on the elan shim.

`$HOME/.elan/bin/lean` and `$HOME/.elan/bin/lake` are shims: when the pinned
toolchain is absent, or elan decides to download/update, they can block for a
long time (observed: `lean --version` through the shim hangs past 20s, while
`$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean --version`
returns in ~0.3s). Every repo script that needs Lean goes through this resolver:

  1. explicit `--lake-bin`, `LAKE_BIN`/`LAKE` or `LEAN_TOOLCHAIN_BIN` (absolute
     paths), so CI and unusual installs can pin the binary;
  2. `$ELAN_HOME/toolchains/*/bin` whose `lean --version` matches the
     `lean-toolchain` next to the project (request dir or one of its parents);
  3. another installed elan toolchain, with a warning when the version differs;
  4. `lake` found on PATH (possibly the elan shim), probed with a timeout.

All probes use a timeout, so a stuck shim fails with an actionable message
instead of hanging the caller.

Usage:
    python3 scripts/lean_env.py --request-dir assets/lean          # describe
    python3 scripts/lean_env.py --request-dir assets/lean --shell  # eval-able
    python3 scripts/lean_env.py --request-dir assets/lean --json
    python3 scripts/lean_env.py --lake-bin /abs/toolchain/bin/lake --json

Exit codes: 0 = resolved, 2 = no usable toolchain (the message explains the fix).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PROBE_TIMEOUT = 15.0
SHIM_PROBE_TIMEOUT = 8.0
VERSION_RE = re.compile(r"(\d+\.\d+\.\d+)")

HINT = """\
Install Lean 4 with elan (the repository pins leanprover/lean4:v4.36.0):

  curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
  source "$HOME/.elan/env"

Or point the scripts at an already installed toolchain:

  export LEAN_TOOLCHAIN_BIN="$HOME/.elan/toolchains/<toolchain-name>/bin"

`source "$HOME/.elan/env"` only adds the elan shim to PATH; the scripts then
prefer the real binary at $HOME/.elan/toolchains/*/bin, so a slow shim cannot
block them. Repository checks without Lean: ./scripts/check.sh --no-lean
"""


class LeanEnvError(RuntimeError):
    """No usable Lean toolchain could be resolved."""


@dataclass(frozen=True)
class LeanEnv:
    lake: str
    lean: str
    bin_dir: str
    version: str | None
    desired: str | None
    source: str

    def subprocess_env(self) -> dict[str, str]:
        """Environment whose PATH starts with this toolchain's bin directory."""
        env = dict(os.environ)
        env["PATH"] = self.bin_dir + os.pathsep + env.get("PATH", "")
        return env

    def as_dict(self) -> dict[str, object]:
        return {
            "lake": self.lake,
            "lean": self.lean,
            "bin_dir": self.bin_dir,
            "version": self.version,
            "desired": self.desired,
            "source": self.source,
        }


def _int_env(name: str, default: int) -> int:
    try:
        value = int(os.environ.get(name, ""))
    except ValueError:
        return default
    return value if value > 0 else default


def _probe_timeout() -> float:
    raw = os.environ.get("LEAN_PROBE_TIMEOUT", "")
    try:
        value = float(raw)
    except ValueError:
        return DEFAULT_PROBE_TIMEOUT
    return value if value > 0 else DEFAULT_PROBE_TIMEOUT


def _probe_lean(bin_dir: Path, timeout: float) -> tuple[str | None, str]:
    """Run `<bin_dir>/lean --version`; return (version, error detail)."""
    lean = bin_dir / "lean"
    if not lean.is_file():
        return None, f"{lean} does not exist"
    try:
        result = subprocess.run(
            [str(lean), "--version"],
            capture_output=True,
            text=True,
            timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return None, f"{lean} --version timed out after {timeout:g}s"
    except OSError as exc:
        return None, f"{lean} could not run: {exc}"
    output = (result.stdout or "") + (result.stderr or "")
    match = VERSION_RE.search(output)
    if result.returncode != 0 or match is None:
        return None, f"{lean} --version failed (exit {result.returncode}): {output.strip()[:200]}"
    return match.group(1), ""


def _version_key(version: str | None) -> tuple[int, ...]:
    if not version:
        return ()
    return tuple(int(part) for part in version.split(".") if part.isdigit())


def _toolchain_spec(request_dir: Path | None) -> tuple[Path | None, str | None]:
    """Find the nearest `lean-toolchain` and return (dir, version)."""
    start = request_dir or REPO_ROOT
    try:
        candidates = [start, *start.parents[:4]]
    except OSError:
        candidates = [start]
    for directory in candidates:
        spec_path = directory / "lean-toolchain"
        if spec_path.is_file():
            try:
                text = spec_path.read_text(encoding="utf-8").strip()
            except OSError:
                continue
            match = VERSION_RE.search(text)
            return directory, match.group(1) if match else None
    return None, None


def _elan_home() -> Path:
    configured = os.environ.get("ELAN_HOME", "").strip()
    return Path(configured).expanduser() if configured else Path.home() / ".elan"


def _elan_toolchain_bins() -> list[Path]:
    root = _elan_home() / "toolchains"
    if not root.is_dir():
        return []
    return sorted(
        (child / "bin" for child in root.iterdir() if (child / "bin" / "lean").is_file()),
        key=lambda path: str(path),
    )


def _explicit_bin() -> Path | None:
    for name in ("LEAN_TOOLCHAIN_BIN", "LEAN_BIN"):
        raw = os.environ.get(name, "").strip()
        if raw:
            return Path(raw).expanduser()
    return None


def _explicit_lake() -> Path | None:
    for name in ("LAKE_BIN", "LAKE"):
        raw = os.environ.get(name, "").strip()
        if raw:
            return Path(raw).expanduser()
    return None


def _env_from_lake(lake: Path, version: str | None, desired: str | None,
                   source: str) -> LeanEnv:
    lake = lake.resolve()
    bin_dir = lake.parent
    lean = bin_dir / "lean"
    return LeanEnv(
        lake=str(lake),
        lean=str(lean),
        bin_dir=str(bin_dir),
        version=version,
        desired=desired,
        source=source,
    )


def resolve_lean_env(request_dir: str | os.PathLike[str] | None = None,
                     lake_bin: str | os.PathLike[str] | None = None,
                     probe_timeout: float | None = None) -> LeanEnv:
    """Return the best available Lean toolchain, or raise LeanEnvError."""
    timeout = probe_timeout if probe_timeout is not None else _probe_timeout()
    spec_dir, desired = _toolchain_spec(Path(request_dir).expanduser().resolve()
                                        if request_dir is not None else None)

    # 1) Explicit binary, highest priority: never probe the elan shim first.
    explicit: Path | None = None
    if lake_bin:
        explicit = Path(lake_bin).expanduser()
    elif _explicit_lake() is not None:
        explicit = _explicit_lake()
    elif _explicit_bin() is not None:
        explicit = _explicit_bin() / "lake"  # type: ignore[operator]
    if explicit is not None:
        if not explicit.is_file():
            raise LeanEnvError(f"explicit Lean lake binary not found: {explicit}\n\n{HINT}")
        version, detail = _probe_lean(explicit.parent, timeout)
        if version is None:
            raise LeanEnvError(
                f"explicit Lean toolchain is not usable: {detail}\n\n{HINT}"
            )
        return _env_from_lake(explicit, version, desired, "explicit path")

    # 2) Installed elan toolchains: match the pinned version first.
    candidates = _elan_toolchain_bins()
    best_mismatch: tuple[tuple[int, ...], Path, str] | None = None
    for bin_dir in candidates:
        version, _detail = _probe_lean(bin_dir, timeout)
        if version is None:
            continue
        if desired is not None and version == desired:
            return _env_from_lake(bin_dir / "lake", version, desired,
                                  f"elan toolchain {bin_dir.parent.name}")
        key = _version_key(version)
        if best_mismatch is None or key > best_mismatch[0]:
            best_mismatch = (key, bin_dir, version)
    if best_mismatch is not None:
        _key, bin_dir, version = best_mismatch
        mismatch = f" (pinned {desired}, using {version})" if desired else ""
        return _env_from_lake(bin_dir / "lake", version, desired,
                              f"elan toolchain {bin_dir.parent.name}{mismatch} [version mismatch]")

    # 3) Anything on PATH, including the elan shim; probe with a timeout.
    lake_on_path = shutil.which("lake")
    if lake_on_path:
        version, detail = _probe_lean(Path(lake_on_path).parent,
                                      min(timeout, SHIM_PROBE_TIMEOUT))
        if version is not None:
            return _env_from_lake(Path(lake_on_path), version, desired, "PATH")
        raise LeanEnvError(
            f"found `lake` on PATH at {lake_on_path}, but it did not answer within "
            f"{min(timeout, SHIM_PROBE_TIMEOUT):g}s ({detail}).\n"
            "This usually means the elan shim is downloading or updating the "
            "toolchain; the repo scripts refuse to hang on it.\n\n"
            f"{HINT}"
        )

    where = f"lean-toolchain in {spec_dir}" if spec_dir else "no lean-toolchain found"
    raise LeanEnvError(
        f"no usable Lean 4 toolchain found ({where}; checked "
        f"{_elan_home() / 'toolchains'} and PATH).\n\n{HINT}"
    )


def _describe(env: LeanEnv) -> str:
    version = env.version or "unknown"
    desired = f" (pinned {env.desired})" if env.desired else ""
    return f"lean {version}{desired} via {env.source}: {env.lake}"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Resolve a Lean 4 toolchain without relying on the elan shim."
    )
    parser.add_argument("--request-dir", default=str(REPO_ROOT),
                        help="directory holding lean-toolchain (default: repo root)")
    parser.add_argument("--lake-bin", help="absolute path to a lake binary")
    parser.add_argument("--json", action="store_true", help="print a JSON object")
    parser.add_argument("--shell", action="store_true",
                        help="print eval-able exports (LAKE_BIN, LEAN_TOOLCHAIN_BIN, PATH)")
    parser.add_argument("--describe", action="store_true", help="print a one-line description")
    args = parser.parse_args(argv)

    try:
        env = resolve_lean_env(args.request_dir, lake_bin=args.lake_bin)
    except LeanEnvError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2

    if args.json:
        print(json.dumps(env.as_dict(), ensure_ascii=False))
    elif args.shell:
        print(f"export LEAN_TOOLCHAIN_BIN={shlex.quote(env.bin_dir)}")
        print(f"export LAKE_BIN={shlex.quote(env.lake)}")
        print(f"export LEAN_TOOLCHAIN_SOURCE={shlex.quote(env.source)}")
        print(f"export PATH={shlex.quote(env.bin_dir)}:\"$PATH\"")
    elif args.describe:
        print(_describe(env))
    else:
        print(_describe(env))
        print(f"  lake: {env.lake}")
        print(f"  bin:  {env.bin_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
