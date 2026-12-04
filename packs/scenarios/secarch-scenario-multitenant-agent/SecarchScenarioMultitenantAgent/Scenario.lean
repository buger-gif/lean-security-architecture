import SecarchScenarioMultitenantAgent.Coverage
import SecarchAdapterK8s.Theorems
import SecarchAdapterK8s.ConfigMatches
import SecarchAdapterK8s.Companions
import SecarchAdapterContainer.Theorems
import SecarchAdapterContainer.ConfigMatches

/-!
# Scenario — 多租户 agent 平台端到端定理

本文件把两个适配器的实例化定理组合成场景结论。结论全部保持「攻击闭包形状」：

    Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init I

即：在**场景威胁模型 `tm` 的全部 10 类攻击**下，从场景初始状态出发的可达状态
仍满足隔离 / 策略执行 / 能力性质。

## 两层结论

1. **场景级组合定理**（`scenario_multitenant_*`，11 条）：结论作用在组合状态
   的某个投影上（`s.k8s` 或 `s.container`），前提只需对应机制的
   `MechanismCorrect`；配置匹配由 `restrictedBaseline` / `strictBaseline`
   常量给出。证明用适配器理论包的初态/单步保持引理，并显式处理「另一侧事件
   冻结本侧状态」与「另一侧机制不改本侧账本」的框架条件。
2. **适配器实例化重包装**（`scenario_multitenant_*_instantiated`，12 条）：
   直接套用 `SecarchAdapterK8s.*_instantiated` 与
   `SecarchAdapterContainer.*_instantiated`，把 `hMech` / `hCover` 原样保留为
   定理前提（这是把适配器定理提升到场景包的推荐形状）。

## 攻击闭包的分解

`attack_shape` 是组合的关键引理：任何场景攻击（`tm` 中某向量的攻击迁移）只能
是以下 5 种形状之一：

* k8s `readObs`（跨租户读 / NetworkPolicy 绕过）；
* k8s `writeObs`（跨租户写）；
* k8s `createPod`（admission 绕过 / PEP 旁路）；
* k8s `admissionCheck`（未映射请求类 / 资源上界）；
* 容器迁移（hostPath 逃逸 / 网络横向 / 资源上界 / 能力放大）。

于是每条性质只需对 5 个形状做保持论证：k8s 观察事件冻结 k8s 状态、
策略执行事件不改隔离矩阵、容器事件冻结 k8s 状态；反之亦然。

## 前提

* `hMech`：对应机制的 `MechanismCorrect`（隔离 / 中介 / 能力），场景包不做
  转移证明，登记为 A-MECH-* 前提（见 `Assumptions.lean`）；
* 配置匹配：`restrictedBaseline_isolationConfigMatches` /
  `restrictedBaseline_mediationConfigMatches` / `strictIsoConfigMatches` /
  `strictCapConfigMatches` 是已证常量；
* 威胁模型覆盖：`Coverage.coverage`（本包已证）。

## 已知限制

结论是单步状态约束，不是完整非干扰或侧信道结论（见 README「模型外内容」）。
容器侧 `MechanismCorrect` 是转移前提（适配器包未证），因此场景级容器结论
显式携带 `hMech`。
-/

namespace SecarchScenarioMultitenantAgent

open SecarchCore

/-! ## 1. 攻击闭包与性质谓词 -/

