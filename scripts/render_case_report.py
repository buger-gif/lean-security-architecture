#!/usr/bin/env python3
"""把示例案例或单个 case 目录渲染成可直接打开的单文件 HTML 结论工作台。

decision.md 仍是唯一事实来源：本脚本只做排版，不改结论、不补内容；佐证文档按标签页
引用。示例案例写到仓库根的 reports/（由 GitHub Pages 托管）；单个 case 用 --case-dir
写到 <case>/html/index.html，链接改走相对路径，离线可开。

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
    from first_look import is_first_look_heading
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

    out = ['<div class="tbl-wrap"><table class="tbl"><thead><tr>']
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


def section_html(section, base: LinkBase, extra_class: str = "") -> str:
    number, heading, body = section
    no = ('<span class="sec-no">%s</span>' % html.escape(number)) if number else ""
    return (
        '<section class="blk%s"><div class="blk-head"><div>'
        '<span class="kicker">decision.md</span><h2 class="sec-head">%s%s</h2></div></div>'
        '<div class="blk-body">%s</div></section>'
        % (" " + extra_class if extra_class else "", no, html.escape(heading), render_blocks(body, base))
    )


def doc_block(path, label: str, base: LinkBase, pick: str = None, limit: int = None) -> str:
    """把一份佐证文档渲染成带来源标注的块；pick 用正则挑 H2 段。"""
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
        '<article class="docblock"><div class="blk-head"><div>'
        '<span class="kicker">源文件 · %s</span><h2>%s</h2></div></div>'
        '<div class="docbody">%s</div></article>'
        % (html.escape(path.name), html.escape(label), "".join(body))
    )


def render_case_page(case, prev_case, next_case, css) -> str:
    cid = case["id"]
    base = case.get("links") or LinkBase("examples/" + cid, BLOB + "/")
    index = case.get("index", True)
    meta = case["meta"]
    parsed = case["parsed"]
    fields = parsed["fields"]
    header_meta = parsed["header_meta"]
    case_dir = case["dir"]
    grade = grade_of(meta)
    claim = meta.get("claim_status") or "unknown"
    decision = meta.get("decision") or "unknown"
    measured = bool((meta.get("coverage") or {}).get("measured"))
    modeled, total = coverage(meta)
    deficit_items = meta.get("deficit") or []
    deficit = len(deficit_items)
    options = len(meta.get("options") or [])
    title = meta.get("title") or parsed["title"] or cid
    one = fields.get("一句话") or ""
    if not one:
        candidate = fields.get("决策") or ""
        one = candidate if 0 < len(candidate) <= 140 else ""
    cap = GRADE_CAP.get(grade, "未评级")
    verify = "已实机验证" if measured else "未实机验证"
    eyebrow = "安全架构评审 · 结论等级 %s · %s · %s" % (grade or "—", cap, verify)

    # ---- 六问卡片 -------------------------------------------------------
    values = dict(parsed["values"])
    order = list(parsed["order"])
    if "结论状态" not in values and claim in CLAIM_TEXT:
        bits = [CLAIM_TEXT[claim]]
        if header_meta.get("有效至"):
            bits.append("有效至 " + header_meta["有效至"])
        if header_meta.get("未覆盖"):
            bits.append("未覆盖 " + header_meta["未覆盖"])
        values["结论状态"] = " · ".join(bits)
        order.append("结论状态")

    cards = []
    for idx, key in enumerate(order):
        value = values.get(key) or ""
        tone = TONE.get(key, "var(--tone-ink)")
        cards.append(
            '<article class="q-card" style="--tone:%s"><div class="q-head">'
            '<span class="q-idx">%02d</span><span class="q-label">%s</span></div>'
            '<p class="q-text">%s</p>'
            '<div class="q-foot">source · <b>%s</b></div></article>'
            % (tone, idx + 1, html.escape(key), field_html(value, base),
               "decision.md" if key in parsed["values"] else "meta.json")
        )

    # 决策条：头部里不进六问的字段
    strip_parts = []
    for label in ("请批", "决策人", "复审", "有效至", "未覆盖"):
        value = header_meta.get(label)
        if value:
            if label == "未覆盖":
                m = re.match(r"^[0-9]+\s*/\s*[0-9]+", value)
                if m:
                    value = m.group(0).replace(" ", "")
            strip_parts.append((label, value))
    strip_html = ""
    if strip_parts:
        strip_html = '<div class="decision-strip">' + "".join(
            '<div><b>%s</b><span>%s</span></div>' % (html.escape(label), field_html(value, base))
            for label, value in strip_parts
        ) + "</div>"

    # ---- 面板 -----------------------------------------------------------
    def decision_section(pattern):
        for section in parsed["sections"]:
            if re.search(pattern, section[1]):
                return section_html(section, base)
        return ""

    stats = [
        ('<b>%d/%d</b><span>已建模攻击路径</span>' % (modeled, total), ""),
        ('<b>%s</b><span>%s</span>' % ("0" if not measured else "有", "实机验证证据"), "" if measured else "alert"),
        ('<b>%d</b><span>未关闭缺口</span>' % deficit, "alert" if deficit else "ok"),
        ('<b>%d</b><span>对比选项</span>' % options, ""),
    ]
    stats_html = '<div class="stats compact">%s</div>' % "".join(
        '<div class="stat %s">%s</div>' % (cls, body) for body, cls in stats
    )

    first_look_html = "".join(
        section_html(section, base, extra_class="first-look")
        for section in parsed.get("first_look", [])
    )

    decision_parts = [
        first_look_html,
        '<section class="blk"><div class="blk-head"><div><span class="kicker">安全六问</span>'
        '<h2>一页能查到的判断</h2></div><span class="hint">头部 / §0 / meta.json</span></div>'
        + stats_html
        + '<div class="q-grid">%s</div>' % "".join(cards)
        + strip_html
        + "</section>",
        decision_section(r"解决谁|解决什么|解决"),
    ]

    tradeoff_parts = [
        decision_section(r"选项|方案|替代|分阶段"),
        doc_block(case_dir / "decision-matrix.md", "决策矩阵 · 权重、评分与敏感性", base),
        doc_block(case_dir / "tradeoff.md", "取舍论证 · 收益、成本与机会成本", base),
    ]

    bypass_parts = [
        decision_section(r"三道门|凭什么"),
        decision_section(r"旁路"),
        doc_block(
            case_dir / "threat-model.md",
            "威胁模型 · 滥用路径、反例入口与未覆盖",
            base,
            pick=r"滥用|旁路|攻击链|向量|反例|未覆盖|不能挡|残余|绕过|逃逸|控制矩阵",
        ),
    ]

    governance_parts = [
        decision_section(r"退出|条件|接受|签字|担责"),
        doc_block(case_dir / "lanes" / "ops.md", "运营线 · 探测、告警、退出卡", base.sub("lanes")),
        doc_block(case_dir / "lanes" / "governance.md", "治理线 · 决策人、复审、合规", base.sub("lanes")),
        doc_block(case_dir / "review.md", "评审 · 状态、发现与未关闭事项", base, pick=r"评审状态|结论|未关闭|分歧|发现|未检查|限制|签字|返工"),
    ]

    cov_items = [
        ("已建模 / 威胁总数", "%d / %d" % (modeled, total), "coverage.modeled / total"),
        ("实机验证证据", "有" if measured else "无", "coverage.measured"),
        ("未关闭缺口", "%d 项" % deficit, "deficit[]"),
        ("对比选项", "%d 个" % options, "options[]"),
    ]
    cov_html = (
        '<section class="blk"><div class="blk-head"><div><span class="kicker">meta.json</span>'
        '<h2>覆盖与证据</h2></div><span class="hint">%s</span></div><div class="cov-grid">%s</div>'
        '<p class="hint" style="margin-top:10px">覆盖按案例的 vectors 台账计数；“有证据”指实机验证，目前九个案例都是 0；缺口逐项销账，不按百分比折算。</p></section>'
        % (
            html.escape("复审依据"),
            "".join(
                '<div class="cov-cell"><span>%s</span><b>%s</b><em>%s</em></div>'
                % (html.escape(label), html.escape(value), html.escape(note))
                for label, value, note in cov_items
            ),
        )
    )

    if deficit_items:
        rows = "".join(
            "<tr><td>%s</td><td>%s</td><td>%s</td></tr>"
            % (
                inline(item.get("gap") or "（未登记说明）", base),
                html.escape(item.get("owner") or "—"),
                html.escape(item.get("due") or "—"),
            )
            for item in deficit_items
        )
        deficit_html = (
            '<section class="blk"><div class="blk-head"><div><span class="kicker">meta.json · deficit</span>'
            '<h2>未关闭缺口</h2></div><span class="hint">共 %d 项，关一项销一项</span></div>'
            '<div class="tbl-wrap"><table class="tbl deficit-tbl"><thead><tr><th>缺口</th><th>责任人</th><th>截止</th></tr></thead><tbody>%s</tbody></table></div></section>'
            % (deficit, rows)
        )
    else:
        deficit_html = '<section class="blk"><p class="empty">没有登记未关闭缺口。</p></section>'

    evidence_parts = [
        cov_html,
        deficit_html,
        decision_section(r"附录"),
        doc_block(case_dir / "assumptions.md", "假设清单与推翻条件", base),
        doc_block(case_dir / "proof-certificate.md", "证明摘要与锚点", base, pick=r"结论|假设|锚点|覆盖|摘要", limit=4),
    ]

    source_parts = [
        section_html(section, base)
        for section in parsed.get("source_sections", parsed["sections"])
    ]

    tabs_def = [
        ("decision", "决策", decision_parts),
        ("tradeoff", "权衡", tradeoff_parts),
        ("bypass", "旁路", bypass_parts),
        ("governance", "治理", governance_parts),
        ("evidence", "证据", evidence_parts),
        ("source", "原文", source_parts),
    ]

    counts = {"decision": len(cards)}
    panels = []
    for key, label, parts in tabs_def:
        parts = [p for p in parts if p]
        counts.setdefault(key, len(parts))
        inner = "".join(parts) or '<section class="blk"><p class="empty">本案例没有可展示的 %s 内容，回源文件查看。</p></section>' % html.escape(label)
        panels.append(
            '<section class="tabpanel%s" id="panel-%s" data-panel="%s">%s</section>'
            % (" active" if key == "decision" else "", key, key, inner)
        )

    tab_html = "".join(
        '<button class="tab%s" data-tab="%s" type="button">%s%s</button>'
        % (
            " active" if key == "decision" else "",
            key,
            label,
            ('<span class="n">%d</span>' % counts[key]) if key in ("decision", "source") else "",
        )
        for key, label, _ in tabs_def
    )

    rail_labels = {
        "decision": "先看这一页、六问、结论条",
        "tradeoff": "决策矩阵、取舍、敏感性",
        "bypass": "三道门、滥用路径、反例",
        "governance": "运营线、治理线、退出卡",
        "evidence": "覆盖、缺口、假设、锚点",
        "source": "decision.md 逐节全文",
    }
    rail_items = "".join(
        '<button class="rail-item%s" data-goto="%s" type="button"><b>%s</b><span>%s</span></button>'
        % (" active" if key == "decision" else "", key, label, rail_labels[key])
        for key, label, _ in tabs_def
    )

    deficit_list = "".join(
        '<li><span>%s</span><em>%s</em></li>'
        % (
            inline(item.get("gap") or "（未登记说明）", base),
            html.escape(" · ".join(x for x in (item.get("owner"), item.get("due")) if x) or "—"),
        )
        for item in deficit_items
    ) or '<li><span>无未关闭缺口</span></li>'

    facts = [
        ("结论状态", values.get("结论状态") or "未声明"),
        ("claim", claim),
        ("decision", decision + (" · " + DECISION_TEXT[decision] if decision in DECISION_TEXT else "")),
        ("结论等级", "%s · %s" % (grade or "—", cap)),
        ("覆盖", "%d/%d · %s" % (modeled, total, "已实机验证" if measured else "未实机验证")),
        ("有效期", header_meta.get("有效至") or "未声明"),
    ]
    facts_html = "".join(
        '<div class="ins-block"><span>%s</span><b>%s</b></div>'
        % (html.escape(label), inline(value, base) if value else "—")
        for label, value in facts
    )

    src_names = ["decision.md", "README.md", "threat-model.md", "assumptions.md",
                 "proof-certificate.md", "review.md", "meta.json"]
    def source_links(names, span: bool) -> str:
        out = []
        for name in names:
            url = base.url(name)
            if not url or not (case_dir / name).exists():
                continue
            if span:
                out.append('<a href="%s"><span>%s</span></a>' % (url, name))
            else:
                out.append('<a href="%s">%s</a>' % (url, name))
        return "".join(out)

    ins_src = source_links(src_names, True)
    rail_src = source_links(
        ("decision.md", "threat-model.md", "tradeoff.md", "decision-matrix.md",
         "lanes/ops.md", "lanes/governance.md", "review.md", "meta.json"),
        False,
    )

    chips = [
        '<span class="chip">claim <b>%s</b></span>' % html.escape(claim),
        '<span class="chip">decision <b>%s</b></span>' % html.escape(decision),
        '<span class="chip">覆盖 <b>%d/%d</b></span>' % (modeled, total),
        '<span class="chip">缺口 <b>%d</b></span>' % deficit,
        '<span class="chip">选项 <b>%d</b></span>' % options,
    ]

    nav = '<nav class="board-foot no-print">'
    if index:
        nav += '<a href="index.html">← 全部案例</a>'
    if prev_case:
        nav += '<a href="%s.html">上一案例 · %s</a>' % (
            prev_case["id"],
            html.escape(prev_case["meta"].get("title") or prev_case["id"]),
        )
    if next_case:
        nav += '<a href="%s.html">下一案例 · %s</a>' % (
            next_case["id"],
            html.escape(next_case["meta"].get("title") or next_case["id"]),
        )
    nav += '<span class="grow"></span>'
    if base.url("decision.md"):
        nav += '<a href="%s">源文件 decision.md ↗</a>' % html.escape(base.url("decision.md"), quote=True)
    nav += "</nav>"

    home_href = "index.html" if index else "#"
    all_cases = '<a href="index.html">全部案例</a>' if index else ""
    src_url = base.url("decision.md") or "#"

    head = (
        '<div class="board-head"><div class="eyebrow"><span class="pulse"></span>%s</div>'
        "<h1>%s</h1>%s<div class=\"chips\">%s</div></div>"
        % (
            html.escape(eyebrow),
            html.escape(title),
            ('<p class="oneliner">%s</p>' % field_html(one, base)) if one else "",
            "".join(chips),
        )
    )

    return """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<title>{title} · 结论工作台</title>
