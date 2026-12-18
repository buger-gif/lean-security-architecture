#!/usr/bin/env python3
"""人话先行门禁：安全方案 / 选型报告开头必须先有「先看这一页（人话版）」。

硬门要求（任一缺失即退出码 1）：

  * 「先看这一页（人话版）」是正文第一个二级标题，排在模型 / Lean / 评分矩阵之前；
  * 产品要做什么 + 需求来源（PRD / 需求文档 / 链接等）；
  * 为什么需要安全方案（一句话威胁）；
  * 必须满足的硬约束 / 红线（逐条 + 来源；先过红线再比分数）；
  * 方案成立的前提条件 / 关键假设（逐条 + 不成立会怎样 + 缺数据处标注假设分）；
  * 各选项一句人话版（至少 3 个选项），逐项写清做法、收益、代价/风险、
    是否推荐；表格必须带「选项 / 做法 / 收益 / 代价/风险 / 推荐」五列；
  * 推荐结论与结论强度边界（模型级 / 未实机验证）；结论里第一个 O 编号
    必须与推荐列里唯一标为「推荐」的选项一致。

这个门禁只检查结构与关键词是否在场，不替人判断内容是否真实、诚实；
内容质量仍由评审人负责。

Usage::

    python3 scripts/first_look.py --file 安全设计方案.md
    python3 scripts/first_look.py --self-test

Exit codes: 0 pass, 1 missing clause, 2 usage / IO error.
"""

from __future__ import annotations

import argparse
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

FIRST_LOOK_HEADING_RE = re.compile(r"先看这一页|人话版|一页看懂|一页读懂|先说人话")
COMMENT_RE = re.compile(r"<!--.*?-->", re.S)

# 组件识别：标题或加粗小标题命中即可。
PRODUCT_RE = re.compile(r"产品.{0,8}(需求|要做什么|做什么|是什么|场景|目标)|要做什么|需求来源|需求是什么")
THREAT_RE = re.compile(r"为什么需要安全|为什么做安全|威胁|要防什么|不解决会怎样|风险是什么|安全方案.{0,8}为什么")
CONSTRAINT_RE = re.compile(r"硬约束|红线|必须满足|不可谈判|不可让步|一票否决|kill[ _-]?criteri", re.I)
PREMISE_RE = re.compile(r"前提|假设|成立条件|依赖条件|边界条件|有效期")
OPTION_TITLE_RE = re.compile(r"选项|方案|候选")
PLAIN_RE = re.compile(r"大白话|人话|一句话|通俗|说人话|直白")
CONCLUSION_TITLE_RE = re.compile(r"结论|推荐|强度|边界|拍板")

SOURCE_RE = re.compile(
    r"来源|出处|来自|\bPRD\b|需求文档|需求评审|需求背景|需求单|工单|访谈|会议纪要|"
    r"《[^》]+》|https?://|SRC-|[\w.-]+\.(?:md|pdf|docx?|html?)\b",
    re.I,
)
CONSTRAINT_SOURCE_RE = re.compile(r"来源|出处|source", re.I)
CONSEQUENCE_RE = re.compile(r"不成立|失效|缺了|缺哪|会怎样|后果|影响|退化|翻转|回退|降级|不满足|作废|作罢")
ASSUMPTION_FLAG_RE = re.compile(
    r"假设分|待实测|待核|缺数据|未估算|未测算|无数据|未验证|待验证|待补|假设|待定|未给出|没有给"
)
STRENGTH_RE = re.compile(r"模型级|未实机|未实测|未验证|论证级|假设级|不构成实现级|结论强度|强度边界")
RECOMMEND_RE = re.compile(r"推荐|首选|建议采用|建议选|结论是|结论[：:]|选定|拍板|结论与边界")
THREAT_BODY_RE = re.compile(
    r"偷|窃|攻|绕过|泄露|越权|滥用|篡改|拒绝|损失|风险|威胁|后果|侵入|注入|外发|冒用|破坏|骗取|误操作|逃逸"
)
O_ID_RE = re.compile(r"(?<![A-Za-z0-9])(O[0-9])(?![A-Za-z0-9])")
CN_OPTION_RE = re.compile(r"(?:方案|选项)\s*([一二三四五六七八九十0-9])")
SEPARATOR_RE = re.compile(r"^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$")

# 结构化对比表：五列各司其职，推荐行由「推荐」列 + 推荐结论共同决定。
OPTION_COLUMN_PATTERNS = {
    "option": re.compile(r"选项|方案编号|候选|^option$", re.I),
    "method": re.compile(r"做法|机制|怎么做|方案内容|approach|method", re.I),
    "benefit": re.compile(r"收益|好处|带来|解决什么|benefit|upside", re.I),
    "cost": re.compile(r"代价|风险|成本|牺牲|cost|risk|downside", re.I),
    "recommendation": re.compile(r"推荐|裁决|结论|verdict|recommend", re.I),
}
OPTION_COLUMN_LABELS = {
    "option": "选项",
    "method": "做法",
    "benefit": "收益",
    "cost": "代价/风险",
    "recommendation": "推荐",
}
POSITIVE_RECOMMEND_RE = re.compile(r"^(?:推荐|首选|选定|采用|建议采用|建议选|是[，,：:]?)")
NEGATIVE_RECOMMEND_RE = re.compile(
    r"^(?:不推荐|不选|不建议|不采用|未选|未推荐|未采纳|淘汰|否决|落选|暂缓|备选|放弃|否)"
)


