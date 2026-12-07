# WorkBuddy 普通版/企业版 Agent 安全设计 · 证明证书

**结论卡**

| 字段 | 值 |
|---|---|
| claim_status | conditional |
| decision | go-with-controls |
| decision_grade | A |
| 结论 | 企业版在「受管设备 + 出口网关 + 审计管道」条件下可作为运行基座；普通版只适用个人/低敏感 |
| 证据范围 | 模型内 15 条证明义务全部编译通过（公理仅 propext）；部署层验证未做 |

## 1 主张

在 `lean/Contract.lean` 的判定模型内：

1. 普通版默认配置下，内核沙箱拒绝宿主写；但 FullAccess 会把规则 deny 退化为 allow，网络未强制时外发直接放行，未安装运行时检测时被标记动作照常执行，本地审计可被清空。
2. 企业版托管策略覆盖本地编辑；云端运行时检测按矩阵拒绝（deny/requireApproval）、无 token 即拒；但检测不可用且 failureMode=open 时放行，中央审计只在投递成功时存在。
3. 因此两版都**不构成对受控终端的硬边界**；企业版的增量是"策略锁 + 场景检测 + 中央归因"，其成立依赖客户端完整性与云服务可用性。

主张仅覆盖模型化字段；真实系统中的 SBPL 语义、检测模型效果、审批人判断、时序竞争不在主张内。

## 2 前置条件

| 前置条件 | 谁保证 | 不满足的后果 |
|---|---|---|
| macOS SBPL 由内核强制执行，profile 由应用正确合成 | 平台/OS | 沙箱门失效，等同无沙箱 |
| 企业托管配置经可信通道下发，客户端按托管值覆盖本地 | 产品/租户管理 | 策略锁失效（对应反例：环境变量改写） |
| 运行时检测端点可达且租户已登录（持 accessToken） | 云服务/IdP | 检测 fail-open 或立即拒绝 |
| 受管设备禁止用户改写 CLI 环境变量、替换 app 包 | 端点管理（MDM） | 托管字段被剥离，企业版退化为普通版 |
| 中央审计管道容量足够且端点可达 | 安全运营 | 服务端无记录，归因缺口 |
| 出口由网关强制代理（非仅客户端建议） | 网络平台 | strict=false 时进程可直连外发 |

## 3 设计方案图

```mermaid
flowchart TB
  U["用户/注入内容"] --> A["Agent 编排"]
  A --> P["策略层：托管配置 / 本地规则"]
  P --> K["内核沙箱 SBPL：宿主写拒绝"]
  P --> G["审批门：默认拒绝"]
  P --> N["网络：strict 时 deny + 代理"]
  A --> R["运行时检测：prompt / toolCall / toolResult"]
  R --> C["云端 AgentDR 判定"]
  C -->|"deny"| X["阻断并写审计"]
  C -->|"不可用"| FO["fail-open 放行"]
  A --> L["本地审计：哈希链，可清空"]
  X --> O["中央审计 OTLP"]
  FO --> GW["出口网关 / EDR 补偿"]
```

## 4 目标映射

| 目标 | 控制 | 模型位置 | 状态 |
|---|---|---|---|
| 防宿主文件被误改/被删 | 内核沙箱 + 规则 deny + 审批 | `kernelAllows` / `ruleAllows` | 模型内成立；SBPL 语义未建模 |
| 防凭据被读 | 规则 deny + 审批 + 运行时检测 | `ruleDenied` / `runtimeAllows` | 普通版 FullAccess 下失效（定理） |
| 防数据外发 | 网络强制 + 检测 + 网关 | `netAllows` / `runtimeAllows` | 仅 strict/网关下成立 |
| 企业可控 | 托管策略覆盖本地 | `effectivePolicy` | 模型内成立；依赖配置通道 |
| 可归因 | 中央审计 | `centralLog` | best-effort（定理） |
| 不误伤 | 非空虚性 | `benign_executes_nonvacuous` | 模型内成立 |

## 5 现行条件

- 本机 WorkBuddy 5.12.3，个人租户：`settings.json` 无企业托管字段，网络规则 0 条，文件规则 124 条；沙箱由 auto 模式默认开启。
- 企业能力以代码路径为准：`clientSecurity` 由服务端下发，桌面端 `assertNotManaged` 拒绝本地写；CLI 侧 `RuntimeSecurityHookLoader` 仅在托管配置合法时加载。
- 未取得企业租户实测环境；所有企业侧结论为"代码 + 模型"，不是"部署实测"。

## 6 模型与边界

模型在 `lean/Contract.lean`（namespace `WBGuard`）：

