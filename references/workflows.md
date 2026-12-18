# 工作流：案例驱动的安全架构决策

> **默认建议而非行政流水线**：本文件的阶段、动作、产物与门禁按决策可逆性、风险和现有证据缩放；裁剪或跳过时在 `review.md`/`deficit` 记一句理由与结论上限即可。唯一硬约束是对外安全声称的底线：不得把未证内容写成"已证明安全/可上线"，S 级需要实现级验证证据与独立性、A 级需要理论完备与净收益为正，`refuted` 不得写成可上线，结论等级必须与证据匹配。
> 这是一套**案例驱动（case-based）**的流程，不是"安全证明流水线"。
> 目标是把一个架构决策做成可检查、可复审的案例：显式模型 + Lean 检查 + 假设账本 + 决策记录。
> Lean 只负责在模型内找反例或确认命题；它不给方案盖章，也不替代证据与评审。

配套读法：[lanes.md](lanes.md) 给出 V1–V5 每条验证线的详细协议；[method.md](method.md) 给出证明方法与模型边界；[certificate-template.md](certificate-template.md) 是证明书模板；[review-checklist.md](review-checklist.md) 是评审勾选清单；[decision-matrix-template.md](decision-matrix-template.md) 是决策矩阵模板；[glossary.md](glossary.md) 统一术语。

---

## 1. 入口分诊：先判断"这是什么决策"

结论：入口（I1–I5）决定主线走法（R1–R5），可逆性（Type1/Type2）决定投入，`lane_mode` 决定独立性上限。分诊的出口是 W0 的 `decision-brief.md`；分诊不清，后面全部白做。

### 1.1 五类入口 I1–I5

| 入口 | 典型场景 | 默认路由 | 重点验证线 |
|---|---|---|---|
| **I1 新设计** | 新业务上线、新租户模型、新接入链路 | R1 | V1/V2/V4 |
| **I2 既有方案评审** | 架构评审、红线检查、加固方案 | R2 | V1/V2/V3 |
| **I3 事件驱动** | 泄露、越权、逃逸、错误码泄露后重设计 | R3 | V2/V1/V3 |
| **I4 工具选型** | 网关、策略引擎、证书方案、准入控制器等工具/产品选型 | R4 | V2/V3/V4/V5 |
| **I5 合规取证** | 等保、客户安全问卷、审计准备 | R5 | V3/V5 |

### 1.2 五条路由 R1–R5

同一套阶段，不同入口走不同路线；**不要每次都跑全量**。

| 路由 | 入口 | 主线走法 | 重点验证线 | 可裁剪 | 关键产物 |
|---|---|---|---|---|---|
| **R1 新建设计线** | I1 | W0 → W1 → W2 → W3 → W4 → W5 | V1/V2/V4 | V3 可后补；V5 并行 | 全量 case（契约文件 + 按需 Lean 工程） |
| **R2 既有评审线** | I2 | W0 → W1（补齐 O0/O3）→ W2 → W3 → W4 | V1/V2/V3 | V4 轻量 | 证明书 + 整改项 |
| **R3 事件倒推线** | I3 | W0 → V2（先复现）→ W1（重写选项）→ W2 → W3 → W4 | V2/V1/V3 | V4/V5 视事件影响 | 反例报告 + 新 ADR |
| **R4 选型比较线** | I4 | W0 → W1 → W2（轻量）→ W3 → W4 | V2/V3/V4/V5 | V1 只复用既有定理 | 决策矩阵 + ADR |
| **R5 合规取证线** | I5 | W0 → W2（V3/V5 先行）→ W4 → W5 | V3/V5 | W1/W3 可简化 | 证据包 + 证明书 |

### 1.3 可逆性决定投入（与结论上限）

| 可逆性 | 判据 | 验证投入 | 允许的结论档 |
|---|---|---|---|
| **Type1 不可逆** | 上线后难回退；跨信任边界；涉及租户隔离、密钥、数据出境 | 完整五线；存在"任意执行序列"不变量时必须 Lean | S / A / B（无第一方模型时见 §1.3.1，上限 B）；不接受"先上再说" |
| **Type2 可逆** | 可灰度、可回滚、影响面局部 | 轻量；只在**争议不变量**上 Lean | 有证据/可复用定理时 A（未实机验证）；无证明支撑时 B；不得 S；`claim_status` 可为 `proved`（有机器检查定理时）或 `conditional`/`unknown`；轻量模式（`light`）不得 `proved` |

判断"值不值得上 Lean"只有一个问题：**是否存在一个在任意执行序列上都必须成立、且测试覆盖不了的不变量？** 没有，就只用证据线，不要为了流程完整而形式化。

#### 1.3.1 Type1-无模型 profile（合法落点，不是放行）

Type1 的默认要求是完整五线与 Lean。但当关键控制点**不在第一方可建模范围内**（第三方平台 / vendor / 托管服务），且团队没有第一方代码、Lean 能力或建模预算时，"跳过 skill 直接上线"与"伪造一个模型"都不是可接受答案。此时允许走 Type1-无模型 profile，条件须全部满足：

1. 可逆性仍按 Type1 处理（不可逆、跨信任边界、涉及租户/密钥/数据出境之一），只是**证据来源换成外部**；
2. 文件契约不变（full 18 文件；`meta.lean_proof = false` 且无 `lean/`），V1 记 `inconclusive`（不是 skip，不得写"无需建模"）；
3. 证明书 §6 必须写模型边界与不建模的理由；§7/§8 对不适用项写「不适用（未建模）」而不是留空；§9 覆盖性论证仍须给出旁路清单与 N/k；因此只能靠外部证据的结论要在 §14 列出；`meta.deficit` 必须含 V1 缺口（owner / due / closing_evidence）；
4. 外部证据从 E1 起算：配置导出、策略快照、合同条款、审计报告、vendor 工单；关键假设缺 E2 时进 `deficit`，不得写成已实测；
5. 结论上限：`claim_status ≤ conditional`、`decision_grade ≤ B`、`decision ≤ pilot`（或 `defer`），**不得 go、不得声称 proved、不得判 A/S**；接受记录必须有 owner / 限额 / 到期（≤12 个月）/ 补偿控制，到期回 W5 复审；
6. 一旦能补第一方模型或实现级证据，必须回到完整 Type1 路径重审；profile 不降低"任意执行序列不变量"的门槛，只是把缺口显式记账。

