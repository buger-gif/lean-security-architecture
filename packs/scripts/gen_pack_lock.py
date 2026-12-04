#!/usr/bin/env python3
"""gen_pack_lock.py — 生成 / 校验定理包的 `pack-meta.lock.json`。

用法:
    python3 packs/scripts/gen_pack_lock.py packs/core
    python3 packs/scripts/gen_pack_lock.py packs/core --check
    python3 packs/scripts/gen_pack_lock.py packs/core --skip-build

锁文件内容（键顺序固定、内容确定性，`--check` 比较时忽略 generatedAt）:
    toolchain     lean-toolchain 文件内容
    pack          Pack.lean 中 `def pack : PackMeta` 的 id / title / version /
                  formatVersion
    entries       Pack.lean 中 `def entries : List Entry` 的逐条元数据
    theorems      包内每条 theorem/lemma 的名字 -> {type, axioms}
    sources       包内源文件相对路径 -> sha256
    generatedAt   生成时间（北京时间 ISO 8601）

实现方案 A：生成临时 `_PackMeta.lean`（`import` 必须在文件最前面），
定义 `#dump_sig` 命令，用 `Lean.collectAxioms` 取公理集合、
`Lean.PrettyPrinter.ppExpr` 取完整 Pi 类型，输出
`SIG\\t<name>\\t<type>\\tAXIOMS\\t<axioms>` 后由本脚本解析。
限制：类型是 `ppExpr` 的 pretty-print 结果（已把换行压成空格），
不是 Lean 内部表达式；类型漂移检测以同一方案重新生成的结果为准。

退出码: 0 = 成功/一致；1 = 失败/不一致；2 = 环境或用法错误。
"""

from __future__ import annotations

import argparse
import json
import sys
import traceback
from pathlib import Path

import pack_common as pc

TOOL_NAME = "packs/scripts/gen_pack_lock.py"


class LockError(RuntimeError):
    """锁生成过程中可预期的失败。"""


def _load_metadata(cfg: pc.PackConfig) -> tuple[dict, list[pc.EntryLiteral]]:
    if not cfg.entries_file.is_file():
        raise LockError(f"缺少条目清单 {cfg.package}/Pack.lean")
    text = pc.read_text(cfg.entries_file)
    pack_meta = pc.parse_def_record(text, "pack")
    if pack_meta is None:
        raise LockError(f"{cfg.package}/Pack.lean 中找不到 `def pack : PackMeta`")
    raw_entries = pc.parse_def_list(text, "entries")
    if raw_entries is None:
        raise LockError(f"{cfg.package}/Pack.lean 中找不到 `def entries : List Entry`")
    entries: list[pc.EntryLiteral] = []
    for index, item in enumerate(raw_entries, start=1):
        if not isinstance(item, dict):
            raise LockError(f"entries 第 {index} 个元素不是 Entry 结构体字面量")
        entries.append(pc.EntryLiteral(item))
    return pack_meta, entries


def collect_theorems(
    cfg: pc.PackConfig,
    decls: list[pc.DeclInfo],
    lean_timeout: int,
) -> tuple[dict[str, dict], list[str]]:
    """用临时 `_PackMeta.lean` 收集所有 theorem/lemma 的签名与公理依赖。"""
    notes: list[str] = []
    names = [decl.name for decl in decls]
    if not names:
        notes.append("包内没有 theorem/lemma，theorems 为空")
        return {}, notes
    generated = pc.render_meta_file(pc.module_imports_for(cfg), names)
    temp_file: Path | None = None
    try:
        temp_file = pc.write_temp_lean(cfg.path, pc.META_TEMP_PREFIX, generated)
        lean_run = pc.lake_lean(cfg, temp_file, timeout=lean_timeout)
    finally:
        pc.remove_temp_file(temp_file)
    if not lean_run.ok:
        details = "; ".join(pc.summarize_errors(lean_run.output, limit=8))
        raise LockError(f"`_PackMeta.lean` 运行失败：{details}")
    types, axioms = pc.parse_meta_output(lean_run.output)
    missing = [name for name in names if name not in types]
    if missing:
        raise LockError(
            "`_PackMeta.lean` 未能输出以下声明的签名："
            + ", ".join(missing[:10])
            + (f" 等 {len(missing)} 个" if len(missing) > 10 else "")
        )
    theorems: dict[str, dict] = {}
    bad_axioms: list[str] = []
    for name in names:
        axiom_list = axioms.get(name, [])
        bad = pc.disallowed_axioms(axiom_list)
        if bad:
            bad_axioms.append(f"{name}: {bad}")
        theorems[name] = {"type": types[name], "axioms": axiom_list}
    if bad_axioms:
        raise LockError(
            "以下定理依赖非白名单公理，拒绝生成 lock（R2）："
            + "; ".join(bad_axioms[:10])
        )
    return theorems, notes


def generate_lock(
    pack_dir: Path | str,
    *,
    skip_build: bool = False,
    build_timeout: int = pc.DEFAULT_BUILD_TIMEOUT,
    lean_timeout: int = pc.DEFAULT_LEAN_TIMEOUT,
) -> tuple[pc.PackConfig, dict]:
    try:
        cfg = pc.load_pack_config(pack_dir)
    except pc.PackError as exc:
        raise LockError(str(exc)) from exc

    if not skip_build:
        build = pc.lake_build(cfg, timeout=build_timeout)
        if not build.ok:
            details = "; ".join(pc.summarize_errors(build.output, limit=8))
            raise LockError(f"lake build 失败：{details}")

    pack_meta, entries = _load_metadata(cfg)
    decls = pc.parse_declarations(cfg.path)
    decl_names = {decl.name for decl in decls}
    entry_dicts = [pc.entry_to_dict(entry) for entry in entries]
    for entry in entries:
        if entry.theorem_name and entry.theorem_name not in decl_names:
            raise LockError(
                f"entry {entry.id or '?'} 的 theoremName {entry.theorem_name} "
                "不是包内声明的定理"
            )

    theorems, notes = collect_theorems(cfg, decls, lean_timeout)
    missing_in_lock = [
        entry.theorem_name
        for entry in entries
        if entry.theorem_name and entry.theorem_name not in theorems
    ]
    if missing_in_lock:
        raise LockError(
            "lock 缺少条目引用的定理：" + ", ".join(sorted(set(missing_in_lock)))
        )

    sources = pc.hash_sources(cfg.path)
    lock = pc.build_lock(cfg, pack_meta, entry_dicts, theorems, sources)
    lock["notes"] = list(notes) if notes else []
    if not notes:
        del lock["notes"]
    return cfg, lock


