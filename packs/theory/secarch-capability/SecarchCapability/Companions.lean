import SecarchCapability.Threats
import SecarchCapability.Theorems.Capability
import SecarchCore.Companions

/-!
# SecarchCapability.Companions — 非空虚性、可满足性与区分力

本文件为四条安全定理提供 SPEC §10 要求的伴随定理：

* **非空虚（nonvacuity）**：参考机制存在可达状态（`reference_nonvacuous`）；
* **可满足（satisfiableBy）**：每条不变量都存在满足 `hMech` / `hCfg` 且结论成立的
  实例（用参考机制 + `capabilityThreats` 实例化对应定理）；
* **区分力（discriminates）**：放松 `MechanismCorrect` 或 `ConfigMatches` 后，
  不变量确实会破。分别给出
  - 机制必要性反例：`¬ MechanismCorrect M cfg` 时不变量破；
  - 配置必要性反例：`MechanismCorrect M cfg` 成立但 `¬ ConfigMatches M cfg` 时不变量破。

反例都显式给出**可达**的破缺状态，而不是仅给出任意状态，以排除「反例状态不可达」
的退化解释。
-/

namespace SecarchCapability

open SecarchCore

/-! ## 非空虚性 -/

/-- 参考机制非空虚：初始状态可达。 -/
theorem reference_nonvacuous :
    SecarchCore.Nonvacuous refMechanism.step refMechanism.init :=
  SecarchCore.nonvacuous_of_init ⟨initialState, reference_init⟩

/-! ## 可满足性（satisfiableBy） -/

/-- `capability.access-subset-granted` 的可满足实例。 -/
theorem access_subset_granted_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (AccessSubsetGranted M) :=
  ⟨refMechanism, refConfig, capabilityThreats refMechanism,
   referenceMechanismCorrect, referenceConfigMatches,
   access_subset_granted refMechanism refConfig _
     referenceMechanismCorrect referenceConfigMatches
     (capabilityThreats_captured refMechanism)⟩

/-- `capability.no-amplification` 的可满足实例。 -/
theorem no_amplification_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoAmplification M) :=
  ⟨refMechanism, refConfig, capabilityThreats refMechanism,
   referenceMechanismCorrect, referenceConfigMatches,
   no_amplification refMechanism refConfig _
     referenceMechanismCorrect referenceConfigMatches
     (capabilityThreats_captured refMechanism)⟩

/-- `capability.unforgeable` 的可满足实例。 -/
theorem unforgeable_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (Unforgeable M cfg) :=
  ⟨refMechanism, refConfig, capabilityThreats refMechanism,
   referenceMechanismCorrect, referenceConfigMatches,
   unforgeable refMechanism refConfig _
     referenceMechanismCorrect referenceConfigMatches
     (capabilityThreats_captured refMechanism)⟩

/-- `capability.no-ambient-authority` 的可满足实例。 -/
theorem no_ambient_authority_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoAmbientAuthority M) :=
  ⟨refMechanism, refConfig, capabilityThreats refMechanism,
   referenceMechanismCorrect, referenceConfigMatches,
   no_ambient_authority refMechanism refConfig _
     referenceMechanismCorrect referenceConfigMatches
     (capabilityThreats_captured refMechanism)⟩

/-! ## 机制必要性反例 1：动作绕过权限检查

一个「动作使用权限但不检查持有」的机制。它违反 `MechanismCorrect.use_held`，
于是 `access_subset_granted` 的结论在可达状态上不成立。
-/

/-- 反例机制：`use` 动作声称使用 `read 0`，但没有任何认可权限。 -/
def bypassUseMechanism : Mechanism where
  State := Bool
  Event := Unit
  init := fun s => s = true
  step := fun s _ s' => s = true ∧ s' = false
  caps := fun _ _ => []
  honored := fun _ _ => []
  actor := fun _ => 0
  target := fun _ => 0
  kind := fun _ => .use
  usedCaps := fun _ => [.read 0]
  grantedCaps := fun _ => []
  derivedPair := fun _ => none
  derivedLog := fun _ => []
  derivation := fun _ _ => False

