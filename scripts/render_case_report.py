#!/usr/bin/env python3
"""把每个示例案例的结论页（decision.md）渲染成可直接打开的单文件 HTML。

decision.md 仍是唯一事实来源：本脚本只做排版，不改结论、不补内容。生成物写到
仓库根的 reports/，由 GitHub Pages 直接托管，因此 GitHub 上也能看到 HTML 样式。

用法：
    python3 scripts/render_case_report.py              # 生成 reports/*.html 与 index.html
    python3 scripts/render_case_report.py --check      # 只校验 reports/ 是否与源一致
    python3 scripts/render_case_report.py --case workbuddy-edition-security --out /tmp/x

源文件：examples/<case>/decision.md + meta.json
样式：  assets/templates/report/case-report.css（内联进每个页面，页面零外部依赖）
"""

from __future__ import annotations

import argparse
import html
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = REPO_ROOT / "examples"
REPORTS = REPO_ROOT / "reports"
CSS_PATH = REPO_ROOT / "assets" / "templates" / "report" / "case-report.css"
REPO_SLUG = "buger-gif/lean-security-architecture"
BLOB = "https://github.com/" + REPO_SLUG + "/blob/main"

CASE_ORDER = [
    "workbuddy-edition-security",
    "qwenwork-desktop-agent-security",
    "agent-memory-boundary",
    "browser-agent-session",
    "coding-agent-merge",
    "k8s-admission",
    "mcp-delegation-grant",
    "nonhuman-identity-oidc",
    "tenant-isolation",
]

GRADE_CAP = {"S": "实际验证通过", "A": "理论最高档", "B": "仅论证参考", "C": "已排除"}
CLAIM_TEXT = {
    "proved": "已证明",
    "conditional": "有证据 · 条件性",
    "refuted": "已推翻",
    "unknown": "未知",
}
DECISION_TEXT = {
    "go": "Go",
    "go-with-controls": "Go with controls",
    "pilot": "试点 pilot",
    "no-go": "No-go",
    "defer": "暂缓 defer",
}

CANONICAL = ["决策", "一句话", "信任根", "最大风险点", "挡不住怎么办", "什么会推翻", "结论状态"]
SYNONYMS = {
    "决策": "决策",
    "结论": "决策",
    "批什么": "决策",
    "一句话": "一句话",
    "信任根": "信任根",
    "凭什么": "信任根",
    "最大风险点": "最大风险点",
    "最大风险": "最大风险点",
    "风险点": "最大风险点",
    "挡不住怎么办": "挡不住怎么办",
    "挡不住时": "挡不住怎么办",
    "挡不住": "挡不住怎么办",
    "不可解处置": "挡不住怎么办",
    "被滥用": "挡不住怎么办",
    "什么会推翻": "什么会推翻",
    "会推翻": "什么会推翻",
    "结论状态": "结论状态",
}
EXTRA_ORDER = ["负信息", "兜得住吗", "能不能上", "谁担", "怎么退", "错了赔多少", "场景", "兜得住"]
STRIP_KEYS = {"请批", "决策人", "复审", "有效至", "未覆盖", "机器行", "验收签字"}

TONE = {
    "决策": "var(--tone-green)",
    "一句话": "var(--tone-ink)",
    "信任根": "var(--tone-blue)",
    "最大风险点": "var(--tone-rust)",
    "挡不住怎么办": "var(--tone-amber)",
    "什么会推翻": "var(--tone-violet)",
    "结论状态": "var(--tone-navy)",
}

LABELS = (
    "有效至|未覆盖|结论状态|机器行|决策人|请批|复审|一句话|建议|信任根|最大风险点|"
    "挡不住怎么办|挡不住时|挡不住|什么会推翻|会推翻|结论|决策|负信息"
)
SEG_SPLIT = re.compile(r"\s*·\s*(?=\*\*|(?:" + LABELS + r")[：:])")
MACHINE_RE = re.compile(r"claim_status\s*=\s*([a-zA-Z_-]+)")
DECISION_RE = re.compile(r"decision\s*=\s*([a-zA-Z_-]+)")


# --------------------------------------------------------------------------
# inline markdown
# --------------------------------------------------------------------------

