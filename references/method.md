# 证明方法：L2 机器检查模型证据

> 本方法用 Lean 4 检查**声明模型内**的安全不变量，再用证据说明现实满足模型前提。
> 上限是 L2：模型与代码未绑定，没有 refinement / DRT。L3 不在范围内。
> 它是技术证据，不是认证、不是审计意见、不替代人工评审。

---

## 1. 定位、上限与结论等级

### 1.1 定位与上限

| 项 | 内容 |
|---|---|
| 产出 | **L2 级机器检查模型证据**：Lean kernel 检查过的定理 + 公理审计 + 现实证据 + 独立评审 |
| 上限 | L2。模型与代码**未绑定**，无 refinement、无 DRT、无代码级证明 |
| L3 | out of scope（代码绑定/精化/差分测试级证明不在本仓库能力内） |
| 不是 | 认证结论、审计意见、合规证明、"已证明安全"的对外声明 |
| 唯一允许的强表述 | "在声明的模型与条件下通过检查"（且等级 A/B，见 §1.3） |

### 1.2 三个维度

一个 case 的结论由三个**正交**维度描述，不得混写成一个"总分"：

| 维度 | 取值 | 回答的问题 |
|---|---|---|
| `claim_status` | `proved` / `conditional` / `refuted` / `unknown` | 声称的不变量本身成立吗？ |
| `decision` | `go` / `go-with-controls` / `pilot` / `no-go` / `defer` | 要不要做、怎么做？ |
| `deficit` | 缺口数组 `{ gap, owner, due, closing_evidence }` | 还差什么、谁补、何时补、怎么算补上？ |

`claim_status` 语义：

| 取值 | 含义 | 边界 |
|---|---|---|
| `proved` | 关键不变量在**声明模型内**已机器检查证明，且非空虚、公理干净 | 不含模型外结论 |
| `conditional` | 结论成立但依赖未验证假设、部分覆盖，或仅轻量模式 | 必须列全前提 |
| `refuted` | 被模型内反例或现实证据**否定** | 不等于"没证明"；见 §5.3 |
| `unknown` | 未验证/无法验证 | 不得当 `conditional` 用 |

### 1.3 结论等级 A / B / C / D

`decision_grade` 是**决策建议档位 A–D**（不是真值等级），由**最弱的必要条件**决定，不做加权平均。

| 等级 | 必要条件（全部满足） | 允许表述 |
|---|---|---|
| **A** | `claim_status = proved`；关键 PO 全部 proved 且非空虚、公理审计全绿；覆盖性：**实测覆盖 100%**（`coverage.measured=true`、`modeled==total>0`、`out_of_scope` 为空；任何 out-of-scope 项即使已登记 owner/理由/到期也最高 B）；A 级假设 ≥E2 且至少一项由 I≥I2 独立验证；非作者评审（I≥I2）+ COI 披露；V4 无阻断缺口；V5 P1–P7 无硬缺口 | "在声明的模型与条件下通过检查"（仅此一句） |
| **B** | `claim_status ∈ {proved, conditional}`；但至少一项不满足 A：覆盖缺口 / 证据最高 E1 / 独立性 I0–I1 / 关键假设依赖未验证 / 轻量模式 / `lane_mode = solo` | "在声明条件下部分满足"或"有条件通过"；**禁止**写"已证明安全""可上线" |
| **C** | `claim_status = unknown`，或关键证据 `unavailable`，或没有可审的证明（`inconclusive` 只是 lane/G2 判定，不是 claim_status 取值；模型不完整/无证明也归 C） | "未验证，不得据此决策" |
| **D** | `claim_status = refuted`（模型反例/现实反例/关键假设被反驳），或关键硬约束失败、V4/V5 `fail` | "该选项被排除，原因：<反例或失败项>"；不得复活，除非模型变更且有新证据 |

约束：

1. `decision` 与等级必须相容：只有 A 可 `go`；B 只能 `go-with-controls` / `pilot`；C 只能 `pilot` / `defer`；D 必须 `no-go`。
2. 等级受**最弱关键线**限制（见 [lanes.md](lanes.md) §1、§7）。
3. 轻量模式（`meta.light=true`，仅 Type2）的 `claim_status` 只能是 `conditional` / `unknown`，**不得 `proved`**；档位最高 B（需可复用机器检查定理/证据支撑，写"在声明条件下通过检查"），无证明支撑时 C（常态），不得 A（见 [workflows.md](workflows.md) §4）。

