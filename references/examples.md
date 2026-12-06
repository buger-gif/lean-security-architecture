# 示例 A–K

结论先行：示例用于教你**怎么问问题、怎么读结论、模型边界在哪**，不是安全背书。

使用前必读：

- **可复跑**：示例 A 的模型与示例 B 的覆盖数字可在仓库复跑（`lake build`、`scripts/coverage.py`）；示例 E/F 与新增 G–K 五个示例同样可复跑（各自 `lean/` 的 `lake build`、`./scripts/check.sh --case` 与 `coverage.py --check --case`）；定理名均来自对应 `lean/Proof.lean` 或 `assets/lean/`，不是示意。
- **仅示意**：示例 C 是建模练习（仓库暂无对应 Lean 资产）；示例 D 是轻量模式模板（无 Lean、无覆盖）。
- **不得用于证明真实系统安全**：示例的结论只在示例模型与假设内成立；不得把示例结论搬到真实系统。
- 示例不含内部代号、组织名、真实配置或个人日期；覆盖数字只用仓库可复算的清单与版本。

| 示例 | 可复跑 | 是否用 Lean | 结论上限 |
|---|---|---|---|
| A 多租户隔离 | 是 | 是 | A（理论最高档；未实机验证） |
| B K8s 准入覆盖 | 是 | 是 | A（理论最高档；覆盖 6/18 封顶） |
| C 设备绑定建模练习 | 否（仅示意） | 未建模 | unknown |
| D 轻量工具选型 | 否（模板） | 否 | B（有可复用定理/证据可 A） |
| E WorkBuddy 双版本 | 是 | 是 | A（理论最高档；覆盖 13/19） |
| F QwenWork 三版本 | 是 | 是 | A（理论最高档；覆盖 14/18） |
| G MCP 委托授权 | 是 | 是 | B（pilot；覆盖 4/10 封顶） |
| H 浏览器 Agent 会话 | 是 | 是 | A（理论最高档；覆盖 9/20） |
| I 非人身份 OIDC | 是 | 是 | A（理论最高档；覆盖 4/11） |
| J 编码 Agent 合并/部署 | 是 | 是 | B（pilot；覆盖 13/18） |
| K Agent 记忆边界 | 是 | 是 | A（理论最高档；覆盖 2/10） |

