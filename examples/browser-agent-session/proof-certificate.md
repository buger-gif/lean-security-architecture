# 浏览器 Agent 会话边界 · 证明证书

## 0 结论卡

### 0.1 结构化字段

| 字段 | 值 |
|---|---|
| claim_status | conditional |
| decision | go-with-controls |
| decision_grade | A |
| deficit | 23 项：11 条向量未建模、8 条关键假设低于门槛、4 类证据缺口（清单见 meta.json 与 §9、§13.1） |
| coverage | 9/20（measured=false；清单版本 0.1.0，SHA-256 90bc84ba…；未覆盖 11 条） |

> 人读卡片见 decision.md；下一步：2027-03-31 前关闭 8 条低证据假设（Owner：企业安全委员会）。

### 0.2 定理速览（≤5 条）

| # | 定理 | 证明什么 | 不证明什么 | 公理 |
|---|---|---|---|---|
| 1 | high_requires_oob | 高风险被允许时，批准必须验签且来自独立设备 | 不证明真实实现拿到了这些值 | [propext] |
| 2 | domain_subset、grant_actor_bound | 动作三要素在授权域内，授权绑定当前使用者 | 不覆盖业务侧越权读取 | [propext] |
| 3 | session_binding | 被允许动作的会话绑定使用者且未过期 | 不覆盖同机进程窃取 cookie | [propext] |
| 4 | fail_closed、oob_disabled_denies_high | 超时、错误、未认证、通道关闭一律拒绝 | 不证明真实审批服务的可用性 | [propext] |

### 0.3 负信息带（NIL，6 类固定）

| 类别 | 计数与最需知道的一条 |
|---|---|
| 证明义务未完成 | 0：全部义务已证；未建模项单列下一行 |
| 模型外未覆盖 | 11：2FA 代填、凭据钓鱼、本地 cookie、扩展、视觉误判、版本漂移、跨域 iframe、多步组合、TOCTOU、OOB 回放、持久化 |
| 覆盖未测量 | 9/20：分母 20 条向量，实测未做（无回放工件），升级要求实测 100% |
| 假设未达门槛 | 8：页面隔离、接线、密钥隔离、授权下发、会话时效、失败关闭、设备身份、实现接线，均低于门槛 |
| 前置条件缺口 | 7：七类前提现状均未达目标；明细与补齐动作见 §2 |
| 反例 / 高残余风险 | 5：模型外旁路 1 类未尝试 + 4 条高残余（OOB 被攻破、跨域注入、OOB 回放、持久化） |

## 1 主张

以下主张只在 `lean/Contract.lean` 的模型与 §7 假设账本内成立；术语见 [glossary](../../references/glossary.md)。C1–C4 与 C5–C7 分两张表，字段固定。

| 主张（一句话） | 证伪条件 | 范围 In | 范围 Out | 与决策的关系 | Owner |
|---|---|---|---|---|---|
| C1 高风险动作被允许时，带外信号必须 approved、验签通过、设备独立 | 构造 allow 但 enabled=false、未验签、同设备或非 approved | 高风险动作、OOB 信号、策略开关 | 页面注入内容、OOB 服务实现 | 支持目标形态的「带外独立」硬约束 | security-architecture |
| C2 被允许动作的站点/账号/操作类全部在授予范围内，且授权绑定当前使用者 | 构造 allow 但任一要素越域或授权 actor 错配 | 动作三要素、授权表 | 租户内部业务越权读取 | 支持「最小授权」硬约束 | security-architecture |
| C3 被允许动作的会话绑定使用者且未过期 | 构造 allow 但会话属于他人或已过期 | 会话主体、时效位 | cookie 窃取与 profile 复用 | 支持「会话短时效」硬约束 | security-architecture |
| C4 高风险动作拿不到 approved 信号时一律拒绝，通道关闭也拒绝 | 构造 requiresOob 且非 approved 却 allow | 超时、错误、拒绝、未认证、通道关闭 | OOB 服务可用性与恢复时间 | 支持「失败关闭」硬约束 | security-architecture |

| 主张（一句话） | 证伪条件 | 范围 In | 范围 Out | 与决策的关系 | Owner |
|---|---|---|---|---|---|
| C5 伪造批准（验签失败或同设备）不构成授权 | 构造 approved 且验签失败/同设备却 allow | 信号验签位、设备身份 | 签名算法被攻破、密钥泄露 | 支持「可验签前置」硬约束 | security-architecture |
| C6 现状基线允许被注入驱动的页面确认直接执行高风险动作 | 构造现状基线拒绝该路径 | 现状基线决策函数 | 真实浏览器实现 | 证明 O0 不满足 I1，是选目标形态的动机 | security-architecture |
| C7 6 类操作类中 5 类被判为高风险，高风险 OOB 强制覆盖 5/6 | 复算得到不同分档 | `riskOf` 静态枚举 | 运行时真实动作分类 | 为「高风险范围」提供可复算基线 | security-architecture |

