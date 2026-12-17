#!/usr/bin/env python3
"""Static regression checks for the case report template and rendered reports.

Why this exists: `render_case_report.py --check` compares re-rendered HTML with
the files on disk, so a *template* change only shows up as "stale" once the
renderer is run. It also cannot catch the failure mode we actually hit:
`body.caseview { overflow: hidden }` plus a grid/flex child without
`min-height: 0` lets `.board` grow past `.shell` (1234px > 1111px at 2560x1167),
which clips the page and leaves `.board-scroll` with no scrollable height.

This script is browser-free and only reads files:

  * CSS invariants: `.board` must keep `min-width: 0`, `min-height: 0` and
    `overflow: hidden`; `.board-scroll` must keep `min-height: 0` and
    `overflow: auto`; `.shell` must keep an explicit height; and
    `body.caseview` must keep `overflow: hidden`.
  * HTML structure: `reports/*.html` (and optionally `<case>/html/index.html`)
    must contain one `.shell` > `.board` > (`.board-head`,
    `.board-scroll#board-scroll`, `.board-foot`), must inline exactly the
    current template CSS, and must not depend on external stylesheets/scripts.
  * 人话先行门（默认严格）：决策页 `#panel-decision` 的第一个内容块必须是
    `.first-look`（「先看这一页（人话版）」），并含产品需求来源/一句话威胁/
    硬约束红线+来源/成立前提+失效后果/选项人话版/推荐结论+强度边界；缺项或
    只在原文页出现即失败。`--case-dir` / `--report` 始终严格；`--legacy-gallery`
    只豁免历史 `reports/*.html`，用于保留 2026-12 前未带先看页的 gallery。
  * `--self-test` mutates the real template CSS/HTML in memory (drop
    `min-height: 0`, drop the `board-scroll` block) and asserts the checks
    catch it, plus a real report without `.first-look` must be flagged.

Usage:
    python3 scripts/check_report_html.py                 # repo reports (strict)
    python3 scripts/check_report_html.py --legacy-gallery --self-test
                                                          # gallery compat + self-test
    python3 scripts/check_report_html.py --case-dir DIR  # DIR/html/index.html
    python3 scripts/check_report_html.py --self-test     # guard regression

Exit codes: 0 = pass, 1 = a check failed, 2 = usage/environment problem.
"""

from __future__ import annotations

import argparse
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

try:
    from first_look import first_look_html_failures
except ImportError:  # pragma: no cover - only when the checkout is incomplete
    def first_look_html_failures(text: str) -> list[str]:
        return ["first_look.py is missing from this checkout"]

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CSS = REPO_ROOT / "assets" / "templates" / "report" / "case-report.css"
RECENT_REPORTS = 80  # generous bound; there are far fewer reports today

VOID_TAGS = {
    "area", "base", "br", "col", "embed", "hr", "img", "input",
    "link", "meta", "param", "source", "track", "wbr",
}

#: CSS requirements: (selector, [(property, required snippet, human label)]).
#: Declarations are normalised (whitespace collapsed, lowercased) first.
CSS_REQUIREMENTS = [
    (
        "body.caseview",
        [("overflow", "hidden", "the page must not scroll; .board-scroll owns scrolling")],
    ),
    (
        ".shell",
        [("height", "vh", "viewport-sized shell gives the flex child a bounded height")],
    ),
    (
        ".board",
        [
            ("min-width", "0", "grid item must be allowed to shrink below content width"),
            ("min-height", "0", "grid item must be allowed to shrink below content height"),
            ("overflow", "hidden", "the board itself must clip instead of growing"),
            ("display", "flex", "the board stacks head/scroll/foot"),
            ("flex-direction", "column", "the board stacks head/scroll/foot"),
        ],
    ),
    (
        ".board-scroll",
        [
            ("min-height", "0", "the scroll container needs a shrinkable height"),
            ("overflow", "auto", "the scroll container must scroll"),
        ],
    ),
]

REQUIRED_CLASSES = {
    "shell": "view shell",
    "board": "main board",
    "board-head": "report header",
    "board-scroll": "scrollable report body",
    "board-foot": "report footer",
}


# --------------------------------------------------------------------------- #
# minimal CSS block parser (no dependencies, comments stripped)
# --------------------------------------------------------------------------- #
def _strip_css_comments(text: str) -> str:
    return re.sub(r"/\*.*?\*/", "", text, flags=re.S)


def parse_css_rules(text: str) -> list[tuple[str, str]]:
    """Return [(selector, declarations)] for flat (non-nested) rules."""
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
        value = re.sub(r"\s+", " ", value.strip().lower())
        if prop:
            props[prop] = value
    return props


def rules_for(rules: list[tuple[str, str]], selector: str) -> str:
    """Concatenate every declaration block whose selector matches exactly."""
    return " ".join(body for sel, body in rules if sel == selector)


