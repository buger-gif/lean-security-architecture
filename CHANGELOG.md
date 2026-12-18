# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- **通用 HTML 决策报告改版：** `scripts/render_case_report.py` 与 `assets/templates/report/case-report.css` 换成深色 Hero、浅色纸卡正文的单文件报告。Hero 的推荐结论、强度边界与速览数字从 `decision.md` 的人话结论块/`meta.json` 提取，证据 chips 与四格速览可跳转到解析出的推荐、选项行或声明；首个正文区先给独立的深色 `.verdict-box` 推荐结论，再由同一份选项源文生成 `.opt-card` 人话卡片与五列对比表（做法/收益/代价风险/推荐），随后保留完整六块，之后才进入六问、模型/Lean/评分、证据；推荐行与推荐卡片高亮由唯一推荐行与结论中的 O 编号共同推导，不写死 O2。
- **HTML 默认自动交付：** `decision.md` 定稿后，`scripts/check.sh --case <case>` 自动渲染或刷新 `<case>/html/index.html` 并执行严格校验；缺文件自动创建、过期自动重渲染，渲染/校验失败退出非零，不再询问是否生成。`SKILL.md`、工作流、方法、清单、模板注释、脚手架与 README（中英文）同步。
- **旧模板与内部示例退役：** 删除 `assets/templates/report/` 下三套内部 demo（cockpit/dossier/workbench）、`report-data.js`、旧 `index.html` 与截图，README 改写为通用模板契约；公开 `examples/*/decision.md` 补齐六块人话版，`reports/*.html` 与 `reports/index.html` 用新模板重渲染。`dist/` 历史发布物不在本次改动范围内（未发布）。

### Added

- **新报告机器门：** `first_look.py`/`check_proposal.py` 要求选项对比按做法、收益、代价风险、推荐四要素呈现并校验推荐与强度边界；`check_report_html.py` 以新布局不变量替换旧工作台断言，并新增 Hero 数据来源、可交互 chips/速览、独立结论框、逐行同源的选项卡片、阅读顺序、推荐高亮、内联脚本与旧模板回归自检；移除 `--legacy-gallery` 豁免。
- **自动交付行为回归：** 新增 `tests/run_report_delivery_tests.py`（并接入 `check.sh` 的 `report_delivery_tests` 步骤）：用临时 light 案例验证缺失 HTML 自动生成、过期 HTML 自动刷新、渲染失败使整次门禁非零退出；测试不修改工作树。

### Fixed

- **CI 回归修复：** 六份公开示例的人话先行区块补齐 Markdown 标题/表格空行；`mcp-delegation-grant` 的结论状态与机器行前移到标题下方，继续通过自适应保证的顶块校验；full 模板的选项占位符改用全角括号，新建 plain case 的占位表与推荐结论不再被 HTML 清洗误判为空，`new_case.py` → `check_case.py` 脚手架冒烟恢复通过。

## [0.10.0] - 2026-12-17

### Added

- **人话先行硬门（真实使用反馈 2026-12-16）：** 安全方案/选型报告的第一屏必须先说大白话——产品要做什么（需求来源 PRD/链接/章节）、一句话威胁、必须满足的硬约束红线（逐条+来源，不过即淘汰、不得高分补偿）、方案成立前提（逐条+失效后果，缺数据标「假设分」+翻转条件）、各选项一句人话版、推荐结论与强度边界（模型级/未实机验证）；之后才放模型、Lean 定理、评分矩阵。新增 `scripts/first_look.py`（正文/`decision.md` 六块齐全、表头不算数据行、结论正文不得拿小标题充数的位置与内容检查，`--self-test` 20 个 Markdown/HTML 变异）；`check_proposal.py` 同样要求对话级回答前置六块；`check_case.py` 对 light/full 的 `decision.md` 都强制此门；`scripts/check.sh` 新增 `first_look` 步骤。
- **HTML 决策页首屏承载「先看这一页」：** `render_case_report.py` 自动识别 `## 先看这一页（人话版）`（含 `## 0 …` 等变体）并渲染为 `#panel-decision` 第一块 `.first-look`，显示在六问卡片/统计数字之前，不再只收标题含「解决」的 section 或把它丢到原文页；`check_report_html.py` 默认严格校验唯一 `.first-look`、位于决策页首位，并把渲染后的 h3 段落与表格行还原成 Markdown 后复用 `first_look.py` 逐段校验六块（小标题不算内容，仅表头不算数据行；缺失/缺段变异纳入自检）。历史 `reports/*.html` 样例无此节，仅 `--legacy-gallery` 的 gallery 校验豁免；`--report`/`--case-dir` 始终严格。
- **模板与文档同步：** 完整/轻量 `decision.md` 模板顶部加入六块 `## 先看这一页（人话版）`（带 H5 小游戏示例文字）；`SKILL.md`、`method.md` 新增 §15.0、`workflows.md` W0–W4、`decision-matrix-template.md`、`review-checklist.md`（G4-Q1 首问人话版，红旗新增对应项）、`README.md` 同步流程、门禁与从 Markdown 到 HTML 的用法；`decision-matrix-template.md` 开头直接给六块可填模板。
- **历史样例显式豁免（仅 `examples/`）：** 仓库自带的九个 `examples/` 决策页是改造前旧口径（无「先看这一页」，且已纳入报告篇幅预算），不伪造回填。`check_case.py` 新增 `--legacy-decision`，只允许对本仓库 `examples/` 下目录使用（其它路径退出码 2），CI 仅对历史样例传该参数；新建 full/light case 与 `cases/` 仍默认强制人话门。`README.md` / `README.en.md` 与 `SKILL.md` 已说明该边界。

## [0.9.0] - 2026-12-16

### Added