def strip_comments(text: str) -> str:
    return COMMENT_RE.sub("", text.replace("\r\n", "\n").replace("\r", "\n"))


def is_first_look_heading(title: str) -> bool:
    return bool(FIRST_LOOK_HEADING_RE.search(title or ""))


def _plain(text: str) -> str:
    """去掉 Markdown 装饰，保留可读内容，用于长度/在场判断。"""
    text = re.sub(r"</?[^>]+>", "", text)
    text = re.sub(r"[|*_`#>~\-]", "", text)
    return re.sub(r"\s+", "", text)


def _table_data_rows(lines: list[str]) -> int:
    """Markdown 表格的数据行数（去掉表头与分隔行）。"""
    rows = [line.strip() for line in lines if line.strip().startswith("|")]
    if not rows:
        return 0
    data = 0
    for index, row in enumerate(rows):
        if SEPARATOR_RE.match(row):
            continue
        following = rows[index + 1] if index + 1 < len(rows) else ""
        if SEPARATOR_RE.match(following or ""):
            continue  # 表头
        data += 1
    return data


def _split_pipe_row(line: str) -> list[str]:
    """Split one Markdown table row; outer pipes are optional, `\\|` is literal."""
    text = line.strip()
    if text.startswith("|"):
        text = text[1:]
    if text.endswith("|") and not text.endswith("\\|"):
        text = text[:-1]
    cells: list[str] = []
    current: list[str] = []
    escaped = False
    for char in text:
        if escaped:
            current.append(char)
            escaped = False
        elif char == "\\":
            escaped = True
        elif char == "|":
            cells.append("".join(current).strip())
            current = []
        else:
            current.append(char)
    if escaped:
        current.append("\\")
    cells.append("".join(current).strip())
    return cells


def _markdown_tables(lines: list[str]) -> list[dict[str, object]]:
    """Return every pipe table as {headers, rows, line}. Fenced code is ignored."""
    tables: list[dict[str, object]] = []
    index = 0
    in_fence = False
    while index < len(lines):
        stripped = lines[index].strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            index += 1
            continue
        if in_fence or "|" not in stripped or index + 1 >= len(lines):
            index += 1
            continue
        following = lines[index + 1].strip()
        if not SEPARATOR_RE.match(following):
            index += 1
            continue
        headers = _split_pipe_row(stripped)
        rows: list[list[str]] = []
        cursor = index + 2
        while cursor < len(lines):
            row = lines[cursor].strip()
            if not row or "|" not in row:
                break
            rows.append(_split_pipe_row(row))
            cursor += 1
        tables.append({"headers": headers, "rows": rows, "line": stripped})
        index = cursor
    return tables


def _clean_marker(text: str) -> str:
    """Plain recommendation marker without decoration/emoji/bold wrappers."""
    cleaned = re.sub(r"[*_`~]", "", text).strip()
    cleaned = re.sub(r"^[^\w\u4e00-\u9fff]+", "", cleaned)
    return cleaned.strip()


def _classification(cell: str) -> str:
    marker = _clean_marker(cell)
    if not marker:
        return "empty"
    if NEGATIVE_RECOMMEND_RE.search(marker):
        return "negative"
    if POSITIVE_RECOMMEND_RE.search(marker):
        return "recommended"
    return "unmarked"