这条 profile 与机检一致：`check_case.py` 对"无 Lean 却判 A/S"的 full case 直接 FAIL（负向测试已覆盖），所以它不是靠自觉的口头豁免。

### 1.4 W0 输入最低集（7 条）

| 序号 | 输入 | 缺失时 |
|---|---|---|
| **1** | **决策问题**：一句话，含约束与选择对象 | 建议先停，问清再动手（小任务可先标待确认） |
| **2** | **范围边界**：哪些系统/团队/数据在范围内，哪些明确不在 | 可边做边补，但 G0 前必须补齐 |
| **3** | **硬约束**：可验证的安全、合规、成本、时间、组织约束 | 建议先停，问清再动手（小任务可先标待确认） |
| **4** | **决策 owner 与签字人**：谁接受残余风险 | 建议先停，问清再动手（小任务可先标待确认） |
| **5** | **可逆性**：Type1 还是 Type2 | 可边做边补，但 G0 前必须补齐 |
| **6** | **现有证据**：配置、日志、测试、审计报告、历史事件 | 可边做边补，标"待确认" |
| **7** | **保证模式**：`secure`（默认）/ `business-first` / `observe`，降级须有接受人 | 可边做边补，但 G0 前必须选定；缺省为 `secure` |

规则：**缺 1/3/4 建议先停**——问题不清、硬约束不可验证、无人负责时，先问清比建模划算；确有把握时可先标"待确认"继续，但要尽快补齐，别把假设当事实。缺 2/5/6 可以直接开始，在 `decision-brief.md` 标"待确认"并在 G0 前补齐即可（G0 第 ⑤⑥ 项会检查 2 和 5）；第 7 项缺省按 `secure`。

---

## 2. 主线 W0–W5

| 阶段 | 目的 | 关键产物 | 门禁 |
|---|---|---|---|
| **W0 入口分诊** | 把模糊需求变成可判定、可放弃的决策 | `decision-brief.md`、`meta.json` 初值 | **G0 问题门** |
| **W1 方案发散** | 生成至少 3 个机制不同、可证伪的选项 | `options/O*/option-card.md`、`threat-model.md`、`assumptions.md` 初稿 | **G1 选项门** |
| **W2 并行验证** | 每个存活选项在五条线上取证与判定 | `lanes/logic.md`、`attack.md`、`evidence.md`、`ops.md`、`governance.md`、`lean/` | **G2 证据门** |
| **W3 收敛比较** | 硬约束先筛，再在存活选项间比较 | `decision-matrix.md`、`tradeoff.md` | **G3 收敛门** |
| **W4 决策与证明** | 把选择写成可复审的承诺 | `adr.md`、`proof-certificate.md`、`review.md`、`decision.md` | **G4 结论门** |
| **W5 变更复审** | 让结论在环境/模型/攻击面变化后失效可发现 | 更新的 `review.md`、`meta.json`、受影响 lane 报告 | 无新门禁；触发回流 |

```mermaid
flowchart LR
  W0[W0 分诊] --> W1[W1 发散]
  W1 --> V1[V1 逻辑]
  W1 --> V2[V2 攻击]
  W1 --> V3[V3 证据]
  W1 --> V4[V4 交付]
  W1 --> V5[V5 治理]
  V1 --> W3[W3 收敛]
  V2 --> W3
  V3 --> W3
  V4 --> W3
  V5 --> W3
  W3 --> W4[W4 决策与证明]
  W4 --> W5[W5 复审]
  W5 -.->|环境/模型/攻击面变化| W1
```

> **门禁判据的完整版本在本节**，按阶段给出；其他文件按编号 G0–G4 引用，评审清单可把判据展开成勾选项，但不得改变判据内容。任一项不满足 = 该门禁不通过（默认退回上一阶段）；若判断风险可控而跳过某项，在 `review.md` 记一句理由与结论上限即可。评审提问与未答动作见 [review-checklist.md](review-checklist.md) §0（不改变本节判据）。

### 2.0 对话级最小路径（不建 case 也能做方案）

用户要的是“一个可拍板的方案”，不是 18 个文件时，按同一套判据走最小路径：

| 阶段 | 对话级只做这件事 | 对应产物 |
|---|---|---|
| W0 | 先写「先看这一页（人话版）」：产品需求与来源 + 一句话威胁 + 硬约束红线与来源 + 方案成立前提与失效后果（缺数据标「假设分」）；再写决策问题/决策人/可逆性 | 回答开头的六块人话前置节 |
| W1 | O0 现状（必填）+ O1 最小改动 + O2 目标架构，机制必须不同 | 候选表 |
| W3 | 硬约束表 → 决策矩阵 → 支配性/敏感性 → 淘汰记录 + 翻转条件 | 矩阵 + 落选理由 |
| W4 | 各选项一句人话版 + 推荐结论 + 结论强度边界（模型级/未实机验证）+ 残余风险 + 谁签 + 下一步 | 结论段 |

交付物开头必须是六块人话版（见 [method.md](method.md) §15.0），之后才是细节：决策问题/硬约束 → 候选表（含 O0）→ 矩阵 → 推荐与落选理由 → 翻转条件与残余风险。只想到一个候选 = G1 不通过（补一个换信任边界/执行点/默认值的机制，或写清另外两种机制为何不可行）。先过硬约束再评分，红线不过不得靠高分补偿。升格判据见 [SKILL.md](../SKILL.md)「方案模式」。自检：`python3 scripts/first_look.py --file answer.md`（人话前置六块）与 `python3 scripts/check_proposal.py --stdin` 或 `--file answer.md`。

