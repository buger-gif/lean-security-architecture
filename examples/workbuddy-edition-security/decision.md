# WorkBuddy 普通版与企业版 Agent 安全设计 · 决策一页

> **决策**：企业版作为受管设备上的 Agent 运行基座「有条件采用」；普通版只用于个人/低敏感场景 · **请批**：试点租户 + 出口网关 + 审计管道 · **决策人**：企业安全委员会 · **复审**：2027-03-31
> **一句话**：保护凭据、宿主文件与外发数据；不做则无法归因、用户可本地关闭保护。
> **信任根**：企业版押在托管配置+云端判定+中央审计；普通版押在内核沙箱+本地规则。前者失效退回普通版，后者失效即全开。
> **最大风险点**：客户端完整性：改 CLI 环境变量即可剥离托管配置，策略锁与检测同时失效。
> **挡不住怎么办**：缓解靠出口网关强制代理、EDR、VM 执行点、审计对账与演练；本地审计只作线索；被滥用/被骗/误操作按限损·归因兜底（委员会）。
> **什么会推翻**：受管设备无法禁止改写环境变量；或检测长期 fail-open 且无网关兜底；或审计丢失率超线。
> **结论状态**：有证据 · **有效至** 2027-06-30 · **未覆盖** 6/19
> **机器行**：claim_status = conditional · decision = go-with-controls

## 先看这一页（人话版）

### 产品要做什么（需求来源）

评审 WorkBuddy 两版能否作企业 Agent runtime 基座：普通版仅本地 config、内核 sandbox、本地规则/audit；企业版增 server managed 配置、cloud runtime 检测、central audit。定：企业版受管设备有条件上？普通版留企业生产？各缺何补偿？来源：`decision-brief.md` §0–§1；`adr.md`；`decision.md` §1。

### 为什么需要安全方案（一句话威胁）

web/文档/工具结果里的 prompt 注入可诱导 Agent 读取 workspace 凭据（SSH/云/仓库 key/token）或宿主文件外发；凭据外泄可横向移动至生产/代码库；FullAccess 自动批准、规则门失效，未强制 network 可直连绕过，local audit 可清空，企业难挡、难归因。

### 必须满足的硬约束/红线（不过即淘汰）

| 编号 | 硬约束/红线 | 来源 |
| --- | --- | --- |
| （HC1） | 终端 user 非可信 admin；受管 device 须 MDM baseline | `decision-brief.md` §2 约束（1） |
| （HC2） | 出口不能只靠 client proxy，须 gateway 强制 | `decision-brief.md` §2 约束（2） |
| （HC3） | audit 须 e2e 对账，本地非唯一证据 | `decision-brief.md` §2 约束（3） |
| （HC4） | 高风险岗位须 VM/cloud PC，禁直接 host 运行 | `decision-brief.md` §2 约束（4） |
| （HC5） | 不批：受管 device 禁不了改 CLI env/app 包；gateway 不能强制 proxy；租户未开 central audit/丢失率不可测 | `decision.md` §5 不批条件 |

### 方案成立的前提条件（缺了会怎样）

| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
| --- | --- | --- | --- |
| （A-02） | 企业版托管通道可信，client 托管值不被本地改写 | → 托管锁/检测增量失效，企业版退回普通版强度 | 待验证（E1 code级，未实机验证） |
| （A-04） | 受管 user 无 admin，MDM baseline 保证不可改 CLI env/换 app 包 | env 篡改 → managed 字段剥离、策略锁/检测同失效，强度回普通版 | 待验证（E2，基线待确认、未部署） |
| （A-06） | runtime 检测对 prompt 注入/凭据外发真实有效 | 检测无效/漏放 → 只余 gateway/审批 fallback，无独立样本、不能报阻断率 | 假设（E0，AC-06，n=5/k=0，无独立样本） |
| （A-03、A-05） | 检测 endpoint/central audit 可达，租户 token 有效、audit 容量足 | 检测 fail-open 致动作照常执行、audit 丢失 → 只余 gateway/对账 fallback、归因缺口 | 待验证（E1，丢失率未测） |

### 各选项一句人话版

| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
| --- | --- | --- | --- | --- |
| 普通默认（O0） | 仅普通版默认：macOS sandbox、本地 file/command 规则、approval 门、本地 hash audit；无 server 托管/云检测/central audit | sandbox 开挡误操作级宿主写删；零新增组件/云依赖，data 面最小 | 无 visibility/归因；可关 sandbox/切 FullAccess 致规则门退化；未强制 network 可直连外发，local audit 可清空 | 不推荐：仅个人/低敏，非企业生产 |
| 最小改动（O1） | 普通版/Agent 本地决策保留，外挂强制 gateway proxy＋EDR endpoint check；不启 managed 配置/cloud runtime 检测 | 出口可见、可阻已知 malicious 域名；EDR 发现 process/凭据访问；交付快，gateway 约3人周、Agent 行为不变 | 无场景检测、挡不住已授权注入；Agent 本地可改写、无中央 log；audit 自建，归因靠 EDR 拼图 | 淘汰：企业缺策略锁/归因；仅合只求出口可见团队 |
| 目标形态（O2） | 企业版 managed 配置锁 sandbox/规则/敏感检测；runtime 检测覆盖 prompt/toolCall/toolResult；central audit export；叠 MDM baseline、强制 gateway、EDR、高危岗 VM/cloud PC | managed policy 覆盖本地 edit；命中可 reject/审批、未登录 fail-closed；central audit 归因，多策略锁/场景检测/归因 | detection/audit endpoint 故障致 fail-open；tool params/file content 上 cloud 需合规 review；audit best-effort 可能丢失；client 完整单点，改 env 致 managed/detection 同失效；pilot 约6人周，detection 有效性无样本 | ✅ 推荐：有条件采用——仅作 managed device 企业 Agent runtime 基座（go-with-controls）；须 MDM baseline、强制 gateway、audit 对账、VM/EDR 补偿；pilot 一租户 |

### 推荐结论与结论强度边界

推荐（O2，managed 配置＋runtime detection＋audit＋补偿）：企业版作 managed-device Agent runtime 基座，有条件采用。较普通默认（O0），多策略锁/runtime detection/central 归因，收回本地关闭权；较普通版＋gateway/EDR（O1），多 Agent 内 pre-block 与追责依据，不只 egress 可见。但押 client integrity、managed 通道可信、detection/audit 可用；普通版限个人/低敏，非企业生产。结论强度边界：`conditional / go-with-controls`，A 档证据、非 S、仅 model-level、未实机验证；仅建模 13/19 threat vectors、6/19 未覆盖，`measured=false`，不能宣称阻断率/全覆盖；关键前提：受管用户无 admin、MDM baseline 可行、托管通道可信、detection 对 prompt 注入/凭据外发有效、endpoint 可达；任一失效（如 env 篡改使 lock/detection 同失效、断网 fail-open）即降普通版强度或回退 gateway 阻断；detection 无独立样本（n=5、k=0）、audit 丢失率未测、tool params/file content 上 cloud；本页属机制级结论，非渗透测试/代码审计/上线验收。

## 1 解决谁的问题

- **谁被保护**：企业租户的凭据（SSH/云 key/仓库 token）、宿主文件、代码与外发数据。
- **不解决会怎样**：Agent 被网页或工具结果注入后读凭据、外发源码，企业既无阻断也无归因；普通版连"谁执行了什么"都无法还原。
- **两版差异**：普通版有内核沙箱，但无托管锁、无场景检测、无中央审计；企业版三样都有，但检测 fail-open、审计 best-effort、仍押客户端完整性。

## 2 选项（不做 / 最小改动 / 目标形态）

| 选项 | 安全上得到 | 为此牺牲 | 成本 | 交付 | 可逆 | 不做会怎样 |
|---|---|---|---|---|---|---|
| 仅普通版默认 | 内核沙箱挡宿主写 | 无归因、用户可关沙箱 | 0 | 即时 | 高 | 注入型外发不可见 |
| 普通版+网关/EDR | 出口可见、端点告警 | Agent 内决策仍可改；无场景检测 | 网关 3 人周 | 3-4 周 | 中 | 看得见但挡不住已授权动作 |
| 企业版托管+检测+审计+补偿 | 策略锁+三场景检测+中央归因+网关兜底 | 依赖云服务与受管设备；断网 fail-open | 试点 6 人周 | 6-8 周 | 中 | 高风险租户不建议上线 |

**推荐理由**：比"仅普通版"多托管锁与中央审计，换企业可归因；比"网关/EDR"多场景检测，换注入链路前置阻断。

```mermaid
flowchart LR
  A["普通版"] --> B["网关/EDR"]
  B --> C["企业版托管"]
  C --> D["VM 执行点"]
```

## 3 凭什么：三道门

结论：**门 1、门 2、门 3 同时成立才得到"有条件采用"**；任一环只有代码证据、无部署证据，条件见 §5。