<meta name="description" content="{desc}">
<style>{css}</style>
</head>
<body class="caseview">
<header class="appbar">
  <a class="brand" href="{home_href}"><span class="mark">LSA</span><span>案例工作台</span></a>
  <div class="case-id"><b>{cid}</b><span>{title}</span></div>
  <nav class="tabbar no-print" role="tablist">{tabs}</nav>
  <div class="app-act no-print">
    {all_cases}
    <a href="{src_url}">源文件 ↗</a>
    <button class="print-btn" type="button" onclick="window.print()">打印 / PDF</button>
  </div>
</header>
<div class="shell">
  <aside class="rail">
    <div class="rail-sum">
      <div class="rail-seal"><div class="seal mini"><div class="seal-in"><div class="seal-grade">{grade}</div><div class="seal-cap">等级</div></div></div></div>
      <div class="rail-facts">
        <div><span>claim</span><b>{claim}</b></div>
        <div><span>decision</span><b>{decision}</b></div>
        <div><span>覆盖</span><b>{modeled}/{total}</b></div>
        <div><span>缺口</span><b>{deficit}</b></div>
      </div>
    </div>
    <div class="rail-title">阅读路径</div>
    {rail_items}
    <div class="rail-title">源文件</div>
    <div class="rail-src">{rail_src}</div>
    <div class="rail-note">结论以 decision.md 为准；本页只做排版，不改写、不补结论。数字来自 meta.json。</div>
  </aside>
  <main class="board">
    {head}
    <div class="board-scroll" id="board-scroll">
      {panels}
    </div>
    {nav}
  </main>
  <aside class="inspector">
    <div class="ins-title">判断依据</div>
    {facts}
    <div class="ins-title">缺口跟踪（{deficit} 项）</div>
    <ul class="deficit">{deficit_list}</ul>
    <div class="ins-title">相关文档</div>
    <div class="ins-src">{ins_src}</div>
    <div class="ins-note">读法：先看「决策」最上面的「先看这一页（人话版）」——产品要做什么、硬约束红线、成立前提；再看六问，再进「权衡」看为什么不是别的选项，「旁路」看哪条路还在，「治理」看谁在运营、什么条件退出、到期谁复审。</div>
  </aside>