轻量 case（`--light`）是“要留档的对话级方案”：2 文件契约、六个固定标题，仍要求 ≥3 候选含 O0 与矩阵（`check_case.py` 已强制）。

### W0 入口分诊

- **目的**：确定入口类型、路由、可逆性与 `lane_mode`，写成一份可被否决的决策简报。
- **动作**：① 判定 I1–I5 与 R1–R5；② 判定 Type1/Type2；③ 填 7 条输入最低集（含保证模式）；其中输入 1（问题）必须带产品需求来源（PRD 标题/链接/需求文档章节或真实需求来源），输入 3（硬约束）必须逐条带来源并标一票否决项；同时写清一句话威胁（谁利用什么缺口造成什么后果）与方案成立前提（缺数据标「假设分」+ 失效后果），作为最终报告「先看这一页」的原料；④ 写"什么情况下不做"；⑤ 判定是否需要 Lean（§1.3 的判据）；⑥ 初始化 `meta.json`（`entry`、`route`、`reversibility`、`lane_mode`）。
- **产物**：`decision-brief.md`；`meta.json` 初始字段。
- **完成判据**：G0 全过；路由与 `lane_mode` 已写入简报；下一步要跑的线已列明；被裁剪的线已写理由与结论上限。
- **G0 问题门（7 项）**：① 决策问题一句话，含约束与选择对象；② 硬约束可验证（不是"更安全"这类形容词）；③ 有决策 owner 与签字人；④ 有 kill criteria / "什么情况下不做"；⑤ 可逆性判定 Type1/Type2；⑥ 范围 In/Out 写清；⑦ 保证模式已选定（缺省 `secure`；降级有接受人、到期与退出条件）。
- **出口提问卡**：按 [review-checklist.md](review-checklist.md) §0 回答 G0-Q1–Q3 并留痕；未答 = 停，不得进 W1。

### W1 方案发散

- **目的**：把"要不要做某方案"改写成"在若干机制之间比较"，并给每个选项一个可证伪的 kill criterion。
- **动作**：① 固定选项槽位：**O0 基线**（什么都不做/保持现状）、**O1 最小改动**（在现有架构上打补丁）、**O2 目标架构**（不受历史包袱限制）；至少 3 个机制不同的选项且必须含 O0（完整契约 = O0–O2 三个目录、18 文件）；**O3 替代机制**（换信任边界或执行点）为可选第 4 个选项，创建后契约变 19 文件。② 每个选项写一页 `option-card.md`：机制、信任边界、PEP/PDP、声称的不变量（PO 候选）、依赖假设、攻击面变化、成本、迁移、失效模式、kill criterion。③ 写 `threat-model.md`：资产、攻击者能力、跨信任边界入口、明确不在范围。④ 写 `assumptions.md` 初稿：每条假设对应影响的 PO、拟用证据等级、owner。
- **产物**：`options/O0-status-quo/option-card.md`、`options/O1-minimal/option-card.md`、`options/O2-target/option-card.md`（O3 可选，建议在机制确有差异时再建）；`threat-model.md`；`assumptions.md`。
- **完成判据**：每个选项都有可证伪的 kill criterion；O0 被认真评分；差异是机制差异，不是版本号差异。
- **G1 选项门（5 项）**：① ≥3 个机制不同的选项且含 O0；② 每个选项有可证伪的 kill criterion；③ 每个选项说清"让什么不可能"；④ O0 被认真评分；⑤ 差异是机制差异不是版本号差异。
- **G1 附加判据（方案模式）**：只想到一个候选 = 不通过；要么补一个换信任边界 / 执行点 / 默认值的机制，要么写清另外两种机制为何不可行并给证据。三个候选只是同方案的大小档不算通过。
- **出口提问卡**：按 §0 回答 G1-Q1–Q2 并留痕；未答 = 回退 W1 发散。

### W2 并行验证

- **目的**：对每个存活选项独立跑五条验证线，产出可合并的判定与证据指针。
- **动作**：① 按 [lanes.md](lanes.md) 执行 V1–V5；② 按 §3 选 `lane_mode`（`solo`/`team`/`independent`）；③ 每条线报告独立成文，先各自定判定，再合并；④ 合并只对齐事实，不折中结论（见 [lanes.md](lanes.md) 合并规则）；⑤ 需要 Lean 的 case 生成 `lean/` 四个文件（`lakefile.toml`、`lean-toolchain`、`Contract.lean`、`Proof.lean`），`cd cases/<case-id>/lean && lake build` 必须通过。
- **产物**：`lanes/logic.md`、`lanes/attack.md`、`lanes/evidence.md`、`lanes/ops.md`、`lanes/governance.md`；按需 `lean/`。
- **完成判据**：每个"计划内"的（选项 × 线）都有四选一判定与证据指针；被裁剪的线有理由、替代证据与结论上限；没有"应该没问题"式结论。
- **G2 证据门（每存活选项 × 每条计划内的 lane）**：给出 `pass / conditional / fail / inconclusive` 四选一 + 证据指针（文件/命令/日期/owner）；缺证据 = `inconclusive`，不得当 `pass`；不接受"应该没问题"。被裁剪的线不产生 G2 判定，但必须进 `decision-brief.md` 与 `assumptions.md` 的裁剪记录。
- **出口提问卡**：按 §0 回答 G2-Q1–Q4 并留痕；未答 = 该 claim 降档/进 deficit，不得当 `pass`。

### W3 收敛比较

