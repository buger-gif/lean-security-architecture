import SecarchAdapterContainer.Model
import SecarchCore.Standard

/-!
# SecarchAdapterContainer.Snapshot — 配置快照样例

本文件只放配置字面量、配置键清单与组件定位：**不含状态迁移与证明**。
两份快照对应两种真实可观察的容器部署形态：

* `strictBaseline`：Kubernetes Pod Security Standards（Restricted）风格的严格基线：
  non-root、`capabilities.drop = ["ALL"]`、`readOnlyRootFilesystem = true`、
  无 `hostPath`、`seccompProfile.type = RuntimeDefault`、user namespace 开启；
* `laxLegacy`：遗留宽松部署：`privileged: true`、`hostPath` 挂载、
  `capabilities.add` 含 `NET_ADMIN`/`SYS_ADMIN`、`seccompProfile.type = Unconfined`、
  `hostNetwork: true`、无 user namespace。它用于反例（`ConfigMatches` 不成立），
  **不是**推荐配置。

配置键的形状取自公开规范与文档（Kubernetes `securityContext`、OCI Runtime Spec
`config.json`），字段值是本适配器冻结的示例快照。版本门槛与规范行来源见
`references/open-source-version-matrix.md` 与 `README.md`「选型判断表」；
无法在本环境联网核实的键在 `source` 中显式标 `draft（待核实）`。
-/

namespace SecarchAdapterContainer

/-! ## 1. 配置记录的规范化视图 -/

/-- 隔离侧配置视图：字段名与 `SecarchIsolation.Config` 一一对齐，另带若干
部署开关（`hostPathAllowed` 等）用于配置键清单与 README 说明。 -/
structure IsolationConfig where
  /-- 快照名。 -/
  name : String
  /-- 主体 → 租户映射（`SecarchIsolation.Config.tenantOf`）。 -/
  tenantOf : SecarchIsolation.Principal → SecarchIsolation.Tenant
  /-- 资源 → 归属租户（`Config.ownerOf`）。 -/
  ownerOf : SecarchIsolation.Resource → SecarchIsolation.Tenant
  /-- 跨租户共享面标记（`Config.shared`）。 -/
  shared : SecarchIsolation.Resource → Bool
  /-- 共享面读放行（`Config.shareAllow`）。 -/
  shareAllow : SecarchIsolation.Principal → SecarchIsolation.Resource → Bool
  /-- 读策略（`Config.allowRead`）。 -/
  allowRead : SecarchIsolation.Principal → SecarchIsolation.Resource → Bool
  /-- 写策略（`Config.allowWrite`）。 -/
  allowWrite : SecarchIsolation.Principal → SecarchIsolation.Resource → Bool
  /-- 主体可寻址资源域（`Config.domain`）。 -/
  domain : SecarchIsolation.Principal → List SecarchIsolation.Resource
  /-- 是否允许 `hostPath` 挂载（`securityContext` + `volumes[*].hostPath`）。 -/
  hostPathAllowed : Bool
  /-- 是否允许 `privileged: true`。 -/
  privilegedAllowed : Bool
  /-- user namespace 是否开启（Kubernetes `hostUsers: false`）。 -/
  usernsEnabled : Bool
  /-- seccomp profile 类型（`securityContext.seccompProfile.type`）。 -/
  seccompProfile : String
  /-- 快照来源说明。 -/
  source : String

/-- 隔离侧配置视图投影到理论 `Config`。 -/
def IsolationConfig.toTheory (c : IsolationConfig) : SecarchIsolation.Config where
  tenantOf := c.tenantOf
  ownerOf := c.ownerOf
  shared := c.shared
  shareAllow := c.shareAllow
  allowRead := c.allowRead
  allowWrite := c.allowWrite
  domain := c.domain

/-- capability 侧配置视图：字段名与 `SecarchCapability.Config` 一一对齐，
另带容器能力清单开关。 -/
structure CapabilityConfig where
  /-- 快照名。 -/
  name : String
  /-- 初始显式能力集（`Config.initialCaps`）。 -/
  initialCaps : Nat → List Cap
  /-- 允许被授予的能力全域（`Config.grantUniverse`）。 -/
  grantUniverse : List Cap
  /-- 授予策略（`Config.grantPolicy`）。 -/
  grantPolicy : Nat → Nat → Cap → Prop
  /-- 环境能力（`Config.ambientCaps`，严格基线必须为空）。 -/
  ambientCaps : Nat → List Cap
  /-- 单主体能力数上限（`Config.maxCaps`）。 -/
  maxCaps : Nat
  /-- `securityContext.capabilities.drop` 是否含 `ALL`。 -/
  dropAll : Bool
  /-- `securityContext.privileged`。 -/
  privileged : Bool
  /-- `securityContext.capabilities.add` 的能力名清单。 -/
  addedCaps : List String
  /-- 快照来源说明。 -/
  source : String