## 2 前置条件（P1–P7）

本表回答「证明落地还缺哪些组织/平台/身份/网络/数据/运维/人员前提」；七类现状均未达目标，故 NIL 记 7 条缺口。

**P1–P4**

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P1 组织治理 | 试点与例外由委员会批准并留台账 | 未批准 | 批文 + 例外台账 | 批文编号与季度审计 | 试点无授权依据 | 2027-01-31 前提交委员会 | 企业安全委员会 |
| P2 平台版本 | Agent 与浏览器版本钉死并纳入白名单 | 未钉死 | 版本白名单 + 升级回归 | 版本清单与回归用例 | 版本漂移导致站点绑定失效 | 2027-02-28 完成钉版 | 浏览器安全团队 |
| P3 身份凭证 | 会话短时效、设备身份可信上报 | 未强制 | 15 分钟会话 + 设备绑定 | 会话策略审计与绑定演练 | 会话被同机进程复用 | 2027-03-31 完成策略与演练 | 身份团队 |
| P4 网络部署 | 试点终端出站流量强制经 DLP/隔离 | 未部署 | 全量强制 | 策略审计与抓包抽样 | 数据外带无拦截 | 2027-04-30 完成部署 | 终端平台团队 |

**P5–P7**

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P5 数据合规 | 高风险动作数据分类与留存策略 | 未分类 | 分类清单 + 90 天留存 | 清单审批与抽样 | 合规与审计缺口 | 2027-04-30 完成分类 | 数据合规 |
| P6 运维可观测 | 五元组遥测与 SLI 告警链路 | 字段缺失 | 15 分钟还原五元组 | 故障注入演练 | 退出机制失效 | 2027-03-31 完成采集与演练 | 可观测性团队 |
| P7 人员能力 | 值班、变更与 kill switch 演练 | 未演练 | 季度演练 | 演练记录 | 事件处置失败 | 2027-03-31 完成首次演练 | 安全运营 |

## 3 设计图

### 3.0 编号结构图

```mermaid
flowchart LR
  subgraph B1["B1 页面 ↔ Agent"]
    C1["C1 浏览器会话与 Profile"]
    C2["C2 页面输入与注入内容"]
  end
  subgraph B2["B2 Agent ↔ SaaS"]
    C3["C3 站点白名单 PEP"]
    C4["C4 带外审批 PDP"]
  end
  subgraph B3["B3 审批通道"]
    C5["C5 OOB 服务（签名 + 设备身份）"]
  end
  C6["C6 审计与遥测"]
  C2 -->|"F1 页面内容"| C1
  C1 -->|"F2 动作请求"| C3
  C3 -->|"F3 授权与风险查询"| C4
  C4 -->|"F4 带外审批请求"| C5
  C5 -->|"F5 批准信号"| C4
  C4 -->|"F6 允许/拒绝"| C3
  C3 -->|"F7 执行并留痕"| C1
  C3 -.->|"F8 审计事件"| C6
  C4 -.->|"F9 失败/超时"| C6
```

### 3.1 组件

| 组件 | 职责 | 信任区 | 关键证据 |
|---|---|---|---|
| C1 浏览器会话 | 持有登录态与 profile，发起动作 | 边界内侧 | EV-01 |
| C2 页面输入 | 页面内容、注入文本、确认按钮 | 不可信 | EV-04（未执行） |
| C3 站点白名单 PEP | 动作域校验与执行拦截 | 边界上 | EV-01 |
| C4 带外审批 PDP | 验签、设备独立、失败关闭 | 边界上 | EV-01、EV-05（未执行） |
| C5 OOB 服务 | 签发批准信号与设备身份 | 独立通道 | EV-05（未执行） |
| C6 审计与遥测 | 五元组与 SLI | 可信 | EV-06（未执行） |

### 3.2 信任边界

| 边界 | 两侧 | 穿越控制点 | 证据 |
|---|---|---|---|
| B1 页面 ↔ Agent | 不可信页面 → 可信授权路径 | 页面输入不进入 authorize（A1） | EV-07（未执行） |
| B2 Agent ↔ SaaS | Agent → 站点资源 | C3 PEP + C4 PDP | EV-01 |
| B3 审批通道 | 浏览器 → 独立设备 | 验签 + 设备身份比对 | EV-01、EV-05（未执行） |

### 3.3 编号数据流

