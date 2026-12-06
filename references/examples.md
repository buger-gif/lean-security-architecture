# 示例 A–F

结论先行：示例用于教你**怎么问问题、怎么读结论、模型边界在哪**，不是安全背书。

使用前必读：

- **可复跑**：示例 A 的模型与示例 B 的覆盖数字可在仓库复跑（`lake build`、`scripts/coverage.py`）；定理名均来自 `assets/lean/`，不是示意。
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

建议阅读顺序：先看 [示例 B](#示例-bk8s-准入与容器逃逸覆盖) 的"问题问对了没有"，再看 [示例 A](#示例-a多租户对象存储前缀隔离可复跑) 的模型与定理，最后看 C/D 的边界写法；E/F 是当前决策页格式的对照样例。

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

## 索引

- 模型与定理：[assets/lean/Contract.lean](../assets/lean/Contract.lean)、[assets/lean/Scenarios/K8sAdmission.lean](../assets/lean/Scenarios/K8sAdmission.lean)
- 覆盖清单：[assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)
- 证明书模板：[certificate-template.md](certificate-template.md)
- 模式库：[lean-patterns.md](lean-patterns.md)
- 方法：[method.md](method.md)
- 轻量矩阵：[decision-matrix-template.md](decision-matrix-template.md)