/-- capability 侧配置视图投影到理论 `Config`。 -/
def CapabilityConfig.toTheory (c : CapabilityConfig) : SecarchCapability.Config where
  initialCaps := c.initialCaps
  grantUniverse := c.grantUniverse
  grantPolicy := c.grantPolicy
  ambientCaps := c.ambientCaps
  maxCaps := c.maxCaps

/-- 一份完整容器配置快照：隔离侧 + capability 侧。 -/
structure ContainerSnapshot where
  /-- 快照名（`strictBaseline` / `laxLegacy`）。 -/
  name : String
  /-- 快照说明。 -/
  description : String
  /-- 隔离侧配置。 -/
  iso : IsolationConfig
  /-- capability 侧配置。 -/
  cap : CapabilityConfig

/-! ## 2. 严格基线快照 -/

/-- 严格基线：`capabilities.drop = ["ALL"]` 且无 `add`，显式能力为空。 -/
def strictIso : IsolationConfig where
  name := "strictBaseline.iso"
  tenantOf := tenantOfPrincipal
  ownerOf := ownerOfResource
  shared := resourceShared
  shareAllow := shareAllowed
  allowRead := readAllowed
  allowWrite := writeAllowed
  domain := principalDomain
  hostPathAllowed := false
  privilegedAllowed := false
  usernsEnabled := true
  seccompProfile := "RuntimeDefault"
  source :=
    "Kubernetes Pod Security Standards (Restricted) + OCI Runtime Spec；\
     键名见 strictConfigItems，来源 https://kubernetes.io/docs/concepts/security/pod-security-standards/"

/-- 严格基线 capability 侧：初始无显式能力，可授予域被限到资源 1 的 read/write/admin。 -/
def strictCap : CapabilityConfig where
  name := "strictBaseline.cap"
  initialCaps := strictInitialCaps
  grantUniverse := defaultCapUniverse
  grantPolicy := fun _ _ c => c ∈ defaultCapUniverse
  ambientCaps := fun _ => []
  maxCaps := 4
  dropAll := true
  privileged := false
  addedCaps := []
  source :=
    "Kubernetes Pod Security Standards (Restricted)：capabilities.drop=[ALL]；\
     Linux capabilities(7) https://man7.org/linux/man-pages/man7/capabilities.7.html"

/-- 严格基线快照（`strictBaseline.iso` / `strictBaseline.cap`）。 -/
def strictBaseline : ContainerSnapshot where
  name := "strictBaseline"
  description :=
    "严格基线：non-root 进程（uid 1000）、capabilities.drop=[ALL]、只读根文件系统、\
     无 hostPath 挂载、seccompProfile=RuntimeDefault、user namespace 开启"
  iso := strictIso
  cap := strictCap