def _report_diff(diffs: list[str]) -> None:
    print("FAIL: pack-meta.lock.json 与当前源码不一致：")
    for diff in diffs:
        print(f"  - {diff}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="生成/校验定理包 pack-meta.lock.json",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "示例:\n"
            "  python3 packs/scripts/gen_pack_lock.py packs/core\n"
            "  python3 packs/scripts/gen_pack_lock.py packs/core --check\n"
            "  python3 packs/scripts/gen_pack_lock.py packs/core --json"
        ),
    )
    parser.add_argument("pack", metavar="DIR", help="包目录（相对仓库根或绝对路径）")
    parser.add_argument(
        "--check",
        action="store_true",
        help="重新计算并与现有 lock 比较，不一致退出 1（不写文件）",
    )
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="跳过 lake build（要求 .lake 中已有构建产物）",
    )
    parser.add_argument(
        "--build-timeout", type=int, default=pc.DEFAULT_BUILD_TIMEOUT, help="lake build 超时秒数"
    )
    parser.add_argument(
        "--lean-timeout", type=int, default=pc.DEFAULT_LEAN_TIMEOUT, help="单次 lean 运行超时秒数"
    )
    parser.add_argument("--json", action="store_true", help="输出机器可读 JSON")
    args = parser.parse_args(argv)

    try:
        pc.require_lake()
    except pc.ToolchainError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    try:
        cfg, lock = generate_lock(
            args.pack,
            skip_build=args.skip_build,
            build_timeout=args.build_timeout,
            lean_timeout=args.lean_timeout,
        )
    except pc.ToolchainError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    except LockError as exc:
        payload = {"ok": False, "tool": TOOL_NAME, "error": str(exc)}
        if args.json:
            pc.print_json(payload)
        else:
            print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    except Exception as exc:  # noqa: BLE001
        payload = {
            "ok": False,
            "tool": TOOL_NAME,
            "error": f"未预期异常：{exc}",
            "traceback": traceback.format_exc().strip().splitlines()[-1],
        }
        if args.json:
            pc.print_json(payload)
        else:
            print(f"FAIL: 未预期异常：{exc}", file=sys.stderr)
        return 1

    lock_path = cfg.path / pc.LOCK_NAME
    existing: dict | None = None
    existing_error: str | None = None
    if lock_path.is_file():
        try:
            existing = pc.load_lock(cfg.path)
        except pc.PackError as exc:
            existing_error = str(exc)
    counts = {
        "pack": cfg.rel,
        "package": cfg.package,
        "toolchain": lock.get("toolchain"),
        "entries": len(lock.get("entries", [])),
        "theorems": len(lock.get("theorems", {})),
        "sources": len(lock.get("sources", {})),
        "lockPath": pc.rel_to_repo(lock_path),
    }

    if args.check:
        if existing_error:
            payload = {"ok": False, **counts, "error": existing_error}
            if args.json:
                pc.print_json(payload)
            else:
                print(f"FAIL: {existing_error}", file=sys.stderr)
            return 1
        if existing is None:
            payload = {
                "ok": False,
                **counts,
                "error": f"lock 文件不存在：{pc.rel_to_repo(lock_path)}",
            }
            if args.json:
                pc.print_json(payload)
            else:
                print(
                    f"FAIL: 不存在 {pc.rel_to_repo(lock_path)}（先运行 "
                    f"python3 packs/scripts/gen_pack_lock.py {cfg.rel}）",
                    file=sys.stderr,
                )
            return 1
        diffs = pc.diff_locks(lock, existing)
        ok = not diffs
        payload = {"ok": ok, **counts, "checked": True, "diffs": diffs}
        if args.json:
            pc.print_json(payload)
        else:
            if ok:
                print(
                    f"OK: {pc.rel_to_repo(lock_path)} 与源码一致"
                    f"（entries={counts['entries']} theorems={counts['theorems']}）"
                )
            else:
                _report_diff(diffs)
        return 0 if ok else 1

    # 写入模式
    changed = True
    diffs: list[str] = []
    if existing is not None:
        diffs = pc.diff_locks(lock, existing)
        changed = bool(diffs)
    try:
        pc.write_lock(cfg.path, lock)
    except OSError as exc:
        print(f"FAIL: 写 lock 失败：{exc}", file=sys.stderr)
        return 1
    payload = {
        "ok": True,
        **counts,
        "wrote": True,
        "changed": changed,
        "diffs": diffs,
    }
    if args.json:
        pc.print_json(payload)
    else:
        if existing is None:
            state = "已生成"
        elif changed:
            state = "已更新"
        else:
            state = "无变化（已是最新）"
        print(
            f"OK: {state} {pc.rel_to_repo(lock_path)}"
            f"（toolchain={counts['toolchain']} entries={counts['entries']}"
            f" theorems={counts['theorems']} sources={counts['sources']}）"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())