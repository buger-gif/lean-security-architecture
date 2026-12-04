/-
  SecarchAdapterK8s.Compat
  ========================

  Kubernetes 适配器的**能力→最低版本门槛**（SPEC §8）。门槛值全部取自
  `references/open-source-version-matrix.md` 的 **verified 行**（核实日期
  2026-12-04）；draft 行（如 `linux.cgroup-v2`、`linux.ebpf-stable`）不写入
  本文件，只在 README 的「待核实」行出现。

  `check` 字段是可以直接执行的公开命令（区分度：dry-run / 只读查询），
  `fallback` 与 `blocked` 给出降级或阻断语义，`note` 说明来源与边界。
  三态裁决复用 `SecarchCore.Capability.verdict` / `Verdict.and` / `overall`：
  - `applicable`：全部能力可用；
  - `degraded`：可选能力缺失但有已证降级路径；
  - `noGo`：阻断性能力缺失（默认拒绝网络隔离或最小权限前提不成立）。

  注意：本文件不 `import` 理论包——版本门槛与模型定理无关，属于部署选择；
  条目通过 `Pack.lean` 的 `components` / `versions` 字段与运行前提
  `A-VER-kubernetes` 关联。
-/
import SecarchAdapterK8s.Standard
import SecarchCore.Compat

namespace SecarchAdapterK8s

/-- 能力门槛记录（复用核心包的 `Capability`，字段：id/component/minVersion/check/fallback/blocked/note）。 -/
abbrev Capability := SecarchCore.Capability

/-- `k8s.networkpolicy`：NetworkPolicy API 是隔离侧默认拒绝的网络前提。 -/
def networkPolicyCapability : Capability where
  id := "k8s.networkpolicy"
  component := "kubernetes"
  minVersion := "v1.7"
  check :=
    "kubectl version --output=yaml && kubectl explain networkpolicy && kubectl get networkpolicy -A"
  fallback := "无降级：可用 CNI 侧策略替代并逐条登记策略差异"
  blocked := true
  note :=
    "版本矩阵 verified 行（CHANGELOG-1.7）；CNI 实现不在模型内（A-TCB-apiserver）。"

/-- `k8s.rbac`：RBAC 是最小权限/授权策略前提。 -/
def rbacCapability : Capability where
  id := "k8s.rbac"
  component := "kubernetes"
  minVersion := "v1.8"
  check := "kubectl auth can-i list pods --as=system:serviceaccount:default:default && kubectl get clusterroles"
  fallback := "无降级：最小权限前提不成立时结论不得作为已证明证据"
  blocked := true
  note := "版本矩阵 verified 行（CHANGELOG-1.8）；RBAC 聚合规则展开不在模型内。"

/-- `k8s.audit`：审计用于可追溯性附加结论，非隔离/中介不变量前提。 -/
def auditCapability : Capability where
  id := "k8s.audit"
  component := "kubernetes"
  minVersion := "v1.8"
  check :=
    "kubectl get --raw /apis/audit.k8s.io && kubectl get pods -n kube-system -o yaml | grep -- '--audit-policy-file'"
  fallback := "补采 API server 审计日志，可追溯性结论降级"
  blocked := false
  note := "版本矩阵 verified 行（CHANGELOG-1.8，audit.k8s.io beta；v1 GA 版本 README 标待核实）。"

/-- `k8s.psa`：Pod Security Admission 是受限基线的默认拒绝前提。 -/
def psaCapability : Capability where
  id := "k8s.psa"
  component := "kubernetes"
  minVersion := "v1.25"
  check :=
    "kubectl get ns <ns> -o yaml | grep pod-security.kubernetes.io/enforce && kubectl label ns <ns> pod-security.kubernetes.io/enforce=restricted --dry-run=server -o name"
  fallback := "回退 PSP/OPA 准入并登记覆盖缺口（不得声称等价）"
  blocked := true
  note := "版本矩阵 verified 行（PSA v1.25 Stable）；PSP 于 v1.25 移除，旧基线不得用于新方案。"