- **目的**：先硬约束筛除，再在存活选项之间比较；结论必须能被证据翻转。
- **动作**：① 硬约束筛除：任一硬约束 `fail` 直接淘汰，不进入加权；红线不过不得用安全分、成本分或"综合最优"补偿；② 加权评分：安全强度、残余风险、成本、交付时间、可逆性；每个分数必须有来源（定理/证据/报价/演练）；缺数据的假设分必须标为「假设分」并写缺什么证据、翻转条件是什么（哪个指标变化会改选、谁观察）；③ 支配性检查：全维度不差且至少一维更好 → 淘汰被支配者；④ 敏感性分析：权重/成本/时间变化 10%–30%，结论是否翻转；⑤ 问题重述检查：所有选项都过不了硬约束 → 回 W0 重写问题，不是选"最不差"；⑥ 例外/豁免登记；⑦ 控制点有效性：对每个控制点问三件事——绕过面是什么、失效默认是什么、可观测性是什么，由实现层 owner 回答，不由角色推演代答；若跑了角色碰撞，按真冲突/间隙/共识过剩归档，优先处理"各自成立但无人负责"的间隙（[role-collision.md](role-collision.md)）。
- **产物**：`decision-matrix.md`、`tradeoff.md`。
- **完成判据**：每个输家有淘汰原因；翻转条件写清；没有用高分抵消硬伤；每个控制点三问有答案；角色碰撞产出的间隙有 owner 与最小修法。
- **对话级也要写**：每个输家的淘汰阶段与原因（硬约束 / 支配性 / 分数）、翻转条件（可观测指标 + 阈值 + owner）。平局写“取决于哪个权重”，不得说成唯一最优。
- **G3 收敛门（7 项）**：① 每个输家有淘汰原因（硬约束/支配性/分数）；② 分数有来源；③ 权重敏感性分析；④ 支配性检查；⑤ 问题重述检查（全失败回 W0）；⑥ 翻转条件写清；⑦ 例外/豁免有台账。
- **出口提问卡**：按 §0 回答 G3-Q1–Q3 并留痕；未答 = 矩阵结论不可用，decision 最高 `pilot`。

### W4 决策与证明

- **目的**：把选择写成可复审的承诺：ADR 记录“选了什么、放弃什么”，证明书记录“在什么模型与证据下成立”，决策页记录“批什么、凭什么、错了赔多少、怎么退、谁担”。
- **动作**：① 先写 `decision.md` 决策页：**首屏第一块「先看这一页（人话版）」**（§15.0 六块：产品需求与来源、一句话威胁、硬约束红线与来源、成立前提与失效后果/假设分、各选项一句人话版、推荐结论与强度边界）→ 决策条（决策/建议/请批金额/决策人/复审）+ 一句话业务后果 + 三十秒六问 + ①解决谁的问题（谁被保护、不解决后果、窗口、批/不批代价）+ ②选项对比（含不做/分阶段/买现成/重建；七列：安全收益/牺牲/成本/交付/可逆/不做后果/谁承担；成本给区间与口径）+ ③三道门（唯一入口/默认拒绝/策略生效；每门写机制、失效后果、最便宜绕过的成本与半衰期、状态+范围、锚点）+ ④旁路面（入口清单 N/k、检测指标+阈值+持续+处置、未覆盖补偿监控；加“看不见/停不住/撑不久”三行）+ ⑤退出、担责与接受（回退执行卡、条件发布门禁、接受记录：场景/残余 P50–P90/owner/限额/到期≤12 月/补偿/保险净损失）+ ⑥签清单（页面+附录逐文件 SHA-256、挑战日志、失效条件）；人话版之后才放模型/Lean/权重评分等细节；不出现 S/A/B/C 字母，不写“已证明安全/已解决”；② 写证明书结论层（第一层）：机器字段（三维度 + 覆盖）+ 定理速览 ≤5 条；③ 按 [certificate-template.md](certificate-template.md) 写 14 节；④ 设计图先画 §3.0 mermaid（C 组件 + B 信任边界 + F 编号数据流，标 PEP/PDP），再填 §3.2–3.4 索引与“图元素 → 模型 → 定理/PO → 证据”映射表；⑤ §8.0 画证明结构图（主张 → PO → 定理/假设/未证，✅/⚠️/❌），图与表不一致即退回；⑥ 假设账本 10 列，关键假设 S 档 ≥E2 且至少一项 I≥I2、A 档 ≥E1（E0 进 deficit 且 claim conditional）、一般假设 ≥E1；⑦ 写 `adr.md`；⑧ 非作者评审并写 `review.md`（含挑战日志：独立账号、计划/输入/命令、结果打破/未破/未试）；⑨ 把 `claim_status`、`decision`、`deficit`、`lane_mode` 写进 `meta.json`；`decision_grade` 只留 `meta.json` 与证明书内部台账，不写决策页或附录 A。
- **产物**：`proof-certificate.md`、`adr.md`、`review.md`、`decision.md`（决策页：先看这一页人话版 + 决策条 + 六问 + 三道门 + 旁路面 + 退出卡 + 条件闸门 + 签清单 + 附录 A–D）；更新 `meta.json`。
- **完成判据**：G4 全过；`python3 scripts/first_look.py --file cases/<id>/decision.md` 通过（六块齐全且在模型/Lean/矩阵之前）；决策页不出现 S/A/B/C 字母；选项表含“不做”行与牺牲/成本口径；旁路未覆盖项有补偿监控；条件为机器可判定门禁；签字绑清单哈希；证书定理全部存在且公理审计通过；`python3 scripts/report_metrics.py cases/<id>/decision.md --budget` 通过（新报告首屏算到 `## 1` 之前：人话版 + 状态句 + TLDR；full ≤50 行且 ≤1300 汉字、全文 ≤2500 汉字；light ≤40 行且 ≤650 汉字、全文 ≤1000 汉字；≥1 张图；首屏裸编号 = 0）。
- **G4 结论门（判据 18 项；评审清单展开为 20 个勾选项）**：① 决策页完整（**首屏第一块「先看这一页（人话版）」六块齐全、来源真实；缺数据假设已标假设分；红线不过未被高分补偿**、决策条、三十秒六问、解决谁的问题、选项对比七列含“不做”、三道门、旁路面、退出与接受、签清单），与附录 A–D、`meta.json` 一致；② 每节结论先行；③ 14 节齐全且顺序固定（§3.0、§8.0 图必填）；④ 状态带范围（实测·全量/实测·抽样 k/N/推演·模型/假设·未验/反例·已复现），无无范围状态；⑤ §3.0 图可渲染，含 PEP/PDP、信任边界、编号数据流，与索引表一致；⑥ 门 1 入口清单有分母（南北/东西/管理/IPv6/UDP/备用端口/DNS），门 2 有 fail-open 分支，门 3 有配置漂移/黑名单/生成器/CI；⑦ 旁路清单来自资产台账/网关/IAM/CI（N/k/N-k），每条有检测与处置，未覆盖有补偿监控；⑧ 锚点为 commit SHA + 路径:行区间 + 行内容哈希；⑨ 条件为机器谓词 + 非作者核验 + 到期 + 未满足自动降级 + 例外具名批准；⑩ 签字绑清单（逐文件 SHA-256 + 主张→证据映射 + 挑战日志）；⑪ `report_metrics.py --budget` 通过；⑫ 回退执行卡（机制/执行人/时间成本残留/成功判据/触发）齐全；⑬ 结论状态（asserted/evidenced/independently_verified/certified）带 `valid_until`，与附录 A claim 台账一致；⑭ 每个对抗控制有 `bypass_cost`（floor/slope/half_life），fingerprint/device ID 不作认证因子，无成本模型只能“有条件”；⑮ 遥测按 L1–L5（采集/解析/启用/对抗验证/分诊），分母来自资产/入口/事件类，规则存在≠启用≠测过；⑯ 响应写 MTTD/MTTC/回滚 p90 + 最近演练日 + kill switch 实测，无观测信号不得上线；⑰ 接受记录有场景/残余 P50–P90/owner/限额/到期≤12 月/补偿/保险净损失，超限升级；若主要危害属 F2–F4（授权内滥用 / 被骗 / 误操作），还需损失控制链断点（预防/准入、限损、发现、归因、处置、救济、改进）与结论上限（[method.md](method.md) §17）；⑱ `meta.adaptive`（required 时 claims/threat_scenarios/response/acceptance）与决策页、附录 A 一致，迁移字段 `claim_status`/`decision`/`decision_grade` 三处一致但不进入页面。
- **旧 case 迁移**：S/A/B/C 仍是 `decision_grade`（旧口径），仅用于内部台账与迁移；旧 case 只强制 G4 ④（状态带范围），⑬–⑱ 标“不适用（迁移）”，两个季度复审后转强制；新 case 按“状态带范围”检查。
- **W4 收尾（默认自动交付 HTML）**：`decision.md` 定稿后不再询问“要不要”；`./scripts/check.sh --case <case>` 自动运行 `render_case_report.py --case-dir <case>` 生成 `<case>/html/index.html`（并可单独重跑），随后验新鲜度并用 `check_report_html.py --case-dir <case>` 严格校验；渲染/校验失败即非零退出，不得只交 markdown 或旧 HTML。交付 HTML 时一并说明它是单文件、离线可开、链接指回源 md。报告 Hero 直接给推荐结论与强度边界/前提、速览与可跳转到证据的 chips；正文首块先给独立深色 `.verdict-box` 推荐结论，再由同一份选项源文生成 `.opt-card` 人话卡片与五列对比表，随后保留完整「先看这一页（人话版）」六块，之后才看六问/模型/Lean/评分/证据。卡片做法必须等于对应表格做法单元格；推荐行与推荐卡片高亮只由推荐结论/选项表决定。
- **出口提问卡**：按 §0 回答 G4-Q1–Q4 并留痕；未答 = 不得签 G4，退回 W4。

