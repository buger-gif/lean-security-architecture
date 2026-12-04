# 工作流：案例驱动的安全架构决策

> **默认建议而非行政流水线**：本文件的阶段、动作、产物与门禁按决策可逆性、风险和现有证据缩放；裁剪或跳过时在 `review.md`/`deficit` 记一句理由与结论上限即可。唯一硬约束是对外安全声称的底线：不得把未证内容写成"已证明安全/可上线"，A 级需要证据与独立性，`refuted` 不得写成可上线，结论等级必须与证据匹配。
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
| **Type1 不可逆** | 上线后难回退；跨信任边界；涉及租户隔离、密钥、数据出境 | 完整五线；存在"任意执行序列"不变量时必须 Lean | A 或 B；不接受"先上再说" |
| **Type2 可逆** | 可灰度、可回滚、影响面局部 | 轻量；只在**争议不变量**上 Lean | 有证据/可复用定理时 B；无证明支撑时 C（C 是"未验证"标记，不是"试点许可"）；不得写 A；`claim_status` 可为 `proved`（有机器检查定理时）或 `conditional`/`unknown`；轻量模式（`light`）不得 `proved` |

判断"值不值得上 Lean"只有一个问题：**是否存在一个在任意执行序列上都必须成立、且测试覆盖不了的不变量？** 没有，就只用证据线，不要为了流程完整而形式化。

### 1.4 W0 输入最低集（6 条）

| 序号 | 输入 | 缺失时 |
|---|---|---|
| **1** | **决策问题**：一句话，含约束与选择对象 | 建议先停，问清再动手（小任务可先标待确认） |
| **2** | **范围边界**：哪些系统/团队/数据在范围内，哪些明确不在 | 可边做边补，但 G0 前必须补齐 |
| **3** | **硬约束**：可验证的安全、合规、成本、时间、组织约束 | 建议先停，问清再动手（小任务可先标待确认） |
| **4** | **决策 owner 与签字人**：谁接受残余风险 | 建议先停，问清再动手（小任务可先标待确认） |
| **5** | **可逆性**：Type1 还是 Type2 | 可边做边补，但 G0 前必须补齐 |
| **6** | **现有证据**：配置、日志、测试、审计报告、历史事件 | 可边做边补，标"待确认" |

规则：**缺 1/3/4 建议先停**——问题不清、硬约束不可验证、无人负责时，先问清比建模划算；确有把握时可先标"待确认"继续，但要尽快补齐，别把假设当事实。缺 2/5/6 可以直接开始，在 `decision-brief.md` 标"待确认"并在 G0 前补齐即可（G0 第 ⑤⑥ 项会检查 2 和 5）。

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

> **门禁判据的完整版本在本节**，按阶段给出；其他文件按编号 G0–G4 引用，评审清单可把判据展开成勾选项，但不得改变判据内容。任一项不满足 = 该门禁不通过（默认退回上一阶段）；若判断风险可控而跳过某项，在 `review.md` 记一句理由与结论上限即可。

### W0 入口分诊

- **目的**：确定入口类型、路由、可逆性与 `lane_mode`，写成一份可被否决的决策简报。
- **动作**：① 判定 I1–I5 与 R1–R5；② 判定 Type1/Type2；③ 填 6 条输入最低集；④ 写"什么情况下不做"；⑤ 判定是否需要 Lean（§1.3 的判据）；⑥ 初始化 `meta.json`（`entry`、`route`、`reversibility`、`lane_mode`）。
- **产物**：`decision-brief.md`；`meta.json` 初始字段。
- **完成判据**：G0 全过；路由与 `lane_mode` 已写入简报；下一步要跑的线已列明；被裁剪的线已写理由与结论上限。
- **G0 问题门（6 项）**：① 决策问题一句话，含约束与选择对象；② 硬约束可验证（不是"更安全"这类形容词）；③ 有决策 owner 与签字人；④ 有 kill criteria / "什么情况下不做"；⑤ 可逆性判定 Type1/Type2；⑥ 范围 In/Out 写清。

### W1 方案发散

