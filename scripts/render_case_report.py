#!/usr/bin/env python3
"""把示例案例或单个 case 目录渲染成可直接打开的单文件 HTML 决策报告。

decision.md 仍是唯一事实来源：本脚本只排版、不编造结论。深色 Hero 的结论与速览
数字分别提取自 decision.md 的人话推荐块与 meta.json；正文第一块把推荐结论和
各选项对比提到最前，再完整保留人话六块、模型/Lean/评分与证据。示例案例写到仓库根
的 reports/（由 GitHub Pages 托管）；单个 case 用 --case-dir 写到
<case>/html/index.html，链接改走相对路径，离线可开。

用法：
    python3 scripts/render_case_report.py              # 生成 reports/*.html 与 index.html
    python3 scripts/render_case_report.py --check      # 只校验 reports/ 是否与源一致
    python3 scripts/render_case_report.py --case workbuddy-edition-security --out /tmp/x
    python3 scripts/render_case_report.py --case-dir cases/my-case
                                                      # -> cases/my-case/html/index.html
    python3 scripts/render_case_report.py --case-dir cases/my-case --check

源文件：examples/<case>/ 或 --case-dir 指定的 case 目录（decision.md + meta.json）
样式：  assets/templates/report/case-report.css（内联进每个页面，页面零外部依赖）
"""

from __future__ import annotations

import argparse
import html
import json
import os
import posixpath
import re
import sys
from dataclasses import dataclass
from pathlib import Path

try:
    from first_look import (
        first_look_html_failures,
        first_look_failures,
        is_first_look_heading,
        parse_first_look,
    )
except ImportError:  # pragma: no cover - only when the checkout is incomplete
    def is_first_look_heading(title: str) -> bool:
        return False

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


@dataclass(frozen=True)
class LinkBase:
    """解析 markdown 相对链接。

    示例案例走 GitHub：root="examples/<id>"、prefix="<blob>/"，浏览器打开时指到仓库
    里的源文件。单个 case 走本地：root=""、prefix="<从 html/ 到 case 目录的相对路径>/"，
    指向同目录里的 markdown，离线也能点开。
    """

    root: str = ""
    prefix: str = ""
    allow_parent: bool = False

    def sub(self, *parts: str) -> "LinkBase":
        root = posixpath.normpath(posixpath.join(self.root, *parts))
        if root == ".":
            root = ""
        return LinkBase(root, self.prefix, self.allow_parent)

    def url(self, target: str) -> str:
        target, _, frag = target.partition("#")
        if not target:
            return ""
        path = posixpath.normpath(posixpath.join(self.root, target))
        if path.startswith("/"):
            return ""
        if path.startswith("..") and not self.allow_parent:
            return ""
        return self.prefix + path + (("#" + frag) if frag else "")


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

def inline(text: str, base: "LinkBase") -> str:
    """行内 markdown -> HTML。相对链接交给 LinkBase 解析（GitHub 或本地相对路径）。"""
    text = text.replace("<br>", "\u0001").replace("<br/>", "\u0001")

    def link(m: "re.Match[str]") -> str:
        label, href = m.group(1), m.group(2).strip()
        if href.startswith(("http://", "https://", "mailto:", "#")):
            return '<a href="%s">%s</a>' % (html.escape(href, quote=True), label)
        url = base.url(href)
        if not url:
            return label
        return '<a href="%s">%s</a>' % (html.escape(url, quote=True), label)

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


def render_table(rows, base: LinkBase) -> str:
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
        raw = re.sub(r"<br\s*/?>", " ", value).strip().strip("`*_ ")
        cls = ' class="nw"' if tag == "td" and re.fullmatch(r"[A-Za-z]{1,4}[-–]?\d{1,4}", raw) else ""
        return "<%s%s%s>%s</%s>" % (tag, cls, style, inline(value, base), tag)

    out = ['<div class="tbl-wrap" role="region" aria-label="数据表格（可横向滚动）" tabindex="0">'
           '<table class="tbl"><thead><tr>']
    out += [cell("th", c, i) for i, c in enumerate(head)]
    out.append("</tr></thead><tbody>")
    for row in rows[body_start:]:
        cells = split_table_row(row)
        cells += [""] * (len(head) - len(cells))
        out.append("<tr>" + "".join(cell("td", c, i) for i, c in enumerate(cells[: len(head)])) + "</tr>")
    out.append("</tbody></table></div>")
    return "".join(out)


