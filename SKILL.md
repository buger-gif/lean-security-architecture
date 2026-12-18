---
name: lean-security-architecture
description: "Use when a task asks for a security architecture review, a threat model, an architecture decision record, or Lean 4 proof obligations for a design. Output: a reviewable case with an explicit model, an assumption ledger, and a proof certificate; L2 model-level evidence only. 安全架构评审/方案选型/证明书/假设账本/定理包格式与引用; not for code audit / penetration test / certification, compliance sign-off, or generic architecture advice."
license: MIT
metadata:
  version: "0.10.0"
  repository: https://github.com/buger-gif/lean-security-architecture
  keywords: "security architecture, lean4, threat model, architecture decision record, proof obligations, formal verification, theorem pack, 安全架构评审, 方案选型, 多方案比较, 选型决策, 证明书, 假设账本, 定理包"
---

# Lean Security Architecture

把安全架构决策做成可检查、可复审的 **case**：显式模型 + Lean 检查 + 假设账本 + 决策记录。

**上限 L2**（模型未与代码绑定，无 refinement / DRT，L3 一律 out of scope）。**Non-goals**：不证明系统安全；不覆盖读语义、返回内容、错误码、时序与大小侧信道（Contract v1.1 边界）；不覆盖内核 0day、供应链、配置漂移、人的操作；不构成认证、审计意见、合规或法律结论；无担保。标准映射只做定位（非 GSN / SACM 合规、非 ISO 42010 / ISO/IEC 15026-2 符合性、非 NIST 800-160 对齐、非 CC 评估）；模型是否贴切、假设是否真实、评审是否诚实，责任在人。

允许表述："在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n；结论状态 evidenced（未实机验证）。" 禁止表述："已证明安全""系统安全""可认证""数学证明系统安全""不可伪造""零风险""绝对安全""已解决"（否定/引用语境除外）。

## 方法骨架：先分类，再决定能主张什么

结论上限由危害类型决定，不由证明深度决定：

| 失败类 | 典型场景 | 模型内能证什么（上限） | 信任根 |
|---|---|---|---|
| F1 未授权侵入 | 越权、绕过边界、提权 | 模型内某类访问不可达：`proved`（实现未绑定） | 密码学 + 引用监控 |
| F2 授权内滥用 | 内部人 / 合法账号批量导出、爬取、越权查看 | 只能证效应有界、高风险动作需分离（不得 `proved`，整体最高 `conditional`） | 业务规则 + 风控 + 审计 + 法律 |
| F3 欺骗性授权 | 钓鱼、账号接管、支付欺诈 | 只能证通道分离、带外确认、动作绑定时效与范围（同上） | 制度：核验 + 证据 + 处置 + 损失承担 |
| F4 非预期行为 | 误判、级联、配置错误、误操作 | 只能证动作有界、可回滚、幂等（同上） | 工程纪律 + 演练 + 回滚 |

- **三类主张不能互相冒充**：证明型 = 路径是否可达；对抗型 = 绕过成本 / 覆盖 / 响应 / 残余接受（`floor`/`slope`/`half_life`，method §16）；治理型 = 损失上限 / 发现 / 归因 / 救济（method §17、governance-assurance §1）。
- **F2–F4 押制度**：信任根是制度四问（规则可执行 / 证据可采信 / 处置可落地 / 损失可承担），不可 Lean 证，进假设账本并带 `valid_until`；按警察式运营写——不承诺"没有犯罪"，承诺"发案可报、案件可查、损失可追、处置可执行"。七环（预防/准入 → 限损 → 发现 → 归因 → 处置 → 救济 → 改进）缺环进 `deficit`；指标同报发现/处置/损失，禁止只报拦截数、"零事故"。
- **两个条件同时成立才算 `proved`**：模型内 Lean 检查 `A ⊢ M(S) ⊨ G`，现实中假设有证据 `E ⊨ A`。

## 怎么读：渐进披露

本文件是**索引**；细节按任务只读对应文件的对应节，不要整篇加载长文档。

