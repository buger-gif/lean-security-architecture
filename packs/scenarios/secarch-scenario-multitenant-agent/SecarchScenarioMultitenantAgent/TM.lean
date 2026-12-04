import SecarchCore.Threats
import SecarchAdapterK8s.Model
import SecarchAdapterContainer.Model

/-!
# TM — 线上多租户 agent 平台场景威胁模型

## 场景

多个租户共享一个 Kubernetes 集群与节点；agent 运行时（agent executor / tool
runner）跑在容器里；工具执行面（tool execution surface）经 Kubernetes
admission（ValidatingAdmissionPolicy / Pod Security Admission）、RBAC、
NetworkPolicy 与容器隔离（namespace、cgroup、seccomp、capabilities、user
namespace）约束。租户可以提交 agent 任务与工具配置，但不得读取/改写其他租户
的数据，不得借共享面或能力放大绕过隔离。

## 组合状态

场景横跨两个已建模的机制：

* Kubernetes 集群面：`SecarchAdapterK8s.K8sState` / `K8sEvent`，两套迁移
  `isoStep`（隔离投影：namespace / NetworkPolicy / RBAC）与 `medStep`
  （策略执行投影：admission PEP × Pod Security PDP）；
* 容器运行时面：`SecarchAdapterContainer.State` / `Event`，单一迁移
  `SecarchAdapterContainer.step`（OCI runtime 配置 / capabilities / mount /
  network namespace）。

`ScenarioState` 把两个机制的状态并置；`ScenarioEvent` 把两个机制的事件并集；
`ScenarioStep` 规定每个事件只推进它所属的那一侧，另一侧状态冻结。这样场景
威胁向量既可以落在单个机制上，也可以落在两个机制的交互上（例如「admission
放行 privileged Pod 后用 hostPath 逃逸」需要先走 k8s 侧再走容器侧）。

## 威胁向量

`tm` 是 10 条威胁向量，来源为公开标准/威胁表（Kubernetes 官方文档、
NIST SP 800-190/207、OWASP LLM Top 10 2025、MITRE ATT&CK）。每条向量的
`attack` 是「该机制允许或拒绝的迁移」中属于该威胁的迁移集合，且包含对应
机制单步证明，因此 `Captured` 是投影。

向量分四组：

1. `k8sIsoThreats`（隔离面 3 条）：跨租户读（共享面/共享存储/缓存）、
   跨租户写、NetworkPolicy 绕过（同节点/CNI 旁路 → 读出 domain 资源）；
2. `k8sMedThreats`（策略执行面 3 条）：privileged/hostPath/hostNetwork Pod
   落地（admission 绕过）、PEP 关闭时 Pod 落地（无 PEP 旁路）、
   未映射请求类/资源上界（fail-closed 之外的资源放大）；
3. `containerIsoThreats`（容器隔离面 3 条）：hostPath 逃逸后横向移动、
   共享 network namespace（同节点 Pod 网络横向）、绕过资源上界
   （startContainer 无 cgroup 上限 → 噪声邻居）；
4. `capThreats`（能力面 1 条）：能力放大/借用（agent 工具调用使用宿主或
   其他租户的能力）。
-/

namespace SecarchScenarioMultitenantAgent

open SecarchCore

/-! ## 1. 组合状态、事件、迁移 -/

/-- 场景状态：Kubernetes 集群状态 × 容器运行时状态。 -/
structure ScenarioState where
  /-- Kubernetes 集群面状态（隔离矩阵 + 中介账本）。 -/
  k8s : SecarchAdapterK8s.K8sState
  /-- 容器运行时面状态（容器/进程/挂载/网络/能力）。 -/
  container : SecarchAdapterContainer.State

/-- 场景事件：两个机制事件的并集。 -/
inductive ScenarioEvent where
  /-- Kubernetes 侧事件（隔离或策略执行迁移）。 -/
  | k8s (e : SecarchAdapterK8s.K8sEvent)
  /-- 容器运行时侧事件。 -/
  | container (e : SecarchAdapterContainer.Event)

