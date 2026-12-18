#!/usr/bin/env python3
"""Static regression checks for the decision report template and rendered pages.

`render_case_report.py --check` proves the HTML on disk matches the renderer.
This browser-free guard proves the rendered pages keep the report contract that
matters to a reader even when someone edits the renderer or stylesheet:

  * CSS: dark hero with a four-stat quick strip, a dark isolated verdict box,
    two-column plain-language option cards with a recommended-card highlight,
    clickable hero chips/stat cards with hover/focus/landing styles, warm paper
    cards, sticky TOC with active-link styling, horizontally scrollable tables,
    recommended-row highlight, dark code/ASCII windows, visible back-to-top,
    responsive rails at 980px / 760px / 640px and a print stylesheet that keeps
    the verdict/cards readable while removing chrome and unclipping tables.
  * Report structure: one self-contained stylesheet + script; reading progress,
    hero, paper layout, TOC, main and back-to-top are present in order. The
    `.first-look` must be the first content block inside `<main>`, with six
    blocks ordered conclusion → options → product → threat → constraints →
    premises. The shared `first_look_html_failures(..., require_leading=True)`
    gate proves none of the six human blocks is missing from the rendered DOM.
  * Data-driven hero: the hero recommendation text must equal the first-look
    verdict text verbatim (after whitespace normalisation), not a rewritten or
    hard-coded sentence. The four quick figures must carry the expected labels
    and be native buttons with a live `data-goto` target; the recommended-option
    figure equals the option row id and the option-count figure equals the row
    count. Hero chips are native buttons when they navigate to evidence; only
    genuinely read-only metadata (effective date) may be a plain span.
  * Conclusion: the first-look conclusion contains exactly one `.verdict-box`
    with a 「结论」 kicker and one verdict text, visually isolated from the
    options cards; its text is the source for the hero recommendation.
  * Option comparison: a `.opt-cards` list renders every option as a card
    (id badge, name, plain-language method) before the five-column table. Card
    ids equal the table row ids in order; each description equals the table's
    method cell. Exactly one `.is-rec` card carries a 「推荐」 badge, matching
    the data-driven `.is-recommended` table row. No option id such as O2 is
    hard-coded by this validator or the stylesheet.
  * Gallery: `reports/index.html` uses the same self-contained template and
    renders one card per public example with a live back-to-top script.
  * `--self-test` mutates the real template/rendered report in memory and proves
    the guards catch: missing sticky-grid/verdict/card/chip CSS or print CSS,
    missing first-look, reordered conclusion/options, a hard-coded hero
    conclusion, missing recommended row/card badge/highlight, plain-text chips
    masquerading as buttons, non-button links, non-interactive quick figures,
    dangling `data-goto`, missing cards, and a missing evidence script.

Usage:
    python3 scripts/check_report_html.py                  # reports (strict)
    python3 scripts/check_report_html.py --case-dir DIR   # DIR/html/index.html
    python3 scripts/check_report_html.py --self-test      # guard regression
    python3 scripts/check_report_html.py --report FILE    # explicit HTML file

Exit codes: 0 = pass, 1 = a check failed, 2 = usage/environment problem.
"""

from __future__ import annotations

import argparse
import re
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path

try:
    from first_look import first_look_html_failures
except ImportError:  # pragma: no cover - only when the checkout is incomplete
    def first_look_html_failures(text: str, require_leading: bool = False) -> list[str]:
        return ["first_look.py is missing from this checkout"]

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CSS = REPO_ROOT / "assets" / "templates" / "report" / "case-report.css"
RECENT_REPORTS = 80  # generous bound; there are far fewer reports today

VOID_TAGS = {
    "area", "base", "br", "col", "embed", "hr", "img", "input",
    "link", "meta", "param", "source", "track", "wbr",
}

