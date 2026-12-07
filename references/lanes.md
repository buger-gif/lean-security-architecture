# 验证线协议：V1–V5

> **默认建议而非行政流水线**：五线是默认的检查视角，可按可逆性、风险与证据充分度裁剪（solo 小 case 可只跑关键线）；裁剪要进 `deficit` 并写下结论上限。硬底线只有安全声称：不得把未证内容写成"已证明安全/可上线"，S 级需要证据与独立性，`refuted` 不得写成可上线，等级必须与证据匹配。
> 一条验证线（lane）回答一个问题、产出一份可合并的报告、给一个四选一判定。
> 五条线不是"五个章节"，而是五种**独立取证角度**：V1 模型内、V2 攻击者视角、V3 现实证据、V4 上线运维、V5 组织治理。
> 回到流程见 [workflows.md](workflows.md)；证据等级与模型边界见 [method.md](method.md)。

所有线的共性规则：

- 判定只能是 `pass` / `conditional` / `fail` / `inconclusive` 四选一，不接受"应该没问题"。
- 每条判定必须带证据指针（文件 + 命令 + 日期 + owner）；缺证据 = `inconclusive`。
- 各线独立成文；合并时只对齐事实，不折中结论（§7）。
- 可裁剪的线建议写"裁剪理由 / 替代证据 / 结论上限"，并进入 `deficit`（至少写理由与上限，别让裁剪冒充 `pass`）。

---

## 1. 独立性与 lane_mode

结论：独立性不是"有没有另一个人看过"，而是**证据由谁、以什么方式产生**。独立性级别按证据项记录，case 的整体档位受最弱的关键项限制。

### 1.1 独立性级别 I0–I3

> 这里的 I0–I3 只描述**评审独立性**，与入口类型 I1–I5 是两套编号，不要混用。

| 级别 | 名称 | 定义 | 能支撑的最高档 | 记录位置 |
|---|---|---|---|---|
| **I0** | self | 作者自己验证/自评 | A（不能自签 S） | `review.md` 标 `independence: I0` |
| **I1** | AI-assisted disclosed | AI 辅助，披露工具、模型、提示与输出；人做过复核 | A（AI 复核不构成非作者评审）；可作为 V2/V3 的辅助取证 | `review.md` + 证据表 `independence` 列 |
| **I2** | non-author human review | 非作者的人类评审/独立复跑 | S（配 COI 披露） | `review.md` 签署 |
| **I3** | external auditor | 外部审计/第三方评估 | S（最强；仍受 scope 限制） | 审计报告 + `review.md` |

规则：

1. **S 级要求 ≥I2 且 COI 披露**：至少一名非作者评审人；至少一项关键假设由 I≥I2 独立验证；评审人签署"独立、无利益冲突（或已披露）"。
2. 作者不能给自己的 S 级结论签字。AI 不能以任何身份替代 I2（AI 产出的复核最多算 I1，且必须披露）。
3. 独立性按**证据项**记录：一个 case 可以 V1 是 I2、V3 是 I0；整体档位被关键项的最弱独立性限制。
4. `lane_mode` 必须写进 `meta.json` 与证明书结论卡（以及 `review.md`）：

| `lane_mode` | 含义 | 独立性现实 | 最高档 |
|---|---|---|---|
| `solo` | 单 Agent/单工程师顺序做完五线 | I0（自评） | A |
| `team` | 每条线不同人 | I1–I2（按人） | S |
| `independent` | 评审者非作者，S 级含 I2/I3 | I2–I3 | S |

**单 Agent 自称"五线并行"不算独立验证**：同一上下文、同一输入、同一盲点，产出的是五段文字。solo 建议顺序执行并如实标注。

---

## 2. V1 逻辑线（Lean）

**回答**：在声明的模型内，声称的不变量是否对所有可达状态成立？

### 2.1 目的与输入

- 目的：把"攻击者不能做 X"写成 Lean 命题，给出证明或反例；同时暴露模型与现实的鸿沟。
- 输入：`option-card.md` 的声称不变量、`threat-model.md` 的资产与边界、[../assets/lean/Contract.lean](../assets/lean/Contract.lean)（v1.1）、[lean-patterns.md](lean-patterns.md)。
- 输出：`lanes/logic.md`；需要 Lean 时 `lean/Proof.lean`（case 内 Lean 工程：`lakefile.toml`、`lean-toolchain`、`Contract.lean`、`Proof.lean`，`cd cases/<case-id>/lean && lake build` 必须通过）。