### 1.4 不是认证、不是审计意见

- 本方法不产生任何认证/审计结论，不映射 CC EAL、等保、SOC2 等合规结果。
- 证书是技术文档，签字是**对技术判断负责**，不是合规背书。
- 对外发布前必须经过独立评审（I≥I2）；AI 自评、自签不构成评审。

---

## 2. 两个条件

结论：**只有两个条件同时成立**，才能写"在声明的模型与条件下通过检查"。

### 2.1 条件一：`A ⊢ M(S) ⊨ G`（模型内机器检查）

读法：在假设集 `A` 下，系统 `S` 的模型 `M(S)` 满足目标 `G`。

- 形式：Lean 定理，形如

  ```lean
  theorem <claim> :
      ∀ s e s', Reachable s → Step s e s' → Invariant s'
  ```

  或 `Reachable s → Invariant s`；具体形状见 [lean-patterns.md](lean-patterns.md)。
- 检查者：Lean kernel（不是 AI，不是评审人阅读）。
- 依赖：公理集必须 ⊆ 白名单（§8）；必须有非空虚 witness（§4 义务五）；定理名必须真实存在。
- 失败后果：条件一不成立 → `claim_status` 不可能是 `proved`，等级最多 C（即使证据很强）。

### 2.2 条件二：`E ⊨ A`（现实证据支持假设）

读法：证据集 `E` 支持假设集 `A`。

- 对每条假设 `a ∈ A`：有对应证据、等级达标、独立性达标、在有效期内。
- 关注的是"模型前提在现实中是否成立"，而不是"系统有没有漏洞"。
- 失败后果：关键假设 `refuted` → 结论 D；`unavailable` → 最多 C（§5.3）。

### 2.3 两条件组合

| 条件一 | 条件二 | `claim_status` | 最高等级 |
|---|---|---|---|
| 成立 | 成立 | `proved` | A（再满足 §1.3 其余项） |
| 成立 | 不成立 | `proved` 或 `conditional` | B / C（取决于缺哪类证据） |
| 不成立 | 成立 | `conditional` / `unknown` | C |
| 不成立 | 不成立 | `unknown` | C，若硬约束/证据失败则 D |

一句话：**模型内证明管"逻辑上不可能"，证据管"现实里确实如此"，两者不能互相替代。**

---

## 3. 五步建模

结论：建模不是"把系统写成 Lean"，而是**用最小的模型隔离出一个可证伪的判断**，再为模型前提找证据。

### 3.1 切片：只建模与主张相关的部分

- 输入：决策问题、`option-card.md` 的声称不变量、`threat-model.md`。
- 动作：选出主体、资源、事件、信任边界的最小集合；明确 In/Out。
- 产物：`threat-model.md` 的 In/Out 段 + 模型注释头（`设计切片` 段落）。
- 规则：**切片外的任何元素都不得支撑结论**；切片造成的缺口进假设账本（owner/证据/有效期）。

### 3.2 威胁模型：把威胁写成不变量

- 输入：资产与边界清单（P1–P7 的组织/平台/身份/网络/数据/运维/人员视角指向）。
- 动作：每个威胁写成可证伪的否定式主张，例如"租户 A 的主体不能写租户 B 的对象"。
- 产物：`threat-model.md` 的威胁表（威胁/资产/攻击者能力/对应不变量/验证方式）。
- 规则：威胁模型是建模的**输入**，不是附件；威胁模型里没出现的威胁，Lean 证明不覆盖。

### 3.3 证明义务 PO：目标映射表的骨架

- 每个不变量对应一条 PO：`PO-编号 | 自然语言主张 | Lean 命题 | 定理名 | 状态 | 证据指针`。
- 每条 PO 都要能指回威胁模型的威胁、设计图的元素、以及一个真实存在的 Lean 定理。
- 产物：`lanes/logic.md` 的 PO 表（V1 产物）+ 证书 §4 目标映射表、§8 PO 表。