# --------------------------------------------------------------------------- #
# CSS contract
# --------------------------------------------------------------------------- #
#: (selector, [(property, required snippet, why it matters)]). Values are
#: normalised (whitespace collapsed, lowercased) before matching.
CSS_REQUIREMENTS: list[tuple[str, list[tuple[str, str, str]]]] = [
    (
        ".read-progress",
        [
            ("position", "fixed", "reading progress stays pinned above the page"),
            ("height", "3px", "progress bar is a slim top hairline"),
            ("z-index", "1200", "progress stays above the dark hero"),
        ],
    ),
    (
        ".read-progress-bar",
        [
            ("height", "100%", "bar fills the progress track"),
            ("background", "linear-gradient", "teal→amber progress fill is visible"),
            ("width", "0", "bar starts empty and is updated by scroll JS"),
        ],
    ),
    (
        ".hero",
        [
            ("position", "relative", "decorative layers anchor to hero"),
            ("overflow", "hidden", "glow/pattern never create horizontal overflow"),
            ("background", "linear-gradient", "hero is the dark gradient band"),
        ],
    ),
    (
        ".hero-verdict",
        [
            ("font-size", "clamp", "recommendation scales fluidly"),
            ("overflow-wrap", "anywhere", "long technical tokens never overflow"),
        ],
    ),
    (
        ".hero-stats",
        [
            ("display", "grid", "quick figures form a data-driven strip"),
            ("grid-template-columns", "repeat(4, minmax(0, 1fr))", "four summary figures on desktop"),
        ],
    ),
    (
        ".paper-inner",
        [
            ("display", "grid", "TOC + paper body share a layout grid"),
            ("grid-template-columns", "242px minmax(0, 1fr)", "sticky sidebar beside a shrinkable main column"),
            ("align-items", "start", "TOC stays sticky while main scrolls"),
        ],
    ),
    (
        ".toc",
        [
            ("position", "sticky", "table of contents stays in view while reading"),
            ("top", "20px", "sticky offset leaves breathing room"),
            ("max-height", "calc", "long TOC scrolls inside viewport"),
            ("overflow-y", "auto", "long TOC does not trap lower links"),
        ],
    ),
    (
        ".toc-link.is-active",
        [
            ("border-left-color", "var(--teal-strong)", "active TOC link is visibly marked"),
            ("background", "linear-gradient", "active TOC link has highlighted fill"),
        ],
    ),
    (
        ".main",
        [
            ("min-width", "0", "grid/flex child may shrink below wide table content"),
        ],
    ),
    (
        ".first-look",
        [
            ("position", "relative", "conclusion-first block has its own accent rail"),
            ("overflow", "hidden", "top accent follows rounded corners"),
            ("background", "var(--card)", "first block is a warm paper card"),
        ],
    ),
    (
        ".look-conclusion",
        [
            ("background", "linear-gradient", "recommendation is a distinct light callout"),
            ("border", "1px solid #c4e6da", "callout has a soft teal boundary"),
        ],
    ),
    (
        ".verdict-box",
        [
            ("display", "flex", "verdict box separates its kicker from the conclusion text"),
            ("border-radius", "13px", "verdict is a distinct rounded dark block"),
            ("background", "linear-gradient(135deg, #0a2230 0%, #0d3440 100%)", "verdict sits on a dark isolated surface"),
            ("color", "#f0fafc", "verdict uses light text on the dark block"),
            ("box-shadow", "0 10px 24px", "verdict block is visually elevated above the light paper"),
        ],
    ),
    (
        ".verdict-kicker",
        [
            ("display", "inline-flex", "「结论」 label is a visible pill"),
            ("background", "rgba(27, 184, 165, 0.18)", "kicker is highlighted inside the dark block"),
            ("color", "#89f0e2", "kicker text is readable on dark"),
            ("border-radius", "999px", "kicker reads as a label badge"),
            ("font-weight", "700", "kicker is visually prominent"),
        ],
    ),
    (
        ".verdict-text",
        [
            ("flex", "1", "verdict text takes the remaining width beside the kicker"),
            ("min-width", "0", "long conclusion tokens never widen the block"),
            ("color", "#eef9fb", "verdict text is light on dark"),
            ("overflow-wrap", "anywhere", "long technical tokens wrap inside the verdict"),
        ],
    ),
    (
        ".verdict-text strong",
        [
            ("color", "#ffffff", "emphasis stays legible on the dark verdict block"),
        ],
    ),
    (
        ".verdict-text code",
        [
            ("color", "#d9fffa", "inline code inside the verdict uses a light teal"),
            ("background", "rgba(255, 255, 255, 0.09)", "inline code gets a subtle dark-surface chip"),
        ],
    ),
    (
        ".chip-link",
        [
            ("appearance", "none", "interactive chips are styled native controls"),
            ("cursor", "pointer", "clickable chips advertise interactivity"),
            ("transition", "transform 0.15s ease", "interactive chips animate hover/focus feedback"),
        ],
    ),
    (
        ".chip-link::after",
        [
            ("content", '"↗"', "interactive chips show a navigation affordance"),
        ],
    ),
    (
        ".chip-link:hover",
        [
            ("border-color", "rgba(126, 233, 220, 0.58)", "hover makes the interactive chip visible"),
            ("transform", "translatey(-1px)", "hover lifts the chip"),
            ("color", "#ffffff", "hover text stays bright"),
        ],
    ),
    (
        ".chip-link:focus-visible",
        [
            ("outline", "3px solid rgba(126, 233, 220, 0.78)", "keyboard focus ring is clearly visible on dark hero"),
            ("outline-offset", "3px", "focus ring does not overlap chip text"),
        ],
    ),
    (
        ".hero-chip.chip-static",
        [
            ("border-color", "transparent", "read-only metadata is not styled as a button"),
            ("background", "transparent", "read-only metadata has no clickable chip fill"),
            ("cursor", "default", "read-only metadata keeps the default cursor"),
        ],
    ),
    (
        ".hero-stat-link",
        [
            ("position", "relative", "quick-figure buttons anchor their arrow"),
            ("display", "block", "quick-figure buttons fill the stat card"),
            ("width", "100%", "the whole stat card is clickable"),
            ("text-align", "left", "button styling preserves stat alignment"),
        ],
    ),
    (
        ".hero-stat-link::after",
        [
            ("position", "absolute", "stat arrow sits in the corner"),
            ("top", "12px", "stat arrow clears the top edge"),
            ("right", "13px", "stat arrow clears the right edge"),
        ],
    ),
    (
        ".chip-landed",
        [
            ("outline", "3px solid rgba(27, 184, 165, 0.58)", "landing evidence is visibly outlined"),
            ("outline-offset", "4px", "landing outline leaves the target readable"),
            ("animation", "chip-landed 1.8s", "landing highlight fades after navigation"),
        ],
    ),
    (
        ".opt-cards",
        [
            ("display", "grid", "plain-language option cards form a grid"),
            ("grid-template-columns", "repeat(2, minmax(0, 1fr))", "desktop shows option cards in two columns"),
            ("gap", "12px", "option cards have breathing room"),
        ],
    ),
    (
        ".opt-card",
        [
            ("border", "1px solid #e2dccf", "each option is an outlined card"),
            ("border-radius", "14px", "option cards are rounded paper cards"),
            ("background", "linear-gradient(160deg, #fffefb 0%, #faf7f0 100%)", "option cards sit on a light paper surface"),
            ("box-shadow", "0 5px 14px", "option cards are visually raised"),
        ],
    ),
    (
        ".opt-card.is-rec",
        [
            ("border-color", "#1eaa95", "recommended option card gets a teal border"),
            ("background", "linear-gradient(155deg, #edfbf6 0%, #e3f6ee 100%)", "recommended option card gets a highlighted fill"),
            ("box-shadow", "inset 0 0 0 1px", "recommended option card has a second inset emphasis"),
        ],
    ),
    (
        ".opt-card.is-rec::before",
        [
            ("content", '""', "recommended card carries a leading accent bar"),
            ("background", "linear-gradient(180deg, #2cc6b3, #0e8d7e)", "recommended card accent is teal"),
        ],
    ),
    (
        ".opt-id",
        [
            ("background", "#102b39", "option id badge is dark and prominent"),
            ("color", "#f1fbfd", "option id badge text is readable"),
            ("font-family", "var(--mono)", "option ids use monospace"),
            ("border-radius", "8px", "option id badge is rounded"),
        ],
    ),
    (
        ".opt-card.is-rec .opt-id",
        [
            ("background", "#0b7e6e", "recommended option id badge turns teal"),
        ],
    ),
    (
        ".opt-name",
        [
            ("color", "#162e3b", "option name has strong contrast"),
            ("font-weight", "700", "option name is prominent"),
        ],
    ),
    (
        ".opt-badge",
        [
            ("background", "#0d8a70", "推荐 badge is a filled teal pill"),
            ("color", "#ffffff", "推荐 badge text is white"),
            ("border-radius", "999px", "推荐 badge is pill shaped"),
            ("font-weight", "700", "推荐 badge is prominent"),
        ],
    ),
    (
        ".look-content p.opt-desc",
        [
            ("margin", "0", "option description sits flush inside its card"),
            ("color", "#405460", "option description is readable on light card"),
            ("font-size", "13.5px", "option description is comfortable card copy"),
            ("line-height", "1.8", "option description has generous leading"),
        ],
    ),
    (
        ".opt-card.is-rec .opt-desc",
        [
            ("color", "#19433b", "recommended card description uses deep teal ink"),
        ],
    ),
    (
        ".look-title",
        [
            ("display", "flex", "section label has a designed accent bar"),
        ],
    ),
    (
        ".tbl-wrap",
        [
            ("max-width", "100%", "table wrapper never widens its parent"),
            ("overflow-x", "auto", "wide tables scroll horizontally instead of squeezing"),
        ],
    ),
    (
        ".tbl",
        [
            ("min-width", "540px", "dense tables keep readable columns"),
            ("border-collapse", "separate", "rounded table card renders consistently"),
        ],
    ),
    (
        ".options-table",
        [
            ("min-width", "800px", "five-column option comparison cannot crush into unreadable cells"),
        ],
    ),
    (
        ".options-table tbody tr.is-recommended td",
        [
            ("background", "linear-gradient", "recommended row is highlighted from parsed decision data"),
            ("border-bottom-color", "#c5e6d8", "highlight remains visually coherent"),
        ],
    ),
    (
        ".options-table tbody tr.is-recommended td:first-child",
        [
            ("box-shadow", "inset 4px 0 0", "recommended row has a strong leading accent"),
        ],
    ),
    (
        ".codefig",
        [
            ("border-radius", "13px", "ASCII/code windows are rounded cards"),
            ("background", "var(--code-bg)", "diagrams render on a dark window"),
            ("box-shadow", "0 12px", "dark window reads as a distinct surface"),
        ],
    ),
    (
        ".codefig pre",
        [
            ("overflow", "auto", "long diagram lines scroll instead of overflowing page"),
            ("white-space", "pre", "ASCII diagram alignment is preserved"),
        ],
    ),
    (
        ".to-top",
        [
            ("position", "fixed", "back-to-top stays available at any scroll depth"),
            ("opacity", "0", "hidden until the reader scrolls"),
            ("visibility", "hidden", "hidden from keyboard until visible"),
        ],
    ),
    (
        ".to-top.is-visible",
        [
            ("opacity", "1", "scroll JS reveals back-to-top"),
            ("visibility", "visible", "visible back-to-top is focusable"),
        ],
    ),
    (
        ".report-section",
        [
            ("background", "var(--card)", "each decision section is a paper card"),
            ("scroll-margin-top", "24px", "anchor jumps leave space above the heading"),
        ],
    ),
    (
        ".skip-link:focus",
        [
            ("transform", "none", "keyboard skip link appears when focused"),
        ],
    ),
    (
        ".case-grid",
        [
            ("display", "grid", "report gallery lays out cards responsively"),
            ("grid-template-columns", "repeat(auto-fill, minmax(300px, 1fr))", "cards wrap without horizontal overflow"),
        ],
    ),
    (
        ".case-card",
        [
            ("background", "var(--card)", "gallery cards use the same paper palette"),
            ("text-decoration", "none", "whole-card link has no underline"),
        ],
    ),
]

MEDIA_REQUIREMENTS: list[tuple[str, list[tuple[str, str]]]] = [
    (
        "@media (max-width: 980px)",
        [
            (".toc", "tablet breakpoint is present"),
            ("position: sticky", "TOC stays sticky on tablet/phone"),
            ("overflow-x: auto", "TOC becomes a horizontally scrollable rail"),
            ("display: none", "desktop-only TOC heading/hint is hidden"),
        ],
    ),
    (
        "@media (max-width: 640px)",
        [
            (".case-grid", "phone breakpoint styles the gallery"),
            ("grid-template-columns: 1fr", "gallery becomes a single column on phone"),
            (".print-btn", "phone header keeps a compact print control"),
        ],
    ),
    (
        "@media (max-width: 760px)",
        [
            (".opt-cards", "small-tablet breakpoint styles the option cards"),
            ("grid-template-columns: 1fr", "option cards stack into a single column on narrow screens"),
            (".verdict-box", "small-tablet breakpoint styles the verdict block"),
            ("flex-direction: column", "verdict label stacks above its text on narrow screens"),
        ],
    ),
    (
        "@media print",
        [
            (".read-progress, .toc, .to-top", "print hides progress, TOC and back-to-top"),
            ("display: none !important", "navigation chrome is removed from print"),
            ("width: 100% !important; min-width: 0 !important", "print tables expand to paper width"),
            ("table-layout: fixed !important", "print tables keep bounded columns"),
            ("white-space: pre-wrap !important", "print code/diagrams wrap instead of clipping"),
            (".verdict-box", "print keeps the dark verdict block"),
            ("print-color-adjust: exact", "print preserves the dark verdict background and light text"),
            (".opt-cards", "print keeps the option cards grid"),
            (".opt-card.is-rec", "print highlights the recommended option card"),
            (".chip-link::after", "print hides interactive arrow affordances"),
        ],
    ),
    (
        "@media (prefers-reduced-motion: reduce)",
        [
            ("scroll-behavior: auto", "reduced-motion readers do not get forced smooth scrolling"),
        ],
    ),
]

LEGACY_SELECTOR_RE = re.compile(r"\.(?:caseview|board|shell)\b")