### 2.2 建模步骤（Contract v1.1 写法）

1. **切片**：选一条关键路径（例：租户 A 的主体尝试写租户 B 的对象）。`State` 只放与属性相关的字段；`Event` 放所有跨边界动作，**包括 read 这种"看似无害"的动作**。
2. **先写 `RawStep`**：一个**无授权前提的过近似迁移关系**——任意主体对任意资源都可以尝试任意事件。它描述"系统物理上可能收到什么请求"，不代表"允许"。
3. **再写 `Authorized` guard**：把 PDP 语义写成 `Authorized : State → Event → Prop`（默认拒绝、租户边界、配额等）。
4. **定义 `Step`**：`Step` 必须是 `RawStep` 与 `Authorized` 的**组合**，而不是每个构造子各自带授权前提；读事件另加 `SameTenant` 前提（读不跨租户）。证明：
   - `step_iff_raw_authorized : Step s e s' ↔ RawStep s e s' ∧ Authorized s e`；
   - `wellformed_step_authorized`：所有良构 `Step` 都携带授权——它只是**消去器**，引用时必须说明这一点；
   - `read_only_same_tenant` / `cross_tenant_read_impossible`：读操作的租户边界。
5. **目标映射表**：自然语言目标 → Lean 谓词 → 映射理由 → 不覆盖部分。表里每行都要能指回 `threat-model.md` 的资产或边界。
6. **反例优先**：先尝试构造 `¬ Goal` 或一个可达坏状态；记录尝试（取反主定理、组合字段、失败开放、旁路/豁免）。找不到再证。
7. **证明**：证不出来时优先怀疑模型缺分支（deny/error/revoke/超时），而不是加公理或加前提把命题变弱。
8. **非空虚**：给出 `raw_unauthorized_possible`（存在未授权的 `RawStep`，说明 guard 不是恒真）+ 至少一个可达状态 witness；再给一个**区分 witness**（严格策略成立、放宽策略可逃逸，如 `strict_no_escape` / `strict_witness` / `lax_admits_escape` 这类对照，具体定理名以 `assets/lean` 实际资产为准）。
9. **公理审计**：白名单 `propext`、`Classical.choice`、`Quot.sound`；出现 `sorryAx` 即未完成；`Audit.lean` 由 `scripts/gen_axiom_audit.py` 全量生成，不要手改（见 [method.md](method.md) §8）。

### 2.3 产物：`lanes/logic.md`

最低内容：

| 部分 | 要求 |
|---|---|
| PO 表 | 编号 / 主张 / Lean 命题 / 定理名 / 状态 / 证据指针 |
| 模型边界 | In / Out / Out 的兜底证据（不覆盖读返回内容、错误码/存在性/时序/大小等侧信道） |
| 反例尝试 | 每条尝试的攻击方式、结果、失败原因 |
| 非空虚 | 可达 witness + 区分 witness |
| 公理审计 | 命令与输出摘要；白名单之外的公理必须为零 |
| 裁剪记录 | 未建模的 claim、理由、结论上限 |

### 2.4 判定

| 判定 | 条件 |
|---|---|
| `pass` | 目标定理已证；非空虚；公理干净；模型边界写清；定理名可在 `assets/lean/` 检索到 |
| `conditional` | 定理成立，但依赖未验证假设，或只覆盖部分向量/状态 |
| `fail` | 找到反例；或关键前提恒假导致空洞；或模型无法表达目标 |
| `inconclusive` | 模型写不出 / 证明成本超预算 / 缺 Lean 环境；建议说明卡在哪 |

**证据指针格式**（示例）：

```text
V1 | PO-2 | pass | lanes/logic.md#PO-2 · lean/Proof.lean:42 |
     cd cases/<case-id>/lean && lake build | <YYYY-MM-DD> | sha256:<Proof.lean 哈希>
```

### 2.5 停止规则

