# k8s-admission · 威胁模型（Threat Model）

被评审对象：strict 准入草案（ValidatingAdmissionPolicy）。本威胁模型只讨论“18 条清单口径”内的逃逸向量、其承担控制与绕过路径；不主张覆盖清单之外的全部攻击面。

## 1. 资产（Asset）

| ID | 资产 | 安全属性 | 丢失/被破坏的后果 |
|---|---|---|---|
| AS-1 | 集群节点与内核 | 完整性、可用性 | 容器逃逸到宿主后可读写节点文件、影响同节点所有工作负载，甚至横向到控制面 |
| AS-2 | 工作负载与业务数据 | 机密性、完整性 | 逃逸或强能力容器可读取其他租户/业务的内存、挂载卷与网络流量 |
| AS-3 | ServiceAccount 凭证与集群 API | 机密性、授权完整性 | 令牌被滥用可越权调用 apiserver，扩大攻击面到集群级 |
| AS-4 | 容器镜像与供应链 | 完整性 | 未签名或被篡改的镜像可在准入通过后运行恶意代码 |
| AS-5 | 准入策略、例外台账与 TCB 配置 | 完整性、可审计性 | 策略被改写或例外被滥用会让“阻止 6 条 modeled 向量”的结论失效 |

## 2. 参与者与动机（Actor）

| ID | 参与者 | 能力上限 | 动机 |
|---|---|---|---|
| T1 | 平台工程师（内部，可信但可能误配） | 可提交任意 Pod spec、可申请例外 | 图省事绕过安全策略、赶发布窗口 |
| T2 | 业务开发者 / 租户提交者 | 只能控制自己命名空间内提交的 Pod spec 字段、镜像引用、SA 使用方式 | 获取额外能力或访问其他租户数据 |
| T3 | 外部攻击者（无集群身份） | 只能经暴露面或已入侵工作负载进入 | 逃逸到节点、横向移动 |
| T4 | 平台运维 / cluster-admin | 可改集群配置与启动参数、可直接操作节点 | 紧急操作时绕过流程（内部风险） |
| T5 | 供应链（镜像构建者 / 仓库） | 可影响镜像内容与标签 | 植入后门或替换可信镜像 |

攻击者**能**控制：Pod spec 的 securityContext 字段（如 privileged、hostPID、hostNetwork、capabilities、allowPrivilegeEscalation、seccomp/appArmor 声明、sysctls、hostPort、mountPropagation、procMount）、镜像引用与标签、ServiceAccount 的某些使用方式（在 RBAC 允许范围内使用挂载令牌）、ephemeral container 调试请求（若 RBAC 允许）。

攻击者**不能**控制：kube-apiserver 代码与准入链本身、ValidatingAdmissionPolicy 的求值逻辑、GitOps 策略源（受保护分支）、节点内核与宿主机（除非已逃逸）。这不是“攻击者没有能力”，而是本方案的 TCB 假设 `A-ADMISSION-ENFORCED`：假设所有 Pod 创建/更新路径都经过准入链且无法被绕过；该假设一旦被证否，结论立即失效并触发 kill criteria。

## 3. 信任边界（Trust Boundary）

| 边界 | 内侧 | 外侧 | 跨越控制点 |
|---|---|---|---|
| B1 | 平台控制面（kube-apiserver + 准入链） | 提交侧（T1/T2 的 Pod spec、控制器生成的 Pod） | C1 准入执行点、C2 ValidatingAdmissionPolicy（PEP/PDP） |
| B2 | 集群控制面 | 节点运行时（kubelet、CRI、内核） | C5 kubelet/运行时、C7 运行时不变量校验 |
| B3 | 集群 | 镜像仓库与供应链 | C9 镜像签名验证、镜像扫描 |
| B4 | 平台 TCB | 例外/运维通道（豁免、双签、审计） | C4 GitOps 策略源、C10 例外台账与审计 |

> 图上每个边界必须与 `proof-certificate.md` §3.2 的编号一致；边界是攻防的“必答题”，不是装饰。

## 4. 滥用路径（Abuse Case）

1. **U1**：T1/T2 提交 `privileged: true` 的 Pod，或组合 `hostPID + hostNetwork + hostPath`，直接取得节点级控制。
2. **U2**：借用合法豁免通道绕过准入：给命名空间打 `pod-security.kubernetes.io/enforce=privileged` 标签、或把自己加进豁免名单（本方案要求豁免必须台账化并双签）。
3. **U3**：准入之后改变运行态：ephemeral container、resize、运行期改 securityContext，或利用控制器/静态 Pod 路径绕过 apiserver 准入。
4. **U4**：供应链替换镜像标签，使“准入时校验的镜像”与“实际运行的镜像”不一致。
5. **U5**：滥用 ServiceAccount 令牌调用 apiserver，或利用 `automountServiceAccountToken` 默认挂载扩大权限。

## 4.1 失败类（治理型保证：F1–F4）

> 编号注记：本表 F1–F4 为治理失败类（见 `references/governance-assurance.md`），与证书 §3.3 的数据流 F1–F11 编号无关，不混用。