def check_css(path: Path) -> list[str]:
    problems: list[str] = []
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"cannot read {path}: {exc}"]
    rules = parse_css_rules(text)
    if not rules:
        return [f"{path}: no CSS rules parsed"]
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
    return problems


# --------------------------------------------------------------------------- #
# HTML structure
# --------------------------------------------------------------------------- #
class ReportParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.open: list[dict[str, object]] = []
        self.elements: list[dict[str, object]] = []
        self.style_text: list[str] = []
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
            return
        for element in self.open:
            self._text_chunks[element["order"]].append(data)  # type: ignore[index]

    def text_of(self, element: dict[str, object]) -> str:
        return "".join(self._text_chunks.get(element["order"], []))  # type: ignore[arg-type]

    def find(self, cls: str) -> list[dict[str, object]]:
        return [el for el in self.elements if cls in el["class"]]

    def descends(self, element: dict[str, object], ancestor: dict[str, object]) -> bool:
        parent = element["parent"]
        while parent is not None:
            if parent is ancestor:
                return True
            parent = parent["parent"]  # type: ignore[index]
        return False


def check_html(path: Path, css_path: Path, label: str,
               require_first_look: bool = True) -> list[str]:
    problems: list[str] = []
    try:
        raw = path.read_text(encoding="utf-8")
        css_text = css_path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"cannot read {path} / {css_path}: {exc}"]

    parser = ReportParser()
    parser.feed(raw)
    parser.close()

    if len(parser.find("caseview")) != 1:
        problems.append(f"{label}: expected one element with class `caseview`")

    found = {name: parser.find(name) for name in REQUIRED_CLASSES}
    for name, elements in found.items():
        if len(elements) != 1:
            problems.append(
                f"{label}: expected exactly one `.{name}` ({REQUIRED_CLASSES[name]}), "
                f"found {len(elements)}"
            )

    def one(name: str) -> dict[str, object] | None:
        return found[name][0] if len(found[name]) == 1 else None

    shell, board = one("shell"), one("board")
    head, scroll, foot = one("board-head"), one("board-scroll"), one("board-foot")

    if shell and board and not parser.descends(board, shell):
        problems.append(f"{label}: `.board` must be nested inside `.shell`")
    for child, name in ((head, "board-head"), (scroll, "board-scroll"), (foot, "board-foot")):
        if child and board and not parser.descends(child, board):
            problems.append(f"{label}: `.{name}` must be nested inside `.board`")

    if scroll and scroll["attrs"].get("id") != "board-scroll":  # type: ignore[union-attr]
        problems.append(f'{label}: `.board-scroll` must keep id="board-scroll"')

    inline = "".join(parser.style_text).strip()
    if not inline:
        problems.append(f"{label}: no inline <style> block; the report must be self-contained")
    elif inline != css_text.strip():
        problems.append(
            f"{label}: inline <style> is stale vs {css_path.name} "
            f"(inline {len(inline)} chars, template {len(css_text.strip())} chars)"
        )

    for el in parser.elements:
        attrs = el["attrs"]  # type: ignore[assignment]
        if el["tag"] == "link" and "stylesheet" in str(attrs.get("rel", "")).lower():
            problems.append(f"{label}: external stylesheet <link> is not allowed")
        if el["tag"] == "script" and attrs.get("src"):
            problems.append(f"{label}: external <script src> is not allowed")

    if require_first_look:
        first_looks = parser.find("first-look")
        if len(first_looks) != 1:
            problems.append(
                f"{label}: 决策页缺少「先看这一页（人话版）」(.first-look 恰好 1 个)，"
                f"实际 {len(first_looks)} 个；首屏必须先写产品需求/红线/前提/选项人话版/结论强度"
            )
        else:
            first_look = first_looks[0]
            panel = next(
                (el for el in parser.elements if el["attrs"].get("id") == "panel-decision"),  # type: ignore[union-attr]
                None,
            )
            if panel is None or not parser.descends(first_look, panel):
                problems.append(f"{label}: .first-look 必须位于首屏的 #panel-decision 内")
            else:
                children = [el for el in parser.elements if el["parent"] is panel]
                if not children or children[0] is not first_look:
                    problems.append(f"{label}: .first-look 必须是决策页第一个内容块，排在六问卡片/统计数字之前")
            fragment = re.search(
                r'<section\b[^>]*\bclass="[^"]*\bfirst-look\b[^"]*"[^>]*>(.*?)</section>',
                raw,
                re.S,
            )
            if fragment is None:
                problems.append(f"{label}: 无法读取 .first-look 片段做六块校验")
            else:
                # 六块规则与 Markdown 原文共用：还原 h3 段落与表格数据行后逐段校验，
                # 防止推荐句里提一句“硬约束”就掩盖空的红线/前提表。
                for problem in first_look_html_failures(fragment.group(1)):
                    problems.append(f"{label}: {problem}")
    return problems