- **`scripts/check_proposal.py`: 对话级方案的选型门禁。** 用户直接要“出方案”时没有 case 目录，`check_case.py` 管不到；该脚本在回答文本上检查 W1/W3 的最小契约：≥3 个机制不同候选（含 O0 基线）、硬约束先于评分、≥3 个比较维度、明确推荐 + ≥2 个落选原因、翻转条件、残余风险。`--self-test` 用单候选/缺翻转/缺残余风险三个变异断言能抓到；接进 `scripts/check.sh` 的 `proposal` 步骤。SKILL 新增「方案模式」默认动作（先发散再收敛、升格 case 的判据、反模式），workflows 新增 §2.0 对话级最小路径。
- **`tests/fixtures/proposal/` + `tests/run_proposal_tests.py`: 门禁快照。** 7 个真实形态样例（中文表、英文表、无外框表各 1 个；单候选、缺硬约束、缺翻转条件、缺残余风险各 1 个）在文件头用 `<!-- expect: pass|fail[: reason] -->` 声明期望；runner 断言退出码 **且** 失败原因对得上，避免“因为别的原因失败也算通过”。同时给检查器补两处真实形态：接受无外框的 GFM 表（`a | b` 也是合法行），并在判定前剥掉 HTML 注释（注释是给机器看的，不该满足任何条款）。接进 `scripts/check.sh` 的 `proposal_fixtures` 步骤。
- **`scripts/check_report_html.py`: browser-free report guard.** Checks the report
  template CSS invariants (`.board` must keep `min-width:0`/`min-height:0`/
  `overflow:hidden`/`display:flex`/`flex-direction:column`, `.board-scroll`
  `min-height:0`/`overflow:auto`, `.shell` height, `body.caseview` overflow),
  the `.shell > .board > (.board-head, .board-scroll#board-scroll,
  .board-foot)` nesting of `reports/*.html`, inline-CSS freshness against the
  template, and absence of external stylesheets/scripts. `--self-test` mutates
  the real template (drops `min-height:0`, drops `.board-scroll`) and asserts
  the checks fail. Wired into `scripts/check.sh` as the `report_html` step and
  into `scripts/check.sh --case` for rendered case reports.
- **`scripts/lean_env.py`: shared Lean toolchain resolver.** Reads
  `lean-toolchain`, then runs `$HOME/.elan/toolchains/<toolchain>/bin/lake`
  directly instead of trusting the elan shim on `PATH` (the shim can hang;
  measured 20s timeout vs 0.3s for the binary). Honours `LAKE_BIN`,
  `LEAN_TOOLCHAIN_BIN`, `LAKE`, `ELAN_HOME`, flags version mismatches, probes
  with timeouts, and emits actionable hints when nothing is usable.
