import SecarchHook.Model
import SecarchHook.Threats
import SecarchHook.Theorems.Hook
import SecarchCore.Companions

/-!
# SecarchHook.Companions —— 可满足性、判别性与必要性伴随定理

SPEC §10（P2）要求每条安全性质条目给出：

* `satisfiableBy`：**可满足性**——存在同时满足 `MechanismCorrect`、`ConfigMatches`、
  `ThreatModelCovers` 且结论成立的实例（本包用参考机制 + 参考配置 + 三向量威胁模型）；
* `discriminates`：**区分性**——放松机制或配置前提后结论不再成立的反例。

本文件还给出：

* **机制必要性**：不假设 `MechanismCorrect` 时 `no_unmediated_effect` 的结论失败；
* **配置必要性**：不假设 `ConfigMatches` 时 `effect_bounded` / `escape_impossible` 的
  结论失败；
* **非空虚性**：参考机制存在初始状态，即结论不是在空状态集上成立。

## 与 Model.lean 的分工

参考迁移系统（`RefState` / `RefEvent` / `refStep` / `refInit`）与参考实例的
`MechanismCorrect` / `ConfigMatches` 证明在 `SecarchHook.Model` 中；本文件只放
反例、可满足性、判别性与必要性伴随定理，经 `import SecarchHook.Model` 复用参考实例。

## 反例一览

| 反例 | 放松的前提 | 破坏的结论 |
|------|-----------|-----------|
| `incompleteMechanism`（注册表为空） | `MechanismCorrect` | `HookComplete` |
| `bypassMechanism`（决策恒为 deny 但仍迁移） | `MechanismCorrect` | `NoUnmediatedEffect` |
| `fullHookMechanism` + `missingHookedConfig` | `ConfigMatches` | `NoEscape` |
| `fullHookMechanism` + `narrowConfig` | `ConfigMatches` | `EffectBounded` |
-/

namespace SecarchHook

/-! ## 反例工具 -/

/-- 若存在违反不变量的初始状态，则不变式不成立。 -/
theorem not_invariant_of_init_counterexample {S E : Type}
    {step : S → E → S → Prop} {init : S → Prop} {I : S → Prop} {s : S}
    (hs : init s) (hI : ¬ I s) : ¬ SecarchCore.Invariant step init I := by
  intro hinv
  exact hI (hinv s (SecarchCore.Reachable.init hs))

/-! ### 反例 1：hook 点未注册（hook 完备性破） -/

/-- 反例机制：注册表为空、`hooked` 恒为 false，事件仍携带效果。 -/
def incompleteMechanism : Mechanism where
  State := Unit
  Event := Effect
  init := fun _ => True
  step := fun _ _ _ => False
  effect := fun e => some e
  hooked := fun _ _ => false
  hookDecision := fun _ _ => .deny
  hookPoints := fun _ => []

/-- 反例机制不满足 `HookComplete`：初始状态没有任何已注册 hook 点。 -/
theorem incompleteMechanism_not_hookComplete :
    ¬ HookComplete incompleteMechanism refConfig () := by
  intro h
  have h' := (h Effect.readFile Effect.readFile rfl).2.1
  simp [incompleteMechanism] at h'

/-- 反例机制不满足机制正确性。 -/
theorem incompleteMechanism_not_correct :
    ¬ MechanismCorrect incompleteMechanism refConfig := by
  intro h
  have h' := h.init_registers () trivial Surface.fs (by simp [allSurfaces])
  simp [incompleteMechanism] at h'

/-! ### 反例 2：决策恒为 deny 但仍发生迁移（无中介效果破） -/

/-- 反例机制：`hooked` 恒为 true，但 hook 决策恒为 `deny`，事件仍改变状态。 -/
def bypassMechanism : Mechanism where
  State := Unit
  Event := Effect
  init := fun _ => True
  step := fun _ _ _ => True
  effect := fun e => some e
  hooked := fun _ _ => true
  hookDecision := fun _ _ => .deny
  hookPoints := fun _ => allHookPoints

/-- 反例机制不满足 `NoUnmediatedEffect`：deny 决策下效果照常发生。 -/
theorem bypassMechanism_not_noUnmediated :
    ¬ NoUnmediatedEffect bypassMechanism refConfig () := by
  intro h
  have h' := (h Effect.readFile () Effect.readFile trivial rfl).2
  simp [bypassMechanism] at h'

/-- 反例机制不满足机制正确性（`step_mediated` 要求 allow）。 -/
theorem bypassMechanism_not_correct :
    ¬ MechanismCorrect bypassMechanism refConfig := by
  intro h
  have h' := (h.step_mediated () Effect.readFile () Effect.readFile trivial rfl).2
  simp [bypassMechanism] at h'

/-! ### 合规但配置错误的机制（配置必要性） -/

