#!/usr/bin/env python3
"""Measure the human-attention cost of a decision report, and check its budget.

Usage:
    python3 scripts/report_metrics.py <file.md> [<file.md> ...] [--json] [--budget]

What we measure (visible text; HTML comments are stripped):
    lines, visible chars, CJK chars (reading cost proxy), level-2 headings,
    table rows, mermaid diagrams / nodes / edges, links with anchors,
    first-screen cost (for new decision.md with 「先看这一页（人话版）」:
    everything before the first numbered detail section ``## 1`` — title,
    human-first six blocks and TLDR; legacy reports without that section keep
    the old title + §0 scope; for other files: visible text before the first
    "## " heading; non-blank lines + CJK count), section-0 cost for a
    certificate (text between "## 0" and the next "## " heading), longest
    paragraph, sentences over 60 chars.

Budget profiles (--budget):
    decision.md          first screen <= 50 lines and <= 1300 CJK (light: 40 / 650);
                         whole file <= 2500 CJK (light: 1000); at least 1 mermaid diagram;
                         zero bare ID codes outside parentheses on the first
                         screen (human language first: "最小改造方案（O1）").
                         The full first-look preface (six human blocks) is now
                         mandatory before details; the standard budget leaves
                         room for it plus the TLDR while staying bounded
                         (roughly <= 1000 CJK for the preface itself). A light
                         report still has the stricter 40-line / 650-CJK cap.
    proof-certificate.md section 0 <= 25 lines and <= 400 CJK;
                         at least 1 mermaid diagram;
                         zero bare ID codes outside parentheses in section 0.
    other                no budget, metrics only.

    Decision reports must also answer the security reviewer's questions on the
    first screen: a "信任根" (trust anchor) line, the top risk point
    (风险点 / 最大风险 / 被绕过), how unsolvable items are handled
    (monitoring / mitigation / defence-in-depth / business acceptance:
    keywords 监测 / 限损 / 归因 / 救济 / 缓解 / 纵深 / 业务接受), and what
    would overturn the decision (推翻 / 翻盘). Numbers alone are not enough.

    The residual-handling check accepts the legacy monitoring words, or at least
    2 governance words that include 限损 or 发现 (2026-12 governance extension).

    "Bare ID codes" are short internal codes such as O1 / P1 / C-1 / RR-2 /
    H-1 / T1 / E1 / PO / F1 — they make sense inside a team but not to a
    decision maker. The rule is: plain Chinese first, the code only in
    parentheses for traceability. Codes inside （...） or (...) are allowed.

Exit codes: 0 = ok, 1 = budget violation, 2 = usage / read error.

The budgets come from references/certificate-template.md "注意力预算" and
assets/templates/case/decision.md; they are intentionally deterministic so a
reviewer never has to argue about "too long" by feel.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

COMMENT_RE = re.compile(r"<!--.*?-->", re.S)
CJK_RE = re.compile(r"[\u4e00-\u9fff]")
MERMAID_RE = re.compile(r"```mermaid\n(.*?)```", re.S)
FENCE_RE = re.compile(r"```.*?```", re.S)
H2_RE = re.compile(r"^##\s", re.M)
TOKENS = ("claim_status", "decision_grade", "deficit", "O0")

# Internal codes a decision maker should not need to decode on the first screen.
# A security reviewer must see, on the first screen, what the design trusts and
# how unprovable items are contained. Presence is machine-checkable; the quality
# of the answer stays a review-gate judgement.
TRUST_ROOT_TERMS = ("信任根",)
RISK_TERMS = ("风险点", "最大风险", "可能被绕过", "会被绕过")
FLIP_TERMS = ("推翻", "翻盘")
RESIDUAL_TERMS = ("监测", "监控", "缓解", "纵深", "接受", "吊销", "限速", "隔离", "阻断", "回滚")
GOVERNANCE_TERMS = ("限损", "发现", "归因", "救济", "追回", "赔付", "申诉", "受害人")
BARE_CODE_RE = re.compile(
    r"(?<![A-Za-z0-9])(?:O[0-2]|P[1-7]|C-\d+|RR-\d+|H-\d+|T\d+|PO\d*|E[0-4]|F\d+|B\d+|V[1-5]|I[0-3])(?![A-Za-z0-9])"
)
PAREN_RE = re.compile(r"[（(][^）)]*[）)]")

# (limit, direction): "max" = must not exceed; "min" = must reach.
DECISION_BUDGET = {"first_screen_lines": (50, "max"), "first_screen_cjk": (1300, "max"),
                   "cjk": (2500, "max"), "mermaid": (1, "min"),
                   "first_screen_bare_codes": (0, "max")}
LIGHT_DECISION_BUDGET = {"first_screen_lines": (40, "max"), "first_screen_cjk": (650, "max"),
                         "cjk": (1000, "max"), "mermaid": (1, "min"),
                         "first_screen_bare_codes": (0, "max")}
CERT_BUDGET = {"section0_lines": (25, "max"), "section0_cjk": (400, "max"),
               "mermaid": (1, "min"), "section0_bare_codes": (0, "max")}


def cjk_len(text: str) -> int:
    return len(CJK_RE.findall(text))


def bare_codes(text: str) -> list[str]:
    """ID codes that are not inside parentheses (codes in （...） are traceability)."""
    return BARE_CODE_RE.findall(PAREN_RE.sub("", text))


def has_residual_handling(text: str) -> bool:
    """Legacy monitoring words pass; governing words need 限损/发现 plus one more."""
    if any(term in text for term in RESIDUAL_TERMS):
        return True
    gov = sum(1 for term in GOVERNANCE_TERMS if term in text)
    return gov >= 2 and ("限损" in text or "发现" in text)


def visible(text: str) -> str:
    return COMMENT_RE.sub("", text)


def classify(path: Path) -> str:
    name = path.name
    if name == "decision.md":
        return "decision"
    if name == "proof-certificate.md":
        return "certificate"
    return "other"


def _split_before_first_h2(lines: list[str]) -> list[str]:
    first: list[str] = []
    for line in lines:
        if line.lstrip().startswith("## "):
            break
        first.append(line)
    return first


def _first_screen(lines: list[str], kind: str) -> list[str]:
    """Decision reports: 「先看这一页（人话版）」 + 30-second TLDR.

    有先看这一页的决策页（新模板/新报告）首屏算到第一个编号细节节 ``## 1``
    之前：顶部状态句 + 先看这一页六块 + §0/TLDR。旧报告没有先看这一页时
    保持原口径（标题 + §0，或 light 的首个 H2 之前）。
    Certificates and other docs: visible text before the first H2.
    """
    if kind != "decision":
        return _split_before_first_h2(lines)
    headings = [i for i, line in enumerate(lines) if line.lstrip().startswith("## ")]
    if not headings:
        return lines
    first_look_headings = [
        i for i in headings
        if re.match(r"^##\s+(?:0\s+|§?\s*0[.、]?\s*)?先看这一页", lines[i].lstrip())
    ]
    if first_look_headings:
        look_idx = headings.index(first_look_headings[0])
        for i in headings[look_idx + 1:]:
            if re.match(r"^##\s+1(?:\s|[.、])", lines[i].lstrip()):
                return lines[:i]
        # 没有 ## 1 的新式报告：首屏=人话版 + 紧随其后的 TLDR（到下一个 H2 前）
        return lines[:headings[look_idx + 1]] if look_idx + 1 < len(headings) else lines
    first_h2 = headings[0]
    has_section0 = first_h2 is not None and re.match(r"^##\s+0\b", lines[first_h2].lstrip())
    if not has_section0:
        # light decision cards have no "## 0": the first screen is the TLDR
        # block before the first section.
        return lines[:first_h2]
    out: list[str] = []
    seen_h2 = False
    for line in lines:
        if line.lstrip().startswith("## "):
            if seen_h2:
                break
            seen_h2 = True
        out.append(line)
    return out


def _section(lines: list[str], index: str) -> list[str]:
    """Visible lines of section '## <index>' up to the next level-2 heading."""
    started = False
    out: list[str] = []
    for line in lines:
        stripped = line.lstrip()
        if stripped.startswith("## "):
            if started:
                break
            started = bool(re.match(rf"^##\s+{re.escape(index)}\b", stripped))
            continue
        if started:
            out.append(line)
    return out


def _is_light_decision(path: Path) -> bool:
    meta_path = path.parent / "meta.json"
    if not meta_path.exists():
        return False
    try:
        data = json.loads(meta_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    return bool(data.get("light"))


def measure(path: Path) -> dict:
    raw = path.read_text(encoding="utf-8")
    text = visible(raw)
    kind = classify(path)
    light = kind == "decision" and _is_light_decision(path)
    lines = text.splitlines()
    stripped_fences = FENCE_RE.sub("", text)
    body = re.sub(r"\s+", "", stripped_fences)
    first = _first_screen(lines, kind)
    first_nonblank = [line for line in first if line.strip()]
    first_text = re.sub(r"\s+", "", "\n".join(first))
    sec0 = _section(lines, "0")
    sec0_nonblank = [line for line in sec0 if line.strip()]
    sec0_text = re.sub(r"\s+", "", "\n".join(sec0))
    mermaids = MERMAID_RE.findall(text)

    paragraphs = [p.strip() for p in re.split(r"\n\s*\n", FENCE_RE.sub("", text)) if p.strip()]
    sentences = re.split(r"[。！？!?；;]", body)
    data = {
        "file": str(path),
        "kind": kind,
        "lines": len(raw.splitlines()),
        "visible_chars": len(body),
        "cjk": cjk_len(body),
        "headings": len(H2_RE.findall(text)),
        "table_rows": sum(1 for line in lines if line.strip().startswith("|")),
        "mermaid": len(mermaids),
        "mermaid_nodes": sum(len(re.findall(r"\[[^\]]*\]", block)) for block in mermaids),
        "mermaid_edges": sum(len(re.findall(r"(-->|-.->|==>)", block)) for block in mermaids),
        "link_anchors": len(re.findall(r"\]\([^)]*#[^)]*\)", text)),
        "first_screen_lines": len(first_nonblank),
        "first_screen_cjk": cjk_len(first_text),
        "first_screen_bare_codes": len(bare_codes(first_text)),
        "first_screen_has_trust_root": any(term in first_text for term in TRUST_ROOT_TERMS),
        "first_screen_has_residual_handling": has_residual_handling(first_text),
        "first_screen_has_risk_point": any(term in first_text for term in RISK_TERMS),
        "first_screen_has_flip_condition": any(term in first_text for term in FLIP_TERMS),
        "section0_lines": len(sec0_nonblank),
        "section0_cjk": cjk_len(sec0_text),
        "section0_bare_codes": len(bare_codes(sec0_text)),
        "longest_paragraph": max((len(re.sub(r"\s+", "", p)) for p in paragraphs), default=0),
        "sentences_over_60": sum(1 for s in sentences if len(s) > 60),
        "read_minutes_zh": round(cjk_len(body) / 400, 1),
        "tokens": {tok: (tok in text) for tok in TOKENS},
    }
    data["light"] = light
    violations = budget_violations(kind, data, light)
    data["budget_ok"] = None if kind == "other" else not violations
    data["violations"] = violations
    return data


def budget_violations(kind: str, data: dict, light: bool = False) -> list[str]:
    violations: list[str] = []
    if kind == "decision":
        budget = LIGHT_DECISION_BUDGET if light else DECISION_BUDGET
    elif kind == "certificate":
        budget = CERT_BUDGET
    else:
        budget = None
    if budget is None:
        return violations
    for key, (limit, direction) in budget.items():
        value = data.get(key, 0)
        if direction == "max" and value > limit:
            hint = "；编号放括号（如（F3））" if key == "first_screen_bare_codes" else ""
            violations.append(f"{key}={value} > {limit} (max){hint}")
        elif direction == "min" and value < limit:
            violations.append(f"{key}={value} < {limit} (min)")
    if kind == "decision":
        if not data.get("first_screen_has_trust_root"):
            violations.append("first_screen=缺少“信任根”：安全押在哪个机制/假设上、失效会怎样")
        if not data.get("first_screen_has_risk_point"):
            violations.append("first_screen=缺少“最大风险点”：哪个组件/数据流最可能被绕过")
        if not data.get("first_screen_has_residual_handling"):
            violations.append("first_screen=缺少“挡不住怎么办”：监测 / 限损 / 归因 / 救济 / 缓解 / 纵深 / 业务接受")
        if not data.get("first_screen_has_flip_condition"):
            violations.append("first_screen=缺少“什么会推翻”：反例 / 触发条件 / 失效场景")
    return violations


def main(argv: list[str]) -> int:
    args = [a for a in argv[1:] if a not in {"--json", "--budget"}]
    as_json = "--json" in argv
    check = "--budget" in argv
    if not args:
        print(__doc__)
        return 2
    results = []
    for arg in args:
        path = Path(arg)
        try:
            results.append(measure(path))
        except OSError as exc:
            print(f"error: cannot read {path}: {exc}", file=sys.stderr)
            return 2
    if as_json:
        print(json.dumps(results, ensure_ascii=False, indent=2))
    else:
        for item in results:
            base = (f"{item['file']}: kind={item['kind']} lines={item['lines']} "
                    f"cjk={item['cjk']} headings={item['headings']} "
                    f"tables={item['table_rows']} mermaid={item['mermaid']} "
                    f"首屏={item['first_screen_lines']}行/{item['first_screen_cjk']}字 "
                    f"裸编号={item['first_screen_bare_codes']} ")
            if item["kind"] == "decision":
                base += (f"信任根={'有' if item.get('first_screen_has_trust_root') else '缺'} "
                         f"风险点={'有' if item.get('first_screen_has_risk_point') else '缺'} "
                         f"会推翻={'有' if item.get('first_screen_has_flip_condition') else '缺'} "
                         f"不可解处置={'有' if item.get('first_screen_has_residual_handling') else '缺'} ")
            base += f"读={item['read_minutes_zh']}分"
            if item["kind"] == "certificate":
                base += (f" §0={item['section0_lines']}行/{item['section0_cjk']}字"
                         f"/裸编号{item['section0_bare_codes']}")
            print(base)
            for violation in item["violations"]:
                print(f"  BUDGET FAIL: {violation}")
    if check:
        failed = [item for item in results if item["violations"]]
        if failed:
            print(f"budget check failed: {len(failed)} file(s)", file=sys.stderr)
            return 1
        print(f"budget check passed: {len(results)} file(s)" if not as_json else "", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