def render_blocks(lines, base: LinkBase) -> str:
    """把一段 markdown 行渲染成 HTML：段落、列表、表格、引用、代码块。"""
    out = []
    i = 0
    para = []

    def flush_para():
        if para:
            out.append("<p>" + inline(" ".join(para), base) + "</p>")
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
            out.append(render_table(rows, base))
            continue

        heading = re.match(r"^(#{2,6})\s+(.*)$", stripped)
        if heading:
            flush_para()
            level = min(len(heading.group(1)), 4)
            out.append("<h%d>%s</h%d>" % (level, inline(heading.group(2), base), level))
            i += 1
            continue

        if stripped.startswith(">"):
            flush_para()
            quote = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                quote.append(lines[i].strip()[1:].strip())
                i += 1
            body = render_blocks(quote, base)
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
                    items.append(inline((b or o).group(1), base))
                    i += 1
                elif lines[i].strip() == "":
                    i += 1
                    break
                elif lines[i].startswith("  ") and items:
                    items[-1] += " " + inline(lines[i].strip(), base)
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
    parts = [part.strip() for part in key.split("/")]
    if len(parts) == 2 and parts[0] and parts[0] == parts[1]:
        key = parts[0]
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
    first_look = []
    kept_sections = []
    source_sections = []
    for name, body in body_sections:
        label = name.strip()
        if is_first_look_heading(label):
            # 人话前置节不进旧决策/权衡正则（避免被「解决」「方案」误抓），
            # 但必须保留在原文页，并在决策页首屏单独渲染。
            section = ("", label, body)
            first_look.append(section)
            source_sections.append(section)
            continue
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
        section = (number, heading, body)
        kept_sections.append(section)
        source_sections.append(section)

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
        "first_look": first_look,
        "source_sections": source_sections,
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
        cases.append({
            "id": case_id,
            "dir": case_dir,
            "meta": meta,
            "parsed": parsed,
            "links": LinkBase("examples/" + case_id, BLOB + "/"),
            "index": True,
        })
    return cases


def load_case_dir(case_dir: Path):
    """Load one case directory (meta.json + decision.md); used by --case-dir."""
    case_dir = case_dir.resolve()
    meta_path = case_dir / "meta.json"
    md_path = case_dir / "decision.md"
    if not meta_path.exists() or not md_path.exists():
        return None
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    parsed = parse_decision(md_path.read_text(encoding="utf-8"))
    cid = str(meta.get("case_id") or case_dir.name)
    return {"id": cid, "dir": case_dir, "meta": meta, "parsed": parsed, "index": False}


def grade_of(meta) -> str:
    return (meta.get("decision_grade") or "").strip()


def coverage(meta):
    cov = meta.get("coverage") or {}
    modeled = int(cov.get("modeled") or 0)
    total = int(cov.get("total") or 0)
    return modeled, total


def field_html(value: str, base: LinkBase) -> str:
    # 头部字段里的 inline code 保留；其余走统一 inline 转换
    return inline(value, base)


def parse_markdown_file(path):
    """读取一个 markdown 文件，切成 H2 段；H1 只作为标题，段落前的引言保留。"""
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()
    h1 = ""
    sections = []
    current = ["", []]
    in_fence = False
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            current[1].append(line)
            continue
        if not in_fence:
            m1 = re.match(r"^#\s+(.*)$", line)
            if m1 and not h1:
                h1 = m1.group(1).strip()
                continue
            m2 = re.match(r"^##\s+(.*)$", line)
            if m2:
                sections.append(current)
                current = [m2.group(1).strip(), []]
                continue
        current[1].append(line)
    sections.append(current)
    return h1, [(title, body) for title, body in sections if any(b.strip() for b in body)]


# --------------------------------------------------------------------------
# report rendering (dark hero + paper cards + sticky table of contents)
# --------------------------------------------------------------------------

def _first_look_source(parsed):
    return "\n".join(
        "## " + label + "\n" + "\n".join(body)
        for _number, label, body in parsed.get("first_look", [])
    )


def _first_look_model(parsed, label: str):
    source = _first_look_source(parsed)
    problems = first_look_failures(source)
    if problems:
        raise ValueError(label + " 未通过人话先行门禁：" + "；".join(problems))
    return parse_first_look(source)


def _evidence_attrs(target: str, find: str = "") -> str:
    """Attributes for a real button that jumps to an evidence block."""
    attrs = ' data-goto="%s"' % html.escape(str(target), quote=True)
    if find:
        attrs += ' data-find="%s"' % html.escape(str(find), quote=True)
    return attrs


def _section_target_id(parsed, pattern: str, fallback: str) -> str:
    """Resolve a summary chip to an actual section id from the document."""
    regex = re.compile(pattern)
    for index, (number, heading, _body) in enumerate(parsed.get("sections", []), start=1):
        if regex.search(str(heading or "")):
            return "sec-%s" % (number if number else "%02d" % index)
    return fallback


def _option_display_name(label: str, option_id: str) -> str:
    """Remove the option code from a label because the card shows it separately."""
    text = str(label or "").strip()
    oid = str(option_id or "").strip()
    if not oid:
        return text or "选项"

    def strip_code(match):
        parts = re.split(r"[，,]", match.group(1), maxsplit=1)
        if parts[0].strip() != oid:
            return match.group(0)
        rest = parts[1].strip() if len(parts) > 1 else ""
        return "（%s）" % rest if rest else ""

    text = re.sub(r"[（(]([^（）()]*)[）)]", strip_code, text)
    if re.search(r"(?<![A-Za-z0-9])%s(?![0-9])" % re.escape(oid), text):
        text = re.sub(
            r"(?<![A-Za-z0-9])%s(?![0-9])\s*[，,、:：\-]?\s*" % re.escape(oid), "", text
        )
    return re.sub(r"\s+", " ", text).strip() or "选项"