### W4.5 对抗与度量

- **目的**：证明型之外的控制（设备信号、检测、响应）证明不了，只能量成本、覆盖与恢复；防止把“概率信号”写成“认证因子”，把“没发现”写成“安全”。
- **动作**：① 建 claim 台账，每条标 `formal / empirical / hybrid`，状态走 `asserted → evidenced → independently_verified → certified`，带 `valid_until`；② 每条对抗控制写 `bypass_cost.floor / slope / half_life`，并写最便宜绕过；③ 遥测按 L1 采集/L2 解析/L3 启用/L4 对抗验证/L5 分诊，分母来自资产/入口/事件类；④ 响应记 MTTD/MTTC/回滚 p90、最近演练日、kill switch 实测；⑤ 残余风险写有界接受（场景/残余 P50–P90/owner/限额/到期≤12 月/补偿/保险净损失）；⑥ 同步进 `decision.md` §3 成本列、§4 三行、§5 接受与 `meta.adaptive`。
- **完成判据**：G4 ⑬–⑱ 全过；fingerprint/device ID 未作认证因子；无成本模型的结论只能“有条件”；无响应数字只能“试点”；经验型结论未冒充 proved。

### W5 变更复审

- **目的**：证明会腐烂。让"什么变化会让结论失效"可发现、可触发、可重判。
- **触发**：环境事实过期（配置、版本、证书、TTL）；模型变更（新增组件、路径、字段、豁免）；新攻击向量/CVE/事件；关键假设被证伪；架构漂移（设计图与实现不一致）；owner 离任或组织变更。
- **动作**：① 只重跑受影响的线，不必全量重做；② 更新证据日期/等级，过期证据自动降级；③ 关键不变量被打破 → 结论降 B/C，重开 W1；④ 更新 ADR 状态、证明书 §14、`review.md`、`meta.json`、索引；⑤ 记录"这次复审改变了什么结论"。
- **产物**：新的 `review.md` 记录（或追加复审段）、更新后的 `meta.json`、受影响 lane 报告与证书。
- **完成判据**：过期证据已降级；受影响线已重跑；结论已重判；若重开 W1，记录回流的触发点。

---

## 3. 执行模式：solo / team / independent

结论：**独立性是算出来的，不是声称的**。`lane_mode` 是 case 的必填字段（写进 `meta.json`）；同时写进 `decision.md` §0 与证书 §0、`review.md` 便于评审，它决定这个 case 最多能到哪一档。