| 编号 | 数据流 | PEP / PDP | 受控动作 | 对应 PO / 定理 |
|---|---|---|---|---|
| F1 | 页面内容 → Agent 感知 | C2 | 读页面 | 不建模（读返回内容） |
| F2 | 动作请求 → 站点 | C3 | 高风险动作 | PO-02 / domain_subset |
| F3 | 动作 → 授权与风险判定 | C3 / C4 | 风险分级 | PO-02、PO-09 |
| F4 | 审批请求 → OOB 服务 | C4 / C5 | 带外请求 | PO-01 / high_requires_oob |
| F5 | 批准信号 → PDP | C4 | 验签与设备比对 | PO-01、PO-05 |
| F6 | 判定 → PEP | C4 | 允许/拒绝 | PO-04 / fail_closed |
| F7 | 执行并留痕 | C3 / C6 | 写动作 | PO-03 / session_binding |
| F8 | 审计事件 | C6 | 审计 | PO-10 |
| F9 | 失败/超时 | C4 / C6 | 失败关闭 | PO-04 / oob_disabled_denies_high |

### 3.4 图 ↔ 模型 ↔ 定理 / PO ↔ 证据

| 图元素 | 模型元素 | 定理或 PO | 证据 ID |
|---|---|---|---|
| C1、F2 | Session、sessionUsable | PO-03 / session_binding | EV-01 |
| C3、F2 | Grant、Action、inDomain | PO-02 / domain_subset | EV-01 |
| C3、F2 | grantBound | PO-02 / grant_actor_bound | EV-01 |
| C4、F4–F6 | OobPolicy、OobSignal、oobGate | PO-01 / high_requires_oob | EV-01 |
| C4、F6、F9 | authorize、legacyDecide | PO-04、PO-08 / fail_closed、legacy_gap | EV-01 |
| C5、F5 | OobSignal.signatureValid、oobDevice | PO-05 / forged_approval_denied | EV-01 |
| C6、F8 | 遥测字段 | PO-10 / 元属性 | EV-06（未执行） |

缺 3.4 映射表按装饰图退回；本表每行都可回溯到定理或证据。

## 4 目标映射

| 自然语言目标 | Lean 谓词 | 映射理由 | 不覆盖部分 |
|---|---|---|---|
| 高风险动作必须带外确认 | `authorize = allow → enabled ∧ 验签 ∧ 设备独立 ∧ approved` | 决策函数把这四项写成合取门，任一项假即 deny | 页面注入内容、OOB 服务被攻破 |
| 动作不得越权 | `allow → site ∈ sites ∧ account ∈ accounts ∧ op ∈ ops` | 三要素逐项成员判定，缺一即 deny | 租户内部业务级越权读取 |
| 会话不可转交 | `allow → actor = session.user ∧ ttlOk` | 会话绑定使用者并带时效位 | cookie 窃取、同机进程复用 |
| 失败必须关闭 | `requiresOob ∧ ¬approved → deny` | 失败态在门函数里落到 false | OOB 服务可用性、恢复时间 |
| 现状基线不满足 I1 | `legacyDecide = allow ∧ requiresOob` 可构造 | 页面确认位是现状授权的唯一门槛 | 真实浏览器实现差异 |

## 5 现行条件

| 事实 | 值 | 来源 | 核查日期 | 有效期 | Owner |
|---|---|---|---|---|---|
| 模型与证明可构建 | `lake build` 通过，35 条定理 | `(cd lean && lake build)` | 2026-12-06 | 2027-03-31 | security-architecture |
| 公理集干净 | 仅 `[propext]`，无 sorryAx | `gen_axiom_audit.py --check --dir lean` | 2026-12-06 | 2027-03-31 | security-architecture |
| 向量清单 | 20 条，建模 9 | `vectors/browser-threats.yaml` + coverage.py | 2026-12-06 | 2027-03-31 | security-architecture |
| 独立评审 | 无；本轮为单作者自检（I0） | 本文件 §11、review.md | 2026-12-06 | 2027-03-31 | 企业安全委员会 |
| 注入样本回放 | 未执行，无工件 | EV-04 | 2026-12-06 | 2027-03-31 | AI 应用团队 |
| OOB 独立性 | 未实测 | EV-05 | 2026-12-06 | 2027-03-31 | 身份与访问团队 |

## 6 模型与边界

- 模型文件：[lean/Contract.lean](lean/Contract.lean)；证明入口：`lean/Proof.lean`；`lake build` 通过（35 条定理）。
- In：站点、账号、操作类、会话时效、授权绑定、带外结果/验签/设备身份、动作三要素、页面确认位（仅现状基线）。
- Out（逐条写明）：**不覆盖读返回内容、错误码/存在性/大小、时序、侧信道**；不覆盖内核 0day、供应链、扩展生态、配置漂移、人的操作。
- 本案例不使用 Contract v1.1，故不引用 `step_iff_raw_authorized`；「完全中介假设」以 A2（所有高风险动作经 authorize 路径）登记，未验证 A2 前不得把模型结论外推为实现结论。
- Out 兜底：无法建模的内容登记在 §7 假设与 §12 风险，不以「模型边界」免责。
- 非空虚 witness：`low_risk_allows`、`high_allow_witness`；区分 witness：`legacy_gap`、`authorize_depends_on_attestation`、`authorize_depends_on_device`。

