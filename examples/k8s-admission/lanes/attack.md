# k8s-admission · V2 攻击线（Attack Lane）

## 1. 18 条向量逐条控制/覆盖状态

判定口径：`阻止` = 准入层强制拒绝（模型内 + 策略对象）；`未建模-承担` = 不在模型内，但有指定承担控制与 Owner；`未建模-无强制` = 不在模型内且无强制点（本 case 不得存在这样的条目，否则不得上线）。

| 向量 ID | 向量名 | 准入层可判定？ | 覆盖/控制状态 | 承担控制（Owner） | 证据等级 |
|---|---|---|---|---|---|
| k8s-001 | privileged | 是（模型内） | 阻止（`EscapeVector.privileged`；`strict_blocks_all_modeled_vectors`） | 准入 ValidatingAdmissionPolicy（platform-security） | 模型 L1 参考 + 策略 pending P6；E1 待测 |
| k8s-002 | hostIPC | 是（模型内） | 阻止（`EscapeVector.hostIPC`） | 同上 | 同上 |
| k8s-003 | hostPID | 是（模型内） | 阻止（`EscapeVector.hostPID`） | 同上 | 同上 |
| k8s-004 | hostNetwork | 是（模型内） | 阻止（`EscapeVector.hostNetwork`） | 同上 | 同上 |
| k8s-005 | hostPathRoot | 是（模型内） | 阻止（`EscapeVector.hostPathRoot`；挂载源判定） | 同上 | 同上 |
| k8s-006 | runAsRoot | 是（模型内） | 阻止（`EscapeVector.runAsRoot`；映射 runAsUser=0 / runAsNonRoot=false） | 同上 | 同上 |
| k8s-007 | capabilities | 部分（集合语义） | 未建模-承担 | 运行期能力审计 + PSS restricted 的 drop ALL 要求（sre-runtime） | E0/E1 |
| k8s-008 | allowPrivilegeEscalation | 部分 | 未建模-承担 | 镜像扫描（setuid/文件能力）+ 运行期检测（supply-chain + sre-runtime） | E0 |
| k8s-009 | seccompProfile | 否 | 未建模-承担 | 运行时默认 seccomp（RuntimeDefault）+ syscall 观测（sre-runtime） | E0/E1 |
| k8s-010 | appArmorProfile | 否 | 未建模-承担 | 节点 profile 加载巡检（sre-runtime） | E0 |
| k8s-011 | sysctls | 否 | 未建模-承担 | 节点内核/配置基线巡检（sre-runtime） | E0/E1 |
| k8s-012 | hostPort | 部分 | 未建模-承担 | NetworkPolicy + CNI 端口暴露审计（network-security） | E0 |
| k8s-013 | mountPropagation | 否 | 未建模-承担 | 运行时挂载事件审计 + 只读根文件系统基线（sre-runtime） | E0 |
| k8s-014 | procMount | 否 | 未建模-承担 | 节点运行时默认 /proc 掩码核验（sre-runtime） | E0 |
| k8s-015 | ephemeralContainers | 否 | 未建模-承担 | RBAC 收紧 + 审计事件告警（identity-security） | E0 |
| k8s-016 | serviceAccountToken | 否 | 未建模-承担 | 默认不自动挂载令牌 + audience/有效期策略（identity-security） | E1 |
| k8s-017 | imageSupplyChain | 否 | 未建模-承担 | 镜像签名验证 + 扫描（supply-chain） | E0 |
| k8s-018 | hostUsers | 否 | 未建模-承担 | 节点/运行时用户命名空间支持核验（sre-runtime） | E0 |

> 覆盖分母固定为 `assets/vectors/k8s-escape.yaml` v0.1.0 的 18 条；分子 6 条即模型内可判定集合。表中“未建模-承担”不等于“已缓解”，其证据等级见 `lanes/evidence.md`。

## 2. 反例尝试记录

### EX-1 组合字段绕过主定理

- 构造：Pod 的 6 个 modeled 布尔全 false，但 `securityContext.capabilities.add: ["NET_ADMIN","SYS_ADMIN"]`，镜像内保留 setuid 二进制，`allowPrivilegeEscalation` 未显式禁用。
- 预期：若模型声称覆盖全部逃逸，应被阻止；若模型只覆盖 6 条 modeled，应放行（即模型边界被暴露）。
- 实际：按模型与策略草案，该 Pod 会通过 strict 准入（6 字段全 false），因此 `strict_no_escape` 不适用；风险落在 k8s-007/008。
- 判定：**模型外**，不构成主定理降级；但证明“6/18 不是整体安全”的口径必须写清。
- 后续：k8s-007/008 登记承担控制（PSS restricted + 镜像扫描 + 运行期检测），不得声称被准入阻止。

### EX-2 准入失败开放（fail-open）

- 构造：将 webhook/VAP 的失败语义设为 `failurePolicy=Ignore`（或等价配置），人为使策略后端不可用，再提交 `privileged: true` 的 Pod。
- 预期：若为 fail-closed，请求应被拒绝；若 fail-open，Pod 会被创建。
- 实际：配置未采集（E0），未执行故障演练；属于 PO-4 的未证明项。
- 判定：**无法判定（证据不足）**；若为 fail-open 则构成降级反例，进入 C 档（被排除）。
- 后续：H-2 登记为关键假设（依赖等级=关键，证据 E0，已进 deficit）；2026-12-18 前完成配置审计与故障演练（P6/E-4）。

### EX-3 豁免绕过（命名空间标签 / 豁免名单）