| `lane_mode` | 谁来做 | 独立性现实 | 最高档位 | 记录要求 |
|---|---|---|---|---|
| `solo` | 单 Agent/单工程师：V1→V2→V3 顺序做，V4/V5 按需 | I0 self（作者自评） | **A**（S 需 I≥I2 非作者评审 + 关键假设独立验证 + 实现级验证证据） | `decision.md` §0 与证书 §0、`review.md` 标 `lane_mode: solo`；不得写"独立五线" |
| `team` | 每条线不同人；合并由非作者主持 | I1–I2（按评审人） | S（满足 G4 其他条件时） | 每线 owner + 评审人；合并记录仲裁过程 |
| `independent` | 评审者非作者；S 级至少一名 I2 非作者，最好 I3 外部 | I2–I3 | S | COI 披露 + 签署记录 + 每线独立性级别 |

规则：

1. **单 Agent 自称"五线并行"不算独立验证。** 同一上下文、同一份输入、同一套盲点，产出的是五段文字，不是五条独立证据。solo 模式建议顺序执行、独立成文，并如实写 `lane_mode: solo`。
2. **S 级硬条件**：评审者非作者且披露 COI；至少一项**关键假设**由非作者独立验证（I≥I2）；存在实现级验证证据（绑定或实机验证，不是补文档）；作者不能自签 S。A 级不设非作者复核门槛（solo/自证须如实披露）；A 级要求理论缺口登记与净收益为正。
3. **Type1 不可裁剪**：完整五线；存在"任意执行序列"不变量时必须 Lean。
4. **Type2 可裁剪**：只在争议不变量上 Lean；`claim_status` 限 `proved`/`conditional`/`unknown`；A 级不要求非作者复核（solo/自证须披露；I≥I2 非作者评审只属 S 档）；Type2 不可到 S。
5. **裁剪 ≠ inconclusive**：被裁剪的线不产生 G2 判定；建议在 `decision-brief.md` 写"裁剪理由/替代证据/结论上限"并进 `deficit`（至少写理由与上限，别让裁剪过的线冒充 `pass`）。
6. 按"选项 × 线"分派时，输入是同一份 `option-card.md` + `decision-brief.md`；输出建议统一 schema（§6），便于合并。

---

## 4. 轻量模式：两个文件装下一个可逆决策

结论：轻量模式不是"完整模式的删减版"，而是**另一种合格产出**：只生成 `meta.json` + `decision.md` 两个文件（`meta.light=true`、`reversibility=type2`、`lean_proof=null`），不建 `lanes/`、不写 14 节证明书、不建 Lean 工程；结论上限 A（有可复用机器检查定理或证据支撑）或 B（无证明支撑）。

**适用**：Type2（可逆 / 低切换成本）决策；工具选型；局部加固；争议只在 1–2 个不变量上；已有可复用机器检查定理可引用。
**不适用**：Type1（不可逆 / 高切换成本）：跨信任边界、租户隔离、密钥、数据出境等；没有 owner 或硬约束不可验证；团队没人能评审却又想标 S。

```bash
# 创建轻量 case（2 文件）
python3 scripts/new_case.py --id <case-id> --title "<标题>" --owner <角色> --out ./cases --light

# 校验轻量 case（不要求 lanes/、证明书、Lean）
./scripts/check.sh --case cases/<case-id> --no-lean
# 或
python3 scripts/check_case.py --case cases/<case-id>
```

`decision.md` 固定二级标题（六个，不得增删、改名或改编号）；六个标题之前可且必须有一段 H2「先看这一页（人话版）」（不属于六个契约标题，`check_case.py` 会单独校验六块且必须在细节之前）：

| 标题 | 必须包含 |
|---|---|
| `## 1 决策问题与范围` | 一句话问题、硬约束、in/out 范围、可逆性（固定 Type2）；前置于标题的首屏 TLDR ≤6 条（安全六问）、状态一句 |
| `## 2 选项` | **至少 3 个机制不同的选项（含 O0 基线）**，每个有 kill criterion |
| `## 3 五线要点` | V1–V5 各一段；裁剪的线写理由与结论上限 |
| `## 4 决策矩阵` | 选型图（mermaid：O0/O1/O2 → 淘汰/选定，边标硬约束与 kill criterion）+ 矩阵表：硬约束先筛，再加权；分数带来源 |
| `## 5 结论` | **claim_status / decision / deficit 三维** + 条件与残余风险 |
| `## 6 复审触发` | 触发条件、判据、owner、下一次复审日期 |

首屏与注意力预算：**决策页必须先写「先看这一页（人话版）」六块**（§15.0；full：顶部决策条之后、§0 TLDR 之前；light：顶部 TLDR 之后、`## 1` 细节之前），再放模型/Lean/评分矩阵等细节。新报告首屏（到 `## 1` 之前）= 顶部状态句/TLDR + 先看这一页六块：full ≤50 行、≤1300 汉字、全文 ≤2500 汉字；light ≤40 行、≤650 汉字、全文 ≤1000 汉字；首屏裸编号 = 0，≥1 张选型图；`python3 scripts/report_metrics.py cases/<id>/decision.md --budget` 必须通过。六个固定标题之下每节一个结论 + 至多一张表，不写长文；完整六块要放进首屏，但仍须电报体压缩，不能拿预算扩充当写长文的理由。

建 light case 同样会预建 `html/` 报告位（`.gitkeep` 占位）；`decision.md` 定稿后与完整 case 相同，`check.sh --case <case>` 默认自动渲染 `<case>/html/index.html` 并严格校验，不问要不要、不默认留空。

等级上限：light **不得** `claim_status=proved`、**不得** `decision_grade=S`；有可复用机器检查定理或证据支撑可 A（只能写"在声明条件下理论成立（未实机验证）"，且净收益不得为零/负）；无证明支撑时 B 是常态；未评级 `null` 允许。A 档允许 solo/自证但必须如实披露独立性（I0–I3）与证据来源；作者自评不得升 S。

轻量模式的三条硬规则：