def _norm(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip().lower()


def _strip_css_comments(text: str) -> str:
    return re.sub(r"/\*.*?\*/", "", text, flags=re.S)


def parse_css_rules(text: str) -> list[tuple[str, str]]:
    """Return top-level flat [(selector, declarations)] (at-rules consumed whole)."""
    text = _strip_css_comments(text)
    rules: list[tuple[str, str]] = []
    index = 0
    while True:
        open_brace = text.find("{", index)
        if open_brace == -1:
            break
        selector = re.sub(r"\s+", " ", text[index:open_brace].strip())
        depth = 1
        cursor = open_brace + 1
        while cursor < len(text) and depth:
            if text[cursor] == "{":
                depth += 1
            elif text[cursor] == "}":
                depth -= 1
            cursor += 1
        rules.append((selector, text[open_brace + 1:cursor - 1]))
        index = cursor
    return rules


def declarations(body: str) -> dict[str, str]:
    """Split a declaration block into {property: normalised value}."""
    props: dict[str, str] = {}
    for chunk in body.split(";"):
        if ":" not in chunk:
            continue
        prop, value = chunk.split(":", 1)
        prop = prop.strip().lower()
        value = _norm(value)
        if prop:
            props[prop] = value
    return props


def rules_for(rules: list[tuple[str, str]], selector: str) -> str:
    return " ".join(body for sel, body in rules if sel == selector)


def _at_rule_body(text: str, header: str) -> str | None:
    clean = _strip_css_comments(text)
    wanted = _norm(header)
    cursor = 0
    while True:
        found = clean.find("@", cursor)
        if found == -1:
            return None
        brace = clean.find("{", found)
        if brace == -1:
            return None
        if _norm(clean[found:brace]) == wanted:
            depth = 1
            pos = brace + 1
            while pos < len(clean) and depth:
                if clean[pos] == "{":
                    depth += 1
                elif clean[pos] == "}":
                    depth -= 1
                pos += 1
            return clean[brace + 1:pos - 1] if depth == 0 else None
        cursor = brace + 1


def check_css(path: Path) -> list[str]:
    problems: list[str] = []
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"cannot read {path}: {exc}"]
    if "@page" not in _strip_css_comments(text):
        problems.append(f"CSS: `@page` rule is missing from {path.name}")
    if "@keyframes chip-landed" not in _strip_css_comments(text):
        problems.append(f"CSS: `@keyframes chip-landed` rule is missing from {path.name}")
    legacy = LEGACY_SELECTOR_RE.search(_strip_css_comments(text))
    if legacy:
        problems.append(f"CSS: old workbench selector `{legacy.group(0)}` must not return")
    rules = parse_css_rules(text)
    if not rules:
        return problems + [f"{path}: no CSS rules parsed"]
    for selector, requirements in CSS_REQUIREMENTS:
        body = rules_for(rules, selector)
        if not body:
            problems.append(f"CSS: rule `{selector}` is missing from {path.name}")
            continue
        props = declarations(body)
        for prop, needle, label in requirements:
            actual = props.get(prop, "")
            if needle not in actual:
                problems.append(
                    f"CSS: `{selector} {{ {prop}: ... }}` must contain `{needle}` "
                    f"({label}); found `{actual or '<unset>'}`"
                )
    for header, needles in MEDIA_REQUIREMENTS:
        body = _at_rule_body(text, header)
        if body is None:
            problems.append(f"CSS: `{header}` rule is missing from {path.name}")
            continue
        flat = _norm(body)
        for needle, label in needles:
            if _norm(needle) not in flat:
                problems.append(
                    f"CSS: `{header}` must contain `{needle}` ({label})"
                )
    return problems


# --------------------------------------------------------------------------- #
# HTML parser (no external dependencies)
# --------------------------------------------------------------------------- #
class ReportParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.open: list[dict[str, object]] = []
        self.elements: list[dict[str, object]] = []
        self.style_text: list[str] = []
        self.script_text: list[str] = []
        self._text_chunks: dict[int, list[str]] = {}
        self._in_style = False
        self._in_script = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attrs_dict = {key: (value or "") for key, value in attrs}
        record: dict[str, object] = {
            "tag": tag,
            "attrs": attrs_dict,
            "class": attrs_dict.get("class", "").split(),
            "parent": self.open[-1] if self.open else None,
            "order": len(self.elements),
        }
        self.elements.append(record)
        self._text_chunks[record["order"]] = []  # type: ignore[index]
        if tag == "style":
            self._in_style = True
        if tag == "script":
            self._in_script = True
        if tag not in VOID_TAGS:
            self.open.append(record)

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.handle_starttag(tag, attrs)
        if tag not in VOID_TAGS:
            self.handle_endtag(tag)

    def handle_endtag(self, tag: str) -> None:
        if tag == "style":
            self._in_style = False
        if tag == "script":
            self._in_script = False
        for index in range(len(self.open) - 1, -1, -1):
            if self.open[index]["tag"] == tag:
                del self.open[index:]
                break

    def handle_data(self, data: str) -> None:
        if self._in_style:
            self.style_text.append(data)
            return
        if self._in_script:
            self.script_text.append(data)
            return
        for element in self.open:
            self._text_chunks[element["order"]].append(data)  # type: ignore[index]

    def text_of(self, element: dict[str, object]) -> str:
        return "".join(self._text_chunks.get(element["order"], []))  # type: ignore[arg-type]

    def find(self, cls: str) -> list[dict[str, object]]:
        return [el for el in self.elements if cls in el["class"]]

    def tag(self, name: str) -> list[dict[str, object]]:
        return [el for el in self.elements if el["tag"] == name]

    def descends(self, element: dict[str, object], ancestor: dict[str, object]) -> bool:
        parent = element["parent"]
        while parent is not None:
            if parent is ancestor:
                return True
            parent = parent["parent"]  # type: ignore[index]
        return False

    def inside_any(self, element: dict[str, object], cls: str) -> bool:
        return any(self.descends(element, ancestor) for ancestor in self.find(cls))

    def nearest(self, element: dict[str, object], cls: str) -> dict[str, object] | None:
        parent = element["parent"]
        while parent is not None:
            if cls in parent["class"]:  # type: ignore[operator]
                return parent  # type: ignore[return-value]
            parent = parent["parent"]  # type: ignore[index]
        return None


def _parse(raw: str) -> ReportParser:
    parser = ReportParser()
    parser.feed(raw)
    parser.close()
    return parser


