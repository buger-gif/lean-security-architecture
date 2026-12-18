#!/usr/bin/env python3
"""Machine gate for a conversation-level architecture proposal.

The W1/W3 contract (at least three mechanism-distinct candidates including the
O0 baseline, hard constraints before scoring, a weighted comparison matrix, a
winner with loser reasons, flip conditions and residual risk) normally lives
inside a case directory, where ``check_case.py`` enforces it.  A one-off
"give me a design" answer has no case directory, so this script checks the same
minimum on the answer text itself.  It is deliberately about structure, not
taste: it cannot tell whether the numbers are right, only that the answer
contains a comparison to decide between.

Usage::

    python3 scripts/check_proposal.py --file answer.md
    python3 scripts/check_proposal.py answer.md another.md
    sed -n '1,200p' answer.md | python3 scripts/check_proposal.py --stdin
    python3 scripts/check_proposal.py --self-test

Exit codes: 0 pass, 1 contract violation, 2 usage or IO error.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

from first_look import first_look_failures, strip_first_look

# Scoring dimensions the decision matrix may use.  Two are not enough for a
# comparison, so the gate asks for at least three distinct ones.
DIMENSIONS = {
    "security": r"安全|security|assurance|安全强度",
    "residual-risk": r"残余风险|剩余风险|residual[ _-]?risk|风险敞口",
    "cost": r"成本|预算|造价|cost|budget",
    "delivery": r"交付|上线|排期|工期|delivery|lead[ _-]?time|schedule",
    "reversibility": r"可逆|回退|回滚|reversib",
    "ops": r"运维|运营|ops\b|operations",
    "complexity": r"复杂|complex",
    "compliance": r"合规|审计|compliance|audit",
    "migration": r"迁移|migration",
    "performance": r"性能|延迟|吞吐|latency|throughput",
}

O_ID_RE = re.compile(r"(?<![A-Za-z0-9])O([0-9])(?![A-Za-z0-9])")
CN_OPTION_RE = re.compile(r"(?:方案|选项|Option)[ _-]*([一二三四五六七八九十A-Da-d1-9])")
BASELINE_RE = re.compile(
    r"(?<![A-Za-z0-9])O0(?![A-Za-z0-9])"
    r"|现状|不做|维持现状|保持现状|接受风险|维持当前|status[ _-]?quo|do[ _-]?nothing|as[ _-]?is",
    re.IGNORECASE,
)
ROW_OPTION_RE = re.compile(
    r"^(O[0-9]|方案|选项|option|现状|不做|维持|保持|接受风险|as[ _-]?is|status[ _-]?quo|do[ _-]?nothing)",
    re.IGNORECASE,
)
HARD_CONSTRAINT_RE = re.compile(r"硬约束|hard[ _-]?constraint", re.IGNORECASE)
DECISION_RE = re.compile(
    r"推荐|建议(?:采用|选择|选|使用|落地|选用)|首选|选中|选定|决定采用|裁决"
    r"|recommend|selected|chosen",
    re.IGNORECASE,
)
LOSER_RE = re.compile(
    r"落选|淘汰|不选|不采用|放弃|否决|出局|rejected|eliminated|not[ _-]?selected",
    re.IGNORECASE,
)
FLIP_RE = re.compile(
    r"翻转|改选|推翻(?:结论|选择|判断)|切换条件|改变结论|回到比较|重开"
    r"|revisit|switch[ _-]?if|flip|what[ _-]?would[ _-]?change",
    re.IGNORECASE,
)
RESIDUAL_RE = re.compile(r"残余风险|剩余风险|residual[ _-]?risk|剩余敞口", re.IGNORECASE)

# A table row counts as an option row when its first cell starts with a known
# option label.  Cells are Markdown, so strip emphasis/backticks first.
TABLE_ROW_RE = re.compile(r"^\s*\|")
CELL_CLEAN_RE = re.compile(r"[*_`~]+")


def _clean_cell(cell: str) -> str:
    return CELL_CLEAN_RE.sub("", cell).strip()


def _table_rows(lines: list[str]) -> list[str]:
    """Rows of a Markdown table, with or without the optional outer pipes.

    GFM does not require leading/trailing pipes (``a | b`` is a valid row),
    and chat-level proposals often drop them; accepting both avoids rejecting
    a well-formed comparison just because it is not boxed.
    """
    rows = []
    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue
        if TABLE_ROW_RE.match(line):
            rows.append(line)
            continue
        if stripped.startswith(("#", ">", "-", "*", "```", "<!--")):
            continue
        if stripped.count("|") >= 2:
            rows.append(line)
    return rows


def _first_cell(row: str) -> str:
    parts = row.strip().strip("|").split("|")
    return _clean_cell(parts[0]) if parts else ""


def candidate_keys(text: str) -> set[str]:
    """Normalised candidate ids found in prose, headings and table rows."""
    keys = {f"O{number}" for number in O_ID_RE.findall(text)}
    for marker in CN_OPTION_RE.findall(text):
        keys.add(f"opt:{marker.upper()}")
    for row in _table_rows(text.splitlines()):
        first = _first_cell(row)
        if not ROW_OPTION_RE.match(first):
            continue
        match = O_ID_RE.search(first)
        if match:
            keys.add(f"O{match.group(1)}")
            continue
        match = CN_OPTION_RE.search(first)
        if match:
            keys.add(f"opt:{match.group(1).upper()}")
            continue
        keys.add(f"row:{first[:24].lower()}")
    return keys


def failures_for(text: str) -> tuple[list[str], dict[str, int]]:
    """Return contract violations plus a few counts for the PASS line."""
    # HTML comments are invisible to the reader, so they must not satisfy a
    # clause (e.g. a fixture header that names the reason it expects to miss).
    text = re.sub(r"<!--.*?-->", "", text, flags=re.DOTALL)
    # 人话开头的「先看这一页」是硬门；候选/矩阵/落选/翻转/残余风险仍看正文，
    # 不让导语里的 O0/O1/O2 和成本表冒充真正的机制对比矩阵。
    failures: list[str] = first_look_failures(text)
    body_text = strip_first_look(text)
    keys = candidate_keys(body_text)
    rows = _table_rows(body_text.splitlines())
    dims = sorted(name for name, pattern in DIMENSIONS.items()
                  if re.search(pattern, body_text, re.IGNORECASE))

    counts = {"candidates": len(keys), "rows": len(rows), "dimensions": len(dims)}

    if len(keys) < 3:
        failures.append(
            f"fewer than 3 distinct candidates ({len(keys)}): name O0/O1/O2 "
            "(or 方案一/二/三) in prose or in the first table column"
        )
    if not BASELINE_RE.search(text):
        failures.append(
            "no O0 baseline (现状/不做/维持现状/接受风险): every comparison needs "
            "a do-nothing candidate, scored with the same hard constraints"
        )
    if not HARD_CONSTRAINT_RE.search(text):
        failures.append(
            "no hard constraints (硬约束): time/compliance/budget/unavailability "
            "must eliminate options before any weighted score"
        )
    if len(rows) < 3:
        failures.append(
            f"no decision matrix ({len(rows)} table row(s)): expected a table "
            "with one row per candidate"
        )
    if len(dims) < 3:
        failures.append(
            f"only {len(dims)} scoring dimension(s) ({', '.join(dims) or 'none'}): "
            "compare at least 3 of security/residual risk/cost/delivery/reversibility"
        )
    if not DECISION_RE.search(body_text):
        failures.append(
            "no explicit recommendation (推荐/建议采用/首选): the answer must pick "
            "one candidate, not just describe the options"
        )
    losers = len(LOSER_RE.findall(body_text))
    if losers < 2:
        failures.append(
            f"only {losers} loser reason(s) (落选/淘汰/不选): with 3+ candidates "
            "the two losing ones each need a reason"
        )
    if not FLIP_RE.search(body_text):
        failures.append(
            "no flip conditions (翻转条件/改选): state which evidence or metric "
            "change would switch the recommendation"
        )
    if not RESIDUAL_RE.search(body_text):
        failures.append(
            "no residual risk (残余风险/剩余风险): name what the chosen option "
            "still leaves open and who accepts it"
        )
    return failures, counts


GOOD_SAMPLE = """# 统一入口方案选型