### 3.4 模型与证明：Contract v1.1 写法

结论：模型的写法决定结论强弱。**最大误区是把授权前提写进每个构造子**——那样定理只是同义反复。

建模顺序（必须按此顺序，理由见下）：

1. **`RawStep` 过近似**：`RawStep : State → Event → State → Prop` 描述"物理上系统可能收到什么"，**不带授权前提**——任意主体对任意资源可尝试任意事件。
2. **`Authorized` guard**：`Authorized : State → Event → Prop`，把 PDP 语义（默认拒绝、租户边界、配额等）写成一个谓词。
3. **`Step := RawStep ∧ Authorized`**：`Step s e s' := RawStep s e s' ∧ Authorized s e`。**读事件**必须额外要求 `SameTenant`（读不跨租户），否则跨租户读变成可达，`read_only_same_tenant` / `cross_tenant_read_impossible` 无从谈起。
4. **桥接定理**：`step_iff_raw_authorized : Step s e s' ↔ RawStep s e s' ∧ Authorized s e`。它证明"Step 就是过近似 + guard"，`wellformed_step_authorized` 只是**消去器**（"所有良构步骤都带授权"），引用时必须说明它不是安全定理。
5. **非空虚**：`raw_unauthorized_possible`（存在未授权的 `RawStep`，说明 guard 不是恒真）+ 可达状态 witness + 区分 witness（严格策略下 `strict_no_escape` / `strict_witness` 成立，放宽策略下 `lax_admits_escape` 给出逃逸，具体以 [../assets/lean/README.md](../assets/lean/README.md) 的实际资产为准）。
6. **完全中介（complete mediation）作为 TCB 假设**：所有外部动作都经过 PEP、PEP 由 PDP 判定、没有直连后门——**Lean 不证明这一点**。它必须以假设 `A-COMPLETE-MEDIATION` 进入假设账本，带 owner、证据（入口枚举/代码审计/漂移检测）、`valid_until`。核验不充分时，相关结论只能是 `conditional`。
7. **`Observes` 三态**（Contract v1.1）：`Observes t s r : Option (Option String)`——`none` 表示不可观察，`some none` 表示可观察为"无"，`some (some x)` 表示可观察值 `x`。它只覆盖**状态级可观察量**，不覆盖读返回内容（见 §6.2）。

为什么不能把 `Authorized` 塞进构造子：

- 若 `Step` 的每个构造子都要求 `Authorized`，那么 `wellformed_step_authorized` 恒真、其逆否形式只是"取前提"，`cross_tenant_write_impossible` 之类定理没有排除任何行为。
- 正确的写法把"授权"变成**可审计的 guard**，并用 `step_iff_raw_authorized` 暴露组合关系；这样反例只有在 `RawStep` 可达且 `Authorized` 为真时才出现——即真实漏洞。

产物：`lanes/logic.md`（PO 表、模型边界、反例尝试、非空虚、公理审计输出）+ `lean/Proof.lean`（`step_iff_raw_authorized` 等桥接定理 + 主定理 + `#print axioms`）。

### 3.5 绑定与证据表：模型元素 ↔ 真实机制

L2 要求模型元素与真实机制有**可复查的绑定**；否则只是设计论证（L1，见 §6.1）。

| 系统 | 模型元素 → 真实机制 | 绑定证据（示例，具体命令写在 `lanes/evidence.md`） |
|---|---|---|
| Cedar / OPA | `Authorized` / `Step` → 策略文件与决策点 | 策略单测、rego/Cedar 用例、策略版本与 hash、漂移检测 |
| Rust / Go | `Step` → 执行路径上的 guard / 中间件 | 代码位置、单测、fuzz、竞态检查输出 |
| Kubernetes | `State` 字段 → RBAC / Admission / NetworkPolicy / hostPath/privileged 约束 | 集群配置审计、`failurePolicy: Fail` 校验、逃逸向量清单结论、版本与 EOL |
| 网络 | `Event` → 出入口 / mTLS / 分段 | 配置快照、抓包证据、策略命中日志 |
| 对象存储 | 租户/前缀 → bucket policy / 签名 URL / 加密 | 策略导出、访问日志抽样、越权测试报告 |
| 零信任 | 主体/设备 → 身份代理 / 设备姿态 / 会话 | 遥测、策略引擎日志、无密码/带外路径排查 |