def _option_table(content: str) -> tuple[dict[str, object] | None, list[str]]:
    """Parse and cross-check the five-column option comparison table."""
    tables = _markdown_tables(content.split("\n"))
    if not tables:
        return None, [
            "各选项人话版必须用 Markdown 表格逐项写清「选项 / 做法 / 收益 / 代价/风险 / 推荐」"
        ]
    # Use the first table whose header looks like an option comparison.
    table = next(
        (
            item for item in tables
            if sum(
                1 for pattern in OPTION_COLUMN_PATTERNS.values()
                if any(pattern.search(str(header)) for header in item["headers"])
            ) >= 3
        ),
        tables[0],
    )
    headers = list(table["headers"])
    raw_rows = list(table["rows"])
    problems: list[str] = []
    columns: dict[str, int] = {}
    for name, pattern in OPTION_COLUMN_PATTERNS.items():
        matches = [i for i, header in enumerate(headers) if pattern.search(str(header))]
        if not matches:
            problems.append(
                "各选项对比表缺少「%s」列（需要五列：选项 / 做法 / 收益 / 代价/风险 / 推荐）"
                % OPTION_COLUMN_LABELS[name]
            )
        else:
            columns[name] = matches[0]
    if problems:
        return None, problems
    if len(set(columns.values())) != len(columns):
        return None, ["各选项对比表的五列必须相互独立（同一个表头不能兼任两列）"]
    if len(raw_rows) < 3:
        return None, ["各选项人话版少于 3 个选项（至少列出三个机制不同的选项）"]

    rows: list[dict[str, object]] = []
    seen: set[str] = set()
    recommended_ids: list[str] = []
    for number, raw in enumerate(raw_rows, start=1):
        if len(raw) != len(headers):
            problems.append(
                f"各选项对比表第 {number} 行有 {len(raw)} 格，表头有 {len(headers)} 列"
            )
            continue
        option_id_matches = O_ID_RE.findall(raw[columns["option"]])
        if len(set(option_id_matches)) != 1:
            problems.append(
                f"各选项对比表第 {number} 行的选项格必须带唯一 O 编号（如 O2 目标架构）"
            )
            continue
        option_id = option_id_matches[0]
        if option_id in seen:
            problems.append(f"各选项对比表出现重复编号 {option_id}")
        seen.add(option_id)
        for column in ("method", "benefit", "cost", "recommendation"):
            if not _plain(raw[columns[column]]):
                problems.append(
                    f"各选项对比表 {option_id} 的「{OPTION_COLUMN_LABELS[column]}」为空"
                )
        recommendation = raw[columns["recommendation"]]
        kind = _classification(recommendation)
        if kind == "empty":
            problems.append(f"各选项对比表 {option_id} 没有标明推荐与否")
        elif kind == "unmarked":
            problems.append(
                f"各选项对比表 {option_id} 的推荐列必须显式写「推荐/首选」或"
                f"「不推荐/淘汰/暂缓/落选」，当前是「{recommendation}」"
            )
        elif kind == "recommended":
            recommended_ids.append(option_id)
        rows.append({
            "id": option_id,
            "label": raw[columns["option"]],
            "method": raw[columns["method"]],
            "benefit": raw[columns["benefit"]],
            "cost": raw[columns["cost"]],
            "recommendation": recommendation,
            "recommended": kind == "recommended",
        })
    if len(recommended_ids) != 1:
        problems.append(
            "各选项对比表的「推荐」列必须恰好一行明确为推荐"
            f"（当前推荐 {len(recommended_ids)} 行：{', '.join(recommended_ids) or '无'}）"
        )
    return {
        "columns": columns,
        "headers": headers,
        "rows": rows,
        "recommended_id": recommended_ids[0] if len(recommended_ids) == 1 else None,
    }, problems


def parse_first_look(text: str) -> dict[str, object]:
    """Parse the first-look section into structured data for report rendering.

    Callers should run ``first_look_failures`` first; missing components yield
    ``None`` fields rather than guessed content. The report renderer uses the
    explicit recommendation mark and cross-checks it with the conclusion's
    first O-id, so row highlighting is data-driven rather than hard-coded.
    """
    found = _first_look_block(text)
    if found is None:
        raise ValueError("missing first-look section")
    heading, _level, _before, body = found
    segments = _segments(body)
    components: dict[str, dict[str, str]] = {}
    component_order: list[str] = []
    for title, content in segments:
        role = None
        if CONCLUSION_TITLE_RE.search(title):
            role = "conclusion"
        elif OPTION_TITLE_RE.search(title) and PLAIN_RE.search(title) and not THREAT_RE.search(title):
            role = "options"
        elif CONSTRAINT_RE.search(title):
            role = "constraints"
        elif PREMISE_RE.search(title):
            role = "premises"
        elif PRODUCT_RE.search(title):
            role = "product"
        elif THREAT_RE.search(title):
            role = "threat"
        if role and role not in components:
            components[role] = {"title": title, "content": content}
            component_order.append(role)

    def first_segment(*patterns: re.Pattern[str]) -> str | None:
        for title, content in segments:
            if all(pattern.search(title) for pattern in patterns):
                return content
        return None

    # Parse from the same role-selected segments that first_look_failures
    # validates. Re-scanning titles with only OPTION_TITLE_RE + PLAIN_RE can
    # misclassify a threat heading such as “…安全方案（一句话威胁）” as the
    # option table, even though the constraint check above excluded THREAT_RE.
    options, _option_problems = _option_table(
        (components.get("options") or {}).get("content", "")
    )
    premises_lines = (components.get("premises") or {}).get("content")
    premise_tables = _markdown_tables((premises_lines or "").split("\n"))
    premises = premise_tables[0] if premise_tables else None
    conclusion_parts = [
        (components.get("conclusion") or {}).get("content", "")
    ] if components.get("conclusion") else []
    if not conclusion_parts:
        conclusion_parts = [
            line.strip() for line in body
            if re.match(r"^\*{0,2}\s*(?:推荐|结论|最终建议|建议结论)", line.strip())
        ]
    conclusion = "\n".join(conclusion_parts).strip()
    conclusion_id_match = O_ID_RE.search(conclusion)
    constraint_rows = sum(
        len(table["rows"]) for table in _markdown_tables((components.get("constraints") or {}).get("content", "").split("\n"))
    )
    premises_rows = sum(
        len(table["rows"]) for table in _markdown_tables((components.get("premises") or {}).get("content", "").split("\n"))
    )
    return {
        "heading": heading,
        "body_lines": body,
        "segments": segments,
        "components": components,
        "component_order": component_order,
        "counts": {"constraints": constraint_rows, "premises": premises_rows},
        "options": options,
        "premises": premises,
        "conclusion": conclusion,
        "conclusion_id": conclusion_id_match.group(1) if conclusion_id_match else None,
        "recommended_id": options.get("recommended_id") if options else None,
    }