/-- **机制必要性（access-subset-granted）**：去掉 `MechanismCorrect` 后
「动作使用权限 ⊆ 显式持有」不成立。 -/
theorem access_subset_granted_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
      ∃ s, SecarchCore.Reachable M.step M.init s ∧ ¬ AccessSubsetGranted M s := by
  refine ⟨bypassUseMechanism, refConfig, ?_, true, SecarchCore.Reachable.init rfl, ?_⟩
  · intro h
    have h1 := h.use_held true () false ⟨rfl, rfl⟩ (.read 0) (by simp [bypassUseMechanism])
    simpa [bypassUseMechanism] using h1
  · intro h
    have h1 := h () false ⟨rfl, rfl⟩ (.read 0) (by simp [bypassUseMechanism])
    simpa [bypassUseMechanism] using h1

/-! ## 机制必要性反例 2：派生记录放大权限

一个机制在初始派生记录里塞入放大对 `(admin 0, read 0)`，违反
`MechanismCorrect.derived_log_init`，于是 `no_amplification` 在初始可达状态上不成立。
-/

/-- 反例机制：派生记录初始就含 `(admin 0, read 0)`（管理权限由读权限「派生」）。 -/
def amplifiedLogMechanism : Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => False
  caps := fun _ _ => []
  honored := fun _ _ => []
  actor := fun _ => 0
  target := fun _ => 0
  kind := fun _ => .other
  usedCaps := fun _ => []
  grantedCaps := fun _ => []
  derivedPair := fun _ => none
  derivedLog := fun _ => [(.admin 0, .read 0)]
  derivation := fun _ _ => False

/-- **机制必要性（no-amplification）**：去掉 `MechanismCorrect` 后
「派生记录不放大权限」不成立。 -/
theorem no_amplification_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
      ∃ s, SecarchCore.Reachable M.step M.init s ∧ ¬ NoAmplification M s := by
  refine ⟨amplifiedLogMechanism, refConfig, ?_, (), SecarchCore.Reachable.init trivial, ?_⟩
  · intro h
    have h1 := h.derived_log_init () trivial
    simp [amplifiedLogMechanism] at h1
  · intro h
    have h1 := h (.admin 0, .read 0) (by simp [amplifiedLogMechanism])
    exact absurd h1.2 (by decide)

/-! ## 配置必要性反例 1：授权全域对派生关系不封闭

一个机制可以派生 `read 0`（父权限 `write 0`），但配置的授权全域只含 `write 0`
且不满足 `universe_derivation_closed`。于是 `unforgeable` 在派生后的可达状态上不成立。

这个反例中 `MechanismCorrect` **成立**，只有 `ConfigMatches` 被违反，
说明 `unforgeable` 确实使用到了配置前提。
-/

/-- `read 0` 由 `write 0` 派生是衰减的。 -/
theorem derives_read_write : derives (.read 0) (.write 0) :=
  ⟨rfl, by decide⟩

/-- 反例配置的显式权限表：主体 0 初始持有 `write 0`，派生后额外持有 `read 0`。 -/
def unclosedCaps (s : Bool) (p : Principal) : List Capability :=
  if p = 0 then (if s = true then [.write 0, .read 0] else [.write 0]) else []

/-- 反例配置：授权全域只有 `write 0`，对派生关系 `read 0 ≤ write 0` 不封闭。 -/
def unclosedConfig : Config where
  initialCaps := fun p => if p = 0 then [.write 0] else []
  grantUniverse := [.write 0]
  grantPolicy := fun _ _ _ => False
  ambientCaps := fun _ => []
  maxCaps := 4

/-- 反例机制：一次 `derive` 从 `write 0` 派生出 `read 0`。 -/
def unclosedDeriveMechanism : Mechanism where
  State := Bool
  Event := Unit
  init := fun s => s = false
  step := fun s _ s' => s = false ∧ s' = true
  caps := unclosedCaps
  honored := unclosedCaps
  actor := fun _ => 0
  target := fun _ => 0
  kind := fun _ => .derive
  usedCaps := fun _ => []
  grantedCaps := fun _ => []
  derivedPair := fun _ => some (.read 0, .write 0)
  derivedLog := fun s => if s = true then [(.read 0, .write 0)] else []
  derivation := derives

