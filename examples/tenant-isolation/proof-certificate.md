# 证明书：多租户对象存储前缀隔离（tenant-isolation）

> 本证明书判定的是**单一模型内命题**：在 Lean Contract v1.1 模型中，跨租户写/删/读不可达、拒绝可观测、模型非空。它不是对真实系统的安全背书；真实系统依赖 [assumptions.md](assumptions.md) 的模型外条件，其中三项关键假设仅有文档级证据（E1），按新分级达到 A 档门槛（关键假设 ≥E1），但未达到 S 档门槛（关键假设 ≥E2 且至少一项 I≥I2，且需实现级验证）；威胁向量覆盖未测量，结论等级为 **A 档（理论最高档，未实机验证）**，距 S 档未满足 7 项（S1、S4、S5、S6、S7、S8、S9）。

## 0. 结论卡（Conclusion Card）

| 维度 | 取值 |
|---|---|
| claim_status | conditional（模型内已证，模型外未闭环） |
| decision | go-with-controls（受控推进，绑定补偿控制） |
| deficit | 3 项：覆盖未测量（architecture）、假设仅文档级（platform-security）、无独立复核（governance） |
| decision_grade | A（理论最高档，非真值等级；未实机验证） |
| 覆盖 | 0/0 未测量（禁止百分比，来源 coverage 脚本） |
| 评审 / 有效期 | 单人自审、无独立复核；有效至 2027-06-04 |
| 下一步 | 补证完全中介与后端复核（C-1、C-4）、回填覆盖清单（platform-security，2027-06-04） |

| # | 定理 | 证明什么人话 | 不证明什么 | 公理 |
|---|---|---|---|---|
| 1 | `wellformed_step_authorized` | 良构加授权可执行，谓词不空转 | 真实网关不保证执行 | 仅白名单 |
| 2 | `step_iff_raw_authorized` | 迁移等于裸迁移加授权 | 实现与模型等价 | 仅白名单 |
| 3 | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 单步与可达状态跨租户写不可达 | 后端或运维旁路 | 仅白名单 |
| 4 | `read_only_same_tenant`、`cross_tenant_read_impossible` | 读仅同租户，跨租户读无迁移 | 读内容、错误码、时序 | 仅白名单 |
| 5 | `observes_other_tenant_denied`、`no_cap_no_write` | 他租户观察为拒绝，无能力不可写 | 拒绝通道与侧信道 | 仅白名单 |

### 0.3 负信息带（NIL，6 类固定）

| 类别 | 计数 | 最需知道的一条（Owner / due） | 锚点 |
|---|---|---|---|
| 证明义务未完成（PO 未证） | 0 | 四项义务模型内通过；模型外依赖见下（platform-security，2027-06-04） | §8.0、§8.1–8.5 |
| 模型外未覆盖 | 4 | 读内容、错误码、时序；后端、运维、身份伪造四类（security、storage-platform、ops、identity，2027-06-04） | §9 |
| 覆盖未测量 | 1 | 模型化 0、总数 0、无向量清单，禁百分比（architecture，2027-06-04） | §9 |
| 假设未达门槛 | 3 | 三项关键假设仅文档级（E1），达 A 档门槛、未达 S 档门槛（platform-security，2027-06-04） | §7、assumptions.md |
| 前置条件缺口 | 7 | 七类前置（P1…P7）现状均不等于目标，缺口 7/7（2027-06-04） | §2、§12 |
| 反例 / 高残余风险 | 6 | 不可判定反例 1 条；高残余风险 5 条（EX-5、RR-1…RR-5） | §10、§12 |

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
- **A 档成立**：claim_status=conditional、模型内四条 PO 全通过、公理干净、关键假设均 ≥E1、覆盖缺口已登记 owner/到期、净收益为正、无 refuted/unavailable 阻断 → decision_grade=A（理论最高档），decision 只能 go-with-controls/pilot。
- **为什么不是 S（实际验证通过）**：S 档要求 claim_status=proved（当前 conditional，S1 未满足）、覆盖实测 100%（当前 0/0 未测量，S4 未满足）、关键假设 ≥E2 且至少一项 I≥I2（当前均 E1、I0，S5 未满足）、非作者评审 I≥I2（当前 solo 自审，S6 未满足）、七类前置条件完成（当前缺口 7/7，S7 未满足）、实现级验证（无证明↔代码绑定与实机验证，S8 未满足）、decision=go 且报告自洽（当前 go-with-controls，S9 未满足）；S2（机器检查完整）、S3（公理干净）已满足。逐项见 §13.1。
- 若把 A-COMPLETE-MEDIATION 等关键假设包装成 E2 证据以伪造 S 档，本决策应立即降级并重开评审；本证明书选择显式登记 deficit，而非用声明替代证据。