- `Act` 九类动作；`Policy` 十四个布尔字段；`allowed` 为五道判定的合取；`execute` 为过滤后的执行迹。
- 审计抽象为 `centralLog`（需开启且投递成功）与 `localLog`（本机可改写则清空）。
- 策略生效抽象为 `effectivePolicy`（托管覆盖）与 `envEffective`（环境变量被控制时剥离托管字段）。

**不建模**：SBPL 规则语言语义与内核漏洞；云端检测算法与阈值；审批人的判断质量；TOCTOU 与并发；工具参数编码差异；网络中间人；SSO 断言。上述由 §12 残余风险与 `threat-model.md` §7 未覆盖声明承担。

## 7 假设账本

| ID | 假设 | 证据等级 | 失效后果 | Owner |
|---|---|---|---|---|
| A-01 | SBPL 由内核强制执行且 profile 无遗漏 | E2（0007 实测） | 沙箱门失效 | platform |
| A-02 | 托管配置通道可信、客户端不被本地改写 | E1（代码） | 策略锁失效 | product |
| A-03 | 运行时检测端点可用且 token 有效 | E1（代码） | fail-open 窗口 | cloud |
| A-04 | 受管设备用户不具管理员能力 | E2（MDM 基线，待部署确认） | 企业版退化 | endpoint |
| A-05 | 中央审计管道可达且有容量 | E1（代码参数） | 归因缺口 | secops |
| A-06 | 检测模型对注入/凭据外发有效 | E0（无样本） | 检测形同虚设 | security-architecture |

E0 的 A-06 已登记为 deficit，使主张保持 conditional。

## 8 证明义务

| PO | 义务 | 定理 | 结果 |
|---|---|---|---|
| PO-01 | 沙箱开启时宿主写被拒 | `std_sandbox_blocks_host_write` | 通过 |
| PO-02 | FullAccess 把规则 deny 退化为 allow | `std_full_access_relaxes_rules` | 通过 |
| PO-03 | 网络未强制时外发放行 | `std_network_open_allows_egress` | 通过 |
| PO-04 | 无运行时检测时被标记动作放行 | `std_no_runtime_inspection` | 通过 |
| PO-05 | 无中央审计时无服务端记录 | `std_no_central_audit` | 通过 |
| PO-06 | 本地审计可被清空 | `std_local_audit_forgeable` | 通过 |
| PO-07 | 托管策略覆盖本地编辑 | `ent_managed_policy_wins` | 通过 |
| PO-08 | 矩阵判 deny 时拒绝 | `ent_runtime_denies_flagged` | 通过 |
| PO-09 | 检测不可用且 open 时放行 | `ent_runtime_fail_open` | 通过 |
| PO-10 | 无 token 时工具调用被拒 | `ent_runtime_unauthenticated_closed` | 通过 |
| PO-11 | 投递失败则无中央记录 | `ent_central_audit_requires_delivery` | 通过 |
| PO-12 | 环境变量被控时检测被剥离 | `env_tamper_disables_runtime` | 通过（反例） |
| PO-13 | 网络强制 + 未批准时外发不执行 | `egress_blocked_by_network_enforcement` | 通过 |
| PO-14 | 良性动作可执行（非空虚） | `benign_executes_nonvacuous` | 通过 |
| PO-15 | 被允许动作出现在执行迹 | `benign_in_execute` | 通过 |

公理审计：`lake build` 对 15 条定理执行 `#print axioms`，仅依赖 `propext`，无 `sorry`/`axiom`/`unsafe`。

## 9 覆盖性论证

覆盖分母 19 条向量（threat-model §4），建模 13 条，未覆盖 6 条：敏感数据五通道检测、AutoGrant 窗口、SSO/租户边界、注入语义本身、数据安全网关/传输加密、文件备份恢复。未覆盖项不进入"已证明"范围，由补偿控制（EDR、网关、审计对账、MDM 基线）承担，并在 decision.md §4 逐条列出检测指标。

建模的 13 条对应 PO-01..PO-13；PO-14/15 是非空虚与举证义务，不计入覆盖分母。

## 10 反例尝试

1. **环境变量改写**（PO-12）：攻击者设置 `ACC_PRODUCT_CONFIG_*` 指向空配置，`envEffective` 剥离 managed/runtime/central 三字段，检测与审计同时失效。结论：企业版不能假设 CLI 环境可信；补偿是 MDM 基线。
2. **断网**（PO-09）：检测端点不可达 → `openResult` → allow；沙箱与审批仍在，但凭据读取（非宿主写）不受沙箱约束，实际只剩审批门。结论：fail-open 窗口必须有网关/EDR 兜底。
3. **FullAccess**（PO-02）：自动批准 + 规则 deny 退化，凭据读取可执行。结论：企业策略应禁止该模式，普通版用户自担。
4. **本地清审计**（PO-06）：清空接口不受托管限制，未上报记录丢失。结论：本地审计只作线索。
5. **直连外发**（PO-03）：strict=false 时无 inet deny，进程忽略代理直连。结论：出口必须网关强制。

