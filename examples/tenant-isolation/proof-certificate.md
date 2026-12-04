# 证明书：多租户对象存储前缀隔离（tenant-isolation）

> 本证明书判定的是**单一模型内命题**：在 Lean Contract v1.1 模型中，跨租户写/删/读不可达、拒绝可观测、模型非空。它不是对真实系统的安全背书；真实系统依赖 [assumptions.md](assumptions.md) 的模型外条件，其中三项关键假设证据均为 E1、按仓库分级规则只能评为 B 级（本 case 无 A 级假设），威胁向量覆盖未测量，结论等级为 **B（条件性）**。

## 结论卡

**段 A｜主张：claim_status = conditional**

- 命题：在模型 M（[assets/lean/Contract.lean](../../assets/lean/Contract.lean) 的 `SecurityArch.Kit`）与假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 下，跨租户写、跨租户删除、跨租户读均不可达，且跨租户对象对他租户的观察始终为 `denied`。
- 支撑：PO-1 至 PO-4（§1、§8），证明入口 [lean/Proof.lean](lean/Proof.lean)；`lake build` 与 `#print axioms` 可复跑（E2）。
- 边界：模型只有租户抽象属性，不含前缀语法、后端语义、读返回内容、错误码、存在性、大小、时序与侧信道。

**段 B｜决策：decision = go-with-controls**

- 采用 O1 最小闭环（既有对象网关 PEP + 前缀↔租户绑定校验 + 受控映射配置 + 现有审计）。
- 补偿控制 C-1 至 C-5（§13.4）：完全中介核验（E2 补证）、映射配置双人复核、跨租户拒绝告警与日审、后端隔离复核、证据到期降级。
- 决策有效期至 2027-06-04；kill 判据命中即降级 pilot 并重开评审。

**段 C｜等级：decision_grade = B**

- 一侧不足且已登记：① 威胁向量覆盖未测量（modeled=0 / total=0 / vectors=null）；② 三项关键假设证据仅 E1（按规则评为 B 级；A 级假设需 ≥E2 且至少一项由 I≥I2 独立验证）；③ lane_mode=solo（I0），未获独立复核。
- 升 A 条件：三项关键假设均达到 A 级（证据 ≥E2 且至少一项由 I≥I2 独立验证），覆盖测量可复核，独立评审无阻断项。

**覆盖**：modeled=0 / total=0 / vectors=null，**未测量**。不得渲染为覆盖率或通过率；不得与 Kubernetes 示例的 6/18 混用。

**不通过的边界**：本证明书不覆盖真实系统；不构成合规、认证或生产可用依据；不得外推为"系统安全已获保证"。

**定理速览（5 条）**