- V2 已给出真实可复现反例时，V1 不再为被证伪的命题写证明；把反例形式化，作为该选项被排除（C 档）的证据。
- 模型写不出来且 3 次尝试仍卡在建模（而不是证明）上 → 停止 V1，记 `inconclusive`，把问题变成假设或换模型。
- 公理审计不通过时不得交付；先修证明，不允许"先记入假设账本"。

### 2.6 裁剪与结论上限

- **可裁剪**：存在可复用的既有定理（必须给出资产中的定理名与适用条件），或该 claim 没有"任意执行序列"不变量、可由证据线兜底。
- **裁剪后**：被裁剪的 claim 不得记 `proved`，最多 `conditional`（有证据/既有定理支撑）或 `unknown`；case 级 `decision_grade` 通常 ≤A；关键不变量完全无机器检查时 ≤B。

### 2.7 常见错误

| 错误 | 为什么错 | 纠正 |
|---|---|---|
| **把 `Authorized` 写进 `Step` 的每个构造子** | `wellformed_step_authorized` 变成消去器，其逆否形式只是取前提，`cross_tenant_write_impossible` / `cross_tenant_read_impossible` 也随之失去内容——**同义反复**，没有排除任何行为 | 按 Contract v1.1：先 `RawStep` 过近似，再 `Step := RawStep ∧ Authorized`，用 `step_iff_raw_authorized` 展示组合；非空虚用 `raw_unauthorized_possible` |
| **定义即证明** | 在 `def Goal := True` 或把目标写进定义 | 目标必须是独立谓词，定理名字里不带"已证明" |
| **空洞前提** | `Authorized` 恒假 / 初始状态无可达迁移 | 加非空虚 witness；不可达前提要显式说明 |
| **sorry / axiom 后门** | `sorry` 关闭目标；`axiom` 引入未声明假设 | 公理审计失败即不交付；见 [method.md](method.md) §8 |
| **假定理名** | 文档引用了不存在的定理，评审无法复跑 | 只引用 `assets/lean/` 中可检索到的定理；不确定用 `<theorem-name>` 占位 |
| **证明在注释里** | `Proof.lean` 全是注释，实际没有可编译内容 | `lake build` + 公理审计必须真实通过 |

---

## 3. V2 攻击线

**回答**：这个方案能被怎么绕过？

### 3.1 目的与输入

- 目的：攻击**模型与假设**，不只攻击系统；找出"机制声明覆盖、实际没覆盖"的路径。
- 输入：`option-card.md` 的声称不变量、`threat-model.md`、向量清单 [../assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)（记录版本与哈希）、历史事件/CVE、[review-checklist.md](review-checklist.md) 的 V2 项。
- 输出：`lanes/attack.md`。

### 3.2 攻击者能力

先写清"攻击者能控制什么、不能控制什么"，再枚举向量。典型能力表：

| 能力 | 假设 | 对应向量类型 |
|---|---|---|
| 网络位置 | 同 VPC / 跨租户 / 公网 / 供应链中间人 | 网络隔离、mTLS、DNS、入口网关 |
| 身份 | 普通用户 / 租户管理员 / 内部运维 / 失陷凭证 | RBAC、租户边界、提权、令牌泄露 |
| 终端 | 受控 / 失陷 / 自带设备 | 设备绑定、证书、会话 |
| 供应链 | 镜像 / 依赖 / 厂商控制面 | 签名、准入、制品仓库 |
| 时间窗 | 上线前 / 变更中 / 配置漂移后 | 回滚、灰度、配置审计 |

### 3.3 向量枚举

1. 以清单为唯一分母：每条向量记录 `id`、`source`、`model_status`（modeled / unmodeled / out-of-scope）、对应机制、证据指针。清单版本与哈希写进报告头部。
2. 覆盖数字只在清单内计算，不外推。示例：K8s 准入清单 6/18（来自 [../assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml) + `scripts/coverage.py`，可复跑）；**这只是该清单口径，不是"系统整体覆盖率"**。
3. unmodeled 的每条向量必须写：为什么没覆盖、由什么控制兜底、owner、到期；out-of-scope 的每条写理由与 owner。
4. **组合攻击**：单字段安全 ≠ 组合安全——例如 `hostPath + privileged`、`prefix + 共享桶`、`wildcard RBAC + token 泄露`、`失败开放 + 重试`。
5. **旁路/失败开放/豁免**：检查每个中介点是否存在直连后端、旧路径、sidecar 未覆盖、`failurePolicy: Ignore`、allowlist/豁免名单、调试端口。