/-- 机制本身完整：hook 点全部注册、决策恒为 `allow`，但配置可以声明不足。 -/
def fullHookMechanism : Mechanism where
  State := Unit
  Event := Effect
  init := fun _ => True
  step := fun _ _ _ => True
  effect := fun e => some e
  hooked := fun _ _ => true
  hookDecision := fun _ _ => .allow
  hookPoints := fun _ => allHookPoints

/-- `fullHookMechanism` 对任意配置都满足机制正确性。 -/
theorem fullHookMechanism_correct (cfg : Config) :
    MechanismCorrect fullHookMechanism cfg where
  registry_mono := by
    intro s e s' _ p hp
    simpa [fullHookMechanism] using hp
  init_registers := by
    intro s _ p _
    simpa [fullHookMechanism] using ofSurface_mem_allHookPoints p
  step_mediated := by
    intro s e s' eff _ _
    exact ⟨rfl, rfl⟩
  hook_reflects_registry := by
    intro s e eff _
    constructor
    · intro _
      simpa [fullHookMechanism] using ofSurface_mem_allHookPoints (effectSurface eff)
    · intro _
      rfl
  default_applies := by
    intro s e eff _ hnot
    exact absurd (ofSurface_mem_allHookPoints (effectSurface eff))
      (by simpa [fullHookMechanism] using hnot)

/-- 反例配置：声明的被 hook 面缺了 `proc` 与 `ipc`。 -/
def missingHookedConfig : Config where
  hookedSurfaces := [.fs, .net]
  allowedSurfaces := allSurfaces
  defaultAction := .deny
  escapePolicy := .failClosed

/-- 反例配置不满足配置匹配（效果面覆盖不全）。 -/
theorem missingHookedConfig_not_matches :
    ¬ ConfigMatches fullHookMechanism missingHookedConfig := by
  intro h
  have h' := h.surfaces_covered Effect.spawnProc Effect.spawnProc rfl
  simp [missingHookedConfig, effectSurface] at h'

/-- 反例配置下 `NoEscape` 不成立：`spawnProc` 的效果面逃出被 hook 面集合。 -/
theorem missingHookedConfig_not_noEscape :
    ¬ NoEscape fullHookMechanism missingHookedConfig () := by
  intro h
  have h' := (h Effect.spawnProc () Effect.spawnProc trivial rfl).1
  simp [missingHookedConfig, effectSurface] at h'

/-- 反例配置：允许的效果面集合缺了 `proc` 与 `ipc`。 -/
def narrowConfig : Config where
  hookedSurfaces := allSurfaces
  allowedSurfaces := [.fs, .net]
  defaultAction := .deny
  escapePolicy := .failClosed

/-- 反例配置不满足配置匹配（被 hook 面不在允许集合内）。 -/
theorem narrowConfig_not_matches :
    ¬ ConfigMatches fullHookMechanism narrowConfig := by
  intro h
  have hp : Surface.proc ∈ narrowConfig.hookedSurfaces := by
    simp [narrowConfig, allSurfaces]
  have h' := h.hooked_within_allowed Surface.proc hp
  simp [narrowConfig] at h'

/-- 反例配置下 `EffectBounded` 不成立：`spawnProc` 的效果面不在允许集合内。 -/
theorem narrowConfig_not_effectBounded :
    ¬ EffectBounded fullHookMechanism narrowConfig () := by
  intro h
  have h' := (h Effect.spawnProc () Effect.spawnProc trivial rfl).1
  simp [narrowConfig, effectSurface] at h'

/-! ## 可满足性（每条 entry 的 satisfiableBy） -/

/-- `hook.hook-completeness` 可满足：参考机制 + 参考配置 + 三向量威胁模型。 -/
theorem hook_completeness_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (HookComplete M cfg) :=
  ⟨refMechanism, refConfig, hookVectors refMechanism refConfig,
    refMechanismCorrect, refConfigMatches,
    hookVectors_captured refMechanism refConfig,
    hook_completeness refMechanism refConfig (hookVectors refMechanism refConfig)
      refMechanismCorrect refConfigMatches (hookVectors_captured refMechanism refConfig)⟩

/-- `hook.no-unmediated-effect` 可满足。 -/
theorem no_unmediated_effect_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoUnmediatedEffect M cfg) :=
  ⟨refMechanism, refConfig, hookVectors refMechanism refConfig,
    refMechanismCorrect, refConfigMatches,
    hookVectors_captured refMechanism refConfig,
    no_unmediated_effect refMechanism refConfig (hookVectors refMechanism refConfig)
      refMechanismCorrect refConfigMatches (hookVectors_captured refMechanism refConfig)⟩

/-- `hook.escape-impossible` 可满足。 -/
theorem escape_impossible_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoEscape M cfg) :=
  ⟨refMechanism, refConfig, hookVectors refMechanism refConfig,
    refMechanismCorrect, refConfigMatches,
    hookVectors_captured refMechanism refConfig,
    escape_impossible refMechanism refConfig (hookVectors refMechanism refConfig)
      refMechanismCorrect refConfigMatches (hookVectors_captured refMechanism refConfig)⟩