| 失败类 | 本 case 的形态 | 受害方 | 对结论的约束 |
|---|---|---|---|
| F1 未授权侵入（主导） | T2 提交 privileged/hostPID/hostPath 等逃逸配置；T3 经已入侵工作负载提权 | 集群节点、其他租户工作负载与数据 | strict VAP 在模型内拒绝 6 条 modeled（PO-1）；grade A 理论档成立，但不含 12 条 unmodeled 与实机验证 |
| F2 授权内滥用（次要） | T1/T4 用合法权限走豁免通道、把命名空间打成 privileged、滥用 SA 令牌 | 集群与业务数据 | 只能证「豁免有台账/双签/到期」（PO-3），不证「不会被滥用」；台账未建立（deficit ①） |
| F3 欺骗性授权（否，不适用） | 本层无面向最终用户的授权/确认动作；审批人被骗按 F2 内部滥用与 F4 误配登记 | — | 不写「骗不到/不会被绕过」 |
| F4 非预期行为（次要） | 策略误配、fail-open、GitOps 外手工改回宽松、误伤平台组件 | 发布可用性、集群安全 | fail-closed 未演练（PO-4 open）、策略漂移与误伤检测未验证（RR-3/RR-4） |

## 5. 向量映射（与 assets/vectors 对齐）

- 向量文件：`assets/vectors/k8s-escape.yaml`（版本 0.1.0；本 case 不复制其内容，避免双源漂移；哈希由 `coverage.py` 打印）。
- 映射表（`modeled_by` 必须能在 Lean 模型中找到同名定义或 `#check`；模型文件 `assets/lean/Scenarios/K8sAdmission.lean` 属资产库，不是本 case 的证明入口）：

| 向量 ID | 向量名 | 已建模？ | 建模位置 / 未建模理由 |
|---|---|---|---|
| k8s-001 | privileged | 是 | `EscapeVector.privileged` / `Pod.privileged` |
| k8s-002 | hostIPC | 是 | `EscapeVector.hostIPC` / `Pod.hostIPC` |
| k8s-003 | hostPID | 是 | `EscapeVector.hostPID` / `Pod.hostPID` |
| k8s-004 | hostNetwork | 是 | `EscapeVector.hostNetwork` / `Pod.hostNetwork` |
| k8s-005 | hostPathRoot | 是 | `EscapeVector.hostPathRoot` / `Pod.hostPathRoot` |
| k8s-006 | runAsRoot | 是 | `EscapeVector.runAsRoot` / `Pod.runAsRoot` |
| k8s-007 | capabilities | 否 | 集合语义与默认值依赖运行时，单个布尔字段无法表达；准入层只能部分判定 |
| k8s-008 | allowPrivilegeEscalation | 否 | 是否可提权取决于镜像内 setuid 文件与文件能力，准入层看不到 |
| k8s-009 | seccompProfile | 否 | 过滤效果取决于 syscall 集合与运行时实现，需要运行时证据 |
| k8s-010 | appArmorProfile | 否 | 依赖节点是否加载对应 profile，属集群状态而非 Pod 字段 |
| k8s-011 | sysctls | 否 | 仅部分命名空间化 sysctl 安全，效果依赖内核版本与节点配置 |
| k8s-012 | hostPort | 否 | 属网络暴露面而非容器逃逸，依赖 CNI 与节点防火墙 |
| k8s-013 | mountPropagation | 否 | 传播语义依赖挂载源与运行时，准入层无法判定最终可见范围 |
| k8s-014 | procMount | 否 | 默认 /proc 掩码由 kubelet 与运行时实现，非纯策略字段 |
| k8s-015 | ephemeralContainers | 否 | 在准入之后通过 resize/调试容器引入，需审计运行时事件 |
| k8s-016 | serviceAccountToken | 否 | 自动挂载令牌带来集群 API 权限，属身份凭据泄露而非容器逃逸 |
| k8s-017 | imageSupplyChain | 否 | 镜像内容与签名无法在准入层证明，需要供应链证据与镜像扫描 |
| k8s-018 | hostUsers | 否 | 用户命名空间默认共享宿主用户，效果依赖内核与运行时支持情况 |

## 6. 反例尝试入口

- 结构性绕过：组合字段（单字段全 false 但能力/提权仍可逃逸）、命名空间标签豁免、直接创建 Pod 的控制器路径、kubelet 静态 Pod。
- 配置型绕过：webhook/VAP `failurePolicy=Ignore` 时 fail-open、策略对象被 GitOps 之外的手工修改、启动参数关闭准入插件。
- 供应链绕过：镜像标签替换、多架构镜像/旁路仓库、签名验证只覆盖部分镜像。
- 尝试结果统一写入 `proof-certificate.md` §10 与 `lanes/attack.md` §2；失败尝试同样保留。

## 7. 未覆盖声明

- 明确不覆盖：内核 0day/CVE 利用链、镜像构建环境与供应链投毒溯源、凭据外泄后的横向移动与事件响应、多集群/多地域差异、主机与物理运维、运行时内存取证、读取返回内容/错误码/时序/侧信道。
- 由哪个控制承担：12 条 unmodeled 向量由 `decision.md` “补偿控制”表逐条指定的运行期检测、节点基线、NetworkPolicy、镜像签名、SA 令牌策略、审计承担；每条有 Owner 与证据等级（当前 E0/E1，见 `lanes/evidence.md`）。
- 该控制的证据在哪：`lanes/evidence.md` §1 与 `proof-certificate.md` §11；缺 E2 证据的项已登记为 `meta.json.deficit`。