| 层 | 内容 | 何时打开 |
|---|---|---|
| L0 | 本文件：路由 + 硬底线 + 执行主线 | 每次任务 |
| L1 | 场景参考：`workflows` / `lanes` / `threat-scenarios` / `assurance-modes` / `adaptive-assurance` / `governance-assurance` / `computer-use-agents` | 进入对应阶段或威胁场景时 |
| L2 | 方法模板：`method` / `decision` 模板 / `certificate-template` / `review-checklist` / `decision-matrix-template` | 写决策页、证明书、组织评审时 |
| L3 | 资产与示例：`examples` / 定理包 / `assets/lean` / `lean-landscape` / `links` | 找可复用定理、对照示例时 |

## 路由表（按任务打开对应文件的起始节）

| 任务 | 先读 |
|---|---|
| 主线 W0–W5、I/R 入口路由、G0–G4 门禁 | [references/workflows.md](references/workflows.md) §1–§2；轻量 §4；停止规则 §5；产物矩阵 §6 |
| V1–V5 验证线、独立性、合并与仲裁 | [references/lanes.md](references/lanes.md) §1（独立性），按线读 §2–§6，合并 §7 |
| 五项义务、证据等级 E0–E3、模型边界、反例、报告标准 | [references/method.md](references/method.md) §4、§5、§6、§12、§13 |
| 决策页写法（含九条硬规则） | [references/method.md](references/method.md) §15；模板 [assets/templates/case/decision.md](assets/templates/case/decision.md) |
| 任何方案/选型报告的第一屏（人话先行） | [references/method.md](references/method.md) §15.0；[references/decision-matrix-template.md](references/decision-matrix-template.md)「先看这一页」；`python3 scripts/first_look.py --file <answer.md>` |
| 用户要“出方案”/选型比较（对话级，不建 case） | [references/workflows.md](references/workflows.md) §2.0 与 W1/W3；[references/decision-matrix-template.md](references/decision-matrix-template.md)；`python3 scripts/check_proposal.py --file <answer.md>` |
| HTML 决策报告模板（深色 Hero + 浅色纸卡 + 吸顶目录 + 打印） | [assets/templates/report/README.md](assets/templates/report/README.md)（Hero = 推荐结论与数据化速览；首块 = 推荐与选项对比） |
| 14 节证明书 | [references/certificate-template.md](references/certificate-template.md)（先看「评审退回条件」） |
| 评审清单 + 16 个门禁提问卡 | [references/review-checklist.md](references/review-checklist.md) §0 |
| 保证模式（secure / business-first / observe；约等推导） | [references/assurance-modes.md](references/assurance-modes.md)；[references/method.md](references/method.md) §14 |
| 对抗型保证：成本公理、claim 台账、遥测 L1–L5、响应、接受 | [references/adaptive-assurance.md](references/adaptive-assurance.md) §1–§5 |
| 治理型保证：授权内滥用、欺诈 / 钓鱼、误操作与非预期（失败类、损失控制链、结论上限） | [references/governance-assurance.md](references/governance-assurance.md) §1–§6 |
| 威胁场景 12 类（含 MCP 委托、浏览器与电脑操作、非人身份 OIDC、编码 Agent、记忆边界） | [references/threat-scenarios.md](references/threat-scenarios.md) §0 总表 → 对应场景节 |
| Agent 直接操作电脑（OS/桌面/浏览器）的方案谱系与攻击面 | [references/computer-use-agents.md](references/computer-use-agents.md) §2、§3、§5、§8 |
| 跨角色找间隙、控制点有效性 | [references/role-collision.md](references/role-collision.md) §3–§8、§11 |
| 决策矩阵 | [references/decision-matrix-template.md](references/decision-matrix-template.md) |
| 业务轨道 EB0–EB3（非安全证明） | [references/business-constraints.md](references/business-constraints.md) |
| Lean 建模模式 / 可复用资产地图 / 外部规范链接 | [references/lean-patterns.md](references/lean-patterns.md) / [references/lean-landscape.md](references/lean-landscape.md) / [references/links.md](references/links.md) |
| 定理包：找包、引用、创作、维护 | [references/theorem-pack-guide.md](references/theorem-pack-guide.md) 先读；按需 [catalog](references/theorem-pack-catalog.md) / [format](references/theorem-pack-format.md) / [correctness](references/theorem-pack-correctness.md) / [taxonomy](references/theorem-taxonomy.md) / [version-matrix](references/open-source-version-matrix.md)；骨架 [assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md) |
| 示例 A–K（五个新场景 demo 在 G–K） | [references/examples.md](references/examples.md) |
| 术语与标准映射 / `meta.json` 字段 | [references/glossary.md](references/glossary.md) / [references/meta-schema.md](references/meta-schema.md) |
| 内置 SecurityArch 场景模型 | [assets/lean/README.md](assets/lean/README.md)；入口 [assets/lean/SecurityArch.lean](assets/lean/SecurityArch.lean) |
| 模型边界与非目标、路线图 | [README.md 的「模型边界与非目标」](README.md#模型边界与非目标)；[CHANGELOG.md](CHANGELOG.md) 最近版本 |

## 30 秒上手

安装（其他宿主见 [README](README.md)）：`git clone https://github.com/buger-gif/lean-security-architecture.git && mkdir -p ~/.dsh/skills && cp -R lean-security-architecture ~/.dsh/skills/`

| 步骤 | 命令 | 产出 |
|---|---|---|
| 建完整 case | `python3 scripts/new_case.py --id <id> --title "<标题>" --owner <角色> --out ./cases` | 18 文件；加 `--lean` 共 22（仅创建时） |
| 建轻量 case（仅 Type2） | 同上加 `--light` | 2 文件：`meta.json` + `decision.md` |
| 校验并生成报告 | `./scripts/check.sh --case cases/<id>`；无 Lean 环境加 `--no-lean` | 契约/预算/HTML 严格校验；结论定稿自动产出 `<case>/html/index.html`；退出码 0 |
| 报告注意力预算 | `python3 scripts/report_metrics.py cases/<id>/decision.md --budget` | 首屏/全文汉字数、裸编号数 |
| 人话先行自检 | `python3 scripts/first_look.py --file cases/<id>/decision.md`（或 `<answer.md>`） | 「先看这一页」六块齐全且排在模型/矩阵/Lean 之前 |
| 单独重渲染 HTML（通常无需手跑） | `python3 scripts/render_case_report.py --case-dir cases/<id>` | `<case>/html/index.html`；md 仍是唯一事实来源 |

**默认交付 HTML，不再询问要不要**：`decision.md` 定稿后，`check.sh --case <case>` 自动执行 `render_case_report.py --case-dir <case>` 生成 `<case>/html/index.html`，再验 `render_case_report.py --check --case-dir <case>` 与 `check_report_html.py --case-dir <case>`。缺失会自动创建，结论/meta 变化后会刷新过期页；渲染或任一严格校验失败即退出非零，不得把失败前的旧页面当交付物。交付时把单文件、离线可开、链接指回源 md 的 HTML 与结论一并给出（markdown 仍是唯一事实来源）。报告读序固定为：Hero 推荐结论与边界/速览 → 首块上半各选项对比与推荐结论 → 完整人话六块 → 六问/模型/Lean/评分/证据；不再有“可选收尾 / 默认不生成 / 收尾问一句”。

没装 Lean？用 `--no-lean` 只做结构校验；没有可复用机器检查定理时最高只能到未验证档。轻量 case（Type2）引用仓库已有 Lean 定理/证据可到理论档（仍不得 `proved`、不得声称实现级验证通过）。

## 方案模式：先发散，再收敛（用户要“出方案”时的默认动作）

用户说“出个方案 / 帮我设计 / 怎么防 / 选型 / 改架构”时，**默认进入方案模式**：不要问“要不要多给几个选项”，也不要直接交一个方案；至少给候选集、比较与选型决策。

**最少可交付集**（对话里就够，不强制建 18 个文件）：

1. **人话先行（硬门）**：回答正文开头先写「先看这一页（人话版）」，六块缺一不可：① 产品要做什么 + 需求来源（PRD 标题/链接/需求文档）；② 为什么需要安全方案（一句话威胁：谁利用什么缺口造成什么后果）；③ 必须满足的硬约束/红线逐条 + 来源；④ 方案成立的前提条件/关键假设逐条 + 不成立会怎样 + 状态（缺数据的标「假设分」）；⑤ 各选项一句人话版做法与代价；⑥ 推荐结论 + 结论强度边界（模型级/未实机验证）。写完这页才允许放模型、Lean 定理、评分矩阵；内部术语必须翻成业务后果。
2. **候选 ≥3 且机制不同**：O0 现状/不做（必填）、O1 最小改动、O2 目标架构；确有第四种机制再上 O3。三个只是同一方案的大小档/版本档/预算档不算三个机制。
3. **硬约束先筛**：交付窗口、合规、预算、不可用风险任一 fail 直接淘汰，不允许用高分补偿；阈值必须有来源（排期/合同/制度），不能现场发明。
4. **加权比较**：安全强度 30% / 残余风险 20% / 成本 20% / 交付时间 15% / 可逆性 15%；每格 `分数 [来源]`，无来源按 1 分；再做支配性检查与权重 ±10% 敏感性（翻转就写“权重敏感”）。
5. **选型决策**：推荐 1 个 + 每个落选者的淘汰阶段与原因（硬约束 / 支配性 / 分数）+ 翻转条件（哪个指标变化会改选、谁观察）+ 残余风险与接受人。不要写“综合考虑”。
6. **自检**：`python3 scripts/first_look.py --file <answer.md>`（人话前置六块）与 `python3 scripts/check_proposal.py --file <answer.md>`（或 `--stdin`）；不过就回 W1 补候选/补人话版，或回 W3 补比较，别把单方案发出去。

**主动性边界**：缺决策问题、硬约束、决策人时，一次最多问 3 个问题，并给“默认假设 + 该假设下的结论”继续推进；不要空转等确认。缺可验证阈值时给区间与翻转点，别用形容词。

**什么时候升格成 case**：决策不可逆（Type1）、要签字/对外、要复用 Lean 定理或覆盖表、用户要存档时，走 W0–W5 建 case；否则对话级方案就是交付物。升格时把候选、矩阵、决策与翻转条件原样搬进 `options/`、`decision-matrix.md`、`adr.md`。

**反模式**（出现即回 W1/W3）：开头直接上模型/Lean/权重评分/O0–O3 代码而不说产品需求与业务后果；缺硬约束红线或红线来源；缺方案成立前提、不成立后果或“假设分”标记；只给一个方案；三份同构方案只换数字；只列优点不比牺牲；O0 稻草人；推荐理由“综合考虑”；没有翻转条件；把平局说成唯一最优（平局要写“取决于哪个权重”与选择条件）。

## 适用 / 不适用

| 适用 | 不适用 |
|---|---|
| 安全架构评审，要可复审的决策记录 | 代码审计、SAST/DAST、漏洞扫描 |
| 方案选型，由威胁模型与证据定夺 | 渗透测试、红队演练 |
| 需要机器检查的不变量（租户隔离、默认拒绝、完全中介） | 认证、合规 attestation、审计意见 |
| 已有设计补假设账本与残余风险 | 纯实现编码、bug 修复 |
| 事件倒推改设计（先反驳） | 性能/容量调优 |

**什么时候不要用 Lean**：不存在"任意执行序列上成立、测试覆盖不了"的不变量时。走 `--light` 轻量路径，不建模；结论通常停在未验证档（有可复用定理/证据可到理论档），不得声称实现级验证通过、不得 `proved`（判据见 [method.md](references/method.md) §9.1）。

## 硬底线

- **默认建议，不是强制流水线**：先判断"可逆吗、风险多大、证据够不够"，再决定 light 还是 full、五线跑几条、门到哪；裁剪在 `deficit` / review 留一句理由即可。强校验只服务于对外声称，不按文档数量要求。
- **不得把未证内容写成"已证明安全"或"可上线"**；`refuted` 不得写成可上线；结论必须与证据匹配。
- **档位只进内部证据台账**：S 实机验证 / A 理论最高 / B 未验证 / C 排除；不进决策页（判据 [method.md](references/method.md) §1.3，退役理由 §15.1）。
- **人话先行硬门**：任何安全方案/选型报告（含对话级方案与 HTML 决策页）开头必须先写「先看这一页（人话版）」六块：产品需求与来源、一句话威胁、硬约束红线与来源、成立前提与不成立后果（缺数据标「假设分」）、各选项人话版、推荐结论与强度边界；六块齐且排在模型/Lean/评分之前，自检 `scripts/first_look.py` 不过不得交付。`check_case.py` 对新 case、`cases/` 与公开 `examples/` 全部强制此门；九个示例已回填六块，交付路径与 CI 不再使用 `--legacy-decision`（该开关只对 `examples/` 有效，仅为历史审计兼容保留；跳过它的结果不得交付，不得用于新报告或 `cases/`）。HTML 决策报告由 `render_case_report.py` 只从 `decision.md` 排版：Hero 与首个正文区都直接展示推荐结论（含强度边界/前提）和各选项五列对比，之后保留完整六块再进六问/模型/证据；推荐行高亮由唯一推荐行推导，不硬编码选项编号。`check_report_html.py` 对实际报告、新 case 和画廊均严格校验人话块齐全、Hero 与推荐一致、推荐/选项对比最先展示、品牌与数据不硬编码；不存在 `--legacy-gallery` 豁免。细则 [method.md](references/method.md) §15.0。
- **报告标准**：TLDR/结论层里每个数字都必须配技术短语，点名技术点/攻击面/假设（[method.md](references/method.md) §12，退回条件 22）；首屏必须回答安全六问（[method.md](references/method.md) §13，退回条件 23）；首屏最上方先是上述人话版，再是六问/模型。
- **证明只管"无权限者被拒"**：授权内滥用、被骗后授权（钓鱼 / 欺诈）、非预期误行为属 F2–F4，只能主张"损失有界 / 可发现 / 可归因 / 可救济"，不得写成"防住"或"不会发生"（[method.md](references/method.md) §17、[governance-assurance.md](references/governance-assurance.md)）。
- **对外只交付一页决策**：先看这一页（人话版）+ 决策条 + 六问 + 三道门 + 旁路面 + 退出卡 + 条件 + 签字；模板见 [assets/templates/case/decision.md](assets/templates/case/decision.md)，九条硬规则见 [method.md](references/method.md) §15.5.1。
- **未答的门禁问题必须执行默认动作**：停 / 回流上游 / 降档 / 进`deficit`，并在 `review.md` §3.0 留痕（[review-checklist.md](references/review-checklist.md) §0）；不得"答不上来 + defer 或 deficit + go"。

## 执行主线（速查）

W0 入口分诊（问题、产品需求来源、硬约束及来源、owner、kill criteria、可逆性、范围、保证模式）→ W1 方案发散（≥3 个机制不同选项含基线 O0，并标出各选项成立前提）→ W2 验证取证（每选项 × 每线 pass/conditional/fail/inconclusive + 证据指针，缺数据进假设分）→ W3 收敛比较（硬约束先筛、权重敏感性、支配性、翻转条件）→ W4 决策与证明（人话版定稿 → `adr` / 证明书 / 决策页 / `meta`，模型/Lean/矩阵只放人话版之后）+ W4.5 对抗与度量（成本 `floor`/`slope`/`half_life`、遥测、响应、接受、治理损失控制链）→ W5 变更复审。

五道门 G0–G4 失败退回上一阶段、不得带病前进；输入最低集 7 条见 [workflows.md](references/workflows.md) §1.4；完整 18 文件 / 轻量 2 文件契约见 [workflows.md](references/workflows.md) §6 与 [meta-schema.md](references/meta-schema.md)；执行模式 `lane_mode=solo|team|independent` 见 [workflows.md](references/workflows.md) §3。