- **Per-case HTML report (opt-in).** `scripts/new_case.py` now reserves an empty `html/` directory in every new case (full and `--light`), and `scripts/render_case_report.py --case-dir <case>` renders `<case>/html/index.html` with relative links back to the markdown sources, so one case can be read offline without the repository. The report is only generated after the user asks; `decision.md` stays the single source of truth, and the examples' `reports/` output is byte-identical.
- 九个示例案例的 HTML 工作台（`reports/`）：`scripts/render_case_report.py` 把 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/ops.md`、`lanes/governance.md` 等编成决策 / 权衡 / 旁路 / 治理 / 证据 / 原文六条阅读路径，GitHub Pages 随 push 发布；`--check` 在 CI 里拦住文档与页面漂移。

### Changed

- **“出方案”不再默认单方案。** 用户说“出个方案/设计/选型”时，skill 先给 ≥3 个机制不同的候选与选型决策，再给推荐；缺决策问题/硬约束/决策人时一次最多问 3 个问题并用默认假设推进。对话级产物是五段（决策问题/硬约束 → 候选表 → 矩阵 → 推荐与落选 → 翻转条件与残余风险），不可逆或要签字时再升格成完整 case。
- **Lean steps resolve the toolchain instead of requiring `lake` on `PATH`.**
  `scripts/check.sh`, `check_case.py`, `gen_axiom_audit.py` and
  `tests/run_negative.py` all go through `scripts/lean_env.py`; builds and
  axiom audits get explicit timeouts (`LEAN_BUILD_TIMEOUT` default 1800s,
  `LEAN_AUDIT_TIMEOUT` default 900s, probe 8–15s). `check.sh` gained an
  explicit `--lean` alias and a three-option hint (install elan / pin
  `LEAN_TOOLCHAIN_BIN` / `--no-lean`) instead of a bare "lake not found".
- **`--no-lean` no longer looks like a verified pass.** `check_case.py` prints
  a `WARN` for the skipped build and, when `lean/` exists, a two-line
  `WARNING: Lean build skipped (--no-lean): ... NOT compiled` after `OK`;
  `check.sh --case` warns when it falls back to a static-only case audit.
- **Case scaffold hints use absolute script paths.** `new_case.py` now prints
  `python3 <abs>/scripts/check_case.py --case <abs-case> [--lean]` plus the
  `source "$HOME/.elan/env"` / `LEAN_TOOLCHAIN_BIN` recipe, because relative
  paths break when run from a case directory.
- **Single source for theorem-pack data in the catalog.** The entry tables for
  `secarch-core`, the nine theory packs and the six adapter packs in
  `references/theorem-pack-catalog.md` are now generated from each pack's
  `pack-meta.lock.json` instead of being hand-maintained; the four scenario
  packs keep their curated grouping and are validated (entry ids and the
  "N 条" heading) against their locks. Regenerate with
  `python3 scripts/gen_pack_catalog.py --write`; `scripts/check.sh` now runs the
  check as a normal step, so hand edits fail CI. The migration also fixed stale
  rows the hand tables had accumulated (wrong canonicalization theorem names,
  `status` values standing in for `category` in the core table).
- **Single source for the retired S/A/B/C scale.**
  `references/certificate-template.md` no longer restates the grading table; it
  points to `references/method.md` §1.3 (definitions) and §15.1 (retirement
  into the internal evidence ledger). `decision_grade` remains a required
  `meta.json` field for `go`/`go-with-controls` cases.
- **Three-premise wording de-duplicated.** `references/theorem-pack-guide.md`
  §2.2 and §3.5 now point to `references/theorem-pack-format.md` §4.1 and
  `references/theorem-pack-correctness.md` §1.2 instead of restating the
  MechanismCorrect / ConfigMatches / ThreatModelCovers rule.
- **SKILL.md trimmed to 110 lines.** Removed self-referential meta lines,
  merged the trust-root and police-style-governance bullets, folded the
  limitations section into the non-goals paragraph, and reduced the grade
  bullet to a pointer.

### Fixed

- **Report page could not scroll (`.board` overflowed `.shell`).** With
  `body.caseview { overflow: hidden }`, the grid child `.board` kept its
  automatic `min-height`, so it grew to the content height (1234px) past
  `.shell` (1111px) at 2560×1167: the page was clipped by ~123px and
  `.board-scroll` never received a scrollable height. `.board` now sets
  `min-height:0` (and `overflow:hidden`, `flex-direction:column` with
  `.board-head { flex: none }`), so the board is bounded and the inner
  `.board-scroll` owns scrolling. `reports/*.html` were re-rendered and
  `check_report_html.py` now guards the invariant.
- **`assumptions.md` scaffold used placeholder-only `H1/H2/H3`.** The case
  template now registers six semantic assumptions (`H1 信任根与入口唯一性`,
  `H2 控制面写入不可伪造`, `H3 覆盖面与分母`, `H4 运行时配置生效态`,
  `H5 证据时效与采集口径`, `H6 工具链与复现环境`) with matching evidence,
  invalidation and mapping sections, so new cases start from checkable rows
  instead of being renamed by hand.

### Added

- `scripts/gen_pack_catalog.py` — generates or checks the catalog entry tables
  from pack locks (`--write` rewrites; default verifies) and is wired into
  `scripts/check.sh`.

## [0.8.1] - 2026-12-07

### Fixed

- **De-weaponized the `qwenwork-desktop-agent-security` attack lane**
  (`examples/qwenwork-desktop-agent-security/lanes/attack.md`). The lane is now a
  defensive verification checklist: it keeps the same vectors, models and
  cost estimates but replaces executable exfiltration commands, real-looking
  hosts and credentials with environment-variable placeholders and controlled
  test endpoints. The matching illustrative strings in `contract.lean`,
  `proof-certificate.md`, `threat-model.md` and the vector list were aligned.
  This removes a false-positive malware flag raised by an internal upload
  scanner while preserving the example's analytical content.

## [0.8.0] - 2026-12-07

### Added

- **Theorem pack: governance bound & reversibility** (`packs/theory/secarch-governance/`).
  New theory pack `SecarchGovernance` (1 entry, 16 theorems) proving that under
  mechanism correctness, config matching, and threat-model coverage, every
  reachable state in the attack closure keeps cumulative loss bounded by the
  total cap and can be undone back to the initial zero state. Companion theorems
  witness satisfiability (cost 5, caps 10/100) and discriminate both the cap gate
  and the undo register; the pack carries its lock and passes `check_packs.py`.
  Layer `governance` is registered in `theorem-taxonomy.md` §3.1; catalog, guides,
  README and `packs/SPEC.md` counts move to 20 packs / 169 entries / 1070 theorems.
- **Failure-class column in the threat-scenario overview**
  (`references/threat-scenarios.md` §0.1). The 12-scenario table now labels each
  scenario's dominant failure class (F1 unauthorized intrusion, F2 authorized
  abuse, F3 deceptive authorization, F4 unintended behavior) beside its entry and
  controls, with the column semantics pointing at the governance-assurance
  failure-class axis and loss-control chain.

## [0.7.0] - 2026-12-07

### Added

- **HTML review report templates** (`assets/templates/report/`).
  Three static, dependency-free reading modes over one `report-data.js`:
  a decision cockpit, an editorial dossier, and a review workbench, plus a
  selection index. The sample data is adapted from the public
  `examples/workbuddy-edition-security` case; it contains no internal
  identifiers or deployment details, and is explicitly illustrative rather
  than a live attestation. The templates document the data shape, ID
  cross-links, screenshot regeneration, and the fixed counts that must be
  updated when collections change.
- **Governance assurance reference** (`references/governance-assurance.md`).
  Adds a third assurance class beside proof-based and adversarial assurance:
  failure classes F1–F4 (unauthorized intrusion, authorized abuse, deceptive
  authorization such as phishing/fraud, unintended behavior), the seven-link
  loss-control chain (prevent → bound → detect → attribute → respond →
  compensate → improve), the institutional trust root, governance metrics, and
  claim limits. Wired into `method.md` §13/§17, `SKILL.md` round/logic lists,
  `lanes.md` §6.3/§6.4, threat scenarios, the decision and threat-model
  templates, review checklist G4-Q4 plus a new 20th item, certificate return
  condition 25, G4 criterion ⑰, `meta-schema.md` §4.1, and `report_metrics.py`
  (residual handling now requires 限损/发现 among governance words).

## [0.6.0] - 2026-12-06

### Added

- **Gate question card: methodology made reviewable** (`references/review-checklist.md` §0).
  Adds 16 first-principles questions (G0-Q1 … G4-Q4), each bound to an existing
  obligation/gate/field and to a default action when the reviewer cannot answer
  (stop / roll back / downgrade / record as deficit — reusing the §5 stop rules,
  no new state vocabulary). `review.md` gains a §3.0 answer table with evidence
  pointers, so "could not answer" is recorded rather than silently passed.
  `workflows.md` §2 gate exits, `method.md` §4.1 and the README/SKILL navigation
  now point at the card; it does not add new criteria or a second human-readable
  card. Light cases (no `review.md`) answer the same questions through the
  decision-page conclusion and the six screen questions.

- **Type1-no-model profile** (`references/workflows.md` §1.3.1): Type1 paths whose
  controls live in third-party platforms get a legal landing with an explicit
  model gap instead of skipped/faked modeling — unchanged 18-file contract,
  V1 recorded as `inconclusive`, `claim_status ≤ conditional`, `decision_grade ≤ B`,
  `decision ≤ pilot`, and a machine-enforced ceiling (no-Lean full case graded A/S
  is rejected by `check_case.py`).

- **Non-code anchors and S-grade spot checks**: first-party code still anchors on
  `commit SHA · path:lines · line hash`; third-party/platform controls anchor on a
  versioned config export / API object ID / contract clause / ticket with export
  date and SHA-256 (screenshots without version/date do not count, and such
  evidence tops out at E1). S-grade reviewers must re-run or re-export at least
  10% of evidence pointers and record the spot check in `review.md`
  (`references/review-checklist.md` §0 and independence rules; `method.md` §15.5.1 hard rule 1).

- **Question-card backfill and soft check**: the five new demos' `review.md` gain a
  §3.0 first-principles answer table; `scripts/check_case.py` prints a
  non-blocking WARN for legacy review records that predate the card.

- **Explicit `coverage.measured` on legacy examples** (`examples/qwenwork-desktop-agent-security`,
  `examples/workbuddy-edition-security`, `examples/k8s-admission`, `examples/tenant-isolation`).
  Formalizes the already-implied "not measured" state (no behavioral change), so repo-wide
  `coverage.py --check` no longer logs a missing-field INFO.

- **Evidence integrity refresh** (`examples/coding-agent-merge`, `examples/agent-memory-boundary`).
  Regenerated the merge evidence manifest (`sha256sum -c` passes) and re-froze the
  memory certificate §11 EV1–EV4 hashes + review freeze table after round-2 text
  edits; the old manifests no longer matched the shipped files.

- **Public example: WorkBuddy editions review** (`examples/workbuddy-edition-security/`).
  Model-level review of WorkBuddy desktop agent 5.12.3: the standard edition
  (local SBPL sandbox, local rules, no cloud inspection) and the enterprise
  edition (managed policy lock, three-scene runtime inspection, central audit).
  Includes a compiling Lean project (15 obligations, `propext` only), 13/19
  measured coverage, and an `env_tamper_disables_runtime` counterexample showing
  the enterprise increments share one "managed config is trustworthy" assumption.
  Decision page uses the current v2 format. Provenance and scope are stated in
  the example README; it is a design review, not a penetration test or
  certification.

- **Public example: QwenWork three editions review**
  (`examples/qwenwork-desktop-agent-security/`). Model-level review of QwenWork
  desktop agent 2.4.4: the personal edition (local toggles + two built-in
  rules), the enterprise standard edition (central toggles + enforced QXC +
  three log types), and the enterprise ultimate edition (custom Starlark,
  sensitive-data rules, trusted devices, Hooks, AI logs). Includes a compiling
  Lean project (16 obligations, `propext` only), 14/18 measured coverage, and
  an E1 code observation that the standard schema strips custom rules, with
  `standard_ignores_custom` proving only the decision-layer consequence;
  `qxc_shape_auto_exfil` (workspace read + open egress) and `hook_error_allows` /
  `review_timeout_allows` (fail-open) as model-level counterexamples. Decision is `go-with-controls`, not
  "ultimate is safer". Provenance and scope are stated in the example README;
  it is a design review, not a penetration test or certification.

- **Public examples: five new authorization/delegation cases**
  (`examples/mcp-delegation-grant/`, `examples/browser-agent-session/`,
  `examples/nonhuman-identity-oidc/`, `examples/coding-agent-merge/`,
  `examples/agent-memory-boundary/`). Each ships a compiling Lean project, an
  adaptive claim set with evidence ladders and bypass costs, a coverage vector
  list, and a v2 decision page; all are honest about uncovered vectors and
  self-reported evidence. Outcomes: browser-session, OIDC and memory-boundary
  are `go-with-controls` grade A; MCP-delegation and coding-agent-merge are
  `pilot` grade B (B never authorizes a `go`). The cases are reviews, not
  penetration tests or certifications.

- **Threat-scenario library expanded to twelve scenarios**
  (`references/threat-scenarios.md`): adds MCP delegation, browser /
  computer-use agent sessions, non-human identity (CI/CD OIDC), coding-agent
  merge/deploy, and agent-memory boundary, each with proven vs adversarial
  controls, bypass classes, telemetry floor, response targets and bounded
  acceptance.

- **Computer-use security research** (`references/computer-use-agents.md`):
  taxonomy of 12 products, 7 frameworks and 7 cloud-isolation/RBI offerings;
  the control-plane/execution-plane trust-boundary shift; nine attack surfaces
  with real incidents/CVEs; credential tiers and isolation-depth comparison;
  control matrix, red-team bypass list, telemetry/response/acceptance, three
  gates and procurement questions; evidence appendix A and unconfirmed appendix
  B with source URLs and dates.

- **Signed pack metadata**: every theorem pack under `packs/` now ships a
  machine-readable `pack-meta.lock.json` generated by
  `packs/scripts/gen_pack_lock.py` (19/19 packs, `--check` clean), closing the
  pre-release TODO in the theorem-pack docs. `secarch-scenario-parser-differential`'s
  `Pack.lean` now uses the same record-literal form as the other packs so the
  lock generator can read it.

### Changed

- `SKILL.md` is now a progressive-disclosure index (98 lines / 10.6 KB, down
  from 260 lines / 30 KB): a router table covering every reference, template,
  example and asset; the 30-second quick start; non-use cases; and a one-page
  execution spine. File contracts, lane modes, the W0–W5 walk-through and the
  nine decision-page hard rules moved to their existing sources
  (`workflows.md` §2/§6, `lanes.md`, `method.md` §15.5), with the hard rules
  consolidated in `method.md` §15.5.1 so the page loaded on every request stays
  an index rather than duplicated prose.

- `references/examples.md` now covers examples A–K (was A–F); README,
  README.en and SKILL.md links updated accordingly.

- CI now builds every `examples/*/lean` project, not only
  `examples/tenant-isolation`; the Lean job runs `check_case.py --lean` and the
  axiom audit for each shipped example, so non-compiling example proofs fail CI.

- `meta.coverage` now carries an explicit `measured` flag (schema and
  `coverage.py`); a missing flag counts as unmeasured, and grade `S` still
  requires measured 100% coverage with an empty `out_of_scope` list.
- `check_case.py` now rejects a `decision_grade` / `decision` combination that
  the method forbids (`S`→`go`; `A`→`go-with-controls`/`pilot`;
  `B`→`pilot`/`defer`; `C`→`no-go`) instead of only checking each dimension,
  and no longer flags comparison strings such as `<90%` as template
  placeholders.

### Fixed

- The case `proof-certificate.md` template linked to the glossary one
  directory too high for `cases/<id>/` and `examples/<id>/`; the relative path
  is now correct.

## [0.5.0] - 2026-12-06

### Added

- **Role-collision workshop**: new `references/role-collision.md` defines a
  two-round protocol (independent role ADRs, then cross-role collision),
  separates true conflicts from unowned gaps and consensus excess, and adds an
  owner-vacuum check plus control-point effectiveness questions. New
  `assets/templates/role-adr.md` and `assets/templates/collision.md`; W3 and G3
  now require canonical ownership, object-level authorization at the data
  layer, and expiring temporary exceptions.
- **Decision page v2**: `decision.md` is now a one-page decision (decision bar,
  six security questions, sections 1-6, appendices A-D) that does not show
  S/A/B/C; the nine hard rules require anchors (`commit SHA · path:line · line
  hash`), ranges on every status, a bypass denominator, machine-checkable
  conditions, a hash-bound sign-off list, priced trade-offs, an adversarial
  cost model, claim states with evidence ladders, and response numbers with
  bounded acceptance. New decision-page budget: 15 lines / 300 CJK first
  screen, 1500 CJK total (light: 15 / 200 / 900).
- **Adaptive assurance** (`references/adaptive-assurance.md`): claim states
  (`asserted`/`evidenced`/`independently_verified`/`certified`) with
  `valid_until`, `bypass_cost` (`floor`/`slope`/`half_life`), telemetry L1-L5,
  response MTTD/MTTC/rollback p90, and bounded acceptance (owner, limit,
  expiry <=12 months, compensating control, insurance net loss).
- **Threat-scenario library** (`references/threat-scenarios.md`): seven
  scenarios (browser click, office download, agent supply chain, context
  poisoning, server RCE, desktop token theft, lateral movement), each with
  proven and adversarial controls, bypass classes, telemetry floor, response
  targets and acceptance points; the library is a review checklist, not a
  coverage proof.

### Changed

- `meta.adaptive` and `assets/schemas/meta.schema.json` now carry claims,
  threat scenarios, response and acceptance; `check_case.py` enforces cost
  fields, empirical denominators, banned decision phrases, claim
  `valid_until` (future, <=5 years), acceptance expiry (<=366 days), and
  decision-page consistency with `meta.json`.
- `report_metrics.py` selects a light decision profile from sibling
  `meta.json` (200/900) and the full profile otherwise (300/1500).

### Fixed

- Corrected the no-Lean ceiling in `docs/hosts.md` to B (never A/S), removed
  the stale "as of 0.3.0" claim about a letter-free decision page, updated the
  README decision-page description, and aligned the `report_metrics.py`
  docstring with the enforced budgets.
- Removed S/A/B/C labels from every external surface (README, SKILL, decision
  pages, decision briefs, review/ADR records, templates, legacy examples);
  `decision_grade` now lives only in `meta.json`, the proof certificate and
  `check_case.py` migration checks. Decision pages no longer carry it, and the
  light card keeps only `claim_status`/`decision`/`deficit` in section 5.
- Documented that `examples/tenant-isolation/decision.md` is a legacy 0.3.0
  page kept as a proof/audit-chain sample, without a grade on the page.

## [0.4.0] - 2026-12-05

Minor release: assurance modes, two new theory packs (identity binding, audit
integrity), and a fail-closed branch for the mediation pack.

### Added

- **Assurance modes**: `secure` (default), `business-first` (short-lived token +
  one-time password only), and time-boxed `observe`. New
  `references/assurance-modes.md` defines interaction rules, the
  weakening/residual "approximately equal" derivation, acceptance fields, and
  review triggers; `references/method.md` §14, `SKILL.md`, the decision
  templates, and the review checklist now carry the mode fields.
- **`secarch-identity-binding`** (theory, 9 entries / 33 theorems, candidate):
  static factor, device, attestation, intent/channel, connection-level,
  TTL replay/monotonicity, and one-time-password replay/relay gaps, each with a
  satisfiable witness and a discrimination theorem.
- **`secarch-audit-integrity`** (theory, 3 entries / 18 theorems, candidate):
  a local log is self-consistent, a local rewrite is undetected, and an external
  anchor detects a rewrite. Cryptographic collision resistance is an explicit
  out-of-pack TCB assumption.
- **`secarch-mediation` failure branch** (4 new entries, now 10 entries /
  72 theorems): missing policy, PDP error, observe mode, and fail-open only by
  switch, with witnesses, discriminators, and mechanism/config companions.
- **P2 safety layers** extended with `identity-binding` and `audit-integrity`;
  taxonomy, pack format, SPEC layer enum, pack README, and the catalog now list
  19 packs / 168 entries / 1054 theorems.

### Fixed

- Markdown style: wrap bare URLs and normalise spacing across references and templates so the markdownlint CI gate passes.
- `packs/README.md`: duplicate phrase in the public-boundary paragraph.

## [0.3.0] - 2026-12-04

Major release: the Lean-native theorem-pack system (format v1.3), the SecurityArch scenario package, S/A/B/C decision grades, and the attention-budget decision report.

### Added

- **Decision-grade scale redefined: S / A / B / C.** The theoretical maximum is
  `A` (model-level, not verified in deployment); `S` is reserved for actual
  verification passed (`S` = implementation-level verification evidence, E2
  critical assumptions with at least one I≥I2 independent check, measured 100%
  coverage); `B` means not verified; `C` means refuted / excluded. Grade meanings and
  the allowed/forbidden wording are stated in `SKILL.md`, `references/method.md`
  §1.3, `references/glossary.md`, and `assets/schemas/meta.schema.json`.
- **A→S upgrade acceptance checklist**: `references/method.md` §1.5 defines the
  S1–S9 gates (truth, machine-check completeness, axiom cleanliness, measured
  100% coverage, real-world evidence with an I≥I2 independent check, non-author
  review, preconditions, implementation-level verification, decision and report
  consistency). The proof certificate §13.1 and `decision.md` §3 ship the
  checklist with current status, evidence pointer/rerun command, owner, due
  date, and closing evidence so users can verify an upgrade item by item.
  Enforced by return condition 24 and the G4 review gate; `check_case.py` now
  rejects a certificate that omits §13.1 or §13.2.
- **Net-benefit gate and goal-achievement wording**: `references/method.md`
  §1.6 requires every conclusion report to compare the original threat path
  under the status quo O0 with the proposed design and to state the net benefit
  (positive / zero / negative). Zero or unproven benefit caps the grade at `B`
  and forces `decision` to `pilot`/`defer`; a control that leaves the primary
  threat path feasible cannot claim it is blocked. Unreachable goals are
  classified as structurally infeasible / not addressed / out of scope — only
  the first may be called "structurally infeasible", and grade letters must not
  be used for goal status. Reports carry the comparison in certificate §13.2
  and a one-line net-benefit statement in `decision.md` §3.
- **Report attention budget**: `decision.md` is a one-page decision report with
  a 30-second first screen (security six questions), option funnel, design
  sketch, P1–P7 gate strip, evidence index, and an implementer six-item table;
  the certificate §0 is machine fields + theorem digest + a six-category NIL
  ledger. `scripts/report_metrics.py --budget` enforces the limits (decision:
  15 first-screen lines / 200 CJK, 900 CJK total, ≥1 diagram, zero bare IDs;
  certificate §0: 25 lines / 400 CJK) and is wired into CI, `check.sh`, and
  `check.sh --case`. Added the security-six-questions model
  (`references/method.md` §13) and the "every count needs a technical phrase"
  rule (`§12`, return conditions 22–23): the first screen must name the trust
  anchor, the largest risk point, the containment plan (monitoring / mitigation
  / defence-in-depth / business acceptance, with acceptor and revisit date),
  the go/no-go conditions, and the flip trigger, and every number must name the
  technical point it refers to. Added required diagrams: §3.0 architecture /
  trust-boundary / numbered data-flow mermaid and §8.0 proof-structure mermaid.
- **Machine-checked documentation and release hygiene**: `validate_skill.py`
  now checks `CITATION.cff` and both READMEs against `SKILL.md`
  `metadata.version`; `check_case.py` (light mode) requires at least three
  mechanism-distinct options including `O0`; the release workflow fails when a
  tag does not match the skill version and runs the self-check before packaging;
  CI builds every shipped theorem pack; the PR template runs `check_case.py`
  with its `--case` flag.

- `packs/` — the standard theorem-pack system: `packs/core/` (the `secarch-core`
  pack), `packs/theory/` (six theory packs: isolation, mediation, capability,
  trust-boundary, hook, canonicalization), `packs/adapters/` (six adapter packs:
  container, k8s, gateway, identity, agentplugin, httpproxy) and
  `packs/scenarios/` (four scenario packs: multitenant-agent, gateway-authn,
  agent-plugin, parser-differential). Each pack is an independent Lean 4 project
  on the pinned toolchain, with a fixed dependency direction
  `scenarios → adapters → theory → core` and no Mathlib. The 17 landed packs
  (2026-12-04) carry 152 entries and 986 public theorems and pass
  `python3 packs/scripts/check_packs.py --all --skip-build` 17/17.
- `packs/SPEC.md` — the engineering and collaboration spec for `packs/`:
  directory ownership, naming, Lake layout, per-pack checklist, parallel write
  boundaries, and build gates. Field semantics, interface code, entry-theorem
  shape, lock/review/citation rules stay single-sourced in
  `references/theorem-pack-format.md`; SPEC links to it instead of restating it.
  `references/theorem-pack-format.md` §0.3 records the 2026-12 implementation
  calibration against the spec (TOML Lake files, lock coverage, `requires`
  shape-only validation, adapter/scenario theorem shapes, gate switches).
- `SecarchCore/Compat.lean` — capability/version-gate types: `Capability`,
  `Verdict` (`applicable` / `degraded` / `noGo`), `Verdict.and`, `overall`, and
  the monotonicity lemmas used when a scenario is gated below a version threshold.
- Theorem-pack format v1.3: `PremiseKind.primitiveAssumption`; `Premise.ifFalse`
  and `Premise.component`; `PremiseRef` (binder → premise id); `Entry.premises`,
  `satisfiableBy`, `discriminates`, `threatModel`, `requires`; and
  `PackMeta.excludes` for out-of-model content. All new fields have defaults, so
  v1.0 packs still compile.
- `pack-meta.lock.json` — per-pack machine lock: pack version, entries and
  statement hashes, theorem signatures, threat coverage, compat matrix, and the
  full-file hashes bound to the toolchain.
- `reviews/<entry-id>.md` — the eight-section review card: intent and formal
  statement (rendered from the lock, not hand-written), three-premise mapping,
  boundary checks, threat-vector table, premise necessity, version applicability,
  counterexample attempts, and non-author sign-off.
- Canonical citation string `<pack-id>@<pack-version>#<entry-id>` with the
  `citations.lock.json` consumption record (mechanism/config/versions/features/
  threat-model evidence and a max conclusion level).