| 定理 | 证明什么 | 不证明什么 | 公理审计 |
|---|---|---|---|
| `wellformed_step_authorized` | 策略良构 + 授权 ⇒ 模型迁移可执行（安全谓词不空转） | 真实 PEP 的请求会被执行 | 仅白名单 |
| `step_iff_raw_authorized` | `Step` ↔ 裸迁移 ∧ 授权，唯一安全谓词 | 实现代码与模型逐行等价 | 仅白名单 |
| `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 单步与任意可达状态下跨租户写不可达 | 后端或运维旁路 | 仅白名单 |
| `read_only_same_tenant`、`cross_tenant_read_impossible` | 读只发生在同租户，跨租户读无迁移 | 读返回内容/错误码/时序 | 仅白名单 |
| `observes_other_tenant_denied`、`no_cap_no_write` | 他租户对象观察为 `denied`；无能力不可写 | 拒绝通道完整性、侧信道 | 仅白名单 |

## 1. 主张

### 1.1 判定的命题

| PO | 命题 | 判据（定理） | 结论 |
|---|---|---|---|
| PO-1 | 策略良构且授权时，迁移在模型中可执行 | `wellformed_step_authorized` | 通过 |
| PO-2 | 模型迁移与"裸迁移 ∧ 授权"等价 | `step_iff_raw_authorized` | 通过 |
| PO-3 | 跨租户写不可达（含任意可达状态） | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 通过 |
| PO-4 | 读操作只在同租户发生 | `read_only_same_tenant`、`cross_tenant_read_impossible` | 通过 |

### 1.2 不主张的内容

- 不主张真实系统的 PEP 一定没有旁路（依赖 A-COMPLETE-MEDIATION，证据 E1）。
- 不主张前缀↔租户映射一定唯一（依赖 A-PREFIX-MAP-CONTROLLED，证据 E1）。
- 不主张租户身份一定不可伪造（依赖 A-IDENTITY-TENANT-TRUSTED，证据 E1）。
- 不主张后端隔离、读返回内容、错误码、存在性、大小、时序、侧信道安全（模型边界外，转 §12）。
- 不主张覆盖率、不主张可用性/性能。

### 1.3 结论上限依据

- **模型内有 E2**：构建与公理审计可复跑，故 claim_status 至少为 conditional（不是 unknown）。
- **模型外仅 E1/E0 + 覆盖未测量 + solo I0**：故不能升 A，decision_grade 封顶 B。
- 若把 A-COMPLETE-MEDIATION 视为必须 E2 才能支撑的主张，则本决策只能降级 pilot/C；本证明书选择显式登记 deficit，而非用声明替代证据。

## 2. 前置条件（P1–P7）

> 说明：本示例为公开脱敏案例，下述"当前条件"按设计口径描述，不附带组织内配置与数据；采用者必须以自身证据替换并重新评级。

| 编号 | 前置条件 | owner | 验证方式 / 证据要求 | 缺失后果 |
|---|---|---|---|---|
| P1 组织 | 隔离主张由架构评审受理，跨团队变更需协签 | architecture | 评审记录与协签 | 无问责主体，结论失管 |
| P2 平台 | PEP 是对象读/写/删除的唯一入口，无直连旁路 | platform-security | 入口清单核对 + 拒绝日志抽样（E2 待采） | 一条旁路即破坏 PO-1/PO-2 与实际系统的对应 |
| P3 身份 | 租户声明来自受信令牌/服务注册，不可由请求体伪造 | identity | 签发与校验逻辑审查（E1） | `SameTenant` 判定失真，隔离不覆盖实际主体 |
| P4 网络 | 对象存储后端只接受 PEP 的服务凭据，租户网络不可直连 | network | 网络策略/ACL 复核 + 穿透测试 | 模型外跨租户访问不可排除（RR-1） |

| 编号 | 前置条件 | owner | 验证方式 / 证据要求 | 缺失后果 |
|---|---|---|---|---|
| P5 数据 | 前缀↔租户映射唯一且受控发布，无跨租户复用 | platform-security | 配置比对 + 变更双人复核（E1→E2） | 前缀歧义把对象暴露给错误租户（RR-2） |
| P6 运维 | 变更审批、灰度、回滚与审计告警 runbook 就绪 | ops | 变更记录 + 演练 | 配置漂移或回滚失败，运行状态失控 |
| P7 人员 | 策略配置者与审批者职责分离，跨租户拒绝事件日审 | governance | 职责矩阵 + 值班记录 | 内部越权与误配置不可发现 |

## 3. 设计图

设计图（组件、信任边界与编号数据流；图元素与 §3.1–§3.4 表格一一对应）：

```mermaid
graph TD
  C1["C1 租户调用方"] -->|"F1 请求：租户声明 + 对象键 + 动作"| C2["C2 对象网关 PEP"]
  C3["C3 受控映射配置（PDP）"] -->|"F2 映射与允许列表"| C2
  C2 -->|"F4 拒绝/允许事件"| C5["C5 审计日志"]
  C2 -->|"F3 放行：服务凭据 + 解析后命名空间"| C4["C4 对象存储后端"]
  C4 -->|"F5 返回内容/错误码（模型外）"| C1
  C6["C6 控制面配置发布"] -->|"F6 映射变更（审批/回滚）"| C3
  C1 -.->|"B1 平台入口边界"| C2
  C2 -.->|"B2 策略边界"| C3
  C2 -.->|"B3 后端边界（模型外）"| C4
  C6 -.->|"B4 变更边界"| C3