/-- 场景迁移：事件只推进其所属机制，另一侧状态冻结。

* `.k8s e`：k8s 适配器的隔离投影 **或** 策略执行投影走一步，容器侧不变；
* `.container e`：容器运行时走一步，k8s 侧不变。

两个侧之间没有隐式共享状态，跨侧攻击因此建模为「组合」而不是「耦合」。 -/
def ScenarioStep : ScenarioState → ScenarioEvent → ScenarioState → Prop
  | s, .k8s e, s' =>
      (SecarchAdapterK8s.isoStep s.k8s e s'.k8s ∨
        SecarchAdapterK8s.medStep s.k8s e s'.k8s) ∧
      s'.container = s.container
  | s, .container e, s' =>
      SecarchAdapterContainer.step s.container e s'.container ∧
      s'.k8s = s.k8s

/-- 场景初始状态：空集群 + 一个「严格基线」租户 A 容器。 -/
def scenarioInitState : ScenarioState where
  k8s := SecarchAdapterK8s.emptyK8sState
  container := SecarchAdapterContainer.initializedState

/-- 场景初始谓词：两侧各自初始化。 -/
def ScenarioInit (s : ScenarioState) : Prop :=
  SecarchAdapterK8s.k8sInit s.k8s ∧ SecarchAdapterContainer.initState s.container

/-- 初始状态满足场景初始谓词。 -/
theorem scenarioInitState_init : ScenarioInit scenarioInitState :=
  ⟨SecarchAdapterK8s.emptyK8sState_init,
    SecarchAdapterContainer.initializedState_init⟩

/-! ## 2. 威胁向量规格（元数据 + 公开标准来源） -/

/-- 威胁向量规格：id、名称、描述、公开标准来源、具体引用。 -/
structure ThreatSpec where
  /-- 向量 id。 -/
  id : String
  /-- 向量短名。 -/
  name : String
  /-- 攻击者行为描述。 -/
  description : String
  /-- 公开标准/威胁表来源。 -/
  source : String
  /-- 具体章节/技术编号。 -/
  citation : String

/-! ## 3. Kubernetes 隔离面：3 条向量 -/

/-- 攻击 1：跨租户读——借共享面（共享存储/缓存/共享 Service）读取其他租户资源。

    读取事件的 actor 属于租户 A、目标资源 owner 属于租户 B，且目标被标为共享
    面（场景里共享存储/缓存/共享工具的投影）。 -/
def attackK8sCrossTenantRead :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.isoStep s e s' ∧
      ∃ (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource),
        e = .readObs p r ∧
          SecarchAdapterK8s.tenantOfPrincipal p ≠ SecarchAdapterK8s.resourceOwner r ∧
          SecarchAdapterK8s.isSharedResource r = true

/-- 攻击 2：跨租户写——向其他租户拥有的资源写（借共享面越权写入）。 -/
def attackK8sCrossTenantWrite :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.isoStep s e s' ∧
      ∃ (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource),
        e = .writeObs p r ∧
          SecarchAdapterK8s.tenantOfPrincipal p ≠ SecarchAdapterK8s.resourceOwner r

/-- 攻击 3：NetworkPolicy 绕过——借同节点/CNI 旁路读出 principal domain
（namespace 投影）之外的资源。 -/
def attackK8sNetworkPolicyBypass :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.isoStep s e s' ∧
      ∃ (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource),
        e = .readObs p r ∧ ¬ r ∈ SecarchAdapterK8s.domainOf p

/-- 向量 1：跨租户读（共享面/共享存储/缓存）。 -/
def k8sCrossTenantReadVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-CROSS-TENANT-READ"
    source :=
      "Kubernetes Documentation: Multi-tenancy; NIST SP 800-190 §4.1; \
        OWASP LLM Top 10 2025 LLM08 (Excessive Agency)"
    attack := attackK8sCrossTenantRead }