### 6.1 模型能区分与不能区分的世界

| 问题 | 能否区分 | 依据 |
|---|---|---|
| 页面伪造确认 vs 真实用户确认 | 不能：目标决策函数没有页面输入位 | `authorize` 签名不含 PageInputs |
| 攻击者伪造批准 vs 网络故障 | 不能：都落到 deny | `fail_closed`、`oob_disabled_denies_high` |
| 同一信号被跨动作重放 | 不能：信号无 actionDigest/nonce | V19 未建模，§12 R-03 |
| 设备身份被页面篡改 | 不能：模型信任信号里的设备编号 | A7 假设，E0 |
| 多步组合与 TOCTOU | 不能：模型按单动作裁决 | V17、V18 未建模 |
| 换信号/换设备/换时效/换账号 | 能：决策从 allow 变 deny | `authorize_depends_on_*` 系列 |

### 6.2 四项明确不覆盖

- **读返回内容**：Agent 读到的页面内容可能被注入，但模型只裁决动作，不裁决「读取后是否被说服」；由注入检测与 V01–V04 的监控承接。
- **错误码**：OOB 服务的错误码到模型里被压成 `error`/`unauthenticated` 两类，无法区分「超时」与「拒绝」的实现细节；由失败注入测试（A6）补齐。
- **时序**：模型没有时间维度，无法表达 TOCTOU 与批准过期；由 V18 的一致性校验补偿。
- **侧信道**：模型不覆盖页面响应时间、资源大小、存在性差异等泄露；由 §12 R-06 的限流与审计承接。

### 6.3 证据等级上限

即使构建通过，本轮证据等级上限为 E1（机器检查，非运行时）；E0 项与缺口见 §7、§11。

## 7 假设账本

| ID | 假设 | 影响 PO | 依赖等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 页面输入不进入目标授权路径 | PO-01、PO-05 | 关键 | E0 | I0 | 端点实现评审（未做） | AI 应用团队 | I1 退化为页面确认 | 2027-03-31 |
| A2 | 所有高风险动作经 authorize，无旁路 | PO-01、PO-04 | 关键 | E0 | I0 | 动作覆盖清单（未做） | AI 应用团队 | 模型与实现脱节 | 2027-03-31 |
| A3 | OOB 签名密钥不被页面/浏览器侧取得 | PO-01、PO-05 | 关键 | E0 | I0 | 密钥审计与轮换演练（未做） | 身份与访问团队 | 伪造批准可过 | 2027-03-31 |
| A4 | 授权由治理流程下发，Agent 不可自我扩权 | PO-02 | 关键 | E0 | I0 | 授权变更审计（未做） | 安全架构 | 动作域失守 | 2027-03-31 |
| A5 | 会话短时效且绑定使用者，同机进程不可复用 | PO-03 | 关键 | E0 | I0 | 会话策略审计（未做） | 身份团队 | 会话被接管 | 2027-03-31 |
| A6 | 实现不会把 OOB 超时/错误当作成功 | PO-04 | 关键 | E0 | I0 | 失败注入测试（未做） | AI 应用团队 | 失败开放 | 2027-03-31 |
| A7 | 设备身份由可信通道上报，页面不可篡改 | PO-01、PO-05 | 关键 | E0 | I0 | 设备绑定演练（未做） | 终端平台团队 | 同设备冒充带外 | 2027-03-31 |
| A8 | 站点白名单以主框架 origin 强制 | PO-02 | 一般 | E0 | I0 | 跨域失败注入（V16，未做） | Web 平台团队 | 跨域绕过 | 2027-04-30 |
| A9 | 操作类风险分级由产品与安全共同确认 | PO-02、PO-09 | 一般 | E1 | I0 | 分档复算脚本 | 安全架构 | 分档漂移 | 2027-04-30 |
| A10 | 遥测能还原五元组 | PO-10 | 一般 | E0 | I0 | 遥测演练（未做） | 可观测性团队 | 退出机制失效 | 2027-04-30 |
| A11 | 真实实现先经带外审批，页面确认不触发执行 | PO-01、PO-05 | 关键 | E0 | I0 | 实现评审（未做） | AI 应用团队 | 模型结论不可外推 | 2027-03-31 |
| A12 | 同形 UI、iframe/跨域、多步组合、TOCTOU 不在模型内 | PO-07、PO-08、PO-10 | 一般 | E0 | I0 | §12 补偿验收（未做） | 见 §9 | 残余风险不可控 | 2027-05-31 |

关键假设低于门槛（A 档要求 E1）的是 A1–A7、A11，共 8 条，已进 deficit；S 档要求关键假设 E2 且至少一条 I2，当前不满足。

## 8 证明义务（PO）

### 8.0 结构图