def inline(text: str, case_id: str) -> str:
    """行内 markdown -> HTML。链接指向 GitHub 上的源文件，锚点保持页内跳转。"""
    text = text.replace("<br>", "\u0001").replace("<br/>", "\u0001")

    def link(m: "re.Match[str]") -> str:
        label, href = m.group(1), m.group(2).strip()
        if href.startswith(("http://", "https://", "mailto:")):
            return '<a href="%s">%s</a>' % (html.escape(href, quote=True), label)
        if href.startswith("#"):
            return '<a href="%s">%s</a>' % (html.escape(href, quote=True), label)
        target = BLOB + "/examples/" + case_id + "/" + href.lstrip("./")
        return '<a href="%s">%s</a>' % (html.escape(target, quote=True), label)

    parts = re.split(r"(`[^`]+`)", text)
    out = []
    for part in parts:
        if len(part) > 1 and part.startswith("`") and part.endswith("`"):
            out.append("<code>" + html.escape(part[1:-1]) + "</code>")
            continue
        t = html.escape(part, quote=False)
        t = re.sub(r"\[([^\]]+)\]\(([^)\s]+)\)", link, t)
        t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
        t = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<em>\1</em>", t)
        t = re.sub(r"~~(.+?)~~", r"<s>\1</s>", t)
        t = re.sub(r"\[(\d+)\]\((#[^)]+)\)", r"<sup><a href='\2'>[\1]</a></sup>", t)
        out.append(t)
    return "".join(out).replace("\u0001", "<br>")


# --------------------------------------------------------------------------
# markdown blocks
# --------------------------------------------------------------------------

