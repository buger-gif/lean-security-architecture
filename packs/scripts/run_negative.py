#!/usr/bin/env python3
"""run_negative.py — 定理包工具链负例回归。

对 `tests/negative/packs/*` 中每个夹具：
1. 复制到临时目录（避免在仓库内留下 `.lake` 构建产物）；
2. 把 lakefile 的 `[[require]] path` 改写成仓库内 `packs/core` 的绝对路径；
3. 运行 `packs/scripts/check_packs.py --pack <临时副本> --json`；
4. 按夹具的 `expected.json` 断言：退出码非零、`ok=false`、存在期望档位的失败、
   失败消息包含期望关键词、临时文件（`_PackCheck` / `_PackMeta`）已清理。

全部夹具符合预期才算通过（退出码 0），否则退出 1；环境/用法错误退出 2。

用法:
    python3 packs/scripts/run_negative.py
    python3 packs/scripts/run_negative.py --verbose
    python3 packs/scripts/run_negative.py --keep      # 保留临时副本便于排查
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import pack_common as pc

TOOL_NAME = "packs/scripts/run_negative.py"
DEFAULT_FIXTURES = pc.REPO_ROOT / "tests" / "negative" / "packs"
CHECK_PACKS = pc.REPO_ROOT / "packs" / "scripts" / "check_packs.py"
COPY_IGNORE = (".lake", "lake-manifest.json", "*.olean", "*.ilean", "_PackCheck*", "_PackMeta*")
_PATH_RE = re.compile(r'(?m)^(\s*path\s*=\s*)"[^"]*"')


class HarnessError(RuntimeError):
    """负例框架自身的环境/用法错误（不是夹具失败）。"""


def load_expected(fixture: Path) -> dict:
    expected_file = fixture / "expected.json"
    if not expected_file.is_file():
        raise HarnessError(f"{fixture.name}: 缺少 expected.json")
    try:
        data = json.loads(pc.read_text(expected_file))
    except json.JSONDecodeError as exc:
        raise HarnessError(f"{fixture.name}: expected.json 不是合法 JSON：{exc}") from exc
    if not isinstance(data, dict):
        raise HarnessError(f"{fixture.name}: expected.json 顶层必须是对象")
    expect = data.get("expected")
    if not isinstance(expect, dict):
        raise HarnessError(f"{fixture.name}: expected.json 缺少 expected 对象")
    if expect.get("exit_nonzero") is not True:
        raise HarnessError(f"{fixture.name}: expected.exit_nonzero 必须为 true")
    stage = expect.get("failure_stage")
    if not isinstance(stage, str) or not stage:
        raise HarnessError(f"{fixture.name}: expected.failure_stage 缺失")
    contains = expect.get("message_contains", [])
    if not isinstance(contains, list) or not all(isinstance(item, str) for item in contains):
        raise HarnessError(f"{fixture.name}: expected.message_contains 必须是字符串列表")
    expect["message_contains"] = contains
    return data


def prepare_copy(fixture: Path, destination: Path) -> Path:
    copy_dir = destination / fixture.name
    shutil.copytree(fixture, copy_dir, ignore=shutil.ignore_patterns(*COPY_IGNORE))
    lakefile = copy_dir / "lakefile.toml"
    if not lakefile.is_file():
        raise HarnessError(f"{fixture.name}: 缺少 lakefile.toml")
    text = pc.read_text(lakefile)
    core_path = str((pc.REPO_ROOT / "packs" / "core").resolve())
    replaced, count = _PATH_RE.subn(rf'\g<1>"{core_path}"', text)
    if count != 1:
        raise HarnessError(
            f"{fixture.name}: lakefile.toml 中应有且仅有 1 个 require path（实际 {count} 个）"
        )
    pc.write_text(lakefile, replaced)
    return copy_dir


def parse_checker_json(stdout: str, fixture: str) -> dict:
    stripped = stdout.strip()
    try:
        payload = json.loads(stripped)
    except json.JSONDecodeError:
        start = stripped.find("{")
        end = stripped.rfind("}")
        if start < 0 or end <= start:
            raise HarnessError(
                f"{fixture}: check_packs.py --json 输出不是 JSON：{stripped[:200]!r}"
            )
        try:
            payload = json.loads(stripped[start : end + 1])
        except json.JSONDecodeError as exc:
            raise HarnessError(f"{fixture}: 无法解析 check_packs.py 的 JSON 输出：{exc}") from exc
    if not isinstance(payload, dict):
        raise HarnessError(f"{fixture}: check_packs.py --json 输出顶层不是对象")
    return payload


def temp_leftovers(pack_dir: Path) -> list[str]:
    leftovers: list[str] = [path.name for path in pc.leftover_temp_files(pack_dir)]
    for pattern in ("_PackCheck*", "_PackMeta*"):
        for path in pack_dir.rglob(pattern):
            if path.name not in leftovers:
                leftovers.append(path.name)
    return leftovers


def run_fixture(fixture: Path, timeout: int, keep: bool) -> tuple[bool, list[str]]:
    problems: list[str] = []
    expected_data = load_expected(fixture)
    expect = expected_data["expected"]
    destination = Path(tempfile.mkdtemp(prefix="packneg-"))
    copy_dir = destination / fixture.name
    try:
        try:
            copy_dir = prepare_copy(fixture, destination)
        except HarnessError as exc:
            return False, [str(exc)]
        try:
            completed = subprocess.run(
                [sys.executable, str(CHECK_PACKS), "--pack", str(copy_dir), "--json"],
                cwd=str(pc.REPO_ROOT),
                capture_output=True,
                text=True,
                timeout=timeout,
            )
        except subprocess.TimeoutExpired:
            return False, [f"check_packs.py 超时（>{timeout}s）"]
        payload = parse_checker_json(completed.stdout, fixture.name)

        if completed.returncode == 0:
            problems.append(
                f"期望检查失败，但 check_packs.py 退出码为 0（ok={payload.get('ok')!r}）"
            )
        if payload.get("ok") is not False:
            problems.append(f"期望 --json ok=false，实际 ok={payload.get('ok')!r}")
        packs = payload.get("packs")
        if not isinstance(packs, list) or len(packs) != 1:
            problems.append(f"期望 --json 恰好包含 1 个包结果，实际 {packs!r}")
            return False, problems
        result = packs[0]
        failures = result.get("failures")
        if not isinstance(failures, list) or not failures:
            problems.append("期望至少 1 条失败，实际 failures 为空")
            return False, problems
        wanted_stage = expect["failure_stage"]
        wanted_texts = expect["message_contains"]
        matched = False
        for failure in failures:
            stage = str(failure.get("stage", ""))
            message = str(failure.get("message", ""))
            if stage != wanted_stage:
                continue
            missing = [text for text in wanted_texts if text not in message]
            if missing:
                continue
            matched = True
            break
        if not matched:
            detail = "; ".join(
                f"[{failure.get('stage')}] {failure.get('message')}" for failure in failures
            )
            problems.append(
                f"未命中期望失败（stage={wanted_stage!r}，消息含 {wanted_texts!r}）；实际：{detail}"
            )
        leftovers = temp_leftovers(copy_dir)
        if leftovers:
            problems.append("临时文件未清理：" + ", ".join(sorted(set(leftovers))))
        return not problems, problems
    finally:
        if keep:
            print(f"  （保留临时副本：{copy_dir}）")
        else:
            shutil.rmtree(destination, ignore_errors=True)


def discover_fixtures(root: Path) -> list[Path]:
    if not root.is_dir():
        raise HarnessError(f"负例夹具目录不存在：{root}")
    fixtures = [path for path in sorted(root.iterdir()) if path.is_dir()]
    if not fixtures:
        raise HarnessError(f"负例夹具目录为空：{root}")
    return fixtures


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="定理包工具链负例回归（N1–N5）",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "示例:\n"
            "  python3 packs/scripts/run_negative.py\n"
            "  python3 packs/scripts/run_negative.py --verbose --keep"
        ),
    )
    parser.add_argument(
        "--fixtures",
        metavar="DIR",
        default=str(DEFAULT_FIXTURES),
        help=f"负例夹具目录（默认 {pc.rel_to_repo(DEFAULT_FIXTURES)}）",
    )
    parser.add_argument("--timeout", type=int, default=900, help="单个夹具的检查超时秒数")
    parser.add_argument("--keep", action="store_true", help="保留临时副本（排查用）")
    parser.add_argument("-v", "--verbose", action="store_true", help="打印每个夹具的失败详情")
    args = parser.parse_args(argv)

    print(f"== {TOOL_NAME} ==")
    try:
        pc.require_lake()
        if not CHECK_PACKS.is_file():
            raise HarnessError(f"缺少检查器：{pc.rel_to_repo(CHECK_PACKS)}")
        fixtures = discover_fixtures(Path(args.fixtures).resolve())
    except (HarnessError, pc.ToolchainError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    passed = 0
    failed = 0
    failures: list[tuple[str, list[str]]] = []
    for fixture in fixtures:
        ok, problems = run_fixture(fixture, args.timeout, args.keep)
        expected = load_expected(fixture)["expected"]
        stage = expected["failure_stage"]
        if ok:
            passed += 1
            print(f"[PASS] {fixture.name} → 按预期失败于 {stage}")
        else:
            failed += 1
            failures.append((fixture.name, problems))
            print(f"[FAIL] {fixture.name} → 未按预期失败")
            for problem in problems:
                print(f"       - {problem}")
    print(f"== SUMMARY: {passed + failed} fixtures, {passed} passed, {failed} failed ==")
    if args.verbose and failures:
        print("失败详情：")
        for name, problems in failures:
            for problem in problems:
                print(f"  {name}: {problem}")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())