def _plain(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def _one(parser: ReportParser, name: str, label: str, problems: list[str], required: bool = True) -> dict[str, object] | None:
    elements = parser.find(name)
    if len(elements) != 1:
        if required or elements:
            problems.append(f"{label}: expected exactly one `.{name}`, found {len(elements)}")
        return None
    return elements[0]


def _common_document_checks(parser: ReportParser, raw: str, css_path: Path, label: str,
                            body_class: str, problems: list[str]) -> None:
    bodies = parser.tag("body")
    if len(bodies) != 1 or body_class not in bodies[0]["class"]:
        problems.append(f"{label}: expected one <body> with class `{body_class}`")
    styles = parser.tag("style")
    inline = "".join(parser.style_text).strip()
    if len(styles) != 1 or not inline:
        problems.append(f"{label}: expected exactly one non-empty inline <style>; report must be self-contained")
    else:
        try:
            css_text = css_path.read_text(encoding="utf-8").strip()
        except OSError as exc:
            problems.append(f"{label}: cannot read template CSS {css_path}: {exc}")
        else:
            if inline != css_text:
                problems.append(
                    f"{label}: inline <style> is stale vs {css_path.name} "
                    f"(inline {len(inline)} chars, template {len(css_text)} chars)"
                )
    for el in parser.elements:
        attrs = el["attrs"]  # type: ignore[assignment]
        if el["tag"] == "link" and "stylesheet" in str(attrs.get("rel", "")).lower():
            problems.append(f"{label}: external stylesheet <link> is not allowed")
        if el["tag"] == "script" and attrs.get("src"):
            problems.append(f"{label}: external <script src> is not allowed")
    if re.search(r"<link\b[^>]*\bhref=[\"']https?://", raw, re.I):
        problems.append(f"{label}: report must not load remote stylesheet/preload resources")


SCRIPT_REQUIREMENTS = [
    ("read-progress-bar", "scroll JS updates the top reading progress bar"),
    ("requestAnimationFrame", "scroll updates are batched through requestAnimationFrame"),
    ("is-active", "scrollspy toggles the active TOC link"),
    ("aria-current", "active TOC link is exposed to assistive tech"),
    ("is-visible", "scroll JS reveals back-to-top"),
    ("[data-print]", "print button is wired to the print flow"),
    ("window.print()", "print button opens the browser print/export dialog"),
    ("beforeprint", "print handler expands collapsed evidence"),
    ("afterprint", "print handler restores collapsed evidence afterwards"),
    ("details.doc-fold", "collapsed supporting documents are handled for print"),
    ("[data-goto]", "interactive hero chips and stat cards are wired to evidence navigation"),
    ("[data-option-id]", "evidence navigation resolves a recommendation to its option card/row"),
    ("data-find", "evidence navigation can land on a named claim such as 未覆盖"),
    ("chip-landed", "the landing evidence is highlighted after navigation"),
    ("scrollIntoView", "evidence navigation scrolls to the real target"),
    ("prefers-reduced-motion", "evidence navigation respects reduced-motion readers"),
]


def check_html(path: Path, css_path: Path, label: str) -> list[str]:
    problems: list[str] = []
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"cannot read {path}: {exc}"]
    parser = _parse(raw)
    _common_document_checks(parser, raw, css_path, label, "report-page", problems)

    # ---- required landmarks and their relationships/order ------------------
    names = [
        "read-progress", "read-progress-bar", "skip-link", "hero", "hero-top",
        "brand", "hero-title", "hero-verdict", "verdict-label", "hero-stats",
        "print-btn", "paper", "paper-inner", "toc", "toc-nav", "main",
        "first-look", "look-heading", "to-top", "report-footer",
    ]
    found = {name: _one(parser, name, label, problems) for name in names}
    for required in ("read-progress", "read-progress-bar", "hero", "hero-title", "hero-verdict",
                     "verdict-label", "hero-stats", "print-btn", "paper", "paper-inner", "toc",
                     "toc-nav", "main", "first-look", "look-heading", "to-top"):
        if found[required] is None:
            continue
    progress, bar = found["read-progress"], found["read-progress-bar"]
    hero, hero_title = found["hero"], found["hero-title"]
    verdict, verdict_label = found["hero-verdict"], found["verdict-label"]
    stats, print_btn = found["hero-stats"], found["print-btn"]
    paper, toc, main = found["paper"], found["toc"], found["main"]
    first_look, to_top = found["first-look"], found["to-top"]
    id_elements: dict[str, dict[str, object]] = {}
    for element in parser.elements:
        identifier = str(element["attrs"].get("id", ""))  # type: ignore[union-attr]
        if not identifier:
            continue
        if identifier in id_elements:
            problems.append(f"{label}: duplicate element id `{identifier}` breaks evidence navigation")
        else:
            id_elements[identifier] = element

    def evidence_target(control: dict[str, object], purpose: str) -> dict[str, object] | None:
        target_id = str(control["attrs"].get("data-goto", "")).strip()  # type: ignore[union-attr]
        if not target_id:
            problems.append(f"{label}: {purpose} needs a non-empty data-goto evidence target")
            return None
        target = id_elements.get(target_id)
        if target is None:
            problems.append(f"{label}: {purpose} data-goto=`{target_id}` has no target element in the report")
            return None
        if main is not None and not parser.descends(target, main):
            problems.append(f"{label}: {purpose} data-goto=`{target_id}` must point inside <main> evidence, not chrome")
            return None
        return target

    def check_find_target(control: dict[str, object], target: dict[str, object] | None, purpose: str) -> None:
        if target is None:
            return
        find = str(control["attrs"].get("data-find", "")).strip()  # type: ignore[union-attr]
        if not find:
            return
        exact = any(
            parser.descends(element, target)
            and str(element["attrs"].get("data-option-id", "")) == find  # type: ignore[union-attr]
            for element in parser.elements
        )
        if not exact and find not in _plain(parser.text_of(target)):
            problems.append(
                f"{label}: {purpose} data-find=`{find}` has no matching option or evidence text inside its target"
            )

    if progress and bar and not parser.descends(bar, progress):
        problems.append(f"{label}: `.read-progress-bar` must be inside `.read-progress`")
    if verdict and hero and not parser.descends(verdict, hero):
        problems.append(f"{label}: `.hero-verdict` must be inside `.hero`")
    if verdict_label and hero and not parser.descends(verdict_label, hero):
        problems.append(f"{label}: `.verdict-label` must be inside `.hero`")
    if stats and hero and not parser.descends(stats, hero):
        problems.append(f"{label}: `.hero-stats` must be inside `.hero`")
    if print_btn and hero and not parser.descends(print_btn, hero):
        problems.append(f"{label}: `.print-btn` must be inside `.hero`")
    if toc and paper and not parser.descends(toc, paper):
        problems.append(f"{label}: `.toc` must sit in the `.paper` reading layout beside `.main`")
    if main and paper and not parser.descends(main, paper):
        problems.append(f"{label}: `.main` must sit inside `.paper`")
    if first_look and main and not parser.descends(first_look, main):
        problems.append(f"{label}: `.first-look` must be inside `.main`")
    chain = [progress, hero, paper, toc, main, to_top]
    if all(item is not None for item in chain):
        orders = [int(item["order"]) for item in chain]  # type: ignore[index,arg-type]
        if orders != sorted(orders) or len(set(orders)) != len(orders):
            problems.append(f"{label}: reading order must be progress → hero → paper/TOC → main → back-to-top; got {orders}")
    if first_look and main:
        if first_look["parent"] is not main:
            problems.append(f"{label}: `.first-look` must be a direct child of `.main`")
        main_children = [el for el in parser.elements if el["parent"] is main]
        if not main_children or main_children[0] is not first_look:
            problems.append(f"{label}: `.first-look` must be the very first content block of `<main>`, before all report sections")
    if print_btn and "data-print" not in print_btn["attrs"]:  # type: ignore[operator]
        problems.append(f"{label}: print control must carry data-print for the print script")
    if hero_title is not None and not _plain(parser.text_of(hero_title)):
        problems.append(f"{label}: hero title is empty")
    if verdict is not None and not _plain(parser.text_of(verdict)):
        problems.append(f"{label}: hero recommendation is empty")

    # ---- hero chips: interactive evidence vs read-only metadata ------------
    all_chips = parser.find("hero-chip")
    hero_chips = [el for el in all_chips if hero is not None and parser.descends(el, hero)]
    for chip in all_chips:
        if hero is not None and not parser.descends(chip, hero):
            problems.append(f"{label}: `.hero-chip` must live inside the hero")
    interactive_chips: list[dict[str, object]] = []
    for index, chip in enumerate(hero_chips):
        classes = chip["class"]
        attrs = chip["attrs"]  # type: ignore[assignment]
        tag = str(chip["tag"])
        text = _plain(parser.text_of(chip))
        if "chip-static" in classes:  # type: ignore[operator]
            forbidden = [
                name for name in ("chip-link", "data-goto", "data-find", "role", "tabindex", "href", "onclick")
                if name in classes or name in attrs  # type: ignore[operator]
            ]
            if tag != "span" or forbidden:
                problems.append(
                    f"{label}: `.hero-chip.chip-static` is read-only metadata and must be a plain span "
                    f"without chip-link/data-goto/role/tabindex/href/onclick; found <{tag}> carrying {forbidden}"
                )
            if not text.startswith("有效至"):
                problems.append(
                    f"{label}: read-only `.hero-chip.chip-static` must only hold metadata such as 有效至; got `{text}`"
                )
            continue
        if tag not in ("button", "a") or "chip-link" not in classes:  # type: ignore[operator]
            problems.append(
                f"{label}: hero-chip[{index}] must be a native button/link `.hero-chip.chip-link` with evidence "
                f"navigation, or a plain span `.hero-chip.chip-static` for read-only metadata; found <{tag}>"
            )
            continue
        interactive_chips.append(chip)
        if tag == "button":
            if attrs.get("type") != "button":
                problems.append(f"{label}: interactive hero-chip `{text}` button needs type=button")
            target = evidence_target(chip, f"hero-chip `{text}`")
            check_find_target(chip, target, f"hero-chip `{text}`")
        else:
            href = str(attrs.get("href", ""))
            target = id_elements.get(href[1:]) if href.startswith("#") and len(href) > 1 else None
            if target is None or (main is not None and not parser.descends(target, main)):
                problems.append(f"{label}: interactive hero-chip link `{text}` needs href=#id pointing into <main> evidence")
            if "data-goto" in attrs:
                check_find_target(chip, evidence_target(chip, f"hero-chip `{text}`"), f"hero-chip `{text}`")
    if not interactive_chips:
        problems.append(f"{label}: hero needs at least one interactive evidence chip")
    for control in parser.find("chip-link"):
        tag = str(control["tag"])
        if tag not in ("button", "a"):
            problems.append(
                f"{label}: `.chip-link` must be a native button or link so the interaction is real; found <{tag}>"
            )
        elif tag == "button" and control["attrs"].get("type") != "button":  # type: ignore[union-attr]
            problems.append(f"{label}: every button.chip-link needs type=button")
    for control in parser.elements:
        attrs = control["attrs"]  # type: ignore[assignment]
        if "data-goto" in attrs:
            if control["tag"] not in ("button", "a"):
                problems.append(
                    f"{label}: `data-goto` must sit on a native button or link, found <{control['tag']}>"
                )
            else:
                target = evidence_target(control, f"<{control['tag']} data-goto>")
                check_find_target(control, target, f"<{control['tag']} data-goto>")

    # ---- first-look: six human blocks, recommendation and comparison first -
    blocks = [el for el in parser.elements if "look-block" in el["class"]]  # type: ignore[operator]
    expected_roles = ["conclusion", "options", "product", "threat", "constraints", "premises"]
    roles = [str(el["attrs"].get("data-look", "")) for el in blocks]  # type: ignore[index,union-attr]
    if roles != expected_roles:
        problems.append(
            f"{label}: first-look blocks must be ordered {' → '.join(expected_roles)}; "
            f"found {' → '.join(roles) or 'none'}"
        )
    if first_look is not None:
        direct = [el for el in blocks if el["parent"] is first_look]
        if len(direct) != len(blocks):
            problems.append(f"{label}: every `.look-block` must be a direct child of `.first-look`")
        first_children = [el for el in parser.elements if el["parent"] is first_look]
        heading = found["look-heading"]
        if heading is not None and (not first_children or first_children[0] is not heading):
            problems.append(f"{label}: `.look-heading` must lead the first-look card")
        for index, role in enumerate(expected_roles):
            matches = [el for el in blocks if el["attrs"].get("data-look") == role]  # type: ignore[union-attr]
            if len(matches) != 1:
                problems.append(f"{label}: first-look must contain exactly one `{role}` block, found {len(matches)}")
                continue
            block = matches[0]
            if f"look-{role}" not in block["class"]:  # type: ignore[operator]
                problems.append(f"{label}: `{role}` block must carry class `look-{role}`")
            titles = [el for el in parser.find("look-title") if parser.descends(el, block)]
            contents = [el for el in parser.find("look-content") if parser.descends(el, block)]
            if len(titles) != 1 or not _plain(parser.text_of(titles[0])) if titles else True:
                problems.append(f"{label}: `{role}` block needs exactly one non-empty `.look-title`")
            if len(contents) != 1 or not _plain(parser.text_of(contents[0])) if contents else True:
                problems.append(f"{label}: `{role}` block needs exactly one non-empty `.look-content`")
            if role == "conclusion":
                all_boxes = parser.find("verdict-box")
                boxes = [el for el in all_boxes if parser.descends(el, block)]
                if len(all_boxes) != 1 or len(boxes) != 1:
                    problems.append(
                        f"{label}: first-look conclusion must contain exactly one `.verdict-box` "
                        f"(found {len(all_boxes)} in report, {len(boxes)} in conclusion)"
                    )
                else:
                    box = boxes[0]
                    if len(contents) == 1 and box["parent"] is not contents[0]:
                        problems.append(
                            f"{label}: `.verdict-box` must be the only direct child of the conclusion `.look-content`"
                        )
                    elif len(contents) == 1 and _plain(parser.text_of(contents[0])) != _plain(parser.text_of(box)):
                        problems.append(
                            f"{label}: `.verdict-box` must be the only content of the conclusion `.look-content`, "
                            "without extra prose mixed outside the isolated verdict block"
                        )
                    kickers = [el for el in parser.find("verdict-kicker") if parser.descends(el, box)]
                    verdict_texts = [el for el in parser.find("verdict-text") if parser.descends(el, box)]
                    direct_children = [el for el in parser.elements if el["parent"] is box]
                    kicker_ok = (
                        len(kickers) == 1
                        and kickers[0]["tag"] == "span"
                        and _plain(parser.text_of(kickers[0])) == "结论"
                    )
                    if not kicker_ok:
                        problems.append(
                            f"{label}: `.verdict-box` needs exactly one `<span class=\"verdict-kicker\">结论</span>`"
                        )
                    verdict_text_ok = (
                        len(verdict_texts) == 1
                        and verdict_texts[0]["tag"] == "div"
                        and bool(_plain(parser.text_of(verdict_texts[0])))
                    )
                    if not verdict_text_ok:
                        problems.append(
                            f"{label}: `.verdict-box` needs exactly one non-empty `<div class=\"verdict-text\">`"
                        )
                    if kicker_ok and verdict_text_ok and (
                        len(direct_children) != 2
                        or direct_children[0] is not kickers[0]
                        or direct_children[1] is not verdict_texts[0]
                    ):
                        problems.append(
                            f"{label}: `.verdict-box` must contain only the verdict-kicker followed by the "
                            "verdict-text so the conclusion reads as one isolated block"
                        )
                    if verdict_text_ok and verdict is not None:
                        expected_text = _plain(parser.text_of(verdict_texts[0]))
                        actual_text = _plain(parser.text_of(verdict))
                        if expected_text != actual_text:
                            problems.append(
                                f"{label}: `.hero-verdict` differs from the first-look verdict text; "
                                "hero conclusion must be extracted from decision data, not hard-coded"
                            )

    # ---- quick figures must agree with parsed options ----------------------
    stat_nodes = [el for el in parser.find("hero-stat") if stats is None or el["parent"] is stats or parser.descends(el, stats)]
    stats_rows: list[tuple[str, str, str]] = []
    if stats is not None and len(stat_nodes) != 4:
        problems.append(f"{label}: `.hero-stats` must contain four `.hero-stat` quick figures, found {len(stat_nodes)}")
    for index, node in enumerate(stat_nodes):
        node_tag = str(node["tag"])
        node_attrs = node["attrs"]  # type: ignore[assignment]
        node_classes = node["class"]  # type: ignore[assignment]
        if node_tag == "button":
            if node_attrs.get("type") != "button" or "chip-link" not in node_classes or "hero-stat-link" not in node_classes:  # type: ignore[operator]
                problems.append(
                    f"{label}: hero-stat[{index}] must be a native button.hero-stat-link.chip-link with type=button"
                )
            target = evidence_target(node, f"hero-stat[{index}]")
            check_find_target(node, target, f"hero-stat[{index}]")
        elif node_tag == "a":
            if "chip-link" not in node_classes or "hero-stat-link" not in node_classes:  # type: ignore[operator]
                problems.append(f"{label}: hero-stat[{index}] link must carry hero-stat-link and chip-link")
            href = str(node_attrs.get("href", ""))
            target = id_elements.get(href[1:]) if href.startswith("#") and len(href) > 1 else None
            if target is None or (main is not None and not parser.descends(target, main)):
                problems.append(f"{label}: hero-stat[{index}] link needs href=#id pointing into <main> evidence")
            if "data-goto" in node_attrs:
                check_find_target(node, evidence_target(node, f"hero-stat[{index}]"), f"hero-stat[{index}]")
        else:
            problems.append(
                f"{label}: hero-stat[{index}] must be an interactive native button/link with data-goto and chip-link; "
                f"found <{node_tag}>"
            )
        values = [el for el in parser.find("stat-value") if parser.descends(el, node)]
        labels = [el for el in parser.find("stat-label") if parser.descends(el, node)]
        notes = [el for el in parser.find("stat-note") if parser.descends(el, node)]
        if len(values) != 1 or len(labels) != 1 or len(notes) != 1:
            problems.append(f"{label}: hero-stat[{index}] must have one stat-value, stat-label and stat-note")
            continue
        stat = (_plain(parser.text_of(values[0])), _plain(parser.text_of(labels[0])), _plain(parser.text_of(notes[0])))
        if not all(stat):
            problems.append(f"{label}: hero-stat[{index}] must have non-empty value, label and note")
        stats_rows.append(stat)
    expected_labels = ["推荐选项", "结论强度", "覆盖范围", "对比选项"]
    if len(stats_rows) == 4 and [row[1] for row in stats_rows] != expected_labels:
        problems.append(
            f"{label}: hero quick figures must be labelled {' / '.join(expected_labels)}; "
            f"found {' / '.join(row[1] for row in stats_rows)}"
        )
    if len(stats_rows) == 4:
        if not re.fullmatch(r"\S+ 级|未评级", stats_rows[1][0]):
            problems.append(f"{label}: conclusion-strength figure `{stats_rows[1][0]}` is not a grade or 未评级")
        if not re.fullmatch(r"\d+ / \d+", stats_rows[2][0]):
            problems.append(f"{label}: coverage figure `{stats_rows[2][0]}` is not `modeled / total`")

    # ---- option comparison: five columns, one data-driven highlight --------
    option_tables = parser.find("options-table")
    options_block = next((el for el in blocks if el["attrs"].get("data-look") == "options"), None)  # type: ignore[union-attr]
    rows: list[dict[str, object]] = []
    recommended_rows: list[dict[str, object]] = []
    row_methods: dict[str, str] = {}
    if len(option_tables) != 1:
        problems.append(f"{label}: expected exactly one `.options-table`, found {len(option_tables)}")
    else:
        table = option_tables[0]
        if options_block is None or not parser.descends(table, options_block):
            problems.append(f"{label}: `.options-table` must be rendered inside the first-look options block")
        wrap = parser.nearest(table, "tbl-wrap")
        if wrap is None:
            problems.append(f"{label}: `.options-table` must be wrapped in `.tbl-wrap` for horizontal scrolling")
        else:
            attrs = wrap["attrs"]  # type: ignore[assignment]
            if attrs.get("role") != "region" or attrs.get("tabindex") != "0":
                problems.append(f"{label}: option comparison scroll region needs role=region and tabindex=0")
        heads = [el for el in parser.tag("th") if parser.descends(el, table)]
        if len(heads) != 5 or any(not _plain(parser.text_of(head)) for head in heads):
            problems.append(f"{label}: option comparison must have five non-empty headers (option/method/benefit/cost/recommendation), found {len(heads)}")
        tbody = next((el for el in parser.tag("tbody") if parser.descends(el, table)), None)
        if tbody is None:
            problems.append(f"{label}: option comparison has no tbody")
        else:
            rows = [el for el in parser.tag("tr") if parser.descends(el, tbody)]
            if len(rows) < 2:
                problems.append(f"{label}: option comparison needs at least two option rows, found {len(rows)}")
        ids: list[str] = []
        for index, row in enumerate(rows):
            cells = [el for el in parser.tag("td") if parser.descends(el, row)]
            option_id = str(row["attrs"].get("data-option-id", ""))  # type: ignore[union-attr]
            ids.append(option_id)
            if not option_id:
                problems.append(f"{label}: option row[{index}] is missing data-option-id")
            if len(cells) != 5:
                problems.append(f"{label}: option row[{index}] must have five cells, found {len(cells)}")
                continue
            if option_id:
                row_methods[option_id] = _plain(parser.text_of(cells[1]))
            if "is-recommended" in row["class"]:  # type: ignore[operator]
                recommended_rows.append(row)
                verdict_cell = _plain(parser.text_of(cells[-1])).replace(" ", "")
                if "推荐" not in verdict_cell or "不推荐" in verdict_cell:
                    problems.append(f"{label}: highlighted row `{option_id}` recommendation cell must explicitly say 推荐, got `{verdict_cell}`")
        if len(ids) != len(set(ids)):
            problems.append(f"{label}: option data ids must be unique")
        if len(recommended_rows) != 1:
            problems.append(f"{label}: exactly one option row must be highlighted by decision data, found {len(recommended_rows)}")
        highlight_nodes = parser.find("is-recommended")
        if len(highlight_nodes) != 1 or (recommended_rows and highlight_nodes[0] is not recommended_rows[0]):
            problems.append(f"{label}: `.is-recommended` must mark only the recommended option row")

    # ---- option cards: every option visible before the comparison table ----
    card_lists = parser.find("opt-cards")
    cards = parser.find("opt-card")
    card_list: dict[str, object] | None = None
    if len(card_lists) != 1:
        problems.append(
            f"{label}: expected exactly one `.opt-cards` list for plain-language option cards, found {len(card_lists)}"
        )
    else:
        card_list = card_lists[0]
        if options_block is None or not parser.descends(card_list, options_block):
            problems.append(f"{label}: `.opt-cards` must be rendered inside the first-look options block")
        if card_list["attrs"].get("role") != "list" or not _plain(str(card_list["attrs"].get("aria-label", ""))):  # type: ignore[union-attr]
            problems.append(f"{label}: `.opt-cards` needs role=list and a non-empty aria-label")
        direct_cards = [el for el in cards if el["parent"] is card_list]
        if len(direct_cards) != len(cards):
            problems.append(f"{label}: every `.opt-card` must be a direct child of `.opt-cards`")
        if len(cards) != len(rows):
            problems.append(
                f"{label}: `.opt-cards` must contain one plain-language card per option row, found {len(cards)} cards vs {len(rows)} rows"
            )
        if len(option_tables) == 1 and int(card_list["order"]) > int(option_tables[0]["order"]):  # type: ignore[arg-type]
            problems.append(
                f"{label}: `.opt-cards` must appear before `.options-table` so conclusions and option comparison lead the report"
            )
    if not cards:
        problems.append(f"{label}: option comparison needs `.opt-card` plain-language cards before the table, found none")
    card_ids: list[str] = []
    rec_cards: list[dict[str, object]] = []
    for index, card in enumerate(cards):
        attrs = card["attrs"]  # type: ignore[assignment]
        option_id = str(attrs.get("data-option-id", ""))
        card_ids.append(option_id)
        if card["tag"] != "article" or attrs.get("role") != "listitem":
            problems.append(f"{label}: opt-card[{index}] must be a native <article role=listitem>")
        if not option_id:
            problems.append(f"{label}: opt-card[{index}] is missing data-option-id")
        id_badges = [el for el in parser.find("opt-id") if parser.descends(el, card)]
        names = [el for el in parser.find("opt-name") if parser.descends(el, card)]
        descs = [el for el in parser.find("opt-desc") if parser.descends(el, card)]
        if len(id_badges) != 1 or _plain(parser.text_of(id_badges[0])) != option_id:
            problems.append(
                f"{label}: opt-card `{option_id}` needs exactly one `.opt-id` badge whose text equals its data-option-id"
            )
        if len(names) != 1 or not _plain(parser.text_of(names[0])):
            problems.append(f"{label}: opt-card `{option_id}` needs exactly one non-empty `.opt-name`")
        if len(descs) != 1 or descs[0]["tag"] != "p" or not _plain(parser.text_of(descs[0])):
            problems.append(f"{label}: opt-card `{option_id}` needs exactly one non-empty `<p class=\"opt-desc\">`")
        elif option_id in row_methods and _plain(parser.text_of(descs[0])) != row_methods[option_id]:
            problems.append(
                f"{label}: opt-card `{option_id}` plain-language description differs from the method cell of its "
                "option row; cards must render source data, not invent copy"
            )
        badges = [el for el in parser.find("opt-badge") if parser.descends(el, card)]
        if "is-rec" in card["class"]:  # type: ignore[operator]
            rec_cards.append(card)
            if len(badges) != 1 or "推荐" not in _plain(parser.text_of(badges[0])):
                problems.append(
                    f"{label}: recommended `.opt-card.is-rec` `{option_id}` needs exactly one `.opt-badge` saying 推荐"
                )
        elif badges:
            problems.append(
                f"{label}: non-recommended opt-card `{option_id}` must not carry a `.opt-badge` 推荐"
            )
    if len(card_ids) != len(set(card_ids)):
        problems.append(f"{label}: opt-card data-option-ids must be unique")
    if rows and card_ids and card_ids != ids:
        problems.append(
            f"{label}: `.opt-card` ids/order {card_ids} must equal option table row ids/order {ids}"
        )
    if len(rec_cards) != 1:
        problems.append(
            f"{label}: exactly one `.opt-card.is-rec` must highlight the recommended option, found {len(rec_cards)}"
        )
    if rec_cards and recommended_rows:
        rec_card_id = str(rec_cards[0]["attrs"].get("data-option-id", ""))  # type: ignore[union-attr]
        rec_row_id = str(recommended_rows[0]["attrs"].get("data-option-id", ""))  # type: ignore[union-attr]
        if rec_card_id != rec_row_id:
            problems.append(
                f"{label}: recommended card `{rec_card_id}` differs from highlighted option row `{rec_row_id}`; "
                "recommendation must come from parsed decision data"
            )
    badges_all = parser.find("opt-badge")
    if any(not any(parser.descends(badge, card) for card in cards) for badge in badges_all):
        problems.append(f"{label}: `.opt-badge` 推荐 must sit inside an `.opt-card`")

    if recommended_rows and len(stats_rows) == 4:
        rec_id = str(recommended_rows[0]["attrs"].get("data-option-id", ""))  # type: ignore[union-attr]
        if stats_rows[0][0] != rec_id:
            problems.append(f"{label}: hero recommended-option figure `{stats_rows[0][0]}` differs from highlighted row `{rec_id}`")
    if rows and len(stats_rows) == 4:
        if stats_rows[3][0] != str(len(rows)):
            problems.append(f"{label}: hero option-count figure `{stats_rows[3][0]}` differs from option table row count {len(rows)}")

    # ---- every data table is horizontally scrollable -----------------------
    for number, table in enumerate(parser.find("tbl"), 1):
        wrap = parser.nearest(table, "tbl-wrap")
        if wrap is None:
            problems.append(f"{label}: table #{number} must sit inside `.tbl-wrap` for horizontal scroll")
        else:
            attrs = wrap["attrs"]  # type: ignore[assignment]
            if attrs.get("role") != "region" or attrs.get("tabindex") != "0":
                problems.append(f"{label}: table #{number} scroll wrapper needs role=region and tabindex=0")

    # ---- TOC targets + initial state ----------------------------------------
    report_sections = parser.find("report-section")
    for section in report_sections:
        if main is not None and not parser.descends(section, main):
            problems.append(f"{label}: `.report-section` must be inside `.main` after `.first-look`")
        if first_look is not None and int(section["order"]) < int(first_look["order"]):  # type: ignore[arg-type]
            problems.append(f"{label}: `.report-section` appears before `.first-look`")
    links = parser.find("toc-link")
    ids = {el["attrs"].get("id"): el for el in parser.elements if el["attrs"].get("id")}  # type: ignore[union-attr]
    if toc is not None and not links:
        problems.append(f"{label}: `.toc` has no navigation links")
    for link in links:
        if "data-toc-link" not in link["attrs"]:  # type: ignore[operator]
            problems.append(f"{label}: every TOC link needs data-toc-link for scrollspy")
        href = str(link["attrs"].get("href", ""))  # type: ignore[union-attr]
        if not href.startswith("#") or href[1:] not in ids:
            problems.append(f"{label}: TOC link href `{href}` has no target in the report")
        elif toc is not None and not parser.descends(link, toc):
            problems.append(f"{label}: TOC link `{href}` must be inside `.toc`")
    hovered = [link for link in links if "is-active" in link["class"]]  # type: ignore[operator]
    if len(hovered) != 1:
        problems.append(f"{label}: exactly one TOC link must start active for no-JS fallback, found {len(hovered)}")
    elif str(hovered[0]["attrs"].get("href")) != "#first-look":  # type: ignore[union-attr]
        problems.append(f"{label}: initially active TOC link must point to #first-look")
    expected_targets = {"first-look"} | {str(section["attrs"].get("id", "")) for section in report_sections}
    actual_targets = {str(link["attrs"].get("href", ""))[1:] for link in links}  # type: ignore[union-attr]
    if actual_targets != expected_targets:
        problems.append(
            f"{label}: TOC targets must be first-look + every report section; "
            f"missing {sorted(expected_targets - actual_targets)}, extra {sorted(actual_targets - expected_targets)}"
        )

    # ---- supporting documents and inline runtime -----------------------------
    details_nodes = parser.find("doc-fold")
    if details_nodes:
        if toc is None or "dossier" not in actual_targets:
            problems.append(f"{label}: evidence document folds exist but TOC has no #dossier entry")
        for detail in details_nodes:
            if detail["tag"] != "details" or "data-print-open" not in detail["attrs"]:  # type: ignore[operator]
                problems.append(f"{label}: supporting documents must be <details class=doc-fold data-print-open>")
    scripts = parser.tag("script")
    script = "".join(parser.script_text).strip()
    if len(scripts) != 1 or not script:
        problems.append(f"{label}: report must inline exactly one script for reading progress, scrollspy, print and back-to-top")
    else:
        script_attrs = scripts[0]["attrs"]  # type: ignore[assignment]
        if "src" in script_attrs:
            problems.append(f"{label}: inline report script must not use src")
        for needle, why in SCRIPT_REQUIREMENTS:
            if needle not in script:
                problems.append(f"{label}: inline script missing `{needle}` ({why})")

    # ---- same shared six-block gate as the Markdown source -------------------
    if first_look is not None:
        fragment = extract_first_look_fragment(raw)
        if fragment is None:
            problems.append(f"{label}: cannot extract .first-look inner HTML for six-block validation")
        else:
            for problem in first_look_html_failures(fragment, require_leading=True):
                problems.append(f"{label}: {problem}")
    return problems


