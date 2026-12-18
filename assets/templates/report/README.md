# Generic HTML decision report

One responsive, dependency-free report template for every Lean Security
Architecture case. It replaces the retired three-mode static demos. There is no
internal sample data in this directory: public, backfilled examples live in
[`examples/`](../../../examples) and their rendered pages under
[`reports/`](../../../reports).

The Markdown documents and `meta.json` are the only sources of truth. The
renderer (`scripts/render_case_report.py`) only parses, quotes, organizes and
styles them. It does not invent a verdict, score, number, requirement source or
conclusion-strength boundary. Every page is a single self-contained HTML file:
CSS and vanilla JavaScript are inlined, no CDN/font/script/image is fetched, and
links back to source Markdown are relative.

## Reading order

| Region | What it shows | Where it comes from |
| --- | --- | --- |
| Dark Hero | The recommendation with its strength boundary and key premises, plus compact data-driven vitals (counts, evidence/decision facts) and interactive evidence chips | `## 先看这一页（人话版）` conclusion block and parsed document/`meta.json` facts; never hard-coded |
| First light card (`.first-look`) | **Recommendation first, then option comparison**: an isolated dark verdict box (`.verdict-box`) quotes the conclusion, followed by plain-language option cards (`.opt-cards` / `.opt-card`) and the five-column comparison table; the remaining plain-language blocks stay complete below | Parsed six blocks of `decision.md`. Each card's approach text is the same source text as its table row's method cell; the table keeps approach, benefit, cost/risk and recommendation columns |
| Main report body | Decision facts and security six questions, then model / Lean proof, scoring, evidence and supporting source documents | `decision.md`, `meta.json` and available supporting case documents |
| Sticky side contents | Section links with scroll-spy highlighting and active-section indication | Actual rendered section ids, derived at render time |
| Source links | Relative links back to `decision.md` and other local Markdown files | Rewritten for `--case-dir` or repository reports |

The order is a gate, not a preference: a recommendation buried after the model
or scoring section is rejected. The highlighted comparison row is derived from
the unique recommended row and the recommendation's option id (for example an
O0/O1/O2 value quoted from `decision.md`) — the template and renderer never
choose or hard-code a particular option id as the winner.

## Presentation features

- Dark hero and figures/code windows, light paper-card body, readable typography
  and print-safe colors; uses system fonts only.
- Top reading-progress bar, back-to-top control, sticky side table of contents
  with a `requestAnimationFrame`-throttled scroll-position scroll-spy and
  accessible `aria-current` state.
- The Hero's evidence chips and four quick-figure tiles are native
  buttons/links that jump to the parsed recommendation, comparison rows or
  named claims (such as “未覆盖”), then mark the landing target; motion is
  disabled under `prefers-reduced-motion`. Read-only metadata chips are plain
  spans, never fake buttons.
- The conclusion is rendered once as a source-derived verdict and repeated in
  the Hero; both copies are plain-text equal to the parsed conclusion. The
  plain-language option cards and the table's highlighted recommended row are
  generated from the same parsed option rows, so neither can drift from
  `decision.md`.
- Horizontally scrollable `.tbl-wrap` regions for dense comparison tables so
  cells are never crushed; the recommended row has an explicit visual and
  textual marker derived from data.
- Responsive breakpoints: the side contents moves out of the reading column and
  tables scroll on narrow screens; code wraps without forcing page overflow.
- Print/export: A4 page margins, print chrome is hidden, the dark Hero prints as
  ink on white, table/figure/recommended-row colors are preserved readably,
  collapsed evidence folds expand before printing, tables expand to paper width
  with fixed bounded columns, code/ASCII diagrams wrap, and rows avoid awkward
  page breaks. A visible “打印 / 导出 PDF” button calls the browser's print
  dialog; no network export service is involved.
- Print, narrow-screen, code-window, table and recommendation-row styles are
  part of the template invariant checked by `scripts/check_report_html.py`.

## Render and validate

After `decision.md` is final, **HTML is generated automatically** — do not ask
the user whether they want it:

```bash
# From the repository root; also renders/refreshes html/index.html and validates it
./scripts/check.sh --case cases/<case>

# Manual route; HTML delivery itself is mandatory and must pass strict validation
python3 scripts/render_case_report.py --case-dir cases/<case>
python3 scripts/render_case_report.py --check --case-dir cases/<case>
python3 scripts/check_report_html.py --case-dir cases/<case>

# Repository gallery and guard regression tests
python3 scripts/render_case_report.py
python3 scripts/render_case_report.py --check
python3 scripts/check_report_html.py
python3 scripts/check_report_html.py --self-test
```

`check.sh --case` runs the renderer only after the case contract/budget checks
show that the decision is final; it creates a missing `html/index.html`,
refreshes a stale one when documents, `meta.json` or this template changed, then
checks freshness and runs the strict HTML validator. Any rendering or validation
failure exits non-zero. The HTML validator checks structure, data derivation,
recommendation consistency, strict reading order, all six plain-language blocks,
interactive Hero controls, the isolated verdict box, option cards before the
table, offline self-containment and absence of internal/legacy template content.
Its `--self-test` mutates the real CSS and report in memory: it drops the dark
verdict/card styling, breaks chip or quick-figure navigation, mixes prose into
the verdict box, removes or reorders the option cards, fabricates a card's copy,
and mislabels the recommended card. There is no legacy gallery exemption.

## Files and extension points

| File | Purpose |
| --- | --- |
| `case-report.css` | The single source for report styling; inlined into rendered pages |
| `README.md` | This contract and workflow description |
| `scripts/render_case_report.py` | Parses source documents/meta and lays out all HTML; supports `--case-dir`, `--out`, `--check` |
| `scripts/check_report_html.py` | Strict structural/content/regression validator; `--case-dir`, `--report`, `--self-test` |

To change the visual system, edit `case-report.css` (and, when structure
changes, update both the renderer and validator together), then re-render the
gallery and verify. Do not paste company names, internal systems, real internal
reports, personal data or non-public paths into this directory. Demos, if added
in future, must use public generic data only.

## License

MIT, same as the parent repository.