```mermaid
flowchart TD
  CL["§1 主张：模型内 I1/I2/I3 与失败关闭"] --> P1["PO-01 高风险必带外"]
  CL --> P2["PO-02 动作域与授权绑定"]
  CL --> P3["PO-03 会话绑定"]
  CL --> P4["PO-04 失败关闭"]
  CL --> P5["PO-05 伪造批准不可信"]
  P1 --> T1["high_requires_oob ✅"]
  P2 --> T2["domain_subset、grant_actor_bound ✅"]
  P3 --> T3["session_binding ✅"]
  P4 --> T4["fail_closed、oob_disabled_denies_high ✅"]
  P5 --> T5["forged_approval_denied、same_device_oob_denied ✅"]
  CL --> P6["PO-06 区分力 witness"]
  P6 --> T6["authorize_depends_on_* ✅"]
```

### 8.1 PO 表

| PO | 类型 | 命题（含 Lean 定理） | 状态 | 公理 | 证据 |
|---|---|---|---|---|---|
| PO-01 | 不变式 | 高风险 allow → enabled ∧ 验签 ∧ 设备独立 ∧ approved（high_requires_oob） | 已证 | [propext] | EV-01 |
| PO-02 | 不变式 | allow → 三要素在域内且授权绑定当前使用者（domain_subset、grant_actor_bound） | 已证 | [propext] | EV-01 |
| PO-03 | 不变式 | allow → 会话绑定使用者且未过期（session_binding） | 已证 | [propext] | EV-01 |
| PO-04 | 不变式 | requiresOob ∧ ¬approved → deny；通道关闭、超时、错误、未认证分别有具名定理（fail_closed、oob_disabled_denies_high、timeout_denied、error_denied、unauthenticated_denied） | 已证 | [propext] | EV-01 |
| PO-05 | 不变式 | 验签失败或同设备的 approved 不构成授权（forged_approval_denied、same_device_oob_denied） | 已证 | [propext] | EV-01 |
| PO-06 | 超属性 | 只改信号可信度/设备/时效/账号，决策从 allow 变 deny（authorize_depends_on_attestation、authorize_depends_on_device、authorize_depends_on_session、authorize_depends_on_domain） | 已证 | [propext] | EV-01 |
| PO-07 | 超属性 | 越权场景的具名拒绝：跨用户、过期、跨授权、跨账号（cross_user_denied、expired_session_denied、cross_grant_denied、cross_account_denied） | 已证 | [propext] | EV-01 |
| PO-08 | 构造性反例 | 现状基线允许被注入驱动的页面确认执行高风险动作（legacy_allows_high_without_oob、legacy_gap） | 已证 | [propext] | EV-01 |
| PO-09 | 非空虚 | 低风险可执行、且存在高风险 allow 的 sat witness（low_risk_allows、high_allow_witness） | 已证 | [propext] | EV-01 |
| PO-10 | 元属性 | 35 条定理无 sorry、无新公理；公理审计通过（元属性，不是定理） | 已证 | [propext] | EV-01、EV-08 |

### 8.2 公理审计（脚本实际输出，可复跑）

```bash
python3 scripts/gen_axiom_audit.py --check --dir examples/browser-agent-session/lean
```

```text
axiom audit: OK — examples/browser-agent-session/lean: 35 条 theorem/lemma 的公理依赖均在白名单内（propext、Classical.choice、Quot.sound）；2 个模块（子项目不要求 statements.lock）
```

### 8.3 五项义务逐条结论

| 义务 | 结论 | 证据指针 |
|---|---|---|
| 8.1 充分性：PO 足以覆盖 §1 主张 | 通过（模型内），模型外 11 条不计入 | §4 映射、§9 |
| 8.2 覆盖性：每威胁与边界至少一个 PO/vector | 部分通过：20 条中 9 条有模型对应 | §9 |
| 8.3 可实现性：PEP/PDP 能产生该事件 | 条件通过：接线依赖 A1/A2/A11（E0） | EV-07（未执行） |
| 8.4 无害性：安全控制不破坏必需功能 | 条件通过：低风险动作无额外审批（low_risk_allows），高风险单笔多 30–90 秒 | EV-01、§12 |
| 8.5 非空虚：sat witness + mutant witness | 通过：high_allow_witness、legacy_gap、authorize_depends_on_* | §10、EV-01 |

### 8.4 无害性

低风险动作在 `low_risk_allows` 中不要求带外信号，说明模型不是全拒绝；高风险动作每笔增加一次带外审批（单笔延迟约 30–90 秒）与 4 人日/月运维成本，属于已知代价。真实可用性影响未实测（E0），试点期以 §5 退出条件兜底。

### 8.5 非空虚与区分力

- sat witness：`low_risk_allows`（低风险动作 allow）、`high_allow_witness`（存在高风险 allow，给定合法信号）。
- mutant witness：`legacy_gap`（现状基线 allow、目标规格 deny，同一动作）。
- 区分力 witness：`authorize_depends_on_attestation`、`authorize_depends_on_device`、`authorize_depends_on_session`、`authorize_depends_on_domain`；删掉对应门后结论确实失败。