/-- 反例机制满足 `MechanismCorrect`（违反的只有配置侧契约）。 -/
theorem unclosedDeriveMechanismCorrect :
    MechanismCorrect unclosedDeriveMechanism unclosedConfig where
  init_caps := by
    intro s hs p
    subst hs
    by_cases hp : p = 0 <;> simp [unclosedDeriveMechanism, unclosedCaps, unclosedConfig, hp]
  init_honored := by
    intro s hs p
    simp [unclosedDeriveMechanism, unclosedConfig]
  honored_step := by
    intro s e s' hstep p
    simp [unclosedDeriveMechanism, unclosedConfig]
  use_held := by
    intro s e s' hstep c hc
    simp [unclosedDeriveMechanism] at hc
  caps_stable := by
    intro s e s' hstep hkind
    simp [unclosedDeriveMechanism] at hkind
  grant_sound := by
    intro s e s' hstep hkind
    simp [unclosedDeriveMechanism] at hkind
  revoke_sound := by
    intro s e s' hstep hkind
    simp [unclosedDeriveMechanism] at hkind
  derive_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hs, hs'⟩
    subst hs
    subst hs'
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro p hp
      have hp0 : p ≠ 0 := by
        intro h0
        exact hp (by simpa [unclosedDeriveMechanism] using h0)
      simp [unclosedDeriveMechanism, unclosedCaps, hp0]
    · intro c hc
      simp [unclosedDeriveMechanism, unclosedCaps, Mechanism.derivedCap] at hc ⊢
      rcases hc with h | h
      · left
        rw [h]
      · right
        rw [h]
    · intro c parent hpair
      simp only [unclosedDeriveMechanism, Option.some.injEq, Prod.mk.injEq] at hpair
      rcases hpair with ⟨h1, h2⟩
      subst h1
      subst h2
      exact ⟨derives_read_write, by simp [unclosedDeriveMechanism, unclosedCaps]⟩
    · intro pr hpr
      simp [unclosedDeriveMechanism] at hpr ⊢
      rw [hpr]
  derivation_attenuates := by
    intro c parent h
    exact h
  derived_log_init := by
    intro s hs
    subst hs
    simp [unclosedDeriveMechanism]
  derived_log_stable := by
    intro s e s' hstep hkind
    exact absurd rfl hkind
  derivedCap_witness := by
    intro e c h
    have hc : (.read 0 : Capability) = c := by
      simpa [unclosedDeriveMechanism, Mechanism.derivedCap] using h
    subst c
    exact ⟨.write 0, rfl⟩

/-- 反例机制不满足配置契约：授权全域对 `read 0 ≤ write 0` 不封闭。 -/
theorem unclosedConfig_not_matches :
    ¬ ConfigMatches unclosedDeriveMechanism unclosedConfig := by
  intro h
  have hmem := h.universe_derivation_closed (.read 0) (.write 0)
    derives_read_write (by simp [unclosedConfig])
  simp only [unclosedConfig, List.mem_singleton] at hmem
  cases hmem

/-- 派生后的状态 `true` 从初始状态 `false` 可达。 -/
theorem unclosedDerive_reachable_true :
    SecarchCore.Reachable unclosedDeriveMechanism.step unclosedDeriveMechanism.init true := by
  apply SecarchCore.Reachable.step (e := ())
  · exact SecarchCore.Reachable.init rfl
  · exact ⟨rfl, rfl⟩