def render_option_cards(options, base: LinkBase) -> str:
    """Render the plain-language option cards before the full comparison table.

    Card labels and descriptions are the parsed one-line option cells verbatim;
    only the option code is moved into a separate badge. The recommended card
    comes from the same `recommended` + `recommended_id` match as the table row.
    """
    recommended_id = options.get("recommended_id")
    cards = []
    for row in options["rows"]:
        option_id = str(row.get("id") or "")
        is_recommended = bool(row.get("recommended")) and option_id == recommended_id
        cls = "opt-card is-rec" if is_recommended else "opt-card"
        badge = '<span class="opt-badge">推荐</span>' if is_recommended else ""
        name = _option_display_name(str(row.get("label") or ""), option_id)
        method = str(row.get("method") or "")
        cards.append(
            '<article class="%s" role="listitem" data-option-id="%s">'
            '<div class="opt-head"><span class="opt-id">%s</span>'
            '<span class="opt-name">%s</span>%s</div>'
            '<p class="opt-desc">%s</p></article>'
            % (
                cls,
                html.escape(option_id, quote=True),
                html.escape(option_id),
                inline(name, base),
                badge,
                inline(method, base),
            )
        )
    return (
        '<div class="opt-cards" role="list" aria-label="各选项一句人话版">%s</div>'
        % "".join(cards)
    )


def render_options_table(options, base: LinkBase) -> str:
    """Render the five-column comparison; highlight comes only from parsed data."""
    headers = list(options["headers"])
    rows = list(options["rows"])
    columns = options["columns"]
    # first_look exposes logical column positions (`option`, `method`, ...),
    # while each parsed row stores the option cell under `label` (plus id).
    row_keys = {"option": "label", "method": "method", "benefit": "benefit",
                "cost": "cost", "recommendation": "recommendation"}
    inverse = {index: row_keys[name] for name, index in columns.items()}
    recommended_id = options.get("recommended_id")
    out = [
        '<div class="tbl-wrap options-wrap" role="region" aria-label="各选项对比" tabindex="0">',
        '<table class="tbl options-table"><thead><tr>',
    ]
    for header in headers:
        out.append("<th>%s</th>" % inline(str(header), base))
    out.append("</tr></thead><tbody>")
    for row in rows:
        is_recommended = bool(row.get("recommended")) and row.get("id") == recommended_id
        cls = ' class="is-recommended"' if is_recommended else ""
        option_id = html.escape(str(row.get("id") or ""), quote=True)
        out.append('<tr%s data-option-id="%s">' % (cls, option_id))
        for index in range(len(headers)):
            key = inverse.get(index)
            value = str(row.get(key) or "") if key else ""
            cell_cls = ' class="col-%s"' % key if key else ""
            out.append("<td%s>%s</td>" % (cell_cls, inline(value, base)))
        out.append("</tr>")
    out.append("</tbody></table></div>")
    return "".join(out)


def render_first_look(parsed, base: LinkBase, label: str = "") -> str:
    """Hoist recommendation + option comparison, then keep the other four blocks.

    The six human blocks remain inside one `.first-look`; the recommendation and
    comparison are simply ordered first. No wording or conclusion is generated.
    """
    model = _first_look_model(parsed, label)
    components = model["components"]
    heading = parsed["first_look"][0][1]
    order = ["conclusion", "options", "product", "threat", "constraints", "premises"]
    out = ['<section class="first-look" id="first-look" aria-labelledby="first-look-title">']
    out.append('<h2 class="look-heading" id="first-look-title">%s</h2>' % inline(heading, base))
    for role in order:
        component = components.get(role)
        if not component:
            continue
        title = component["title"]
        content = component["content"]
        if role == "options":
            body = render_option_cards(model["options"], base) + render_options_table(model["options"], base)
        elif role == "conclusion":
            inner = render_blocks(content.split("\n"), base)
            body = (
                '<div class="verdict-box"><span class="verdict-kicker">结论</span>'
                '<div class="verdict-text">%s</div></div>' % inner
            )
        else:
            body = render_blocks(content.split("\n"), base)
        out.append(
            '<section class="look-block look-%s" id="look-%s" data-look="%s">'
            '<h3 class="look-title">%s</h3><div class="look-content">%s</div></section>'
            % (role, role, role, inline(title, base), body)
        )
    out.append("</section>")
    fragment = "".join(out)
    problems = first_look_html_failures(fragment, require_leading=True)
    if problems:
        raise ValueError((label + " 渲染后的首块未过门禁：") + "；".join(problems))
    return fragment


def _render_section(section, base: LinkBase, section_id: str, index: int) -> str:
    number, heading, body = section
    badge = number if number else "%02d" % index
    return (
        '<section class="report-section blk" id="%s">'
        '<header class="section-head"><span class="section-no" aria-hidden="true">%s</span>'
        '<div class="section-title-wrap"><span class="kicker">decision.md</span>'
        '<h2 class="section-title">%s</h2></div></header>'
        '<div class="section-body blk-body">%s</div></section>'
        % (html.escape(section_id, quote=True), html.escape(badge), inline(heading, base),
           render_blocks(body, base))
    )