规则：

- 每个绑定写清"模型里的哪个谓词/事件"对应"现实里的哪个机制/配置/代码位置"。
- 没有绑定证据 → 该主张最多算**设计论证 L1**，不得写"模型已证 + 现实如此"。
- 绑定证据同样受证据等级、独立性、有效期约束（§5）。

---

## 4. 五项义务

结论：五项义务是"证明通过"的定义。**缺任何一项，`claim_status` 不能是 `proved`。**

| 义务 | 要回答的问题 | 证明方式 | 无法证明时怎么办 | 证书节 |
|---|---|---|---|---|
| **充分性** | 威胁模型里的威胁是否都有对应不变量/控制？ | 目标映射表 100% 映射 + 覆盖性论证 + V2 覆盖结论 | 缩减主张，或把未覆盖威胁记入 `deficit`（owner/due）→ `conditional` | §8.1（另见 §4、§9） |
| **覆盖性** | 不变量是否对所有可达状态/执行序列成立？ | Lean 全称量化覆盖可达状态；事件枚举对切片完备；现实向量清单内逐条有结论 | 列出未建模事件/向量，相关 claim 最多 `conditional`，等级 ≤C | §8.2（另见 §9） |
| **可实现性** | 模型是否要求了现实中做不到的前提？ | 可达 witness + 现实机制存在（V3 证据）+ 不违反硬约束（SLO/成本/时间） | 标为假设；若实际不可实现 → `fail` / D | §8.3（另见 §5、§11） |
| **无害性** | 控制是否会引入新的不可接受风险（过度拦截、失败关闭、性能）？ | V4 演练/压测 + 反例尝试"控制导致拒绝服务" + 降级策略 | 补偿控制 + 监控告警 + owner → `conditional` | §8.4（另见 §12） |
| **非空虚** | 前提是否恒真/恒假？策略是否真的生效？ | 可达状态 witness + `raw_unauthorized_possible` + 严格/放宽区分 witness | 定理视为空洞，不得记 `proved`；换模型或缩减主张 | §8.5（另见 §6） |

使用规则：

1. 每项义务都要在证书里给**结论 + 证据指针**，不能只写"已检查"。
2. 五项义务逐条有结论是 DoD 的一部分；与 [certificate-template.md](certificate-template.md) 的 14 节模板配合使用。
3. "非空虚"最容易被忽略：`Authorized := False` 能让所有隔离定理成立，但系统什么都做不了——必须用 witness 排除这种情形。

---

## 5. 证据

### 5.1 证据等级 E0–E3

| 等级 | 类型 | 例子 | 能支撑 |
|---|---|---|---|
| **E0** | 声明/文档 | 白皮书、架构文档、会议纪要 | 仅线索，不进结论 |
| **E1** | 配置审计/单测/策略用例 | `failurePolicy: Fail`、准入用例、策略单测 | 有条件成立（B 级） |
| **E2** | 运行时遥测/独立复跑/红队 | 审计日志、抓包、渗透测试、故障演练、独立复跑命令 | A 级假设 |
| **E3** | 第三方审计/形式化绑定 | 等保测评、SOC2、DRT、代码绑定报告 | 强成立（仍有 scope 限制） |

### 5.2 独立性、有效期、哈希

每条证据必须记录：`id`、`claim`、`type`、`level`、`independence`（I0–I3，见 [lanes.md](lanes.md) §1）、`artifact`、`command`（可复跑）、`collected_at`、`valid_until`、`owner`、`hash`。

- **A 级假设要求 ≥E2，且至少一项由 I≥I2 独立验证**；B 级假设至少 E1。
- **过期自动降级**：`valid_until` 到期即降一级，且不得再支撑 A；过期不是 `refuted`。
- 没有命令/位置/日期的"证据"是自报，算 E0。
- 哈希用于防篡改与可复跑比对（工件或输出 sha256）。

### 5.3 `refuted` 与 `unavailable` 不得混同