- `references/theorem-pack-correctness.md` — the proof-theoretic status of the
  three premises and the definition of "correct under cited premises"; mismatch
  classes F1–F6 and threat-model criteria T1–T7; gates P0–P4; modelling red lines;
  threat coverage; version-gate semantics (below threshold ⇒ not applicable /
  degraded / no-go); an explicit honest-boundary section; a canonicalization /
  parser-differential modelling section (view agreement, cache-key
  canonicalization, CL/TE smuggling frames, matrix §13 verified-only gating);
  and a section on where adapter and scenario packs sit in the three-premise
  system (adapters register `MechanismCorrect` and prove `ConfigMatches`;
  scenarios prove `ThreatModelCovers` and end-to-end properties without
  inventing an `hCfg` binder).
- `references/theorem-pack-catalog.md` — the 17-pack catalog: id, Lean package
  name, version, layer, dependencies, entry/theorem counts, one-line scope,
  citation examples and a mermaid dependency diagram; all 17 packs landed on
  2026-12-04 (152 entries / 986 theorems), including the HTTP-proxy adapter and
  the parser-differential scenario.
- `references/theorem-pack-format.md` — upgraded to v1.3 with the pack layout,
  metadata single source of truth, `Compat.lean`, lock file, review cards,
  citation strings, the v1.0→v1.3 compatibility matrix, and the §0.3
  implementation calibration (actual field usage across the 17 packs, adapter
  vs scenario entry shapes, P0–P2 and `--skip-build`/`--static-only` semantics).