def doc_block(path, label: str, base: LinkBase, pick: str = None, limit: int = None) -> str:
    """把一份佐证文档渲染成可展开的原始资料块；不在这里下结论。"""
    if not path.exists():
        return ""
    _, sections = parse_markdown_file(path)
    if pick:
        sections = [(title, body) for title, body in sections if title and re.search(pick, title)]
    if limit:
        sections = sections[:limit]
    if not sections:
        return ""
    body = []
    for heading, lines in sections:
        if heading:
            body.append('<h3 class="doc-h">%s</h3>' % inline(heading, base))
        body.append(render_blocks(lines, base))
    return (
        '<details class="doc-fold" data-print-open>'
        '<summary><span class="doc-summary-main"><span class="kicker">源文件 · %s</span>'
        '<span class="doc-title">%s</span></span><span class="doc-chevron" aria-hidden="true">＋</span></summary>'
        '<article class="docbody">%s</article></details>'
        % (html.escape(path.name), html.escape(label), "".join(body))
    )


def _hero_stats(model, meta, targets=None) -> str:
    options = model["options"]
    targets = targets or {}
    grade = grade_of(meta) or "—"
    claim = meta.get("claim_status") or "unknown"
    modeled, total = coverage(meta)
    measured = bool((meta.get("coverage") or {}).get("measured"))
    counts = model["counts"]
    raw_rec_id = options.get("recommended_id")
    rec_id = raw_rec_id or "—"
    rec_label = ""
    for row in options["rows"]:
        if row.get("id") == options.get("recommended_id"):
            rec_label = re.sub(r"[（(]\s*O[0-9]\s*[)）]", "", str(row.get("label") or "")).strip()
            break
    cap = GRADE_CAP.get(grade_of(meta), "未评级")
    stats = [
        (rec_id, "推荐选项", rec_label or "见推荐结论", targets.get("recommended"), str(raw_rec_id or "")),
        ("%s 级" % grade if grade_of(meta) else "未评级", "结论强度",
         "%s · %s" % (cap, CLAIM_TEXT.get(claim, claim)), targets.get("grade"), ""),
        ("%d / %d" % (modeled, total), "覆盖范围",
         "已建模向量 / 适用面 · %s" % ("已实机验证" if measured else "未实机验证"), targets.get("coverage"), ""),
        (str(len(options["rows"])), "对比选项",
         "%d 条硬约束 · %d 条前提" % (counts.get("constraints", 0), counts.get("premises", 0)),
         targets.get("options"), ""),
    ]
    rendered = []
    for value, name, note, target, find in stats:
        inner = (
            '<span class="stat-value">%s</span><span class="stat-label">%s</span>'
            '<span class="stat-note">%s</span>'
            % (html.escape(str(value)), html.escape(str(name)), html.escape(str(note)))
        )
        if target:
            rendered.append(
                '<button type="button" class="hero-stat hero-stat-link chip-link"%s>%s</button>'
                % (_evidence_attrs(target, find), inner)
            )
        else:
            rendered.append('<div class="hero-stat">%s</div>' % inner)
    return '<div class="hero-stats">%s</div>' % "".join(rendered)