未找到能推翻 PO-07/PO-08/PO-10 的反例（在模型字段语义内）；其现实失效点已归入假设 A-02/A-03。

## 11 证据

| 证据 | 类型 | 位置 | 强度 |
|---|---|---|---|
| Lean 模型与证明 | 机器检查 | `lean/Contract.lean`、`lean/Proof.lean` | E2（可复现编译） |
| 沙箱执行链 | 逆向实测 | `/tmp/wb/findings/sandbox-core.md` | E2 |
| 运行时钩子与配置校验 | 代码逆向 | `dist/codebuddy-lite-wb.mjs` 字节 4225669 / 11317332 | E1 |
| 托管策略锁 | 代码逆向 | `main/server.js` `assertNotManaged` | E1 |
| 中央审计参数 | 代码逆向 | OTLP reporter（batch 50 / 队列 500 / 重试 3） | E1 |
| 企业租户实测 | 未做 | — | E0 |

## 12 残余风险

| 风险 | 严重度 | 缓解 | 接受人 |
|---|---|---|---|
| 检测 fail-open（断网/4xx/degraded） | 高 | 出口网关强制、EDR、断路器告警 | 企业安全委员会 |
| 客户端完整性（环境变量/替换包） | 高 | MDM 基线、代码签名校验、进程基线 | endpoint-platform |
| 审计丢失（队列溢出/非重试 4xx） | 中 | 端到端对账、容量告警、break-glass | secops |
| 检测模型漏报（A-06 无样本） | 高 | 红队回放、规则调优、纵深控制 | security-architecture |
| SBPL 语义遗漏 | 中 | 0007 已枚举执行链；补丁后复测 | platform |
| SSO/租户边界未建模 | 中 | 由 IdP 与租户隔离承担 | identity |
| F3 审批人判断质量 | 中 | 抽检 + 申诉/撤销通道 | security-architecture |
| F4 TOCTOU（检测后、执行前） | 中 | 短窗口 + 执行后对账 | endpoint-platform |

## 13 结论

### 13.1 主张状态

`conditional`：模型内 15 条义务成立；条件为托管配置通道可信、检测服务可用、受管设备不可被用户改写、出口网关强制。任一条件失效，结论降为普通版强度。

### 13.2 决策

`go-with-controls`：企业版在受管设备 + 出口网关 + 审计管道 + VM/EDR 补偿下可用于企业租户；普通版仅用于个人/低敏感。无部署实测，故不给 S；证据到 A（模型内成立，未在部署中验证）。

### 13.3 治理型保证（F2–F4 损失控制链）

本案例由 F2（授权内滥用）/F3（欺骗性授权）/F4（非预期）主导，模型内只证「有界、可归因、可限损」，不证「挡住/不会发生」。七环断点：

| 环 | 状态 | 断点/证据缺口 | Owner·时限 |
|---|---|---|---|
| 预防/准入 | covered | 内核沙箱、托管策略、审批 | platform |
| 限损 | partial | 出口网关/网络强制、VM 执行点；客户端本地代理只是建议性的 | network-platform |
| 发现 | partial | 云端检测 + 审计对账；fail-open 窗口（PO-09）与审计投递丢失（PO-11）有缺口 | cloud / secops |
| 归因 | partial | 中央审计 best-effort；本地链可伪造、队列溢出/非重试 4xx 丢记录 | secops |
| 处置 | partial | 网关阻断、EDR 隔离、break-glass；依赖检测可达与审批可用 | secops |
| 救济 | missing | 无赔付，损失按事故流程处置并另行约定 | 企业安全委员会 |
| 改进 | partial | 红队回放、季度补丁复测、复审 2027-03-31；无演练/案件数据 | security-architecture |

**接受人**：企业安全委员会（F2–F4 残余风险与无赔付救济）；**复审**：2027-03-31。

## 14 复审条件

- 任一假设失效（尤其 A-02/A-04/A-06）或出现新的环境变量/打包篡改路径。
- 云端检测策略矩阵、超时（500–10000ms）、failureMode 变更。
- 沙箱实现变更（SBPL profile 合成、网络 strict 默认值）。
- 审计管道参数（batch/queue/retry）或 OTLP 端点变更。
- 定期复审：2027-03-31；证书有效期至 2027-06-30。
