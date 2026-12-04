import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景二：K8s/Docker 误配置与容器逃逸

把 PodSpec 中与逃逸强相关的字段抽出来，定义 `Escapable`；
AdmissionPolicy 定义 `Compliant`；证明"严格策略接受的 Pod 不可逃逸"。

注意：这是**相对模型**的结论。模型外的字段、kubelet/CRI/runc 实现、
内核漏洞都不在证明范围内。
-/

structure PodSpec where
  privileged : Bool := false
  hostPID : Bool := false
  hostNetwork : Bool := false
  hostPath : Bool := false
  dockerSocket : Bool := false
  seccompUnconfined : Bool := false
  runAsRoot : Bool := false
  writableRootfs : Bool := false
  addedCaps : List String := []
deriving Repr, DecidableEq

/-- 模型内的逃逸面。示例向量见 `assets/vectors/k8s-escape.yaml`。 -/
def Escapable (p : PodSpec) : Prop :=
  p.privileged = true ∨ p.hostPID = true ∨ p.hostNetwork = true ∨
  p.hostPath = true ∨ p.dockerSocket = true ∨ p.seccompUnconfined = true ∨
  "CAP_SYS_ADMIN" ∈ p.addedCaps

structure PodPolicy where
  allowPrivileged : Bool := false
  allowHostPID : Bool := false
  allowHostNetwork : Bool := false
  allowHostPath : Bool := false
  allowDockerSocket : Bool := false
  allowUnconfinedSeccomp : Bool := false
  allowSysAdmin : Bool := false
deriving Repr, DecidableEq

def Compliant (pol : PodPolicy) (p : PodSpec) : Prop :=
  (p.privileged = true → pol.allowPrivileged = true) ∧
  (p.hostPID = true → pol.allowHostPID = true) ∧
  (p.hostNetwork = true → pol.allowHostNetwork = true) ∧
  (p.hostPath = true → pol.allowHostPath = true) ∧
  (p.dockerSocket = true → pol.allowDockerSocket = true) ∧
  (p.seccompUnconfined = true → pol.allowUnconfinedSeccomp = true) ∧
  ("CAP_SYS_ADMIN" ∈ p.addedCaps → pol.allowSysAdmin = true)

/-- 严格基线：以上逃逸面全部禁止。 -/
def strictPolicy : PodPolicy := {}

/-- 核心定理：严格策略接受的 Pod，在模型内不可逃逸。 -/
theorem strict_compliant_not_escapable {p : PodSpec}
    (h : Compliant strictPolicy p) : ¬ Escapable p := by
  intro he
  simp [Compliant, strictPolicy] at h
  rcases he with h1 | h2 | h3 | h4 | h5 | h6 | h7 <;> simp_all

/-! ### 非空虚与区分力 -/

/-- 非空虚：默认 Pod 满足严格策略，说明"通过准入"是可达状态。 -/
theorem strict_witness : ∃ p : PodSpec, Compliant strictPolicy p :=
  ⟨{}, by simp [Compliant, strictPolicy]⟩

/-- 模型有区分力：只放开 privileged 一项，就可放行一个可逃逸的 Pod。 -/
def laxPolicy : PodPolicy := { strictPolicy with allowPrivileged := true }

theorem lax_admits_escape : ∃ p : PodSpec, Compliant laxPolicy p ∧ Escapable p :=
  ⟨{ privileged := true }, by simp [Compliant, laxPolicy, strictPolicy, Escapable]⟩

/-- 反例侧：`Escapable` 非空，模型不是靠空谓词取胜。 -/
theorem privileged_escapable : Escapable { privileged := true } := by
  simp [Escapable]

end SecurityArch