/-- 严格基线的配置键清单（Kubernetes `securityContext` / OCI Runtime Spec 定位）。 -/
def strictConfigItems : List SecarchCore.ConfigItem :=
  [ { key := "securityContext.runAsNonRoot"
      value := "true"
      source := "https://kubernetes.io/docs/tasks/configure-pod-container/security-context/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.runAsNonRoot}'"
      required := true }
  , { key := "securityContext.privileged"
      value := "false"
      source := "https://kubernetes.io/docs/concepts/security/pod-security-standards/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.privileged}'"
      required := true }
  , { key := "securityContext.allowPrivilegeEscalation"
      value := "false"
      source := "https://kubernetes.io/docs/concepts/security/pod-security-standards/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.allowPrivilegeEscalation}'"
      required := true }
  , { key := "securityContext.capabilities.drop"
      value := "[\"ALL\"]"
      source := "https://kubernetes.io/docs/concepts/security/pod-security-standards/（verified）；capabilities(7) https://man7.org/linux/man-pages/man7/capabilities.7.html"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.capabilities.drop}'"
      required := true }
  , { key := "securityContext.capabilities.add"
      value := "[]"
      source := "https://github.com/opencontainers/runtime-spec/blob/main/config-linux.md#capabilities（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.capabilities.add}'"
      required := true }
  , { key := "securityContext.readOnlyRootFilesystem"
      value := "true"
      source := "https://kubernetes.io/docs/concepts/security/pod-security-standards/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.readOnlyRootFilesystem}'"
      required := true }
  , { key := "securityContext.seccompProfile.type"
      value := "RuntimeDefault"
      source := "https://kubernetes.io/docs/tutorials/security/seccomp/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.securityContext.seccompProfile.type}'"
      required := true }
  , { key := "spec.volumes[*].hostPath"
      value := "未使用（无 hostPath 卷）"
      source := "https://kubernetes.io/docs/concepts/security/pod-security-standards/（verified）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.volumes[*].hostPath}' | wc -c"
      required := true }
  , { key := "spec.hostUsers"
      value := "false"
      source := "https://kubernetes.io/docs/concepts/workloads/pods/user-namespaces/（draft（待核实）：hostUsers 的 GA 版本与默认值）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.hostUsers}'"
      required := false }
  , { key := "linux.namespaces"
      value := "[\"pid\",\"network\",\"mount\",\"ipc\",\"uts\",\"user\"]"
      source := "https://github.com/opencontainers/runtime-spec/blob/main/config-linux.md#namespaces（verified）"
      check := "jq '.linux.namespaces' config.json"
      required := true } ]

/-! ## 3. 宽松遗留快照（反例） -/

/-- 宽松遗留：租户映射抹平、共享面全开、读写策略全放行。 -/
def laxIso : IsolationConfig where
  name := "laxLegacy.iso"
  tenantOf := fun _ => 0
  ownerOf := fun _ => 0
  shared := fun _ => true
  shareAllow := fun _ _ => true
  allowRead := fun _ _ => true
  allowWrite := fun _ _ => true
  domain := fun _ => [{ id := 1 }, { id := 2 }, { id := 3 }, { id := 4 }]
  hostPathAllowed := true
  privilegedAllowed := true
  usernsEnabled := false
  seccompProfile := "Unconfined"
  source := "遗留宽松部署反例（README 中说明，不作为推荐配置）"

/-- 宽松遗留 capability 侧：显式 admin 能力 + 环境 admin 能力，授予策略恒真。 -/
def laxCap : CapabilityConfig where
  name := "laxLegacy.cap"
  initialCaps := fun p => if p = 1 then
      [SecarchCapability.Capability.admin 1, SecarchCapability.Capability.admin 2]
    else []
  grantUniverse :=
    [SecarchCapability.Capability.read 1, SecarchCapability.Capability.write 1,
     SecarchCapability.Capability.admin 1, SecarchCapability.Capability.read 2,
     SecarchCapability.Capability.write 2, SecarchCapability.Capability.admin 2]
  grantPolicy := fun _ _ _ => True
  ambientCaps := fun p => if p = 1 then [SecarchCapability.Capability.admin 1] else []
  maxCaps := 100
  dropAll := false
  privileged := true
  addedCaps := ["NET_ADMIN", "SYS_ADMIN"]
  source := "遗留宽松部署反例（privileged + capabilities.add）；仅用于判别性/必要性反例"

/-- 宽松遗留快照（`laxLegacy.iso` / `laxLegacy.cap`），用于反例。 -/
def laxLegacy : ContainerSnapshot where
  name := "laxLegacy"
  description :=
    "宽松遗留：privileged: true、hostPath 挂载、capabilities.add=[NET_ADMIN,SYS_ADMIN]、\
     seccompProfile=Unconfined、hostUsers: true、无 user namespace"
  iso := laxIso
  cap := laxCap