1. `claim_status` 只能是 `conditional`/`unknown`，**不得 `proved`**；发现反例时该选项直接淘汰并记录（反例存在即不满足 light 的 Type2 可逆前提，应回完整流程）。
2. **"未运行"不等于 "inconclusive"**：裁剪的 claim 若由 V3 证据或既有定理支撑，记 `conditional`；无任何支撑记 `unknown`；`inconclusive` 只是 lane/G2 判定。无 Lean 且无可复用机器检查定理时最高 B；引用仓库已有 Lean 定理可 A。
3. **B 是"未验证"标记，不是"试点许可"**：试点是 `decision: pilot`，与 `decision_grade` 正交；不得用"B 级试点"免掉独立性披露（A 档允许 solo/自证但须如实披露独立性 I0–I3 与证据来源；S 档不适用于 light）。

---

## 5. 停止规则与回流

结论：**停止不是放行**。停下来的 case 必须给出 `decision`（`defer`/`pilot`/`no-go`）与 `deficit`，并把未验证项写进假设账本。

| 触发 | 回流到 | 动作 | 对结论的影响 |
|---|---|---|---|
| 任一 lane `fail`（有真实反例/不可满足） | W1 | 补选项或改机制；把反例形式化 | 该选项 C；不进入加权 |
| 硬约束全部 `fail` | W0 | 重写问题（不是选"最不差"） | 原决策问题作废 |
| 关键不变量失效 | W1 | 重开选项与证明；更新模型与证书 | 降 B/C，按 `refuted` 规则 |
| 证据过期 | W5 | 降级并重跑受影响线；必要时回 V3 | 过期证据不得支撑 S/A |
| 证据 **refuted**（被反驳） | 结论 | 记录反例/反证 | **C**，不得上线 |
| 证据 **unavailable**（没跑/不可得/未执行） | 记录 | 写进 `deficit`，给 owner 与补齐日期 | **最多 B**，不得判 C |
| 任一 lane **inconclusive**（无法验证：模型写不出/环境缺失/无权限） | 该线 | 能补证据则重跑该线；不能补则相关 claim 最多 `conditional`/`unknown` | **不得当 `pass`**；相关 claim 等级 ≤B，进 `deficit` |
| 成本 > 决策价值，或无"任意执行序列"不变量 | 停止 | 转轻量模式或只用证据线（[method.md](method.md) §9） | 不产出 S/A |
| 门禁不通过 | 原阶段 | 补齐后重过门禁 | 不得"先上线后补证" |

**不得混同**：`refuted` 是"有证据说它不成立"，`unavailable` 是"没有证据说它成立"。前者判 C，后者判最多 B；把两者混在一起，等于把"没查"洗成"没发现"。

---

## 6. 产物 × 阶段矩阵与交接 schema

结论：完整 case 契约共 18 个文件（`--lean` 再追加 4 个，共 22 个）；轻量 case（`--light`，仅 Type2）是独立的 2 文件契约：`meta.json` + `decision.md`，不要求下表其余文件、`lanes/`、证明书与 Lean。每个文件只有一个主产出阶段，后续阶段只更新。契约细节见 [meta-schema.md](meta-schema.md) 与 `scripts/check_case.py`。

**HTML 报告是定稿后的默认交付物，不占手写契约文件数**：`new_case.py` 建 case 时预建 `html/` 目录（`.gitkeep` 占位；手工建 case 也先建这个空目录），保证报告位始终存在。`decision.md` 定稿后**不再询问**；`python3 scripts/check.sh --case <case>` 通过结构/预算门后自动运行 `scripts/render_case_report.py --case-dir <case>` 生成 `<case>/html/index.html`，再做新鲜度（`--check`）和 `scripts/check_report_html.py --case-dir <case>` 严格校验。缺失会自动创建，结论或 `meta.json` 改动后每次检查自动刷新过期页面；渲染/校验失败使整次检查非零。也可直接运行该渲染命令，但交付前仍须严格校验。报告单文件、零依赖、离线可开，链接指回源 md；md 是唯一事实来源，渲染器不补造结论。

| 文件 | 主产出 | 后续更新 | 责任 |
|---|---|---|---|
| `meta.json` | W0 | W2/W4/W5 | 决策 owner |
| `decision-brief.md` | W0 | W1（贴选项） | 决策 owner |
| `threat-model.md` | W1 | W2（补向量） | V2 攻击线 |
| `assumptions.md` | W1（初稿） | W2/W4（补证据与状态） | 各线 owner |
| `options/O0-status-quo/option-card.md` | W1 | W3（补分） | 方案 owner |
| `options/O1-minimal/option-card.md` | W1 | W3 | 方案 owner |
| `options/O2-target/option-card.md` | W1 | W3 | 方案 owner |
| `lanes/logic.md` | W2 | W5 | V1 |
| `lanes/attack.md` | W2 | W5 | V2 |
| `lanes/evidence.md` | W2 | W5 | V3 |
| `lanes/ops.md` | W2 | W5 | V4 |
| `lanes/governance.md` | W2 | W5 | V5 |
| `decision-matrix.md` | W3 | W4（引用结论） | 决策 owner |
| `tradeoff.md` | W3 | W4 | 决策 owner |
| `adr.md` | W4 | W5 | 决策 owner |
| `proof-certificate.md` | W4 | W5 | V1 + 评审人 |
| `review.md` | W4 | W5 | 非作者评审人 |
| `decision.md` | W4（轻量模式主产物之一） | W5 | 决策 owner |
| `lean/`（4 文件，仅 `--lean`） | W2 | W4/W5 | V1 |
| `html/index.html`（定稿后自动交付，不计数） | W4 收尾（`check.sh --case` 自动生成） | 源文档/meta 变化后检查时自动刷新，W5 复审 | 决策 owner / 渲染器 |

**交接 schema（每条 lane 报告与每个选项之间）**：至少包含以下六个字段，缺一不可合并：

```yaml
lane: V2                      # V1–V5
option: O1-minimal            # O0–O3
verdict: fail                 # pass | conditional | fail | inconclusive
evidence_pointer:
  path: lanes/attack.md#A-12  # 报告内小节
  command: "python3 scripts/coverage.py --check"   # 可复跑命令（有则填）
  date: <YYYY-MM-DD>
  hash: <sha256 或"不适用">    # 证据工件/清单的哈希
assumptions: [A-03, A-07]     # 该判定依赖的假设 ID
deadline: <YYYY-MM-DD>        # 该判定有效期或复核期限
```