/-- **配置必要性（unforgeable）**：`MechanismCorrect` 成立但 `ConfigMatches` 被违反时，
`unforgeable` 在派生后的可达状态上不成立。 -/
theorem unforgeable_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ∃ s, SecarchCore.Reachable M.step M.init s ∧ ¬ Unforgeable M cfg s := by
  refine ⟨unclosedDeriveMechanism, unclosedConfig, unclosedDeriveMechanismCorrect,
    unclosedConfig_not_matches, true, unclosedDerive_reachable_true, ?_⟩
  intro h
  have hc : (.read 0) ∈ unclosedDeriveMechanism.caps true 0 := by
    simp [unclosedDeriveMechanism, unclosedCaps]
  have h1 := h 0 (.read 0) hc
  simp [unclosedConfig] at h1

/-! ## 配置必要性反例 2：隐式 root 环境权限

一个机制让全体主体隐式认可 `admin 0`（环境权限），但配置的 `ambientCaps` 非空，
违反 `ConfigMatches.no_ambient`。于是 `no_ambient_authority` 在初始可达状态上不成立。
-/

/-- 反例机制：`honored` 恒等于 `[admin 0]`（隐式 root），显式权限恒为空。 -/
def ambientRootMechanism : Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => False
  caps := fun _ _ => []
  honored := fun _ _ => [.admin 0]
  actor := fun _ => 0
  target := fun _ => 0
  kind := fun _ => .other
  usedCaps := fun _ => []
  grantedCaps := fun _ => []
  derivedPair := fun _ => none
  derivedLog := fun _ => []
  derivation := fun _ _ => False

/-- 反例配置：全体主体隐式持有 `admin 0`。 -/
def ambientRootConfig : Config where
  initialCaps := fun _ => []
  grantUniverse := []
  grantPolicy := fun _ _ _ => False
  ambientCaps := fun _ => [.admin 0]
  maxCaps := 4

/-- 反例机制满足 `MechanismCorrect`（违反的只有配置侧契约）。 -/
theorem ambientRootMechanismCorrect :
    MechanismCorrect ambientRootMechanism ambientRootConfig where
  init_caps := by
    intro s hs p
    simp [ambientRootMechanism, ambientRootConfig]
  init_honored := by
    intro s hs p
    simp [ambientRootMechanism, ambientRootConfig]
  honored_step := by
    intro s e s' hstep p
    simp [ambientRootMechanism, ambientRootConfig]
  use_held := by
    intro s e s' hstep c hc
    simp [ambientRootMechanism] at hc
  caps_stable := by
    intro s e s' hstep hkind p
    rfl
  grant_sound := by
    intro s e s' hstep hkind
    exact False.elim (by simpa [ambientRootMechanism] using hstep)
  revoke_sound := by
    intro s e s' hstep hkind
    exact False.elim (by simpa [ambientRootMechanism] using hstep)
  derive_sound := by
    intro s e s' hstep hkind
    exact False.elim (by simpa [ambientRootMechanism] using hstep)
  derivation_attenuates := by
    intro c parent h
    exact False.elim h
  derived_log_init := by
    intro s hs
    rfl
  derived_log_stable := by
    intro s e s' hstep hkind
    rfl
  derivedCap_witness := by
    intro e c h
    have h' : (none : Option Capability) = some c := h
    cases h'

/-- 反例机制不满足配置契约：存在非空环境权限。 -/
theorem ambientRootConfig_not_matches :
    ¬ ConfigMatches ambientRootMechanism ambientRootConfig := by
  intro h
  have h1 := h.no_ambient 0
  simp [ambientRootConfig] at h1

/-- **配置必要性（no-ambient-authority）**：`MechanismCorrect` 成立但
`ConfigMatches` 被违反时，隐式 root 权限不被排除。 -/
theorem no_ambient_authority_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ∃ s, SecarchCore.Reachable M.step M.init s ∧ ¬ NoAmbientAuthority M s := by
  refine ⟨ambientRootMechanism, ambientRootConfig, ambientRootMechanismCorrect,
    ambientRootConfig_not_matches, (), SecarchCore.Reachable.init trivial, ?_⟩
  intro h
  have h1 := h 0 (.admin 0) (by simp [ambientRootMechanism])
  simp [ambientRootMechanism] at h1

end SecarchCapability