def _list_items(lines: list[str]) -> int:
    return sum(
        1 for line in lines
        if re.match(r"^\s*(?:[-*+]\s+|\d+[.、)]\s*)", line) and _plain(line)
    )


def _component_label(title: str) -> bool:
    """加粗小标题是否像六大组件之一（仅这些才切段，避免正文加粗被误切）。"""
    return bool(
        PRODUCT_RE.search(title)
        or THREAT_RE.search(title)
        or CONSTRAINT_RE.search(title)
        or PREMISE_RE.search(title)
        or (OPTION_TITLE_RE.search(title) and PLAIN_RE.search(title))
        or CONCLUSION_TITLE_RE.search(title)
    )


def _segments(body_lines: list[str]) -> list[tuple[str, str]]:
    """把「先看这一页」正文切成 (小标题, 内容) 段；接受 ### 标题或加粗小标题。"""
    segments: list[tuple[str, str]] = []
    title: str | None = None
    buf: list[str] = []

    def flush() -> None:
        nonlocal title, buf
        if title is not None:
            segments.append((title, "\n".join(buf)))
        title, buf = None, []

    for line in body_lines:
        stripped = line.strip()
        heading = re.match(r"^#{3,6}\s+(.*)$", stripped)
        if heading:
            flush()
            title, buf = heading.group(1).strip(), []
            continue
        bold = re.match(r"^\*\*([^*\n]{1,60})\*\*\s*[：:]?\s*(.*)$", stripped)
        if bold and _component_label(bold.group(1)):
            flush()
            title = bold.group(1).strip()
            buf = [bold.group(2)] if bold.group(2).strip() else []
            continue
        if title is not None:
            buf.append(line)
    flush()
    return segments


def _first_look_block(text: str):
    """Return (heading, level, lines_before, body_lines) or None."""
    lines = strip_comments(text).split("\n")
    in_fence = False
    for index, line in enumerate(lines):
        if line.strip().startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        match = re.match(r"^(#{2,3})\s+(.*)$", line.strip())
        if not (match and is_first_look_heading(match.group(2))):
            continue
        level = len(match.group(1))
        body: list[str] = []
        for following in lines[index + 1:]:
            closer = re.match(r"^(#{1,%d})\s+" % level, following.strip())
            if closer:
                break
            body.append(following)
        return match.group(2).strip(), level, lines[:index], body
    return None