| 状态 | 含义 | 对结论的影响 |
|---|---|---|
| `supported` | 证据成立且在有效期内 | 按等级支撑 |
| `refuted` | 证据显示假设**不成立** | 结论 **D**；该假设不得再支撑任何 A/B 结论 |
| `unavailable` | 没跑 / 不可得 / 未执行 / 无权限 | **最多 C**；进 `deficit`，给 owner 与补齐日期 |
| `expired` | 曾成立但已过 `valid_until` | 降级，不再支撑 A |

记忆方式：**refuted 是"证伪了"，unavailable 是"没证据"**。前者让结论变 D，后者让结论封顶 C。

### 5.4 业务证据 EB0–EB3（一句话）

- **EB0**：声明/政策文本/案例引用——线索。
- **EB1**：业务规则单测/决策记录/流程演练——有条件成立。
- **EB2**：生产数据审计抽样/用户研究/运行指标——较强。
- **EB3**：第三方审计/监管确认/行业基准——最强。

业务轨道**不产生 A/B/C/D 等级**，只产出 business decision record（见 [workflows.md](workflows.md) §8、[business-constraints.md](business-constraints.md)）。

---

## 6. 模型强度与边界

### 6.1 模型强度 L0–L3

| 等级 | 含义 | 证据形态 | 本方法 |
|---|---|---|---|
| **L0** | 自然语言论证 | 文档 | 可作背景 |
| **L1** | 结构化论证（GSN 思想/表格化） | 论证文档 | 无机器检查，最多算设计论证 |
| **L2** | **机器检查模型证据** | Lean 定理 + 公理审计 + 绑定证据 + 现实证据 | **本方法上限** |
| **L3** | 代码绑定/精化/DRT/代码级证明 | refinement、差分测试 | out of scope |

### 6.2 明确不建模的东西

以下内容**不在本方法能力内**，必须写进证书 §6 "Out" 与假设账本：

| 不建模 | 说明 | 兜底 |
|---|---|---|
| 读操作的返回内容 | `SameTenant` 保证的是状态效果隔离，不是内容相等 | 数据访问审计、加密、内容级测试 |
| 错误码/存在性 | 错误消息/404 与 200 的差异可能泄露存在性 | 响应统一化、黑盒测试 |
| 时序/竞态/延迟 | 并发交错、TOCTOU、超时窗口 | 并发测试、代码审计、运行时监控 |
| 消息大小/速率 | 资源耗尽、放大攻击 | 限流、配额、压测 |
| 缓存侧信道/功耗/微架构 | 与状态迁移主模型正交 | 专用分析（本仓库不做） |
| 业务语义正确性 | "该不该批"不是不变量 | 业务轨道 + EB 证据 |

### 6.3 `Observes` 只覆盖状态级可观察量

Contract v1.1 的 `Observes t s r : Option (Option String)` 三态（§3.4）描述的是**状态级**可观察性：能否观察到某资源、以及观察到的状态值。它不表示"读操作返回的字节内容"，也不表示"错误码/时序"。

推论：**跨租户读不泄露** 的结论必须明确写成"状态级不可观察 + `SameTenant`"，不得扩展成"数据不可读"。

### 6.4 模型边界不是免责声明，是结论作用域

- 边界内：结论成立；边界外：**结论不成立**，不是"大概成立"。
- 每条"不建模"必须在证书里写清：为什么可以不管、兜底证据是什么、谁负责、何时补。
- 在边界外做营销式表述（"已证明多租户隔离"）属于越界声明，评审必须打回。
- 模型是手写抽象，可能漏事件/边界；**V2 的反例可以推翻 V1 的证明**（[lanes.md](lanes.md) §7.2）。

---

## 7. 反例优先

结论：**没找到反例 ≠ 已证明。** 只有 Lean 证明 + 公理审计 + 覆盖率才算。

五步：

1. **写出否定**：把目标命题取反（`¬ G`），或直接找"坏状态可达"的构造。
2. **枚举组合**：租户/角色/通配符、失败开放、旁路/豁免、撤销/超时、错误路径。
3. **尝试最简反例**：单事件 → 两事件 → 状态组合；需要时用小模型或 `#eval` 探查（不得用 `native_decide`/`axiom` 走捷径）。
4. **找到反例**：记录为攻击路径（可复现步骤 + 证据），回 V1 重审模型——是模型漏了分支，还是方案真有问题？不得先改定理、不得在假设账本里"解释掉"。
5. **没找到**：记录尝试清单与模型边界，然后才证明；证明通过后仍要把反例尝试写入证书 §10。