## 2. 前置条件（P1–P7）

> 说明：本示例为公开脱敏案例，下表"现状"按设计口径描述，不附带组织内配置与数据；七类前置条件现状均不等于目标（缺口 7/7），采用者必须以自身证据替换并重新评级。

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P1 组织治理 | 隔离主张由架构评审受理，跨团队变更需协签 | 设计口径，评审记录未附实测与协签 | 评审受理并可追溯协签 | 评审记录与协签 | 无问责主体，结论失管 | 取得评审记录与协签（2027-06-04） | architecture |
| P2 平台版本 | PEP 是对象读/写/删除的唯一入口，无直连旁路 | 对象网关为统一入口，唯一性待核验 | 入口清单核验 + 拒绝日志抽样 | 入口清单核对 + 拒绝日志抽样（E2） | 一条旁路即破坏 PO-1/PO-2 与实际系统的对应 | 采集入口清单与两周拒绝日志（2027-06-04） | platform-security |
| P3 身份凭证 | 租户声明来自受信令牌/服务注册，不可由请求体伪造 | 令牌/服务注册口径，未验证请求体覆盖 | 签发与校验逻辑禁止请求体覆盖租户 | 签发与校验逻辑审查（E1 以上） | `SameTenant` 判定失真，隔离不覆盖实际主体 | 身份链路专项审查（2027-06-04） | identity |
| P4 网络部署 | 对象存储后端只接受 PEP 的服务凭据，租户网络不可直连 | 设计口径，ACL 复核与穿透测试未做 | 后端仅信任 PEP 凭据与解析后命名空间 | 网络策略/ACL 复核 + 穿透测试 | 模型外跨租户访问不可排除（RR-1） | ACL 复核与穿透测试（2027-06-04） | network |

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P5 数据合规 | 前缀↔租户映射唯一且受控发布，无跨租户复用 | 控制面发布、双人复核口径，唯一性与回收规则未验证 | 映射唯一、受控发布、可对账 | 配置比对 + 变更双人复核（E1→E2） | 前缀歧义把对象暴露给错误租户（RR-2） | 映射对账与变更记录（2027-06-04） | platform-security |
| P6 运维可观测 | 变更审批、灰度、回滚与审计告警 runbook 就绪 | 流程为设计口径，未演练 | 审批/灰度/回滚/告警链路可演练 | 变更记录 + 演练 | 配置漂移或回滚失败，运行状态失控 | 告警演练与 runbook 留档（2027-06-04） | ops |
| P7 人员能力 | 策略配置者与审批者职责分离，跨租户拒绝事件日审 | 职责矩阵与值班记录未建 | 职责分离并每日复核拒绝事件 | 职责矩阵 + 值班记录 | 内部越权与误配置不可发现 | 职责矩阵与值班记录（2027-06-04） | governance |

## 3. 设计图

设计图（组件、信任边界与编号数据流；图元素与 §3.1–§3.4 表格一一对应）：