## 先看这一页（人话版）

### 产品要做什么（需求来源）
把三个公网入口收敛成一个统一入口，让员工只走一个受控入口访问内部系统。来源：PRD《统一入口改造》2027 版。

### 为什么需要安全方案（一句话威胁）
三个入口各自为政，攻击者可以从没人看管的老入口直接绕进内网，偷走业务数据。

### 必须满足的硬约束/红线（不过即淘汰）
| 编号 | 硬约束/红线 | 来源 |
|---|---|---|
| HC1 | 2027-03 前必须上线，不能停服 | 立项书 §2 |
| HC2 | 预算 ≤ 300 万且满足等保三级 | 合规评估 |

### 方案成立的前提条件（缺了会怎样）
| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
|---|---|---|---|
| A1 | 三个旧入口能按时下线 | 旧入口仍可绕过统一入口，方案作废 | 待验证：下线排期未确认 |
| A2 | O1 存量策略可复用 | 改造成本翻倍，方案退回重评 | 假设分：成本尚未报价 |

### 各选项一句人话版
| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
|---|---|---|---|---|
| O0 现状 | 维持三个入口各自暴露 | 不投入改造资源 | 红线不过，风险继续敞口 | 淘汰：不满足硬约束 |
| O1 最小改动 | 在现有网关补策略 | 较快上线，改动较小 | 入口仍分散，旁路收不干净 | 不推荐：收敛不了旁路 |
| O2 目标架构 | 重建统一入口并默认拒绝 | 入口收敛，旁路最少 | 投入最大，交付周期最长 | ✅ 推荐：满足红线后作为目标态 |