/-- 宽松遗留的配置键清单（逐字段标注与严格基线的偏离）。 -/
def laxConfigItems : List SecarchCore.ConfigItem :=
  [ { key := "securityContext.privileged"
      value := "true"
      source := "遗留反例（违反 https://kubernetes.io/docs/concepts/security/pod-security-standards/ Restricted）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.privileged}'"
      required := true }
  , { key := "securityContext.capabilities.drop"
      value := "[]（未 drop ALL）"
      source := "遗留反例；capabilities(7) https://man7.org/linux/man-pages/man7/capabilities.7.html"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.capabilities.drop}'"
      required := true }
  , { key := "securityContext.capabilities.add"
      value := "[\"NET_ADMIN\",\"SYS_ADMIN\"]"
      source := "遗留反例；capabilities(7) https://man7.org/linux/man-pages/man7/capabilities.7.html"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.capabilities.add}'"
      required := true }
  , { key := "securityContext.readOnlyRootFilesystem"
      value := "false"
      source := "遗留反例"
      check := "kubectl get pod <name> -o jsonpath='{.spec.containers[*].securityContext.readOnlyRootFilesystem}'"
      required := true }
  , { key := "securityContext.seccompProfile.type"
      value := "Unconfined"
      source := "遗留反例（违反 PSS Restricted）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.securityContext.seccompProfile.type}'"
      required := true }
  , { key := "spec.volumes[*].hostPath"
      value := "[\"/var/run/docker.sock\",\"/\"]"
      source := "遗留反例；Kubernetes hostPath 卷文档 https://kubernetes.io/docs/concepts/storage/volumes/#hostpath"
      check := "kubectl get pod <name> -o jsonpath='{.spec.volumes[*].hostPath}'"
      required := true }
  , { key := "spec.hostNetwork"
      value := "true"
      source := "遗留反例；https://kubernetes.io/docs/concepts/services-networking/network-policies/（draft（待核实）：hostNetwork 的网络策略覆盖范围）"
      check := "kubectl get pod <name> -o jsonpath='{.spec.hostNetwork}'"
      required := true }
  , { key := "spec.hostUsers"
      value := "true（无 user namespace）"
      source := "遗留反例；https://kubernetes.io/docs/concepts/workloads/pods/user-namespaces/（draft（待核实））"
      check := "kubectl get pod <name> -o jsonpath='{.spec.hostUsers}'"
      required := true } ]

/-! ## 4. 组件定位与版本约束（版本门槛唯一事实源：版本矩阵 verified 行） -/

/-- 容器运行时组件定位（公开标准；实现漏洞不在模型内）。 -/
def containerComponent : SecarchCore.Component where
  name := "container-runtime"
  spec := "Kubernetes securityContext + OCI Runtime Spec（config.json）"
  upstream := "https://github.com/opencontainers/runtime-spec"
  version := "示例基线：runc ≥ 1.0.0-rc4、containerd ≥ 1.4（矩阵 verified 行）"
  commit := ""
  license := "Apache-2.0"

/-- 宿主 Linux 内核组件定位（能力门槛由版本矩阵 verified 行给出）。 -/
def linuxComponent : SecarchCore.Component where
  name := "linux-kernel"
  spec := "Linux namespaces / cgroups / seccomp / capabilities / BPF LSM"
  upstream := "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git"
  version := "≥ 5.7（linux.bpf-lsm verified 行）"
  commit := ""
  license := "GPL-2.0"

/-- runc 组件定位。 -/
def runcComponent : SecarchCore.Component where
  name := "runc"
  spec := "OCI Runtime Spec 参考实现"
  upstream := "https://github.com/opencontainers/runc"
  version := "≥ 1.0.0-rc4（runtime.runc-rootless verified 行）"
  commit := ""
  license := "Apache-2.0"

/-- 适配器的版本约束清单（只引用版本矩阵 verified 行，不引用 draft 行）。 -/
def versionConstraints : List SecarchCore.VersionConstraint :=
  [ { component := "linux-kernel"
      kind := .range
      ref := ">= 5.7"
      min := "5.7"
      max := ""
      note := "A-VER-linux-：版本矩阵 linux.bpf-lsm verified 行（矩阵纠正为 5.7）" }
  , { component := "runc"
      kind := .range
      ref := ">= 1.0.0-rc4"
      min := "1.0.0-rc4"
      max := ""
      note := "A-VER-runc：版本矩阵 runtime.runc-rootless verified 行" } ]

/-! ## 5. 快照与模型的对接引理（结构等式，供 `ConfigMatches` 使用） -/

/-- 严格基线隔离侧投影就是模型中的策略函数（按定义相等）。 -/
theorem strictBaseline_iso_toTheory :
    strictBaseline.iso.toTheory =
      ({ tenantOf := tenantOfPrincipal
         ownerOf := ownerOfResource
         shared := resourceShared
         shareAllow := shareAllowed
         allowRead := readAllowed
         allowWrite := writeAllowed
         domain := principalDomain } : SecarchIsolation.Config) :=
  rfl

/-- 严格基线 capability 侧初始能力就是模型初态的显式能力。 -/
theorem strictBaseline_cap_initialCaps :
    strictBaseline.cap.toTheory.initialCaps = strictInitialCaps :=
  rfl

end SecarchAdapterContainer