```mermaid
flowchart LR
  C1["C1 租户调用方"]
  subgraph B1["信任边界 B1：租户 → 平台入口"]
    C2["C2 对象网关 PEP"]
  end
  subgraph B2["信任边界 B2：PEP ↔ 策略源"]
    C3["C3 受控映射配置（PDP）"]
  end
  subgraph B3["信任边界 B3：PEP → 后端（模型外）"]
    C4["C4 对象存储后端（模型外）"]
  end
  subgraph B4["信任边界 B4：控制面 → 配置发布"]
    C6["C6 控制面配置发布（模型外）"]
  end
  C5["C5 审计日志"]
  C1 -->|"D1 请求：租户声明 + 对象键 + 动作"| C2
  C3 -->|"D2 映射与允许列表"| C2
  C2 -->|"D3 放行：服务凭据 + 解析后命名空间"| C4
  C2 -.->|"D4 拒绝/允许事件"| C5
  C4 -->|"D5 返回内容/错误码（模型外）"| C1
  C6 -->|"D6 映射变更（审批/回滚）"| C3
```

### 3.1 组件

| ID | 组件 | 职责 | 信任边界 | 模型内对应 |
|---|---|---|---|---|
| C1 | 租户调用方 | 发出对象读/写/删除请求 | B1 外侧 | 请求主体 `Principal` |
| C2 | 对象网关 PEP | 租户一致性判定、放行/拒绝、写审计 | B1 内侧 | `Step` 的构造与 `Authorized` |
| C3 | 受控映射配置（PDP） | 维护前缀↔租户映射与允许列表 | B2 | `Policy`、`Object.tenant` 的来源 |
| C4 | 对象存储后端 | 持久化对象与数据 | B3（模型外） | 模型外（`data` 抽象） |
| C5 | 审计日志 | 记录拒绝/允许事件 | B1–B3 旁路 | `Observes` 的 `denied` 标签 |
| C6 | 控制面配置发布 | 版本化发布并支持回滚 | B4（模型外） | 模型外（配置冻结假设 B-POLICY-FREEZE） |

### 3.2 信任边界

| 编号 | 内侧 | 外侧 | 跨越方式 | 控制点与假设 |
|---|---|---|---|---|
| B1 | 平台入口（PEP） | 租户 | 对象请求 | 主体身份与对象键不可信，必须由 PEP 校验（A-COMPLETE-MEDIATION） |
| B2 | PEP | 策略源（映射配置） | 策略读取 | 映射与允许列表的完整性由受控发布保证（A-PREFIX-MAP-CONTROLLED） |
| B3 | 后端 | PEP | 放行请求 | 后端只信任平台凭据与解析后的命名空间，不信任调用方参数（模型外，B-BACKEND-ISOLATION） |
| B4 | 控制面 | PEP / 配置 | 配置变更 | 变更必须审批、灰度、可回滚（B-POLICY-FREEZE） |

### 3.3 编号数据流

| 流 ID | 从 | 到 | 数据 | 是否跨越边界 | 控制点 | 模型内是否覆盖 |
|---|---|---|---|---|---|---|
| D1 | 租户调用方 | PEP | 租户声明 + 对象键 + 动作 | 是（B1） | PEP | 覆盖（动作与主体/对象租户） |
| D2 | PEP | 策略源 | 映射与允许列表读取 | 是（B2） | PEP/受控配置 | 覆盖为策略输入（配置真实性为假设） |
| D3 | PEP | 后端 | 服务凭据 + 解析后命名空间 | 是（B3） | PEP | 不覆盖（后端语义模型外） |
| D4 | PEP | 审计日志 | 拒绝/允许事件 | 否（内侧旁路） | PEP | 部分覆盖（`Observes = .denied`） |
| D5 | 后端 | 租户调用方 | 返回内容 / 错误码 | 是（B1/B3） | 无（模型外） | 不覆盖（模型外；转 RR-3） |
| D6 | 控制面 | 映射配置 | 映射变更（审批/回滚） | 是（B4） | 控制面 | 不覆盖（配置冻结假设 B-POLICY-FREEZE） |

### 3.4 图元素 → 模型 → 定理/PO → 证据