/-- `k8s.psp-removed`：确认旧 PodSecurityPolicy 已移除（避免旧基线误用）。 -/
def pspRemovedCapability : Capability where
  id := "k8s.psp-removed"
  component := "kubernetes"
  minVersion := "v1.25"
  check := "kubectl get psp; kubectl api-resources --api-group=policy"
  fallback := "低于 v1.25 时判为旧基线：不得用于新方案，先做 PSA 迁移"
  blocked := false
  note := "版本矩阵 verified 行（CHANGELOG-1.25，PSP 移除）。"

/-- `k8s.seccomp-default`：seccompDefault 是运行时收紧的可选加固。 -/
def seccompDefaultCapability : Capability where
  id := "k8s.seccomp-default"
  component := "kubernetes"
  minVersion := "v1.27"
  check :=
    "kubectl get --raw /api/v1/nodes/<node>/proxy/configz | grep seccompDefault && kubectl get pods -A -o yaml | grep -c 'seccompProfile:'"
  fallback := "Pod spec 显式 seccompProfile: RuntimeDefault 补偿"
  blocked := false
  note := "版本矩阵 verified 行（alpha v1.22 / beta v1.25 / GA v1.27，以 v1.27 为门槛）。"

/-- `k8s.userns`：user namespaces 是可选的内核级加固。 -/
def usernsCapability : Capability where
  id := "k8s.userns"
  component := "kubernetes"
  minVersion := "v1.36"
  check :=
    "kubectl version --output=yaml && kubectl get --raw /metrics | grep UserNamespacesSupport && kubectl get pod <pod> -o jsonpath='{.spec.hostUsers}'"
  fallback := "回退节点级 userns 并降等级；不满足时仅使用受限基线其余项"
  blocked := false
  note := "版本矩阵 verified 行（首次可用 v1.28，Stable v1.36）；Pod `spec.hostUsers: false` 冒烟检查。"

/-- `linux.seccomp-notify`：seccomp 用户通知（运行时监控/阻断可选）。 -/
def seccompNotifyCapability : Capability where
  id := "linux.seccomp-notify"
  component := "linux"
  minVersion := "5.0"
  check :=
    "uname -r && grep -q SECCOMP_FILTER_FLAG_NEW_LISTENER /usr/include/linux/seccomp.h"
  fallback := "静态 seccomp profile 降级并登记（结论等级下调）"
  blocked := false
  note := "版本矩阵 verified 行（seccomp(2) user notification，Linux 5.0）；内核漏洞不在模型内。"

/-- 本适配器引用的全部能力门槛（只有 verified 行；draft 行不进入 Lean）。 -/
def capabilities : List Capability :=
  [ networkPolicyCapability
  , rbacCapability
  , auditCapability
  , psaCapability
  , pspRemovedCapability
  , seccompDefaultCapability
  , usernsCapability
  , seccompNotifyCapability ]

/-- 全部能力可用（理想部署的检查结果）。 -/
def allChecksPass : String → Bool := fun _ => true

/-- 可选能力 `k8s.userns` 不满足（其余满足）。 -/
def usernsUnsupported : String → Bool := fun id => id != "k8s.userns"

/-- 阻断性能力 `k8s.networkpolicy` 不满足（其余满足）。 -/
def networkPolicyMissing : String → Bool := fun id => id != "k8s.networkpolicy"

/-! ## 三态裁决示例（`overall`） -/

/-- 全部检查通过：整体裁决为 applicable。 -/
theorem compat_applicable_example :
    SecarchCore.overall capabilities allChecksPass = .applicable := by
  decide

/-- 仅可选能力（user namespaces）缺失：整体裁决为 degraded（有降级路径）。 -/
theorem compat_degraded_example :
    SecarchCore.overall capabilities usernsUnsupported = .degraded := by
  decide

/-- 阻断性能力（NetworkPolicy）缺失：整体裁决为 noGo。 -/
theorem compat_noGo_example :
    SecarchCore.overall capabilities networkPolicyMissing = .noGo := by
  apply SecarchCore.noGo_of_mem (caps := capabilities) (ok := networkPolicyMissing)
    (c := networkPolicyCapability)
  · simp [capabilities]
  · decide

end SecarchAdapterK8s