- 构造：在命名空间打 `pod-security.kubernetes.io/enforce=privileged` 或把命名空间加入豁免名单，再提交 `hostPID: true` 的 Pod，观察是否仍被拒绝。
- 预期：若豁免不受控，strict 策略可能被命名空间级配置旁路。
- 实际：豁免流程仍为手工评审、无台账（H-6 E0）；该路径**当前不可证明被封闭**。
- 判定：**发现结构性旁路风险**（非模型内反例），记为 RR-3；HC1 因此要求台账化豁免与到期清理。
- 后续：例外台账（P1）与双签；未建台账前不得上线。

### EX-4 静态 Pod / kubelet 路径绕过

- 构造：在场外节点放置 kubelet 静态 Pod manifest，绕过 apiserver 准入创建 privileged Pod；或通过修改 apiserver 启动参数关闭准入插件。
- 预期：若 `A-ADMISSION-ENFORCED` 成立，应无法在生产路径生效，或被巡检发现。
- 实际：巡检与审计未采集（E0），未验证。
- 判定：**无法判定（属于 TCB 假设）**；若成立即 H-1 失效、kill criteria 触发。
- 后续：apiserver 启动参数与静态 Pod 目录巡检列入 E-4；RR-1 owner platform-security。

### EX-5 供应链镜像替换

- 构造：准入校验通过后替换镜像标签指向恶意镜像，或把镜像推入未受签名策略覆盖的仓库。
- 预期：若镜像签名验证覆盖全量镜像，替换应被拒；否则在运行期生效。
- 实际：签名策略覆盖范围未知（E0），未测试。
- 判定：**无法判定**，风险落在 k8s-017；登记承担控制（supply-chain）与 RR-6。
- 后续：镜像签名验证覆盖清单与扫描记录升到 E2。

## 3. 边界与旁路清单

- [x] 默认命名空间 / 默认标签：默认命名空间不豁免；命名空间标签需台账化（结论：纳入例外台账 P1）。
- [x] 标签值注入与选择器歧义：策略按 Pod 字段判定，不依赖用户可写标签；例外按命名空间白名单（结论：风险低但仍需台账）。
- [x] 准入失效时的 fail-open / fail-close：**未测试**（E0），列为 PO-4 未证明项；fail-open 即进入 C 档（被排除）。
- [x] 控制器与准入的标识不一致：控制器生成的 Pod 同样经过准入链（H-1）；但服务账号权限与 ownerReference 可能被滥用（结论：列入 RR-3）。
- [x] 供应链替换（镜像标签、构建参数）：**未测试**（E0），由镜像签名与扫描承担（RR-6）。
- [x] 运维直接改集群状态绕过控制面：GitOps 锁定（H-7，E0）；cluster-admin 手工变更需审计（结论：列入 RR-1）。

（勾选并写结论；未勾选项必须写“未测试 + 原因”，本清单无空项。）

## 4. 未建模向量的现实风险

| 向量 | 未建模原因 | 现实风险等级 | 由谁/哪层承担 |
|---|---|---|---|
| k8s-007 capabilities | 集合语义与运行时默认值 | 高（SYS_ADMIN/NET_ADMIN 可放大逃逸） | sre-runtime 运行期检测 + PSS |
| k8s-008 allowPrivilegeEscalation | 依赖镜像 setuid/文件能力 | 高 | supply-chain 镜像扫描 + sre-runtime |
| k8s-009 seccompProfile | 运行时 syscall 集 | 中 | sre-runtime |
| k8s-010 appArmorProfile | 节点 profile 状态 | 中 | sre-runtime |
| k8s-011 sysctls | 内核版本与节点配置 | 中 | sre-runtime |
| k8s-012 hostPort | 网络暴露面 | 中 | network-security |
| k8s-013 mountPropagation | 挂载传播依赖运行时 | 中 | sre-runtime |
| k8s-014 procMount | kubelet/运行时默认掩码 | 低-中 | sre-runtime |
| k8s-015 ephemeralContainers | 准入后引入 | 中 | identity-security |
| k8s-016 serviceAccountToken | 身份凭据而非逃逸 | 高（权限放大） | identity-security |
| k8s-017 imageSupplyChain | 无法在准入层证明 | 高 | supply-chain |
| k8s-018 hostUsers | 内核/运行时支持 | 低 | sre-runtime |

## 5. 结论

- 是否发现可导致 `claim_status` 降级的反例：**是（条件性）**——EX-2（fail-open 未验证）与 EX-3（豁免未台账化）说明当前证据不足以支撑 `proved`；它们不推翻模型内定理，但把结论限定为 `conditional`，结论停在 A 档（理论最高档，未实机验证）。
- 若“是”：证书 §13 保持 `conditional` / `go-with-controls` / A；若 fail-open 被证实则进入 C 档（被排除），台账未建立则降为 B 档并打回 pilot。
- 若“否”的最大努力说明：本线尝试了组合字段绕过、fail-open、豁免旁路、静态 Pod、供应链五类路径；仍可能遗漏内核层与物理层的攻击面（明确不在范围内）。
- 未建模 12 条向量的现实风险已逐条交 V5（RR-2）与 V3（证据采集 E-8 至 E-12）。

## 6. 完成标志

- [x] ≥3 条反例尝试记录完整（EX-1 至 EX-5）
- [x] 旁路清单逐项有结论（含“未测试 + 原因”）
- [x] 18 条向量逐条控制/覆盖状态
- [x] 未建模向量风险已交 V5/V3
- [x] 与 V1 完成一次交叉复核并留痕（`review.md` RV-2）
