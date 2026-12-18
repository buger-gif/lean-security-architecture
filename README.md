# Lean 安全架构

[![CI](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml/badge.svg)](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-compatible-4B5563)](SKILL.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Lean](https://img.shields.io/badge/Lean-4.36.0-5E5086)](assets/lean/lean-toolchain)

中文是默认版本，英文版见 [README.en.md](README.en.md)；[SKILL.md](SKILL.md) 是给 Agent 的入口。

**安全架构评审真正缺的，不是又一个"更安全"的方案，而是能被人检查的结论。** 不变量停在 PPT 和口头承诺里，证明不写前提，评审无法复现，半年后没人说得清当初为什么放行。本项目把每个安全决策做成一个可检查、可复现、可被推翻的 case：显式模型、机器检查的 Lean 4 论证、假设账本、决策记录。

> **[在线看结论](https://buger-gif.github.io/lean-security-architecture/)** · [English](README.en.md) · [Skill 定义](SKILL.md) · [变更日志](CHANGELOG.md) · [宿主支持](docs/hosts.md)
>
> 九个示例案例都配有新版 HTML 决策报告：打开即是深色 Hero 的推荐结论、强度边界/前提与数据化速览，紧接着是各选项对比（做法、收益、代价/风险、推荐与否）与完整人话六块，再往下读安全六问、模型证明、Lean、评分与证据。深色代码图、浅色纸卡、吸顶目录+滚动高亮、阅读进度、回到顶部、横向滚动表格与推荐行高亮、打印/导出、移动端适配；单文件零外链，离线可直接打开 `reports/index.html`。内容只排版自各案例的决策文档与 meta，md 是唯一事实来源。

## 它解决什么问题

安全架构评审常见的四种失败。本仓库不给流程承诺，给的是可以打开来查的产物。

| 失败现场 | 本仓库的替代物 |
|---|---|
| 结论是一页 PPT："讨论过了，没问题" | case 文件里有 claim_status、decision、deficit（缺口）和证明书，结论可被证伪 |
| 口头的"不变量"（如"跨租户写不可能"）从未被检查，或只靠测试 | Lean 4 模型 + CI 编译 + 公理审计 + 非空虚 witness（见证） |
| 给了证明，但不写成立的前提 | 10 列假设账本：owner、证据等级、有效期、缺失后果 |
| 评审无法复现，也无法质疑 | case 记录选项、门禁、各验证线结论、证据指针和实际执行的命令 |

产出的不是"总体可控"四个字，而是一个能回答四个问题的目录：**凭什么、依赖哪些前提、覆盖到哪里、什么情况下作废。**

一个真实的使用：WorkBuddy 企业版表面上多买了"托管策略 + 云端检测 + 中央审计"。模型化之后，它的全部增量都依赖"CLI 读到的托管配置可信"，而这条假设被 Lean 反例 `env_tamper_disables_runtime` 反驳，于是结论不是"企业版更安全"，而是 `go-with-controls`（见 [examples/workbuddy-edition-security/](examples/workbuddy-edition-security/README.md)）。

## 方法：先分类，再决定能主张什么

安全结论的上限由**危害类型**决定，不由证明写得多深决定。按 F1–F4 分类：

| 失败类 | 典型场景 | 模型内能证什么（结论上限） | 信任根 |
|---|---|---|---|
| **F1 未授权侵入** | 越权、绕过边界、提权 | 某类访问不可达：`proved`，但只到模型，实现未绑定 | 机制：密码学 + 引用监控 |
| **F2 授权内滥用** | 内部人、合法账号批量导出、爬取、越权查看 | 只能证"效应有界、高风险动作需分离"；不得 `proved`，整体最高 `conditional` | 制度：业务规则 + 风控 + 审计 + 法律 |
| **F3 欺骗性授权** | 钓鱼、账号接管、支付欺诈 | 只能证"通道分离、带外确认、动作绑定时效与范围"；不得 `proved`，最高 `conditional` | 制度：核验 + 证据 + 处置 + 损失承担 |
| **F4 非预期行为** | 误判、级联、配置错误、误操作 | 只能证"动作有界、可回滚、幂等"；不得 `proved`，最高 `conditional` | 工程纪律 + 演练 + 回滚 |

由此有三条硬规矩：

- **三类主张不能互相冒充**：证明型回答"路径是否可达"；对抗型回答"绕过一次多少钱、多久发现、谁接受残余"；治理型回答"损失最多多少、多久知道、能不能追、谁赔"。
- **信任根分两种**：F1 押在密码学与引用监控上；F2–F4 押在**制度四问**——规则可执行、证据可采信、处置可落地、损失可承担。后四问 Lean 证不了，只能进假设账本并带有效期。
- **治理场景按"警察式运营"写**（授权内滥用、欺诈、误操作）：不承诺"没有犯罪"，承诺"发案可报、案件可查、损失可追、处置可执行"。七环——预防/准入 → 限损 → 发现 → 归因 → 处置 → 救济 → 改进——缺一环就是断点，进 `deficit`；指标必须同时报发现、处置、损失，不报拦截数、规则数或"零事故"。

模型内证明和现实证据是两个条件：Lean 证"逻辑上不可能"，证据证"前提在现实成立"，缺一个都不能写 `proved`（[references/method.md](references/method.md) §2）。完整分类与治理判据见 [references/method.md](references/method.md) §17 与 [references/governance-assurance.md](references/governance-assurance.md)。

## 产出：一个 case 目录

生成出来的 case 是自包含目录（18 个文件，`--lean` 时 22 个），覆盖 W0–W5 的产物：

```text
cases/<case-id>/
├── meta.json、decision-brief.md、threat-model.md、assumptions.md
├── lanes/{logic,attack,evidence,ops,governance}.md
├── options/{O0-status-quo,O1-minimal,O2-target}/option-card.md
├── decision-matrix.md、tradeoff.md、adr.md、review.md
├── decision.md              # 1 页决策：决策条 + 六问 + ①问题②选项③三门④旁路⑤退出⑥签字
├── proof-certificate.md     # 固定 14 节；§0 机器字段 + 定理速览在最前
└── lean/                    # 仅 --lean：lakefile.toml、lean-toolchain、Contract.lean、Proof.lean
```

生成物是带占位符的模板；脚手架会替换 case id、标题、owner 和日期，case 校验器会拒绝残留的双花括号占位符。完整文件契约见 [references/workflows.md](references/workflows.md) §6、[references/meta-schema.md](references/meta-schema.md) 与 [assets/templates/case/](assets/templates/case/)，入口索引见 [SKILL.md](SKILL.md)。

## 诚实定位

- **证据上限 L2（模型级）。** Lean 模型没有与生产代码绑定：没有 refinement 证明，也没有差分随机测试（DRT）。L3 不在范围内。
- **不是认证、不是审计意见、不是合规结论。** 它不证明系统安全，只产出模型级证据，并如实写明假设与覆盖范围。
- **无担保。** 仓库提供的是方法和一个小规模可检查的模型；结论成立与否取决于模型是否忠实、假设是否为真。

本仓库会主张的句式只有一种：*在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n；结论状态 evidenced（未实机验证）。* 旧档位只作内部台账与旧 case 迁移，不写进对外主张。

### 结论口径

对外结论只写：`claim_status`（真值）+ `decision`（行动）+ 结论状态与证据阶梯（`asserted / evidenced / independently_verified / certified`），再附有效至、未覆盖 k/N、最便宜绕过成本/半衰期、响应 p90 与接受记录。

`decision_grade` 是 0.3.0 遗留的内部证据台账，只存在于 `meta.json`、证明书与旧 case 的迁移字段，不进入决策页、对外汇报或审批材料；定义与迁移见 `references/method.md` §1.3–§1.6。净收益单独把关（§1.6），与台账档位无关。

## 安装

skill 就是根目录含 `SKILL.md` 的目录。安装等于把整个仓库复制进宿主 skills 目录；不要只复制 `SKILL.md`，因为 `references/`、`assets/`、`scripts/` 都是 skill 的一部分。

**维护者链接。** clone 与徽章链接指向 `github.com/buger-gif/lean-security-architecture`；fork 或镜像发布前，请把维护者账号替换到中英 README、`SKILL.md`、`CHANGELOG.md`、`CITATION.cff`、`.claude-plugin/marketplace.json`、`.github/CODEOWNERS` 与 issue 模板；门禁见 [docs/release-checklist.md](docs/release-checklist.md)。

| 宿主 | 用户级目录 | 项目级目录 | 状态 |
|---|---|---|---|
| DeepSeek Harness（DSH） | `~/.dsh/skills/` | `.dsh/skills/` | Verified（已端到端验证） |
| Claude Code | `~/.claude/skills/` | `.claude/skills/` | Expected to work（预期可用，未端到端验证） |
| Codex | 你所安装版本的 skills 目录，或在 `AGENTS.md` 中引用本 `SKILL.md` | 同左 | Expected to work |
| Cursor | `.cursor/skills/`（宿主支持时），否则把 `SKILL.md` 加入 `.cursor/rules` | 同左 | Expected to work |
| Gemini CLI | 你所安装版本的 skills 目录，或在 `GEMINI.md` 中引用 | 同左 | Expected to work |
| Copilot / OpenCode / 其他 Agent | 无原生 skill 加载：在 Agent 指令文件（如 `AGENTS.md`）加一行指向 `SKILL.md` | 同左 | Generic（通用方式） |

状态含义：**Verified** = 本次发布准备中端到端跑过；**Expected to work** = 遵循同样的目录 + `SKILL.md` 约定，但这里没有端到端测试；**Generic** = 无原生加载。细节与限制见 [docs/hosts.md](docs/hosts.md)。

用户级安装（以 DSH 为例，把目标目录换成你的宿主）：

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p ~/.dsh/skills
cp -R lean-security-architecture ~/.dsh/skills/
```

项目级安装（团队或流水线需要固定某个版本时推荐）：

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p .claude/skills
cp -R lean-security-architecture .claude/skills/
```

归档包安装（skill 目录里不带 git 历史）：

```bash
# 从 releases 页下载 lean-security-architecture-0.10.0.zip 与 SHA256SUMS 并校验
shasum -a 256 -c SHA256SUMS
mkdir -p ~/.dsh/skills
unzip -q lean-security-architecture-0.10.0.zip -d ~/.dsh/skills/
```

升级：按新版本重跑安装命令（先删旧目录，或让 `cp -R` 合并后删掉不再需要的旧文件），
并阅读 `CHANGELOG.md` 的破坏性变更；需要可复现时按项目锁定一个版本。
卸载：删除 skill 目录即可（`rm -rf ~/.dsh/skills/lean-security-architecture`），
不会在目录外安装任何东西。

如果是从 `git clone` 安装，可删除 skills 目录中的 `.git/` 以节省空间并避免把仓库内部
信息暴露给宿主。

部分宿主也支持第三方安装器（`npx skills add buger-gif/lean-security-architecture`）；该路径本仓库未验证。

验证安装：宿主把 `lean-security-architecture` 列为可用 skill，且该 skill 目录根下同时存在 `SKILL.md`、`references/`、`assets/`、`scripts/`。

## 前置条件

| 依赖 | 用途 | 缺失后果 |
|---|---|---|
| Python 3.9+（CI：3.9 跑 Ubuntu 22.04，3.12 跑 ubuntu-latest） | case 脚手架、契约检查、覆盖率 | 脚本无法运行，只能手工读模板 |
| Lean 4.36.0 + elan（脚本自动定位 toolchain，shim 不必在 PATH） | 机器检查的模型（V1 验证线，L2 证据） | 用 `--no-lean`；结构仍被校验；没有可复用定理时最高只能到未验证档，引用已有机器检查定理可到理论最高档 |
| bash 3.2+ | `scripts/check.sh` | 逐个运行 Python 脚本 |
| git | 克隆、case 版本管理 | 改为下载压缩包 |

用 elan 安装 Lean（仓库在 `lean-toolchain` 中固定 `leanprover/lean4:v4.36.0`）：

```bash
curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
source "$HOME/.elan/env"
lean --version   # 4.36.0
```

首次 `lake build` 会下载固定版本的 toolchain，可能需要几分钟。本项目不依赖 mathlib。

**Lean 工具链是怎么被找到的（不必把 elan shim 放上 PATH）**

`scripts/check.sh`、`check_case.py`、`gen_axiom_audit.py`、`tests/run_negative.py` 共用 `scripts/lean_env.py` 解析工具链：先读 `lean-toolchain`（固定 `v4.36.0`），再直接执行 `$HOME/.elan/toolchains/<toolchain>/bin/lake`，最后才回退到 PATH 上的 `lake`。之所以绕过 shim：elan 的 shim 在下载/自更新时可能**挂住**（实测 `~/.elan/bin/lean --version` 20s 不返回，直连 toolchain 二进制 0.3s 返回 4.36.0）。所有探测/构建都带超时，不会静默卡死。

```bash
# 查看解析到了哪个工具链
python3 scripts/lean_env.py --request-dir assets/lean

# 手动指定（CI、非常规安装、或想固定到某个 toolchain 时）
export LEAN_TOOLCHAIN_BIN="$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin"
# 或只指定 lake
export LAKE_BIN="$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lake"

# 构建超时（秒，默认 lean build 1800 / axiom audit 900）
export LEAN_BUILD_TIMEOUT=3600
```

`lean-toolchain` 里的版本在已安装 toolchain 中找不到时，脚本会用最新已装版本并在输出里标 `[version mismatch]`；完全找不到时给出安装/指定路径/`--no-lean` 三种提示，而不是继续跑一个会失败的构建。

**`--lean` 与 `--no-lean` 的区别（不要被「假通过」骗到）**

- `./scripts/check.sh`（默认 `--lean`）会真的 `lake build` + `lake env lean Audit.lean`，证明/公理审计没通过就失败。
- `./scripts/check.sh --no-lean` 只做结构契约检查；有 `lean/` 的 case 仍会 PASS，但会显式打印 `WARNING: Lean build skipped (--no-lean): ... NOT compiled`。看到这条就说明**证明没有被验证**，别把它当验收结论。
- 从 case 目录里用相对路径调脚本会找不到文件；请从仓库根运行，或用绝对路径（`new_case.py` 打印的 next 命令就是绝对路径）。

## 快速开始（10 分钟）

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
cd lean-security-architecture

# 1) 可逆（Type2）决策默认：轻量 case（2 文件，不需要 Lean）
python3 scripts/new_case.py --id svc-mesh-pilot --title "Service mesh pilot" --owner architecture --out ./cases --light
./scripts/check.sh --case cases/svc-mesh-pilot --no-lean
python3 scripts/report_metrics.py cases/svc-mesh-pilot/decision.md --budget   # 首屏/全文注意力预算（含裸编号、信任根与不可解项处置检查）
python3 scripts/first_look.py --file cases/svc-mesh-pilot/decision.md          # 人话先行硬门：先看这一页六块齐全且在细节之前

# 2) 需要对抗验证时再升级完整契约（18 文件；加 Lean 为 22 文件）
python3 scripts/new_case.py --id tenant-isolation --title "Tenant-isolated object storage" --owner architecture --out ./cases
python3 scripts/new_case.py --id tenant-isolation-lean --title "Tenant-isolated object storage" --owner architecture --out ./cases --lean
(cd cases/tenant-isolation-lean/lean && lake build)
./scripts/check.sh --case cases/tenant-isolation   # 定稿后自动生成/刷新并严格校验 html/index.html

# 3) 仓库自检（不需要 Lean）
./scripts/check.sh --no-lean   # 含注意力预算 + 报告严格校验（render --check / check_report_html --self-test 等）
```

从 light 升级到 full（只有 Type2 可逆决策默认 light）：

- 决策跨信任边界，或涉及租户隔离/密钥/数据出境，或需要"任意执行序列"不变量 → Type1，不得用 light；
- 需要对抗验证：反例尝试、非作者评审，或任何 A/S "已证明"声称；
- 评审者必须审五线或 14 节证明书。

预期行为：

- 第 1 步打印 `created .../cases/svc-mesh-pilot` 与 `files: 2`（`meta.json` + `decision.md`；`meta.light=true`、`reversibility=type2`、`lean_proof=null`），其校验只检查轻量契约。light case 的 `claim_status` 只能是 `conditional`/`unknown`，不得声称实现级验证通过（有可复用定理/证据支撑最多到理论档）。模板 `decision.md` 自带 `## 先看这一页（人话版）`：产品需求+来源、一句话威胁、硬约束红线+来源、成立前提+失效后果（缺数据标假设分）、各选项一句人话版、推荐结论+强度边界；删除/只留占位/六块不全/排到模型或评分之后，`check_case.py` 与 `first_look.py` 都会拦下。替换示例文字为真实内容后才能交付。
- 第 2 步打印 `files: 18`，校验报告含文件清单、`meta.json` 字段与枚举、残留占位符、证明书 14 节标题；完整契约的 `decision.md` 同样必须通过首屏人话硬门。退出码 0 表示通过。
- 第 3 步校验 skill frontmatter、相对链接、模板与仓库结构；Lean 相关步骤跳过并给出安装提示。

没有 Lean 时：跳过 `lake build` 一行。case 仍可引用 `assets/lean/` 中已有的机器检查定理作为证据（可到理论最高档）；没有任何可复用定理时最高只能到未验证档。light case 同样遵守此上限。

## HTML 决策报告的验收

报告页的 CSS 由 `assets/templates/report/case-report.css` 内联进每个页面，所以**改 CSS 必然让所有已渲染页面 stale**，这是预期行为，不是漏检。改完按这个顺序验收：

```bash
python3 scripts/render_case_report.py            # 重新渲染 reports/*.html
python3 scripts/render_case_report.py --check    # 应为 "up to date (N files)"
python3 scripts/check_report_html.py --self-test # 新结构/数据驱动/读序/人话门/打印与滚动样式变异自检
python3 scripts/check_report_html.py             # 严格校验 reports/ 全部页面（无 legacy 豁免）
python3 scripts/first_look.py --self-test        # 人话先行硬门自检（Markdown/HTML 缺项、空表、缺强度与错序变异）
python3 scripts/check_proposal.py --self-test     # 对话级方案的选型契约（≥3 候选 + O0 + 落选 + 翻转 + 残余风险 + 人话前置）
python3 tests/run_proposal_tests.py               # 正面/反面样例快照（失败原因也必须对得上）
```

**定稿即交付 HTML**：`decision.md` 定稿后默认由 `./scripts/check.sh --case <case>` 自动运行 `scripts/render_case_report.py --case-dir <case>` 生成 `<case>/html/index.html`，再运行 `render_case_report.py --check --case-dir <case>` 与 `scripts/check_report_html.py --case-dir <case>`；不再询问“要不要生成 HTML”，也不默认留空。文件缺失自动创建，结论/meta/模板变化后自动刷新过期页；渲染或任一严格校验失败退出非零。也可在仓库中直接运行 `python3 scripts/render_case_report.py --case-dir <case>`，但对外交付前仍以严格校验通过为准。验收门在 `scripts/check.sh` 的 `--case` 路径中真实执行，不只是文档提醒。

新通用模板（`scripts/render_case_report.py` + `assets/templates/report/case-report.css`）：纯排版器只读取 `<case>/decision.md` 和 `meta.json`（支撑文档按需进入证据/原文区），不编造结论或数字。深色 Hero 提取文中推荐结论、强度边界/前提与速览数字/结论等级；证据 chips 与四格速览是原生按钮/链接，可直接跳到解析出的推荐、选项对比行或“未覆盖”等声明（只读元数据仍是不可点的 span，并尊重 `prefers-reduced-motion`）。正文第一个 `.first-look` 块先给独立的深色 `.verdict-box` 推荐结论，再给由同一份选项数据生成的 `.opt-card` 人话卡片与五列对比表（做法、收益、代价/风险、推荐与否），随后保留完整人话六块。推荐行与推荐卡片高亮由选项表唯一推荐与推荐结论的选项编号一致推导，不写死 O2；卡片做法与表格做法单元格来自同一源文，不另造文案；数据化速览由文档/meta 解析而来。正文还提供吸顶侧边目录与滚动高亮、顶部阅读进度条、回到顶部、深色 ASCII/代码窗、表格横向滚动、打印/导出（打印隐藏交互控件、展开内容、保留深色结论块、避免表格行截断）和窄屏响应式适配（760px 以下选项卡片单列）。生成的 HTML 单文件、内联 CSS/JS、无 CDN/外链、离线可开，内部链接用相对路径指回源 md。

严格门（`check_report_html.py --case-dir <case>` 与 `--report` 默认，无 legacy 豁免）：只认新模板结构（Hero、阅读进度、侧边 TOC、纸卡正文、代码窗/横向滚动表格/推荐行、打印与移动样式），旧 `.caseview/.shell/.board` 工作台必须被拒绝；Hero 必须包含解析出的推荐结论、强度边界/前提和数据化速览；正文第一个区块必须含选项对比与推荐结论，不能把结论/对比放到六问、模型或文末之后；推荐行必须来自唯一推荐/结论而非写死；再把 `.first-look` 的 h3、表格行和段落还原成 Markdown，复用 `first_look.py` 同一套六块规则逐段校验（产品需求/来源、一句话威胁、逐条硬约束+来源、逐条成立前提+失效后果/假设分、至少 3 个选项五列对比、推荐结论正文+强度边界；小标题本身不算内容，表头不算数据行）。另校验无外部资源依赖、无硬编码内部品牌/旧模板/固定推荐编号，模板、画廊和真实 case 一致。`--self-test` 会变异缺失/空表/结论后置/错误推荐行/过期 HTML/缺自动渲染门等并断言失败。

`check_case.py` 对新 full/light case、`cases/` 以及公开 `examples/` 全部强制人话先行门；九个公开示例已回填 `## 先看这一页（人话版）`，交付路径与 CI 不再传 `--legacy-decision`。该开关只为兼容历史审计脚本而保留：仅对仓库 `examples/` 内目录有效，用于新 case、`cases/` 或仓库外目录会被拒绝（退出码 2）；任何跳过它的输出都不是合规决策报告，不得用于 HTML 交付。

`check_report_html.py` 按新模板的真实不变量检查：CSS 必须有四格 Hero 速览、可交互 chip 的 hover/focus 反馈、深色 `.verdict-box`、选项卡片双列/窄屏单列、`.tbl-wrap` 横向滚动、推荐行与推荐卡片高亮、打印时隐藏交互控件并保留深色结论块；HTML 必须有从文档解析出的 Hero 结论/速览与可跳转的证据 chips、只允许“结论 kicker + verdict-text”的独立 `.verdict-box`、领先展示的 `.first-look`、先于表格且逐项对应源行的 `.opt-cards`、吸顶目录、阅读进度脚本、可键盘聚焦的对比/表格滚动容器，并把首块还原来复用 `first_look.py` 的规则。`--self-test` 会变异这些 CSS 与 HTML 结构（丢深色结论/卡片高亮、chips 或速览变成不可交互、结论框混入额外文案、卡片缺失/后置/自造做法/错标推荐、缺块、结论后置、硬编码 Hero、丢推荐高亮、丢脚本等）并断言失败。HTML 过期检查与「缺页/过期页自动生成」分别由 `render_case_report.py --check` 和 `tests/run_report_delivery_tests.py` 负责，后者会真实运行 `check.sh --case` 验证缺页自动生成、过期页自动刷新、渲染失败则门禁失败。

不要用 `tidy -q -e` 当验收：它对 UTF-8 中文会报大量 `invalid character code` 假阳性。要更严格的 HTML5 解析就用 `render_case_report.py --check` + `check_report_html.py`，或把 tidy 的已知假阳性单独记录（不要混进 CI 失败）。

**Python 环境**：脚本只用标准库（Python 3.9+）。如果机器上有多个虚拟环境（例如跨工作区共用的 `.venv`），先确认 `python3` 指向谁：`python3 -c 'import sys; print(sys.executable)'`。需要隔离时用 `python3 -m venv .venv && . .venv/bin/activate`，不要依赖 PATH 里碰巧命中的解释器。

## 工作流一览

六个阶段、五道门禁：W0 入口 → W1 选项 → W2 验证 → W3 收敛 → W4 决策与证明 → W5 变更复审；门禁不通过就退回上一阶段。

- **判据与产物**：各阶段产物与 G0–G4 门禁判据的唯一来源是 [references/workflows.md](references/workflows.md) §2（G4 含 S1–S9 升级清单与净收益门）；一页速查见 [SKILL.md](SKILL.md) 的执行主线。
- **W2 内部五条验证线**：V1 逻辑（Lean）、V2 攻击（反例）、V3 证据（配置、遥测、第三方）、V4 交付、V5 治理。执行模式记录在 `meta.json` 的 `lane_mode`：`solo`/`team`/`independent`；单个 Agent 不等于五条独立并行验证线；实现级验证通过要求非作者独立验证（I≥I2），理论档不设独立评审门槛，但 solo/自证必须如实披露。

## 定理包（开箱即用的 Lean 基础定理）

定理包是一个 **Lean 4 项目**：命题、证明、依赖组件的版本与开源标准、配置前提、条目元数据都在 Lean 里；消费方式为 Lake 依赖 + `import`，验证只需 `lake build` 与 `Audit.lean` 的 `#print axioms`。本仓库不维护独立的条目文件或额外校验器。

`packs/` 下现有 **20 个已落盘包**（1 core + 9 theory + 6 adapters + 4 scenarios），合计 169 条条目 / 1070 条定理，格式为 **v1.3**；其中 `secarch-identity-binding`、`secarch-audit-integrity` 与 `secarch-governance` 为候选包（未达 ≥2 适配器消费门槛）。

- **包目录（先看）**：[references/theorem-pack-catalog.md](references/theorem-pack-catalog.md)（20 包总览、依赖图、引用串）
- **使用与创作**：[references/theorem-pack-guide.md](references/theorem-pack-guide.md)
- **格式规范 v1.3**：[references/theorem-pack-format.md](references/theorem-pack-format.md)
- **正确性语义与门禁**：[references/theorem-pack-correctness.md](references/theorem-pack-correctness.md)（三前提、P0–P4、解析差异建模）
- **版本门槛矩阵**：[references/open-source-version-matrix.md](references/open-source-version-matrix.md)（§5.1 能力 id、§13 解析差异）
- **架构分类与选型**：[references/theorem-taxonomy.md](references/theorem-taxonomy.md)
- **接入规范（精简版）**：[packs/SPEC.md](packs/SPEC.md)；**可构建骨架**：[assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md)

评审时先按 [theorem-pack-guide.md](references/theorem-pack-guide.md) §1.5 的「问题 → 包 → 必查」表定位候选包，再按 §6.2 七核对判断能否引用。引用条目写 `<pack-id>@<pack-version>#<entry-id>`；`gate` 只说明机制存在，不说明性质成立。包版本独立于 skill 版本，引用时以包自身版本与 `reviewedAt` 为准，不要用 skill 版本号代替。

## 仓库结构

```text
lean-security-architecture/
├── SKILL.md                       # Agent 入口（frontmatter + 操作说明）
├── README.md / README.en.md
├── LICENSE                        # MIT
├── CHANGELOG.md / CONTRIBUTING.md / CODE_OF_CONDUCT.md / SECURITY.md / CITATION.cff
├── references/                    # 按需阅读，不要一次读完
├── packs/                         # 20 个定理包（Lean 4 工程）+ SPEC.md 接入规范
├── assets/lean/                   # 141 条 theorem/lemma，13 个含定理模块（--check 核对）
├── assets/templates/case/         # case 模板（18 个文件；生成时另建空的 html/ 报告位，--lean 另加 lean/）
├── assets/templates/lean-theorem-pack/  # 定理包骨架（Lean 4，lake build 即验证）
├── assets/templates/report/       # 通用 HTML 决策报告模板说明（单一数据驱动样式，无内部 demo）
├── assets/templates/report/case-report.css  # 深色 Hero + 浅色纸卡 + 吸顶目录/打印/窄屏样式（生成时内联）
├── assets/vectors/                # k8s-escape.yaml：18 条逃逸向量，6 条建模
├── assets/schemas/                # meta.schema.json
├── scripts/                       # new_case.py、check_case.py、check.sh 及辅助脚本
├── examples/tenant-isolation/     # 完整 case，含可编译的 Lean 证明
├── examples/workbuddy-edition-security/  # 桌面 Agent 双版本安全设计（可复跑 Lean）
├── examples/qwenwork-desktop-agent-security/  # 桌面 Agent 三版本安全设计（可复跑 Lean）
├── examples/mcp-delegation-grant/       # MCP 委托授权边界 demo（pilot，可复跑 Lean）
├── examples/browser-agent-session/      # 浏览器 Agent 会话边界 demo（go-with-controls，可复跑 Lean）
├── examples/nonhuman-identity-oidc/     # 非人身份 CI/CD OIDC demo（go-with-controls，可复跑 Lean）
├── examples/coding-agent-merge/         # 编码 Agent 合并/部署 demo（pilot，可复跑 Lean）
├── examples/agent-memory-boundary/      # Agent 记忆边界 demo（go-with-controls，可复跑 Lean）
├── reports/                       # 9 个案例的新版 HTML 决策报告 + index（由 renderer 生成）
├── tests/negative/                # cheat.lean、空证明、假定理
├── docs/hosts.md、docs/release-checklist.md
├── evals/description-queries.jsonl   # 用于评估 skill description 的触发/不触发查询
└── .github/workflows/ci.yml、release.yml、pages.yml
```

## 文档索引

只在任务需要时加载；路由表和默认阅读路径在 `SKILL.md`。

| 文档 | 内容 |
|---|---|
| [references/workflows.md](references/workflows.md) | W0–W5 细则、入口类型 I1–I5、路由 R1–R5、门禁 G0–G4、执行模式、停止规则 |
| [references/lanes.md](references/lanes.md) | 验证线 V1–V5、独立性等级、结论口径、合并与仲裁 |
| [references/method.md](references/method.md) | 建模、五项证明义务、证据等级、模型边界、报告叙述标准（§12：数字必须配技术短语；§13：安全六问）、何时不要用 Lean |
| [references/governance-assurance.md](references/governance-assurance.md) | 治理型保证：授权内滥用、欺诈 / 钓鱼与非预期行为的失败分类、损失控制链、制度信任根与结论上限 |
| [references/certificate-template.md](references/certificate-template.md) | 14 节证明书模板、图示规范与注意力预算 |
| [references/review-checklist.md](references/review-checklist.md) | 门禁与证明书的评审清单；§0 第一性提问卡（16 个门禁问句 + 未答默认动作） |
| [references/decision-matrix-template.md](references/decision-matrix-template.md) | 先硬约束、后加权打分的决策矩阵 |
| [references/business-constraints.md](references/business-constraints.md) | 业务约束线（EB0–EB3）；不是安全证明 |
| [references/lean-patterns.md](references/lean-patterns.md) | 可复用的 Lean 建模模式 |
| [references/lean-landscape.md](references/lean-landscape.md) | Lean 安全形式化资产地图：可复用项目、四种可复用物、场景 MVP 与边界 |
| [references/links.md](references/links.md) | 公开 Lean/安全项目与规范链接（Cedar、LNSym、seLe4n、Cilium、NIST 等） |
| [references/theorem-pack-format.md](references/theorem-pack-format.md) | 定理包格式 v1.3（Lean 原生：结构体、状态、版本约束、引用串、扩展规则） |
| [references/theorem-pack-correctness.md](references/theorem-pack-correctness.md) | 定理包正确性语义与门禁（三前提、P0–P4、解析差异建模） |
| [references/theorem-pack-catalog.md](references/theorem-pack-catalog.md) | 20 个已落盘包的总览、依赖图与引用串 |
| [references/open-source-version-matrix.md](references/open-source-version-matrix.md) | 开源基线/版本门槛矩阵（§0 统计、§5.1 能力 id、§13 解析差异） |
| [references/theorem-pack-guide.md](references/theorem-pack-guide.md) | 定理包使用、创作、维护、引用规则与评审清单 |
| [references/theorem-taxonomy.md](references/theorem-taxonomy.md) | 架构分类、基础开源定理选题与已有包索引 |
| [references/examples.md](references/examples.md) | 示例 A–K，含桌面 Agent 三版本与 MCP 委托、浏览器会话、非人身份 OIDC、编码 Agent 合并、记忆边界五个 demo |
| [references/threat-scenarios.md](references/threat-scenarios.md) | 威胁场景库：12 类场景（含 MCP 委托、浏览器与电脑操作 Agent、非人身份 OIDC、编码 Agent 合并、Agent 记忆边界）的必测旁路、遥测底线与有界接受 |
| [references/computer-use-agents.md](references/computer-use-agents.md) | Agent 直接操作电脑：12 个产品 / 7 个框架 / 7 种云隔离方案谱系、9 类攻击面、控制矩阵、红队旁路与采购问题 |
| [references/glossary.md](references/glossary.md) | 术语表与标准概念映射（只做定位，不宣称合规） |
| [references/meta-schema.md](references/meta-schema.md) | `meta.json` 逐字段说明与 schema 指针 |
| [assets/lean/README.md](assets/lean/README.md) | Lean 模型边界、命名空间、构建与复制说明；含 `SecurityArch` 场景包（6 个含定理模块、68 条）与 `assets/lean` 全库 141 条定理 |
| [assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md) | 定理包骨架：目录、构建、改名步骤 |
| [assets/templates/report/README.md](assets/templates/report/README.md) | 新通用 HTML 报告模板：结构、数据来源、推荐高亮/速览规则、生成与校验命令 |
| [reports/index.html](reports/index.html) | 九个示例案例的新版 HTML 决策报告入口（GitHub Pages 可直接浏览）；由 `scripts/render_case_report.py` 从案例文档生成。单个 case 用 `--case-dir <case>` 输出到 `<case>/html/index.html`，相对链接、离线可开；结论定稿后由 `check.sh --case` 默认自动生成并严格校验，不再询问 |
| [docs/hosts.md](docs/hosts.md) | 宿主兼容矩阵与验证状态 |
| [docs/release-checklist.md](docs/release-checklist.md) | 发布前检查项 |

## 示例

### tenant-isolation（可编译）

一个跨租户对象存储设计，带可编译的 Lean 证明，以及如实写明边界的证明书。

```bash
(cd examples/tenant-isolation/lean && lake build)
./scripts/check.sh --case examples/tenant-isolation
```

证明书结论为理论最高档（未实机验证）：模型内跨租户写不可能；读隔离、读返回内容、错误码和时序不在覆盖范围内，未实机验证，因此不是实现级验证通过。证明书引用的定理名存在于 `assets/lean`，结论卡同时列出距实现级验证还缺 S1/S4/S5/S6/S7/S8/S9。该样例的 `decision.md` 保留 0.3.0 旧主体作证明与审计链样例，并已在最前回填当前 `## 先看这一页（人话版）` 六块以满足报告硬门；档位只留在 `meta.json` 与证明书。它不是新决策页的写法范例，新 case 请用当前模板（见 `examples/tenant-isolation/README.md`），但其 HTML 报告按新通用模板交付。

### Kubernetes admission（已测量覆盖）

纯文档 case 在 `examples/k8s-admission/`（18 文件，无独立 Lean 工程）。模型在 `assets/lean/Scenarios/K8sAdmission.lean`；逃逸向量清单在 `assets/vectors/k8s-escape.yaml`（18 条，6 条已建模，其余登记为 out-of-scope 并写明原因）。

```bash
python3 scripts/check_case.py --case examples/k8s-admission
python3 scripts/coverage.py --check                        # 校验 meta.coverage 与清单一致
python3 scripts/coverage.py --case examples/k8s-admission  # 打印 6/18 与清单 SHA-256
```

该样例的 `decision.md` 同样保留 0.3.0 旧主体，并在最前回填了 `## 先看这一页（人话版）` 六块以满足当前交付门；它用于说明纯文档 case 与覆盖率台账，不是新页面范例，新 case 请用当前决策页模板。

覆盖率为 6/18。不要把这个数字读成"策略 33% 安全"：它的意思是 18 条清单里有 6 条有模型级论证，其余 12 条没有机器检查的论证。tenant-isolation 示例不声称已测量覆盖（0/0，永不渲染为 100%）。

### WorkBuddy 普通版 / 企业版（设计评审，可复跑）

对 WorkBuddy 桌面 Agent 5.12.3 的两套设计做 model-level 评审：普通版（单机 SBPL 沙箱）与企业版（托管策略 + 云端运行时检测 + 中央审计）。决策为 `go-with-controls`，不是"企业版更安全"：企业版增量全部依赖"CLI 读到的托管配置可信"，该假设被 `env_tamper_disables_runtime` 反驳。

```bash
(cd examples/workbuddy-edition-security/lean && lake build)
./scripts/check.sh --case examples/workbuddy-edition-security
python3 scripts/coverage.py --case examples/workbuddy-edition-security   # 13/19 与清单 SHA-256
```

覆盖 13/19（6 条 out-of-scope：检测有效性、AutoGrant、SSO 租户策略、注入语义、数据网关、备份）。这是公开发行包的静态设计评审，不是渗透测试或认证；详见 [examples/workbuddy-edition-security/README.md](examples/workbuddy-edition-security/README.md)。

### QwenWork 普通版 / 企业标准版 / 企业旗舰版（设计评审，可复跑）

对 QwenWork 桌面 Agent 2.4.4 的三套安全设计做 model-level 评审：普通版（本地开关 + 内置规则）、企业标准版（集中开关 + 强制 QXC + 三类日志）、企业旗舰版（自定义 Starlark、敏感规则、可信设备、Hooks、AI 日志）。决策为 `go-with-controls`：三版共用一个本地执行点，企业版买到的是治理与归因，不是新的隔离边界；标准版 schema 会擦除自定义规则（E1 代码观察）。

```bash
(cd examples/qwenwork-desktop-agent-security/lean && lake build)
./scripts/check.sh --case examples/qwenwork-desktop-agent-security
python3 scripts/coverage.py --case examples/qwenwork-desktop-agent-security   # 14/18 与清单 SHA-256
```

覆盖 14/18（4 条 out-of-scope：敏感检测、策略完整性、MCP/GUI、审计还原）。QXC 限制工作区外写，但读工作区、出站网络默认开放；旗舰版自定义规则可改变判定，但 Hooks/审查 fail-open、profile 无签名、AI 日志只到元数据。详见 [examples/qwenwork-desktop-agent-security/README.md](examples/qwenwork-desktop-agent-security/README.md)。

### 五个新 demo：MCP 委托 / 浏览器会话 / 非人身份 OIDC / 编码 Agent 合并 / 记忆边界（可复跑）

`examples/` 下另有五个授权/委托类 demo，均带可复跑 Lean 工程、自适应 claims、覆盖向量清单与决策页：

- `examples/mcp-delegation-grant/`：MCP 委托授权（`pilot`，覆盖 4/10）——audience 绑定、scope 收缩、禁止 token 直通；
- `examples/browser-agent-session/`：浏览器 Agent 会话（`go-with-controls`，覆盖 9/20）——高风险动作带外确认四元组、动作域与授权域、会话不可转交；
- `examples/nonhuman-identity-oidc/`：非人身份 CI/CD OIDC（`go-with-controls`，覆盖 4/11）——sub 唯一绑定、fork 隔离、吊销台账；
- `examples/coding-agent-merge/`：编码 Agent 合并/部署（`pilot`，覆盖 13/18）——自合并拒绝、锁文件与 CI 改需人审、部署分权；
- `examples/agent-memory-boundary/`：Agent 记忆边界（`go-with-controls`，覆盖 2/10）——召回 owner 过滤、墓碑与删除传播、来源分级。

```bash
for c in mcp-delegation-grant browser-agent-session nonhuman-identity-oidc coding-agent-merge agent-memory-boundary; do
  ./scripts/check.sh --case examples/$c
  python3 scripts/coverage.py --check --case examples/$c
done
```

逐案说明（问题、选项、定理、旁路、未覆盖项）见 [references/examples.md](references/examples.md) 示例 G–K；对应威胁场景见 [references/threat-scenarios.md](references/threat-scenarios.md) §8–§12，电脑操作 Agent 的方案与攻击面见 [references/computer-use-agents.md](references/computer-use-agents.md)。

## 模型边界与非目标

- **等级。** 证据为 L2：Lean 模型已检查，但没有证明模型与实现等价。L3（refinement、代码提取、DRT）不在范围内。
- **不覆盖。** 读语义、读返回内容、错误码、存在性、时序与大小侧信道；内核 0-day；供应链；配置漂移；人的操作。
- **不证明"不发生"。** 授权内滥用、被骗后授权（钓鱼 / 欺诈）、非预期误行为属 F2–F4，只能主张损失有界 / 可发现 / 可归因 / 可救济，不能写成"防住"（见 [references/method.md](references/method.md) §17、[references/governance-assurance.md](references/governance-assurance.md)）。
- **不是证书。** 不构成安全认证、审计意见、合规结论或法律意见。无任何担保。
- **人的责任。** 模型是否忠实、假设是否为真、评审是否诚实，都不自动保证。工具只校验结构与证据指针，不校验证据本身的真假。
- **禁止表述。** 仓库及其产物不得写"已证明安全""系统安全""可认证""数学证明系统 X 安全"。允许："在模型 M 与假设 A 下，命题 P 已机器检查"。

## 版本与兼容性

- **版本 0.10.0**（见 [CHANGELOG.md](CHANGELOG.md)）。发布遵循语义化版本。case 契约——18 个文件清单、`meta.json` 字段、14 节证明书——是有版本的接口；1.0 之前破坏性变更升 minor 版本并写入 CHANGELOG。
- **定理包格式 v1.3**（Lean 原生）：包内 `formatVersion` 声明兼容性；1.x 只做向后兼容扩展（加带默认值的字段/枚举值），破坏性变更升 2.0 并给迁移说明。20 个包各自带独立包版本（当前 0.1.0），引用时以包自身版本为准。格式见 [references/theorem-pack-format.md](references/theorem-pack-format.md)。
- **Lean** 固定在 `assets/lean/lean-toolchain` 的 `leanprover/lean4:v4.36.0`；生成的 case 复制同一固定版本。
- **Python** 脚本只用标准库，目标 Python 3.9+；CI 分别在 Python 3.9（Ubuntu 22.04）与 3.12（ubuntu-latest）上运行。
- **平台：** CI 覆盖 Linux 与 macOS。Windows 未测试；Git Bash 加 Python、elan 预期可用但未验证。
- **宿主：** 见 [docs/hosts.md](docs/hosts.md)。"Expected to work" 不等于 "verified"。

## 参与贡献

先读 [CONTRIBUTING.md](CONTRIBUTING.md)。提交 PR 前跑 `./scripts/check.sh --no-lean`（有 Lean 时跑 `--full`）。示例与证明书只能引用 `assets/lean` 中真实存在的定理名，不得写入个人路径、内部主机名或超出 L2 的主张。定理包须通过 `lake build` 与 `Audit.lean` 公理审计，且不得另设 TOML/JSON 条目副本或额外校验器（Lean 源码是唯一事实来源）。安全问题见 [SECURITY.md](SECURITY.md)；参与行为受 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) 约束。

## 许可证

MIT，见 [LICENSE](LICENSE)。Copyright (c) 2026 lean-security-architecture contributors。

## 致谢

方法参考了以下工作，仅做概念映射；本项目未获得任何这些标准的认证：

- 完全中介与引用监控：Saltzer 与 Schroeder，*The Protection of Information in Computer Systems*（1975）。
- 非干扰（noninterference）：Goguen 与 Meseguer（1982）。
- 架构决策记录（ADR）：Nygard（2011）。
- 架构权衡分析：ATAM，Software Engineering Institute。
- 保证案例：Goal Structuring Notation（GSN）与 OMG SACM。
- 架构描述：ISO/IEC/IEEE 42010；保证案例概念：ISO/IEC 15026-2；系统安全工程：NIST SP 800-160；评估等级：Common Criteria（EAL）。
- Lean 4 与 elan：Lean FRO 与 Lean 社区。

Kubernetes、Cilium、Istio、OPA、Cedar、SPIRE 等产品名归各自所有者所有；出现于此不代表背书。