| 图元素 | 模型元素 | 定理 / PO | 证据 |
|---|---|---|---|
| C1 + D1 | `Principal`（含 tenant） | PO-3/PO-4 的输入 | E-1 可复算 |
| C2 + D2 | `Step`、`Authorized`、`Policy` | PO-1、PO-2 | E-1 可复算 |
| C2 判定拒绝（D4） | `Observes = .denied` | `observes_other_tenant_denied` | E-1 可复算 |
| C2 写出（D3） | `setData` / `RawStep.write` | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | E-1 可复算 |
| C4 / D5 | 模型外（`data` 抽象） | 无；转 RR-1、RR-3 | E-4 / 待采 |
| C6 / D6 | 模型外 | 无；转 RR-2（A-PREFIX-MAP-CONTROLLED / B-POLICY-FREEZE） | E-2 / 待采 |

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

**依赖等级：三项关键假设、两项一般假设**：A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 为关键假设（结论直接依赖、缺失即不成立），证据均为 E1——满足 A 档门槛（关键假设 ≥E1），但不满足 S 档门槛（关键假设 ≥E2 且至少一项由 I≥I2 独立验证），故结论停在 A 档（理论最高档）；B-BACKEND-ISOLATION 与 B-POLICY-FREEZE 为一般假设，其中 B-BACKEND-ISOLATION 仅 E0、低于一般假设门槛（≥E1），不支撑结论，转入 RR-1 与 deficit 登记。

| ID | 假设 | 影响 PO | 依赖等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| A-COMPLETE-MEDIATION | 完全中介：PEP 是对象读/写/删除的唯一入口 | PO-1、PO-3 | 关键 | E1 | I0（solo 自证） | PEP 入口清单与路由核对（单点评审） | platform-security | 存在旁路则模型不再覆盖实际系统，跨租户访问不可排除 | 2027-06-04 |
| A-PREFIX-MAP-CONTROLLED | 前缀↔租户映射唯一、受控发布，无跨租户复用 | PO-3、PO-4 | 关键 | E1 | I0 | 映射配置归属与发布流程评审 | platform-security | 前缀歧义/回收遗漏产生模型外跨租户访问 | 2027-06-04 |
| A-IDENTITY-TENANT-TRUSTED | 主体租户来自受信令牌/服务注册，不取请求体可篡改字段 | PO-3、PO-4 | 关键 | E1 | I0 | 身份签发与校验逻辑审查 | identity | 伪造租户声明使 `SameTenant` 判定失真 | 2027-06-04 |
| B-BACKEND-ISOLATION | 后端以租户/命名空间为强制隔离维度；后端实现不在模型内 | 模型外（RR-1） | 一般 | E0（低于一般假设门槛，不支撑结论） | I0 | 后端隔离设计说明 | storage-platform | 模型外跨租户访问与侧信道不可排除，转 RR-1 | 2027-06-04 |
| B-POLICY-FREEZE | 验证与复算期间策略配置冻结 | PO-1–PO-4（复算期） | 一般 | E1 | I0 | 变更窗口规则 | ops | 配置漂移使已验证状态与运行状态不一致，结论重算 | 2027-06-04 |

完整账本、证据明细与失效规则见 [assumptions.md](assumptions.md)。

## 8. 证明义务（五项 + 审计 + 入口）

### 8.0 证明结构（主张 → PO → 定理 / 假设）

图的状态与下方 PO 索引表及 §1.1 的 PO 表一一对应：✅ 模型内已证明 / ⚠️ 依赖文档级假设 / ❌ 未证或未测量。