### 3.4 产物：`lanes/attack.md`

最低内容：清单版本/哈希、向量表（向量 → 机制 → 定理/证据 → 覆盖状态）、组合攻击记录、旁路与失败开放清单、覆盖数字与分母、残余风险与 owner。

### 3.5 判定

| 判定 | 条件 |
|---|---|
| `pass` | 清单内全部 modeled/有证据；未覆盖项全部有理由、兜底证据、owner |
| `conditional` | 有残余但可控，且有补偿控制与 owner、到期 |
| `fail` | 存在可达的未覆盖路径，或可复现的绕过/失败开放/豁免滥用 |
| `inconclusive` | 缺环境/缺清单/无法验证；不得当 `pass` |

### 3.6 停止规则

发现真实可复现反例即 `fail`，停止"证明它安全"的努力，把反例形式化交给 V1，并记入证书 §10。

### 3.7 裁剪与结论上限

- Type1 不可裁剪；Type2 可缩为"争议不变量 + 组合字段"的最小攻击清单。
- 裁剪后最高 A；"未做红队/无攻击验证"必须进 `deficit`，不得在结论卡写"已覆盖攻击面"。

---

## 4. V3 证据线

**回答**：现实是否满足模型的前提（`E ⊨ A`）？

### 4.1 目的与输入

- 目的：把每条假设变成一条可复查的证据（命令/位置/日期/有效期/哈希/独立性）。
- 输入：`assumptions.md`（含关键/一般假设、影响 PO）、配置与代码位置、遥测与审计日志、第三方报告。
- 输出：`lanes/evidence.md`。

### 4.2 证据等级

等级定义、S/A 门槛与 E0–E3 语义以 [method.md](method.md) §5.1 为准；本表是 lane 的操作口径。

| 等级 | 类型 | 例子 | 能支撑 |
|---|---|---|---|
| **E0** | 声明/文档 | 厂商白皮书、架构文档、会议纪要 | 只能作线索 |
| **E1** | 配置审计/单测/策略用例 | `failurePolicy: Fail`、准入用例、策略单测 | 有条件成立 |
| **E2** | 运行时遥测/独立复跑/红队 | 审计日志、抓包、渗透测试、故障演练、独立复跑命令 | 关键假设 |
| **E3** | 第三方审计/形式化绑定 | 等保测评、SOC2、DRT、代码绑定报告 | 强成立（仍受 scope 限制） |

规则：

1. **S 档：关键假设 ≥E2 且至少一项由 I≥I2 独立验证；A 档：关键假设 ≥E1；一般假设 ≥E1。**
2. 每条证据记录：`id`、`claim`、`type`、`level`、`independence`（I0–I3）、`artifact`、`command`（可复跑）、`collected_at`、`valid_until`、`owner`、`hash`（工件/输出 sha256）。
3. **证据过期自动降级**：`valid_until` 到期即降一级，且不得再支撑 S；过期证据不是 `refuted`，是"不再有效"。
4. **refuted 与 unavailable 必须分开**（见下表），并在 `assumptions.md` 与证书 §11 分别标注。

| 状态 | 含义 | 对结论的影响 |
|---|---|---|
| `supported` | 证据成立，在有效期内 | 按等级支撑 |
| `refuted` | 证据显示假设**不成立** | 结论 **C**；该假设不得再用于任何 S/A 结论 |
| `unavailable` | 没跑 / 不可得 / 未执行 / 无权限 | **最多 B**；进 `deficit`，给 owner 与补齐日期 |
| `expired` | 曾成立但已过 `valid_until` | 降级；不再支撑 S |

### 4.3 判定

| 判定 | 条件 |
|---|---|
| `pass` | 关键假设全部 ≥E2，且至少一项 I≥I2 |
| `conditional` | 关键假设为 E1 或仍待验证，但已有补偿控制与补齐日期 |
| `fail` | 关键假设被 `refuted` |
| `inconclusive` | 关键假设证据 `unavailable`；不得当 `pass` |