```

### 3.1 组件

| 编号 | 组件 | 职责 | 模型内对应 |
|---|---|---|---|
| C1 | 租户调用方 | 发出对象读/写/删除请求 | 请求主体 `Principal` |
| C2 | 对象网关 PEP | 租户一致性判定、放行/拒绝、写审计 | `Step` 的构造与 `Authorized` |
| C3 | 受控映射配置（PDP） | 维护前缀↔租户映射与允许列表 | `Policy`、`Object.tenant` 的来源 |
| C4 | 对象存储后端 | 持久化对象与数据 | 模型外（`data` 抽象） |
| C5 | 审计日志 | 记录拒绝/允许事件 | `Observes` 的 `denied` 标签 |
| C6 | 控制面配置发布 | 版本化发布并支持回滚 | 模型外（配置冻结假设 B-POLICY-FREEZE） |

### 3.2 信任边界

| 编号 | 边界 | 说明 |
|---|---|---|
| B1 | 租户 → 平台入口 | 主体身份与对象键不可信，必须由 PEP 校验 |
| B2 | PEP → 策略源 | 映射与允许列表的完整性由受控发布保证（A-PREFIX-MAP-CONTROLLED） |
| B3 | PEP → 后端 | 后端只信任平台凭据与解析后的命名空间，不信任调用方参数（模型外，B-BACKEND-ISOLATION） |
| B4 | 控制面 → PEP | 配置变更必须审批、灰度、可回滚（B-POLICY-FREEZE） |

### 3.3 编号数据流

| 编号 | 数据流 | 模型内是否覆盖 |
|---|---|---|
| F1 | 租户请求（租户声明 + 对象键 + 动作）进入 PEP | 覆盖（动作与主体/对象租户） |
| F2 | PEP 读取映射与允许列表 | 覆盖为策略输入（配置真实性为假设） |
| F3 | 放行请求以服务凭据转发后端（解析后命名空间） | 不覆盖（后端语义模型外） |
| F4 | 拒绝/允许事件写审计 | 部分覆盖（`Observes = .denied`） |
| F5 | 后端返回内容/错误码给调用方 | 不覆盖（模型外；转 RR-3） |
| F6 | 控制面发布映射变更（审批/回滚） | 不覆盖（配置冻结假设 B-POLICY-FREEZE） |

### 3.4 图元素 → 模型 → 定理/PO → 证据

| 图元素 | 模型元素 | 定理 / PO | 证据 |
|---|---|---|---|
| C1 + F1 | `Principal`（含 tenant） | PO-3/PO-4 的输入 | E-1 可复算 |
| C2 + F2 | `Step`、`Authorized`、`Policy` | PO-1、PO-2 | E-1 可复算 |
| C2 判定拒绝（F4） | `Observes = .denied` | `observes_other_tenant_denied` | E-1 可复算 |
| C2 写出（F3） | `setData` / `RawStep.write` | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | E-1 可复算 |
| C4 / F5 | 模型外（`data` 抽象） | 无；转 RR-1、RR-3 | E-4 / 待采 |
| C6 / F6 | 模型外 | 无；转 RR-2（A-PREFIX-MAP-CONTROLLED / B-POLICY-FREEZE） | E-2 / 待采 |

## 4. 目标映射

| 目标 | 模型元素 | 定理 | 证据等级 |
|---|---|---|---|
| G1 跨租户写不可达 | `SameTenant` + `Authorized` + `Step` | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | E-1（E2） |
| G2 跨租户读不可达 | 读操作 `read` | `read_only_same_tenant`、`cross_tenant_read_impossible` | E-1（E2） |
| G3 跨租户删除不可达 | 删除 `delete` | `cross_tenant_delete_impossible` | E-1（E2） |
| G4 拒绝可观测 | `Observes` / `LowEq` | `observes_other_tenant_denied` | E-1（E2） |
| G5 模型非空、守卫必要 | `demoState`、`raw_unauthorized_possible` | `demo_step`、`demo_reachable_step`、`raw_unauthorized_possible` | E-1（E2） |

## 5. 现行条件

本示例为公开脱敏案例：下表"当前条件"是**设计口径**，不是目标环境的实测状态，采用者须替换为自身证据并更新等级。

| 条目 | 设计口径现状 | 与目标差距 | 证据 |
|---|---|---|---|
| PEP 入口 | 对象网关作为统一入口（待核验唯一性） | A-COMPLETE-MEDIATION（完全中介）需 E2 证据 | E-2（E1） |
| 租户身份 | 租户声明来自身份令牌/服务注册 | 需验证不可由请求体覆盖 | E-2（E1） |
| 映射配置 | 前缀↔租户映射由控制面发布，双人复核 | 唯一性与回收规则需 E2 | E-2（E1） |
| 后端隔离 | 后端以命名空间隔离，细节未模型化 | 参数越权与侧信道未验证 | E-4（E0） |
| 审计 | 网关日志可记录拒绝事件 | 告警规则与日审未运行验证 | E-3（pending） |

## 6. 模型与边界

### 6.1 模型

Contract v1.1（`assets/lean/Contract.lean`，namespace `SecurityArch.Kit`）：`State` 含主体（id/tenant/caps）、对象（id/tenant/owner）与数据；`SameTenant` 比较主体与对象的租户抽象属性；`Policy` 为允许/禁止列表，禁止优先、默认拒绝；`Step = RawStep ∧ Authorized`，`Reachable` 为其归纳闭包；`Observes` 把对象观察抽象为 `absent` / `denied` / `value`。

### 6.2 边界内（已判定）

- 跨租户写/删/读的租户一致性判定。
- 无能力写入、空策略、拒绝默认的排除。
- 跨租户对象的观察标签（粗粒度 `denied`）。
- 模型非空性、守卫必要性。

### 6.3 边界外（未判定）

- 读返回内容、错误码、对象存在性、对象大小、响应时序、侧信道。
- 后端实现、后端参数语义、供应链、宿主机与网络层。
- 策略发布延迟、配置漂移、运维误操作、审计通道完整性。
- 租户身份系统的伪造与密钥泄露。

### 6.4 模型—系统对应

| 模型元素 | 系统对应物 | 假设 | 证据 |
|---|---|---|---|
| `SameTenant` | PEP 的前缀↔租户一致性判定 | A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED | E-2（E1） |
| `Policy` | 受控映射配置与允许列表 | A-PREFIX-MAP-CONTROLLED、B-POLICY-FREEZE | E-2（E1） |
| `Principal.tenant` | 受信身份声明 | A-IDENTITY-TENANT-TRUSTED | E-2（E1） |
| `data` / 后端 | 对象存储后端 | B-BACKEND-ISOLATION | E-4（E0） |

对应是意图级精化，不是代码级证明；差距由假设账本与残余风险承担。

## 7. 假设账本

**本 case 无 A 级假设**：A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 三项关键假设证据均为 E1，按规则（A 级假设需证据 ≥E2 且至少一项由 I≥I2 独立验证；B 级假设至少 E1）只能评为 **B 级**，故结论上限 B；B-BACKEND-ISOLATION 仅 E0、低于 B 级门槛，不支撑结论，转入 RR-1 与 deficit 登记。

| ID | 假设 | 影响 PO | 等级 A-B | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| A-COMPLETE-MEDIATION | 完全中介：PEP 是对象读/写/删除的唯一入口 | PO-1、PO-3 | B（关键假设，因证据仅 E1 未达 A 级） | E1 | I0（solo 自审） | PEP 入口清单与路由核对（单点评审） | platform-security | 存在旁路则模型不再覆盖实际系统，跨租户访问不可排除 | 2027-06-04 |
| A-PREFIX-MAP-CONTROLLED | 前缀↔租户映射唯一、受控发布，无跨租户复用 | PO-3、PO-4 | B（关键假设，因证据仅 E1 未达 A 级） | E1 | I0 | 映射配置归属与发布流程评审 | platform-security | 前缀歧义/回收遗漏产生模型外跨租户访问 | 2027-06-04 |
| A-IDENTITY-TENANT-TRUSTED | 主体租户来自受信令牌/服务注册，不取请求体可篡改字段 | PO-3、PO-4 | B（关键假设，因证据仅 E1 未达 A 级） | E1 | I0 | 身份签发与校验逻辑审查 | identity | 伪造租户声明使 `SameTenant` 判定失真 | 2027-06-04 |
| B-BACKEND-ISOLATION | 后端以租户/命名空间为强制隔离维度；后端实现不在模型内 | 模型外（RR-1） | B | E0（低于 B 级门槛，不支撑结论） | I0 | 后端隔离设计说明 | storage-platform | 模型外跨租户访问与侧信道不可排除，转 RR-1 | 2027-06-04 |
| B-POLICY-FREEZE | 验证与复算期间策略配置冻结 | PO-1–PO-4（复算期） | B | E1 | I0 | 变更窗口规则 | ops | 配置漂移使已验证状态与运行状态不一致，结论重算 | 2027-06-04 |

完整账本、证据明细与失效规则见 [assumptions.md](assumptions.md)。

## 8. 证明义务（五项 + 审计 + 入口）

### 8.0 PO 索引（供 §10 / §11 引用；义务正文见 §8.1–8.5）

| PO | 义务 | 模型内结论 | 引用定理 | 模型外依赖 |
|---|---|---|---|---|
| PO-1 | 完全中介：`Step` 只经 `Authorized` | 模型内通过 | `wellformed_step_authorized`、`step_iff_raw_authorized` | A-COMPLETE-MEDIATION（E1，未证明） |
| PO-2 | 契约等价：`Step ↔ RawStep ∧ Authorized` 为唯一安全谓词 | 通过 | `step_iff_raw_authorized`、`reference_contract` | A-PREFIX-MAP-CONTROLLED（E1） |
| PO-3 | 跨租户写/删不可达 | 通过（单步 + 任意可达状态） | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write`、`cross_tenant_delete_impossible` | A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED |
| PO-4 | 跨租户读不可达 | 通过 | `read_only_same_tenant`、`cross_tenant_read_impossible` | A-IDENTITY-TENANT-TRUSTED（E1） |