```mermaid
flowchart TD
  CL["§1 主张：跨租户写/读/删不可达、拒绝可观测"]
  PO1["PO-1 完全中介"]
  PO2["PO-2 契约等价"]
  PO3["PO-3 跨租户写/删不可达"]
  PO4["PO-4 跨租户读不可达"]
  CL --> PO1
  CL --> PO2
  CL --> PO3
  CL --> PO4
  PO1 --> T1["wellformed_step_authorized、step_iff_raw_authorized ✅"]
  PO2 --> T2["step_iff_raw_authorized、reference_contract ✅"]
  PO3 --> T3["cross_tenant_write_impossible、cross_tenant_delete_impossible、reachable_no_cross_tenant_write ✅"]
  PO4 --> T4["read_only_same_tenant、cross_tenant_read_impossible ✅"]
  PO1 --> A1["完全中介假设 ⚠️ 仅 E1"]
  PO2 --> A2["映射受控假设 ⚠️ 仅 E1"]
  PO3 --> A2
  PO4 --> A3["身份受信假设 ⚠️ 仅 E1"]
  CL -.-> N1["§9 覆盖未测量 ❌（非 PO，模型外缺口）"]
```

**PO 索引**（供 §10 / §11 引用；义务正文见 §8.1–8.5）：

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
- 覆盖状态：**未测量**（`meta.coverage` 为 0/0、`vectors=null`），§9 列出 4 类未覆盖类别及 owner/补齐方式。
- **结论**：覆盖性**不成立**（未测量）；覆盖实测 100% 是 S4 的必要条件，本项未满足即封顶 A 档，不得写成覆盖率或通过率。

### 8.3 可实现性（E⊨A，逐条证据等级）

| 假设 | 证据等级 | 独立性 | 是否支撑结论 |
|---|---|---|---|
| A-COMPLETE-MEDIATION | E1 | I0 | 满足 A 档门槛，未达 S 档门槛（≥E2 且 I≥I2） |
| A-PREFIX-MAP-CONTROLLED | E1 | I0 | 同上 |
| A-IDENTITY-TENANT-TRUSTED | E1 | I0 | 同上 |
| B-BACKEND-ISOLATION | E0 | I0 | 不支撑结论，转 RR-1 |
| B-POLICY-FREEZE | E1 | I0 | 支撑复算条件 |

- 模型内可实现性：`Step` / `Reachable` 在 Lean 中实际构造，"模型可表达"由 `demo_step` 等非空性 witness 证明（§8.5）。
- **结论**：模型内可实现性成立；外部假设可实现性**部分成立**（三项关键假设 E1、一项 E0），未达 S 档（关键假设 ≥E2 且至少一项 I≥I2）证据要求。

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
- 白名单：仅 `propext`、`Classical.choice`、`Quot.sound`（公理白名单与审计要求见 [references/method.md](../../references/method.md) §1.5 S3）。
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

- 覆盖状态：`modeled=0` / `total=0`、`vectors=null`，**未测量**；无向量清单，不得写百分比。
- 覆盖面缺口另立 deficit 1（owner architecture，due 2027-06-04）：建设向量清单后回填 `python3 scripts/coverage.py --check`，再重评覆盖等级。
- 覆盖性结论：**不成立**（未测量）。因此本证明书不能作为"覆盖充分"的依据；等级 A 档的登记缺口即包含此项，覆盖实测 100%（S4）达标前不得升 S。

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

| ID | 支撑的内容 | 证据等级 | 采集方式 | 位置 | 采集日期 | valid_until | SHA-256 |
|---|---|---|---|---|---|---|---|
| E-1 | PO-1 至 PO-4、非空性 | E2 | `lake build` + `#print axioms` | [lanes/logic.md](lanes/logic.md) §7 | 2026-12-04 | 待补 | 待补 |
| E-2 | A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED | E1 | 设计评审单点核对（受控记录） | [lanes/evidence.md](lanes/evidence.md) §2 | 2026-12-04 | 待补 | 待补 |
| E-3 | A-COMPLETE-MEDIATION 运行时核验 | pending | 目标环境日志抽样 | [lanes/evidence.md](lanes/evidence.md) §3 | 待补（未采集） | 待补 | 待补（模板未提供） |
| E-4 | B-BACKEND-ISOLATION（后端隔离） | E0 | 设计说明 | [lanes/evidence.md](lanes/evidence.md) §4 | 待补（未采集） | 待补 | 待补（模板未提供） |
| E-5 | 成本量级 | E0 | 架构估算 | [lanes/evidence.md](lanes/evidence.md) §5 | 2026-12-04 | 待补 | 待补 |