def check_index_html(path: Path, css_path: Path, label: str) -> list[str]:
    problems: list[str] = []
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"cannot read {path}: {exc}"]
    parser = _parse(raw)
    _common_document_checks(parser, raw, css_path, label, "index-page", problems)
    hero = _one(parser, "hero", label, problems)
    title = _one(parser, "hero-title", label, problems)
    stats = _one(parser, "hero-stats", label, problems)
    grid = _one(parser, "case-grid", label, problems)
    _one(parser, "to-top", label, problems)
    library = next((el for el in parser.elements if el["tag"] == "main" and "library" in el["class"]), None)
    if library is None:
        problems.append(f"{label}: gallery needs one <main class=library>")
    if hero and title is not None and not parser.descends(title, hero):
        problems.append(f"{label}: gallery hero title must be inside `.hero`")
    if hero and stats is not None and not parser.descends(stats, hero):
        problems.append(f"{label}: gallery quick figures must be inside `.hero`")
    if library and grid is not None and not parser.descends(grid, library):
        problems.append(f"{label}: `.case-grid` must be inside gallery main")
    cards = parser.find("case-card")
    if not cards:
        problems.append(f"{label}: gallery has no `.case-card` entries")
    for card in cards:
        href = str(card["attrs"].get("href", ""))  # type: ignore[union-attr]
        if not re.fullmatch(r"[a-z0-9][a-z0-9-]*\.html", href):
            problems.append(f"{label}: gallery card href `{href}` must link to one generated local report")
        if grid is not None and card["parent"] is not grid:
            problems.append(f"{label}: every `.case-card` must be a direct child of `.case-grid`")
        if not any("case-title" in el["class"] or "case-excerpt" in el["class"] for el in parser.elements if parser.descends(el, card)):
            problems.append(f"{label}: gallery card links must carry a title/conclusion excerpt")
    counts = [el for el in parser.find("hero-stat") if stats is not None and parser.descends(el, stats)]
    if len(counts) != 4:
        problems.append(f"{label}: gallery hero must show four quick figures, found {len(counts)}")
    else:
        first_value = next((el for el in parser.find("stat-value") if parser.descends(el, counts[0])), None)
        if first_value is None or _plain(parser.text_of(first_value)) != str(len(cards)):
            problems.append(f"{label}: gallery report-count figure must equal the number of case cards ({len(cards)})")
    scripts = parser.tag("script")
    script = "".join(parser.script_text).strip()
    if len(scripts) != 1 or not script:
        problems.append(f"{label}: gallery must inline its back-to-top script")
    else:
        for needle in ("is-visible", "window.addEventListener('scroll'", ".to-top"):
            if needle not in script:
                problems.append(f"{label}: gallery script missing `{needle}` for back-to-top")
    return problems