/-- `hook.effect-bounded` 可满足。 -/
theorem effect_bounded_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (EffectBounded M cfg) :=
  ⟨refMechanism, refConfig, hookVectors refMechanism refConfig,
    refMechanismCorrect, refConfigMatches,
    hookVectors_captured refMechanism refConfig,
    effect_bounded refMechanism refConfig (hookVectors refMechanism refConfig)
      refMechanismCorrect refConfigMatches (hookVectors_captured refMechanism refConfig)⟩

/-! ## 判别性（每条 entry 的 discriminates） -/

/-- 关闭 hook 点（注册表为空）后 hook 完备性不再成立。 -/
theorem hook_completeness_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (HookComplete M cfg) := by
  refine ⟨incompleteMechanism, refConfig, incompleteMechanism_not_correct, ?_⟩
  exact not_invariant_of_init_counterexample
    (step := incompleteMechanism.step) (init := incompleteMechanism.init)
    (I := HookComplete incompleteMechanism refConfig) trivial
    incompleteMechanism_not_hookComplete

/-- 决策不生效（deny 仍迁移）后无未中介效果不再成立。 -/
theorem no_unmediated_effect_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (NoUnmediatedEffect M cfg) := by
  refine ⟨bypassMechanism, refConfig, bypassMechanism_not_correct, ?_⟩
  exact not_invariant_of_init_counterexample
    (step := bypassMechanism.step) (init := bypassMechanism.init)
    (I := NoUnmediatedEffect bypassMechanism refConfig) trivial
    bypassMechanism_not_noUnmediated

/-- 配置漏掉 `proc` 效果面后效果面逃逸不再不可能。 -/
theorem escape_impossible_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (NoEscape M cfg) := by
  refine ⟨fullHookMechanism, missingHookedConfig,
    fullHookMechanism_correct missingHookedConfig,
    missingHookedConfig_not_matches, ?_⟩
  exact not_invariant_of_init_counterexample
    (step := fullHookMechanism.step) (init := fullHookMechanism.init)
    (I := NoEscape fullHookMechanism missingHookedConfig) trivial
    missingHookedConfig_not_noEscape

/-- 允许集合被收窄后效果受界不再成立。 -/
theorem effect_bounded_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (EffectBounded M cfg) := by
  refine ⟨fullHookMechanism, narrowConfig,
    fullHookMechanism_correct narrowConfig, narrowConfig_not_matches, ?_⟩
  exact not_invariant_of_init_counterexample
    (step := fullHookMechanism.step) (init := fullHookMechanism.init)
    (I := EffectBounded fullHookMechanism narrowConfig) trivial
    narrowConfig_not_effectBounded

/-! ## 必要性 -/

/-- 机制必要性：没有 `MechanismCorrect` 时，`no_unmediated_effect` 的结论失败。 -/
theorem mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (NoUnmediatedEffect M cfg) :=
  ⟨bypassMechanism, refConfig, bypassMechanism_not_correct,
    not_invariant_of_init_counterexample
      (step := bypassMechanism.step) (init := bypassMechanism.init)
      (I := NoUnmediatedEffect bypassMechanism refConfig) trivial
      bypassMechanism_not_noUnmediated⟩

/-- 配置必要性：没有 `ConfigMatches` 时，`effect_bounded` 的结论失败。 -/
theorem config_necessity :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant M.step M.init (EffectBounded M cfg) :=
  ⟨fullHookMechanism, narrowConfig,
    fullHookMechanism_correct narrowConfig, narrowConfig_not_matches,
    not_invariant_of_init_counterexample
      (step := fullHookMechanism.step) (init := fullHookMechanism.init)
      (I := EffectBounded fullHookMechanism narrowConfig) trivial
      narrowConfig_not_effectBounded⟩

/-! ## 非空虚性 -/

/-- 参考机制存在初始状态（`registry = allHookPoints`），结论不是空真。 -/
theorem ref_nonvacuous :
    SecarchCore.Nonvacuous refMechanism.step refMechanism.init :=
  SecarchCore.nonvacuous_of_init
    ⟨{ registry := allHookPoints, log := [] }, rfl⟩

/-- 参考机制的初始状态经一次效果迁移后仍可达（迁移关系非空）。 -/
theorem ref_reachable_after_effect :
    SecarchCore.Reachable refMechanism.step refMechanism.init
      { registry := allHookPoints, log := [.readFile] } := by
  apply SecarchCore.Reachable.step
    (e := RefEvent.effect .readFile)
    (s := { registry := allHookPoints, log := [] })
  · exact SecarchCore.Reachable.init rfl
  · change refStep { registry := allHookPoints, log := [] }
      (RefEvent.effect .readFile)
      { registry := allHookPoints, log := [Effect.readFile] }
    rw [refStep_effect]
    refine ⟨?_, ?_⟩
    · simp [allHookPoints, HookPoint.ofSurface, effectSurface]
    · rfl

end SecarchHook