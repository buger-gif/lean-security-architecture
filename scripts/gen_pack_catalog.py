#!/usr/bin/env python3
"""gen_pack_catalog.py — 从 pack lock 生成 / 校验定理包目录的条目表。

`references/theorem-pack-catalog.md` 的条目表不再手写：core、9 个理论包与
6 个适配器包的条目表由 `packs/**/pack-meta.lock.json` 生成，包 lock 是唯一
事实源。生成块用 HTML 注释包裹，脚本只改标记之间的内容：

    <!-- gen:entries:secarch-isolation -->
    | 条目 id | 定理名 | 类别 |
    |---|---|---|
    ...
    <!-- /gen:entries:secarch-isolation -->

4 个场景包的条目表保持人工分组（分组语义不在 lock 里），脚本只校验它们：
每个条目 id 都能解析到 lock、每个 lock 条目录都在目录里出现一次、小节标题
里的「N 条」与 lock 一致。

用法:
    python3 scripts/gen_pack_catalog.py            # 校验（默认，CI 用）
    python3 scripts/gen_pack_catalog.py --write    # 写回目录文件

退出码: 0 = 一致；1 = 不一致 / 缺条目 / 标记损坏；2 = 环境或用法错误。
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "references" / "theorem-pack-catalog.md"
LOCK_PATTERNS = ("packs/*/pack-meta.lock.json", "packs/*/*/pack-meta.lock.json")

MARKER_BEGIN = "<!-- gen:entries:{pack} -->"
MARKER_END = "<!-- /gen:entries:{pack} -->"
TABLE_HEADER = "| 条目 id | 定理名 | 类别 |"
TABLE_RULE = "|---|---|---|"

# 场景包保持人工分组表，只做一致性校验。
HAND_WRITTEN = {
    "secarch-scenario-multitenant-agent",
    "secarch-scenario-gateway-authn",
    "secarch-scenario-agent-plugin",
    "secarch-scenario-parser-differential",
}

HEADING_COUNT = re.compile(r"^### .*?`(secarch-[a-z0-9-]+)`（(\d+) 条")
TABLE_ROW = re.compile(r"^\|")
ID_TOKEN = re.compile(r"`([a-z0-9][a-z0-9-]*\.[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?)`")


def load_locks() -> dict[str, dict]:
    locks: dict[str, dict] = {}
    for pattern in LOCK_PATTERNS:
        for path in sorted(ROOT.glob(pattern)):
            data = json.loads(path.read_text(encoding="utf-8"))
            pack_id = data["pack"]["id"]
            if pack_id in locks:
                raise SystemExit(f"error: duplicate lock for {pack_id}")
            locks[pack_id] = data
    if len(locks) != 20:
        raise SystemExit(f"error: expected 20 pack locks, found {len(locks)}")
    return locks


def render_entries(pack_id: str, lock: dict) -> list[str]:
    lines = [MARKER_BEGIN.format(pack=pack_id), TABLE_HEADER, TABLE_RULE]
    for entry in lock["entries"]:
        category = entry.get("category", "")
        lines.append(f"| `{entry['id']}` | `{entry['theoremName']}` | `{category}` |")
    lines.append(MARKER_END.format(pack=pack_id))
    return lines


def split_blocks(text: str, locks: dict[str, dict]) -> tuple[list[str], list[str]]:
    """返回 (生成块之外的文本块, 按出现顺序的 pack id)。"""
    lines = text.splitlines()
    outside: list[str] = []
    packs: list[str] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        m = re.fullmatch(r"<!-- gen:entries:(secarch-[a-z0-9-]+) -->", line.strip())
        if not m:
            outside.append(line)
            i += 1
            continue
        pack = m.group(1)
        if pack not in locks:
            raise SystemExit(f"error: marker for unknown pack {pack}")
        end = MARKER_END.format(pack=pack)
        j = i + 1
        while j < len(lines) and lines[j].strip() != end:
            j += 1
        if j >= len(lines):
            raise SystemExit(f"error: unclosed marker for {pack}")
        packs.append(pack)
        # 保留标记之间的空行，由 render 决定内容
        outside.append("\0BLOCK:" + pack + "\0")
        i = j + 1
    return outside, packs


def rebuild(text: str, locks: dict[str, dict]) -> str:
    outside, _ = split_blocks(text, locks)
    out: list[str] = []
    for chunk in outside:
        if chunk.startswith("\0BLOCK:") and chunk.endswith("\0"):
            pack = chunk[len("\0BLOCK:") : -1]
            out.extend(render_entries(pack, locks[pack]))
        else:
            out.append(chunk)
    return "\n".join(out) + "\n"


def aliases(lock: dict) -> dict[str, str]:
    """场景包的分组表可能只写条目后缀（如 `coverage`）；由公共前缀还原全名。"""
    ids = [entry["id"] for entry in lock["entries"]]
    prefix = []
    for chars in zip(*ids):
        if len(set(chars)) != 1:
            break
        prefix.append(chars[0])
    head = "".join(prefix)
    head = head[: head.rfind("-") + 1]
    return {entry_id[len(head):]: entry_id for entry_id in ids}


def check(text: str, locks: dict[str, dict]) -> list[str]:
    problems: list[str] = []
    rebuilt = rebuild(text, locks)
    if rebuilt != text:
        problems.append("生成块与 lock 不一致：运行 --write 重写")

    _, packs = split_blocks(text, locks)
    expected = {p for p in locks if p not in HAND_WRITTEN}
    if set(packs) != expected:
        missing = sorted(expected - set(packs))
        extra = sorted(set(packs) - expected)
        if missing:
            problems.append(f"缺少生成标记：{', '.join(missing)}")
        if extra:
            problems.append(f"多余的生成标记：{', '.join(extra)}")

    # 每个 lock 条目的 id 必须在目录中出现（场景分组表允许只写后缀）。
    body = text
    for pack_id, lock in sorted(locks.items()):
        short = aliases(lock) if pack_id in HAND_WRITTEN else {}
        for entry in lock["entries"]:
            present = f"`{entry['id']}`" in body or any(
                f"`{alias}`" in body for alias, full in short.items() if full == entry["id"]
            )
            if not present:
                problems.append(f"{pack_id}: 目录中缺少条目 {entry['id']}")

    # 小节标题的「N 条」与 lock 一致。
    counts = {m.group(1): int(m.group(2)) for m in (HEADING_COUNT.match(l) for l in text.splitlines()) if m}
    for pack_id, lock in sorted(locks.items()):
        if pack_id in counts and counts[pack_id] != len(lock["entries"]):
            problems.append(
                f"{pack_id}: 标题写 {counts[pack_id]} 条，lock 有 {len(lock['entries'])} 条"
            )

    # 条目表里的 id 必须能解析到 lock（防止手写表漂移）。
    known = {entry["id"] for lock in locks.values() for entry in lock["entries"]}
    alias_ok: set[str] = set()
    for pack_id in HAND_WRITTEN:
        alias_ok.update(aliases(locks[pack_id]))
    in_tables = False
    for line_no, line in enumerate(text.splitlines(), start=1):
        if line.startswith("## "):
            in_tables = line.startswith(("## 3 ", "## 4 ", "## 5 ", "## 6 "))
        if not in_tables or not TABLE_ROW.match(line):
            continue
        for token in ID_TOKEN.findall(line):
            if token not in known and token not in alias_ok:
                problems.append(f"第 {line_no} 行：表内条目 `{token}` 不在任何 lock 中")
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Generate/check theorem-pack catalog tables from pack locks.")
    parser.add_argument("--write", action="store_true", help="rewrite the catalog file in place")
    parser.add_argument("--file", default=str(CATALOG), help="catalog path (default: references/theorem-pack-catalog.md)")
    args = parser.parse_args(argv)

    path = Path(args.file)
    if not path.is_file():
        print(f"error: catalog not found: {path}", file=sys.stderr)
        return 2
    text = path.read_text(encoding="utf-8")
    locks = load_locks()

    if args.write:
        path.write_text(rebuild(text, locks), encoding="utf-8")
        print(f"OK: wrote {path.relative_to(ROOT)}")
        return 0

    problems = check(text, locks)
    if problems:
        for problem in problems:
            print(f"FAIL: {problem}", file=sys.stderr)
        return 1
    print("OK: theorem-pack-catalog entries match pack locks")
    return 0


if __name__ == "__main__":
    sys.exit(main())