反例的分级：

| 反例类型 | 处理 |
|---|---|
| 现实可复现（V2 有执行证据） | `fail` / D；停止为该选项辩护 |
| 仅模型内可达（现实不可达需另证） | 记为模型缺口；修正模型后重开 V1 |

---

## 8. 公理审计

结论：`sorry` 与自定义 `axiom` 能让任何命题"通过"。公理审计是防自欺的硬门禁。

### 8.1 规则

- 白名单：`propext`、`Classical.choice`、`Quot.sound`。
- 任一已声明定理的 `#print axioms` 输出含白名单之外的名字（包括 `sorryAx`）→ 失败。
- 源码（注释外）出现 `axiom` 声明、`unsafe`、`implemented_by`、`@extern`、`partial`、`native_decide` → 失败。
- 审计必须**全量**覆盖 `Proof.lean` 中所有 `theorem`/`lemma` 声明，不允许抽查。

### 8.2 生成与 CI

- `Audit.lean` 由 `scripts/gen_axiom_audit.py` **全量生成**：扫描证明入口里的所有定理声明，为每条输出 `#print axioms`。**禁止手写或手改** `Audit.lean`。
- 审计输出解析 + 公理白名单由 `scripts/gen_axiom_audit.py --check` 校验，`scripts/check.sh` 负责调用：重新生成并比对，不一致即失败；随后 `lake build`。
- CI / 本地门禁统一走 `./scripts/check.sh`；`--no-lean` 只用于纯文档环境，不能用于声称 A/B 的交付。
- 证书 §8 必须贴审计命令与结果摘要，并注明定理总数；定理名必须能在 `assets/lean/` 中检索到。

### 8.3 负例测试

- `tests/negative/` 中的 `axiom` 后门与 `sorry` 变体必须在 `--full` 下被拒绝（脚本退出码非 0）。
- 若某个负例"意外通过"（UNEXPECTED PASS），视为审计器失效，先修审计器，不得放行证明。
- `--full` 额外运行覆盖率检查：清单版本/哈希与覆盖结论一致；覆盖率缺失不得声称 A。

### 8.4 为什么白名单只有三个

Lean 核心的经典公理只有这三条；其余公理都意味着"引入了未在模型中声明的假设"。需要额外假设时，正确做法是写进假设账本（带 owner/证据/有效期），而不是 `axiom` 进代码。

---

## 9. 什么时候不该用 Lean 与轻量模式

### 9.1 什么时候不该用 Lean（≥5 条）

1. **没有可形式化的不变量**：如"提升安全意识"、"业务正确"——转业务轨道（EB0–EB3）。
2. **核心不确定性不在系统行为**：成本、组织、合规、供应商问题——由 V4/V5 主导。
3. **关键风险落在模型边界上**：侧信道、读数据泄露、竞态、错误码枚举——Lean 给不了结论。
4. **系统快速变化、没有稳定抽象**：模型很快过期，运行时控制/证据更有效。
5. **没有可用的独立评审（I≥I2）**：证明无人能审，A 级不可能；只能 B 或换方法。
6. **低风险且可逆、时间预算很短**：轻量模式足够，不值得形式化。
7. **需要"代码符合证明"（L3）**：本方法不提供，别用它冒充。

### 9.2 轻量模式（light）

适用：Type2（可逆 / 低切换成本）、可灰度可回滚、争议不变量只有一两条、单团队内部决策。

- 产物是 `meta.json` + `decision.md` 两个文件（`meta.light=true`、`reversibility=type2`、`lean_proof=null`）；不写 14 节证书、不建 `lanes/`、不建 Lean 工程。命令与固定标题见 [workflows.md](workflows.md) §4。
- `claim_status` 只能是 `conditional` / `unknown`，**不得 `proved`**；等级上限：有可复用机器检查定理或证据支撑可 B（只能写"在声明条件下通过检查"），无证明支撑时 C（常态），不得 A，未评级 `null` 允许。
- **未运行不能写成 `inconclusive`**（轻量模式没有 lane 运行记录，写 `unknown` 更诚实）；`inconclusive` 只是 lane/G2 判定。
- 轻量不等于降低独立性：B 档仍需说明证据来源；作者自评不得升档。
- 不适用：Type1（不可逆 / 高切换成本）、涉及租户隔离/密钥/数据出境等关键不变量、需要 A 级对外结论。
- 无 Lean 环境时：没有可复用的机器检查定理支撑则最高 C；引用仓库已有 Lean 定理作为证据时可 B。