# --------------------------------------------------------------------------- #
# self-test: mutate the real template and require detection
# --------------------------------------------------------------------------- #
def self_test(css_path: Path, report_paths: list[Path]) -> list[str]:
    problems: list[str] = []
    try:
        css_text = css_path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"self-test: cannot read {css_path}: {exc}"]

    broken_css = re.sub(r"(\.board\s*\{[^}]*?)\s*min-height:\s*0;", r"\1", css_text, count=1)
    if broken_css == css_text:
        problems.append("self-test: could not mutate `.board` (pattern moved; update the guard)")
    else:
        mutated = css_path.with_name("case-report.selftest.css")
        mutated.write_text(broken_css, encoding="utf-8")
        try:
            if not check_css(mutated):
                problems.append("self-test: dropping `.board` min-height was NOT detected")
        finally:
            mutated.unlink(missing_ok=True)

    if report_paths:
        source = report_paths[0]
        raw = source.read_text(encoding="utf-8")
        broken_html = re.sub(
            r'(<main class="board">).*?(</main>)',
            r'\1<div class="board-head"></div><div class="board-foot"></div>\2',
            raw,
            count=1,
            flags=re.S,
        )
        if broken_html == raw:
            problems.append("self-test: could not mutate the rendered report")
        else:
            mutated = source.with_name("selftest.broken.html")
            mutated.write_text(broken_html, encoding="utf-8")
            try:
                if not check_html(mutated, css_path, "selftest", require_first_look=False):
                    problems.append("self-test: dropping `.board-scroll` was NOT detected")
            finally:
                mutated.unlink(missing_ok=True)

        # 人话先行门：拿真实报告做探针；没有 .first-look 应被 strict 检查拦下。
        raw = source.read_text(encoding="utf-8")
        probe_path = source
        probe_mutated: Path | None = None
        if 'first-look' in raw:
            mutated = re.sub(
                r'<section class="blk first-look">.*?</section>',
                '',
                raw,
                count=1,
                flags=re.S,
            )
            if mutated != raw:
                probe_mutated = source.with_name("selftest.no-first-look.html")
                probe_mutated.write_text(mutated, encoding="utf-8")
                probe_path = probe_mutated
        try:
            flagged = check_html(probe_path, css_path, "selftest-first-look", require_first_look=True)
        finally:
            if probe_mutated is not None:
                probe_mutated.unlink(missing_ok=True)
        if not any("first-look" in item or "先看这一页" in item for item in flagged):
            problems.append("self-test: a report without .first-look was NOT detected")
    return problems


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="static report template/HTML checks")
    parser.add_argument("--css", default=str(DEFAULT_CSS), help="template CSS (default: %(default)s)")
    parser.add_argument("--report", action="append", default=None,
                        help="report HTML to check (repeatable; default: reports/*.html)")
    parser.add_argument("--case-dir", default=None,
                        help="also check <case-dir>/html/index.html when present")
    parser.add_argument("--legacy-gallery", action="store_true",
                        help="only for the historical reports/*.html gallery: skip the "
                             "人话先行 .first-look gate (never applies to --report/--case-dir)")
    parser.add_argument("--self-test", action="store_true",
                        help="mutate the real template and assert the checks fail")
    args = parser.parse_args(argv)

    css_path = Path(args.css).expanduser().resolve()
    if not css_path.is_file():
        print(f"ERROR: CSS not found: {css_path}", file=sys.stderr)
        return 2

    if args.report:
        report_paths = [Path(item).expanduser().resolve() for item in args.report]
    elif args.case_dir:
        report_paths = []
    else:
        report_paths = [
            path for path in sorted((REPO_ROOT / "reports").glob("*.html"))
            if path.name != "index.html"
        ][:RECENT_REPORTS]

    problems: list[str] = list(check_css(css_path))
    allow_legacy = args.legacy_gallery and not args.report and not args.case_dir

    checked = 0
    for path in report_paths:
        if not path.is_file():
            problems.append(f"missing report: {path}")
            continue
        problems.extend(check_html(path, css_path, path.name, require_first_look=not allow_legacy))
        checked += 1

    if args.case_dir:
        case_html = Path(args.case_dir).expanduser().resolve() / "html" / "index.html"
        if case_html.is_file():
            problems.extend(check_html(case_html, css_path, str(case_html), require_first_look=True))
            checked += 1
        else:
            print(f"note: {case_html} does not exist (case not rendered); skipped")

    if args.self_test:
        self_problems = self_test(css_path, report_paths)
        if self_problems:
            problems.extend(self_problems)
        else:
            print("self-test: OK (dropped min-height, missing .board-scroll and missing .first-look were detected)")

    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        print(f"check_report_html: {len(problems)} problem(s), {checked} report(s) checked",
              file=sys.stderr)
        return 1

    print(f"check_report_html: OK ({checked} report(s) checked)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
