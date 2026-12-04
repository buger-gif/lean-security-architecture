/-
  SecarchAdapterK8s.Snapshot
  Kubernetes 集群安全配置快照（公开 API 字段的抽象记录）。

  本文件只定义配置字面量与到两个理论 Config 的投影，不连接真实集群。
  字段注释给出对应的真实 API 字段名，便于审计时逐项对照。
-/
import SecarchAdapterK8s.Model

namespace SecarchAdapterK8s

/-- Kubernetes 集群安全配置快照。

    每个字段对应一个公开的 Kubernetes API 字段或对象；`source` 约定见 README
    的「选型判断表」与「配置清单」。快照是纯数据，不含任何真实集群信息。 -/
structure ClusterSnapshot where
  /-- 快照名称（仅用于标识样例，不对应真实集群）。 -/
  clusterName : String
  /-- Namespace 的 Pod Security Admission 级别注解
      `pod-security.kubernetes.io/enforce` 的取值（`restricted`/`baseline`/`privileged`）。 -/
  psaEnforce : String
  /-- 是否为默认拒绝的 NetworkPolicy：`spec.podSelector: {}` 且
      `spec.policyTypes: [Ingress, Egress]`。 -/
  networkPolicyDefaultDeny : Bool
  /-- NetworkPolicy 的 `spec.policyTypes` 取值。 -/
  networkPolicyTypes : List String
  /-- RBAC 是否最小权限：无 `cluster-admin` 绑定，Role 只授予所需 verbs/resources。 -/
  rbacLeastPrivilege : Bool
  /-- ServiceAccount/Pod 的 `automountServiceAccountToken`（true 表示自动挂载 token）。 -/
  serviceAccountTokenAutomount : Bool
  /-- `seccompProfile.type` 要求（`RuntimeDefault`/`Localhost`/`Unconfined`）。 -/
  seccompProfile : String
  /-- 是否启用命名空间级租户边界（每租户独立 Namespace + tenant 标签）。 -/
  namespaceBoundary : Bool
  /-- 租户标签键（例如 `secarch.example/tenant`）；仅作抽象标识。 -/
  tenantLabelKey : String
  /-- ValidatingAdmissionPolicy/Webhook 是否启用（admission 作为 PEP）。 -/
  admissionPepEnabled : Bool
  /-- admission 对无匹配策略的请求是否默认拒绝
      （ValidatingAdmissionPolicy `failurePolicy: Fail` + default deny 策略）。 -/
  admissionDefaultDeny : Bool
  /-- admission 是否拒绝 `securityContext.privileged: true`。 -/
  denyPrivileged : Bool
  /-- admission 是否拒绝 `hostPath` 卷。 -/
  denyHostPath : Bool
  /-- admission 是否拒绝 `hostNetwork: true`。 -/
  denyHostNetwork : Bool
  /-- 已安装的 admission 策略对象名称（用于文档对照，不参与定理）。 -/
  admissionPolicies : List String
  deriving Repr, DecidableEq

namespace ClusterSnapshot

/-- 快照到隔离理论 Config 的投影。

    - `tenantOf`/`ownerOf`/`domain`：命名空间边界与租户标签导出的主体/资源归属；
    - `shared`/`shareAllow`：受控共享面（只读共享资源）；
    - `allowRead`/`allowWrite`：在默认拒绝 NetworkPolicy 之上叠加的租户内读写策略；
      没有默认拒绝 NetworkPolicy 时，`allowRead`/`allowWrite` 退化为恒允许
      （这正是 `laxBaseline` 反例的来源）。 -/
def toIsolationConfig (s : ClusterSnapshot) : SecarchIsolation.Config where
  tenantOf := tenantOfPrincipal
  ownerOf := resourceOwner
  shared := fun r => isSharedResource r
  shareAllow := fun p r => shareAllowFor p r
  allowRead := fun p r => isoPolicy p r || !s.networkPolicyDefaultDeny
  allowWrite := fun p r => isoWritePolicy p r || !s.networkPolicyDefaultDeny
  domain := domainOf