### 8.1 充分性（Goal_formal ↔ Goal_natural）

- **Goal_natural**：租户 A 的主体不能写、读、删除租户 B 的对象；任何执行序列之后该性质仍成立。
- **Goal_formal**：在 `Reachable` 状态下，任何对象操作的 `Step` 都要求 `SameTenant` 成立——单步由 `cross_tenant_write_impossible` / `cross_tenant_delete_impossible` / `read_only_same_tenant` 排除，历史状态由 `reachable_no_cross_tenant_write` 排除，读的另一侧由 `cross_tenant_read_impossible` 排除。
- **映射缺口**：自然语言中的"对象"在模型里抽象为租户属性与数据；前缀语法、后端命名空间、内容级泄漏（错误码、存在性、时序）不在模型内（§6.3），由假设与 RR-1/RR-3 承担。
- **结论**：模型内充分性成立（E2 可复跑）；真实系统充分性依赖 A-COMPLETE-MEDIATION 等 E1 假设，**未证明**。

### 8.2 覆盖性（攻击向量枚举与覆盖状态）

- 攻击向量枚举：跨租户写、跨租户读、跨租户删除、无能力写入、空策略放行、前缀重新映射（模型外）——EX-1 至 EX-5 逐条登记（§10）。
- 覆盖状态：**未测量**（`meta.coverage` 为 0/0、`vectors=null`），§9 列出 5 类未覆盖类别及 owner/补齐方式。
- **结论**：覆盖性**不成立**（未测量）；该项是等级 B"一侧不足"的组成部分，不得写成覆盖率或通过率。