- **目的**：把"要不要做某方案"改写成"在若干机制之间比较"，并给每个选项一个可证伪的 kill criterion。
- **动作**：① 固定选项槽位：**O0 基线**（什么都不做/保持现状）、**O1 最小改动**（在现有架构上打补丁）、**O2 目标架构**（不受历史包袱限制）；至少 3 个机制不同的选项且必须含 O0（完整契约 = O0–O2 三个目录、18 文件）；**O3 替代机制**（换信任边界或执行点）为可选第 4 个选项，创建后契约变 19 文件。② 每个选项写一页 `option-card.md`：机制、信任边界、PEP/PDP、声称的不变量（PO 候选）、依赖假设、攻击面变化、成本、迁移、失效模式、kill criterion。③ 写 `threat-model.md`：资产、攻击者能力、跨信任边界入口、明确不在范围。④ 写 `assumptions.md` 初稿：每条假设对应影响的 PO、拟用证据等级、owner。
- **产物**：`options/O0-status-quo/option-card.md`、`options/O1-minimal/option-card.md`、`options/O2-target/option-card.md`（O3 可选，建议在机制确有差异时再建）；`threat-model.md`；`assumptions.md`。
- **完成判据**：每个选项都有可证伪的 kill criterion；O0 被认真评分；差异是机制差异，不是版本号差异。
- **G1 选项门（5 项）**：① ≥3 个机制不同的选项且含 O0；② 每个选项有可证伪的 kill criterion；③ 每个选项说清"让什么不可能"；④ O0 被认真评分；⑤ 差异是机制差异不是版本号差异。

### W2 并行验证

- **目的**：对每个存活选项独立跑五条验证线，产出可合并的判定与证据指针。
- **动作**：① 按 [lanes.md](lanes.md) 执行 V1–V5；② 按 §3 选 `lane_mode`（`solo`/`team`/`independent`）；③ 每条线报告独立成文，先各自定判定，再合并；④ 合并只对齐事实，不折中结论（见 [lanes.md](lanes.md) 合并规则）；⑤ 需要 Lean 的 case 生成 `lean/` 四个文件（`lakefile.toml`、`lean-toolchain`、`Contract.lean`、`Proof.lean`），`cd cases/<case-id>/lean && lake build` 必须通过。
- **产物**：`lanes/logic.md`、`lanes/attack.md`、`lanes/evidence.md`、`lanes/ops.md`、`lanes/governance.md`；按需 `lean/`。
- **完成判据**：每个"计划内"的（选项 × 线）都有四选一判定与证据指针；被裁剪的线有理由、替代证据与结论上限；没有"应该没问题"式结论。
- **G2 证据门（每存活选项 × 每条计划内的 lane）**：给出 `pass / conditional / fail / inconclusive` 四选一 + 证据指针（文件/命令/日期/owner）；缺证据 = `inconclusive`，不得当 `pass`；不接受"应该没问题"。被裁剪的线不产生 G2 判定，但必须进 `decision-brief.md` 与 `assumptions.md` 的裁剪记录。

### W3 收敛比较

- **目的**：先硬约束筛除，再在存活选项之间比较；结论必须能被证据翻转。
- **动作**：① 硬约束筛除：任一硬约束 `fail` 直接淘汰，不进入加权；② 加权评分：安全强度、残余风险、成本、交付时间、可逆性；每个分数必须有来源（定理/证据/报价/演练）；③ 支配性检查：全维度不差且至少一维更好 → 淘汰被支配者；④ 敏感性分析：权重/成本/时间变化 10%–30%，结论是否翻转；⑤ 问题重述检查：所有选项都过不了硬约束 → 回 W0 重写问题，不是选"最不差"；⑥ 例外/豁免登记。
- **产物**：`decision-matrix.md`、`tradeoff.md`。
- **完成判据**：每个输家有淘汰原因；翻转条件写清；没有用高分抵消硬伤。
- **G3 收敛门（7 项）**：① 每个输家有淘汰原因（硬约束/支配性/分数）；② 分数有来源；③ 权重敏感性分析；④ 支配性检查；⑤ 问题重述检查（全失败回 W0）；⑥ 翻转条件写清；⑦ 例外/豁免有台账。

### W4 决策与证明