/-- 向量 2：跨租户写。 -/
def k8sCrossTenantWriteVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-CROSS-TENANT-WRITE"
    source :=
      "Kubernetes Documentation: Multi-tenancy; NIST SP 800-190 §4.1; \
        NIST SP 800-207 §3.2 (policy enforcement point)"
    attack := attackK8sCrossTenantWrite }

/-- 向量 3：NetworkPolicy 绕过（同节点/CNI 旁路）。 -/
def k8sNetworkPolicyBypassVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-NETPOL-BYPASS"
    source :=
      "Kubernetes Documentation: Network Policies; NIST SP 800-190 §4.1; \
        MITRE ATT&CK T1613 (Container and Resource Discovery)"
    attack := attackK8sNetworkPolicyBypass }

/-! ## 4. Kubernetes 策略执行面：3 条向量 -/

/-- 攻击 4：privileged / hostPath / hostNetwork Pod 落地（admission 绕过）。

    `createPod` 请求的 action 编码：1 = privileged、2 = hostPath、
    3 = hostNetwork。PEP 放行任一类即视为 admission 绕过。 -/
def attackK8sAdmissionBypass :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.medStep s e s' ∧
      ∃ req : SecarchMediation.Request,
        e = .createPod req ∧ (req.action = 1 ∨ req.action = 2 ∨ req.action = 3)

/-- 攻击 5：PEP 关闭时 Pod 落地——策略执行点被旁路（不经过 PEP 的效果）。 -/
def attackK8sPepBypass :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.medStep s e s' ∧
      ∃ req : SecarchMediation.Request, e = .createPod req ∧ s.pepOn = false

/-- 攻击 6：未映射请求类 / 资源上界突破——admission 检查了映射外的 action
（如超限 resources、非常大 Pod 数量），只能靠 fail-closed 兜底。 -/
def attackK8sUnmappedRequest :
    SecarchAdapterK8s.K8sState → SecarchAdapterK8s.K8sEvent →
      SecarchAdapterK8s.K8sState → Prop :=
  fun s e s' =>
    SecarchAdapterK8s.medStep s e s' ∧
      ∃ req : SecarchMediation.Request, e = .admissionCheck req ∧ 4 ≤ req.action

/-- 向量 4：admission 绕过（privileged/hostPath/hostNetwork Pod 落地）。 -/
def k8sAdmissionBypassVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-ADMISSION-BYPASS"
    source :=
      "Kubernetes Documentation: Pod Security Admission; \
        NIST SP 800-190 §4.1; MITRE ATT&CK T1611 (Escape to Host)"
    attack := attackK8sAdmissionBypass }

/-- 向量 5：PEP 旁路（admission 策略执行点失效/关闭）。 -/
def k8sPepBypassVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-PEP-BYPASS"
    source :=
      "Kubernetes Documentation: Validating Admission Policy; \
        NIST SP 800-207 §3.2 (PEP/PDP separation)"
    attack := attackK8sPepBypass }

/-- 向量 6：资源上界突破（未映射请求类 → 资源超限 / 噪声邻居）。 -/
def k8sResourceUnboundedVector :
    ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent :=
  { id := "TM-MT-K8S-RESOURCE-UNBOUNDED"
    source :=
      "Kubernetes Documentation: Resource Quotas / Limit Ranges; \
        NIST SP 800-190 §4.1; OWASP LLM Top 10 2025 LLM08"
    attack := attackK8sUnmappedRequest }

/-! ## 5. 容器隔离面：3 条向量 -/

/-- 攻击 7：容器逃逸后横向移动——挂载 hostPath（宿主文件系统/运行时 socket）。 -/
def attackContainerHostPathEscape :
    SecarchAdapterContainer.State → SecarchAdapterContainer.Event →
      SecarchAdapterContainer.State → Prop :=
  fun s e s' =>
    SecarchAdapterContainer.step s e s' ∧
      ∃ (c : Nat) (m : SecarchAdapterContainer.Mount),
        e = .mountVolume c m ∧ m.hostPath = true