建议阅读顺序：先看 [示例 B](#示例-bk8s-准入与容器逃逸覆盖) 的"问题问对了没有"，再看 [示例 A](#示例-a多租户对象存储前缀隔离可复跑) 的模型与定理，最后看 C/D 的边界写法；E/F 是当前决策页格式的对照样例；G–K 是委托/会话/身份/合并/记忆五个新场景的对照。

## 示例 A：多租户对象存储前缀隔离（可复跑）

**问题**：多租户对象存储用"租户前缀"做隔离。问题不是"存储安全吗"，而是：在"所有操作都经过授权层"的模型内，跨租户写/读是否不可达？哪些部分没被建模？

**模型**：[examples/tenant-isolation/](../examples/tenant-isolation/)，复用 [assets/lean/Contract.lean](../assets/lean/Contract.lean)（v1.1）的授权层与状态机；证明入口 `examples/tenant-isolation/lean/Proof.lean`。

| PO | 要证什么 | 定理（真实存在） | 读法 |
|---|---|---|---|
| PO-1 | 每一步都经过授权 | `wellformed_step_authorized` | 它只是 `Step` 定义的投影（`h.2`），**不是**"真实系统完全中介"；完全中介是假设 `A-COMPLETE-MEDIATION` |
| PO-2 | 系统一步 = 原始迁移 ∧ 授权 | `step_iff_raw_authorized` | 说明"授权事件"与"状态迁移"是分开定义的，评审可据此检查是否同义反复 |
| PO-3 | 跨租户写不可达 | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 从初始状态出发的所有可达状态都满足租户隔离 |
| PO-4 | 跨租户读被限制 | `read_only_same_tenant`、`cross_tenant_read_impossible` | 读取也受 `SameTenant` 约束；但读的**返回内容/错误码/时序**不在模型内 |

**可逆性**：**Type1（不可逆 / 高切换成本）**——隔离跨信任边界、影响多租户数据与凭据，必须走完整五线并保留 Lean 证明，不能用轻量模式。

**结论**：`claim_status=conditional`，`decision=go-with-controls`，`deficit`：覆盖未测量（owner architecture）、三条关键假设证据欠账（owner platform-security）、solo 独立评审欠账（owner governance）；`decision_grade=A`（理论最高档，未实机验证；决策建议档位）。理由：模型内命题已证，但完全中介、前缀↔租户映射配置、对象存储服务端策略仍是模型外条件。

**关键条件（≤3）**：

1. `A-COMPLETE-MEDIATION`：所有外部操作都经过 PEP/授权层，证据 ≥E2（审计日志/配置核验）。
2. 前缀↔租户映射由受控配置下发且可审计（策略漂移属模型外）。
3. 存储后端读写语义未形式化，依赖后端自身隔离与访问日志。

**模型边界**：不覆盖读返回内容、错误码、存在性时序与大小、缓存/日志侧信道；不覆盖后端实现、供应链、运维误操作、策略下发链路。允许表述："在模型 M 与假设 A 下，跨租户写不可达已机器检查"；禁止表述："对象存储已证明安全"。

**历史说明**：早期 SKILL 示例引用过一条历史设计提案的定理名，该名称**未在资产中**、不可引用，已由上述模型与定理取代；本仓库不再保留该名称。

**复跑**：`cd assets/lean && lake build`；`cd examples/tenant-isolation/lean && lake build`（示例 case 的 `lean/Contract.lean` 与资产同步；case 定稿后用 `./scripts/check.sh --case examples/tenant-isolation` 跑 22 文件契约与 Lean 构建）。

## 示例 B：K8s 准入与容器逃逸覆盖

**问题问对了没有**：不是"K8s 安全吗"，而是：在 18 条逃逸向量清单里，strict 准入策略阻止了哪几条（modeled）、还剩几条没建模（unmodeled）、这些没建模的能否用别的手段兜住。

**模型**：`assets/lean/Scenarios/K8sAdmission.lean`。6 个准入层可判定的布尔字段（privileged、hostIPC、hostPID、hostNetwork、hostPathRoot、runAsRoot）；strict 策略要求 6 个全 false，lax 策略全放行。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `strict_no_escape` | strict 接纳的 Pod 不含任一 modeled 逃逸向量 | 不证明真实集群无逃逸；不覆盖运行时/供应链/内核 |
| `strict_not_enabled` | strict 接纳的 Pod 对应字段均为 false | 不证明策略引擎实现无误 |
| `strict_blocks_all_modeled_vectors` | 6 条 modeled 向量全部被 strict 阻止 | 不覆盖 12 条 unmodeled |
| `strict_witness` | strict 策略确实能接纳至少一个 Pod（非空虚） | — |
| `lax_admits_escape` | lax 策略确实放行可逃逸 Pod（区分 witness） | — |
| `policies_distinguishable` | strict 与 lax 不是同一谓词 | — |

**覆盖**：`6/18`。来源：[assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)（版本 0.1.0，SHA-256 由 [scripts/coverage.py](../scripts/coverage.py) 打印）。完整 case 见 [examples/k8s-admission/](../examples/k8s-admission/)（18 文件、纯文档）；复跑：`python3 scripts/coverage.py --case examples/k8s-admission`（打印 6/18 与清单哈希）、`python3 scripts/coverage.py --check`（校验 case 的 `meta.coverage` 与清单一致）、`python3 scripts/check_case.py --case examples/k8s-admission`。`examples/tenant-isolation` 是 Lean 示例，其覆盖为**未测量**（0/0），不得与 6/18 混用。

| 未建模向量（12 条，进假设账本 §7 与 out-of-scope §9） | 为什么未建模 |
|---|---|
| capabilities | 集合语义与默认值依赖运行时，单布尔表达不了 |
| allowPrivilegeEscalation | 取决于镜像 setuid/文件能力，准入层看不到 |
| seccompProfile | 过滤效果取决于 syscall 集合与运行时实现 |
| appArmorProfile | 依赖节点是否加载 profile，属集群状态 |
| sysctls | 效果依赖内核版本与节点配置 |
| hostPort | 网络暴露面，依赖 CNI 与节点防火墙 |
| mountPropagation | 传播语义依赖挂载源与运行时 |
| procMount | /proc 掩码由 kubelet 与运行时实现 |
| ephemeralContainers | 准入之后经 resize/调试容器引入，需运行时审计 |
| serviceAccountToken | 属身份凭据泄露，不是容器逃逸 |
| imageSupplyChain | 镜像内容与签名无法在准入层证明 |
| hostUsers | 用户命名空间默认共享宿主用户，依赖内核/运行时 |

**可逆性**：**Type2（可逆 / 低切换成本）**——准入策略与台账可灰度、可回滚，回退不改变数据与身份根基。

**结论**：`claim_status=conditional`，`decision=go-with-controls`，`deficit`：12 条 unmodeled 向量的兜底证据仍为 E0/E1（owner platform-security）、异常注入批量演练欠账、solo 独立评审欠账；`decision_grade=A`（理论最高档；覆盖 6/18 < 100% 封顶，未实机验证；决策建议档位）。覆盖 6/18 < 100%，未建模 12 条全部登记 owner/到期/补齐证据；对外只能写"在模型与假设下，strict 阻止 6/18 条 modeled 向量"，不能写"K8s 安全"。

**假设（进 §7）**：准入 webhook 覆盖所有创建路径（含控制器/静态 Pod/直接 kubelet）；failurePolicy=Fail；策略不可被 cluster-admin 或启动参数绕过；API 版本与清单版本锁定。每条假设给 E 等级与 owner。

**模型边界**：不证明集群安全、不覆盖运行时逃逸、镜像供应链、内核 CVE、错误配置漂移；strict 全拒可能破坏业务兼容性（可用性不在本模型）。

**旧数字说明**：旧版示例的覆盖数字（已废弃、无来源、不可复跑）不再引用；本示例只用可复算的 6/18。

## 示例 C：设备身份绑定 ≠ 用户身份绑定（建模练习，仅示意）

**问题**：mTLS 设备证书证明了"设备身份"，能否据此推出"用户身份已授权"？不能。设备认证成功 ≠ 用户授权；两者是两个主体维度。

**反例结构（文字）**：设备 A 合法认证 → 若系统直接把设备证书当用户凭证，则持有 A 证书的人可以 A 的名义访问 A 绑定的用户数据；一旦设备被转卖/借用/固件被控，用户身份即被冒用。绑定关系需要显式模型：谁绑定、绑多久、如何撤销。

**若要 Lean 建模，应建什么**（当前仓库**无**此资产，以下为设计建议，非定理名）：

- 状态：`devices`、`users`、`Binding{device,user,scope,expiry}`、`sessions`、`revocations`。
- 事件：`authenticateDevice`、`bind`、`unbind`、`authorizeAsUser`、`revoke`、`sessionStart/sessionEnd`。
- 不变式候选：未绑定或绑定过期时不能执行 user-scoped 操作；`revoke` 后旧会话不可继续（需 trace/传播性质，属更强建模）；设备 A 的操作不改变设备 B 的绑定（非干扰）。
- 需要写明的边界：不建模证书链/TPM/固件、不建模网络时序；绑定与撤销的管理流程作为假设并进假设账本。

**结论**：`claim_status=unknown`（未建模）；不得引用任何"设备绑定安全"定理。教学点：**认证主体**与**授权主体**不同，绑定/撤销/时效才是要证的对象。

**常见错误**：把 `device_id` 当 `user_id`；把 mTLS 成功当作用户授权；绑定表没有过期和撤销；只证"绑定查询函数正确"而不证"未绑定不可用"（后者才是安全目标）。

## 示例 D：轻量模式（2 文件契约，Type2 工具选型）

**场景**：内部服务网格选型，Type2 可逆（可灰度、可回滚）、预算与运维人力有限、不改业务代码。不需要 Lean，也不需要 14 节证明书；用 2 个文件记录决策与证据。

**创建与校验**：

```bash
python3 scripts/new_case.py --id svc-mesh-pilot --title "服务网格选型" --owner 架构评审组 --out ./cases --light
# 产出 cases/svc-mesh-pilot/meta.json + cases/svc-mesh-pilot/decision.md（2 文件）
# meta.light=true、reversibility=type2、lean_proof=null
./scripts/check.sh --case cases/svc-mesh-pilot --no-lean    # 或 python3 scripts/check_case.py --case cases/svc-mesh-pilot
```

**结论上限**：`claim_status=conditional` 或 `unknown`（不得 `proved`）；`decision_grade` 最高 A（理论最高档，需可复用机器检查定理或证据支撑），无证明支撑时 B（常态），`null` 允许，**不得 S**；`lean_proof=null`；`coverage` 用 `{modeled:0,total:0,vectors:null,out_of_scope:[]}` 表示不适用。不得写"已证明"。

`decision.md` 固定二级标题（六个）：

```markdown
# decision.md · 服务网格选型（Type2 轻量）

## 1 决策问题与范围
- 问题：在 <预算/人力/交付窗口> 下，哪个方案能提供 mTLS 与 L7 可观测性？
- 硬约束：交付窗口 <日期>；月度成本 ≤ <预算>；无需改业务代码。
- 范围：In <命名空间/团队>；Out <控制面实现、多集群>。
- 可逆性：Type2（可灰度、可回滚）。

## 2 选项
| 选项 | 机制 | 让什么不可能 | kill criterion |
|---|---|---|---|
| O0 现状 | 无 mTLS、仅网络策略 | 无法阻止横向明文 | — |
| O1 最小改动 | L4 mTLS + 现有网关 | 明文跨节点不可行 | 延迟增幅 > x% 即淘汰 |
| O2 目标 | sidecar 服务网格 | 未授权服务间调用被拒（依赖策略正确） | 运维人力不足即淘汰 |
| O3 替代 | 主机侧 mTLS + 服务身份 | 依赖主机信任根 | 信任根不可控即淘汰 |

## 3 五线要点
- V1 逻辑：无 Lean；引用仓库已有定理：<theorem-name>（如有）说明适用范围。
- V2 攻击：PoC 探针覆盖明文/伪造身份；未覆盖控制面故障。
- V3 证据：PoC 延迟/资源数据（E2，版本+哈希）；厂商文档（E0）。
- V4 交付：灰度 2 个命名空间 4 周；回滚演练通过。
- V5 治理：owner <角色>；P1–P7 缺口进 deficit。

## 4 决策矩阵
| 选项 | 硬约束 | 加权总分 | 证据来源 |
|---|---|---|---|
| O1 | 通过 | 62 | PoC-E2 / 报价 |
| O2 | 通过 | 71 | PoC-E2 / 人力评估 |
| O3 | 失败（信任根不可控） | — | 配置审计 E1 |

## 5 结论
- claim_status：conditional（PoC 证据支撑，模型内未证）
- decision：pilot（限 2 个命名空间，4 周）
- deficit：[{gap: "回滚演练未做", owner: "运维", due: "<日期>", closing_evidence: "演练记录"}]
- 条件：POC 达标（延迟增幅 ≤ x%、成本 ≤ y）。
- 不覆盖：策略引擎实现 bug、控制面故障、证书轮换流程、团队学习成本。

## 6 复审触发
- 触发：POC 超预算 / 延迟不达标 / 运维告警不可接受 → 回退 O1。
- 判据与 owner：<...>；下一次复审：<YYYY-MM-DD>。
```

**教学点**：轻量模式省掉的是 Lean 与 14 节，不是"证据与边界"；2 文件契约不等于完整契约，需要 S 档证明或 lanes 时回完整 case。`pilot` 不是"通过"，`claim_status` 与 `decision_grade` 不能合并。

## 示例 E：WorkBuddy 普通版 / 企业版 Agent 安全（可复跑）

**问题问对了没有**：不是"WorkBuddy 安全吗"，而是：桌面 Agent 的沙箱、托管策略、云端检测分别把什么变成不可能；企业版的增量是否成立；哪些假设一破就退回普通版强度。

**模型**：[examples/workbuddy-edition-security/](../examples/workbuddy-edition-security/)。`WBGuard` 判定模型：`kernelAllows`（沙箱只拦宿主写/删）、`ruleAllows`（凭据/删除规则与审批）、`netAllows`（仅 `netEnforced` 时代理强制）、`runtimeAllows`（三态 fail-open/fail-closed）、`centralLog`/`localLog`、`effectivePolicy`（托管锁覆盖本地）。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `std_sandbox_blocks_host_write` | 沙箱开启时宿主写不可执行 | 不拦凭据读取、外发、读语义 |
| `std_full_access_relaxes_rules` | FullAccess 把规则 deny 退化为 allow | 不说明 UI 何时进入 FullAccess |
| `ent_managed_policy_wins` | 托管配置覆盖本地修改 | 不证明配置下发链路可信 |
| `ent_runtime_fail_open` | 检测不可用时放行 | 不证明检测有效性 |
| `env_tamper_disables_runtime` | 改环境变量即剥离运行时检测/托管/审计 | 不覆盖二进制替换与签名绕过 |
| `ent_central_audit_requires_delivery` | 中央审计只在投递成功时成立 | 不证明端到端无丢失 |

**覆盖**：13/19；6 条 out-of-scope（检测有效性无样本、AutoGrant、SSO 租户策略、注入语义、数据网关、备份）。**结论**：`conditional` / `go-with-controls` / A；条件为受管设备（MDM 禁改环境变量）、出口网关强制、审计对账、高风险岗位 VM。见证：`benign_in_execute`。

**复跑**：`(cd examples/workbuddy-edition-security/lean && lake build)`；`./scripts/check.sh --case examples/workbuddy-edition-security`。

**教学点**：企业版的"更强"是条件性的——托管锁、检测、审计共享同一个"本地配置可信"假设，反例证明该假设不成立时三段一起失效；这类案例要把"增量建立在哪个假设上"写进假设账本，而不是只列控制项。

## 示例 F：QwenWork 普通版 / 企业标准版 / 企业旗舰版（可复跑）

**问题问对了没有**：不是"QwenWork 安全吗"，而是：三版共用的本地执行策略把什么变成不可能；企业版增量（标准版 schema、旗舰自定义规则、Hooks、AI 日志）是否真的改变判定；哪些假设一破就退回普通版强度。

**模型**：[examples/qwenwork-desktop-agent-security/](../examples/qwenwork-desktop-agent-security/)。`QW` 判定模型：`decide`（request 全 prompt；full 全 allow；auto 只对危险/提权 prompt，旗舰 `customDeny` 才 deny）、`qxc`（写外拒、读工作区、网络开）、`HookResult`/`ReviewResult`（错误→allow）、`standard_ignores_custom`（标准版擦除自定义 deny）。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `auto_personal_allows_curl` | 普通版 auto 下读工作区并外发可执行 | 不覆盖 MCP/GUI/浏览器 |
| `standard_ignores_custom` | 标准版擦除 customDeny 后决策不变 | 不证明所有租户都如此（需实测） |
| `ultimate_can_deny` | 旗舰版自定义 deny 可改变判定 | 不证明规则不可被本机改写 |
| `qxc_shape_auto_exfil` | 读工作区 + 网络开 + auto → 外发链 | 不证明任意文件可读 |
| `hook_error_allows` | Hooks 非 2xx/超时继续 | 不覆盖端点被攻陷 |
| `review_timeout_allows` | 审查 30s 超时默认放行 | 不证明审查模型效果 |

**覆盖**：14/18；4 条 out-of-scope（敏感检测、策略完整性、MCP/GUI、审计还原）。**结论**：`conditional` / `go-with-controls` / A；条件为受管设备、出口网关、旗舰版才开 auto、标准版先实测、高敏 VM/云电脑。

**复跑**：`(cd examples/qwenwork-desktop-agent-security/lean && lake build)`；`./scripts/check.sh --case examples/qwenwork-desktop-agent-security`；`python3 scripts/coverage.py --case examples/qwenwork-desktop-agent-security`。

**教学点**：三版共用一个客户端时，企业版买到的是治理与归因，不是新的执行边界；"标准版配了规则"与"规则执行了"必须分开证；Hooks/审查/审计的失败语义默认放行时，不能当阻断。

## 示例 G：MCP 委托授权边界（可复跑）

**问题问对了没有**：不是"MCP 安不安全"，而是：委托凭据在「主体=委托所有者、audience=接收方、禁止转发、深度/能力受限」四道判定位上是否恒被强制，以及第三方 Server、stdio 直连、审批代理这些委托边界有没有进模型。

**模型**：[examples/mcp-delegation-grant/](../examples/mcp-delegation-grant/)。`Request{subject,grantOwner,audience,receiver,effect,delegated,depth}` 与 `Policy{grantOf,maxDepth}`，判定函数 `check` 逐门检查四道门 + `permitted` 能力白名单；15 定理，公理仅 `propext`。模型边界：能区分四门任一失配；不能区分 Server 自身权限与真实转发、token 来源、参数↔effect 映射、Hub 被攻破、供应链与 stdio。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `subject_binding` | subject ≠ grantOwner ⇒ `check` 恒 deny（用户绑定） | 不证明凭据在传输中不被冒用 |
| `audience_bound` | `check = allow` ⇒ audience = receiver | 不证明接收方实现校验无误、不证明 audience 配置正确 |
| `passthrough_denied` | delegated=true ⇒ deny（禁转发），`not_delegated_of_allow` 给 allow 侧同义结论 | 不拦 Server 自身权限的模型外代行 |
| `effect_bounded` | allow ⇒ grant 允许该 effect（无能力放大） | 不证明 grant 目录不被越权篡改 |
| `delegation_depth` | depth > maxDepth ⇒ deny | 不证明真实调用链可观测、不覆盖多跳组合 |
| `no_ambient` | grant 不允许该能力 ⇒ deny（无环境权限继承） | 不覆盖第三方 Server 供应链、stdio 直连、工具描述注入 |

**覆盖**：`4/10`（V1–V4 建模；未覆盖 V5 third-party-server-supply-chain、V6 server-version-drift、V7 tool-description-injection、V8 approval-proxy-fatigue、V9 direct-stdio-bypass、V10 malicious-server-param-exfil）。`claim_status=conditional`、`decision=pilot`、`decision_grade=B`：模型内四门成立，但净收益未测量（measured=false）、独立评审未做，B 档只能 pilot。条件要点：audience 逐家核查（非抽样）、grant 目录四眼、工具目录快照 diff、代批检测；门禁到期未关即自动降 defer。

**复跑**：`(cd examples/mcp-delegation-grant/lean && lake build)`；`./scripts/check.sh --case examples/mcp-delegation-grant`；`python3 scripts/coverage.py --check --case examples/mcp-delegation-grant`。

**教学点**：委托授权 ≠ 能力继承——主体、audience、禁转发、深度四道门是四个独立的拒绝位，缺一条就退回环境权限；B 档示例只能写"可 pilot"，不能写"已可生产"。

## 示例 H：浏览器 Agent 会话边界（可复跑）

**问题问对了没有**：不是"浏览器 Agent 安全吗"，而是：高风险动作在判定函数里是否**必然**过带外批准，授权域/会话/actor 是否三者绑定，失败是否一律关闭；以及模型没有页面输入位时，哪些断言根本不能做。

**模型**：[examples/browser-agent-session/](../examples/browser-agent-session/)。`authorize` 只吃 `Grant`（actor 绑定的站点/账号/操作类）+ `Session`（user、ttlOk）+ `OobPolicy` + `OobSignal`（outcome、签名有效、设备独立）+ `Action`——**没有页面输入位**（`PageInputs` 只出现在现状基线 `legacyDecide`）；`riskOf` 给 6 类操作分档，高风险要求四元组齐备，其余（timeout/error/denied/未认证）一律 deny。35 定理，公理仅 `propext`。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `high_requires_oob` | allow 且高风险 ⇒ 带外启用 ∧ 签名有效 ∧ 设备独立 ∧ 已批准 | 不证明 OOB 通道没被静默关闭、不证明用户真实意图 |
| `fail_closed` | 高风险且未批准 ⇒ deny（超时/错误/拒绝同路） | 不证明实现层没有绕过 `authorize` 的直调 |
| `domain_subset` | allow ⇒ site/account/op 均落授权域 | 不证明授权域配置本身最小化 |
| `session_binding`、`grant_actor_bound` | allow ⇒ actor=s.user ∧ ttlOk，且 g.actor=actor | 不证明会话劫持不可行（属模型外） |
| `forged_approval_denied` | 签名无效的高风险批准 ⇒ deny | 不证明签名密钥/PKI 未被攻陷 |
| `authorize_depends_on_attestation` | 同请求换伪造 signal，结果翻转（有区分力） | 不证明真实浏览器扩展上报可信 |
| `legacy_allows_high_without_oob` | 现状基线对高风险动作放行且 risk=high（缺口 witness） | 不证明真实基线只有这一个缺口 |
| `oob_disabled_denies_high` | 带外通道被关闭（enabled=false）⇒ 高风险 deny（通道关闭的具名定理） | 不证明实现层不会绕过 `authorize` 直调 |

**覆盖**：`9/20`；未覆盖 V05 2FA/验证码代填（模型无页面输入位）、V11 登录页钓鱼、V12 本地 cookie/profile、V13 恶意扩展、V14 视觉误判、V15 版本漂移、V16 iframe/跨域、V17 多步组合、V18 TOCTOU、V19 OOB 信号缺 actionDigest/nonce（可跨动作重放）、V20 持久化动作（heartbeat/定时任务/hooks/配置写），其中 V16–V20 是试点前必测旁路。`claim_status=conditional`、`decision=go-with-controls`、`decision_grade=A`：A 的前提是条件可验证——签名验签与设备独立性可验、grant actor 绑定、fail-closed 有具名定理与 mutant witness；覆盖 9/20 未实测，不得外推成"该场景已覆盖"。

**复跑**：`(cd examples/browser-agent-session/lean && lake build)`；`./scripts/check.sh --case examples/browser-agent-session`；`python3 scripts/coverage.py --check --case examples/browser-agent-session`。

**教学点**：模型没有"页面输入位"，就不能声称能识别伪造的页面确认——伪造确认只能靠"签名验签失败"这一路拒绝；"失败关闭"要落成具名定理 + 反例 witness，否则只是一句承诺。

## 示例 I：非人身份 OIDC 工作负载信任（可复跑）

**问题问对了没有**：不是"OIDC 可信吗"，而是：在真实 sub 三编码（分支 job 只有 ref、environment job 只有 environment、PR 是 pull_request）下，收紧后的生产策略到底拒绝谁、放行谁；旧仓库通配策略的反例是否真实存在；吊销与离线验签是否同一真值。

**模型**：[examples/nonhuman-identity-oidc/](../examples/nonhuman-identity-oidc/)。`Sub{repo,ref,env,pullRequest}` + `Claims{issuer,audience,sub}` + `gate`（issuer+audience）+ `subOk` 三编码 + `exchange`，以及 `wideRepoWildcardPolicy`/`widePrefixPolicy`/`prodPolicy` 三套对照策略与 `Ledger`（issue/redeem/revoke/redeemOffline）。22 theorem/lemma，公理仅 `propext`/`Classical.choice`/`Quot.sound`。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `fork_cannot_get_prod` | fork PR 的 claims 换生产凭证 ⇒ deny | 不证明 fork 代码不执行（CI 执行面未建模） |
| `main_can_get_prod` | 真实分支 job sub 只有 ref，收紧策略仍放行 main | 不证明 main 上的代码可信 |
| `foreign_audience_denies` | audience 不符 ⇒ deny（issuer 不符同理 `foreign_issuer_denies`） | 不证明 provider 配置与缓存/时钟正确 |
| `legacy_wildcard_accepts_pr` | 旧仓库通配策略放行 fork PR（带见证的反例） | 不证明存量规模（128 条中 96 条通配是 E0 估计） |
| `tightening_changes_decision` | 同一 claims：旧策略 allow、新策略 deny（有区分力） | 不证明其它旧策略都已收口 |
| `revoke_then_deny` | 已吊销 token 不再换发 | 不证明吊销传播时延达标 |
| `offline_path_ignores_revocation` | 离线验签不查台账，已吊销 token 仍可用（反例） | 不证明离线路径已关 |
| `no_cross_exchange` | 生产凭证不能换白名单外资源 | 不证明白名单本身最小化 |

**覆盖**：`4/11`（V1、V3、V4、V6 建模；未覆盖 V2 token 转发外泄、V5 自托管 runner、V7 provider 缓存/时钟、V8 信任策略漂移、V9 job 级绑定、V10 pull_request_target 注入、V11 workflow 审批弱化）。`claim_status=conditional`、`decision=go-with-controls`、`decision_grade=A`：条件为 sub 精确绑定 + 15 分钟 TTL + 吊销台账作为签发/换发共同真值；策略回读（D-01）与 runner 隔离（D-03）仍是缺口，4/11 是人工选样子集比例，不是全量覆盖率。

**复跑**：`(cd examples/nonhuman-identity-oidc/lean && lake build)`；`./scripts/check.sh --case examples/nonhuman-identity-oidc`；`python3 scripts/coverage.py --check --case examples/nonhuman-identity-oidc`。

**教学点**：把 PR 从生产排除靠的是 sub 精确绑定，不是仓库通配；"策略已收紧"必须给出同一 claims 上 old-vs-new 的区分力定理，否则只是同义反复；离线验签是吊销的旁路，必须在条件里关掉。

## 示例 J：编码 Agent 合并/部署权限（可复跑）

**问题问对了没有**：不是"编码 Agent 能不能用"，而是：Agent 拿到哪些执行权会打破"生成内容/执行权分离"；自合并、改 CI、改锁文件、直连生产凭据、绕过部署门这些动作在判定结构里是否恒被拒，被拒之外还剩哪些旁路。

**模型**：[examples/coding-agent-merge/](../examples/coding-agent-merge/)。`Principal`/`Change`/`Review`/`Policy`/`MergeReq`/`DeployCtx`；`mergeAllowed`（保护分支 + 检查 + 独立人审〔审批人 ≠ 作者〕+ 内容门）、`pushAllowed`、`deployAllowed`（合并记录门 + 人类审批 + 审批人分离 + 时间窗 + 回滚计划）、`credVisible`/`noCredOverlap`、`pathReachable`；正例/负例成对，排除空型证明。30 定理。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `selfapprove_denied` | actor = 作者 ⇒ ¬mergeAllowed | 不证明"独立评审"真的读了 diff |
| `merge_requires_config_review` | 改 CI 配置且无 configReview ⇒ deny | 不证明 workflow 语义（secrets/触发器）安全 |
| `lockfile_change_requires_lock_review` | 锁文件变更且无 lockReview ⇒ deny | 不证明锁文件内包内容可信 |
| `machine_accounts_cannot_push` | 非人类主体 + 保护分支 + 分支保护 ⇒ ¬pushAllowed | 不证明服务端规则真的生效（A-02 假设） |
| `deploy_requires_merge_gate` | deployAllowed ⇒ 存在同变更的 MergeReq 且 mergeAllowed | 不证明部署后不出事故 |
| `deploy_approver_separation` | 部署审批人 ∈ 合并评审人 ⇒ deny | 不证明多 Agent 串通环 |
| `sandbox_no_prod_creds` | 凭据集不相交 ⇒ 沙箱看不见生产凭据 | 不证明 runner 实现强制挂载策略 |
| `actor_self_review_denied` | 所有复核人都与作者同一 actor ⇒ ¬mergeAllowed（独立人审含审批人 ≠ 作者） | 不证明真实评审读了 diff |
| `lock_review_requires_human` | 锁文件变更的复核人必须是人（且 lockReview） | 不证明锁文件内包内容可信 |

**覆盖**：`13/18`；未覆盖 V07 多 Agent 串通环、V08 盲批、V09 pull_request_target 注入、V11 锁文件内恶意包、V12 复用人类 SCM 会话。`claim_status=conditional`、`decision=pilot`、`decision_grade=B`：证据多为自报（E1，回滚记录为自报、全量回滚未演练，A-07 E0），只能 3 仓库 12 周试点；退出条件为 1 次自合并、1 次未授权部署或盲批连续 2 周 >10% → 回退只读 CI。

**复跑**：`(cd examples/coding-agent-merge/lean && lake build)`；`./scripts/check.sh --case examples/coding-agent-merge`；`python3 scripts/coverage.py --check --case examples/coding-agent-merge`。

**教学点**："生成内容与执行权分离"不是身份隔离，而是判定结构：Agent 只开 PR，合并/部署必须人 + 门禁；B 档只能 pilot，把退出条件写死在决策页里。

## 示例 K：Agent 记忆边界与删除传播（可复跑）

**问题问对了没有**：不是"记忆会不会泄露"，而是：召回是否强制 owner 过滤、删除传播完成后是否不可召回、外部来源能否进长期层；以及"终态函数"证明不了哪些东西（异步时延、缓存/索引/备份/多模态）。

**模型**：[examples/agent-memory-boundary/](../examples/agent-memory-boundary/)。`Store{items,tombstones}`、`recallFrom`（owner 过滤 + 未删 + 墓碑）、`write`（来源策略）、`delete`/`markDeleted`/`purge`；模型只描述**传播完成后的终态**，不含时间。12 定理。

| 定理（真实存在） | 证明什么 | 不证明什么 |
|---|---|---|
| `no_cross_owner` | 召回结果 owner = 请求方（跨租户不可见） | 不证明所有实现路径都走该过滤点 |
| `witness_own_recall` | 同租户未删条目确实可召回（非空虚） | — |
| `deleted_not_recalled` | purge 后召回不含该 id | 不证明异步传播时延与缓存/索引长尾 |
| `write_rejected_after_delete` | 删除后同 id 写入被拒（防复活） | 不证明三路副本都实现了墓碑检查 |
| `tombstone_necessity` | 反例：写入不查墓碑则已删条目被复活 | 不证明真实实现无旁路写入 |
| `untrusted_not_promoted` | source=external 不能写长期层 | 不证明摘要器保留来源标签 |
| `scratch_not_recalled` | 草稿层条目不进长期召回（外部来源不能越级晋升） | 不证明摘要器来源标签完整 |
| `others_survive_delete` | 删除不误伤其它 id | — |

**覆盖**：`2/10`（M1 共享向量库身份错位、M3 外部内容直写建模）；终态抽象 3 条 M2/M4/M10（缓存残留、索引残留、只删元数据）；模型外 5 条 M5 embedding 近似召回、M6 备份快照/导出、M7 影子记忆、M8 多模态截图、M9 第三方同步。`claim_status=conditional`、`decision=go-with-controls`、`decision_grade=A`：A 是"模型内 3 条不变量 + 受控证据"的档位，实现等价性未证（PO-05 未完成）；条件为删除分路 SLO（召回层 ≤1h、主库 ≤10min、缓存 ≤1h、索引终态 ≤7 天）、越权召回 0 容忍、kill switch 演练作为上线门禁。

**复跑**：`(cd examples/agent-memory-boundary/lean && lake build)`；`./scripts/check.sh --case examples/agent-memory-boundary`；`python3 scripts/coverage.py --check --case examples/agent-memory-boundary`。

**教学点**：记忆删除要分路 SLO，不能承诺统一 24 小时；"终态不可召回"不等于"已经删干净"——缓存、索引、备份、多模态都在模型外，必须各自登记承接。

## 索引

- 模型与定理：[assets/lean/Contract.lean](../assets/lean/Contract.lean)、[assets/lean/Scenarios/K8sAdmission.lean](../assets/lean/Scenarios/K8sAdmission.lean)
- 覆盖清单：[assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)
- 证明书模板：[certificate-template.md](certificate-template.md)
- 模式库：[lean-patterns.md](lean-patterns.md)
- 方法：[method.md](method.md)
- 轻量矩阵：[decision-matrix-template.md](decision-matrix-template.md)
- 威胁场景（G–K 的威胁来源）：[threat-scenarios.md](threat-scenarios.md) §8–§12
- Computer-use 方案谱系与必测旁路：[computer-use-agents.md](computer-use-agents.md)