- `references/open-source-version-matrix.md` — the open-source baseline and
  capability-threshold matrix: §0 statistics (86 rows = 76 verified + 10 draft
  after merging §13), §5.1 capability-id prefixes (including the §13 parser
  differential prefixes), and §13 URI/HTTP parsing & canonicalization
  (nginx, Servlet/Tomcat/Spring, WSGI/Django/Flask/ASGI, Go, Node/httpd/HAProxy),
  used by `Compat.lean` and adapter selection.
- `references/theorem-pack-guide.md` — S0–S9 workflow, the dual-track rule (a
  theory pack ships only after ≥2 adapters consume it), adapter selection
  (baseline versions → capabilities → applicable/degraded/blocked), and the two
  cryptography rules (`primitiveAssumption`, two-algorithm `ConfigMatches`).
- `references/theorem-taxonomy.md` — registered extension layers `agent`,
  `plugin`, `language-runtime`, `proxy`, `crypto-protocol`, extension
  categories `cryptography` / `runtime-hooks`, and the 2026-12 additions:
  categories `canonicalization`, `request-routing`, `http-semantics`,
  `agent-security`, plus the package-level layer values
  (`core` / `proxy` / `adapter` / `scenario` and the mechanism-line names) and
  the known registered-slug deviations.
- `assets/templates/lean-theorem-pack/` — upgraded to the v1.3 fields as a
  self-contained teaching pack (2 entries, 5 audited theorems including
  nonvacuity and discrimination witnesses), documenting both usages: copy the
  template for a standalone pack, or alias the shared `Standard` inside `packs/`;
  the README also explains the adapter shape (`Compat.lean` +
  `ConfigMatches`, no in-tree copy) without changing the buildable theory pack.