- **目的**：把选择写成可复审的承诺：ADR 记录"选了什么、放弃什么"，证明书记录"在什么模型与证据下成立"，决策卡记录"怎么上线、怎么复审"。
- **动作**：① 先写证明书结论层（第一层）：结论卡（三维度 `claim_status` / `decision` / `deficit` + 决策建议档位 `decision_grade` / 覆盖 / 未证 / 关键条件 / 残余风险 / 下一步）+ 定理速览 ≤5 条（建议 3–5 条）；② 按 [certificate-template.md](certificate-template.md) 写 14 节；③ 设计图按 **D2 组件 + D3 信任边界 + D4 数据流**，标 PEP/PDP，并填"图元素 → 模型 → 定理/PO → 证据"对应表；④ 假设账本 10 列，A 级假设 ≥E2；⑤ 写 `adr.md`；⑥ 非作者评审并写 `review.md`；⑦ 把 `claim_status`、`decision`、`deficit`、`decision_grade`、`lane_mode` 写进 `meta.json` 与证书结论卡。
- **产物**：`proof-certificate.md`、`adr.md`、`review.md`、`decision.md`（1 页决策卡，完整模式也生成）；更新 `meta.json`。
- **完成判据**：G4 全过；三维度（`claim_status`/`decision`/`deficit`）与 A–D 档位互相一致；证书里的定理全部存在于 `assets/lean/` 且公理审计通过。
- **G4 结论门（10 项）**：① 1 页结论卡完整（三维度 + 定理速览≤5 条）；② 每节结论先行；③ 14 节齐全且顺序固定；④ 等级与证据匹配（A/B 硬规则；A 档要求覆盖实测 100%、`out_of_scope` 为空）；⑤ 设计图含 PEP/PDP、信任边界、编号数据流 + 图↔定理对应表；⑥ 假设账本 10 列且 A 级假设≥E2；⑦ 证书引用的定理全部存在于资产且公理审计通过；⑧ 覆盖性引用 vectors 清单版本/哈希/分子分母；⑨ 残余风险有 owner/复审日期/触发；⑩ 评审记录含非作者/COI 披露（A 级必需）。

> A–D 是 `decision_grade`（决策建议档位），不是"真值等级"；三个维度与 A–D 的定义见 [method.md](method.md) §1 与 [certificate-template.md](certificate-template.md) 结论卡。硬规则：`refuted` → D；证据 `unavailable` → 最多 C 且不得判 D；任何 `out_of_scope` 非空 → 最高 B；B 只能写"在声明条件下通过检查"。

### W5 变更复审

- **目的**：证明会腐烂。让"什么变化会让结论失效"可发现、可触发、可重判。
- **触发**：环境事实过期（配置、版本、证书、TTL）；模型变更（新增组件、路径、字段、豁免）；新攻击向量/CVE/事件；关键假设被证伪；架构漂移（设计图与实现不一致）；owner 离任或组织变更。
- **动作**：① 只重跑受影响的线，不必全量重做；② 更新证据日期/等级，过期证据自动降级；③ 关键不变量被打破 → 结论降 C/D，重开 W1；④ 更新 ADR 状态、证明书 §14、`review.md`、`meta.json`、索引；⑤ 记录"这次复审改变了什么结论"。
- **产物**：新的 `review.md` 记录（或追加复审段）、更新后的 `meta.json`、受影响 lane 报告与证书。
- **完成判据**：过期证据已降级；受影响线已重跑；结论已重判；若重开 W1，记录回流的触发点。

---

## 3. 执行模式：solo / team / independent

结论：**独立性是算出来的，不是声称的**。`lane_mode` 是 case 的必填字段（写进 `meta.json`）；同时写进证明书结论卡与 `review.md` 便于评审，它决定这个 case 最多能到哪一档。

| `lane_mode` | 谁来做 | 独立性现实 | 最高档位 | 记录要求 |
|---|---|---|---|---|
| `solo` | 单 Agent/单工程师：V1→V2→V3 顺序做，V4/V5 按需 | I0 self（作者自评） | **B**（A 需非作者评审） | 证书结论卡与 `review.md` 标 `lane_mode: solo`；不得写"独立五线" |
| `team` | 每条线不同人；合并由非作者主持 | I1–I2（按评审人） | A（满足 G4 其他条件时） | 每线 owner + 评审人；合并记录仲裁过程 |
| `independent` | 评审者非作者；A 级至少一名 I2 非作者，最好 I3 外部 | I2–I3 | A | COI 披露 + 签署记录 + 每线独立性级别 |

规则：

1. **单 Agent 自称"五线并行"不算独立验证。** 同一上下文、同一份输入、同一套盲点，产出的是五段文字，不是五条独立证据。solo 模式建议顺序执行、独立成文，并如实写 `lane_mode: solo`。
2. **A 级硬条件**：评审者非作者且披露 COI；至少一项 A 级假设由非作者独立验证（I≥I2）；作者不能自签 A。
3. **Type1 不可裁剪**：完整五线；存在"任意执行序列"不变量时必须 Lean。
4. **Type2 可裁剪**：只在争议不变量上 Lean；`claim_status` 限 `proved`/`conditional`/`unknown`；A 级仍要求非作者评审。
5. **裁剪 ≠ inconclusive**：被裁剪的线不产生 G2 判定；建议在 `decision-brief.md` 写"裁剪理由/替代证据/结论上限"并进 `deficit`（至少写理由与上限，别让裁剪过的线冒充 `pass`）。
6. 按"选项 × 线"分派时，输入是同一份 `option-card.md` + `decision-brief.md`；输出建议统一 schema（§6），便于合并。