def first_look_failures(text: str) -> list[str]:
    """硬门：返回不满足的条款；空列表 = 通过。"""
    found = _first_look_block(text)
    if found is None:
        return [
            "缺少『先看这一页（人话版）』：报告开头必须先用大白话写清产品需求、"
            "一句话威胁、硬约束红线、成立前提、各选项人话版、推荐结论与结论强度边界"
        ]
    _heading, level, before, body = found
    failures: list[str] = []

    # 位置：必须是正文第一个二级标题（排在模型 / Lean / 评分之前）。
    first_h2 = next(
        (line.strip() for line in before if line.strip().startswith("## ")), ""
    )
    if level != 2 or first_h2:
        failures.append(
            "『先看这一页（人话版）』必须是第一个正文二级标题，排在模型、Lean、"
            "评分矩阵等所有细节之前"
            + (f"（当前第一个二级标题：{first_h2[2:].strip()}）" if first_h2 else "")
        )

    segments = _segments(body)

    def locate(title_regex: re.Pattern[str], extra=None):
        for title, content in segments:
            if title_regex.search(title) and (extra is None or extra(title)):
                return content
        return None

    # 1. 产品要做什么 + 需求来源
    content = locate(PRODUCT_RE)
    if content is None or len(_plain(content)) < 12 or not SOURCE_RE.search(content + "\n"):
        failures.append(
            "『先看这一页』缺少「产品要做什么（需求来源）」：用大白话写清产品需求，"
            "并标明来源 PRD 标题/链接/需求文档"
        )

    # 2. 一句话威胁
    content = locate(THREAT_RE)
    if content is None or len(_plain(content)) < 10 or not THREAT_BODY_RE.search(content):
        failures.append(
            "『先看这一页』缺少「为什么需要安全方案（一句话威胁）」："
            "用一句话写清谁可能造成什么后果"
        )

    # 3. 硬约束 / 红线（逐条 + 来源）
    content = locate(CONSTRAINT_RE)
    if content is None:
        failures.append(
            "『先看这一页』缺少「必须满足的硬约束/红线」（逐条 + 来源）："
            "红线不过的选项直接淘汰，不得靠高分补偿"
        )
    else:
        rows = _table_data_rows(content.split("\n"))
        items = _list_items(content.split("\n"))
        if rows < 1 and items < 1:
            failures.append("『先看这一页』的硬约束/红线没有逐条列出（需要表格数据行或条目）")
        if not CONSTRAINT_SOURCE_RE.search(content):
            failures.append(
                "『先看这一页』的硬约束/红线缺少来源（逐条标注来源：PRD 条款/合同/制度/排期等）"
            )

    # 4. 方案成立的前提条件 / 关键假设（+ 不成立会怎样 + 缺数据假设分标注）
    content = locate(PREMISE_RE)
    if content is None:
        failures.append(
            "『先看这一页』缺少「方案成立的前提条件/关键假设」（逐条 + 不成立会怎样）"
        )
    else:
        rows = _table_data_rows(content.split("\n"))
        items = _list_items(content.split("\n"))
        if rows < 1 and items < 1:
            failures.append("『先看这一页』的前提条件/关键假设没有逐条列出（需要表格数据行或条目）")
        if not CONSEQUENCE_RE.search(content):
            failures.append(
                "『先看这一页』的前提条件没有写「不成立会怎样」（缺失后果/回退/翻转条件）"
            )
        if not ASSUMPTION_FLAG_RE.search(content):
            failures.append(
                "『先看这一页』没有标出缺数据的假设分/待实测状态"
                "（如“成本、工期未给数据，按假设分，附翻转条件”）"
            )

    # 5. 各选项一句人话版（至少 3 个）
    content = None
    for title, seg_body in segments:
        if (OPTION_TITLE_RE.search(title) and PLAIN_RE.search(title)
                and not THREAT_RE.search(title)):
            content = seg_body
            break
    options = None
    if content is None:
        failures.append(
            "『先看这一页』缺少「各选项一句人话版」：用大白话逐项说清每个选项的做法、"
            "收益、代价/风险、推荐与否"
        )
    else:
        options, option_problems = _option_table(content)
        failures.extend("『先看这一页』" + item for item in option_problems)

    # 6. 推荐结论与结论强度边界
    # 只校验标题下的正文：固定小标题本身含“推荐/结论强度”字样，不能拿来
    # 冒充结论与强度边界（否则空段也能过）。
    conclusion_parts = [
        seg_body
        for title, seg_body in segments
        if CONCLUSION_TITLE_RE.search(title)
    ]
    if not conclusion_parts:
        conclusion_parts = [
            line.strip() for line in body
            if re.match(r"^\*{0,2}\s*(?:推荐|结论|最终建议|建议结论)", line.strip())
        ]
    conclusion_text = "\n".join(conclusion_parts)
    if not conclusion_text.strip() or not RECOMMEND_RE.search(conclusion_text):
        failures.append("『先看这一页』缺少推荐结论（推荐哪个、为什么）")
    if not conclusion_text.strip() or not STRENGTH_RE.search(conclusion_text):
        failures.append(
            "『先看这一页』缺少结论强度边界（写明模型级/论证级、未实机验证的范围，"
            "以及不能对外主张什么）"
        )
    if conclusion_text.strip():
        conclusion_id = O_ID_RE.search(conclusion_text)
        if conclusion_id is None:
            failures.append(
                "『先看这一页』的推荐结论必须以推荐选项的 O 编号开头（如「推荐目标架构（O2）：…」），"
                "供报告高亮推荐行"
            )
        elif options and options.get("recommended_id"):
            if conclusion_id.group(1) != options["recommended_id"]:
                failures.append(
                    "『先看这一页』的推荐结论指向 %s，但选项对比表推荐列唯一标记的是 %s"
                    % (conclusion_id.group(1), options["recommended_id"])
                )

    return failures


def strip_first_look(text: str) -> str:
    """去掉「先看这一页」整段，只留下报告正文。

    供 check_proposal 做候选计数/评分矩阵检查：人话版里为了讲清楚会列
    O0/O1/O2 和成本，不能拿来冒充真正的机制对比矩阵与落选理由。
    """
    clean = strip_comments(text)
    found = _first_look_block(clean)
    if found is None:
        return clean
    _heading, _level, before, body = found
    lines = clean.split("\n")
    start = len(before)
    return "\n".join(lines[:start] + lines[start + 1 + len(body):])