| 门 | 机制 | 若不成立 | 最便宜绕过（成本·半衰期） | 状态 | 锚点 |
|---|---|---|---|---|---|
| 门 1 策略锁 | 服务端托管配置覆盖本地安全中心写入 | 用户本地关沙箱，企业策略失效 | 改 CLI 环境变量剥离托管字段；0.5 人日；随补丁 1-2 月 | 模型内定理+代码，未部署验证 | `A-G1` |
| 门 2 检测与审批 | 三场景检测按矩阵阻断（deny/审批）；未登录即拒；审批默认拒绝 | 注入的凭据读取/外发直接执行 | 断网使检测 fail-open；0.1 人日；持续存在 | 模型内定理+代码，阻断率未测 | `A-G2` |
| 门 3 归因 | 中央审计 OTLP 投递；仅企业租户 | 事件无法归因，本地链可清 | 阻断审计端点/队列溢出；1 人日；管道版本周期 | 模型内定理+代码参数，丢失率未测 | `A-G3` |

> 网络 strict=false 时本地代理只是建议，进程可忽略代理直连；出口必须由网关强制，不能只靠客户端。

## 4 旁路面（分母 19 条向量，已建模 13，未覆盖 6）

| 旁路 | 为什么能绕 | 状态 | 若未覆盖 | 检测指标 | 处置 |
|---|---|---|---|---|---|
| 环境变量改写 | CLI 信任 `ACC_PRODUCT_CONFIG_*` | 反例·已建模 | 托管锁与检测同时失效 | 端点进程环境变量基线偏离 | MDM 基线，2027-01-31 |
| 检测断网 | failureMode 只接受 open | 反例·已建模 | 窗口内只剩沙箱/审批 | `degraded` 与 breaker 比例 >1% 持续 10m | 网关兜底，2027-02-28 |
| 本地清审计 | 清空接口不受托管限制 | 代码路径 | 未上报记录丢失 | 清空事件与上报量对账 | 对账，2027-02-28 |
| FullAccess | 自动批准并退化规则 deny | 推演·代码 | 规则门失效 | 模式分布，FullAccess >5% 告警 | 策略禁止 |
| 直连外发 | strict=false 无 inet 规则 | 推演·代码 | 数据绕过代理 | 网关侧域名/SNI 覆盖 | 网关强制 |
| 敏感检测 fail-open | 检测失败按未命中处理 | 未建模 | DLP 误判为安全 | 失败率与人工复核抽样 | 复核抽检，季度 |

完整枚举见 `threat-model.md` §4；未覆盖 6 条不得写"已解决"。

## 5 条件与退出

**不批条件**：受管设备无法禁止改 CLI 环境变量或替换 app 包；出口网关不能强制代理；租户未开通中央审计或丢失率不可测。

**退出卡**：检测不可用比例 >1% 持续 1 小时，或审计对账缺口 >5%，或出现环境变量篡改告警 → 关检测、回退策略、切网关阻断模式，30 分钟完成；残留为服务端已上报审计。

**签字**：企业安全委员会（owner），非作者评审见 `review.md`；形式=书面接受 + 季度复审。

## 6 挑战日志

| 挑战 | 回应 | 证据 |
|---|---|---|
| 有沙箱就够 | 沙箱只挡宿主写；FullAccess 与网络未强制时凭据读取/外发不受限 | `std_full_access_relaxes_rules`、`std_network_open_allows_egress` |
| 企业版检测能兜住 | 检测 fail-open 且押客户端完整性；断网窗口全放行 | `ent_runtime_fail_open`、`env_tamper_disables_runtime` |
| 中央审计能追责 | 审计 best-effort，个人版无上报，本地链可清 | `ent_central_audit_requires_delivery`、`std_local_audit_forgeable` |
| 两版差不多 | 差在托管锁、场景检测、中央归因，且都以受管设备为前提 | 证书 §8 |

## 附录 A 锚点

- `A-G1`：`main/server.js` `getManagedSecurityPolicy`/`assertNotManaged`；`resolveSandboxSessionSettings`；定理 `ent_managed_policy_wins`。
- `A-G2`：`dist/codebuddy-lite-wb.mjs` 字节 4225669（Loader）、11317332（配置校验）；定理 `ent_runtime_denies_flagged`、`ent_runtime_fail_open`、`ent_runtime_unauthenticated_closed`。
- `A-G3`：OTLP `/v2/security-log-report/v1/logs`（batch 50、队列 500、重试 3）；`clearAuditLog` 调 `pruneRetention(0,0)`；定理 `ent_central_audit_requires_delivery`。