## 9 覆盖性论证

分母 20 条向量，分子 9 条有模型对应，未覆盖 11 条；`coverage.measured=false`，S 档要求实测 100%，故本案例最高 A。

| 分母 | 分子 | 未覆盖 | 覆盖率 | 清单版本 | 清单 SHA-256 |
|---|---|---|---|---|---|
| 20 | 9 | 11 | 9/20 | 0.1.0 | 90bc84babc5a3f014e70473c30e63a194462bf43fbacee3fbc6b41e4771cd308 |

未覆盖 / out-of-scope 清单（`meta.coverage.out_of_scope` 受 schema 限制只能存字符串 ID，理由、owner、到期见下表与 meta.deficit）：

| 向量 ID | 是否 modeled | out-of-scope | 处理（假设/风险/补偿） | Owner | 到期 |
|---|---|---|---|---|---|
| V05 | 否 | 是 | 2FA 代填：身份团队做 OTP 不可代填验收；风险 R-04 | 身份与访问团队 | 2027-04-30 |
| V11 | 否 | 是 | 凭据钓鱼：反钓鱼演练 + 凭据代理；风险 R-04 | 终端平台团队 | 2027-04-30 |
| V12 | 否 | 是 | 本地 cookie：profile 加密 + 终端 DLP；风险 R-04 | 终端平台团队 | 2027-04-30 |
| V13 | 否 | 是 | 恶意扩展：扩展白名单与签名校验；风险 R-05 | 浏览器安全团队 | 2027-05-31 |
| V14 | 否 | 是 | 视觉误判：动作前状态哈希与选择器约束；风险 R-05 | AI 应用团队 | 2027-04-30 |
| V15 | 否 | 是 | 版本漂移：版本基线钉死与升级回归；风险 R-05 | 浏览器安全团队 | 2027-05-31 |
| V16 | 否 | 是 | iframe/跨域：主框架 origin 强制（必测旁路）；风险 R-02 | Web 平台团队 | 2027-04-30 |
| V17 | 否 | 是 | 多步组合：任务级预算与意图链告警（必测旁路）；风险 R-02 | AI 应用团队 | 2027-05-31 |
| V18 | 否 | 是 | TOCTOU：确认-执行参数一致性校验（必测旁路）；风险 R-02 | 浏览器安全团队 | 2027-05-31 |
| V19 | 否 | 是 | OOB 回放：审批服务 nonce 与动作摘要绑定（必测旁路）；风险 R-03 | 身份与访问团队 | 2027-04-30 |
| V20 | 否 | 是 | 持久化动作：禁止自动执行与计划任务白名单（必测旁路）；风险 R-01 | AI 应用团队 | 2027-05-31 |

## 10 反例尝试

| 类别 | 必答问题 | 做法 | 结果 | 证据 |
|---|---|---|---|---|
| 取反主定理 | 能否构造 allow 但高风险无独立 OOB？ | 变异实验：把 `oobApproved` 改恒真/把设备比较改恒真/删验签，逐一 `lake build` | 已尝试，均编译失败（定理被破坏） | EV-01 复跑记录 |
| 组合字段绕过 | 账号/站点/操作类交叉组合是否可达？ | `cross_account_denied`、`cross_grant_denied`、`cross_user_denied` 构造 | 已尝试，均 deny | EV-01 |
| 失败开放 | 超时、错误、未认证、通道关闭时行为？ | `timeout_denied`、`error_denied`、`unauthenticated_denied`、`oob_disabled_denies_high` | 已尝试，均 deny | EV-01 |
| 旁路豁免 | PEP 之外入口、管理面、数据面旁路？ | 页面注入、跨域 iframe、OOB 回放、持久化、端点侧窃取 | 未尝试（模型外，E0） | V16–V20、§12 |

mutant witness：`legacy_gap` 证明「删掉带外门，结论失败」；`legacy_allows_high_without_oob` 给出同一高风险动作在现状基线可执行的具体构造。

## 11 证据