class _FirstLookHTMLToMarkdown(HTMLParser):
    """把渲染后的 `.first-look` 片段还原成带标题/表格行的 Markdown 形态。

    这样 HTML 首屏与 Markdown 原文共用同一套六块校验（含表格数据行数），
    不会因为推荐句里提了一句“硬约束”就放过空的红线表。
    """

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.out: list[str] = []
        self.skip_depth = 0
        self.table_rows: list[int] = []

    def handle_starttag(self, tag: str, attrs) -> None:
        if self.skip_depth:
            self.skip_depth += 1 if tag in ("script", "style") else 0
            return
        if tag in ("script", "style"):
            self.skip_depth = 1
            return
        if re.fullmatch(r"h[1-6]", tag):
            self.out.append("\n" + "#" * int(tag[1]) + " ")
        elif tag == "table":
            self.table_rows.append(0)
            self.out.append("\n")
        elif tag == "tr":
            self.out.append("\n| ")
        elif tag == "li":
            self.out.append("\n- ")
        elif tag in ("p", "div", "br", "thead", "tbody", "section"):
            self.out.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if self.skip_depth:
            if tag in ("script", "style"):
                self.skip_depth = 0
            return
        if re.fullmatch(r"h[1-6]", tag):
            self.out.append("\n")
        elif tag in ("th", "td"):
            self.out.append(" | ")
        elif tag == "tr" and self.table_rows:
            if self.table_rows[-1] == 0:
                self.out.append("\n| --- | --- | --- |")
            self.table_rows[-1] += 1
            self.out.append("\n")
        elif tag == "table" and self.table_rows:
            self.table_rows.pop()
            self.out.append("\n")
        elif tag in ("p", "div", "li"):
            self.out.append("\n")

    def handle_data(self, data: str) -> None:
        if not self.skip_depth:
            self.out.append(data)


def first_look_html_failures(fragment_html: str, require_leading: bool = False) -> list[str]:
    """校验决策页 `.first-look` 的 inner HTML；规则与 Markdown 原文完全一致。

    ``require_leading=True`` 用于渲染后的报告：推荐结论与选项对比必须挪到
    首块最前，其余人话块仍须齐全，防止“只是源文档写了、报告仍把结论埋后面”。
    """
    parser = _FirstLookHTMLToMarkdown()
    parser.feed(fragment_html)
    parser.close()
    markdown = "".join(parser.out)
    # HTML 块级标签会带来多余空行；Markdown 表格的连续行不能有空行，
    # 否则表格解析会提前截断。只收拢「下一非空行仍是表格行」的空行。
    markdown = re.sub(r"\n(?:[ \t]*\n)+(?=[ \t]*\|?[^\n]*\|)", "\n", markdown)
    failures = first_look_failures(markdown)
    if require_leading and not failures:
        parsed = parse_first_look(markdown)
        order = list(parsed.get("component_order") or [])
        if order[:2] != ["conclusion", "options"]:
            failures.append(
                "报告首块必须先展示推荐结论与强度边界、再展示各选项对比"
                f"（当前顺序：{' → '.join(order) or '空'}）"
            )
    # HTML 版额外确认表格/选项不是只有标题：Markdown 的段内行计数依赖真实
    # 换行与管道符，这里已由转换器还原；空块会因缺少数据行/长度不足被上面拦下。
    return [item.replace("『先看这一页』", "HTML 决策页首屏") for item in failures]


GOOD_SAMPLE = """# 统一入口安全方案（示例）

## 先看这一页（人话版）

### 产品要做什么（需求来源）
把三个公网入口收敛成一个统一入口，让员工只走一个受控入口访问内部系统。来源：PRD《统一入口改造》2027 版。

### 为什么需要安全方案（一句话威胁）
三个入口各自为政，攻击者可以从没人看管的老入口直接绕进内网，偷走业务数据。

### 必须满足的硬约束/红线（不过即淘汰）
| 编号 | 硬约束/红线 | 来源 |
|---|---|---|
| HC1 | 2027-03 前必须上线，不能停服 | 立项书 §2 |
| HC2 | 必须满足等保三级 | 合规评估 |

### 方案成立的前提条件（缺了会怎样）
| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
|---|---|---|---|
| A1 | 老入口能按时下线 | 老入口仍可绕过统一入口，红线不成立，方案作废 | 待验证：下线排期未确认 |
| A2 | 预算不超过 300 万 | 超预算需缩范围或重评 | 假设分：成本尚未报价 |

### 各选项一句人话版
| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
|---|---|---|---|---|
| O0 现状 | 三个老入口继续各自暴露 | 不投入改造资源 | 红线不过，暴露面持续 | 淘汰：不满足 HC1/HC2 |
| O1 最小改动 | 在现有网关补策略 | 较快上线，改动较小 | 入口仍分散，旁路收不干净 | 不推荐：收敛不了旁路 |
| O2 目标架构 | 重建一个统一入口并默认拒绝 | 入口收敛，旁路最少 | 投入最大，交付周期最长 | ✅ 推荐：红线满足后作为目标态 |

### 推荐结论与结论强度边界
推荐目标架构（O2）：O0 过不了红线，O1 收敛不了旁路。结论强度边界：模型级推演，未实机验证，不能当作已上线验收。

## 1. 决策问题
示例正文。
"""