> `valid_until` 与 `SHA-256` 现有证据记录未提供，统一标"待补"；回填前该证据不可复核、不得据此升级。模板未提供的字段一律不编造。

**等级匹配**：A 档要求 claim_status ∈ {proved, conditional}（conditional，满足）+ 模型内证明/机器检查齐全且非空虚有区分力（E1/E2 可复跑，满足）+ 公理干净（满足）+ 覆盖可测且缺口有 owner/理由/到期（缺口已登记，满足）+ 关键假设 ≥E1（三项关键假设均 E1，满足）+ 独立评审不设 A 档门槛（solo 自证、如实披露 I0 与 COI，满足 A 档披露要求）+ V4/V5 无硬缺口 + 净收益非零/非负（§13.2 正）+ 无 refuted/unavailable 阻断（无）→ 结论 **A（理论最高档）**，decision 只能 go-with-controls/pilot。S 档要求关键假设 ≥E2 且至少一项由 I≥I2 独立验证、覆盖实测 100%、非作者评审 I≥I2、实现级验证（均不满足，逐项见 §13.1），故**不升 S**。**若把三项关键假设的 E1 证据包装成 E2、或把自审包装成独立评审以声称 S 档，本 case 立即降级并重开评审**——本证明书如实登记缺口，不做升级表述。

## 12. 残余风险

| ID | 风险 | 现行缓解 | owner | 触发条件 | 复审 |
|---|---|---|---|---|---|
| RR-1 | 后端隔离与参数语义未模型化，可能被绕过 | 后端配置复核、网络 ACL、渗透测试（待采） | storage-platform | 后端越权事件、参数语义变更 | 2027-06-04 |
| RR-2 | 前缀映射漂移/回收遗漏导致跨租户暴露 | 双人复核、版本化发布、巡检对账（待建） | platform-security | 映射变更、前缀回收、覆盖漂移 | 2027-06-04 |
| RR-3 | 读返回内容/错误码/存在性/大小/时序/侧信道泄露 | 运行期监测与专项分析（待建） | security | 侧信道研究报告、异常响应差异 | 2027-06-04 |
| RR-4 | PEP 性能回归与单点故障 | 容量评审、SLO 监控、降级为拒绝不降级为放行 | platform-security | P99 超预算、PEP 故障 | 2027-06-04 |
| RR-5 | 公开示例证据不能替代目标环境证据 | deficit 登记、采用者须替换证据 | architecture | 任何采用该示例的发布评审 | 2027-06-04 |

## 13. 结论

模型：`assets/lean/Contract.lean` 的 `SecurityArch.Kit`（Contract v1.1）；假设集：§7 五项假设（三项关键假设仅文档级证据）；覆盖：0/0 未测量（禁止百分比，out-of-scope 见 §9）。

**信任根**：对象网关的完全中介 + 受控前缀映射；网关被绕过或映射漂移即隔离失效（RR-1/RR-2）。读侧泄漏等模型外问题见 §12 的监测与业务接受处置。

**制度信任根**：前缀映射发布双人复核（A-PREFIX-MAP-CONTROLLED）；拒绝告警日审（C-5）；模型外残余风险的业务接受人确定为 architecture，须于 2027-06-04 前补签；无赔付方式的损失承担需企业安全委员会书面接受。数据流/入口编号 D1–D6 与失败类 F1–F4 无关。