def split_table_row(line: str):
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|"):
        s = s[:-1]
    return [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", s)]


def render_table(rows, case_id: str) -> str:
    if len(rows) < 2:
        return ""
    head = split_table_row(rows[0])
    aligns = []
    body_start = 1
    if re.match(r"^:?-{2,}:?$", split_table_row(rows[1])[0] if split_table_row(rows[1]) else ""):
        for cell in split_table_row(rows[1]):
            if cell.startswith(":") and cell.endswith(":"):
                aligns.append("center")
            elif cell.endswith(":"):
                aligns.append("right")
            else:
                aligns.append("left")
        body_start = 2
    else:
        aligns = ["left"] * len(head)

    def cell(tag: str, value: str, idx: int) -> str:
        style = ' style="text-align:%s"' % aligns[idx] if idx < len(aligns) and aligns[idx] != "left" else ""
        return "<%s%s>%s</%s>" % (tag, style, inline(value, case_id), tag)

    out = ['<div class="tbl-wrap"><table class="tbl"><thead><tr>']
    out += [cell("th", c, i) for i, c in enumerate(head)]
    out.append("</tr></thead><tbody>")
    for row in rows[body_start:]:
        cells = split_table_row(row)
        cells += [""] * (len(head) - len(cells))
        out.append("<tr>" + "".join(cell("td", c, i) for i, c in enumerate(cells[: len(head)])) + "</tr>")
    out.append("</tbody></table></div>")
    return "".join(out)


def render_blocks(lines, case_id: str) -> str:
    """把一段 markdown 行渲染成 HTML：段落、列表、表格、引用、代码块。"""
    out = []
    i = 0
    para = []

    def flush_para():
        if para:
            out.append("<p>" + inline(" ".join(para), case_id) + "</p>")
            para.clear()

    while i < len(lines):
        raw = lines[i]
        line = raw.rstrip()
        stripped = line.strip()

        if not stripped:
            flush_para()
            i += 1
            continue

        if stripped == "---":
            flush_para()
            i += 1
            continue

        if stripped.startswith("```"):
            flush_para()
            lang = stripped[3:].strip()
            block = []
            i += 1
            while i < len(lines) and not lines[i].strip().startswith("```"):
                block.append(lines[i])
                i += 1
            i += 1
            code = "\n".join(block)
            if lang == "mermaid":
                out.append(
                    '<figure class="codefig"><figcaption>流程图源（Mermaid）</figcaption>'
                    '<pre class="mermaid-src"><code>'
                    + html.escape(code)
                    + "</code></pre></figure>"
                )
            else:
                out.append(
                    '<figure class="codefig"><figcaption>%s</figcaption><pre><code>%s</code></pre></figure>'
                    % (html.escape(lang or "代码"), html.escape(code))
                )
            continue

        if stripped.startswith("|"):
            flush_para()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(lines[i].strip())
                i += 1
            out.append(render_table(rows, case_id))
            continue

        heading = re.match(r"^(#{2,6})\s+(.*)$", stripped)
        if heading:
            flush_para()
            level = min(len(heading.group(1)), 4)
            out.append("<h%d>%s</h%d>" % (level, inline(heading.group(2), case_id), level))
            i += 1
            continue

        if stripped.startswith(">"):
            flush_para()
            quote = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                quote.append(lines[i].strip()[1:].strip())
                i += 1
            body = render_blocks(quote, case_id)
            # 纯段落引用走 callout，内含列表/表格的保持简单段落
            out.append('<blockquote class="note">' + body + "</blockquote>")
            continue

        bullet = re.match(r"^\s*[-*+]\s+(.*)$", line)
        ordered = re.match(r"^\s*\d+[.)]\s+(.*)$", line)
        if bullet or ordered:
            flush_para()
            tag = "ul" if bullet else "ol"
            items = []
            while i < len(lines):
                b = re.match(r"^\s*[-*+]\s+(.*)$", lines[i])
                o = re.match(r"^\s*\d+[.)]\s+(.*)$", lines[i])
                if (tag == "ul" and b) or (tag == "ol" and o):
                    items.append(inline((b or o).group(1), case_id))
                    i += 1
                elif lines[i].strip() == "":
                    i += 1
                    break
                elif lines[i].startswith("  ") and items:
                    items[-1] += " " + inline(lines[i].strip(), case_id)
                    i += 1
                else:
                    break
            out.append("<%s>%s</%s>" % (tag, "".join("<li>%s</li>" % x for x in items), tag))
            continue

        if re.match(r"^claim_status\s*=", stripped):
            flush_para()
            i += 1
            continue

        para.append(stripped)
        i += 1

    flush_para()
    return "".join(out)


# --------------------------------------------------------------------------
# decision.md -> structured data
# --------------------------------------------------------------------------

def clean_value(value: str) -> str:
    value = value.replace("**", "")
    value = re.sub(r"^\s*[：:]\s*", "", value)
    value = re.sub(r"^\s*——\s*", "", value)
    return value.strip().strip("；;，, ")


def _split_lines(text: str):
    text = text.replace("\r", "")
    text = re.sub(r"\s*·\s*(?=\*\*)", "\n", text)
    text = re.sub(r"[；;]\s*(?=\*\*)", "\n", text)
    return [ln for ln in text.split("\n") if ln.strip()]


def parse_kv_text(text: str):
    """解析 `**键**：值 · **键**：值` 或逐行的 `**键**：值`，返回 [(键, 值)]。

    头部多为一行一个字段，§0 多为一行多个字段用 `·` 分隔；两种都按行收，
    行内再按 `·` 切成键值对，切不开的片段并入上一个值。
    """
    items = []
    for line in _split_lines(text):
        line = re.sub(r"^\s*>\s?", "", line)
        line = re.sub(r"\s*[·；]?\s*\*{0,2}机器行\*{0,2}\s*[：:]?\s*`?claim_status[\s\S]*$", "", line)
        if not line.strip():
            continue
        for seg in re.split(r"\s*·\s*", line.strip()):
            seg = seg.strip()
            if not seg:
                continue
            m = re.match(r"\*\*(.+?)\*\*\s*[：:]?\s*(.*)$", seg)
            if m:
                key = m.group(1).strip()
                rest = m.group(2).strip()
                if "：" in key or ":" in key:
                    k, prefix = re.split(r"[：:]", key, maxsplit=1)
                    key = k.strip()
                    glue = "" if rest.startswith("——") else " —— "
                    rest = prefix.strip() + (glue + rest if rest else "")
                if "+" in key:
                    first = key.split("+")[0].strip()
                    if first:
                        items.append((first, clean_value(rest)))
                    continue
                items.append((key, clean_value(rest)))
                continue
            m = re.match(r"(" + LABELS + r"|有效至)\s*[：:]?\s+(.*)$", seg)
            if m and items:
                items.append((m.group(1), clean_value(m.group(2))))
                continue
            m = re.match(r"(" + LABELS + r"|有效至)[：:]\s*(.*)$", seg)
            if m and items:
                items.append((m.group(1), clean_value(m.group(2))))
                continue
            if items:
                k, v = items[-1]
                items[-1] = (k, (v + " · " + clean_value(seg)).strip(" ·"))
    return items


def normalize_key(key: str) -> str:
    key = re.sub(r"（[^）]*）", "", key).strip()
    key = key.replace("＋", "+")
    return key


def parse_decision(text: str):
    lines = text.splitlines()
    title = ""
    for idx, line in enumerate(lines):
        if line.startswith("# "):
            title = line[2:].strip()
            lines = lines[idx + 1:]
            break

    raw_sections = [[None, []]]
    current = raw_sections[0]
    for line in lines:
        h = re.match(r"^##\s+(.*)$", line)
        if h:
            current = [h.group(1).strip(), []]
            raw_sections.append(current)
        else:
            current[1].append(line)

    header_lines = raw_sections[0][1] if raw_sections and raw_sections[0][0] is None else []
    body_sections = [s for s in raw_sections if s[0] is not None]

    quote_lines = []
    machine_text = ""
    for line in header_lines:
        s = line.strip()
        if not s or s == "---":
            continue
        if "claim_status" in s:
            machine_text += s + " "
            stripped = re.sub(
                r"\s*[·；]?\s*\*{0,2}机器行\*{0,2}\s*[：:]?\s*`?claim_status[\s\S]*$", "", s
            ).strip()
            if stripped in ("", ">"):
                continue
            if stripped.lstrip(">` ").startswith("claim_status"):
                continue
            s = stripped
        if s.startswith(">"):
            s = s[1:].strip()
        quote_lines.append(s)

    hero_items = parse_kv_text("\n".join(quote_lines)) if quote_lines else []

    machine = {}
    if machine_text:
        m = re.search(r"claim_status\s*=\s*([a-zA-Z_-]+)", machine_text)
        if m:
            machine["claim_status"] = m.group(1)
        m = re.search(r"decision\s*=\s*([a-zA-Z_-]+)", machine_text)
        if m:
            machine["decision"] = m.group(1)
        m = re.search(r"有效期\s*[:：]?\s*(\d{4}-\d{2}-\d{2})", machine_text)
        if m:
            machine["有效至"] = m.group(1)
        m = re.search(r"未覆盖\s*([0-9]+\s*/\s*[0-9]+)", machine_text)
        if m:
            machine["未覆盖"] = m.group(1).replace(" ", "")

    tldr_items = []
    kept_sections = []
    for name, body in body_sections:
        label = name.strip()
        numbered = re.match(r"^(\d+)[.、\s]*(.*)$", label)
        number = numbered.group(1) if numbered else ""
        heading = numbered.group(2).strip() if numbered else label
        if number == "0":
            table_rows = [b.strip() for b in body if b.strip().startswith("|")]
            if table_rows:
                others = [b for b in body if not b.strip().startswith("|")]
                if others:
                    tldr_items.extend(parse_kv_text("\n".join(others)))
                start = 2 if len(table_rows) > 1 else 1
                for row in table_rows[start:]:
                    cells = split_table_row(row)
                    if len(cells) < 2 or re.match(r"^:?-{2,}:?$", cells[0]):
                        continue
                    key = re.split(r"<br\s*/?>", cells[0], maxsplit=1)[0]
                    key = key.replace("**", "").strip()
                    tldr_items.append((key, clean_value(cells[1])))
            else:
                for b in body:
                    if b.strip().startswith("- "):
                        tldr_items.extend(parse_kv_text(b.strip()[2:]))
            continue
        kept_sections.append((number, heading, body))

    fields = {}
    header_meta = {}
    extras = []
    seen = set()
    for key, value in hero_items + tldr_items:
        key = normalize_key(key)
        if key in STRIP_KEYS:
            if key != "机器行" and value:
                header_meta.setdefault(key, value)
            continue
        canonical = SYNONYMS.get(key)
        if canonical:
            if canonical not in fields and value:
                fields[canonical] = value
            continue
        if not key or not value or key in seen:
            continue
        seen.add(key)
        extras.append((key, value))

    header_meta.update({k: v for k, v in machine.items() if k in ("有效至", "未覆盖")})
    if fields.get("结论状态"):
        status = fields["结论状态"]
        extra_bits = []
        if "有效至" not in status and header_meta.get("有效至"):
            extra_bits.append("有效至 " + header_meta["有效至"])
        if "未覆盖" not in status and header_meta.get("未覆盖"):
            extra_bits.append("未覆盖 " + header_meta["未覆盖"])
        if extra_bits:
            fields["结论状态"] = status + " · " + " · ".join(extra_bits)

    values = dict(fields)
    for key, value in extras:
        values[key] = value

    order = [k for k in CANONICAL if k in fields] + [k for k, _ in extras]
    return {
        "title": title,
        "machine": machine,
        "header_meta": header_meta,
        "fields": fields,
        "values": values,
        "order": order,
        "extras": extras,
        "sections": kept_sections,
    }


# --------------------------------------------------------------------------
# case rendering
# --------------------------------------------------------------------------

def load_cases(only=None):
    cases = []
    for case_id in CASE_ORDER:
        case_dir = EXAMPLES / case_id
        if only and case_id != only:
            continue
        meta_path = case_dir / "meta.json"
        md_path = case_dir / "decision.md"
        if not meta_path.exists() or not md_path.exists():
            continue
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        parsed = parse_decision(md_path.read_text(encoding="utf-8"))
        cases.append({"id": case_id, "dir": case_dir, "meta": meta, "parsed": parsed})
    return cases


def grade_of(meta) -> str:
    return (meta.get("decision_grade") or "").strip()


def coverage(meta):
    cov = meta.get("coverage") or {}
    modeled = int(cov.get("modeled") or 0)
    total = int(cov.get("total") or 0)
    return modeled, total


def field_html(value: str, case_id: str) -> str:
    # 头部字段里的 inline code 保留；其余走统一 inline 转换
    return inline(value, case_id)


def render_case_page(case, prev_case, next_case, css) -> str:
    cid = case["id"]
    meta = case["meta"]
    parsed = case["parsed"]
    fields = parsed["fields"]
    grade = grade_of(meta)
    claim = meta.get("claim_status") or "unknown"
    decision = meta.get("decision") or "unknown"
    measured = bool((meta.get("coverage") or {}).get("measured"))
    modeled, total = coverage(meta)
    deficit = len(meta.get("deficit") or [])
    options = len(meta.get("options") or [])
    title = meta.get("title") or parsed["title"] or cid
    one = fields.get("一句话") or ""

    cap = GRADE_CAP.get(grade, "未评级")
    verify = "已实机验证" if measured else "未实机验证"
    eyebrow = "安全架构评审 · 结论等级 %s · %s · %s" % (grade or "—", cap, verify)

    strip = []

    cards = []
    idx = 0
    values = dict(parsed["values"])
    order = list(parsed["order"])
    if "结论状态" not in values and claim in CLAIM_TEXT:
        bits = [CLAIM_TEXT[claim]]
        if parsed["header_meta"].get("有效至"):
            bits.append("有效至 " + parsed["header_meta"]["有效至"])
        if parsed["header_meta"].get("未覆盖"):
            bits.append("未覆盖 " + parsed["header_meta"]["未覆盖"])
        values["结论状态"] = " · ".join(bits)
        order.append("结论状态")
    for key in order:
        value = values.get(key) or ""
        tone = TONE.get(key, "var(--tone-ink)")
        cards.append(
            '<article class="q-card" style="--tone:%s"><div class="q-head">'
            '<span class="q-idx">%02d</span><span class="q-label">%s</span></div>'
            '<p class="q-text">%s</p>'
            '<div class="q-foot">source · <b>%s</b></div></article>'
            % (tone, idx + 1, html.escape(key), field_html(value, cid),
               "meta.json" if key not in parsed["values"] else "decision.md")
        )
        idx += 1

    # 决策条：头部里不进六问的字段
    strip_parts = []
    for label in ("请批", "决策人", "复审", "有效至", "未覆盖"):
        value = parsed["header_meta"].get(label)
        if value:
            if label == "未覆盖":
                m = re.match(r"^[0-9]+\s*/\s*[0-9]+", value)
                if m:
                    value = m.group(0).replace(" ", "")
            strip_parts.append((label, value))
    strip_html = ""
    if strip_parts:
        strip_html = '<div class="decision-strip">' + "".join(
            '<div><b>%s</b><span>%s</span></div>' % (label, field_html(value, cid))
            for label, value in strip_parts
        ) + "</div>"

    cover_pct = int(round(100.0 * modeled / total)) if total else 0
    stats = [
        ('<b>%d</b><span>已建模攻击路径（共 %d）</span>' % (modeled, total), ""),
        ('<b>%s</b><span>%s</span>' % ("0" if not measured else "有", "实机验证证据"), "" if measured else "alert"),
        ('<b>%d</b><span>未覆盖缺口</span>' % deficit, "alert" if deficit else "ok"),
        ('<b>%d</b><span>对比选项</span>' % options, ""),
    ]
    stats_html = "".join('<div class="stat %s">%s</div>' % (cls, body) for body, cls in stats)

    sections_html = []
    for number, heading, body in parsed["sections"]:
        sec_no = ('<span class="sec-no">%s</span>' % html.escape(number)) if number else ""
        sections_html.append(
            '<section class="sec"><h2>%s%s</h2>%s</section>'
            % (sec_no, html.escape(heading), render_blocks(body, cid))
        )

    chips = [
        '<span class="chip">claim <b>%s</b></span>' % html.escape(claim),
        '<span class="chip">decision <b>%s</b></span>' % html.escape(decision),
        '<span class="chip">覆盖 <b>%d/%d</b></span>' % (modeled, total),
        '<span class="chip">缺口 <b>%d</b></span>' % deficit,
        '<span class="chip">选项 <b>%d</b></span>' % options,
    ]

    nav = '<nav class="foot">'
    nav += '<a href="index.html">← 全部案例</a>'
    if prev_case:
        nav += '<a href="%s.html">上一案例 · %s</a>' % (prev_case["id"], html.escape(prev_case["meta"].get("title") or prev_case["id"]))
    if next_case:
        nav += '<a href="%s.html">下一案例 · %s</a>' % (next_case["id"], html.escape(next_case["meta"].get("title") or next_case["id"]))
    nav += '<span class="grow"></span>'
    nav += '<a href="%s/examples/%s/decision.md">源文件 decision.md ↗</a>' % (BLOB, cid)
    nav += '</nav>'

    src_links = [
        ("README", BLOB + "/examples/%s/README.md" % cid),
        ("threat-model.md", BLOB + "/examples/%s/threat-model.md" % cid),
        ("assumptions.md", BLOB + "/examples/%s/assumptions.md" % cid),
        ("proof-certificate.md", BLOB + "/examples/%s/proof-certificate.md" % cid),
        ("review.md", BLOB + "/examples/%s/review.md" % cid),
        ("meta.json", BLOB + "/examples/%s/meta.json" % cid),
    ]
    src_html = "".join('<a href="%s">%s</a>' % (href, label) for label, href in src_links)

    return """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<title>{title} · 结论页</title>
<meta name="description" content="{desc}">
<style>{css}</style>
</head>
<body>
<header class="topbar">
  <div class="topbar-in">
    <a class="brand" href="index.html"><span class="mark">LSA</span><span>案例结论库</span></a>
    <span class="top-id">{cid}</span>
    <div class="top-actions no-print">
      <a class="ghost-btn" href="{blob}/examples/{cid}/decision.md">源文件 ↗</a>
      <button class="print-btn" type="button" onclick="window.print()">打印 / PDF</button>
    </div>
  </div>
</header>
<main class="wrap">
  <section class="hero">
    <div>
      <div class="eyebrow"><span class="pulse"></span>{eyebrow}</div>
      <h1>{title}</h1>
      {one_html}
      <div class="chips">{chips}</div>
    </div>
    <aside class="seal-wrap" aria-label="结论等级">
      <div class="seal">
        <div class="seal-in">
          <div class="seal-grade">{grade}</div>
          <div class="seal-cap">结论等级</div>
        </div>
      </div>
      <div class="seal-note"><b>{verify}</b> · {cap}</div>
    </aside>
  </section>

  <section class="stats">{stats}</section>

  <section>
    <div class="section-head">
      <div><span class="kicker">安全六问</span><h2>一页里能查到的结论</h2></div>
      <div class="hint">每个字段都来自 decision.md 的头部或 §0，不做二次概括。右列计数来自 meta.json。</div>
    </div>
    <div class="q-grid">{cards}</div>
    {strip}
  </section>

  <article class="doc">{sections}
  </article>

  <footer class="foot">
    <span>本页由 <code>scripts/render_case_report.py</code> 从 decision.md + meta.json 生成，结论以源文件为准。</span>
    <span>评审结论不是渗透测试、代码审计或认证结论；模型未与实现绑定。</span>
    <span class="grow"></span>
    <span>{src}</span>
  </footer>
  {nav}
</main>
</body>
</html>
""" .format(
        title=html.escape(title),
        desc=html.escape((one or title)[:120]),
        css=css,
        cid=cid,
        blob=BLOB,
        eyebrow=html.escape(eyebrow),
        one_html=('<p class="oneliner">%s</p>' % field_html(one, cid)) if one else "",
        chips="".join(chips),
        grade=html.escape(grade or "—"),
        verify=html.escape(verify),
        cap=html.escape(cap),
        stats=stats_html,
        cards="".join(cards),
        strip=strip_html,
        sections="".join(sections_html),
        src=src_html,
        nav=nav,
    )


def render_index(cases, css) -> str:
    grades = {}
    claims = {}
    decisions = {}
    modeled = total_paths = 0
    measured = 0
    deficits = 0
    for case in cases:
        meta = case["meta"]
        g = grade_of(meta) or "—"
        grades[g] = grades.get(g, 0) + 1
        claims[meta.get("claim_status") or "unknown"] = claims.get(meta.get("claim_status") or "unknown", 0) + 1
        decisions[meta.get("decision") or "unknown"] = decisions.get(meta.get("decision") or "unknown", 0) + 1
        m, t = coverage(meta)
        modeled += m
        total_paths += t
        measured += 1 if (meta.get("coverage") or {}).get("measured") else 0
        deficits += len(meta.get("deficit") or [])

    cards = []
    for case in cases:
        cid = case["id"]
        meta = case["meta"]
        parsed = case["parsed"]
        g = grade_of(meta) or "—"
        m, t = coverage(meta)
        pct = int(round(100.0 * m / t)) if t else 0
        one = parsed["fields"].get("一句话") or parsed["fields"].get("决策") or ""
        cards.append(
            """<a class="case-card" href="{cid}.html">
  <div class="case-top"><span class="case-grade g-{g}">{g}</span><span class="case-id">{cid}</span></div>
  <p class="case-title">{title}</p>
  <p class="case-line">{one}</p>
  <div class="case-meta">
    <span class="chip">claim <b>{claim}</b></span>
    <span class="chip">decision <b>{decision}</b></span>
    <span class="chip">覆盖 <b>{m}/{t}</b></span>
    <span class="meter"><span class="bar"><i style="width:{pct}%"></i></span>{pct}%</span>
  </div>
  <span class="case-open">打开结论页</span>
</a>"""
            .format(
                cid=cid,
                g=html.escape(g),
                title=html.escape(meta.get("title") or cid),
                one=field_html((one[:120] + "…") if len(one) > 120 else one, cid),
                claim=html.escape(meta.get("claim_status") or "unknown"),
                decision=html.escape(meta.get("decision") or "unknown"),
                m=m,
                t=t,
                pct=pct,
            )
        )

    decision_line = " · ".join("%s %d" % (DECISION_TEXT.get(k, k), v) for k, v in sorted(decisions.items()))
    grade_line = " · ".join("%s×%d" % (k, v) for k, v in sorted(grades.items()))
    stats = [
        ('<b>%d</b><span>示例案例</span>' % len(cases), ""),
        ('<b>%d/%d</b><span>已建模攻击路径</span>' % (modeled, total_paths), ""),
        ('<b>%d</b><span>实机验证案例</span>' % measured, "alert" if measured == 0 else "ok"),
        ('<b>%d</b><span>未覆盖缺口合计</span>' % deficits, "alert"),
    ]

    return """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<title>案例结论库 · Lean 安全架构</title>
<meta name="description" content="每个示例案例的一页决策（HTML 版），源文件为 decision.md。">
<style>{css}</style>
</head>
<body>
<header class="topbar">
  <div class="topbar-in">
    <a class="brand" href="index.html"><span class="mark">LSA</span><span>案例结论库</span></a>
    <span class="top-id">reports/</span>
    <div class="top-actions no-print">
      <a class="ghost-btn" href="{blob_root}">仓库 ↗</a>
      <button class="print-btn" type="button" onclick="window.print()">打印 / PDF</button>
    </div>
  </div>
</header>
<main class="wrap">
  <section class="index-hero">
    <div class="eyebrow"><span class="pulse"></span>Lean 安全架构 · 示例案例 · HTML 结论页</div>
    <h1>每个案例，一页可以查的结论</h1>
    <p class="lead">共 {n} 个示例案例。每页的结论、六问、三道门都直接来自该案例的 <code>decision.md</code>，计数来自 <code>meta.json</code>；源文件仍是唯一事实来源。点进任意案例看完整排版。</p>
    <div class="chips">
      <span class="chip">等级 {grades}</span>
      <span class="chip">claim {claims}</span>
      <span class="chip">decision {decision_line}</span>
    </div>
  </section>

  <section class="stats">{stats}</section>

  <section>
    <div class="section-head">
      <div><span class="kicker">案例库</span><h2>九个案例，逐个打开</h2></div>
      <div class="hint">点卡片打开该案例的结论页；页面上的数字都能回到源文件核对。</div>
    </div>
    <div class="case-grid">{cards}</div>
  </section>

  <section class="notes">
    <div class="note-card"><h3>怎么读</h3><p>先看卡片上的等级与 claim，再进结论页读「安全六问」：决策、信任根、最大风险点、挡不住怎么办、什么会推翻、结论状态。</p><p>正文保留源文件的 §1–§6、附录与表格，编号不变，方便对照引用。</p></div>
    <div class="note-card"><h3>等级是什么</h3><p><b>S</b> 实际验证通过 · <b>A</b> 理论最高档 · <b>B</b> 仅论证参考 · <b>C</b> 已排除。等级只是内部证据台账，不作为对外结论；对外看 claim_status 与 decision。</p></div>
    <div class="note-card"><h3>会过期</h3><p>每个案例带有效期与推翻条件。页面不缓存结论，每次更新由 <code>decision.md</code> 重新生成；<code>--check</code> 在 CI 里校验 HTML 与源文件是否一致。</p></div>
  </section>

  <footer class="foot">
    <span>由 <code>scripts/render_case_report.py</code> 生成 · 样式复用 <code>assets/templates/report/case-report.css</code></span>
    <span class="grow"></span>
    <a href="{blob_root}">GitHub 仓库 ↗</a>
  </footer>
</main>
</body>
</html>
""".format(
        css=css,
        blob_root="https://github.com/" + REPO_SLUG,
        n=len(cases),
        grades=html.escape(grade_line),
        claims=html.escape(" · ".join("%s×%d" % (k, v) for k, v in sorted(claims.items()))),
        decision_line=html.escape(decision_line),
        stats="".join('<div class="stat %s">%s</div>' % (cls, body) for body, cls in stats),
        cards="".join(cards),
    )


def main(argv=None):
    parser = argparse.ArgumentParser(description="Render example case decision pages to HTML.")
    parser.add_argument("--check", action="store_true", help="fail when reports/ is out of date")
    parser.add_argument("--case", help="render a single case id")
    parser.add_argument("--out", default=str(REPORTS), help="output directory (default: reports/)")
    args = parser.parse_args(argv)

    if not CSS_PATH.exists():
        print("missing stylesheet: %s" % CSS_PATH, file=sys.stderr)
        return 2
    css = CSS_PATH.read_text(encoding="utf-8")
    cases = load_cases(args.case)
    if not cases:
        print("no cases found", file=sys.stderr)
        return 2

    out_dir = Path(args.out)
    rendered = {}
    for i, case in enumerate(cases):
        prev_case = cases[i - 1] if i > 0 else None
        next_case = cases[i + 1] if i + 1 < len(cases) else None
        rendered[case["id"] + ".html"] = render_case_page(case, prev_case, next_case, css)
    if not args.case:
        rendered["index.html"] = render_index(cases, css)
    rendered[".nojekyll"] = ""

    stale = []
    for name, content in rendered.items():
        path = out_dir / name
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                stale.append(name)
        else:
            out_dir.mkdir(parents=True, exist_ok=True)
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                path.write_text(content, encoding="utf-8")
                print("wrote %s" % path.relative_to(REPO_ROOT) if path.is_relative_to(REPO_ROOT) else path)

    if args.check:
        if stale:
            print("reports/ is stale: %s" % ", ".join(stale), file=sys.stderr)
            print("run: python3 scripts/render_case_report.py", file=sys.stderr)
            return 1
        print("reports/ is up to date (%d files)" % len(rendered))
    return 0


if __name__ == "__main__":
    sys.exit(main())