- `assets/lean/SecurityArch/` — a scenario package covering tenant isolation,
  K8s admission/escape, microservices, zero-trust access, device-bound proof,
  legacy fail-open paths, object storage, and OSS public exposure: 15
  theorem-bearing modules with 220 theorems at release. It is built by
  `lake build` and audited by `Audit.lean`; `references/lean-landscape.md` maps
  the external Lean security assets it draws on.
- Lightweight contract for reversible (Type 2) decisions: `new_case.py --light`
  produces just `meta.json` + `decision.md`, and `check_case.py` validates the
  2-file contract (six headings, O0 baseline, decision matrix, three dimensions,
  no `proved`/`S`; grade `A` is allowed only with reusable theorem/evidence).
  Quickstarts are light-first.
- `packs/scripts/` — pack gates: `check_packs.py` (P0 build/axiom audit,
  P0.5 theorem fact check and lock signature drift, P1 entry structure,
  P2 companion evidence; `--pack`/`--all`, `--skip-build`, `--static-only`,
  `--json`) and `gen_pack_lock.py`; root `scripts/check_packs.py` forwards to
  the pack script, `scripts/check.sh` runs `--all` (or `--static-only` under
  `--no-lean`), and root Makefile targets `pack-check PACK=...` /
  `pack-check-all` are provided.