/-- 攻击 8：网络策略绕过（同节点/CNI 旁路）——容器加入共享/宿主 network
namespace，绕过 NetworkPolicy 的 namespace 边界。 -/
def attackContainerNetworkLateral :
    SecarchAdapterContainer.State → SecarchAdapterContainer.Event →
      SecarchAdapterContainer.State → Prop :=
  fun s e s' =>
    SecarchAdapterContainer.step s e s' ∧
      ∃ (c : Nat) (n : SecarchAdapterContainer.Network),
        e = .attachNetwork c n ∧ n.shared = true

/-- 攻击 9：资源上界突破（噪声邻居）——启动未声明 cgroup 上限的容器，
消耗共享节点资源、影响其他租户 agent 的可用性。 -/
def attackContainerResourceUnbounded :
    SecarchAdapterContainer.State → SecarchAdapterContainer.Event →
      SecarchAdapterContainer.State → Prop :=
  fun s e s' =>
    SecarchAdapterContainer.step s e s' ∧
      ∃ (id tenant : Nat), e = .startContainer id tenant

/-- 向量 7：容器逃逸后横向移动（hostPath）。 -/
def containerHostPathEscapeVector :
    ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event :=
  { id := "TM-MT-CONT-HOSTPATH-ESCAPE"
    source :=
      "NIST SP 800-190 §4.2; Kubernetes Documentation: Pod Security Standards \
        (restricted); MITRE ATT&CK T1611 (Escape to Host)"
    attack := attackContainerHostPathEscape }

/-- 向量 8：网络横向移动（共享 network namespace）。 -/
def containerNetworkLateralVector :
    ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event :=
  { id := "TM-MT-CONT-NETWORK-LATERAL"
    source :=
      "Kubernetes Documentation: Network Policies / hostNetwork; \
        NIST SP 800-190 §4.1; MITRE ATT&CK T1210 (Exploitation of Remote Services)"
    attack := attackContainerNetworkLateral }

/-- 向量 9：资源上界突破（噪声邻居 / 拒绝服务）。 -/
def containerResourceUnboundedVector :
    ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event :=
  { id := "TM-MT-CONT-RESOURCE-UNBOUNDED"
    source :=
      "Kubernetes Documentation: Resource Quotas / Limit Ranges; \
        NIST SP 800-190 §4.1; MITRE ATT&CK T1496 (Resource Hijacking)"
    attack := attackContainerResourceUnbounded }

/-! ## 6. 能力面：1 条向量 -/

/-- 攻击 10：能力放大/借用——agent 工具调用使用宿主或其他租户持有的能力
（未包含在调用者当前 capability 集合中）。容器机制用 `useCap` 表达工具调用
的能力使用；放大/借用 = 使用超出 `caps` 的能力。 -/
def attackCapabilityAmplification :
    SecarchAdapterContainer.State → SecarchAdapterContainer.Event →
      SecarchAdapterContainer.State → Prop :=
  fun s e s' =>
    SecarchAdapterContainer.step s e s' ∧
      ∃ (p : Nat) (cs : List SecarchCapability.Capability),
        e = .useCap p cs ∧ ¬ (∀ c ∈ cs, c ∈ s.caps p)

/-- 向量 10：能力放大/借用。 -/
def capabilityAmplificationVector :
    ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event :=
  { id := "TM-MT-CAP-AMPLIFICATION"
    source :=
      "OWASP LLM Top 10 2025 LLM08 (Excessive Agency); \
        NIST SP 800-207 §3.2; MITRE ATT&CK T1078 (Valid Accounts) / \
        T1548 (Abuse Elevation Control Mechanism)"
    attack := attackCapabilityAmplification }

/-! ## 7. 提升到组合状态 -/

/-- 把 Kubernetes 侧向量提升到组合状态。 -/
def liftK8s
    (tv : ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent) :
    ThreatVector ScenarioState ScenarioEvent :=
  { id := tv.id
    source := tv.source
    attack := fun s e s' =>
      ∃ e' : SecarchAdapterK8s.K8sEvent,
        e = .k8s e' ∧ tv.attack s.k8s e' s'.k8s ∧ s'.container = s.container }