# --------------------------------------------------------------------------- #
# Balanced HTML fragment extraction (for source-shared first-look gate + tests)
# --------------------------------------------------------------------------- #
_FIRST_LOOK_OPEN = re.compile(
    r'<section\b[^>]*\bclass="[^"]*\bfirst-look\b[^"]*"[^>]*>', re.I
)


def _balanced_section_range(raw: str, start_at: int, tag: str = "section") -> tuple[int, int] | None:
    """Return (open_end, close_start) for the element whose opening tag starts at start_at."""
    opener = re.compile(r"<(/?)%s\b[^>]*>" % re.escape(tag), re.I)
    first = opener.match(raw, start_at)
    if first is None or first.group(1) == "/":
        return None
    depth = 1
    cursor = first.end()
    for token in opener.finditer(raw, cursor):
        if token.group(1) == "/":
            depth -= 1
            if depth == 0:
                return first.end(), token.start()
        else:
            depth += 1
    return None


def extract_first_look_fragment(raw: str) -> str | None:
    match = _FIRST_LOOK_OPEN.search(raw)
    if match is None:
        return None
    found = _balanced_section_range(raw, match.start())
    if found is None:
        return None
    open_end, close_start = found
    return raw[open_end:close_start]


def _remove_first_look(raw: str) -> str | None:
    match = _FIRST_LOOK_OPEN.search(raw)
    if match is None:
        return None
    found = _balanced_section_range(raw, match.start())
    if found is None:
        return None
    open_end, close_start = found
    # remove through the closing tag
    end_tag = raw.find(">", close_start)
    if end_tag == -1:
        return None
    return raw[:match.start()] + raw[end_tag + 1:]


