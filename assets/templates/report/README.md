# HTML review report templates

Three static, dependency-free HTML reports over one data file. They present the
same review in three reading modes:

| File | Mode | Audience |
| --- | --- | --- |
| `demo-1-cockpit.html` | Decision cockpit — six questions, blockers, evidence, drawer | Review board / decision maker |
| `demo-2-dossier.html` | Editorial dossier — long-form, margin notes, proof appendix | Architect / archive reader |
| `demo-3-workbench.html` | Review workbench — rail, board, inspector, search | Live review session |

`index.html` is a selection page for the three modes.

Everything is inline CSS and vanilla JavaScript. No build step, no CDN, no
network calls. Open the files directly, or serve the directory with any static
file server.

## Quick start

1. Copy this directory into your own project (or keep it in the skill).
2. Edit `report-data.js`. It is a single `window.REPORT = { ... }` object; the
   three pages render from the same object.
3. Replace `shot-d1.png`, `shot-d2.png`, and `shot-d3.png` with screenshots of
   your own reports (the index page uses them as card images).
4. Open `index.html`, then open one of the three modes.

The sample data is adapted from the public
[`examples/workbuddy-edition-security`](../../../examples/workbuddy-edition-security)
case. It is illustrative only: it is **not** a live review, a deployment
attestation, or a statement that the sample system is secure.

## Data shape

`report-data.js` is intentionally plain data. The pages expect these top-level
keys:

| Key | Count in sample | Used by |
| --- | --- | --- |
| `case` | 1 object | all pages |
| `six` | 7 | cockpit, dossier |
| `issues` | 9 | all pages |
| `plan` | 12 | all pages |
| `files` | 7 | cockpit, dossier |
| `acceptance` | 6 | cockpit, dossier |
| `preconditions` | 6 | all pages |
| `components` / `boundaries` / `flows` | 7 / 4 / 8 | optional design scaffolding; not rendered by default |
| `assumptions` | 6 | cockpit, dossier, workbench |
| `pos` | 15 | cockpit, dossier, workbench |
| `variants` | 19 | cockpit, dossier, workbench |
| `reach` | 5 | cockpit, dossier, workbench |
| `counter` | 5 | cockpit, dossier |
| `evidence` | 6 | cockpit, dossier |
| `risks` | 6 | all pages |
| `triggers` | 6 | all pages |
| `audit` | string | cockpit, dossier |

Identifiers used across the pages:

- `issues`: `S1`, `S2`, …; `plan`: `C1`, `C2`, …; `preconditions`: `P1`, …;
  `pos`: `PO-WB-01`, …; `assumptions`: `A-WB-01`, …; `variants`: `V1`, …;
  `reach`: `N1`, …; `risks`: `R1`, …; `triggers`: `T01`, ….
- Cross-links are resolved by the `sixRel` / `relatedForIssue` tables in the
  page scripts and by the `A-WB-` / `PO-WB-` patterns. If you change ID prefixes,
  update those tables and patterns too.

Some counts are printed in the HTML chrome (tab badges, section subtitles,
"15/15", "19 variants", etc.) rather than derived from the data. When you change
the size of a collection, search the HTML for the old count and update it.

## What is intentionally fixed

The three pages share a layout and palette. The dossier uses a serif reading
column and appendix; the cockpit uses a dashboard and a right drawer; the
workbench uses a three-pane app shell. If you need a different visual system,
treat this directory as a starting point rather than a theme package.

## Case conclusion pages (generated)

`reports/` at the repository root turns every `examples/<case>/` package into a
self-contained HTML workbench. The markdown stays the single source of truth;
the generator only assembles and styles it:

```bash
python3 scripts/render_case_report.py          # write reports/
python3 scripts/render_case_report.py --check  # CI: fail if reports/ is stale
```

A single case renders in place, into the `html/` slot that `new_case.py` creates:

```bash
python3 scripts/render_case_report.py --case-dir cases/<case>          # -> cases/<case>/html/index.html
python3 scripts/render_case_report.py --case-dir cases/<case> --check  # fail if the page is stale
```

That mode rewrites links to relative paths back to the markdown files inside the
case, so the page works offline and outside the repository. It is opt-in: the
agent asks after `decision.md` is final and `check.sh --case` passes, and does
not generate the report by default.

Each page has six reading paths:

| Tab | Content |
| --- | --- |
| 决策 | 六问卡（决策、信任根、最大风险点、挡不住、会推翻、结论状态…），请批/决策人/复审/有效条件条，以及 `decision.md` 的 §1 |
| 权衡 | `decision.md` 的选项段，加上 `decision-matrix.md`（权重、评分、敏感性）与 `tradeoff.md` |
| 旁路 | `decision.md` 的三道门/旁路面，加上 `threat-model.md` 的滥用路径、向量映射、反例入口与未覆盖声明 |
| 治理 | `decision.md` 的退出、条件、签字，加上 `lanes/ops.md`、`lanes/governance.md`，以及 `review.md` 的未关闭事项与结论 |
| 证据 | `meta.json` 的覆盖与缺口账本，加上 `assumptions.md`、`proof-certificate.md` 与 `decision.md` 附录 |
| 原文 | `decision.md` 全文分节 |

Header fields are parsed from the leading blockquote or the `## 0` table —
case formats vary, so the generator maps synonyms such as 挡不住 / 会推翻 /
兜得住. Tables, callouts and figures render as-is; Mermaid fences are shown as
labelled source, not executed. Relative links inside the source docs are
rewritten to the GitHub repository (or to relative paths with `--case-dir`). `case-report.css` holds the shared style
and is inlined at build time. GitHub Pages publishes `reports/` on push to
`main` (`.github/workflows/pages.yml`).

## Screenshots

The card images are 1440×900 PNGs. To regenerate them with headless Chrome on
macOS:

```bash
cd assets/templates/report
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
for pair in "1 cockpit" "2 dossier" "3 workbench"; do
  set -- $pair
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars \
    --window-size=1440,900 --screenshot="shot-d$1.png" \
    "file://$(pwd)/demo-$1-$2.html"
done
```

Or take the screenshots in a normal browser at 1440×900. Keep the same aspect
ratio so the index cards crop cleanly.

## License

MIT, same as the parent repository.