### 8.3 可实现性（E⊨A，逐条证据等级）

| 假设 | 证据等级 | 独立性 | 是否支撑结论 |
|---|---|---|---|
| A-COMPLETE-MEDIATION | E1 | I0 | 仅满足 B 级门槛，未达 A 级（≥E2） |
| A-PREFIX-MAP-CONTROLLED | E1 | I0 | 同上 |
| A-IDENTITY-TENANT-TRUSTED | E1 | I0 | 同上 |
| B-BACKEND-ISOLATION | E0 | I0 | 不支撑结论，转 RR-1 |
| B-POLICY-FREEZE | E1 | I0 | 支撑复算条件 |

- 模型内可实现性：`Step` / `Reachable` 在 Lean 中实际构造，"模型可表达"由 `demo_step` 等非空性 witness 证明（§8.5）。
- **结论**：模型内可实现性成立；外部假设可实现性**部分成立**（三项关键假设 E1、一项 E0），未达 A 级证据要求。

### 8.4 无害性（新增攻击面 / 权限 / 网络路径 / 可用性 + 不变量保持）

- **新增攻击面**：PEP 成为所有对象流量的单点与性能瓶颈（RR-4）；审计日志通道成为新依赖（告警与日审，RR-2）。
- **新增权限**：部署 PEP、修改前缀↔租户映射、调整策略需要运维权限，已用双人复核、版本化发布与变更窗口约束。
- **新增网络路径**：对象读写由"直连后端"变为"经 PEP 一跳"，增加延迟与故障域；未新增绕过 PEP 的直连通道（H-4）。
- **可用性**：PEP 故障时降级为拒绝，不降级为放行（RR-4）；容量与 SLO 需评审。
- **不变量保持**：跨租户写/读/删不可达在任意 `Reachable` 状态保持（`reachable_no_cross_tenant_write`），拒绝可观测（`observes_other_tenant_denied`），且不破坏 `no_cap_no_write`、`empty_policy_denies_all` 等既有排除性。
- **结论**：模型内无损；模型外新增面均有 owner 与残余风险编号，未发现"为修复一处而引入更大攻击面"的证据。