def _move_conclusion_after_options(raw: str) -> str | None:
    match = _FIRST_LOOK_OPEN.search(raw)
    if match is None:
        return None
    found = _balanced_section_range(raw, match.start())
    if found is None:
        return None
    open_end, close_start = found
    inner = raw[open_end:close_start]
    block_re = re.compile(r'<section\b[^>]*\bclass="[^"]*\blook-block\b[^"]*"[^>]*>', re.I)
    blocks = list(block_re.finditer(inner))
    if len(blocks) < 2:
        return None
    first = blocks[0]
    second = blocks[1]
    first_range = _balanced_section_range(inner, first.start())
    second_range = _balanced_section_range(inner, second.start())
    if first_range is None or second_range is None:
        return None
    first_html = inner[first_range[0]:inner.find(">", second_range[1]) + 1]
    # Rebuild: prefix + second block + first block + remaining blocks.
    if second_range[1] < first_range[1]:
        return None
    prefix = inner[:first.start()]
    second_block = inner[first_range[1] + len("</section>"):second_range[1] + len("</section>")]
    remaining = inner[second_range[1] + len("</section>"):]
    mutated_first = first_html
    # second remainder includes from after first block up to end of second block (i.e. second block)
    new_inner = prefix + second_block + mutated_first + remaining
    return raw[:open_end] + new_inner + raw[close_start:]


# --------------------------------------------------------------------------- #
# self-test: mutate the real template/report in memory and require detection
# --------------------------------------------------------------------------- #
def _balanced_tag_range(text: str, start: int, tag: str) -> tuple[int, int] | None:
    """Return the [start, end) range of a balanced native HTML element."""
    if not re.match(rf"<{re.escape(tag)}\b", text[start:start + len(tag) + 2], re.I):
        return None
    depth = 0
    for match in re.finditer(rf"<(/?){re.escape(tag)}\b[^>]*>", text[start:], re.I):
        if match.group(1):
            depth -= 1
        elif not match.group(0).rstrip().endswith("/>"):
            depth += 1
        if depth == 0:
            return start, start + match.end()
    return None


def _move_option_cards_after_table(raw: str) -> str | None:
    """Move the whole plain-language option card list below the comparison table."""
    start = raw.find('<div class="opt-cards"')
    if start < 0:
        return None
    card_range = _balanced_tag_range(raw, start, "div")
    if card_range is None:
        return None
    cards_html = raw[card_range[0]:card_range[1]]
    without_cards = raw[:card_range[0]] + raw[card_range[1]:]
    table_match = re.search(r'<table\b[^>]*\boptions-table\b[^>]*>', without_cards)
    if table_match is None:
        return None
    table_start = table_match.start()
    table_close = without_cards.find("</table>", table_start)
    if table_close < 0:
        return None
    table_end = table_close + len("</table>")
    return without_cards[:table_end] + cards_html + without_cards[table_end:]


def _mutations(raw: str) -> list[tuple[str, str, tuple[str, ...]]]:
    """Named real-report mutations expected to be caught, with message hints."""
    mutations: list[tuple[str, str, tuple[str, ...]]] = []
    removed = _remove_first_look(raw)
    if removed is not None and removed != raw:
        mutations.append(("missing-first-look", removed, ("first-look", "先看", "missing", "缺少")))
    moved = _move_conclusion_after_options(raw)
    if moved is not None and moved != raw:
        mutations.append(("reordered-conclusion", moved, ("顺序", "最前", "先展示", "先看", "ordered", "first")))
    hardcoded = re.sub(
        r'<div class="hero-verdict">.*?</div>',
        '<div class="hero-verdict"><p>硬编码的固定结论，与源文无关。</p></div>',
        raw,
        count=1,
        flags=re.S,
    )
    if hardcoded != raw:
        mutations.append(("hardcoded-hero-verdict", hardcoded, ("hero-verdict", "hard-coded", "extracted", "原文", "提取")))
    no_highlight = raw.replace(' class="is-recommended"', "", 1)
    if no_highlight != raw:
        mutations.append(("missing-recommended-highlight", no_highlight, ("recommend", "推荐", "highlight", "高亮", "is-recommended")))
    no_script = re.sub(r"<script>.*?</script>", "", raw, count=1, flags=re.S)
    if no_script != raw:
        mutations.append(("missing-inline-script", no_script, ("script", "脚本", "progress", "进度")))
    no_chip_link = raw.replace('class="hero-chip chip-link"', 'class="hero-chip"', 1)
    if no_chip_link != raw:
        mutations.append(("hero-chip-without-navigation", no_chip_link, ("hero-chip", "chip-link", "native button")))
    plain_stat = raw.replace('class="hero-stat hero-stat-link chip-link"', 'class="hero-stat"', 1)
    if plain_stat != raw:
        mutations.append(("noninteractive-hero-stat", plain_stat, ("hero-stat", "interactive", "chip-link")))
    plain_verdict = raw.replace('class="verdict-box"', 'class="verdict-plain"', 1)
    if plain_verdict != raw:
        mutations.append(("missing-verdict-box", plain_verdict, ("verdict-box", "first-look conclusion")))
    mixed_verdict = raw.replace(
        '<div class="verdict-box">',
        '<div class="verdict-box"><p>混入固定说明的结论</p>',
        1,
    )
    if mixed_verdict != raw:
        mutations.append(("verdict-prose-mixed", mixed_verdict, ("verdict-box", "only", "isolated")))
    no_cards = raw.replace('class="opt-cards"', 'class="opt-cards-plain"', 1)
    if no_cards != raw:
        mutations.append(("missing-option-cards", no_cards, ("opt-cards", "plain-language option cards")))
    late_cards = _move_option_cards_after_table(raw)
    if late_cards is not None and late_cards != raw:
        mutations.append(("option-cards-after-table", late_cards, ("opt-cards", "before", "options-table")))
    hardcoded_card = re.sub(
        r'(<p class="opt-desc">).*?(</p>)',
        r"\1<strong>自造卖点</strong>\2",
        raw,
        count=1,
        flags=re.S,
    )
    if hardcoded_card != raw:
        mutations.append(("hardcoded-option-card-copy", hardcoded_card, ("opt-card", "differs", "method")))
    no_card_rec = raw.replace('class="opt-card is-rec"', 'class="opt-card"', 1)
    if no_card_rec != raw:
        mutations.append(("missing-option-card-recommendation", no_card_rec, ("opt-card", "is-rec", "recommended")))
    rec_match = re.search(
        r'<article class="opt-card is-rec" role="listitem" data-option-id="([^"]+)">',
        raw,
    )
    if rec_match is not None:
        rec_id = rec_match.group(1)
        unmarked = (
            raw[:rec_match.start()]
            + rec_match.group(0).replace('class="opt-card is-rec"', 'class="opt-card"', 1)
            + raw[rec_match.end():]
        )
        for plain in re.finditer(
            r'<article class="opt-card" role="listitem" data-option-id="([^"]+)">',
            unmarked,
        ):
            if plain.group(1) == rec_id:
                continue
            mislabelled = (
                unmarked[:plain.start()]
                + plain.group(0).replace('class="opt-card"', 'class="opt-card is-rec"', 1)
                + unmarked[plain.end():]
            )
            mutations.append(
                (
                    "mislabel-recommended-card",
                    mislabelled,
                    ("recommended card", "differs", "highlighted option row"),
                )
            )
            break
    return mutations


