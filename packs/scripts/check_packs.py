#!/usr/bin/env python3
"""check_packs.py — Lean 定理包检查器（P0 / P0.5 / P1 / P2）。

用法:
    python3 packs/scripts/check_packs.py --pack packs/core
    python3 packs/scripts/check_packs.py --pack packs/core --json
    python3 packs/scripts/check_packs.py --all
    python3 packs/scripts/check_packs.py --all --skip-build
    python3 packs/scripts/check_packs.py --all --static-only

检查档位（全部为强制门禁，任一项失败即整体失败）:
  P0    lake build 0 error；静态扫描禁用构造（sorry/admit/axiom/unsafe/
        partial/native_decide/#eval/IO./implemented_by/@extern）；
        `lake env lean Audit.lean` 可运行；Audit 输出只允许
        "does not depend on any axioms" 或白名单公理
        (propext / Classical.choice / Quot.sound)。
  P0.5  事实核查：从 `<PackName>/Pack.lean` 的 `def entries` 解析字面量，
        生成临时 `_PackCheck.lean`（imports 必须先于一切命令），
        对每个 theoremName / satisfiableBy / discriminates 逐个 `#check`，
        任一名字不存在即失败。若包内有 `pack-meta.lock.json`，
        额外用 `#dump_sig` 比对定理类型与公理依赖，检测 N3 类型漂移。
  P1    条目结构完整性：id 唯一、status 合法、modelChecked ⇒ model、
        machineChecked ⇒ implementation、premises 至少 1 条且 premiseId /
        binder 非空、theoremName 是包内真实声明、source / reviewedAt 非空。
        （例外：core 包 category=access-control 且 layer=core 的条目豁免 premise 要求）
  P2    安全层（isolation/mediation/capability/trust-boundary/hook）的
        modelChecked 条目必须有 satisfiableBy 与 discriminates，且引用的定理
        必须出现在 `#check` 结果中；包内至少各有一条名字含 mechanism 与
        config 的伴随定理。（core 语义包豁免 P2）

`--static-only` 只运行不需要 Lean 的静态部分（toolchain、P0 禁用构造扫描、
P1/P2 结构检查、pack-meta.lock.json 格式），跳过 lake build、Audit.lean 与
#check 事实核查；用于 `check.sh --no-lean` 等无构建产物/无 lake 的环境。

退出码: 0 = 全部 PASS；1 = 有 FAIL；2 = 环境/用法错误。
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import time
import traceback
from dataclasses import dataclass, field
from pathlib import Path

import pack_common as pc

@dataclass
class Failure:
    stage: str
    message: str

    def to_json(self) -> dict[str, str]:
        return {"stage": self.stage, "message": self.message}


@dataclass
class PackResult:
    pack: str
    package: str = ""
    failures: list[Failure] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)
    entries: int = 0
    theorems: int = 0
    checked: int = 0
    duration_ms: int = 0
    skipped: bool = False
    skip_reason: str = ""

    @property
    def ok(self) -> bool:
        return not self.failures and not self.skipped

    def fail(self, stage: str, message: str) -> None:
        self.failures.append(Failure(stage, message))

    def note(self, message: str) -> None:
        self.notes.append(message)

    def to_json(self) -> dict:
        return {
            "pack": self.pack,
            "package": self.package,
            "ok": self.ok,
            "skipped": self.skipped,
            "skipReason": self.skip_reason,
            "entries": self.entries,
            "theorems": self.theorems,
            "checkedNames": self.checked,
            "failures": [failure.to_json() for failure in self.failures],
            "notes": self.notes,
            "durationMs": self.duration_ms,
        }


# ---------------------------------------------------------------------------
# P1：条目结构完整性
# ---------------------------------------------------------------------------


def check_entries_structure(
    result: PackResult,
    entries: list[pc.EntryLiteral],
    decl_names: set[str],
) -> None:
    if not entries:
        result.fail("P1", "`def entries` 为空列表（至少需要 1 个条目）")
        return
    seen_ids: set[str] = set()
    for index, entry in enumerate(entries, start=1):
        label = entry.id or f"#{index}"
        # id
        if not entry.id:
            result.fail("P1", f"entry {label}: 缺少 id")
        elif entry.id in seen_ids:
            result.fail("P1", f"entry {label}: id 重复")
        else:
            seen_ids.add(entry.id)
        # theoremName
        if not entry.theorem_name:
            result.fail("P1", f"entry {label}: 缺少 theoremName")
        elif not pc.is_lean_name(entry.theorem_name):
            result.fail(
                "P1",
                f"entry {label}: theoremName 不是合法 Lean 名字：{entry.theorem_name!r}",
            )
        elif entry.theorem_name not in decl_names:
            result.fail(
                "P1",
                f"entry {label}: theoremName {entry.theorem_name} 不是包内声明的定理",
            )
        # 基础字段
        if not entry.layer:
            result.fail("P1", f"entry {label}: 缺少 layer")
        if not entry.category:
            result.fail("P1", f"entry {label}: 缺少 category")
        if not entry.statement:
            result.fail("P1", f"entry {label}: 缺少 statement")
        # status / confidence / evidenceSubject
        status = entry.status
        if not status:
            result.fail("P1", f"entry {label}: 缺少 status")
        elif status not in pc.STATUS_VALUES:
            result.fail("P1", f"entry {label}: status 非法：{status!r}")
        confidence = entry.confidence
        if confidence and confidence not in pc.CONFIDENCE_VALUES:
            result.fail("P1", f"entry {label}: confidence 非法：{confidence!r}")
        subject = entry.evidence_subject
        if subject not in (None, "implementation", "model"):
            result.fail(
                "P1",
                f"entry {label}: evidenceSubject 非法：{subject!r}"
                "（只允许 none / .implementation / .model）",
            )
        if status == "modelChecked" and subject != "model":
            result.fail(
                "P1",
                f"entry {label}: status=modelChecked 要求 evidenceSubject = some .model",
            )
        if status == "machineChecked" and subject != "implementation":
            result.fail(
                "P1",
                f"entry {label}: status=machineChecked 要求 "
                "evidenceSubject = some .implementation",
            )
        # premises
        premise_refs = entry.premise_refs
        if not premise_refs and not entry.core_premise_exempt():
            result.fail(
                "P1",
                f"entry {label}: 缺少 premises（至少 1 条 PremiseRef）",
            )
        for premise_id, binder in premise_refs:
            if not premise_id:
                result.fail("P1", f"entry {label}: 存在 premiseId 为空的 premise")
            if not binder:
                result.fail("P1", f"entry {label}: 存在 binder 为空的 premise")
        # 引用名字的合法性（存在性由 P0.5/P2 检查）
        if entry.satisfiable_by is not None and not pc.is_lean_name(entry.satisfiable_by):
            result.fail(
                "P1",
                f"entry {label}: satisfiableBy 不是合法 Lean 名字："
                f"{entry.satisfiable_by!r}",
            )
        for name in entry.discriminates:
            if not pc.is_lean_name(name):
                result.fail(
                    "P1",
                    f"entry {label}: discriminates 含非法 Lean 名字：{name!r}",
                )
        for cap_id in entry.requires:
            # `requires` 引用适配器 Compat 表中的能力 id（SPEC §8），不是 Lean 名字。
            if not re.fullmatch(r"[a-z0-9]+(?:[.-][a-z0-9]+)+", cap_id):
                result.fail(
                    "P1",
                    f"entry {label}: requires 含非法能力 id：{cap_id!r}",
                )
        # 来源与复核
        if not entry.source:
            result.fail("P1", f"entry {label}: 缺少 source")
        if not entry.reviewed_at:
            result.fail("P1", f"entry {label}: 缺少 reviewedAt")


# ---------------------------------------------------------------------------
# P2：安全层非空虚/区分力 + 伴随定理
# ---------------------------------------------------------------------------


def check_security_p2(
    result: PackResult,
    entries: list[pc.EntryLiteral],
    available_names: set[str],
) -> None:
    if not entries:
        return
    core_semantics_pack = all(entry.layer == "core" for entry in entries)
    if core_semantics_pack:
        result.note("P2 豁免：core 语义包（全部条目 layer=core）")
        return
    labels = {id(entry): (entry.id or f"#{index}") for index, entry in enumerate(entries, 1)}
    for entry in entries:
        label = labels[id(entry)]
        if entry.layer in pc.SAFETY_LAYERS:
            if entry.status == "modelChecked" and not entry.satisfiable_by:
                result.fail(
                    "P2",
                    f"entry {label}: 安全层（{entry.layer}）modelChecked 条目 "
                    "缺少 satisfiableBy（非空虚 witness）",
                )
            if entry.status == "modelChecked" and not entry.discriminates:
                result.fail(
                    "P2",
                    f"entry {label}: 安全层（{entry.layer}）modelChecked 条目 "
                    "缺少 discriminates（区分反例）",
                )
            references: list[str] = []
            if entry.satisfiable_by:
                references.append(entry.satisfiable_by)
            references.extend(entry.discriminates)
            for name in references:
                if name not in available_names:
                    result.fail(
                        "P2",
                        f"entry {label}: 引用的定理 {name} 不存在于 #check 结果中",
                    )
    lowered = [name.lower() for name in available_names]
    if not any("mechanism" in name for name in lowered):
        result.fail(
            "P2",
            "包内缺少名字含 `mechanism` 的机制必要性伴随定理",
        )
    if not any("config" in name for name in lowered):
        result.fail(
            "P2",
            "包内缺少名字含 `config` 的配置必要性伴随定理",
        )


def check_static_only_extras(
    result: PackResult,
    cfg: pc.PackConfig,
    entries: list[pc.EntryLiteral] | None,
    decl_names: set[str],
) -> None:
    """--static-only：不需要 Lean 构建的附加检查（lock 格式、P2 结构、临时文件）。"""
    lock_file = cfg.path / pc.LOCK_NAME
    if lock_file.is_file():
        try:
            json.loads(pc.read_text(lock_file))
        except (ValueError, pc.PackError) as exc:
            result.fail("P0.5", f"pack-meta.lock.json 无法解析：{exc}")
        else:
            result.note("pack-meta.lock.json：格式有效（类型漂移检查需完整模式）")
    if entries:
        check_security_p2(result, entries, decl_names)
    leftovers = pc.leftover_temp_files(cfg.path)
    if leftovers:
        result.fail(
            "P0",
            "临时文件未清理：" + ", ".join(path.name for path in leftovers),
        )


# ---------------------------------------------------------------------------
# P0 / P0.5：构建、审计、#check 事实核查
# ---------------------------------------------------------------------------


def run_audit_stage(
    result: PackResult,
    cfg: pc.PackConfig,
    lean_timeout: int,
    entry_theorem_names: list[str],
) -> None:
    if not cfg.audit_file.is_file():
        result.fail("P0", "缺少 Audit.lean（公理审计入口，SPEC §11）")
        return
    audit_run = pc.lake_lean(cfg, cfg.audit_file, timeout=lean_timeout)
    if not audit_run.ok:
        result.fail("P0", "Audit.lean 编译/运行失败")
        for line in pc.summarize_errors(audit_run.output):
            result.note(f"audit: {line}")
        return
    parsed = pc.parse_audit_output(audit_run.output)
    if not parsed.axioms:
        result.fail("P0", "Audit 输出为空或无法解析（至少需要 1 条 #print axioms 结果）")
        return
    result.note(f"Audit：{len(parsed.axioms)} 条定理的公理审计通过解析")
    for name, axioms in parsed.axioms.items():
        bad = pc.disallowed_axioms(axioms)
        if bad:
            result.fail(
                "P0",
                f"Audit：{name} 依赖非白名单公理 {bad}",
            )
    if parsed.unparsed:
        result.note(f"audit: 有 {len(parsed.unparsed)} 行输出无法解析（已忽略）")
    audit_targets = set(pc.parse_audit_targets(pc.read_text(cfg.audit_file)))
    missing_targets = [name for name in entry_theorem_names if name not in audit_targets]
    if missing_targets:
        result.note(
            f"audit: Audit.lean 未覆盖 {len(missing_targets)} 个 entry 定理"
            f"（如 {missing_targets[0]}）"
        )


def run_fact_check_stage(
    result: PackResult,
    cfg: pc.PackConfig,
    entries: list[pc.EntryLiteral] | None,
    decls: list[pc.DeclInfo],
    lean_timeout: int,
) -> tuple[set[str], dict[str, str], dict[str, list[str]]]:
    """生成 _PackCheck.lean 并运行 #check / #dump_sig。

    返回 (可用名字集合, 名字->类型, 名字->公理列表)。失败时结果写入 result。
    """
    decl_names = {decl.name for decl in decls}
    expected: set[str] = set(decl_names)
    if entries:
        for entry in entries:
            if entry.theorem_name:
                expected.add(entry.theorem_name)
            if entry.satisfiable_by:
                expected.add(entry.satisfiable_by)
            expected.update(entry.discriminates)
    invalid = sorted(name for name in expected if name and not pc.is_lean_name(name))
    for name in invalid:
        result.fail(
            "P0.5",
            f"无法对非法 Lean 名字做 #check：{name!r}（P1 已报结构问题）",
        )
    checkable = sorted(name for name in expected if name and pc.is_lean_name(name))

    lock_theorems: dict[str, dict] = {}
    lock = None
    if cfg.has_lock:
        try:
            lock = pc.load_lock(cfg.path)
        except pc.PackError as exc:
            result.fail("P0.5", f"pack-meta.lock.json 无法解析：{exc}")
        if lock is not None:
            raw_theorems = lock.get("theorems")
            if isinstance(raw_theorems, dict):
                lock_theorems = {
                    name: item
                    for name, item in raw_theorems.items()
                    if isinstance(name, str) and isinstance(item, dict)
                }
    for name in sorted(set(lock_theorems) - decl_names):
        result.fail(
            "P0.5",
            f"类型/签名漂移：lock 中的定理 {name} 已不在包内声明中",
        )
    dump_names = sorted(name for name in lock_theorems if pc.is_lean_name(name))

    generated = pc.render_check_file(
        pc.module_imports_for(cfg), checkable, dump_names
    )
    temp_file: Path | None = None
    try:
        temp_file = pc.write_temp_lean(cfg.path, pc.CHECK_TEMP_PREFIX, generated)
        lean_run = pc.lake_lean(cfg, temp_file, timeout=lean_timeout)
    except pc.PackError as exc:
        result.fail("P0.5", f"事实核查无法执行：{exc}")
        return set(decl_names), {}, {}
    except Exception as exc:  # noqa: BLE001 - 工具链异常统一转成检查失败
        result.fail("P0.5", f"事实核查内部错误：{exc}")
        return set(decl_names), {}, {}
    finally:
        pc.remove_temp_file(temp_file)

    parsed = pc.parse_check_output(lean_run.output)
    result.checked = len(parsed.records)
    if not lean_run.ok and not parsed.has_error_diagnostics():
        result.fail("P0.5", "事实核查运行失败（#check 存在错误）")
        for line in pc.summarize_errors(lean_run.output):
            result.note(f"check: {line}")
    missing = [name for name in checkable if name not in parsed.records]
    for name in missing[:20]:
        result.fail("P0.5", f"#check 未找到定理：{name}")
    if len(missing) > 20:
        result.fail("P0.5", f"#check 未找到定理：另有 {len(missing) - 20} 个缺失")
    if lean_run.ok and missing:
        result.note(
            "check: 提示——若名字来自 import 链外模块，请确认包入口 import 了全部公开模块"
        )

    # 类型 / 公理漂移（N3）：用 #dump_sig 与 lock 比较
    available = set(parsed.records) | set(parsed.dumps)
    if lock_theorems and parsed.dumps:
        for name, item in sorted(lock_theorems.items()):
            expected_type = item.get("type")
            if not isinstance(expected_type, str) or not expected_type:
                continue
            actual_type = parsed.dumps.get(name)
            if actual_type is None:
                continue
            if pc.normalize_ws(actual_type) != pc.normalize_ws(expected_type):
                result.fail(
                    "P0.5",
                    f"类型漂移：{name} 的定理类型与 pack-meta.lock.json 不一致",
                )
            expected_axioms = item.get("axioms")
            actual_axioms = parsed.axioms.get(name)
            if isinstance(expected_axioms, list) and actual_axioms is not None:
                if sorted(str(ax) for ax in expected_axioms) != sorted(actual_axioms):
                    result.fail(
                        "P0.5",
                        f"公理依赖漂移：{name} 在 lock 中为 {expected_axioms}，"
                        f"当前为 {actual_axioms}",
                    )
    return available, parsed.dumps, parsed.axioms


# ---------------------------------------------------------------------------
# 单包检查
# ---------------------------------------------------------------------------


def check_pack(
    pack_dir: Path | str,
    *,
    skip_build: bool = False,
    static_only: bool = False,
    build_timeout: int = pc.DEFAULT_BUILD_TIMEOUT,
    lean_timeout: int = pc.DEFAULT_LEAN_TIMEOUT,
) -> PackResult:
    started = time.monotonic()
    result = PackResult(pack=pc.rel_to_repo(Path(pack_dir)))
    try:
        cfg = pc.load_pack_config(pack_dir)
    except pc.PackError as exc:
        result.fail("P0", f"包目录不满足工具链要求：{exc}")
        result.duration_ms = int((time.monotonic() - started) * 1000)
        return result
    result.pack = cfg.rel
    result.package = cfg.package

    # ---- toolchain ----
    if cfg.toolchain is None:
        result.fail("P0", f"缺少 lean-toolchain（必须为 {pc.EXPECTED_TOOLCHAIN}）")
    elif cfg.toolchain != pc.EXPECTED_TOOLCHAIN:
        result.fail(
            "P0",
            f"toolchain 必须为 {pc.EXPECTED_TOOLCHAIN}，实际为 {cfg.toolchain}",
        )

    # ---- P0：静态扫描 ----
    try:
        violations = pc.scan_forbidden(cfg.path)
    except Exception as exc:  # noqa: BLE001
        result.fail("P0", f"源码静态扫描失败：{exc}")
        violations = []
    for violation in violations[:20]:
        result.fail("P0", f"源码含禁用构造：{violation.describe()}")
    if len(violations) > 20:
        result.fail("P0", f"源码含禁用构造：另有 {len(violations) - 20} 处未列出")

    # ---- 声明解析（文本级） ----
    decls: list[pc.DeclInfo] = []
    try:
        decls = pc.parse_declarations(cfg.path)
    except Exception as exc:  # noqa: BLE001
        result.fail("P0", f"包内 theorem/lemma 解析失败：{exc}")
    decl_names = {decl.name for decl in decls}
    result.theorems = len(decls)
    if not result.failures and not decls:
        result.fail("P0", "包内没有 theorem/lemma（SPEC 要求至少 1 条）")

    # ---- P1：条目解析与结构 ----
    entries: list[pc.EntryLiteral] | None = None
    if not cfg.entries_file.is_file():
        result.fail(
            "P1",
            f"缺少条目清单 {cfg.package}/Pack.lean（需包含 `def entries : List Entry`）",
        )
    else:
        try:
            pack_text = pc.read_text(cfg.entries_file)
            raw_entries = pc.parse_def_list(pack_text, "entries")
            if raw_entries is None:
                raise pc.PackFormatError(
                    "Pack.lean 中找不到 `def entries : List Entry`"
                )
            entries = []
            for index, item in enumerate(raw_entries, start=1):
                if not isinstance(item, dict):
                    result.fail(
                        "P1",
                        f"entries 第 {index} 个元素不是 Entry 结构体字面量",
                    )
                    continue
                entries.append(pc.EntryLiteral(item))
        except pc.PackError as exc:
            result.fail("P1", f"Pack.lean 解析失败：{exc}")
            entries = None
    if entries is not None:
        result.entries = len(entries)
        check_entries_structure(result, entries, decl_names)
    else:
        try:
            pack_text_for_meta = pc.read_text(cfg.entries_file)
            raw_meta = pc.parse_def_record(pack_text_for_meta, "pack")
            if raw_meta is None:
                result.fail("P1", "Pack.lean 中找不到 `def pack : PackMeta`")
        except (pc.PackError, OSError):
            pass

    if static_only:
        result.note(
            "--static-only：跳过 lake build / Audit.lean / #check（无 Lean 构建环境）；"
            "仍执行 toolchain、P0 禁用构造扫描、P1/P2 结构检查"
        )
        check_static_only_extras(result, cfg, entries, decl_names)
        result.duration_ms = int((time.monotonic() - started) * 1000)
        return result

    build_ok = True
    if skip_build:
        result.note("--skip-build：跳过 lake build（要求 .lake 中已有构建产物）")
    else:
        try:
            build = pc.lake_build(cfg, timeout=build_timeout)
        except pc.ToolchainError:
            raise
        if not build.ok:
            build_ok = False
            result.fail("P0", "lake build 失败（要求 0 error）")
            for line in pc.summarize_errors(build.output):
                result.note(f"build: {line}")
        else:
            result.note("lake build：0 error")

    if not build_ok:
        result.note("因 lake build 失败，跳过 Audit / #check 阶段")
        if entries:
            check_security_p2(result, entries, decl_names)
        result.duration_ms = int((time.monotonic() - started) * 1000)
        return result

    # ---- P0：Audit.lean ----
    entry_theorem_names = [entry.theorem_name for entry in entries or [] if entry.theorem_name]
    run_audit_stage(result, cfg, lean_timeout, entry_theorem_names)

    # ---- P0.5 / P2：事实核查 ----
    available, _types, _axioms = run_fact_check_stage(
        result, cfg, entries, decls, lean_timeout
    )
    if entries:
        check_security_p2(result, entries, available or decl_names)

    # 残留临时文件检查
    leftovers = pc.leftover_temp_files(cfg.path)
    if leftovers:
        result.fail(
            "P0",
            "临时文件未清理：" + ", ".join(path.name for path in leftovers),
        )

    result.duration_ms = int((time.monotonic() - started) * 1000)
    return result


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Lean 定理包检查器（P0/P0.5/P1/P2）",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "示例:\n"
            "  python3 packs/scripts/check_packs.py --pack packs/core\n"
            "  python3 packs/scripts/check_packs.py --all --json\n"
            "  python3 packs/scripts/check_packs.py --all --skip-build"
        ),
    )
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--pack", metavar="DIR", help="单个包目录（相对仓库根或绝对路径）")
    group.add_argument("--all", action="store_true", help="检查所有已存在的定理包")
    parser.add_argument("--json", action="store_true", help="输出机器可读 JSON")
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="跳过 lake build（仍执行 Audit.lean 与 #check，要求已有构建产物）",
    )
    parser.add_argument(
        "--static-only",
        action="store_true",
        help="只做无 Lean 的静态检查（toolchain、禁用构造扫描、P1/P2 结构），"
        "跳过 lake build / Audit.lean / #check，不要求安装 lake",
    )
    parser.add_argument(
        "--build-timeout", type=int, default=pc.DEFAULT_BUILD_TIMEOUT, help="lake build 超时秒数"
    )
    parser.add_argument(
        "--lean-timeout", type=int, default=pc.DEFAULT_LEAN_TIMEOUT, help="单次 lean 运行超时秒数"
    )
    parser.add_argument("--verbose", "-v", action="store_true", help="输出每个包的 details/notes")
    return parser.parse_args(argv)


def emit_human(results: list[PackResult], skipped: list[dict[str, str]], verbose: bool) -> None:
    print("== check_packs.py ==")
    for result in results:
        status = "PASS" if result.ok else "FAIL"
        print(
            f"[{status}] {result.pack} ({result.package or '?'})"
            f" — entries={result.entries} theorems={result.theorems}"
            f" checked={result.checked} time={result.duration_ms}ms"
        )
        if not result.ok:
            for failure in result.failures:
                print(f"  [{failure.stage}] {failure.message}")
            for note in result.notes:
                print(f"  note: {note}")
        elif verbose:
            for note in result.notes:
                print(f"  note: {note}")
    for skip in skipped:
        if verbose:
            print(f"[SKIP] {skip['path']} — {skip['reason']}")
    passed = sum(1 for result in results if result.ok)
    failed = len(results) - passed
    print(
        f"== SUMMARY: {passed} passed, {failed} failed, {len(skipped)} skipped =="
    )


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if not args.static_only:
        try:
            pc.require_lake()
        except pc.ToolchainError as exc:
            print(f"ERROR: {exc}", file=sys.stderr)
            return 2

    results: list[PackResult] = []
    skipped: list[dict[str, str]] = []
    if args.all:
        pack_dirs, skipped = pc.discover_all_packs()
    else:
        pack_dirs = [Path(args.pack)]
        if not pack_dirs[0].is_absolute():
            candidate = (pc.REPO_ROOT / pack_dirs[0]).resolve()
            if candidate.is_dir():
                pack_dirs = [candidate]

    for pack_dir in pack_dirs:
        try:
            results.append(
                check_pack(
                    pack_dir,
                    skip_build=args.skip_build,
                    static_only=args.static_only,
                    build_timeout=args.build_timeout,
                    lean_timeout=args.lean_timeout,
                )
            )
        except pc.ToolchainError as exc:
            print(f"ERROR: {exc}", file=sys.stderr)
            return 2
        except KeyboardInterrupt:
            raise
        except Exception as exc:  # noqa: BLE001 - 单包内部错误不应中断 --all
            failure = PackResult(pack=pc.rel_to_repo(Path(pack_dir)))
            failure.fail("internal", f"检查器异常：{exc}")
            failure.note(traceback.format_exc().strip().splitlines()[-1])
            results.append(failure)

    ok = all(result.ok for result in results)
    if args.json:
        payload = {
            "tool": "packs/scripts/check_packs.py",
            "schemaVersion": "1.0",
            "timestamp": pc.now_iso(),
            "ok": ok,
            "packs": [result.to_json() for result in results],
            "skipped": skipped,
            "totals": {
                "packs": len(results),
                "passed": sum(1 for result in results if result.ok),
                "failed": sum(1 for result in results if not result.ok),
                "skipped": len(skipped),
            },
        }
        pc.print_json(payload)
    else:
        emit_human(results, skipped, args.verbose)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())