/-!
# 场景：Kubernetes 准入控制（K8s admission）

这个模块把 `Contract.lean` 的"默认拒绝 + 非空虚"方法用到 K8s 准入这一场景：
用 6 个已知的容器逃逸向量建模 Pod 安全上下文，证明 **strict 策略放行的 Pod
不可能启用任何一个 modeled 逃逸向量**，而 lax 策略确实放行一个可逃逸的 Pod。

## 模型边界（必须和定理一起读）

* 只建模 6 个向量：`privileged`、`hostIPC`、`hostPID`、`hostNetwork`、
  `hostPathRoot`、`runAsRoot`，对应 `EscapeVector` 的 6 个构造子；
* `assets/vectors/k8s-escape.yaml` 里另外 12 条向量**不建模**（如 seccomp 缺失、
  capabilities 过宽、hostPort、服务账号令牌、内核 CVE、镜像供应链等），
  它们要么依赖运行时/集群状态，要么无法在准入层判定，见该文件与 method.md 的模型边界；
* **定理不证明"集群安全"**：它只说明"strict 策略 → 不含 modeled 向量"，
  放行后 Pod 的运行时行为、镜像内容、内核漏洞、RBAC、网络策略都不在本模型内；
* 真实生效还依赖：准入控制器确实接入了 API server、策略未被旁路、Pod 不直接创建等
  组织/平台前置条件（见假设账本）。

## 6 个 modeled 向量与策略语义

* strict = 只放行 6 个字段全部安全的 Pod（等价于"默认拒绝"）；
* lax = 放行一切（用于展示"策略确实可区分"，不是推荐配置）。
-/

namespace SecurityArch.Scenarios.K8sAdmission

/-! ## 1. 逃逸向量 -/

/-- 6 个 modeled 逃逸向量。构造子名与 `assets/vectors/k8s-escape.yaml` 的
`modeled_by` 字段一一对应（`EscapeVector.privileged` 等）。 -/
inductive EscapeVector where
  | privileged
  | hostIPC
  | hostPID
  | hostNetwork
  | hostPathRoot
  | runAsRoot
deriving Repr, DecidableEq

/-! ## 2. Pod 安全上下文（只保留 6 个字段） -/

/-- Pod 的安全相关字段。只保留可被准入策略判定的 6 个布尔字段。 -/
structure Pod where
  privileged : Bool
  hostIPC : Bool
  hostPID : Bool
  hostNetwork : Bool
  hostPathRoot : Bool
  runAsRoot : Bool
deriving Repr, DecidableEq

/-- 全字段安全的 Pod（strict 策略应当放行它，见 `strict_witness`）。 -/
def safePod : Pod where
  privileged := false
  hostIPC := false
  hostPID := false
  hostNetwork := false
  hostPathRoot := false
  runAsRoot := false

/-- 某个逃逸向量在 Pod 上被启用。 -/
def vectorEnabled : EscapeVector → Pod → Bool
  | .privileged, p => p.privileged
  | .hostIPC, p => p.hostIPC
  | .hostPID, p => p.hostPID
  | .hostNetwork, p => p.hostNetwork
  | .hostPathRoot, p => p.hostPathRoot
  | .runAsRoot, p => p.runAsRoot

/-- 打开某个向量、其余字段保持安全的 Pod：用于反例与非空虚证明。 -/
def podOfVector : EscapeVector → Pod
  | .privileged => { safePod with privileged := true }
  | .hostIPC => { safePod with hostIPC := true }
  | .hostPID => { safePod with hostPID := true }
  | .hostNetwork => { safePod with hostNetwork := true }
  | .hostPathRoot => { safePod with hostPathRoot := true }
  | .runAsRoot => { safePod with runAsRoot := true }

/-- "可能逃逸"（模型内）：至少启用一个 modeled 向量。 -/
def Escapable (p : Pod) : Prop :=
  p.privileged = true ∨ p.hostIPC = true ∨ p.hostPID = true ∨
    p.hostNetwork = true ∨ p.hostPathRoot = true ∨ p.runAsRoot = true

/-! ## 3. 策略 -/

/-- 准入策略：strict（默认拒绝，只放行全字段安全的 Pod）或 lax（全部放行）。 -/
inductive Policy where
  | strict
  | lax
deriving Repr, DecidableEq

/-- 策略是否放行 Pod。strict 要求 6 个字段全部为 `false`；lax 无条件放行。 -/
def Admits : Policy → Pod → Prop
  | .strict, p =>
      p.privileged = false ∧ p.hostIPC = false ∧ p.hostPID = false ∧
        p.hostNetwork = false ∧ p.hostPathRoot = false ∧ p.runAsRoot = false
  | .lax, _ => True

/-! ## 4. 主定理 -/

/-- strict 策略与 modeled 逃逸互斥：strict 放行的 Pod 不可能是可逃逸的。 -/
theorem strict_no_escape {p : Pod} (h : Admits .strict p) : ¬ Escapable p := by
  rintro (hp | hi | hpid | hn | hpath | hroot)
  · exact Bool.noConfusion (h.1.symm.trans hp)
  · exact Bool.noConfusion (h.2.1.symm.trans hi)
  · exact Bool.noConfusion (h.2.2.1.symm.trans hpid)
  · exact Bool.noConfusion (h.2.2.2.1.symm.trans hn)
  · exact Bool.noConfusion (h.2.2.2.2.1.symm.trans hpath)
  · exact Bool.noConfusion (h.2.2.2.2.2.symm.trans hroot)

/-- strict 策略放行的 Pod 不启用任何一个 modeled 向量（逐向量版本）。 -/
theorem strict_not_enabled {p : Pod} (h : Admits .strict p) (v : EscapeVector) :
    vectorEnabled v p = false := by
  cases v with
  | privileged => exact h.1
  | hostIPC => exact h.2.1
  | hostPID => exact h.2.2.1
  | hostNetwork => exact h.2.2.2.1
  | hostPathRoot => exact h.2.2.2.2.1
  | runAsRoot => exact h.2.2.2.2.2

/-- strict 策略同时挡住全部 6 个 modeled 向量。 -/
theorem strict_blocks_all_modeled_vectors (v : EscapeVector) :
    ¬ Admits .strict (podOfVector v) := by
  intro h
  have hfalse : vectorEnabled v (podOfVector v) = false := strict_not_enabled h v
  have htrue : vectorEnabled v (podOfVector v) = true := by
    cases v <;> rfl
  rw [htrue] at hfalse
  exact Bool.noConfusion hfalse

/-- 非空虚：strict 策略确实放行一个 Pod（不是"什么都拒绝"的空策略）。 -/
theorem strict_witness : ∃ p, Admits .strict p :=
  ⟨safePod, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 严格与宽松策略可区分：lax 放行一个可逃逸的 Pod。 -/
theorem lax_admits_escape : ∃ p, Admits .lax p ∧ Escapable p :=
  ⟨podOfVector .privileged, trivial, Or.inl rfl⟩

/-- 两个策略对同一 Pod 的判定确实不同（strict 拒绝、lax 放行）。 -/
theorem policies_distinguishable :
    ¬ Admits .strict (podOfVector .privileged) ∧ Admits .lax (podOfVector .privileged) :=
  ⟨strict_blocks_all_modeled_vectors .privileged, trivial⟩

/-- 推论：strict 策略放行的 Pod 与 lax 可放行的可逃逸 Pod 不相交。 -/
theorem strict_lax_disjoint {p : Pod} (hs : Admits .strict p) (_hl : Admits .lax p) :
    ¬ Escapable p :=
  strict_no_escape hs

end SecurityArch.Scenarios.K8sAdmission