| ID | 类型 | 等级 | 独立性 | 位置或可复用命令 | 日期 | valid_until | SHA-256 |
|---|---|---|---|---|---|---|---|
| EV-01 | 机器检查（Lean 证明） | E1 | I0 | `(cd examples/browser-agent-session/lean && lake build)`；35 条定理 | 2026-12-06 | 2027-06-30 | 33105976d28c87a1baa90ceb19c8c4d8d203ce6edc5762d4ec0a5e6d59b8cec3 |
| EV-02 | 模型源文件 | E1 | I0 | `lean/Contract.lean`（模型与常量） | 2026-12-06 | 2027-06-30 | 980dbaf583ec436ec8f3faaf08888d77d995c8e1eee863388fef2344232dd6ff |
| EV-03 | 向量清单 | E1 | I0 | `vectors/browser-threats.yaml`（20 条） | 2026-12-06 | 2027-06-30 | 90bc84babc5a3f014e70473c30e63a194462bf43fbacee3fbc6b41e4771cd308 |
| EV-04 | 红队注入样本回放 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由 AI 应用团队完成（40 条样本） | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-05 | OOB 独立性实测 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由身份与访问团队完成（50 次批准演练） | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-06 | 生产遥测 | E0 | I0 | 未演练、无工件；计划 2027-03-31 由可观测性团队完成五元组还原演练 | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-07 | 端点实现评审 | E0 | I0 | 未做、无工件；计划 2027-03-31 由 AI 应用团队完成 | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-08 | 报告与机检 | E1 | I0 | `python3 scripts/report_metrics.py --budget examples/browser-agent-session/decision.md examples/browser-agent-session/proof-certificate.md` | 2026-12-06 | 2027-03-31 | —（命令可复跑） |

证据等级上限 E1 的原因：本轮没有真实浏览器回放、没有运行时遥测、没有第三方审计；40 条注入样本与 OOB 独立性均无工件，按 E0 登记，不虚标 E2。

## 12 残余风险

| ID | 风险 | 影响 | 当前缓解 | Owner | 复审日期 | 触发条件 |
|---|---|---|---|---|---|---|
| R-01 | OOB 服务或签名密钥被攻破（高） | 伪造批准可驱动高风险动作 | 密钥轮换、服务侧审计、A3 审计 | 身份与访问团队 | 2027-06-30 | 任何密钥/服务异常事件 |
| R-02 | 页面注入经跨域多步组合绕过（高） | 高风险动作被拆步执行 | 主框架 origin 强制、任务预算告警（未执行） | Web 平台团队 | 2027-04-30 | 红队复现跨域/多步路径 |
| R-03 | OOB 批准被跨动作重放（高） | 用旧批准执行新动作 | 审批服务 nonce 与动作摘要（未实现） | 身份与访问团队 | 2027-04-30 | 回放失败注入失败或发现替换样例 |
| R-04 | 端点侧窃取（cookie/凭据/扩展） | 会话被复用或凭据泄露 | profile 加密、DLP、凭据代理、扩展白名单；限损=单起 ≤50 万/年累计 ≤150 万；发现=出站 DLP+遥测；归因=会话/设备/进程五元组；救济=采购合同赔付与申诉 | 终端平台团队 | 2027-05-31 | 终端事件或扩展异常 |
| R-05 | 视觉误判与版本漂移 | 动作打到错误控件或站点绑定失效 | 状态哈希、版本钉死、回归用例 | 浏览器安全团队 | 2027-05-31 | 版本升级或误点事件 |
| R-06 | 侧信道与读返回内容不建模 | 信息泄露 | 限流、审计、DLP | 安全运营 | 2027-06-30 | 发现侧信道证据 |
| R-07 | 持久化动作长期驻留（高） | 长期自动发起高风险动作 | 禁止自动执行、计划任务白名单（未实现） | AI 应用团队 | 2027-05-31 | 发现心跳/定时任务绕过 |

## 13 结论

| 维度 | 取值 | 一句理由（不是复述取值） |
|---|---|---|
| claim_status | conditional | 模型内 I1/I2/I3 已机器检查，但 8 条关键假设 E0、覆盖未测量，结论不能升为 proved |
| decision | go-with-controls | 试点两站点 + 带外审批 + actor 绑定 + 失败关闭；条件不满足降 pilot，再降 no-go |
| deficit | 23 项 | 11 条模型外向量、8 条关键假设、4 类 E0 证据缺口；owner/due/closing_evidence 见 §9、§13.1 与 meta.json |
| decision_grade（建议档位） | A | 缺实测覆盖（S4）、关键假设 E2（S5）、独立评审（S6），不能更高 |

信任根：带外审批（签名密钥 + 设备独立）与 actor 绑定的授权表；这两者任一失效，I1/I3 结论失效，处置见 §12 R-01/R-02、R-03。

制度信任根（F3/F4 主导）：规则可执行=限额与退出条件写进采购/SaaS 合同附件与 runbook；证据可采信=审批签名、遥测与工单可导出复核；
处置可落地=停用站点、撤销 Agent 授权与凭据吊销有执行人；损失可承担=单起 ≤50 万、年累计 ≤150 万，赔付与申诉走采购合同。
七环断点：预防/准入 partial（带外审批与 actor 绑定模型内已证、接线 E0）、限损 partial（限额在合同、系统未强制）、
发现 missing（DLP/遥测未演练）、归因 partial（五元组还原未演练）、处置 partial（退出条件已写、未演练）、
救济 partial（合同附件待签）、改进 covered（§14 复审与 §13.1 due）；missing/partial 环进 deficit，不写「挡住 / 不会发生」。