---

## 4. 轻量模式：两个文件装下一个可逆决策

结论：轻量模式不是"完整模式的删减版"，而是**另一种合格产出**：只生成 `meta.json` + `decision.md` 两个文件（`meta.light=true`、`reversibility=type2`、`lean_proof=null`），不建 `lanes/`、不写 14 节证明书、不建 Lean 工程；结论上限 B/C。

**适用**：Type2（可逆 / 低切换成本）决策；工具选型；局部加固；争议只在 1–2 个不变量上；已有可复用机器检查定理可引用。
**不适用**：Type1（不可逆 / 高切换成本）：跨信任边界、租户隔离、密钥、数据出境等；没有 owner 或硬约束不可验证；团队没人能评审却又想标 A。

```bash
# 创建轻量 case（2 文件）
python3 scripts/new_case.py --id <case-id> --title "<标题>" --owner <角色> --out ./cases --light

# 校验轻量 case（不要求 lanes/、证明书、Lean）
./scripts/check.sh --case cases/<case-id> --no-lean
# 或
python3 scripts/check_case.py --case cases/<case-id>
```

`decision.md` 固定二级标题（六个，不得增删、改名或改编号）：

| 标题 | 必须包含 |
|---|---|
| `## 1 决策问题与范围` | 一句话问题、硬约束、in/out 范围、可逆性（固定 Type2） |
| `## 2 选项` | **O0 基线 + 至少 3 个机制不同选项**，每个有 kill criterion |
| `## 3 五线要点` | V1–V5 各一段；裁剪的线写理由与结论上限 |
| `## 4 决策矩阵` | 矩阵表：硬约束先筛，再加权；分数带来源 |
| `## 5 结论` | **claim_status / decision / deficit 三维** + 条件与残余风险 |
| `## 6 复审触发` | 触发条件、判据、owner、下一次复审日期 |

等级上限：light **不得** `claim_status=proved`、**不得** `decision_grade=A`；有可复用机器检查定理或证据支撑可 B（只能写"在声明条件下通过检查"）；无证明支撑时 C 是常态；未评级 `null` 允许。轻量不等于降低独立性：B 档仍需说明证据来源，作者自评不得升档。

轻量模式的三条硬规则：

1. `claim_status` 只能是 `conditional`/`unknown`，**不得 `proved`**；发现反例时该选项直接淘汰并记录（反例存在即不满足 light 的 Type2 可逆前提，应回完整流程）。
2. **"未运行"不等于 "inconclusive"**：裁剪的 claim 若由 V3 证据或既有定理支撑，记 `conditional`；无任何支撑记 `unknown`；`inconclusive` 只是 lane/G2 判定。无 Lean 且无可复用机器检查定理时最高 C；引用仓库已有 Lean 定理可 B。
3. **C 是"未验证"标记，不是"试点许可"**：试点是 `decision: pilot`，与 `decision_grade` 正交；不得用"C 级试点"免掉非作者评审（B 档仍需证据来源，A 档不适用于 light）。

---

## 5. 停止规则与回流

结论：**停止不是放行**。停下来的 case 必须给出 `decision`（`defer`/`pilot`/`no-go`）与 `deficit`，并把未验证项写进假设账本。

| 触发 | 回流到 | 动作 | 对结论的影响 |
|---|---|---|---|
| 任一 lane `fail`（有真实反例/不可满足） | W1 | 补选项或改机制；把反例形式化 | 该选项 D；不进入加权 |
| 硬约束全部 `fail` | W0 | 重写问题（不是选"最不差"） | 原决策问题作废 |
| 关键不变量失效 | W1 | 重开选项与证明；更新模型与证书 | 降 C/D，按 `refuted` 规则 |
| 证据过期 | W5 | 降级并重跑受影响线；必要时回 V3 | 过期证据不得支撑 A/B |
| 证据 **refuted**（被反驳） | 结论 | 记录反例/反证 | **D**，不得上线 |
| 证据 **unavailable**（没跑/不可得/未执行） | 记录 | 写进 `deficit`，给 owner 与补齐日期 | **最多 C**，不得判 D |
| 任一 lane **inconclusive**（无法验证：模型写不出/环境缺失/无权限） | 该线 | 能补证据则重跑该线；不能补则相关 claim 最多 `conditional`/`unknown` | **不得当 `pass`**；相关 claim 等级 ≤C，进 `deficit` |
| 成本 > 决策价值，或无"任意执行序列"不变量 | 停止 | 转轻量模式或只用证据线（[method.md](method.md) §9） | 不产出 A |
| 门禁不通过 | 原阶段 | 补齐后重过门禁 | 不得"先上线后补证" |