| 维度 | 取值 | 一句理由 |
|---|---|---|
| claim_status | conditional | 模型内四项义务均通过，模型外条件未闭环 |
| decision | go-with-controls | 受控推进，绑定补偿控制（C-1…C-5）与补证计划；绕过网关直连或关键假设失效即降试点并重开评审 |
| deficit | 3 项 | 覆盖未测量、三项关键假设仅文档级证据、单人自审无独立复核（owner/due 见 §12 与 meta.json） |
| decision_grade（建议档位，不是真值） | A（理论最高档，未实机验证） | 覆盖未测、关键假设未达 S 档门槛（E2 且 I≥I2）、无 I≥I2 非作者评审、无实现级验证，四者缺一即不能升 S（S 档要求见 §13.1） |

对外表述只允许"在声明条件下理论成立（结论 A 档，理论最高档，未实机验证）"一类句式；允许/禁止对照见 [references/certificate-template.md](../../references/certificate-template.md) §13。

**声明**：本结论仅覆盖 §6 模型边界内；不构成"系统安全""已证明安全""合规达标"的结论。

### 13.1 S 档升级验收清单（S1–S9，报告必须携带）

> 当前等级 A（理论最高档）；按 [references/method.md](../../references/method.md) §1.5 的 S1–S9 逐项核对，未满足项即"距 S 差"。等级只由最弱一项决定。

| # | 验收项 | S 档门槛 | 当前状态 | 证据指针 / 复跑命令 | Owner | due | closing evidence |
|---|---|---|---|---|---|---|---|
| S1 | 真值 | `claim_status=proved` | 未满足（conditional） | §0；§8 四项义务模型内已过 | governance | 2027-06-04 | 关键假设证据到 E2 且模型外条件闭环后重评 |
| S2 | 机器检查完整 | 关键 PO 全 proved、非空虚 + 区分力 | 满足 | §1.1、§8.5；`cd examples/tenant-isolation/lean && lake build` | lean-owner | — | — |
| S3 | 公理干净 | 公理 ⊆ 白名单、无 `sorryAx` | 满足 | §8.6 审计输出（`#print axioms`） | lean-owner | — | — |
| S4 | 覆盖实测 100% | `measured=true`、100%、`out_of_scope` 空 | 未满足（0/0 未测量） | §9；`python3 scripts/coverage.py --check` | coverage-owner | 2027-06-04 | 冻结向量清单版本 + SHA-256，逐向量标 modeled/unmodeled |
| S5 | 现实证据 E2 + I≥I2 | 关键假设 ≥E2 且至少一项 I≥I2 | 未满足（关键假设仅 E1、solo I0） | §7、§11 | security-review | 2027-06-04 | 配置审计 + 断网演练 + 独立复跑 |
| S6 | 非作者评审 I≥I2 | 非作者评审 I≥I2 + COI 披露 | 未满足（单人自审 I0） | `review.md` §5 | governance | 2027-06-04 | 安排非作者评审并披露 COI |
| S7 | 前置条件 | P1–P7 无硬缺口、V4 无阻断 | 未满足（P1–P7 证据未采集，缺口 7/7） | §2、§12；review V4/V5 | platform-security | 2027-06-04 | 逐项采集 §2 证据 |
| S8 | 实现级验证 | 证明↔代码/版本绑定（E3 候选）或等价实机验证 | 未满足（无代码绑定、无实机验证） | §6.4 仅意图级精化，无 Proof↔代码映射表 | platform-security | 2027-06-04 | 建立 PO↔代码/版本绑定并做实机拒绝验证 |
| S9 | 决策与报告自洽 | `decision=go`、净收益为正、反例四类、三处一致 | 未满足（go-with-controls） | §0、§10、§13.2；`check_case.py` | case-owner | 2027-06-04 | 关闭补偿控制后转 go 并复核三处一致 |

**一句话验收结论**：当前等级 A（理论最高档）；距 S 未满足 7 项：S1 真值仍 conditional、S4 覆盖未测量、S5 关键假设仅 E1 且无 I≥I2、S6 无 I≥I2 非作者评审、S7 前置条件证据未采集、S8 无实现级验证、S9 决策仍 go-with-controls（S4/S5/S6 即 §0 deficit ①–③）。

### 13.2 净收益与目标达成