### 推荐结论与结论强度边界
推荐目标架构（O2）：O0 过不了红线，O1 收敛不了旁路。结论强度边界：模型级推演，未实机验证，不能当作已上线验收。

## 1. 方案对比与结论

决策问题：把 3 个网关收敛成 1 个，2027-03 前上线；硬约束：预算 ≤ 300 万、等保三级、不停机。

| 候选 | 机制 | 安全强度 | 残余风险 | 成本 | 交付 | 可逆 |
|---|---|---|---|---|---|---|
| O0 现状 | 维持三个入口 | 1 | 1 | 5 | 5 | 5 |
| O1 最小改动 | 在现有网关上补策略 | 3 | 3 | 4 | 4 | 4 |
| O2 目标架构 | 重建统一入口 + 默认拒绝 | 5 | 4 | 2 | 2 | 3 |

推荐 O2：O0 的旁路不可收敛，O1 的策略漂移无法用 CI 证明。
落选 O0：风险敞口 23 条旁路无人认领；落选 O1：三个入口的默认值不一致，无法默认拒绝。
翻转条件：若预算降到 100 万或交付窗口缩到 8 周，改选 O1。
残余风险：跨租户旁路 3 条，接受人：架构负责人，2027-06 复审。
"""

BAD_SINGLE = """# 方案

## 先看这一页（人话版）

### 产品要做什么（需求来源）
把三个公网入口收敛成一个统一入口。来源：PRD《统一入口改造》。

### 为什么需要安全方案（一句话威胁）
老入口没人看管，攻击者可以绕过统一入口偷走业务数据。

### 必须满足的硬约束/红线（不过即淘汰）
| 编号 | 硬约束/红线 | 来源 |
|---|---|---|
| HC1 | 预算 ≤ 300 万 | 立项书 §2 |

### 方案成立的前提条件（缺了会怎样）
| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
|---|---|---|---|
| A1 | 工期 20 周 | 延期则方案作废 | 待验证：排期未确认 |