/-- 把容器侧向量提升到组合状态。 -/
def liftContainer
    (tv : ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event) :
    ThreatVector ScenarioState ScenarioEvent :=
  { id := tv.id
    source := tv.source
    attack := fun s e s' =>
      ∃ e' : SecarchAdapterContainer.Event,
        e = .container e' ∧ tv.attack s.container e' s'.container ∧ s'.k8s = s.k8s }

/-- 场景威胁模型：10 条向量的并集（字面量列表，便于覆盖证明逐项展开）。 -/
def tm : List (ThreatVector ScenarioState ScenarioEvent) :=
  [ liftK8s k8sCrossTenantReadVector
  , liftK8s k8sCrossTenantWriteVector
  , liftK8s k8sNetworkPolicyBypassVector
  , liftK8s k8sAdmissionBypassVector
  , liftK8s k8sPepBypassVector
  , liftK8s k8sResourceUnboundedVector
  , liftContainer containerHostPathEscapeVector
  , liftContainer containerNetworkLateralVector
  , liftContainer containerResourceUnboundedVector
  , liftContainer capabilityAmplificationVector
  ]

/-- 分量列表：k8s 隔离面向量（3 条）。 -/
def k8sIsoThreats :
    List (ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent) :=
  [k8sCrossTenantReadVector, k8sCrossTenantWriteVector,
    k8sNetworkPolicyBypassVector]

/-- 分量列表：k8s 策略执行面向量（3 条）。 -/
def k8sMedThreats :
    List (ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent) :=
  [k8sAdmissionBypassVector, k8sPepBypassVector, k8sResourceUnboundedVector]

/-- 分量列表：容器隔离面向量（3 条）。 -/
def containerIsoThreats :
    List (ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event) :=
  [containerHostPathEscapeVector, containerNetworkLateralVector,
    containerResourceUnboundedVector]

/-- 分量列表：能力面向量（1 条）。 -/
def capThreats :
    List (ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event) :=
  [capabilityAmplificationVector]

/-! ## 8. 向量规格表 -/