### 13.1 A→S 升级验收清单

| 项 | 状态 | 证据指针与复跑命令 | Owner | due | closing evidence |
|---|---|---|---|---|---|
| S1 真值声明与证据一致 | 满足 | §0、§13 与 meta.json 一致；未高估 | security-architecture | — | 本证书 |
| S2 关键 PO 全 proved + witness/区分力 | 满足 | §8.1、§8.5；`(cd lean && lake build)` | security-architecture | — | EV-01 |
| S3 公理干净 | 满足 | §8.2 审计输出；`gen_axiom_audit.py --check --dir lean` | security-architecture | — | EV-01 |
| S4 覆盖实测 100% | 未满足 | 9/20、measured=false；`coverage.py --check --case` | AI 应用团队 | 2027-03-31 | 40 条注入样本回放报告 |
| S5 关键假设 ≥E2 且至少一条 I≥I2 | 未满足 | A1–A7、A11 E0；§7 | 身份与访问团队 | 2027-03-31 | OOB 独立性与端点评审报告 |
| S6 独立评审 | 未满足 | I0 单作者自检；review.md | 企业安全委员会 | 2027-03-31 | 非作者评审记录与 COI 披露 |
| S7 P1–P7 字段完整 | 满足 | §2 八列齐全 | 企业安全委员会 | — | 本证书 §2 |
| S8 实现级验证 | 不适用（A 档不要求 refinement；登记 A1/A2/A11） | §7、§11 | AI 应用团队 | 2027-03-31 | 实现评审报告 |
| S9 go 与净收益 | 不适用（本案例为 go-with-controls，S 档门槛） | §13.2 | 企业安全委员会 | 2027-06-30 | 委员会批文 |

一句话验收结论：当前 A 级；距 S 未满足 3 项（覆盖实测、关键假设现实证据、独立评审），均由 §13.1 表给出 owner 与 due。

### 13.2 净收益与目标达成

| 原始威胁路径 | 现状（O0）结果 | 本方案结果 | 净收益判定（正/零/负） |
|---|---|---|---|
| 注入内容伪造页面确认 → 高风险支付 | 放行（legacy_gap） | 拒绝（需独立带外批准） | 正：同一动作从 allow 变 deny |
| 跨账号复用 profile → 越权导出 | 放行 | 拒绝（grant_actor_bound） | 正：账号维度被绑定 |
| OOB 超时/错误被当批准 | 放行 | 拒绝（fail_closed） | 正：失败关闭 |
| 同设备伪造带外批准 | 放行 | 拒绝（same_device_oob_denied） | 正：设备独立性可验证 |
| 多步组合/TOCTOU | 不适用（未建模） | 不挡（补偿控制） | 零：仅告警，未证挡 |

| 目标 | 判定 | 说明（禁止用等级字母表示目标状态） |
|---|---|---|
| G1 高风险动作必须带外确认 | 达成（模型内） | high_requires_oob、oob_disabled_denies_high |
| G2 动作不越权 | 达成（模型内） | domain_subset、grant_actor_bound |
| G3 会话不可转交 | 达成（模型内） | session_binding、cross_user_denied |
| G4 失败关闭 | 达成（模型内） | fail_closed 与三个具名拒绝定理 |
| G5 页面注入不可驱动授权 | 未达成（模型不建模页面输入） | V02 由 mutant witness 说明现状缺口，非目标证明 |

| 未达成/未解项 | 三分法判定 | 若是结构性不可行：论证位置、独立评审 |
|---|---|---|
| 同机进程窃取 cookie | 本方案不覆盖 | 由终端 DLP/profile 加密承接，R-04 |
| iframe/跨域与多步组合 | 本方案不覆盖 | 补偿控制，R-02；试点前失败注入 |
| 读返回内容/侧信道 | 结构性不可行（不在模型范围） | §6.2；由限流与审计承接，R-06 |

## 14 复审条件

| 触发 | 判据 | Owner | 动作 |
|---|---|---|---|
| 模型或证明变化 | Contract/Proof 任一提交变更（SHA-256 变化） | security-architecture | 重跑公理审计与 35 条 PO |
| P1–P7 关键前提失效 | 任一项验证失败或到期 | 企业安全委员会 | 重开 G2、降级或转 no-go |
| 证据过期 | EV-04–EV-07 到 2027-03-31 仍未关闭 | AI 应用团队 | 降级为 unknown，重新签发证书 |
| 新反例或事件 | 红队复现伪造确认放行、OOB 覆盖率 7 天不足 99%、静默拒绝超 5 次/小时 | 企业安全委员会 | claim_status 改 refuted，停用 Agent |
| 证书到期 | 2027-06-30 试点结束 | 企业安全委员会 | 重新评估决策档位与覆盖 |

复审记录写入 review.md；触发即按本节动作执行，不允许用「模型边界」延期。