补充字段（可选但建议）：`owner`（谁做的）、`independence`（I0–I3）、`lane_mode`（solo/team/independent）、`residual`（残余风险一句话）。合并规则与仲裁见 [lanes.md](lanes.md) §7。

---

## 7. 失败模式

| # | 失败模式 | 典型表现 | 纠正 |
|---|---|---|---|
| 1 | **单方案推销** | 只有 O2，没有 O0/O3，选项之间只是版本号差异 | 强制补齐机制不同的选项；O0 必须认真评分 |
| 2 | **证明当裁判** | 先定方案，再补定理；kill criterion 现编 | 先写 kill criterion，再决定证什么 |
| 3 | **用分数抵消硬伤** | 隔离不达标但成本分高 | 硬约束先筛，`fail` 直接淘汰 |
| 4 | **并行变串行** | V3 等 V1、V2 等 V3，最后一条线说了算 | 各线独立产出，最后对齐事实 |
| 5 | **折中结论** | 每条线各让一步，拼出一个谁都不满足的方案 | 只对齐事实，不折中结论；不满足就淘汰 |
| 6 | **等级通胀** | A 写成"已验证"、B 写成"已证明安全"、C 写成"基本没问题" | G4 对照证据等级；只允许声明范围内表述 |
| 7 | **模型腐烂** | 配置/代码变了，定理与证书没变 | W5 触发 + 证据有效期 + CI 重建 |
| 8 | **过度形式化** | 为 3 行配置写 500 行模型 | 先问"有没有任意序列不变量" |
| 9 | **证据过期不降级** | 半年前的审计报告仍在支撑 S/A | `valid_until` 到期自动降级 |
| 10 | **refuted / unavailable 混同** | "没查到问题"被写成"通过" | 分开记录；前者 C，后者最多 B |
| 11 | **AI：文档复述当执行** | 声称"已跑 `check.sh`/`lake build`"，实际没跑或只看过文档 | 证据必须给命令 + 原始输出 + 哈希；没跑记 `unavailable` |
| 12 | **AI：假定理名/假文件** | 引用一个不存在的 `theorem`、`lanes/*.md` 或脚本参数 | 定理名必须能在 `assets/lean/` 中检索到；不确定用占位符并标"以资产为准" |
| 13 | **AI：编造日志/日期/哈希** | 日志行看起来合理但没有工件；日期整齐划一 | 只记录可复跑命令与真实输出；哈希必须可重算 |
| 14 | **AI：把模型边界当免责** | "反正模型不覆盖侧信道，所以不写边界" | 边界是结论作用域；不覆盖项必须进假设账本并给兜底证据 |
| 15 | **AI：solo 冒充独立评审** | 同一 Agent 用两个角色写"评审通过" | 如实写 `lane_mode: solo`；S 级必须非作者；AI 评审要披露 |
| 16 | **AI：无来源数字** | 覆盖率、向量数、成本数字没有清单与命令支撑 | 只写清单内分子/分母并注明来源；可参考 `assets/vectors/k8s-escape.yaml` + `scripts/coverage.py` 的 6/18 口径 |

---

## 8. 业务分析轨道（Type=business）

结论：业务 case 走**另一条轨道**——用决策矩阵与业务约束分析，不产出 S/A/B/C，不强制 Lean，也不宣称"业务正确性已证明"。

| 项 | 安全轨道 | 业务轨道（`type: business`） |
|---|---|---|
| 核心问题 | 攻击者能否破坏声明的不变量 | 在给定约束与数据下，哪个方案更符合业务目标 |
| 主要工具 | Lean + 证据 + 五线 | [decision-matrix-template.md](decision-matrix-template.md) + [business-constraints.md](business-constraints.md) |
| 结论档位 | S/A/B/C（`decision_grade`） | 不适用；`decision_grade: null` |
| 形式化 | 有争议不变量时必须 | 不强制；需要时另开安全 case |
| 证据 | E0–E3 | EB0–EB3（业务证据等级） |
| 产物 | 证明书 14 节 | **business decision record**（`decision.md` + `decision-matrix.md` + `adr.md`） |
| 允许表述 | "在模型 M 与假设 A 下，P 已机器检查" | "在给定约束与数据下，推荐 X，条件 Y，证据等级 EBk" |
| 禁止表述 | "已证明安全" | "业务正确性已证明"、"必然盈利/合规" |

规则：

1. 业务 case 仍按 18 文件契约生成；`proof-certificate.md` 逐节写 "N/A（业务轨道）" 与理由，不填 S/A/B/C，不写 Lean 定理。
2. 业务结论必须有可复核的数据来源（EB2/EB3）与约束来源；没有数据的推荐只能标"待验证假设"。
3. 业务 case 中出现安全不变量（如"财务审批不可自批"）时，拆出独立的安全 case 走五线，不在业务矩阵里冒充已证明。
4. `meta.json` 的 `claim_status` 在业务 case 只表示"推荐是否有条件"（`conditional`/`unknown`），不得写 `proved` 的安全/正确性含义。

---

## 相关文件

- 五条线的详细协议与独立性级别：[lanes.md](lanes.md)
- 证明方法、模型边界、证据等级：[method.md](method.md)
- 证明书 14 节：[certificate-template.md](certificate-template.md)
- 评审勾选清单：[review-checklist.md](review-checklist.md)
- 决策矩阵与轻量决策：[decision-matrix-template.md](decision-matrix-template.md)
- 业务约束分析：[business-constraints.md](business-constraints.md)
- 术语与标准映射：[glossary.md](glossary.md)
- `meta.json` 字段：[meta-schema.md](meta-schema.md)
- 完整可编译示例：[examples/tenant-isolation/proof-certificate.md](../examples/tenant-isolation/proof-certificate.md)
- Lean 合同与模型边界：[../assets/lean/README.md](../assets/lean/README.md)