**不得混同**：`refuted` 是"有证据说它不成立"，`unavailable` 是"没有证据说它成立"。前者判 D，后者判 C；把两者混在一起，等于把"没查"洗成"没发现"。

---

## 6. 产物 × 阶段矩阵与交接 schema

结论：完整 case 契约共 18 个文件（`--lean` 再追加 4 个，共 22 个）；轻量 case（`--light`，仅 Type2）是独立的 2 文件契约：`meta.json` + `decision.md`，不要求下表其余文件、`lanes/`、证明书与 Lean。每个文件只有一个主产出阶段，后续阶段只更新。契约细节见 [meta-schema.md](meta-schema.md) 与 `scripts/check_case.py`。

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
| 6 | **等级通胀** | B 写成"已证明安全"；C 写成"基本没问题" | G4 对照证据等级；只允许声明范围内表述 |
| 7 | **模型腐烂** | 配置/代码变了，定理与证书没变 | W5 触发 + 证据有效期 + CI 重建 |
| 8 | **过度形式化** | 为 3 行配置写 500 行模型 | 先问"有没有任意序列不变量" |
| 9 | **证据过期不降级** | 半年前的审计报告仍在支撑 A | `valid_until` 到期自动降级 |
| 10 | **refuted / unavailable 混同** | "没查到问题"被写成"通过" | 分开记录；前者 D，后者最多 C |
| 11 | **AI：文档复述当执行** | 声称"已跑 `check.sh`/`lake build`"，实际没跑或只看过文档 | 证据必须给命令 + 原始输出 + 哈希；没跑记 `unavailable` |
| 12 | **AI：假定理名/假文件** | 引用一个不存在的 `theorem`、`lanes/*.md` 或脚本参数 | 定理名必须能在 `assets/lean/` 中检索到；不确定用占位符并标"以资产为准" |
| 13 | **AI：编造日志/日期/哈希** | 日志行看起来合理但没有工件；日期整齐划一 | 只记录可复跑命令与真实输出；哈希必须可重算 |
| 14 | **AI：把模型边界当免责** | "反正模型不覆盖侧信道，所以不写边界" | 边界是结论作用域；不覆盖项必须进假设账本并给兜底证据 |
| 15 | **AI：solo 冒充独立评审** | 同一 Agent 用两个角色写"评审通过" | 如实写 `lane_mode: solo`；A 级必须非作者；AI 评审要披露 |
| 16 | **AI：无来源数字** | 覆盖率、向量数、成本数字没有清单与命令支撑 | 只写清单内分子/分母并注明来源；可参考 `assets/vectors/k8s-escape.yaml` + `scripts/coverage.py` 的 6/18 口径 |

---

## 8. 业务分析轨道（Type=business）

结论：业务 case 走**另一条轨道**——用决策矩阵与业务约束分析，不产出 A/B/C/D，不强制 Lean，也不宣称"业务正确性已证明"。

| 项 | 安全轨道 | 业务轨道（`type: business`） |
|---|---|---|
| 核心问题 | 攻击者能否破坏声明的不变量 | 在给定约束与数据下，哪个方案更符合业务目标 |
| 主要工具 | Lean + 证据 + 五线 | [decision-matrix-template.md](decision-matrix-template.md) + [business-constraints.md](business-constraints.md) |
| 结论档位 | A/B/C/D（`decision_grade`） | 不适用；`decision_grade: null` |
| 形式化 | 有争议不变量时必须 | 不强制；需要时另开安全 case |
| 证据 | E0–E3 | EB0–EB3（业务证据等级） |
| 产物 | 证明书 14 节 | **business decision record**（`decision.md` + `decision-matrix.md` + `adr.md`） |
| 允许表述 | "在模型 M 与假设 A 下，P 已机器检查" | "在给定约束与数据下，推荐 X，条件 Y，证据等级 EBk" |
| 禁止表述 | "已证明安全" | "业务正确性已证明"、"必然盈利/合规" |

规则：

1. 业务 case 仍按 18 文件契约生成；`proof-certificate.md` 逐节写 "N/A（业务轨道）" 与理由，不填 A–D，不写 Lean 定理。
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