### 4.4 裁剪与结论上限

- 非关键假设可合并采信（E0/E1），但不得把合并后的 E1 当 E2。
- 关键假设不可裁剪；裁剪后最高 A；关键假设 `unavailable` 时最高 B。
- 等级还受净收益门限制（[method.md](method.md) §1.6）：净收益为正才可能 S/A；净收益为零或未证最高 B；负收益（且无补偿）为 C。

---

## 5. V4 交付线

**回答**：这个方案能不能上线、能不能运维、能不能回滚？

### 5.1 目的与内容

| 维度 | 必须回答 | 证据形态 |
|---|---|---|
| SLO | 可用性/延迟/错误预算目标与当前基线 | 压测、容量评估、历史遥测 |
| 成本 | 建设/运行/人力成本与量级 | 报价、账单、资源清单 |
| 爆炸半径 | 单点、依赖、故障传播路径 | 依赖图、演练记录 |
| 迁移 | 步骤、灰度、停机窗口、回滚开关与回滚时长 | 变更方案、演练 |
| 监控告警 | 指标、阈值、on-call 归属、告警到人的路径 | 看板/规则链接、值班表 |
| 故障演练 | 依赖挂了会怎样、降级是否安全（失败开放 vs 失败关闭） | 演练报告、日期、结论 |

### 5.2 产物与证据

`lanes/ops.md`：记分卡（SLO/成本/迁移/监控/演练）、回滚方案、运维缺口与 owner。每条关键结论附可复跑命令（例如演练脚本、查询语句）或工件路径；"理论上可回滚"不算证据。

### 5.3 判定

| 判定 | 条件 |
|---|---|
| `pass` | 关键 SLO 有基线、回滚/演练有记录、监控有 owner |
| `conditional` | 有缺口但有补偿控制（限流、降级、人工兜底）并有 owner |
| `fail` | 不可运维，或成本/时间超硬约束，或回滚不可执行 |
| `inconclusive` | 没有演练/没有基线；不得当 `pass` |

### 5.4 裁剪与结论上限

- 非关键路径可裁剪为"回滚开关 + on-call"两项；Type1 上线前必须演练。
- 裁剪后最高 A；无回滚演练的结论不得为 S。

---

## 6. V5 治理线

**回答**：谁负责、谁审批、例外怎么走、出了事谁担？

### 6.1 P1–P7 前置条件

逐条检查七类前置条件，每条写"现状 / 目标 / 验证方式 / 缺失后果 / 补齐动作 / owner"：

| 编号 | 类别 | 典型检查 |
|---|---|---|
| **P1** | 组织治理 | 决策 owner、安全委员会、审批路径 |
| **P2** | 平台版本 | 支撑该方案的平台版本、EOL、补丁节奏 |
| **P3** | 身份凭证 | IdP、证书/密钥轮换、MFA、最小权限 |
| **P4** | 网络部署 | 网络分区、出入口、代理、DNS |
| **P5** | 数据合规 | 数据分类、存储位置、出境、留存与删除 |
| **P6** | 运维可观测 | 日志、指标、审计留存、告警、on-call |
| **P7** | 人员能力 | 谁能运维/评审、培训、交接 |

### 6.2 例外与不可验证项

- **例外台账**：每条例外记录 `id`、范围、理由、补偿控制、owner、到期、复审；例外不能是"永久豁免"。
- **数据/出境**：明确数据分类与流向；跨境传输与第三方处理必须有依据与到期。
- **不可验证项**：如"团队有安全意识"，一律进 `assumptions.md`（owner/证据/有效期），不得写成 `pass`。
- **owner 签字**：决策 owner 接受残余风险；V5 owner 对前置条件缺口签字。

### 6.3 与运行时治理的分工

V5 管**组织前置条件**（谁批、例外、到期）；运行时损失控制（预防 / 准入、限损、发现、归因、处置、救济、改进）不在这里展开，见 [method.md](method.md) §17 与 [governance-assurance.md](governance-assurance.md)。主要危害属 F2–F4 时，V5 结论必须引用损失控制链断点，不能只写"组织已接受"。