---

## 10. 标准映射

仅借用**结构思想**，不声明合规、不做符合性评估。

| 标准 | 本仓库借用什么 | 不声称什么 |
|---|---|---|
| ISO/IEC/IEEE 42010 | 架构描述的 viewpoints/views/concerns 结构；证书 §3 的组件/边界/数据流视角 | 不声称符合 42010 或通过其评审 |
| ISO/IEC 15026-2 | assurance case 的 claim–argument–evidence 三层与"证据支撑主张" | 不声称出具 15026 合规 assurance case |
| GSN / SACM | 目标–策略–证据的论证结构（§4 五项义务、§3.3 目标映射表） | 只用思想，**不实现工具**、不导出 GSN/SACM 格式 |
| NIST SP 800-160 | 系统工程生命周期、信任边界与 TCB 视角 | 不声称满足 800-160 控制项 |
| ATAM | 质量属性、权衡点/敏感点/风险的分析框架（决策矩阵、五线权衡） | 不声称完成正式 ATAM 评估 |
| CC EAL | "评估保证级"的等级直觉（本仓库 A–D 与之无映射） | **不宣称任何 EAL 合规/认证** |

规则：证书与对外材料**不得**出现"符合 XX 标准""达到 XX 级"的表述；只能写"借用其 XX 结构"。

---

## 11. 方法自身局限

| 局限 | 表现 | 应对 |
|---|---|---|
| **AI 生成文档不可信** | 本仓库大量文档由 Agent 生成，可能编造定理名/日志/日期/哈希 | 所有主张必须可复跑；AI 输出最多算 I1，不能单独支撑 A；评审必须人做 |
| **评审独立性成本** | I2 非作者评审需要时间与人；小团队难维持 | 如实标 `lane_mode`；solo 最高 B；把独立性缺口写进 `deficit` |
| **证据时效** | 证据会过期、配置会漂移、模型与现实脱节 | `valid_until` + 复审触发条件；到期自动降级（§5.2） |
| **模型覆盖** | 手写抽象可能漏事件/边界/环境；向量清单本身可能不全 | V2 反例优先；覆盖率只在清单内表述；模型变更触发重证 |
| **形式化成本** | Lean 证明成本高，不是所有决策都值得 | §9 清单 + 轻量模式；先问"这个主张需要 L2 吗" |
| **结论不可外推** | 证书只对声明的模型/条件/时间成立 | 结论卡写清作用域；禁止"已证明安全"式表述（AGENTS R1/R5） |
| **业务轨道不证明正确性** | EB 证据只支持业务决策，不产生 A–D | business decision record；不宣称"业务正确性已证明" |

## 相关文件

- 主线阶段、入口、门禁、轻量模式：[workflows.md](workflows.md)
- 五线协议、独立性级别、合并规则：[lanes.md](lanes.md)
- 证明书 14 节模板：[certificate-template.md](certificate-template.md)
- 决策矩阵与选项规则：[decision-matrix-template.md](decision-matrix-template.md)
- 评审清单：[review-checklist.md](review-checklist.md)
- 业务分析轨道：[business-constraints.md](business-constraints.md)
- Lean 模式库：[lean-patterns.md](lean-patterns.md)
- 统一术语：[glossary.md](glossary.md)
- 证书字段 schema：[meta-schema.md](meta-schema.md)
- 示例证书：[../examples/tenant-isolation/proof-certificate.md](../examples/tenant-isolation/proof-certificate.md)
- Lean 合同与模型边界：[../assets/lean/README.md](../assets/lean/README.md)、[../assets/lean/Contract.lean](../assets/lean/Contract.lean)
- 向量清单：[../assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)