### 8.5 非空虚性（witness 存在 + 区分 witness）

- **witness 存在**：`demo_step` 与 `demo_reachable_step` 表明 `demoState` 下存在合法可达迁移，安全不是"因为无任何操作可达"。
- **区分 witness**：`raw_unauthorized_possible` 与 `demo_cross_unauthorized` 表明未授权迁移可陈述，但被 `Authorized` 拒绝；坏行为与好行为可区分，排除"全量拒绝"的平凡解。
- **结论**：通过；非空虚性同时约束审计——若模型退化为全拒绝，上述区分 witness 会失败。

### 8.6 公理审计

- 命令：`cd examples/tenant-isolation/lean && lake build`；证明入口对 16 条引用定理逐条 `#print axioms`。
- 结果（2026-12-04，exit 0）：全部输出均为 `depends on axioms: [propext, Classical.choice, Quot.sound]`，或"不依赖公理"；**无 `sorryAx`、无自定义公理**。
- 白名单：仅 `propext`、`Classical.choice`、`Quot.sound`（与 AGENTS R2 一致）。
- 定理计数核对：`assets/lean/Contract.lean` 共 41 条 theorem/lemma（`grep -c "theorem\|lemma"`）；本证明入口引用其中 16 条，均可检索到。

### 8.7 证明入口

[lean/Proof.lean](lean/Proof.lean) 是本设计的唯一证明入口：`import Contract`，按 PO 分组 `#check` 与 `#print axioms`，并以 `demoState` 的非空性 witness 复核。评审者只读此文件即可看到全部推导入口；契约接口清单与公理审计输出由构建打印。复算：`cd examples/tenant-isolation/lean && lake build` → exit 0。

## 9. 覆盖性论证

**本示例未做威胁向量覆盖测量。** `meta.coverage` 记录为 `modeled=0`、`total=0`、`vectors=null`、`out_of_scope=[]`；仓库脚本对"0/0 且 vectors=null"按"未测量"处理，不产生覆盖率结论。**任何文件都不得把该状态写成覆盖率或通过率**，也不得把 Kubernetes 示例的 6/18 移花接木到本 case。