/-- 快照到策略执行理论 Config 的投影：admission 策略集合（PDP 规则）、
    默认拒绝、PEP 是否启用。 -/
def toMediationConfig (s : ClusterSnapshot) : SecarchMediation.Config where
  pdpPolicy :=
    admissionPolicy s.denyPrivileged s.denyHostPath s.denyHostNetwork
      s.admissionDefaultDeny
  defaultDeny := s.admissionDefaultDeny
  pepEnabled := s.admissionPepEnabled

/-- 快照是否满足 restricted 基线的全部安全开关（仅供文档与自检，不参与定理）。 -/
def isRestricted (s : ClusterSnapshot) : Bool :=
  s.psaEnforce == "restricted" &&
    s.networkPolicyDefaultDeny &&
    s.rbacLeastPrivilege &&
    !s.serviceAccountTokenAutomount &&
    (s.seccompProfile == "RuntimeDefault") &&
    s.namespaceBoundary &&
    s.admissionPepEnabled &&
    s.admissionDefaultDeny &&
    s.denyPrivileged &&
    s.denyHostPath &&
    s.denyHostNetwork

end ClusterSnapshot

/-! ## 配置样例 1：`restrictedBaseline`（收紧基线）

    对应公开 API 的收紧配置：PSA restricted、NetworkPolicy 默认拒绝（Ingress+Egress）、
    RBAC 最小权限、ServiceAccount 不自动挂载 token、seccomp RuntimeDefault、
    admission 拒绝 privileged/hostPath/hostNetwork 且默认拒绝。 -/

/-- 收紧基线：本适配器主张「可证明的配置」对应的快照。 -/
def restrictedBaseline : ClusterSnapshot where
  clusterName := "k8s-restricted-baseline"
  psaEnforce := "restricted"
  networkPolicyDefaultDeny := true
  networkPolicyTypes := ["Ingress", "Egress"]
  rbacLeastPrivilege := true
  serviceAccountTokenAutomount := false
  seccompProfile := "RuntimeDefault"
  namespaceBoundary := true
  tenantLabelKey := "secarch.example/tenant"
  admissionPepEnabled := true
  admissionDefaultDeny := true
  denyPrivileged := true
  denyHostPath := true
  denyHostNetwork := true
  admissionPolicies := ["deny-privileged", "deny-hostpath", "deny-hostnetwork"]

/-! ## 配置样例 2：`laxBaseline`（宽松基线，用于反例）

    对应公开 API 的宽松配置：PSA privileged、没有 NetworkPolicy、
    RBAC 非最小权限、ServiceAccount 自动挂载 token、admission 未启用。
    该样例用于 `ConfigMatches` 的不匹配反例与覆盖面讨论。 -/

/-- 宽松基线：不满足两个理论 Config 的契约，是反例来源。 -/
def laxBaseline : ClusterSnapshot where
  clusterName := "k8s-lax-baseline"
  psaEnforce := "privileged"
  networkPolicyDefaultDeny := false
  networkPolicyTypes := []
  rbacLeastPrivilege := false
  serviceAccountTokenAutomount := true
  seccompProfile := "Unconfined"
  namespaceBoundary := false
  tenantLabelKey := ""
  admissionPepEnabled := false
  admissionDefaultDeny := false
  denyPrivileged := false
  denyHostPath := false
  denyHostNetwork := false
  admissionPolicies := []

/-- 收紧基线满足 snapshot 自检（供 README/复核使用）。 -/
theorem restrictedBaseline_isRestricted : restrictedBaseline.isRestricted = true := by
  decide

/-- 宽松基线不满足 snapshot 自检。 -/
theorem laxBaseline_not_restricted : laxBaseline.isRestricted = false := by
  decide

end SecarchAdapterK8s