SCRIPT = r"""
(function () {
  var doc = document.documentElement;
  var bar = document.querySelector('.read-progress-bar');
  var toTop = document.querySelector('.to-top');
  var links = Array.prototype.slice.call(document.querySelectorAll('[data-toc-link]'));
  var seen = {};
  var sections = [];
  links.forEach(function (link) {
    var id = (link.getAttribute('href') || '').replace(/^#/, '');
    var node = id ? document.getElementById(id) : null;
    if (node && !seen[id]) { seen[id] = true; sections.push(node); }
  });
  var ticking = false;
  function update() {
    var y = window.scrollY || window.pageYOffset || doc.scrollTop || 0;
    var max = Math.max(0, doc.scrollHeight - window.innerHeight);
    var ratio = max > 0 ? Math.min(1, Math.max(0, y / max)) : 0;
    if (bar) { bar.style.width = (ratio * 100).toFixed(2) + '%'; }
    if (toTop) { toTop.classList.toggle('is-visible', y > 480); }
    var active = sections.length ? sections[0].id : '';
    // Read at the viewport midline. A chip/quick-figure landing centers its
    // target, so the section it just revealed must be the one the TOC marks.
    var probe = Math.max(140, window.innerHeight * 0.5);
    sections.forEach(function (section) {
      if (section.getBoundingClientRect().top <= probe) { active = section.id; }
    });
    if (max > 0 && y >= max - 2 && sections.length) { active = sections[sections.length - 1].id; }
    links.forEach(function (link) {
      var on = link.getAttribute('href') === '#' + active;
      link.classList.toggle('is-active', on);
      if (on) { link.setAttribute('aria-current', 'location'); }
      else { link.removeAttribute('aria-current'); }
    });
    ticking = false;
  }
  function onScroll() {
    if (!ticking) { ticking = true; window.requestAnimationFrame(update); }
  }
  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('resize', onScroll);
  links.forEach(function (link) {
    link.addEventListener('click', function () {
      var id = (link.getAttribute('href') || '').replace(/^#/, '');
      links.forEach(function (other) {
        var on = other.getAttribute('href') === '#' + id;
        other.classList.toggle('is-active', on);
        if (on) { other.setAttribute('aria-current', 'location'); }
        else { other.removeAttribute('aria-current'); }
      });
    });
  });
  var evidenceButtons = Array.prototype.slice.call(document.querySelectorAll('[data-goto]'));
  var landedNode = null;
  var landedTimer = null;
  function clearLanded() {
    if (landedNode) { landedNode.classList.remove('chip-landed'); landedNode = null; }
    if (landedTimer) { window.clearTimeout(landedTimer); landedTimer = null; }
  }
  function revealEvidence(button) {
    var targetId = button.getAttribute('data-goto') || '';
    var target = document.getElementById(targetId);
    if (!target) { return; }
    var find = button.getAttribute('data-find') || '';
    var landing = target;
    if (find) {
      var optionMatch = null;
      var optionNodes = target.querySelectorAll('[data-option-id]');
      for (var i = 0; i < optionNodes.length; i++) {
        if (optionNodes[i].getAttribute('data-option-id') === find) {
          optionMatch = optionNodes[i];
          break;
        }
      }
      if (optionMatch) { landing = optionMatch; }
      else {
        var candidates = target.querySelectorAll('h2,h3,h4,h5,p,li,tr,summary,.opt-card,.look-title');
        for (var j = 0; j < candidates.length; j++) {
          if ((candidates[j].textContent || '').indexOf(find) !== -1) {
            landing = candidates[j];
            break;
          }
        }
      }
    }
    clearLanded();
    var highlight = target;
    if (landing.closest) {
      var nearest = landing.closest('.look-block, .report-section, .opt-card, .doc-fold, .options-table tr');
      if (nearest) { highlight = nearest; }
    }
    highlight.classList.add('chip-landed');
    landedNode = highlight;
    landedTimer = window.setTimeout(function () { clearLanded(); }, 2600);
    var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    landing.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: find ? 'center' : 'start' });
  }
  evidenceButtons.forEach(function (button) {
    button.addEventListener('click', function () { revealEvidence(button); });
  });
  var printBtn = document.querySelector('[data-print]');
  if (printBtn) { printBtn.addEventListener('click', function () { window.print(); }); }
  var opened = [];
  window.addEventListener('beforeprint', function () {
    document.querySelectorAll('details.doc-fold').forEach(function (item) {
      if (!item.open) { item.open = true; opened.push(item); }
    });
  });
  window.addEventListener('afterprint', function () {
    opened.forEach(function (item) { item.open = false; });
    opened = [];
  });
  update();
})();
"""


def _page(title: str, body_class: str, content: str, css: str, with_script: bool = False) -> str:
    script = "<script>" + SCRIPT + "</script>" if with_script else ""
    return (
        '<!DOCTYPE html>\n<html lang="zh-CN">\n<head>\n<meta charset="utf-8">\n'
        '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
        '<meta name="generator" content="lean-security-architecture render_case_report.py">\n'
        '<title>%s</title>\n<style>\n%s\n</style>\n</head>\n'
        '<body class="%s">\n%s\n%s\n</body>\n</html>\n'
        % (html.escape(title), css, html.escape(body_class), content, script)
    )