**原始威胁路径**（引用 §4 目标映射与 [threat-model.md](threat-model.md) §5 滥用路径）：M1 跨租户写、M2 跨租户读、M3 无权限写、M4 跨租户删除；M5 前缀映射漂移、M6 侧信道推断为模型外路径。

**现状（O0）结果**：O0 为"前缀命名空间 + 应用层约定"，服务端不做统一的租户一致性判定（[options/O0-status-quo/option-card.md](options/O0-status-quo/option-card.md) §1–§2）。对持有合法身份但前缀/租户构造错误的调用方，M1、M2、M4 可达，且不存在模型内可检查的不变量（§4 的 G1–G3 在现状下无机器可检查证据）。判定：现状在 top 威胁路径上失败。

**本方案结果**：模型内 PO-1 至 PO-4 全通过（§1.1、§8.0）——G1/G2/G3 的跨租户写/读/删分别由 `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write`、`cross_tenant_read_impossible`、`cross_tenant_delete_impossible` 排除；G4 拒绝可观测由 `observes_other_tenant_denied` 支撑；G5 非空性与守卫必要性由 witness 支撑（§8.5）。模型外 M5/M6 不在本方案覆盖内（§9）。

**净收益判定：正**。理由：对方案声称覆盖的 top 威胁路径（M1–M4），现状 O0 失败、本方案在声明模型与关键假设下成立（§4、§8）；§10 五条反例尝试在模型内全部闭合、无 open defeater，且未引入更宽的可利用路径（PEP 单点与审计通道依赖已登记为 RR-2/RR-4，§8.4 判定模型内无损）。净收益只对模型内路径成立；M5/M6 与后端直连（RR-1）不计入已挡。

**目标达成判定：部分达成**（引用 §4 G1–G5）：G1 跨租户写不可达、G2 跨租户读不可达、G3 跨租户删除不可达 = 模型内达成（未实机验证）；G4 拒绝可观测 = 部分达成（模型内观察标签成立，实际审计通道未验证，E-3 pending）；G5 模型非空与守卫必要性 = 达成（E-1 可复跑）。目标状态只使用"达成/部分达成/未达成/不在范围"四值，不以等级字母表示。

**结构性不可达三分法处置**：无结构性不可达申报。本方案不覆盖：后端实现与参数语义（RR-1）、前缀映射漂移（RR-2，模型无前缀概念）、策略发布延迟/运维误配置（B-POLICY-FREEZE 仅约束复算期）、身份系统伪造与凭据泄露（A-IDENTITY-TENANT-TRUSTED）；上述如实计入 §9 未覆盖类别与 §12，不计入已挡。不在范围（有 owner 理由）：读返回内容、错误码、对象存在性、大小、响应时序与侧信道（RR-3）——本 case 只判定跨租户可达性，不判定内容级泄漏，该边界在 §6.3 与 §9 已声明。

## 14. 复审条件

| 触发 | 动作 | owner |
|---|---|---|
| 2027-06-04 到期 | 未重新采集证据/复审则假设过期自动降级（最多 B 档，转 pilot）；不得升 S（升 S 需关键假设 ≥E2 且 I≥I2，见 §13.1） | governance |
| 架构入口或 PEP 变更 | 重核完全中介，重算 A-COMPLETE-MEDIATION 等级 | platform-security |
| 前缀方案或映射配置变更 | 重核 A-PREFIX-MAP-CONTROLLED，跑映射对账与回归 | platform-security |
| 身份来源或令牌方案变更 | 重核 A-IDENTITY-TENANT-TRUSTED | identity |
| 后端越权/侧信道事件 | 重开威胁模型与 RR-1/RR-3，必要时重开 O2 对比 | storage-platform |

复审时须重跑：`python3 scripts/check_case.py --case examples/tenant-isolation --lean`、`cd examples/tenant-isolation/lean && lake build`、`python3 scripts/coverage.py --check`，并同步 meta、本证明书、[decision.md](decision.md)、[review.md](review.md) 四处。