### 6.4 判定与裁剪

| 判定 | 条件 |
|---|---|
| `pass` | P1–P7 无硬缺口；例外有台账；不可验证项已入账 |
| `conditional` | 有缺口但有补偿控制与补齐计划 |
| `fail` | 硬合规不满足（如数据出境无依据、无 owner） |
| `inconclusive` | 关键治理事实拿不到（无审批记录/无 owner） |

裁剪：低风险局部改动可缩为"owner + 例外台账"两项；Type1 不可裁剪 P1–P7 全部；裁剪后最高 A。

---

## 7. 合并规则与输出 schema

结论：五条线合并**只对齐事实，不折中结论**。每条线的判定独立保留；合并产出 case 级 `claim_status` / `decision` / `deficit` / `decision_grade`（定义见 [method.md](method.md) §1）。

### 7.1 合并原则

1. 不取平均分，不做"每条线各让一步"的折中。
2. 输家的结论建议保留在 `decision-matrix.md` 与证书附录，便于复审时重开对比。
3. 同一事实在不同线出现时，以**证据优先级**高者为准：机器检查 > 独立复跑/审计 > 自报 > 文档。
4. 无法对齐的事实记为 `open defeater`，写进 `review.md`；存在 open defeater 时不得判 S。

### 7.2 冲突仲裁

| 冲突 | 仲裁 | 理由 |
|---|---|---|
| V1 证明 vs V2 反例 | **以 V2 反例优先**；V1 必须重审模型 | 可复现的外部事实胜过模型内定理；模型可能漏事件/边界 |
| V1 proved vs V3 `refuted` | 以 V3 `refuted` 为准 → C | 现实前提不成立时，模型内定理只是条件命题 |
| 任意线 `fail` vs 另一线 `pass` | `fail` 优先，不得用 `pass` 抵消 | 存在性反例/硬约束不满足是决定性的 |
| `fail` vs `inconclusive` | `fail` 优先 | 有证据的不成立胜过没证据 |
| 两条线证据等级相近且矛盾 | 升级 decision owner 仲裁，记 open defeater | 不得由单方宣布"已解决" |

### 7.3 统一输出 schema

每条线报告末尾（或报告头部）必须有：

```yaml
lane: V3
option: O2-target
question: "关键假设在现行环境是否成立？"
verdict: conditional          # pass | conditional | fail | inconclusive
evidence_pointer:
  path: lanes/evidence.md#E-04
  command: "<可复跑命令，或 '不适用'>"
  date: <YYYY-MM-DD>
  hash: <sha256 或 "不适用">
assumptions: [A-02, A-05]     # 依赖的假设 ID
independence: I2              # I0–I3（该判定的最弱关键项）
lane_mode: team               # solo | team | independent
owner: <角色/姓名占位>
deadline: <YYYY-MM-DD>        # 判定有效期或复核期限
residual: "<一句话残余风险>"
open_questions: ["<未决问题>"]
```

### 7.4 合并后的 case 级字段

| 字段 | 来源 | 说明 |
|---|---|---|
| `claim_status` | 合并后 | `proved` / `conditional` / `refuted` / `unknown`；`refuted` 一旦出现即不可被其他线覆盖 |
| `decision` | W3/W4 | `go` / `go-with-controls` / `pilot` / `no-go` / `defer` |
| `deficit` | 各线裁剪与未决项 | 每项 `gap` / `owner` / `due` / `closing_evidence` |
| `decision_grade` | W4/G4 | S/A/B/C；受最弱关键线限制；`refuted`→C、`unavailable`→≤B |

---

## 相关文件

- 主线阶段、入口、门禁：[workflows.md](workflows.md)
- 证明方法、证据等级、模型边界：[method.md](method.md)
- 证明书模板：[certificate-template.md](certificate-template.md)
- 评审清单：[review-checklist.md](review-checklist.md)
- Lean 模式库：[lean-patterns.md](lean-patterns.md)
- 统一术语：[glossary.md](glossary.md)
- 向量清单与覆盖脚本：[../assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)
- Lean 合同与模型边界：[../assets/lean/README.md](../assets/lean/README.md)