def render_case_page(case, prev_case, next_case, css) -> str:
    cid = case["id"]
    base = case.get("links") or LinkBase("examples/" + cid, BLOB + "/")
    meta = case["meta"]
    parsed = case["parsed"]
    header_meta = parsed["header_meta"]
    case_dir = case["dir"]
    title = meta.get("title") or parsed["title"] or cid
    model = _first_look_model(parsed, cid)
    conclusion_html = render_blocks(model["components"]["conclusion"]["content"].split("\n"), base)
    first_look = render_first_look(parsed, base, cid)

    # ---- table of contents + linear decision.md sections -------------------
    toc = ['<a class="toc-link is-active" href="#first-look" data-toc-link><span class="toc-num">00</span><span>结论与对比</span></a>']
    sections_html = []
    for index, (number, heading, body) in enumerate(parsed["sections"], start=1):
        section_id = "sec-%s" % (number if number else "%02d" % index)
        badge = number if number else "%02d" % index
        toc.append(
            '<a class="toc-link" href="#%s" data-toc-link><span class="toc-num">%s</span><span>%s</span></a>'
            % (html.escape(section_id, quote=True), html.escape(badge), inline(heading, base))
        )
        sections_html.append(_render_section((number, heading, body), base, section_id, index))

    # ---- supporting files: preserved, but collapsed under evidence --------
    doc_specs = [
        (case_dir / "decision-matrix.md", "决策矩阵 · 权重、评分与敏感性", base, None, None),
        (case_dir / "tradeoff.md", "取舍论证 · 收益、成本与机会成本", base, None, None),
        (case_dir / "threat-model.md", "威胁模型 · 防线、滥用路径与未覆盖", base,
         r"滥用|旁路|攻击链|向量|反例|未覆盖|不能挡|残余|绕过|逃逸|控制矩阵", None),
        (case_dir / "assumptions.md", "假设清单与翻转条件", base, None, None),
        (case_dir / "proof-certificate.md", "证明摘要与锚点", base,
         r"结论|假设|锚点|覆盖|摘要", 4),
        (case_dir / "review.md", "评审记录 · 状态与未关闭事项", base,
         r"评审状态|结论|未关闭|分歧|发现|未检查|限制|签字|返工", None),
        (case_dir / "lanes" / "ops.md", "运营线 · 探测、告警、退出卡", base.sub("lanes"), None, None),
        (case_dir / "lanes" / "governance.md", "治理线 · 决策人、复审、合规", base.sub("lanes"), None, None),
    ]
    docs = [block for block in (doc_block(*spec) for spec in doc_specs) if block]
    dossier_html = ""
    has_dossier = bool(docs)
    if docs:
        toc.append('<a class="toc-link" href="#dossier" data-toc-link><span class="toc-num">档</span><span>佐证档案</span></a>')
        dossier_html = (
            '<section class="report-section dossier" id="dossier">'
            '<header class="section-head"><span class="section-no" aria-hidden="true">档</span>'
            '<div class="section-title-wrap"><span class="kicker">EVIDENCE &amp; APPENDICES</span>'
            '<h2 class="section-title">佐证档案</h2></div></header>'
            '<p class="section-lead">以下为源仓库中可供复核的支持性文档，默认折叠；'
            '结论、强度边界与推荐仍只以 <code>decision.md</code> 为人话来源。</p>'
            '<div class="doc-list">%s</div></section>' % "".join(docs)
        )

    # ---- dark hero: title, recommendation, strength and data-driven stats ---
    coverage_target = _section_target_id(
        parsed, r"旁路|覆盖|未覆盖|威胁|风险|门禁与风险", "look-conclusion"
    )
    action_targets = {
        "claim": "look-conclusion",
        "decision": "look-conclusion",
        "grade": "look-conclusion",
        "recommended": "look-options",
        "coverage": coverage_target,
        "uncovered": coverage_target,
        "options": "look-options",
    }
    decision = meta.get("decision") or parsed["machine"].get("decision") or ""
    decision_label = DECISION_TEXT.get(decision, decision)
    raw_claim = str(meta.get("claim_status") or parsed["machine"].get("claim_status") or "").strip()
    chips = []
    if raw_claim:
        chips.append(
            '<button type="button" class="hero-chip chip-link"%s>claim %s</button>'
            % (_evidence_attrs(action_targets["claim"]), html.escape(raw_claim))
        )
    if decision_label:
        chips.append(
            '<button type="button" class="hero-chip chip-link"%s><span class="chip-dot"></span>决策：%s</button>'
            % (_evidence_attrs(action_targets["decision"]), html.escape(decision_label))
        )
    if header_meta.get("有效至"):
        chips.append('<span class="hero-chip chip-static">有效至 %s</span>' % html.escape(str(header_meta["有效至"])))
    if header_meta.get("未覆盖"):
        chips.append(
            '<button type="button" class="hero-chip chip-link"%s>未覆盖 %s</button>'
            % (_evidence_attrs(action_targets["uncovered"], "未覆盖"), html.escape(str(header_meta["未覆盖"])))
        )
    chips_html = '<div class="hero-chips">%s</div>' % "".join(chips) if chips else ""
    hero = (
        '<div class="read-progress" aria-hidden="true"><span class="read-progress-bar"></span></div>'
        '<a class="skip-link" href="#first-look">跳到结论与选项对比</a>'
        '<header class="hero" id="top">'
        '<div class="hero-glow" aria-hidden="true"></div><div class="hero-grid-bg" aria-hidden="true"></div>'
        '<div class="hero-inner">'
        '<div class="hero-top"><a class="brand" href="#top"><span class="brand-mark" aria-hidden="true">Σ</span>'
        '<span class="brand-text">DECISION BRIEF<small>安全架构决策报告</small></span></a>'
        '<div class="hero-tools"><a class="hero-link" href="#first-look">先看结论与对比</a>'
        '<button class="print-btn" type="button" data-print>打印 / 导出 PDF</button></div></div>'
        '<div class="hero-main"><p class="hero-eyebrow"><span class="eyebrow-dot"></span>安全架构评审 · 结论先行'
        '<span class="eyebrow-id">%s</span></p>'
        '<h1 class="hero-title">%s</h1>'
        '<div class="hero-verdict-wrap"><div class="verdict-label">推荐结论与边界</div>'
        '<div class="hero-verdict">%s</div></div>'
        '%s%s</div></div></header>'
        % (html.escape(cid), inline(title, base), conclusion_html, chips_html,
           _hero_stats(model, meta, action_targets))
    )

    toc_html = (
        '<aside class="toc" aria-label="报告目录"><div class="toc-head"><span class="toc-kicker">CONTENTS</span>'
        '<span class="toc-caption">目录 · 随滚动高亮</span></div><nav class="toc-nav">%s</nav>'
        '<div class="toc-progress-hint"><span class="toc-dot"></span>阅读进度见顶部与底部</div></aside>' % "".join(toc)
    )

    source_url = base.url("decision.md")
    footer_links = []
    if source_url:
        footer_links.append('<a href="%s">查看 decision.md 源文件</a>' % html.escape(source_url, quote=True))
    footer_links.append('<a href="#top">返回顶部 ↑</a>')
    if footer_links:
        footer = ('<footer class="report-footer"><p>本页由 <code>scripts/render_case_report.py</code> 从 '
                  '<code>decision.md</code> 与 <code>meta.json</code> 排版生成，只呈现原文，不新增结论。'
                  '结论成立范围、强度边界与证据以源文档为准。</p><div class="footer-links">%s</div></footer>'
                  % "".join(footer_links))
    else:
        footer = ('<footer class="report-footer"><p>本页由 <code>scripts/render_case_report.py</code> 从 '
                  '<code>decision.md</code> 与 <code>meta.json</code> 排版生成，只呈现原文，不新增结论。</p></footer>')

    pager = []
    if prev_case:
        pager.append('<a class="pager-link" href="%s.html"><span>← 上一篇</span><strong>%s</strong></a>'
                     % (html.escape(prev_case["id"]), html.escape(prev_case["meta"].get("title") or prev_case["id"])))
    if next_case:
        pager.append('<a class="pager-link pager-next" href="%s.html"><span>下一篇 →</span><strong>%s</strong></a>'
                     % (html.escape(next_case["id"]), html.escape(next_case["meta"].get("title") or next_case["id"])))
    if pager and case.get("index", True):
        footer += '<nav class="pager" aria-label="报告翻页">%s</nav>' % "".join(pager)

    content = (
        hero
        + '<div class="paper"><div class="paper-inner">'
        + toc_html
        + '<main class="main" id="main">'
        + first_look
        + "".join(sections_html)
        + dossier_html
        + footer
        + '</main></div></div>'
        + '<a class="to-top" href="#top" aria-label="回到顶部" title="回到顶部"><span aria-hidden="true">↑</span></a>'
    )
    return _page(str(title) + " · 决策报告", "report-page", content, css, with_script=True)