def self_test() -> int:
    checks: list[tuple[str, str, bool]] = [("good first-look", GOOD_SAMPLE, True)]
    mutations = {
        "missing product need": r"### 产品要做什么（需求来源）\n.*?\n(?=### 为什么需要安全方案)",
        "missing threat": r"### 为什么需要安全方案（一句话威胁）\n.*?\n(?=### 必须满足的硬约束)",
        "missing hard constraints": r"### 必须满足的硬约束/红线（不过即淘汰）\n.*?\n(?=### 方案成立的前提条件)",
        "missing premises": r"### 方案成立的前提条件（缺了会怎样）\n.*?\n(?=### 各选项一句人话版)",
        "missing plain options": r"### 各选项一句人话版\n.*?\n(?=### 推荐结论与结论强度边界)",
        "missing conclusion strength": r"### 推荐结论与结论强度边界\n.*?\n(?=## 1\. 决策问题)",
        "missing first-look section": r"## 先看这一页（人话版）\n.*?\n(?=## 1\. 决策问题)",
    }
    for label, pattern in mutations.items():
        mutated, count = re.subn(pattern, "", GOOD_SAMPLE, count=1, flags=re.S)
        if count != 1:
            print(f"FAIL: self-test could not build mutation: {label}", file=sys.stderr)
            return 1
        checks.append((label, mutated, False))

    conclusion_body = (
        "推荐目标架构（O2）：O0 过不了红线，O1 收敛不了旁路。"
        "结论强度边界：模型级推演，未实机验证，不能当作已上线验收。"
    )
    for label, replacement in (
        ("empty conclusion body with heading kept", ""),
        ("recommendation without strength boundary", "推荐目标架构（O2）：O0 过不了红线，O1 收敛不了旁路。"),
        ("strength boundary without recommendation", "结论强度：模型级推演，未实机验证。"),
        ("recommendation without option id", "推荐目标架构：O0 过不了红线，O1 收敛不了旁路。结论强度边界：模型级推演。"),
        ("recommendation disagrees with marked row", "推荐最小改动（O1）：O0 过不了红线。结论强度边界：模型级推演，未实机验证。"),
    ):
        mutated, count = re.subn(re.escape(conclusion_body), replacement, GOOD_SAMPLE, count=1)
        if count != 1:
            print(f"FAIL: self-test could not build mutation: {label}", file=sys.stderr)
            return 1
        checks.append((label, mutated, False))

    for label, old, new in (
        ("comparison missing benefit column", "| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |", "| 选项 | 做法 | 代价/风险 | 推荐 |"),
        ("comparison missing cost column", "| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |", "| 选项 | 做法 | 收益 | 推荐 |"),
        ("comparison missing recommendation column", "| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |", "| 选项 | 做法 | 收益 | 代价/风险 |"),
        ("option recommendation unmarked", "✅ 推荐：红线满足后作为目标态", "待定"),
        ("two recommended rows", "不推荐：收敛不了旁路", "✅ 推荐：也还行"),
        ("duplicate option id", "| O1 最小改动 |", "| O2 最小改动 |"),
        ("no negative marker on rejected option", "淘汰：不满足 HC1/HC2", "看起来一般"),
    ):
        mutated = GOOD_SAMPLE.replace(old, new)
        if mutated == GOOD_SAMPLE:
            print(f"FAIL: self-test could not build mutation: {label}", file=sys.stderr)
            return 1
        checks.append((label, mutated, False))

    for label, pattern in (
        ("constraints header only (no data rows)", r"^\| HC\d+.*\n"),
        ("premises header only (no data rows)", r"^\| A\d+.*\n"),
        ("only one plain option", r"^\| O[12].*\n"),
    ):
        mutated, count = re.subn(pattern, "", GOOD_SAMPLE, flags=re.M)
        if count < 1:
            print(f"FAIL: self-test could not build mutation: {label}", file=sys.stderr)
            return 1
        checks.append((label, mutated, False))

    moved = GOOD_SAMPLE.replace(
        "## 先看这一页（人话版）",
        "## 0. 摘要\n示例摘要。\n\n## 先看这一页（人话版）",
        1,
    )
    # 保留了先看这一页，但它不再排在第一个二级标题
    checks.append(("first-look not first H2", moved + "\n", False))

    # 渲染后的 HTML 与 Markdown 必须同样能拦住缺约束表/前提表/强度边界；
    # 固定小标题里的“硬约束/推荐/结论强度”不能算正文内容。
    good_html = (
        '<h2 class="sec-head">先看这一页（人话版）</h2><div class="blk-body">'
        '<h3>产品要做什么（需求来源）</h3><p>把三个公网入口收敛成一个统一入口，来源：PRD《统一入口改造》。</p>'
        '<h3>为什么需要安全方案（一句话威胁）</h3><p>攻击者可以从没人看管的老入口绕进内网，偷走业务数据。</p>'
        '<h3>必须满足的硬约束/红线（不过即淘汰）</h3><table><thead><tr><th>编号</th><th>硬约束</th><th>来源</th></tr></thead>'
        '<tbody><tr><td>HC1</td><td>2027-03 前必须上线，不能停服</td><td>立项书 §2</td></tr></tbody></table>'
        '<h3>方案成立的前提条件（缺了会怎样）</h3><table><thead><tr><th>编号</th><th>前提</th><th>不成立会怎样</th><th>状态</th></tr></thead>'
        '<tbody><tr><td>A1</td><td>老入口能按时下线</td><td>老入口仍可绕过统一入口，方案作废</td><td>待验证：排期未确认</td></tr></tbody></table>'
        '<h3>各选项一句人话版</h3><table><thead><tr><th>选项</th><th>做法</th><th>收益</th><th>代价/风险</th><th>推荐</th></tr></thead>'
        '<tbody><tr><td>O0 现状</td><td>继续暴露</td><td>不投入</td><td>红线不过</td><td>淘汰：不满足红线</td></tr>'
        '<tr><td>O1 最小改动</td><td>现有网关补策略</td><td>上线快</td><td>旁路收不干净</td><td>不推荐：收敛不了旁路</td></tr>'
        '<tr><td>O2 目标架构</td><td>重建统一入口</td><td>旁路最少</td><td>投入最大</td><td>推荐：满足红线</td></tr></tbody></table>'
        '<h3>推荐结论与结论强度边界</h3><p>推荐目标架构（O2）：O0 过不了红线。结论强度边界：模型级推演，未实机验证。</p>'
        '</div>'
    )
    html_checks: list[tuple[str, str, bool]] = [("good HTML first-look", good_html, True)]
    for label, pattern in (
        ("HTML constraints table missing", r'<h3>必须满足的硬约束/红线（不过即淘汰）</h3><table>.*?</table>'),
        ("HTML premises table missing", r'<h3>方案成立的前提条件（缺了会怎样）</h3><table>.*?</table>'),
        ("HTML constraints header only", r'<tbody><tr><td>HC1</td>.*?</tr></tbody>'),
        ("HTML strength sentence missing", r'结论强度边界：模型级推演，未实机验证。'),
    ):
        mutated, count = re.subn(pattern, "", good_html, count=1, flags=re.S)
        if count != 1:
            print(f"FAIL: self-test could not build mutation: {label}", file=sys.stderr)
            return 1
        html_checks.append((label, mutated, False))
    failed = 0
    for label, fragment, expect_pass in html_checks:
        problems = first_look_html_failures(fragment)
        if (not problems) != expect_pass:
            failed += 1
            print(f"FAIL: self-test {label}: expected pass={expect_pass}, got {len(problems)} problem(s)",
                  file=sys.stderr)
            for problem in problems[:4]:
                print(f"  - {problem}", file=sys.stderr)
    total_checks = len(checks) + len(html_checks)

    for label, text, expect_pass in checks:
        problems = first_look_failures(text)
        ok = not problems
        if ok != expect_pass:
            failed += 1
            print(f"FAIL: self-test {label}: expected pass={expect_pass}, "
                  f"got {len(problems)} problem(s)", file=sys.stderr)
            for problem in problems[:4]:
                print(f"  - {problem}", file=sys.stderr)
    if failed:
        print(f"first_look self-test: FAILED ({failed}/{total_checks} cases)", file=sys.stderr)
        return 1
    print(f"first_look self-test: OK ({total_checks} cases: Markdown + HTML missing product/threat/"
          "constraints/premises/options/strength and out-of-order placement were detected)")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="人话先行门禁（先看这一页六块）")
    parser.add_argument("--file", action="append", default=[], help="markdown file to check (repeatable)")
    parser.add_argument("files", nargs="*", help="markdown files to check")
    parser.add_argument("--self-test", action="store_true", help="run mutation self-tests")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    paths = [Path(name) for name in args.files + args.file]
    if not paths:
        parser.error("give at least one markdown file, --file, or --self-test")
    status = 0
    for path in paths:
        try:
            text = path.read_text(encoding="utf-8")
        except OSError as exc:
            print(f"error: cannot read {path}: {exc}", file=sys.stderr)
            status = 2
            continue
        problems = first_look_failures(text)
        if problems:
            status = 1
            print(f"FAIL: {path}", file=sys.stderr)
            for problem in problems:
                print(f"  - {problem}", file=sys.stderr)
        else:
            print(f"first_look: OK ({path})")
    return status


if __name__ == "__main__":
    sys.exit(main())
