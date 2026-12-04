# 示例 A–D

结论先行：示例用于教你**怎么问问题、怎么读结论、模型边界在哪**，不是安全背书。

使用前必读：

- **可复跑**：示例 A 的模型与示例 B 的覆盖数字可在仓库复跑（`lake build`、`scripts/coverage.py`）；定理名均来自 `assets/lean/`，不是示意。
- **仅示意**：示例 C 是建模练习（仓库暂无对应 Lean 资产）；示例 D 是轻量模式模板（无 Lean、无覆盖）。
- **不得用于证明真实系统安全**：示例的结论只在示例模型与假设内成立；不得把示例结论搬到真实系统。
- 示例不含内部代号、组织名、真实配置或个人日期；覆盖数字只用仓库可复算的 6/18 与版本 0.1.0。

| 示例 | 可复跑 | 是否用 Lean | 结论上限 |
|---|---|---|---|
| A 多租户隔离 | 是 | 是 | B（条件性） |
| B K8s 准入覆盖 | 是 | 是 | B（条件性） |
| C 设备绑定建模练习 | 否（仅示意） | 未建模 | unknown |
| D 轻量工具选型 | 否（模板） | 否 | unknown / conditional |

建议阅读顺序：先看 [示例 B](#示例-bk8s-准入与容器逃逸覆盖) 的"问题问对了没有"，再看 [示例 A](#示例-a多租户对象存储前缀隔离可复跑) 的模型与定理，最后看 C/D 的边界写法。

## 示例 A：多租户对象存储前缀隔离（可复跑）

**问题**：多租户对象存储用"租户前缀"做隔离。问题不是"存储安全吗"，而是：在"所有操作都经过授权层"的模型内，跨租户写/读是否不可达？哪些部分没被建模？

**模型**：[examples/tenant-isolation/](../examples/tenant-isolation/)，复用 [assets/lean/Contract.lean](../assets/lean/Contract.lean)（v1.1）的授权层与状态机；证明入口 `examples/tenant-isolation/lean/Proof.lean`。

| PO | 要证什么 | 定理（真实存在） | 读法 |
|---|---|---|---|
| PO-1 | 每一步都经过授权 | `wellformed_step_authorized` | 它只是 `Step` 定义的投影（`h.2`），**不是**"真实系统完全中介"；完全中介是假设 `A-COMPLETE-MEDIATION` |
| PO-2 | 系统一步 = 原始迁移 ∧ 授权 | `step_iff_raw_authorized` | 说明"授权事件"与"状态迁移"是分开定义的，评审可据此检查是否同义反复 |
| PO-3 | 跨租户写不可达 | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 从初始状态出发的所有可达状态都满足租户隔离 |
| PO-4 | 跨租户读被限制 | `read_only_same_tenant`、`cross_tenant_read_impossible` | 读取也受 `SameTenant` 约束；但读的**返回内容/错误码/时序**不在模型内 |

**结论**：`claim_status=conditional`，`decision=go-with-controls`，`decision_grade=B`。理由：模型内命题已证，但完全中介、前缀↔租户映射配置、对象存储服务端策略仍是模型外条件。

**关键条件（≤3）**：

1. `A-COMPLETE-MEDIATION`：所有外部操作都经过 PEP/授权层，证据 ≥E2（审计日志/配置核验）。
2. 前缀↔租户映射由受控配置下发且可审计（策略漂移属模型外）。
3. 存储后端读写语义未形式化，依赖后端自身隔离与访问日志。

**模型边界**：不覆盖读返回内容、错误码、存在性时序与大小、缓存/日志侧信道；不覆盖后端实现、供应链、运维误操作、策略下发链路。允许表述："在模型 M 与假设 A 下，跨租户写不可达已机器检查"；禁止表述："对象存储已证明安全"。

**历史说明**：早期 SKILL 示例里的 `prefix_policy_not_a_boundary` 是历史设计提案，**未在资产中**、不可引用，已由上述模型与定理取代。

**复跑**：`cd assets/lean && lake build`；`cd examples/tenant-isolation/lean && lake build`（示例 case 的 `lean/Contract.lean` 与资产同步；case 定稿后用 `./scripts/check.sh --case examples/tenant-isolation` 跑 18 文件契约与 Lean 构建）。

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

**结论**：`claim_status=conditional`，`decision=go-with-controls`，`decision_grade=B`。覆盖 6/18 < 100%，未建模 12 条全部登记 owner/到期/补齐证据；对外只能写"在模型与假设下，strict 阻止 6/18 条 modeled 向量"，不能写"K8s 安全"。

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

## 示例 D：轻量模式（decision.md 单文件，Type2 工具选型）

**场景**：内部服务网格选型，Type2 可逆、预算与运维人力有限、不改业务代码。不需要 Lean，也不需要 14 节证明书；用一页 decision.md 记录决策与证据等级。

**结论上限**：`claim_status=unknown` 或 `conditional`；`decision_grade=null`；`lean_proof=false`；`coverage` 用 `{modeled:0,total:0,vectors:null,out_of_scope:[]}` 表示不适用。不得写"已证明"。

```markdown
# decision.md · 服务网格选型（Type2）

## 1. 问题与硬约束
- 问题：在 <预算/人力/交付窗口> 下，哪个方案能提供 mTLS 与 L7 可观测性？
- 硬约束：交付窗口 <日期>；月度成本 ≤ <预算>；无需改业务代码；可回滚。
- 来源：<需求单/预算表>（owner、日期）。

## 2. 选项
| 选项 | 机制 | 让什么不可能 | 代价 |
|---|---|---|---|
| O0 现状 | 无 mTLS、仅网络策略 | 无法阻止横向明文 | 0 |
| O1 最小改动 | L4 mTLS + 现有网关 | 明文跨节点不可行 | 中 |
| O2 目标 | sidecar 服务网格 | 未授权服务间调用被拒（依赖策略正确） | 高（运维复杂度） |

## 3. 证据与结论
- 证据：PoC 延迟/资源数据（EB2，数据版本+哈希）、厂商文档（EB0）、运维访谈（EB0）。
- 结论：decision = pilot（限 2 个命名空间，4 周）；claim_status = unknown；coverage 不适用；
  条件：POC 达标（延迟增幅 ≤ x%、成本 ≤ y）、回滚演练通过。
- 不覆盖：策略引擎实现 bug、控制面故障、证书轮换流程、团队学习成本。

## 4. 复审与翻转条件
- 翻转：POC 超预算/延迟不达标/运维告警不可接受 → 回退 O1。
- 复审：<日期>，owner <角色>；证据 valid_until <日期>。
```

**教学点**：轻量模式省掉的是 Lean 与 14 节，不是"证据与边界"；结论等级仍受证据等级限制，`pilot` 不是"通过"。

## 索引

- 模型与定理：[assets/lean/Contract.lean](../assets/lean/Contract.lean)、[assets/lean/Scenarios/K8sAdmission.lean](../assets/lean/Scenarios/K8sAdmission.lean)
- 覆盖清单：[assets/vectors/k8s-escape.yaml](../assets/vectors/k8s-escape.yaml)
- 证明书模板：[certificate-template.md](certificate-template.md)
- 模式库：[lean-patterns.md](lean-patterns.md)
- 方法：[method.md](method.md)
- 轻量矩阵：[decision-matrix-template.md](decision-matrix-template.md)