def _conclusion_excerpt(meta, parsed, base: LinkBase, limit: int = 150) -> str:
    try:
        model = _first_look_model(parsed, str(meta.get("case_id") or ""))
    except ValueError:
        return ""
    rendered = render_blocks(model["components"]["conclusion"]["content"].split("\n"), base)
    plain = html.unescape(re.sub(r"<[^>]+>", "", rendered))
    plain = re.sub(r"\s+", " ", plain).strip()
    if len(plain) > limit:
        plain = plain[: limit - 1].rstrip() + "…"
    return plain


def render_index(cases, css) -> str:
    total = len(cases)
    decision_counts = {}
    grade_a = 0
    grade_b = 0
    for case in cases:
        meta = case["meta"]
        key = str(meta.get("decision") or "unknown")
        decision_counts[key] = decision_counts.get(key, 0) + 1
        if grade_of(meta) == "A":
            grade_a += 1
        elif grade_of(meta) == "B":
            grade_b += 1
    controls = decision_counts.get("go-with-controls", 0)
    pilots = decision_counts.get("pilot", 0)
    stats = [
        (str(total), "公开示例报告", "全部由 decision.md 与 meta.json 生成"),
        (str(controls), "带条件采用", "go-with-controls · 结论附带边界"),
        (str(pilots), "先试点验证", "pilot · 未把试点写成全面结论"),
        (str(grade_a), "A 级论证", "理论最高档 %d 篇 · 仅论证参考 %d 篇" % (grade_a, grade_b)),
    ]
    stats_html = "".join(
        '<div class="hero-stat"><div class="stat-value">%s</div><div class="stat-label">%s</div>'
        '<div class="stat-note">%s</div></div>' % (html.escape(v), html.escape(l), html.escape(n))
        for v, l, n in stats
    )
    hero = (
        '<a class="skip-link" href="#library">跳到报告列表</a>'
        '<header class="hero hero-index" id="top">'
        '<div class="hero-glow" aria-hidden="true"></div><div class="hero-grid-bg" aria-hidden="true"></div>'
        '<div class="hero-inner"><div class="hero-top"><a class="brand" href="#top">'
        '<span class="brand-mark" aria-hidden="true">Σ</span><span class="brand-text">DECISION BRIEF'
        '<small>安全架构决策报告库</small></span></a>'
        '<div class="hero-tools"><a class="hero-link" href="#library">全部报告</a></div></div>'
        '<div class="hero-main"><p class="hero-eyebrow"><span class="eyebrow-dot"></span>PUBLIC EXAMPLES · 通用报告模板</p>'
        '<h1 class="hero-title">先看结论与对比，<br>再查模型与证据。</h1>'
        '<p class="index-lead">每份决策报告都从推荐结论、强度边界和各选项对比开始。'
        '往下才是安全六问、模型、Lean、评分与证据；结论只来自原文。</p>'
        '<div class="hero-stats index-stats">%s</div></div></div></header>' % stats_html
    )
    cards = []
    for case in cases:
        cid = case["id"]
        meta = case["meta"]
        parsed = case["parsed"]
        base = case.get("links") or LinkBase("examples/" + cid, BLOB + "/")
        grade = grade_of(meta) or "—"
        decision = str(meta.get("decision") or "")
        claim = str(meta.get("claim_status") or "unknown")
        modeled, total_cov = coverage(meta)
        measured = bool((meta.get("coverage") or {}).get("measured"))
        title = meta.get("title") or parsed["title"] or cid
        excerpt = _conclusion_excerpt(meta, parsed, base)
        cards.append(
            '<a class="case-card" href="%s.html">'
            '<div class="case-card-top"><span class="grade-badge grade-%s">%s 级 · %s</span>'
            '<span class="decision-badge">%s</span></div>'
            '<h3 class="case-title">%s</h3>'
            '<p class="case-excerpt">%s</p>'
            '<div class="case-meta"><span>已建模 %d / %d</span><span>%s</span><span>%s</span></div>'
            '<div class="case-card-foot"><span class="case-id">%s</span><span class="read-more">查看报告 <b aria-hidden="true">→</b></span></div>'
            '</a>'
            % (
                html.escape(cid), html.escape(grade), html.escape(grade),
                html.escape(GRADE_CAP.get(grade, "未评级")), html.escape(DECISION_TEXT.get(decision, decision or "未注明")),
                inline(str(title), base), html.escape(excerpt or "结论与选项对比见报告正文。"),
                modeled, total_cov, html.escape(CLAIM_TEXT.get(claim, claim)),
                "已实机验证" if measured else "未实机验证", html.escape(cid),
            )
        )
    content = (
        hero
        + '<main class="library" id="library"><header class="library-head">'
        '<span class="kicker">REPORT LIBRARY</span><h2>全部决策报告</h2>'
        '<p>按公开示例顺序排列。每篇报告零外部依赖，可直接打开、打印或导出 PDF。</p></header>'
        + '<div class="case-grid">%s</div>' % "".join(cards)
        + '<footer class="report-footer library-footer"><p>由 <code>scripts/render_case_report.py</code> 从公开示例的 '
        '<code>decision.md</code>、<code>meta.json</code> 与支持性文档生成；样式中不含任何内部业务内容。</p></footer></main>'
        + '<a class="to-top" href="#top" aria-label="回到顶部" title="回到顶部"><span aria-hidden="true">↑</span></a>'
    )
    return _page("安全架构决策报告库", "index-page", content, css, with_script=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Render case decision reports to HTML.")
    parser.add_argument("--check", action="store_true", help="fail when the rendered pages are out of date")
    parser.add_argument("--case", help="render a single example case id")
    parser.add_argument("--case-dir", help="render one case directory to its html/ report")
    parser.add_argument("--out", help="output directory (default: reports/, or <case-dir>/html)")
    args = parser.parse_args(argv)

    if args.case and args.case_dir:
        print("--case and --case-dir are mutually exclusive", file=sys.stderr)
        return 2
    if not CSS_PATH.exists():
        print("missing stylesheet: %s" % CSS_PATH, file=sys.stderr)
        return 2
    css = CSS_PATH.read_text(encoding="utf-8")

    local = bool(args.case_dir)
    try:
        if local:
            case = load_case_dir(Path(args.case_dir))
            if case is None:
                print("not a case directory (need meta.json and decision.md): %s" % args.case_dir, file=sys.stderr)
                return 2
            out_dir = Path(args.out) if args.out else case["dir"] / "html"
            rel = os.path.relpath(case["dir"], out_dir)
            prefix = "" if rel == "." else Path(rel).as_posix().rstrip("/") + "/"
            case["links"] = LinkBase("", prefix, allow_parent=True)
            rendered = {"index.html": render_case_page(case, None, None, css)}
        else:
            cases = load_cases(args.case)
            if not cases:
                print("no cases found", file=sys.stderr)
                return 2
            out_dir = Path(args.out) if args.out else REPORTS
            rendered = {}
            for i, case in enumerate(cases):
                prev_case = cases[i - 1] if i > 0 else None
                next_case = cases[i + 1] if i + 1 < len(cases) else None
                rendered[case["id"] + ".html"] = render_case_page(case, prev_case, next_case, css)
            if not args.case:
                rendered["index.html"] = render_index(cases, css)
            rendered[".nojekyll"] = ""
    except ValueError as exc:
        print("render failed: %s" % exc, file=sys.stderr)
        return 2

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
                try:
                    shown = path.resolve().relative_to(REPO_ROOT)
                except ValueError:
                    shown = path
                print("wrote %s" % shown)

    if args.check:
        if stale:
            print("out of date: %s" % ", ".join(stale), file=sys.stderr)
            print("re-run without --check to regenerate, then run "
                  "`python3 scripts/check_report_html.py --self-test`", file=sys.stderr)
            return 1
        print("up to date (%d files)" % len(rendered))
    return 0


if __name__ == "__main__":
    sys.exit(main())