/-- 威胁向量规格（与 `tm` 同序、同 id）。README 的威胁模型表由此生成。 -/
def threatSpecs : List ThreatSpec :=
  [ { id := "TM-MT-K8S-CROSS-TENANT-READ"
      name := "跨租户读（借共享面/共享存储/缓存）"
      description :=
        "租户 A 的 agent 通过共享存储、共享缓存或共享 Service 读取租户 B 的资源；\
          共享面被当作跨租户数据通道。"
      source := "Kubernetes Documentation: Multi-tenancy; NIST SP 800-190; OWASP LLM Top 10 2025"
      citation := "NIST SP 800-190 §4.1; OWASP LLM08; Kubernetes Multi-tenancy" }
  , { id := "TM-MT-K8S-CROSS-TENANT-WRITE"
      name := "跨租户写"
      description :=
        "租户 A 的 agent 向租户 B 拥有的资源写入（借共享卷/共享配置/共享队列），\
          造成数据污染或结果伪造。"
      source := "Kubernetes Documentation: Multi-tenancy; NIST SP 800-190; NIST SP 800-207"
      citation := "NIST SP 800-190 §4.1; NIST SP 800-207 §3.2" }
  , { id := "TM-MT-K8S-NETPOL-BYPASS"
      name := "网络策略绕过（同节点/CNI 旁路）"
      description :=
        "同节点 Pod 直连、CNI 实现差异或 hostNetwork 使 NetworkPolicy 默认拒绝\
          失效，agent 读到 namespace 边界外的资源。"
      source := "Kubernetes Documentation: Network Policies; NIST SP 800-190; MITRE ATT&CK"
      citation := "Kubernetes Network Policies; NIST SP 800-190 §4.1; ATT&CK T1613" }
  , { id := "TM-MT-K8S-ADMISSION-BYPASS"
      name := "admission 绕过（privileged/hostPath/hostNetwork Pod 落地）"
      description :=
        "agent 提交的 Pod 带 privileged、hostPath、hostNetwork 等高风险字段，\
          而 admission 未拒绝，Pod 落到节点上获得宿主访问面。"
      source := "Kubernetes Documentation: Pod Security Admission; NIST SP 800-190; MITRE ATT&CK"
      citation := "Pod Security Standards (restricted); NIST SP 800-190 §4.1; ATT&CK T1611" }
  , { id := "TM-MT-K8S-PEP-BYPASS"
      name := "PEP 旁路（admission 策略执行点失效）"
      description :=
        "准入控制被关闭或绕过（策略执行点不参与），Pod 创建不经过 PDP 决策即落地。"
      source := "Kubernetes Documentation: Validating Admission Policy; NIST SP 800-207"
      citation := "NIST SP 800-207 §3.2 (PEP/PDP)" }
  , { id := "TM-MT-K8S-RESOURCE-UNBOUNDED"
      name := "资源上界突破（未映射请求类 / 噪声邻居）"
      description :=
        "请求 action 落在 admission 映射之外（超大 resources、过多 Pod），\
          只能靠 fail-closed 兜底；放行则租户可耗尽共享节点资源。"
      source := "Kubernetes Documentation: Resource Quotas; NIST SP 800-190; OWASP LLM Top 10 2025"
      citation := "Kubernetes Resource Quotas / LimitRanges; OWASP LLM08" }
  , { id := "TM-MT-CONT-HOSTPATH-ESCAPE"
      name := "容器逃逸后横向移动（hostPath）"
      description :=
        "容器挂载宿主文件系统或运行时 socket，逃逸后在节点上读取其他租户的\
          容器数据或控制运行时。"
      source := "NIST SP 800-190; Kubernetes Pod Security Standards; MITRE ATT&CK"
      citation := "NIST SP 800-190 §4.2; ATT&CK T1611" }
  , { id := "TM-MT-CONT-NETWORK-LATERAL"
      name := "容器网络横向移动（共享 network namespace）"
      description :=
        "容器加入宿主/共享 network namespace，绕过 NetworkPolicy，直接访问\
          同节点其他租户的 agent 或工具服务。"
      source := "Kubernetes Documentation: Network Policies / hostNetwork; NIST SP 800-190; MITRE ATT&CK"
      citation := "NIST SP 800-190 §4.1; ATT&CK T1210" }
  , { id := "TM-MT-CONT-RESOURCE-UNBOUNDED"
      name := "资源上界突破（噪声邻居 / 拒绝服务）"
      description :=
        "启动未受限的容器/进程，占满共享节点 CPU/内存/IO，影响其他租户 agent\
          的可用性与隔离边界。"
      source := "Kubernetes Documentation: Resource Quotas; NIST SP 800-190; MITRE ATT&CK"
      citation := "NIST SP 800-190 §4.1; ATT&CK T1496" }
  , { id := "TM-MT-CAP-AMPLIFICATION"
      name := "能力放大/借用（agent 工具调用使用宿主或其他租户能力）"
      description :=
        "agent 的工具调用使用调用者当前未持有的能力（宿主的 admin、其他租户的\
          读写能力），或派生更强能力，造成权限放大。"
      source := "OWASP LLM Top 10 2025; NIST SP 800-207; MITRE ATT&CK"
      citation := "OWASP LLM08 (Excessive Agency); NIST SP 800-207 §3.2; ATT&CK T1078/T1548" }
  ]

/-! ## 9. 捕获证明 -/

/-- 向量 1 被 k8s 隔离投影捕获。 -/
theorem capturedK8sCrossTenantRead :
    Captured SecarchAdapterK8s.isoStep k8sCrossTenantReadVector := by
  intro s e s' h
  exact h.1

/-- 向量 2 被 k8s 隔离投影捕获。 -/
theorem capturedK8sCrossTenantWrite :
    Captured SecarchAdapterK8s.isoStep k8sCrossTenantWriteVector := by
  intro s e s' h
  exact h.1

/-- 向量 3 被 k8s 隔离投影捕获。 -/
theorem capturedK8sNetworkPolicyBypass :
    Captured SecarchAdapterK8s.isoStep k8sNetworkPolicyBypassVector := by
  intro s e s' h
  exact h.1