### Changed

- Migrated both shipped examples to the new report shape. Each `decision.md`
  is a one-page report (13-line first screen, 2 mermaid diagrams, zero bare
  IDs, 789–894 CJK in total) and each certificate has the machine-field §0 +
  `0.3` NIL + §3.0/§8.0 diagrams. `check_case.py` stays green
  (tenant-isolation 36 checks, k8s-admission 32 checks).
- Trimmed the remaining contract templates without touching any section
  heading: 618 → 451 lines (−27.0%), 319 → 225 placeholders (−29.5%),
  reader-visible CJK 3554 → 3162 (−11.0%). A generated full case still passes
  `check_case.py` (31 checks) and a generated light case passes 24 checks.
- Unified the certificate conclusion-layer numbering: the spec now labels the
  layer as `§0.1` structured fields, `§0.2` theorem digest, `§0.3` NIL,
  `§0.4` first-screen bans, `§0.5` attention budget, matching the certificate
  template and the `§0.3` references used by the review checklist, so they no
  longer collide with `method.md` §1.5/§1.6.
- Unified the option-count wording: "at least 3 mechanism-distinct options
  including the O0 baseline" everywhere (G1, light contract, decision-matrix
  template, `docs/release-checklist.md`); G4 was counted as 12 items in the
  prior release, and 0.3.0 expands it to 18 items in `SKILL.md` and
  `references/workflows.md`, with `references/review-checklist.md` documented
  as the expanded checklist.
- Fixed pre-existing release-gate failures: version synced to 0.3.0 across
  `SKILL.md`, `.claude-plugin/marketplace.json`, `CITATION.cff`, `SECURITY.md`,
  and both READMEs; two broken internal references replaced with resolvable
  targets (including the `README.md#模型边界与非目标` anchor); one personal
  absolute path in a pack README made relative; stale theorem counts replaced
  by the machine-checked statement (141 theorem/lemma in `assets/lean`,
  `SecurityArch` 6 theorem-bearing modules / 68 theorems; current values are
  whatever `python3 scripts/gen_axiom_audit.py --check` prints).

- `SKILL.md` and the READMEs describe format v1.3 and route to the theorem
  packs and the correctness gates; the CLIs no longer expose draft/`--full`
  variants (P3 semantic review is a human sign-off, not a CLI switch).