| 未覆盖类别 | 理由 | owner | 补齐方式 |
|---|---|---|---|
| 读返回内容 / 错误码 / 存在性 / 大小 / 时序 / 侧信道 | 模型只做观察标签抽象 | security | 运行期监测 + 专门威胁分析（RR-3） |
| 后端实现、参数语义、供应链 | 模型外 | storage-platform | 后端隔离复核/渗透（RR-1） |
| 运维配置错误、策略发布延迟 | 模型假设策略冻结 | ops | 审计告警、双人复核、演练（RR-2） |
| 身份系统伪造、凭据泄露 | 模型假设身份受信 | identity | 身份系统专项评审（RR-4） |
| 向量清单与覆盖率 | 本公开示例不附带向量文件 | architecture | 建设清单后回填 coverage（deficit 1） |

覆盖性结论：**不成立**（未测量）。因此本证明书不能作为"覆盖充分"的依据；等级 B 中的"一侧不足"即包含此项。

## 10. 反例尝试

| ID | 尝试 | 守卫 / 定理 | 模型内结果 | 模型外风险 |
|---|---|---|---|---|
| EX-1 | 租户 A 主体写租户 B 前缀 | `SameTenant`；`cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 无迁移 | A-COMPLETE-MEDIATION / A-PREFIX-MAP-CONTROLLED 失效时旁路 |
| EX-2 | 租户 A 主体读租户 B 对象 | `read_only_same_tenant`、`cross_tenant_read_impossible` | 无迁移 | 内容/错误码泄漏（RR-3） |
| EX-3 | 无写能力凭据直接写 | `no_cap_no_write`、`empty_policy_denies_all` | 无迁移 | 策略加载错误（A-PREFIX-MAP-CONTROLLED / B-POLICY-FREEZE） |
| EX-4 | 删除他租户对象 | `cross_tenant_delete_impossible` | 无迁移 | A-COMPLETE-MEDIATION 失效时旁路 |
| EX-5 | 前缀重新映射给其他租户 | 模型无前缀概念，不可表达 | 不可判定 | 映射漂移（RR-2） |

**结论**：模型内 4 条反例尝试全部闭合在定理上，未发现模型内反例；EX-5 属模型外，如实登记为残余风险，不写成"已排除"。"未发现反例"不等于"真实系统无风险"。

## 11. 证据

| 证据 | 支撑 | 等级 | 采集（日期） | 位置 |
|---|---|---|---|---|
| E-1 | PO-1 至 PO-4、非空性 | E2 | `lake build` + `#print axioms`（2026-12-04） | [lanes/logic.md](lanes/logic.md) §7 |
| E-2 | A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED | E1 | 设计评审单点核对（2026-12-04；受控记录） | [lanes/evidence.md](lanes/evidence.md) §2 |
| E-3 | A-COMPLETE-MEDIATION 运行时核验 | pending | 目标环境日志抽样（未采集） | [lanes/evidence.md](lanes/evidence.md) §3 |
| E-4 | B-BACKEND-ISOLATION（后端隔离） | E0 | 设计说明（未采集） | [lanes/evidence.md](lanes/evidence.md) §4 |
| E-5 | 成本量级 | E0 | 架构估算（2026-12-04） | [lanes/evidence.md](lanes/evidence.md) §5 |

**等级匹配**：B 级要求模型内命题有可复跑证据（E2，满足）+ 三项关键假设达到 B 级（证据 ≥E1，均为 E1，满足）+ 缺口显式登记（满足）；三项关键假设按规则只能评为 B 级，因此本 case **无 A 级假设**、结论上限 B。A 级要求关键假设 ≥E2 且至少一项由 I≥I2 独立验证、覆盖测量可复核、独立评审无阻断项（均不满足）。**若坚持三项关键假设必须按 A 级（≥E2）处理，则本 case 只能判 C/pilot**——本证明书如实登记该可能，不做升级表述。

## 12. 残余风险