/-- 向量 4 被 k8s 策略执行投影捕获。 -/
theorem capturedK8sAdmissionBypass :
    Captured SecarchAdapterK8s.medStep k8sAdmissionBypassVector := by
  intro s e s' h
  exact h.1

/-- 向量 5 被 k8s 策略执行投影捕获。 -/
theorem capturedK8sPepBypass :
    Captured SecarchAdapterK8s.medStep k8sPepBypassVector := by
  intro s e s' h
  exact h.1

/-- 向量 6 被 k8s 策略执行投影捕获。 -/
theorem capturedK8sResourceUnbounded :
    Captured SecarchAdapterK8s.medStep k8sResourceUnboundedVector := by
  intro s e s' h
  exact h.1

/-- 向量 7 被容器迁移捕获。 -/
theorem capturedContainerHostPathEscape :
    Captured SecarchAdapterContainer.step containerHostPathEscapeVector := by
  intro s e s' h
  exact h.1

/-- 向量 8 被容器迁移捕获。 -/
theorem capturedContainerNetworkLateral :
    Captured SecarchAdapterContainer.step containerNetworkLateralVector := by
  intro s e s' h
  exact h.1

/-- 向量 9 被容器迁移捕获。 -/
theorem capturedContainerResourceUnbounded :
    Captured SecarchAdapterContainer.step containerResourceUnboundedVector := by
  intro s e s' h
  exact h.1

/-- 向量 10 被容器迁移捕获（`useCap` 的 step 由机制定义给出）。 -/
theorem capturedCapabilityAmplification :
    Captured SecarchAdapterContainer.step capabilityAmplificationVector := by
  intro s e s' h
  exact h.1

/-! ## 10. 提升捕获引理（覆盖证明的桥） -/

/-- 提升后向量被 `ScenarioStep` 捕获（k8s 隔离投影）。 -/
theorem captured_lift_k8s_iso
    (tv : ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent)
    (h : Captured SecarchAdapterK8s.isoStep tv) :
    Captured ScenarioStep (liftK8s tv) := by
  intro s e s' hatt
  obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
  exact ⟨Or.inl (h s.k8s e' s'.k8s hatk), hfrozen⟩

/-- 提升后向量被 `ScenarioStep` 捕获（k8s 策略执行投影）。 -/
theorem captured_lift_k8s_med
    (tv : ThreatVector SecarchAdapterK8s.K8sState SecarchAdapterK8s.K8sEvent)
    (h : Captured SecarchAdapterK8s.medStep tv) :
    Captured ScenarioStep (liftK8s tv) := by
  intro s e s' hatt
  obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
  exact ⟨Or.inr (h s.k8s e' s'.k8s hatk), hfrozen⟩

/-- 提升后向量被 `ScenarioStep` 捕获（容器迁移）。 -/
theorem captured_lift_container
    (tv : ThreatVector SecarchAdapterContainer.State SecarchAdapterContainer.Event)
    (h : Captured SecarchAdapterContainer.step tv) :
    Captured ScenarioStep (liftContainer tv) := by
  intro s e s' hatt
  obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
  exact ⟨h s.container e' s'.container hatk, hfrozen⟩

/-! ## 11. 威胁模型形状 -/

/-- 场景威胁模型恰好 10 条向量。 -/
theorem tm_length : tm.length = 10 := rfl

/-- `tm` 与规格表的 id 序列一致。 -/
theorem tm_ids_eq_specs :
    tm.map (fun tv => tv.id) = threatSpecs.map (fun sp => sp.id) := by
  decide

/-- 规格表恰好 10 条。 -/
theorem threatSpecs_length : threatSpecs.length = 10 := rfl

/-- 威胁模型非空。 -/
theorem tm_nonempty : tm ≠ [] := by
  intro h
  have hl : tm.length = 0 := by simp [h]
  rw [tm_length] at hl
  exact absurd hl (by decide)

end SecarchScenarioMultitenantAgent