- Moved single-design Lean models (zero-trust rebuild, fail-open paths,
  gateway path identity) out of the skill's shared `assets/lean` into their
  own design packages. The skill keeps six reusable scenarios (141
  theorem/lemma across `assets/lean`); per-design theorems no longer enter
  the public case or theorem-pack content.
- The default README is now Simplified Chinese (`README.md`); the English
  translation moved to `README.en.md`. Both stay in sync and are link-checked.
- `check_case.py` now enforces semantic consistency: `proved` requires Lean,
  grade `S` requires measured 100% coverage with no out-of-scope vectors,
  `refuted` requires grade `C` and a `no-go`/`defer` decision, and cases without
  Lean cannot be graded `S`/`A`. Empty files and conclusion cards placed after
  section 1 are rejected; `--lean` fails with an actionable message when Lean
  is not installed.
- `gen_axiom_audit.py` now parses `#print axioms` output, enforces the axiom
  whitelist, forbids `sorry`/`admit`/`axiom`/`#eval`/`IO` in sources, accepts
  Lean identifiers containing `?`/`!` (for example `allow?_eq_core`), and
  records theorem statements in `assets/lean/statements.lock` so silently
  weakened statements fail the audit. The audit runs on the kit and on every
  example/case Lean project.
- `check.sh --full` snapshots protected files before and after Lean builds to
  detect build-time tampering, and keeps scanning secrets inside fenced code.
- `coverage.py` pins the shipped vector inventory by SHA-256 and rejects `A`
  for unmeasured or partially covered decisions.
- `build_release.py` requires a clean tracked tree, uses `git ls-files` as the
  archive manifest, and refuses symlinks and credential-like files.
- Documentation: unified the three result dimensions (`claim_status`,
  `decision`, `deficit`), defined the decision-grade scale as S/A/B/C
  rather than truth values, fixed Type 1/Type 2 semantics, removed layer
  letters that collided with proof strength L0–L3, and rewrote the
  tenant-isolation certificate's five obligations.
- `SKILL.md` gained an "AI-native usage principles" section: the workflow is a
  default path, not a mandatory pipeline; agents scale it to the decision's
  reversibility and risk, and hard gates only guard outward security claims.
- Install docs no longer assume a single host path: per-host matrix, archive
  install, upgrade/uninstall steps, and a release-time maintainer-handle gate.

### Fixed

- `check.sh --no-lean` now runs the theorem-pack gate in a new
  `check_packs.py --static-only` mode (toolchain pin, forbidden-construct
  scan, P1/P2 entry structure, lock-file format; no `lake` or build
  artifacts needed). The packs step used to be unreachable in `--no-lean`,
  so pack shape was only checked during a full Lean build.
- `validate_skill.py` now rejects internal design-record paths and design
  numbers in shipped text; `tests/run_security_tests.py` covers the rule.
- `check.sh` validates `assets/templates/lean-theorem-pack` as well, so every
  pack scaffolded from the template starts from a passing checker.

### Planned

- Host adapters verified for Claude Code, Codex, and Cursor (only DSH is
  verified end to end as of 0.3.0).
- Windows support: scripts are POSIX-shell based and untested on Windows; use
  WSL, git-bash, or run the Python scripts directly.
- Code binding (refinement/DRT) to move model evidence from L2 to L3.
- Policy translators for common engines (Cedar, OPA/Rego) that map model
  predicates to enforceable configuration.
- Package the theorem packs as standalone tagged releases and migrate the TOML
  reference implementation (`os-sec-theorem-pack` 0.3.0) to the Lean-native
  format: fix the three model-level entries mislabeled `machine-checked`, add
  `#print axioms` coverage, and generate counts from the Lean build instead of
  prose.

## [0.1.0] - 2026-12-04

Initial public release.

### Added

- `SKILL.md` — the Agent Skill entry point: scope, inputs/outputs, W0–W5
  workflow, G0–G4 gates, A–D conclusion levels, and file routing.
- `references/` — workflow details, five-line verification lanes, proof
  method, certificate template, review checklist, decision matrix, business
  rules, and Lean patterns.
- `assets/lean/` — a self-contained, dependency-free Lean 4 (v4.36.0) model
  of architectural invariants (`Contract.lean`), business rules
  (`BusinessRules.lean`) and an axiom audit (`Audit.lean`).
- `assets/templates/case/` — case workspace templates (decision brief, threat
  model, assumptions, options, decision matrix, ADR, proof certificate,
  `meta.json`).
- `scripts/new_case.py` — scaffold a new case workspace.
- `scripts/check.sh` — repository self-check (Lean build, axiom audit,
  `sorry` scan, risky-path/secret scan, template and link checks).
- `scripts/check_case.py` — validate a generated case against the skill's
  file inventory and proof-certificate contract.
- `scripts/validate_skill.py`, `scripts/coverage.py`,
  `scripts/gen_axiom_audit.py`, `scripts/build_release.py` —
  frontmatter/link validation, coverage accounting against the shipped vector
  inventory, full axiom-audit generation, and a deterministic release archive.
- `assets/schemas/meta.schema.json` and `assets/vectors/k8s-escape.yaml` —
  machine-readable case metadata schema and the 18-vector escape inventory
  (6 modeled, 12 out of scope with reasons).
- `examples/tenant-isolation/` — a compiling 22-file example case: Lean proof,
  proof certificate, assumption ledger, decision record.
- `examples/k8s-admission/` — a plain-text 18-file example case with measured
  coverage (6/18) and compensating controls for the unmodeled vectors.
- `tests/run_negative.py` — negative tests proving the axiom audit and `sorry`
  scan fail closed.
- MIT license, contribution guide, security policy, code of conduct and CI.

[Unreleased]: https://github.com/buger-gif/lean-security-architecture/compare/v0.10.0...HEAD
[0.10.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.10.0
[0.9.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.9.0
[0.8.1]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.8.1
[0.8.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.8.0
[0.7.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.7.0
[0.6.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.6.0
[0.5.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.5.0
[0.4.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.4.0
[0.3.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.3.0
[0.1.0]: https://github.com/buger-gif/lean-security-architecture/releases/tag/v0.1.0