</div>
<script>
(function () {{
  var tabs = document.querySelectorAll('.tab');
  var panels = document.querySelectorAll('.tabpanel');
  var rails = document.querySelectorAll('.rail-item');
  var scroller = document.getElementById('board-scroll');
  function activate(name, updateHash) {{
    tabs.forEach(function (t) {{ t.classList.toggle('active', t.dataset.tab === name); }});
    panels.forEach(function (p) {{ p.classList.toggle('active', p.dataset.panel === name); }});
    rails.forEach(function (r) {{ r.classList.toggle('active', r.dataset.goto === name); }});
    if (scroller) {{ scroller.scrollTop = 0; }}
    if (updateHash) {{
      if (history.replaceState) {{ history.replaceState(null, '', '#' + name); }}
      else {{ location.hash = name; }}
    }}
  }}
  tabs.forEach(function (t) {{ t.addEventListener('click', function () {{ activate(t.dataset.tab, true); }}); }});
  rails.forEach(function (r) {{ r.addEventListener('click', function () {{ activate(r.dataset.goto, true); }}); }});
  var initial = (location.hash || '').replace('#', '');
  if (initial && document.getElementById('panel-' + initial)) {{ activate(initial, false); }}
}})();
</script>
</body>
</html>
""".format(
        title=html.escape(title),
        desc=html.escape((one or title)[:120]),
        css=css,
        cid=cid,
        home_href=home_href,
        all_cases=all_cases,
        src_url=src_url,
        tabs=tab_html,
        grade=html.escape(grade or "—"),
        claim=html.escape(claim),
        decision=html.escape(decision),
        modeled=modeled,
        total=total,
        deficit=deficit,
        rail_items=rail_items,
        rail_src=rail_src,
        head=head,
        panels="".join(panels),
        nav=nav,
        facts=facts_html,
        deficit_list=deficit_list,
        ins_src=ins_src,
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
  <span class="case-open">打开工作台</span>
</a>"""
            .format(
                cid=cid,
                g=html.escape(g),
                title=html.escape(meta.get("title") or cid),
                one=field_html(
                    (one[:120] + "…") if len(one) > 120 else one,
                    LinkBase("examples/" + cid, BLOB + "/"),
                ),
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
<meta name="description" content="每个示例案例的结论工作台（HTML 版）：决策、权衡、旁路、治理、证据。源文件为 decision.md。">
<style>{css}</style>
</head>
<body>
<header class="topbar">
  <div class="topbar-in">
    <a class="brand" href="index.html"><span class="mark">LSA</span><span>案例工作台</span></a>
    <span class="top-id">reports/ · 工作台索引</span>
    <div class="top-actions no-print">
      <a class="ghost-btn" href="{blob_root}">仓库 ↗</a>
      <button class="print-btn" type="button" onclick="window.print()">打印 / PDF</button>
    </div>
  </div>
</header>
<main class="wrap">
  <section class="index-hero">
    <div class="eyebrow"><span class="pulse"></span>Lean 安全架构 · 示例案例 · HTML 结论工作台</div>
    <h1>九个案例，六条阅读路径</h1>
    <p class="lead">共 {n} 个示例案例。每页是一张评审工作台：<b>决策</b> 看六问与结论条，<b>权衡</b> 看选项评分与敏感性，<b>旁路</b> 看攻击路径与反例入口，<b>治理</b> 看运营线、退出条件与复审，<b>证据</b> 看覆盖与未关闭缺口。内容直接来自 <code>decision.md</code> 与佐证文档，计数来自 <code>meta.json</code>。</p>
    <div class="chips">
      <span class="chip">等级 {grades}</span>
      <span class="chip">claim {claims}</span>
      <span class="chip">decision {decision_line}</span>
    </div>
  </section>

  <section class="stats">{stats}</section>

  <section>
    <div class="section-head">
      <div><span class="kicker">案例库</span><h2>九个案例，逐个打开工作台</h2></div>
      <div class="hint">从「决策」进入，按 权衡 → 旁路 → 治理 读；页面上的每个数字都能回到源文件核对。</div>
    </div>
    <div class="case-grid">{cards}</div>
  </section>

  <section class="notes">
    <div class="note-card"><h3>怎么读</h3><p>先进「决策」读六问，再看「权衡」为什么不是别的选项，「旁路」哪条路还在，「治理」谁运营、什么条件退出。</p><p>「原文」保留源文件的 §1–§6、附录与表格，编号不变，方便对照引用。</p></div>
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
    parser = argparse.ArgumentParser(description="Render case decision pages to HTML.")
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
            # 模板 CSS 是内联进每个页面的：改 CSS 后所有页面都会 stale，这是预期
            # 行为（而不是漏检）。重渲后请再跑 scripts/check_report_html.py，
            # 确认 .board/.board-scroll 的结构不变量还在。
            print("out of date: %s" % ", ".join(stale), file=sys.stderr)
            print("re-run without --check to regenerate, then run "
                  "`python3 scripts/check_report_html.py --legacy-gallery --self-test`",
                  file=sys.stderr)
            return 1
        print("up to date (%d files)" % len(rendered))
    return 0


if __name__ == "__main__":
    sys.exit(main())