def self_test(css_path: Path, report_paths: list[Path]) -> list[str]:
    problems: list[str] = []
    try:
        css_text = css_path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"self-test: cannot read {css_path}: {exc}"]

    css_mutations: list[tuple[str, re.Pattern[str], str]] = [
        (
            "drop four-stat grid",
            re.compile(r"(\.hero-stats\s*\{[^}]*?)\s*grid-template-columns:\s*repeat\(4,\s*minmax\(0,\s*1fr\)\);"),
            "CSS: `.hero-stats { grid-template-columns: ... }`",
        ),
        (
            "drop horizontal table scroll",
            re.compile(r"(\.tbl-wrap\s*\{[^}]*?)\s*overflow-x:\s*auto;"),
            "CSS: `.tbl-wrap { overflow-x: ... }`",
        ),
        (
            "remove recommended-row highlight CSS",
            re.compile(r"(\.options-table tbody tr\.is-recommended td\s*\{[^}]*?)\s*background:\s*linear-gradient\([^;]*\);"),
            "CSS: `.options-table tbody tr.is-recommended td { background: ... }`",
        ),
        (
            "drop print chrome hiding",
            re.compile(r"(@media print\s*\{.*?)(\.read-progress,\s*\.toc,\s*\.to-top[^{}]*\{[^}]*?\})", re.S),
            "@media print",
        ),
        (
            "drop dark verdict card",
            re.compile(r"(\.verdict-box\s*\{[^}]*?)\s*background:\s*linear-gradient\(135deg,\s*#0a2230 0%,\s*#0d3440 100%\);"),
            "CSS: `.verdict-box { background: linear-gradient(...) }`",
        ),
        (
            "drop option card grid",
            re.compile(r"(\.opt-cards\s*\{[^}]*?)\s*grid-template-columns:\s*repeat\(2,\s*minmax\(0,\s*1fr\)\);"),
            "CSS: `.opt-cards { grid-template-columns: ... }`",
        ),
        (
            "remove recommended option card highlight CSS",
            re.compile(r"(\.opt-card\.is-rec\s*\{[^}]*?)\s*background:\s*linear-gradient\([^;]*\);"),
            "CSS: `.opt-card.is-rec { background: ... }`",
        ),
        (
            "drop mobile option card stacking",
            re.compile(r"(\.opt-cards\s*\{\s*)grid-template-columns:\s*1fr;"),
            "CSS: mobile `.opt-cards { grid-template-columns: 1fr; }`",
        ),
    ]
    with tempfile.TemporaryDirectory(prefix=".report-selftest-", dir=str(css_path.parent)) as tmp:
        tmp_dir = Path(tmp)
        for index, (name, pattern, _hint) in enumerate(css_mutations):
            broken = pattern.sub(r"\1", css_text, count=1)
            if broken == css_text:
                problems.append(f"self-test: could not mutate CSS for `{name}` (pattern moved; update the guard)")
                continue
            mutated = tmp_dir / f"case-report.{index}.css"
            mutated.write_text(broken, encoding="utf-8")
            caught = check_css(mutated)
            if not caught:
                problems.append(f"self-test: CSS mutation `{name}` was NOT detected")

        # The print rule should fail closed when its @media print block is gone.
        broken_print = re.sub(r"@media print\s*\{", "@media screen {", css_text, count=1)
        if broken_print == css_text:
            problems.append("self-test: could not rename @media print for mutation test")
        else:
            mutated = tmp_dir / "case-report.print.css"
            mutated.write_text(broken_print, encoding="utf-8")
            if not check_css(mutated):
                problems.append("self-test: removed @media print was NOT detected")

        target = next((path for path in report_paths if path.is_file()), None)
        if target is None:
            problems.append("self-test: no rendered report available for HTML mutation probes")
        else:
            raw = target.read_text(encoding="utf-8")
            mutations = _mutations(raw)
            expected_names = {
                "missing-first-look",
                "reordered-conclusion",
                "hardcoded-hero-verdict",
                "missing-recommended-highlight",
                "missing-inline-script",
                "hero-chip-without-navigation",
                "noninteractive-hero-stat",
                "missing-verdict-box",
                "verdict-prose-mixed",
                "missing-option-cards",
                "option-cards-after-table",
                "hardcoded-option-card-copy",
                "missing-option-card-recommendation",
                "mislabel-recommended-card",
            }
            found_names = {name for name, _raw, _hints in mutations}
            for name in sorted(expected_names - found_names):
                problems.append(f"self-test: could not build mutation `{name}` from the rendered report")
            for name, mutated_raw, hints in mutations:
                probe = tmp_dir / f"selftest.{name}.html"
                probe.write_text(mutated_raw, encoding="utf-8")
                flagged = check_html(probe, css_path, f"selftest-{name}")
                if not flagged:
                    problems.append(f"self-test: HTML mutation `{name}` was NOT detected")
                elif not any(any(hint.lower() in item.lower() for hint in hints) for item in flagged):
                    problems.append(f"self-test: `{name}` was flagged for an unexpected reason: {flagged[0]}")
    return problems


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="static decision-report template/HTML checks")
    parser.add_argument("--css", default=str(DEFAULT_CSS), help="template CSS (default: %(default)s)")
    parser.add_argument("--report", action="append", default=None,
                        help="report HTML to check (repeatable; default: reports/*.html)")
    parser.add_argument("--case-dir", default=None,
                        help="check <case-dir>/html/index.html (must exist)")
    parser.add_argument("--self-test", action="store_true",
                        help="mutate the real template/report in memory and assert every guard fires")
    args = parser.parse_args(argv)

    css_path = Path(args.css).expanduser().resolve()
    if not css_path.is_file():
        print(f"ERROR: CSS not found: {css_path}", file=sys.stderr)
        return 2

    case_html: Path | None = None
    if args.report:
        report_paths = [Path(item).expanduser().resolve() for item in args.report]
        include_index = any(path.name == "index.html" for path in report_paths)
    elif args.case_dir:
        report_paths = []
        case_html = Path(args.case_dir).expanduser().resolve() / "html" / "index.html"
        include_index = False
    else:
        report_paths = [
            path for path in sorted((REPO_ROOT / "reports").glob("*.html"))
            if path.name != "index.html"
        ][:RECENT_REPORTS]
        include_index = True

    problems: list[str] = list(check_css(css_path))
    checked = 0
    if args.case_dir and (case_html is None or not case_html.is_file()):
        problems.append(
            f"missing rendered report: {case_html}; run render_case_report.py --case-dir <case> first"
        )
    for path in report_paths:
        if not path.is_file():
            problems.append(f"missing report: {path}")
            continue
        if path.name == "index.html" and path.parent == (REPO_ROOT / "reports"):
            continue  # handled by the gallery validator below
        problems.extend(check_html(path, css_path, path.name))
        checked += 1
    if case_html is not None and case_html.is_file():
        problems.extend(check_html(case_html, css_path, str(case_html)))
        checked += 1
    index_path = REPO_ROOT / "reports" / "index.html"
    if include_index:
        if index_path.is_file():
            problems.extend(check_index_html(index_path, css_path, "reports/index.html"))
            checked += 1
        else:
            problems.append(f"missing gallery: {index_path}")

    if args.self_test:
        candidates = list(report_paths)
        if case_html is not None and case_html.is_file():
            candidates.insert(0, case_html)
        self_problems = self_test(css_path, candidates)
        if self_problems:
            problems.extend(self_problems)
        else:
            print("self-test: OK (CSS layout/print rules, verdict-box and option-card mutations, "
                  "interactive hero controls, missing/reordered first-look, hard-coded hero, "
                  "missing recommendation highlights and missing inline script were all detected)")

    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        print(f"check_report_html: {len(problems)} problem(s), {checked} report(s) checked", file=sys.stderr)
        return 1
    print(f"check_report_html: OK ({checked} report(s) checked)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