| ID | 风险 | 现行缓解 | owner | 触发条件 | 复审 |
|---|---|---|---|---|---|
| RR-1 | 后端隔离与参数语义未模型化，可能被绕过 | 后端配置复核、网络 ACL、渗透测试（待采） | storage-platform | 后端越权事件、参数语义变更 | 2027-06-04 |
| RR-2 | 前缀映射漂移/回收遗漏导致跨租户暴露 | 双人复核、版本化发布、巡检对账（待建） | platform-security | 映射变更、前缀回收、覆盖漂移 | 2027-06-04 |
| RR-3 | 读返回内容/错误码/存在性/大小/时序/侧信道泄露 | 运行期监测与专项分析（待建） | security | 侧信道研究报告、异常响应差异 | 2027-06-04 |
| RR-4 | PEP 性能回归与单点故障 | 容量评审、SLO 监控、降级为拒绝不降级为放行 | platform-security | P99 超预算、PEP 故障 | 2027-06-04 |
| RR-5 | 公开示例证据不能替代目标环境证据 | deficit 登记、采用者须替换证据 | architecture | 任何采用该示例的发布评审 | 2027-06-04 |

## 13. 结论

### 13.1 结论三维度与建议档位

| 维度 | 结论 | 依据 |
|---|---|---|
| claim_status | conditional | 模型内 PO-1 至 PO-4 通过（E2）；模型外条件未闭环 |
| decision | go-with-controls | O1 通过硬约束、加权分 3.60；与补偿控制及补证计划绑定 |
| deficit | 3 项未关闭：覆盖未测量（owner architecture，2027-06-04）、三项关键假设仅 E1（owner platform-security，2027-06-04）、solo I0 无独立评审（owner governance，2027-03-04） | §9、§7、§12；数组见 `meta.json` 的 `deficit` |

**决策建议档位**：decision_grade=B（档位不是真值等级）——一侧不足：覆盖未测量 + 三项关键假设仅 E1（按规则评为 B 级，无 A 级假设）+ solo I0。

### 13.2 允许 / 禁止表述

- **允许**："在模型 M 与假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 下，跨租户写/读/删不可达已机器检查（结论 B，条件性）"；"结论依赖完全中介、映射配置、身份来源与后端隔离等模型外条件"。
- **禁止**：把模型内结论外推为真实系统的安全保证、合规认证或生产可用；用"覆盖率 100%"替代未测量的如实说明；把假设写成已验证事实；省略模型边界与残余风险。
- 本证明书的结论上限是 B；不得在任何对外材料中升级表述。

### 13.3 为什么不是 A

A 级要求：关键假设达到 A 级（证据 ≥E2 且至少一项由 I≥I2 独立验证）、覆盖测量可复核、独立评审无阻断项。本 case 三项关键假设证据均为 E1、按规则只能评为 B 级，覆盖从未测量，执行者为 solo（I0），故最高 B；补证完成可评估升 A，证据过期则按规则降级。**若坚持三项关键假设必须按 A 级（≥E2）处理，则本 case 不成立（应降 C/pilot）**。

### 13.4 决策与补偿控制

采用 O1 + C-1 至 C-5（完全中介核验、映射双人复核、拒绝告警与日审、后端隔离复核、证据到期降级）。kill 判据：发现绕过 PEP 的直连口径、或任一关键假设被证伪/到期未复审 → 降级 pilot（单租户类型试点）或 C 并重开评审，不得在关键假设失效后继续以 B 级放行。

## 14. 复审条件

| 触发 | 动作 | owner |
|---|---|---|
| 2027-06-04 到期 | 未重新采集证据/复审则假设过期自动降级（最多 C，转 pilot）；不得升 A | governance |
| 架构入口或 PEP 变更 | 重核完全中介，重算 A-COMPLETE-MEDIATION 等级 | platform-security |
| 前缀方案或映射配置变更 | 重核 A-PREFIX-MAP-CONTROLLED，跑映射对账与回归 | platform-security |
| 身份来源或令牌方案变更 | 重核 A-IDENTITY-TENANT-TRUSTED | identity |
| 后端越权/侧信道事件 | 重开威胁模型与 RR-1/RR-3，必要时重开 O2 对比 | storage-platform |

复审时须重跑：`python3 scripts/check_case.py --case examples/tenant-isolation --lean`、`cd examples/tenant-isolation/lean && lake build`、`python3 scripts/coverage.py --check`，并同步 meta、本证明书、[decision.md](decision.md)、[review.md](review.md) 四处。