### 各选项一句人话版
| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
|---|---|---|---|---|
| O0 现状 | 维持三个入口各自暴露 | 不投入改造资源 | 红线不过，风险继续敞口 | 淘汰：不满足硬约束 |
| O1 最小改动 | 在现有网关补策略 | 较快上线，改动较小 | 入口仍分散，旁路收不干净 | 不推荐：收敛不了旁路 |
| O2 目标架构 | 重建统一入口并默认拒绝 | 入口收敛，旁路最少 | 投入最大，交付周期最长 | ✅ 推荐：满足红线后作为目标态 |

### 推荐结论与结论强度边界
推荐目标架构（O2）。结论强度边界：模型级推演，未实机验证。

## 1. 不完整方案

推荐 O2 目标架构：重建统一入口。硬约束满足。
| 项 | 值 |
|---|---|
| 成本 | 300 万 |
| 交付 | 20 周 |
残余风险：无。
"""

BAD_NO_FLIP = GOOD_SAMPLE.replace(
    "翻转条件：若预算降到 100 万或交付窗口缩到 8 周，改选 O1。", ""
).replace("残余风险：跨租户旁路 3 条，接受人：架构负责人，2027-06 复审。", "")


def self_test() -> int:
    missing_first_look = GOOD_SAMPLE.replace("## 先看这一页（人话版）", "## 0. 摘要", 1).split("## 1. 方案对比与结论")[0] + "## 1. 方案对比与结论" + GOOD_SAMPLE.split("## 1. 方案对比与结论")[1]
    missing_premise = GOOD_SAMPLE.replace(
        "### 方案成立的前提条件（缺了会怎样）\n", "### 其他说明\n", 1
    )
    missing_plain_options = GOOD_SAMPLE.replace(
        "### 各选项一句人话版\n", "### 其他说明\n", 1
    )
    checks: list[tuple[str, str, bool]] = [
        ("good proposal", GOOD_SAMPLE, True),
        ("single candidate rejected", BAD_SINGLE, False),
        ("missing flip/residual rejected", BAD_NO_FLIP, False),
        ("missing first-look rejected", missing_first_look, False),
        ("missing premises rejected", missing_premise, False),
        ("missing plain options rejected", missing_plain_options, False),
    ]
    failed = 0
    for label, text, expect_pass in checks:
        failures, _ = failures_for(text)
        ok = not failures
        if ok != expect_pass:
            failed += 1
            print(f"FAIL: self-test {label}: expected pass={expect_pass}, got {len(failures)} violation(s)",
                  file=sys.stderr)
            for failure in failures[:5]:
                print(f"  - {failure}", file=sys.stderr)
    if failed:
        print(f"self-test: FAILED ({failed}/{len(checks)} cases)", file=sys.stderr)
        return 1
    print(f"self-test: OK ({len(checks)} cases: single candidate, missing flip, missing residual, "
          "missing first-look/premises/plain options were detected)")
    return 0


def check_text(label: str, text: str) -> int:
    failures, counts = failures_for(text)
    if failures:
        print(f"FAIL: {label}", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        return 1
    print(
        f"check_proposal: OK ({label}: {counts['candidates']} candidate(s), "
        f"{counts['rows']} matrix row(s), {counts['dimensions']} dimension(s))"
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("files", nargs="*", help="proposal markdown files")
    parser.add_argument("--file", action="append", default=[], help="proposal markdown file (repeatable)")
    parser.add_argument("--stdin", action="store_true", help="read the proposal from stdin")
    parser.add_argument("--self-test", action="store_true", help="run the built-in mutation checks")
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    paths = [Path(name) for name in args.files + args.file]
    if not paths and not args.stdin:
        parser.error("give at least one file, --stdin, or --self-test")

    status = 0
    for path in paths:
        try:
            text = path.read_text(encoding="utf-8")
        except OSError as exc:
            print(f"error: cannot read {path}: {exc}", file=sys.stderr)
            status = 2
            continue
        status |= check_text(path.as_posix(), text)
    if args.stdin:
        status |= check_text("stdin", sys.stdin.read())
    return status


if __name__ == "__main__":
    sys.exit(main())