/-- 场景攻击闭包：`tm` 中某威胁向量的攻击迁移。 -/
def attackClosure (s : ScenarioState) (e : ScenarioEvent) (s' : ScenarioState) : Prop :=
  ∃ tv, tv ∈ tm ∧ tv.attack s e s'

/-- 场景级性质：k8s 面无跨租户读。 -/
def k8sNoCrossRead (s : ScenarioState) : Prop :=
  SecarchIsolation.NoCrossRead SecarchAdapterK8s.isoMechanism
    SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s.k8s

/-- 场景级性质：k8s 面无跨租户写。 -/
def k8sNoCrossWrite (s : ScenarioState) : Prop :=
  SecarchIsolation.NoCrossWrite SecarchAdapterK8s.isoMechanism
    SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s.k8s

/-- 场景级性质：k8s 面共享面受控。 -/
def k8sSharedSurfaceControlled (s : ScenarioState) : Prop :=
  SecarchIsolation.SharedSurfaceControlled SecarchAdapterK8s.isoMechanism
    SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s.k8s

/-- 场景级性质：admission 默认拒绝。 -/
def k8sDefaultDeny (s : ScenarioState) : Prop :=
  SecarchMediation.DefaultDeny SecarchAdapterK8s.medMechanism
    SecarchAdapterK8s.restrictedBaseline.toMediationConfig s.k8s

/-- 场景级性质：无 admission 旁路。 -/
def k8sNoBypass (s : ScenarioState) : Prop :=
  SecarchMediation.NoBypass SecarchAdapterK8s.medMechanism
    SecarchAdapterK8s.restrictedBaseline.toMediationConfig s.k8s

/-- 场景级性质：完全中介。 -/
def k8sCompleteMediation (s : ScenarioState) : Prop :=
  SecarchMediation.CompleteMediation SecarchAdapterK8s.medMechanism
    SecarchAdapterK8s.restrictedBaseline.toMediationConfig s.k8s

/-- 场景级性质：容器面无跨租户读。 -/
def containerNoCrossRead (s : ScenarioState) : Prop :=
  SecarchIsolation.NoCrossRead SecarchAdapterContainer.isoMechanism
    SecarchAdapterContainer.strictBaseline.iso.toTheory s.container

/-- 场景级性质：容器面无跨租户写。 -/
def containerNoCrossWrite (s : ScenarioState) : Prop :=
  SecarchIsolation.NoCrossWrite SecarchAdapterContainer.isoMechanism
    SecarchAdapterContainer.strictBaseline.iso.toTheory s.container

/-- 场景级性质：容器面共享面受控。 -/
def containerSharedSurfaceControlled (s : ScenarioState) : Prop :=
  SecarchIsolation.SharedSurfaceControlled SecarchAdapterContainer.isoMechanism
    SecarchAdapterContainer.strictBaseline.iso.toTheory s.container

/-- 场景级性质：工具调用使用的权限 ⊆ 显式持有的权限。 -/
def containerAccessSubsetGranted (s : ScenarioState) : Prop :=
  SecarchCapability.AccessSubsetGranted SecarchAdapterContainer.capMechanism s.container

/-- 场景级性质：无环境（隐式）权限。 -/
def containerNoAmbientAuthority (s : ScenarioState) : Prop :=
  SecarchCapability.NoAmbientAuthority SecarchAdapterContainer.capMechanism s.container

/-! ## 2. 攻击形状分解 -/

/-- **攻击形状引理**：场景威胁模型中的攻击只可能是 5 种形状之一。

这是把「两个机制的并」化成「5 组单机制保持论证」的关键：k8s 观察事件、
k8s 策略执行事件、容器事件各只触及组合状态的一侧。 -/
theorem attack_shape {s : ScenarioState} {e : ScenarioEvent} {s' : ScenarioState}
    (h : attackClosure s e s') :
    (∃ (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource),
        e = .k8s (.readObs p r) ∧
        SecarchAdapterK8s.isoStep s.k8s (.readObs p r) s'.k8s ∧
        s'.container = s.container) ∨
    (∃ (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource),
        e = .k8s (.writeObs p r) ∧
        SecarchAdapterK8s.isoStep s.k8s (.writeObs p r) s'.k8s ∧
        s'.container = s.container) ∨
    (∃ req : SecarchMediation.Request,
        e = .k8s (.createPod req) ∧
        SecarchAdapterK8s.medStep s.k8s (.createPod req) s'.k8s ∧
        s'.container = s.container) ∨
    (∃ req : SecarchMediation.Request,
        e = .k8s (.admissionCheck req) ∧
        SecarchAdapterK8s.medStep s.k8s (.admissionCheck req) s'.k8s ∧
        s'.container = s.container) ∨
    (∃ e' : SecarchAdapterContainer.Event,
        e = .container e' ∧
        SecarchAdapterContainer.step s.container e' s'.container ∧
        s'.k8s = s.k8s) := by
  obtain ⟨tv, hmem, hatt⟩ := h
  simp only [tm, List.mem_cons, List.not_mem_nil, or_false] at hmem
  rcases hmem with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · -- 向量 1：跨租户读 → k8s readObs
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, p, r, hev, _⟩ := hatk
    subst hev
    exact Or.inl ⟨p, r, rfl, hstep, hfrozen⟩
  · -- 向量 2：跨租户写 → k8s writeObs
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, p, r, hev, _⟩ := hatk
    subst hev
    exact Or.inr (Or.inl ⟨p, r, rfl, hstep, hfrozen⟩)
  · -- 向量 3：NetworkPolicy 绕过 → k8s readObs
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, p, r, hev, _⟩ := hatk
    subst hev
    exact Or.inl ⟨p, r, rfl, hstep, hfrozen⟩
  · -- 向量 4：admission 绕过 → k8s createPod
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, req, hev, _⟩ := hatk
    subst hev
    exact Or.inr (Or.inr (Or.inl ⟨req, rfl, hstep, hfrozen⟩))
  · -- 向量 5：PEP 旁路 → k8s createPod
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, req, hev, _⟩ := hatk
    subst hev
    exact Or.inr (Or.inr (Or.inl ⟨req, rfl, hstep, hfrozen⟩))
  · -- 向量 6：资源上界 → k8s admissionCheck
    obtain ⟨e', rfl, hatk, hfrozen⟩ := hatt
    obtain ⟨hstep, req, hev, _⟩ := hatk
    subst hev
    exact Or.inr (Or.inr (Or.inr (Or.inl ⟨req, rfl, hstep, hfrozen⟩)))
  · -- 向量 7：hostPath 逃逸 → 容器迁移
    obtain ⟨e', rfl, hatk, hk8s⟩ := hatt
    exact Or.inr (Or.inr (Or.inr (Or.inr ⟨e', rfl, hatk.1, hk8s⟩)))
  · -- 向量 8：网络横向 → 容器迁移
    obtain ⟨e', rfl, hatk, hk8s⟩ := hatt
    exact Or.inr (Or.inr (Or.inr (Or.inr ⟨e', rfl, hatk.1, hk8s⟩)))
  · -- 向量 9：容器资源上界 → 容器迁移
    obtain ⟨e', rfl, hatk, hk8s⟩ := hatt
    exact Or.inr (Or.inr (Or.inr (Or.inr ⟨e', rfl, hatk.1, hk8s⟩)))
  · -- 向量 10：能力放大 → 容器迁移
    obtain ⟨e', rfl, hatk, hk8s⟩ := hatt
    exact Or.inr (Or.inr (Or.inr (Or.inr ⟨e', rfl, hatk.1, hk8s⟩)))

/-! ## 3. 框架引理 -/

/-- 策略执行事件不改变隔离矩阵（`medStep` 只更新 checks/tokens/effects/gen）。 -/
theorem medStep_matrix_frame {s s' : SecarchAdapterK8s.K8sState}
    {e : SecarchAdapterK8s.K8sEvent} (h : SecarchAdapterK8s.medStep s e s') :
    (∀ p r, SecarchAdapterK8s.isoMechanism.readAccess s' p r =
      SecarchAdapterK8s.isoMechanism.readAccess s p r) ∧
    (∀ p r, SecarchAdapterK8s.isoMechanism.writeAccess s' p r =
      SecarchAdapterK8s.isoMechanism.writeAccess s p r) := by
  cases h <;> exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

/-- 读观察事件（隔离投影）冻结整个 k8s 状态。 -/
theorem isoStep_readObs_state {s s' : SecarchAdapterK8s.K8sState}
    {p : SecarchIsolation.Principal} {r : SecarchIsolation.Resource}
    (h : SecarchAdapterK8s.isoStep s (.readObs p r) s') : s' = s := by
  have h' : s.readAccess p r = true ∧ s' = s := h
  exact h'.2

/-- 写观察事件（隔离投影）冻结整个 k8s 状态。 -/
theorem isoStep_writeObs_state {s s' : SecarchAdapterK8s.K8sState}
    {p : SecarchIsolation.Principal} {r : SecarchIsolation.Resource}
    (h : SecarchAdapterK8s.isoStep s (.writeObs p r) s') : s' = s := by
  have h' : s.writeAccess p r = true ∧ s' = s := h
  exact h'.2

/-- 策略执行事件对隔离性质：`medStep` 保持读/写矩阵，故 `NoCrossRead` 在其下保持。 -/
theorem k8sNoCrossRead_of_medStep {s s' : SecarchAdapterK8s.K8sState}
    (hframe : (∀ p r, SecarchAdapterK8s.isoMechanism.readAccess s' p r =
      SecarchAdapterK8s.isoMechanism.readAccess s p r))
    (hI : SecarchIsolation.NoCrossRead SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s) :
    SecarchIsolation.NoCrossRead SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s' := by
  intro p r hacc
  rw [hframe p r] at hacc
  exact hI p r hacc

/-- 策略执行事件对隔离性质：`NoCrossWrite` 在其下保持。 -/
theorem k8sNoCrossWrite_of_medStep {s s' : SecarchAdapterK8s.K8sState}
    (hframe : (∀ p r, SecarchAdapterK8s.isoMechanism.writeAccess s' p r =
      SecarchAdapterK8s.isoMechanism.writeAccess s p r))
    (hI : SecarchIsolation.NoCrossWrite SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s) :
    SecarchIsolation.NoCrossWrite SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s' := by
  intro p r hacc
  rw [hframe p r] at hacc
  exact hI p r hacc

/-- 策略执行事件对隔离性质：`SharedSurfaceControlled` 在其下保持。 -/
theorem k8sSharedSurfaceControlled_of_medStep {s s' : SecarchAdapterK8s.K8sState}
    (hframeR : (∀ p r, SecarchAdapterK8s.isoMechanism.readAccess s' p r =
      SecarchAdapterK8s.isoMechanism.readAccess s p r))
    (hframeW : (∀ p r, SecarchAdapterK8s.isoMechanism.writeAccess s' p r =
      SecarchAdapterK8s.isoMechanism.writeAccess s p r))
    (hI : SecarchIsolation.SharedSurfaceControlled SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s) :
    SecarchIsolation.SharedSurfaceControlled SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig s' := by
  refine ⟨?_, ?_⟩
  · intro p r hshared hcross hacc
    rw [hframeR p r] at hacc
    exact hI.1 p r hshared hcross hacc
  · intro p r hshared
    rw [hframeW p r]
    exact hI.2 p r hshared

/-- 步骤桥接：`isoStep` 与 `isoMechanism.step` 定义相等。 -/
theorem k8sIsoStep_asMech {s s' : SecarchAdapterK8s.K8sState}
    {e : SecarchAdapterK8s.K8sEvent}
    (h : SecarchAdapterK8s.isoStep s e s') :
    SecarchAdapterK8s.isoMechanism.step s e s' := h

/-- 步骤桥接：`medStep` 与 `medMechanism.step` 定义相等。 -/
theorem k8sMedStep_asMech {s s' : SecarchAdapterK8s.K8sState}
    {e : SecarchAdapterK8s.K8sEvent}
    (h : SecarchAdapterK8s.medStep s e s') :
    SecarchAdapterK8s.medMechanism.step s e s' := h

/-- 步骤桥接：容器 `step` 与 `isoMechanism.step` 定义相等。 -/
theorem containerStep_asIso {s s' : SecarchAdapterContainer.State}
    {e : SecarchAdapterContainer.Event}
    (h : SecarchAdapterContainer.step s e s') :
    SecarchAdapterContainer.isoMechanism.step s e s' := h

/-- 步骤桥接：容器 `step` 与 `capMechanism.step` 定义相等。 -/
theorem containerStep_asCap {s s' : SecarchAdapterContainer.State}
    {e : SecarchAdapterContainer.Event}
    (h : SecarchAdapterContainer.step s e s') :
    SecarchAdapterContainer.capMechanism.step s e s' := h

/-! ## 4. 场景级组合定理（11 条） -/

/-- **端到端：无跨租户读（k8s 面）**。

在场景威胁模型 `tm` 的全部攻击下，k8s 隔离矩阵不会出现跨租户读授权，
除非资源被显式标记为共享面。 -/
theorem scenario_multitenant_no_cross_read
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :
    Invariant attackClosure ScenarioInit k8sNoCrossRead := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.no_cross_read_init hMech s.k8s hs.1
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, _⟩ | ⟨p, r, rfl, hstep, _⟩ |
      ⟨req, rfl, hstep, _⟩ | ⟨req, rfl, hstep, _⟩ | ⟨e', rfl, hstep, hk8s⟩
    · exact SecarchIsolation.no_cross_read_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact SecarchIsolation.no_cross_read_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact k8sNoCrossRead_of_medStep (medStep_matrix_frame hstep).1 hI
    · exact k8sNoCrossRead_of_medStep (medStep_matrix_frame hstep).1 hI
    · simpa [k8sNoCrossRead, hk8s] using hI

/-- **端到端：无跨租户写（k8s 面）**。 -/
theorem scenario_multitenant_no_cross_write
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :
    Invariant attackClosure ScenarioInit k8sNoCrossWrite := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.no_cross_write_init hMech s.k8s hs.1
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, _⟩ | ⟨p, r, rfl, hstep, _⟩ |
      ⟨req, rfl, hstep, _⟩ | ⟨req, rfl, hstep, _⟩ | ⟨e', rfl, hstep, hk8s⟩
    · exact SecarchIsolation.no_cross_write_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact SecarchIsolation.no_cross_write_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact k8sNoCrossWrite_of_medStep (medStep_matrix_frame hstep).2 hI
    · exact k8sNoCrossWrite_of_medStep (medStep_matrix_frame hstep).2 hI
    · simpa [k8sNoCrossWrite, hk8s] using hI

/-- **端到端：共享面受控（k8s 面）**。

跨租户读共享资源必须来自显式共享授权；共享面永远不可写。 -/
theorem scenario_multitenant_shared_surface_controlled
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :
    Invariant attackClosure ScenarioInit k8sSharedSurfaceControlled := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.shared_surface_controlled_init hMech s.k8s hs.1
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, _⟩ | ⟨p, r, rfl, hstep, _⟩ |
      ⟨req, rfl, hstep, _⟩ | ⟨req, rfl, hstep, _⟩ | ⟨e', rfl, hstep, hk8s⟩
    · exact SecarchIsolation.shared_surface_controlled_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact SecarchIsolation.shared_surface_controlled_step hMech
        SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches hI (k8sIsoStep_asMech hstep)
    · exact k8sSharedSurfaceControlled_of_medStep
        (medStep_matrix_frame hstep).1 (medStep_matrix_frame hstep).2 hI
    · exact k8sSharedSurfaceControlled_of_medStep
        (medStep_matrix_frame hstep).1 (medStep_matrix_frame hstep).2 hI
    · simpa [k8sSharedSurfaceControlled, hk8s] using hI

/-- **端到端：admission 默认拒绝（k8s 面）**。

无匹配策略规则的请求一律拒绝；该性质对任意状态成立，因此不需要归纳。 -/
theorem scenario_multitenant_admission_default_deny
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :
    Invariant attackClosure ScenarioInit k8sDefaultDeny := by
  intro s _
  exact SecarchMediation.default_deny_state SecarchAdapterK8s.medMechanism
    SecarchAdapterK8s.restrictedBaseline.toMediationConfig hMech
    SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches s.k8s

/-- **端到端：无 admission 旁路（k8s 面）**。

所有真实执行的记录都带 `pepOn = true`，即访问都经过在位的 PEP。 -/
theorem scenario_multitenant_no_admission_bypass
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :
    Invariant attackClosure ScenarioInit k8sNoBypass := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchMediation.no_bypass_init SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig
      SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches s.k8s hs.1
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, _⟩ | ⟨p, r, rfl, hstep, _⟩ |
      ⟨req, rfl, hstep, _⟩ | ⟨req, rfl, hstep, _⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [k8sNoBypass, isoStep_readObs_state hstep] using hI
    · simpa [k8sNoBypass, isoStep_writeObs_state hstep] using hI
    · exact SecarchMediation.no_bypass_step SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig hMech s.k8s
        (.createPod req) s'.k8s hI (k8sMedStep_asMech hstep)
    · exact SecarchMediation.no_bypass_step SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig hMech s.k8s
        (.admissionCheck req) s'.k8s hI (k8sMedStep_asMech hstep)
    · simpa [k8sNoBypass, hk8s] using hI

/-- **端到端：完全中介（k8s 面）**。

每条执行记录都能找到对应的 PEP 检查记录（同请求、allow、同 generation）。
证明内部使用 `CompleteMediation ∧ TokenSound` 强不变量。 -/
theorem scenario_multitenant_complete_mediation
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :
    Invariant attackClosure ScenarioInit k8sCompleteMediation := by
  have hStrong : Invariant attackClosure ScenarioInit
      (fun s => SecarchMediation.CompleteMediation SecarchAdapterK8s.medMechanism
          SecarchAdapterK8s.restrictedBaseline.toMediationConfig s.k8s ∧
        SecarchMediation.TokenSound SecarchAdapterK8s.medMechanism s.k8s) := by
    apply invariant_of_init_and_step
    · intro s hs
      exact SecarchMediation.complete_mediation_init SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig
        SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches s.k8s hs.1
    · intro s e s' hI hatt
      rcases attack_shape hatt with
        ⟨p, r, rfl, hstep, _⟩ | ⟨p, r, rfl, hstep, _⟩ |
        ⟨req, rfl, hstep, _⟩ | ⟨req, rfl, hstep, _⟩ | ⟨e', rfl, hstep, hk8s⟩
      · simpa [k8sCompleteMediation, isoStep_readObs_state hstep] using hI
      · simpa [k8sCompleteMediation, isoStep_writeObs_state hstep] using hI
      · exact SecarchMediation.complete_mediation_step SecarchAdapterK8s.medMechanism
          SecarchAdapterK8s.restrictedBaseline.toMediationConfig hMech s.k8s
          (.createPod req) s'.k8s hI (k8sMedStep_asMech hstep)
      · exact SecarchMediation.complete_mediation_step SecarchAdapterK8s.medMechanism
          SecarchAdapterK8s.restrictedBaseline.toMediationConfig hMech s.k8s
          (.admissionCheck req) s'.k8s hI (k8sMedStep_asMech hstep)
      · simpa [k8sCompleteMediation, hk8s] using hI
  intro s hs
  exact (hStrong s hs).1

/-- **端到端：无跨租户读（容器面）**。 -/
theorem scenario_multitenant_container_no_cross_read
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory) :
    Invariant attackClosure ScenarioInit containerNoCrossRead := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.no_cross_read_init hMech s.container hs.2
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, hfrozen⟩ | ⟨p, r, rfl, hstep, hfrozen⟩ |
      ⟨req, rfl, hstep, hfrozen⟩ | ⟨req, rfl, hstep, hfrozen⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [containerNoCrossRead, hfrozen] using hI
    · simpa [containerNoCrossRead, hfrozen] using hI
    · simpa [containerNoCrossRead, hfrozen] using hI
    · simpa [containerNoCrossRead, hfrozen] using hI
    · exact SecarchIsolation.no_cross_read_step hMech
        SecarchAdapterContainer.strictIsoConfigMatches hI (containerStep_asIso hstep)

/-- **端到端：无跨租户写（容器面）**。 -/
theorem scenario_multitenant_container_no_cross_write
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory) :
    Invariant attackClosure ScenarioInit containerNoCrossWrite := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.no_cross_write_init hMech s.container hs.2
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, hfrozen⟩ | ⟨p, r, rfl, hstep, hfrozen⟩ |
      ⟨req, rfl, hstep, hfrozen⟩ | ⟨req, rfl, hstep, hfrozen⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [containerNoCrossWrite, hfrozen] using hI
    · simpa [containerNoCrossWrite, hfrozen] using hI
    · simpa [containerNoCrossWrite, hfrozen] using hI
    · simpa [containerNoCrossWrite, hfrozen] using hI
    · exact SecarchIsolation.no_cross_write_step hMech
        SecarchAdapterContainer.strictIsoConfigMatches hI (containerStep_asIso hstep)

/-- **端到端：共享面受控（容器面）**。 -/
theorem scenario_multitenant_container_shared_surface_controlled
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory) :
    Invariant attackClosure ScenarioInit containerSharedSurfaceControlled := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchIsolation.shared_surface_controlled_init hMech s.container hs.2
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, hfrozen⟩ | ⟨p, r, rfl, hstep, hfrozen⟩ |
      ⟨req, rfl, hstep, hfrozen⟩ | ⟨req, rfl, hstep, hfrozen⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [containerSharedSurfaceControlled, hfrozen] using hI
    · simpa [containerSharedSurfaceControlled, hfrozen] using hI
    · simpa [containerSharedSurfaceControlled, hfrozen] using hI
    · simpa [containerSharedSurfaceControlled, hfrozen] using hI
    · exact SecarchIsolation.shared_surface_controlled_step hMech
        SecarchAdapterContainer.strictIsoConfigMatches hI (containerStep_asIso hstep)

/-- **端到端：权限使用 ⊆ 显式持有（工具调用能力面）**。 -/
theorem scenario_multitenant_access_subset_granted
    (hMech : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory) :
    Invariant attackClosure ScenarioInit containerAccessSubsetGranted := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchCapability.access_subset_granted_base SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory hMech
      SecarchAdapterContainer.strictCapConfigMatches s.container hs.2
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, hfrozen⟩ | ⟨p, r, rfl, hstep, hfrozen⟩ |
      ⟨req, rfl, hstep, hfrozen⟩ | ⟨req, rfl, hstep, hfrozen⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [containerAccessSubsetGranted, hfrozen] using hI
    · simpa [containerAccessSubsetGranted, hfrozen] using hI
    · simpa [containerAccessSubsetGranted, hfrozen] using hI
    · simpa [containerAccessSubsetGranted, hfrozen] using hI
    · exact SecarchCapability.access_subset_granted_step SecarchAdapterContainer.capMechanism
        SecarchAdapterContainer.strictBaseline.cap.toTheory hMech
        SecarchAdapterContainer.strictCapConfigMatches s.container e' s'.container hI (containerStep_asCap hstep)

/-- **端到端：无环境权限（工具调用能力面）**。 -/
theorem scenario_multitenant_no_ambient_authority
    (hMech : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory) :
    Invariant attackClosure ScenarioInit containerNoAmbientAuthority := by
  apply invariant_of_init_and_step
  · intro s hs
    exact SecarchCapability.no_ambient_authority_base SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory hMech
      SecarchAdapterContainer.strictCapConfigMatches s.container hs.2
  · intro s e s' hI hatt
    rcases attack_shape hatt with
      ⟨p, r, rfl, hstep, hfrozen⟩ | ⟨p, r, rfl, hstep, hfrozen⟩ |
      ⟨req, rfl, hstep, hfrozen⟩ | ⟨req, rfl, hstep, hfrozen⟩ | ⟨e', rfl, hstep, hk8s⟩
    · simpa [containerNoAmbientAuthority, hfrozen] using hI
    · simpa [containerNoAmbientAuthority, hfrozen] using hI
    · simpa [containerNoAmbientAuthority, hfrozen] using hI
    · simpa [containerNoAmbientAuthority, hfrozen] using hI
    · exact SecarchCapability.no_ambient_authority_step SecarchAdapterContainer.capMechanism
        SecarchAdapterContainer.strictBaseline.cap.toTheory hMech
        SecarchAdapterContainer.strictCapConfigMatches s.container e' s'.container hI (containerStep_asCap hstep)

/-! ## 5. 聚合定理 -/

/-- **端到端聚合**：场景威胁模型下同时满足隔离、策略执行与能力性质。 -/
theorem scenario_multitenant_all_properties
    (hMechK8sIso : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig)
    (hMechK8sMed : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig)
    (hMechContIso : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory)
    (hMechCap : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory) :
    Invariant attackClosure ScenarioInit k8sNoCrossRead ∧
    Invariant attackClosure ScenarioInit k8sNoCrossWrite ∧
    Invariant attackClosure ScenarioInit k8sSharedSurfaceControlled ∧
    Invariant attackClosure ScenarioInit k8sDefaultDeny ∧
    Invariant attackClosure ScenarioInit k8sNoBypass ∧
    Invariant attackClosure ScenarioInit k8sCompleteMediation ∧
    Invariant attackClosure ScenarioInit containerNoCrossRead ∧
    Invariant attackClosure ScenarioInit containerNoCrossWrite ∧
    Invariant attackClosure ScenarioInit containerSharedSurfaceControlled ∧
    Invariant attackClosure ScenarioInit containerAccessSubsetGranted ∧
    Invariant attackClosure ScenarioInit containerNoAmbientAuthority :=
  ⟨scenario_multitenant_no_cross_read hMechK8sIso,
    scenario_multitenant_no_cross_write hMechK8sIso,
    scenario_multitenant_shared_surface_controlled hMechK8sIso,
    scenario_multitenant_admission_default_deny hMechK8sMed,
    scenario_multitenant_no_admission_bypass hMechK8sMed,
    scenario_multitenant_complete_mediation hMechK8sMed,
    scenario_multitenant_container_no_cross_read hMechContIso,
    scenario_multitenant_container_no_cross_write hMechContIso,
    scenario_multitenant_container_shared_surface_controlled hMechContIso,
    scenario_multitenant_access_subset_granted hMechCap,
    scenario_multitenant_no_ambient_authority hMechCap⟩

/-! ## 6. 适配器实例化定理重包装（hMech / hCover 保留） -/

/-- 重包装：k8s 无跨租户读（`hMech`/`hCover` 保留）。 -/
theorem scenario_multitenant_k8s_no_cross_read_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.isoMechanism.step k8sIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sIsoThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.isoMechanism.init
      (SecarchIsolation.NoCrossRead SecarchAdapterK8s.isoMechanism
        SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :=
  SecarchAdapterK8s.k8s_no_cross_read_instantiated k8sIsoThreats hMech hCover

/-- 重包装：k8s 无跨租户写。 -/
theorem scenario_multitenant_k8s_no_cross_write_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.isoMechanism.step k8sIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sIsoThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.isoMechanism.init
      (SecarchIsolation.NoCrossWrite SecarchAdapterK8s.isoMechanism
        SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :=
  SecarchAdapterK8s.k8s_no_cross_write_instantiated k8sIsoThreats hMech hCover

/-- 重包装：k8s 共享面受控。 -/
theorem scenario_multitenant_k8s_shared_surface_controlled_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.restrictedBaseline.toIsolationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.isoMechanism.step k8sIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sIsoThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.isoMechanism.init
      (SecarchIsolation.SharedSurfaceControlled SecarchAdapterK8s.isoMechanism
        SecarchAdapterK8s.restrictedBaseline.toIsolationConfig) :=
  SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated k8sIsoThreats hMech hCover

/-- 重包装：k8s 完全中介。 -/
theorem scenario_multitenant_k8s_complete_mediation_instantiated
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.medMechanism.step k8sMedThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sMedThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.medMechanism.init
      (SecarchMediation.CompleteMediation SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :=
  SecarchAdapterK8s.k8s_complete_mediation_instantiated k8sMedThreats hMech hCover

/-- 重包装：k8s 默认拒绝。 -/
theorem scenario_multitenant_k8s_default_deny_instantiated
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.medMechanism.step k8sMedThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sMedThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.medMechanism.init
      (SecarchMediation.DefaultDeny SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :=
  SecarchAdapterK8s.k8s_default_deny_instantiated k8sMedThreats hMech hCover

/-- 重包装：k8s 无旁路。 -/
theorem scenario_multitenant_k8s_no_bypass_instantiated
    (hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
      SecarchAdapterK8s.restrictedBaseline.toMediationConfig)
    (hCover : ThreatModelCovers SecarchAdapterK8s.medMechanism.step k8sMedThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ k8sMedThreats ∧ tv.attack s e s')
      SecarchAdapterK8s.medMechanism.init
      (SecarchMediation.NoBypass SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig) :=
  SecarchAdapterK8s.k8s_no_bypass_instantiated k8sMedThreats hMech hCover

/-- 重包装：容器无跨租户读。 -/
theorem scenario_multitenant_container_no_cross_read_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory)
    (hCover : ThreatModelCovers SecarchAdapterContainer.isoMechanism.step
      containerIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ containerIsoThreats ∧ tv.attack s e s')
      SecarchAdapterContainer.isoMechanism.init
      (SecarchIsolation.NoCrossRead SecarchAdapterContainer.isoMechanism
        SecarchAdapterContainer.strictBaseline.iso.toTheory) :=
  SecarchAdapterContainer.container_no_cross_read_instantiated containerIsoThreats hMech hCover

/-- 重包装：容器无跨租户写。 -/
theorem scenario_multitenant_container_no_cross_write_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory)
    (hCover : ThreatModelCovers SecarchAdapterContainer.isoMechanism.step
      containerIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ containerIsoThreats ∧ tv.attack s e s')
      SecarchAdapterContainer.isoMechanism.init
      (SecarchIsolation.NoCrossWrite SecarchAdapterContainer.isoMechanism
        SecarchAdapterContainer.strictBaseline.iso.toTheory) :=
  SecarchAdapterContainer.container_no_cross_write_instantiated containerIsoThreats hMech hCover

/-- 重包装：容器共享面受控。 -/
theorem scenario_multitenant_container_shared_surface_controlled_instantiated
    (hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory)
    (hCover : ThreatModelCovers SecarchAdapterContainer.isoMechanism.step
      containerIsoThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ containerIsoThreats ∧ tv.attack s e s')
      SecarchAdapterContainer.isoMechanism.init
      (SecarchIsolation.SharedSurfaceControlled SecarchAdapterContainer.isoMechanism
        SecarchAdapterContainer.strictBaseline.iso.toTheory) :=
  SecarchAdapterContainer.container_shared_surface_controlled_instantiated
    containerIsoThreats hMech hCover

/-- 重包装：容器权限使用 ⊆ 显式持有。 -/
theorem scenario_multitenant_container_access_subset_granted_instantiated
    (hMech : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory)
    (hCover : ThreatModelCovers SecarchAdapterContainer.capMechanism.step capThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ capThreats ∧ tv.attack s e s')
      SecarchAdapterContainer.capMechanism.init
      (SecarchCapability.AccessSubsetGranted SecarchAdapterContainer.capMechanism) :=
  SecarchAdapterContainer.container_access_subset_granted_instantiated capThreats hMech hCover

/-- 重包装：容器无环境权限。 -/
theorem scenario_multitenant_container_no_ambient_authority_instantiated
    (hMech : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory)
    (hCover : ThreatModelCovers SecarchAdapterContainer.capMechanism.step capThreats) :
    Invariant (fun s e s' => ∃ tv, tv ∈ capThreats ∧ tv.attack s e s')
      SecarchAdapterContainer.capMechanism.init
      (SecarchCapability.NoAmbientAuthority SecarchAdapterContainer.capMechanism) :=
  SecarchAdapterContainer.container_no_ambient_authority_instantiated capThreats hMech hCover

/-! ## 7. 前提可满足性、配置匹配与反例（伴生结论） -/

/-- k8s 隔离前提可满足：存在 `hMech` 使威胁模型被覆盖。 -/
theorem scenario_multitenant_k8s_iso_premises_satisfiable :
    ∃ _hMech : SecarchIsolation.MechanismCorrect SecarchAdapterK8s.isoMechanism
        SecarchAdapterK8s.restrictedBaseline.toIsolationConfig,
      ThreatModelCovers SecarchAdapterK8s.isoMechanism.step k8sIsoThreats :=
  ⟨SecarchAdapterK8s.restrictedBaseline_isoMechanismCorrect,
    k8s_iso_mechanism_coverage⟩

/-- k8s 策略执行前提可满足：存在 `hMech` 使威胁模型被覆盖。 -/
theorem scenario_multitenant_k8s_med_premises_satisfiable :
    ∃ _hMech : SecarchMediation.MechanismCorrect SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig,
      ThreatModelCovers SecarchAdapterK8s.medMechanism.step k8sMedThreats :=
  ⟨SecarchAdapterK8s.restrictedBaseline_medMechanismCorrect,
    k8s_med_mechanism_coverage⟩

/-- 容器隔离前提：配置匹配已证，威胁模型覆盖已证（机制正确性是转移前提）。 -/
theorem scenario_multitenant_container_iso_premises_satisfiable
    (_hMech : SecarchIsolation.MechanismCorrect SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory) :
    SecarchIsolation.ConfigMatches SecarchAdapterContainer.isoMechanism
        SecarchAdapterContainer.strictBaseline.iso.toTheory ∧
      ThreatModelCovers SecarchAdapterContainer.isoMechanism.step containerIsoThreats :=
  ⟨SecarchAdapterContainer.strictIsoConfigMatches,
    container_iso_mechanism_coverage⟩

/-- 容器能力前提：配置匹配已证，威胁模型覆盖已证（机制正确性是转移前提）。 -/
theorem scenario_multitenant_container_cap_premises_satisfiable
    (_hMech : SecarchCapability.MechanismCorrect SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory) :
    SecarchCapability.ConfigMatches SecarchAdapterContainer.capMechanism
        SecarchAdapterContainer.strictBaseline.cap.toTheory ∧
      ThreatModelCovers SecarchAdapterContainer.capMechanism.step capThreats :=
  ⟨SecarchAdapterContainer.strictCapConfigMatches,
    container_cap_mechanism_coverage⟩

/-- 四条配置匹配同时成立：场景的 `A-CFG` 前提可满足。 -/
theorem scenario_multitenant_config_matches :
    SecarchIsolation.ConfigMatches SecarchAdapterK8s.isoMechanism
        SecarchAdapterK8s.restrictedBaseline.toIsolationConfig ∧
      SecarchMediation.ConfigMatches SecarchAdapterK8s.medMechanism
        SecarchAdapterK8s.restrictedBaseline.toMediationConfig ∧
      SecarchIsolation.ConfigMatches SecarchAdapterContainer.isoMechanism
        SecarchAdapterContainer.strictBaseline.iso.toTheory ∧
      SecarchCapability.ConfigMatches SecarchAdapterContainer.capMechanism
        SecarchAdapterContainer.strictBaseline.cap.toTheory :=
  ⟨SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches,
    SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches,
    SecarchAdapterContainer.strictIsoConfigMatches,
    SecarchAdapterContainer.strictCapConfigMatches⟩

/-- 配置反例：k8s `laxBaseline` 的隔离配置不匹配（鉴别配置前提）。 -/
theorem scenario_multitenant_config_discriminator :
    ¬ SecarchIsolation.ConfigMatches SecarchAdapterK8s.isoMechanism
      SecarchAdapterK8s.laxBaseline.toIsolationConfig :=
  SecarchAdapterK8s.laxBaseline_not_isolationConfigMatches

/-- 配置反例：容器 `laxLegacy` 的隔离配置不匹配。 -/
theorem scenario_multitenant_container_config_discriminator :
    ¬ SecarchIsolation.ConfigMatches SecarchAdapterContainer.isoMechanism
      SecarchAdapterContainer.laxLegacy.iso.toTheory :=
  SecarchAdapterContainer.container_iso_lax_not_matches

/-- 配置反例：容器 `laxLegacy` 的能力配置不匹配。 -/
theorem scenario_multitenant_capability_config_discriminator :
    ¬ SecarchCapability.ConfigMatches SecarchAdapterContainer.capMechanism
      SecarchAdapterContainer.laxLegacy.cap.toTheory :=
  SecarchAdapterContainer.container_cap_lax_not_matches

/-- 机制必要性（隔离面）：去掉 `MechanismCorrect` 后不变量可被打破（引用适配器伴生证明）。 -/
theorem scenario_multitenant_iso_mechanism_necessity :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) :=
  SecarchAdapterK8s.k8s_isolation_mechanism_necessity

/-- 机制必要性（策略执行面）：去掉 `MechanismCorrect` 后不变量可被打破。 -/
theorem scenario_multitenant_med_mechanism_necessity :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.ConfigMatches M cfg ∧
      ¬ SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.CompleteMediation M cfg) :=
  SecarchAdapterK8s.k8s_mediation_mechanism_necessity

/-- 配置必要性（隔离面）：`ConfigMatches` 假时不变量可被打破。 -/
theorem scenario_multitenant_isolation_config_necessity :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      ¬ SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) :=
  SecarchAdapterK8s.k8s_isolation_config_necessity

/-- 配置必要性（策略执行面）：默认放行配置下 `DefaultDeny` 被打破。 -/
theorem scenario_multitenant_med_config_necessity :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchMediation.ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.DefaultDeny M cfg) :=
  SecarchAdapterK8s.k8s_mediation_config_necessity

/-- 机制必要性（容器隔离，引用适配器证明）。 -/
theorem scenario_multitenant_container_iso_mechanism_necessity :
    ¬ SecarchIsolation.MechanismCorrect SecarchAdapterContainer.badIsoMechanism
      SecarchAdapterContainer.strictBaseline.iso.toTheory :=
  SecarchAdapterContainer.container_iso_mechanism_necessity

/-- 机制必要性（容器能力，引用适配器证明）。 -/
theorem scenario_multitenant_capability_mechanism_necessity :
    ¬ SecarchCapability.MechanismCorrect SecarchAdapterContainer.badCapMechanism
      SecarchAdapterContainer.strictBaseline.cap.toTheory :=
  SecarchAdapterContainer.container_cap_mechanism_necessity

/-- 场景初始状态非空。 -/
theorem scenario_multitenant_initial_state_nonempty : ScenarioInit scenarioInitState :=
  scenarioInitState_init

/-- 攻击闭包非空：10 类向量中至少一条在初始状态上可触发。 -/
theorem scenario_multitenant_attack_closure_nonempty :
    ∃ (e : ScenarioEvent) (s' : ScenarioState), attackClosure scenarioInitState e s' :=
  tm_nonvacuous

end SecarchScenarioMultitenantAgent