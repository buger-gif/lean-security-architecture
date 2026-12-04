import SecarchHook.Interface
import SecarchCore.Basic

/-!
# SecarchHook.Model —— 安全不变式、参考迁移系统与不变式引理

本文件定义四条安全定理对应的状态不变量，并证明它们在 `MechanismCorrect` /
`ConfigMatches` 前提下被迁移保持。定理层（`Theorems/Hook.lean`）只负责把不变式
套进 SPEC §5.2 的威胁模型形状，机制层的推理集中在这里。

## 不变量

| 不变量 | 含义 | 对应条目 |
|--------|------|----------|
| `HookComplete` | 每个带效果的事件都有已注册的 hook 点且被 hook | hook.hook-completeness |
| `NoUnmediatedEffect` | 每次带效果的状态迁移都被 hook 且决策为 allow | hook.no-unmediated-effect |
| `NoEscape` | 每次带效果的状态迁移，效果面在配置的中介面内且 hook 点已注册 | hook.escape-impossible |
| `EffectBounded` | 每次带效果的状态迁移，效果面在允许集合内且决策为 allow | hook.effect-bounded |

## 证明结构

对每条不变量证明三件事：

1. `*_init`：初始状态满足不变量；
2. `*_step`：迁移保持不变量；
3. `*_invariant`：由 1、2 经 `SecarchCore.invariant_of_init_and_step` 组合得到
   单步迁移下（即 `M.step` 的任意攻击）的不变性。

定理层再用 `SecarchCore.attacks_preserve_invariant` 把单步不变性提升到
威胁模型闭包下的不变性。

## 参考迁移系统

文件末尾给出 `RefState` / `RefEvent` / `refStep` / `refInit` 参考迁移系统与参考实例
（`refMechanism` / `refConfig`），并证明其满足 `MechanismCorrect`、`ConfigMatches`
以及四条不变量，供 `Companions.lean` 做可满足性/判别性见证（P2）。
-/

namespace SecarchHook

/-! ## hook 点覆盖 -/

/-- hook 点覆盖：所有可能携带效果的事件，其效果面对应的 hook 点都已注册。 -/
def HookPointsCover (M : Mechanism) (s : M.State) : Prop :=
  ∀ (e : M.Event) (eff : Effect), M.effect e = some eff →
    HookPoint.ofSurface (effectSurface eff) ∈ M.hookPoints s

/-- 初始状态满足 hook 点覆盖。 -/
theorem hookPointsCover_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s : M.State, M.init s → HookPointsCover M s := by
  intro s hs e eff heff
  exact hMech.init_registers s hs _ (hCfg.surfaces_covered e eff heff)

/-- 迁移保持 hook 点覆盖（hook 点注册表只增不减）。 -/
theorem hookPointsCover_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      HookPointsCover M s → M.step s e s' → HookPointsCover M s' := by
  intro s e s' hcov hstep e' eff heff
  exact hMech.registry_mono s e s' hstep _ (hcov e' eff heff)

/-- hook 点覆盖是单步迁移下的不变式。 -/
theorem hookPointsCover_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    SecarchCore.Invariant M.step M.init (HookPointsCover M) := by
  apply SecarchCore.invariant_of_init_and_step
  · exact hookPointsCover_init M cfg hMech hCfg
  · intro s e s' hI hstep
    exact hookPointsCover_step M cfg hMech s e s' hI hstep

/-! ## 不变量 1：hook 完备性 -/

/-- hook 完备性：每个带效果的事件，其效果面在配置的中介面内、对应 hook 点已注册，
且 `hooked` 投影报告该事件被 hook 覆盖。 -/
def HookComplete (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ (e : M.Event) (eff : Effect), M.effect e = some eff →
    effectSurface eff ∈ cfg.hookedSurfaces ∧
    HookPoint.ofSurface (effectSurface eff) ∈ M.hookPoints s ∧
    M.hooked s e = true

/-- 初始状态满足 hook 完备性。 -/
theorem hookComplete_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s : M.State, M.init s → HookComplete M cfg s := by
  intro s hs e eff heff
  have hsurf := hCfg.surfaces_covered e eff heff
  have hreg := hMech.init_registers s hs _ hsurf
  exact ⟨hsurf, hreg, (hMech.hook_reflects_registry s e eff heff).2 hreg⟩

/-- 迁移保持 hook 完备性。 -/
theorem hookComplete_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      HookComplete M cfg s → M.step s e s' → HookComplete M cfg s' := by
  intro s e s' hI hstep e' eff heff
  have h := hI e' eff heff
  have hreg : HookPoint.ofSurface (effectSurface eff) ∈ M.hookPoints s' :=
    hMech.registry_mono s e s' hstep _ h.2.1
  exact ⟨h.1, hreg, (hMech.hook_reflects_registry s' e' eff heff).2 hreg⟩

/-- hook 完备性是单步迁移下的不变式。 -/
theorem hookComplete_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    SecarchCore.Invariant M.step M.init (HookComplete M cfg) := by
  apply SecarchCore.invariant_of_init_and_step
  · exact hookComplete_init M cfg hMech hCfg
  · intro s e s' hI hstep
    exact hookComplete_step M cfg hMech s e s' hI hstep

/-! ## 不变量 2：无未中介效果 -/

/-- 无未中介效果：任何带效果的状态迁移，事件都必须被 hook 且 hook 决策为 `allow`。
这是「不存在不经 hook 的 effect」的逐迁移版本。 -/
def NoUnmediatedEffect (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ (e : M.Event) (s' : M.State) (eff : Effect),
    M.step s e s' → M.effect e = some eff →
      M.hooked s e = true ∧ M.hookDecision s e = .allow

/-- 任意状态都满足无未中介效果（由 `MechanismCorrect.step_mediated` 直接得到）。 -/
theorem noUnmediatedEffect_holds (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s : M.State, NoUnmediatedEffect M cfg s := by
  intro s e s' eff hstep heff
  exact hMech.step_mediated s e s' eff hstep heff

/-- 无未中介效果是单步迁移下的不变式。 -/
theorem noUnmediatedEffect_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    SecarchCore.Invariant M.step M.init (NoUnmediatedEffect M cfg) := by
  apply SecarchCore.invariant_of_init_and_step
  · intro s _
    exact noUnmediatedEffect_holds M cfg hMech s
  · intro s e s' _ _
    exact noUnmediatedEffect_holds M cfg hMech s'

/-! ## 不变量 3：效果面逃逸不可能 -/

/-- 效果面逃逸不可能：任何带效果的状态迁移，效果面都在配置的中介面集合内，
且对应 hook 点在迁移前已注册。 -/
def NoEscape (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ (e : M.Event) (s' : M.State) (eff : Effect),
    M.step s e s' → M.effect e = some eff →
      effectSurface eff ∈ cfg.hookedSurfaces ∧
      HookPoint.ofSurface (effectSurface eff) ∈ M.hookPoints s

/-- 任意状态都满足效果面逃逸不可能（由机制中介性与配置覆盖性得到）。 -/
theorem noEscape_holds (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s : M.State, NoEscape M cfg s := by
  intro s e s' eff hstep heff
  have hmed := hMech.step_mediated s e s' eff hstep heff
  exact ⟨hCfg.surfaces_covered e eff heff,
    (hMech.hook_reflects_registry s e eff heff).1 hmed.1⟩

/-- 效果面逃逸不可能是单步迁移下的不变式。 -/
theorem noEscape_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    SecarchCore.Invariant M.step M.init (NoEscape M cfg) := by
  apply SecarchCore.invariant_of_init_and_step
  · intro s _
    exact noEscape_holds M cfg hMech hCfg s
  · intro s e s' _ _
    exact noEscape_holds M cfg hMech hCfg s'

/-! ## 不变量 4：效果受限于允许效果面 -/

/-- 效果受界：任何带效果的状态迁移，效果面都在配置允许的效果面集合内，
且 hook 决策为 `allow`。 -/
def EffectBounded (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ (e : M.Event) (s' : M.State) (eff : Effect),
    M.step s e s' → M.effect e = some eff →
      effectSurface eff ∈ cfg.allowedSurfaces ∧ M.hookDecision s e = .allow

/-- 任意状态都满足效果受界（由覆盖性 + 允许集合包含 + 机制中介性得到）。 -/
theorem effectBounded_holds (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s : M.State, EffectBounded M cfg s := by
  intro s e s' eff hstep heff
  have hsurf := hCfg.surfaces_covered e eff heff
  have hmed := hMech.step_mediated s e s' eff hstep heff
  exact ⟨hCfg.hooked_within_allowed _ hsurf, hmed.2⟩

/-- 效果受界是单步迁移下的不变式。 -/
theorem effectBounded_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    SecarchCore.Invariant M.step M.init (EffectBounded M cfg) := by
  apply SecarchCore.invariant_of_init_and_step
  · intro s _
    exact effectBounded_holds M cfg hMech hCfg s
  · intro s e s' _ _
    exact effectBounded_holds M cfg hMech hCfg s'

/-! ## 参考迁移系统（参考实例） -/

/-- 全部效果面。 -/
def allSurfaces : List Surface := [.fs, .net, .proc, .ipc]

/-- 全部 hook 点。 -/
def allHookPoints : List HookPoint := [.fs, .net, .proc, .ipc]

/-- 效果面对应的 hook 点总是在 `allHookPoints` 中。 -/
theorem ofSurface_mem_allHookPoints (p : Surface) :
    HookPoint.ofSurface p ∈ allHookPoints := by
  cases p <;> simp [HookPoint.ofSurface, allHookPoints]

/-- 每个效果的效果面总是在 `allSurfaces` 中。 -/
theorem effectSurface_mem_allSurfaces (eff : Effect) :
    effectSurface eff ∈ allSurfaces := by
  cases eff <;> simp [effectSurface, allSurfaces]

/-- 参考机制状态：hook 点注册表 + 效果日志。 -/
structure RefState where
  /-- 当前已注册的 hook 点。 -/
  registry : List HookPoint
  /-- 效果日志。 -/
  log : List Effect

deriving Repr

/-- 参考机制事件：携带效果的事件，或注册一个 hook 点。 -/
inductive RefEvent where
  | effect (eff : Effect)
  | attach (p : HookPoint)

deriving Repr

/-- 事件携带的效果。 -/
def refEffect : RefEvent → Option Effect
  | .effect eff => some eff
  | .attach _ => none

/-- 事件是否被 hook 覆盖：效果事件当且仅当其 hook 点已注册。 -/
def refHooked (s : RefState) : RefEvent → Bool
  | .effect eff => decide (HookPoint.ofSurface (effectSurface eff) ∈ s.registry)
  | .attach _ => false

/-- hook 决策：hook 点已注册则 `allow`，否则退回配置默认动作 `deny`。 -/
def refHookDecision (s : RefState) : RefEvent → Decision
  | .effect eff =>
      if HookPoint.ofSurface (effectSurface eff) ∈ s.registry then .allow else .deny
  | .attach _ => .allow

/-- 参考迁移关系：效果事件要求其 hook 点已注册（状态只追加日志）；
注册事件把 hook 点加入注册表。 -/
def refStep (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  match e with
  | .effect eff =>
      HookPoint.ofSurface (effectSurface eff) ∈ s.registry ∧
      s' = { s with log := eff :: s.log }
  | .attach p => s' = { s with registry := p :: s.registry }

/-- 初始状态：注册表包含全部 hook 点。 -/
def refInit (s : RefState) : Prop := s.registry = allHookPoints

/-- 参考机制。 -/
abbrev refMechanism : Mechanism where
  State := RefState
  Event := RefEvent
  init := refInit
  step := refStep
  effect := refEffect
  hooked := refHooked
  hookDecision := refHookDecision
  hookPoints := fun s => s.registry

/-- 参考配置：所有效果面都既被 hook 又被允许，默认拒绝，fail-closed。 -/
abbrev refConfig : Config where
  hookedSurfaces := allSurfaces
  allowedSurfaces := allSurfaces
  defaultAction := .deny
  escapePolicy := .failClosed

/-- `refStep` 对效果事件展开。 -/
theorem refStep_effect {s s' : RefState} {eff : Effect} :
    refStep s (.effect eff) s' ↔
      HookPoint.ofSurface (effectSurface eff) ∈ s.registry ∧
      s' = { s with log := eff :: s.log } :=
  Iff.rfl

/-- `refStep` 对注册事件展开。 -/
theorem refStep_attach {s s' : RefState} {p : HookPoint} :
    refStep s (.attach p) s' ↔ s' = { s with registry := p :: s.registry } :=
  Iff.rfl

/-- 参考机制满足机制正确性。 -/
theorem refMechanismCorrect : MechanismCorrect refMechanism refConfig where
  registry_mono := by
    intro s e s' hstep p hp
    cases e with
    | effect eff =>
        simp only [refStep] at hstep
        rw [hstep.2]
        simpa [refMechanism] using hp
    | attach q =>
        simp only [refStep] at hstep
        rw [hstep]
        simpa [refMechanism] using List.mem_cons_of_mem q hp
  init_registers := by
    intro s hs p _
    simp only [refInit] at hs
    change HookPoint.ofSurface p ∈ s.registry
    rw [hs]
    exact ofSurface_mem_allHookPoints p
  step_mediated := by
    intro s e s' eff hstep heff
    cases e with
    | effect eff' =>
        simp only [refStep] at hstep
        exact ⟨by simp [refHooked, hstep.1],
               by simp [refHookDecision, hstep.1]⟩
    | attach q =>
        change none = some eff at heff
        cases heff
  hook_reflects_registry := by
    intro s e eff heff
    cases e with
    | effect eff' =>
        change some eff' = some eff at heff
        have heff' : eff' = eff := Option.some.inj heff
        cases heff'
        simp [refHooked]
    | attach q =>
        change none = some eff at heff
        cases heff
  default_applies := by
    intro s e eff heff hnot
    cases e with
    | effect eff' =>
        change some eff' = some eff at heff
        have heff' : eff' = eff := Option.some.inj heff
        cases heff'
        change ¬ HookPoint.ofSurface (effectSurface eff) ∈ s.registry at hnot
        simp [refHookDecision, hnot]
    | attach q =>
        change none = some eff at heff
        cases heff

/-- 参考配置满足配置匹配。 -/
theorem refConfigMatches : ConfigMatches refMechanism refConfig where
  surfaces_covered := by
    intro e eff heff
    cases e with
    | effect eff' =>
        change some eff' = some eff at heff
        have heff' : eff' = eff := Option.some.inj heff
        cases heff'
        simpa [refConfig] using effectSurface_mem_allSurfaces eff
    | attach q =>
        change none = some eff at heff
        cases heff
  hooked_within_allowed := by
    intro p hp
    simpa [refConfig] using hp
  default_deny := rfl
  fail_closed := rfl

/-- 参考实例满足 `HookComplete`。 -/
theorem refHookComplete :
    SecarchCore.Invariant refMechanism.step refMechanism.init
      (HookComplete refMechanism refConfig) :=
  hookComplete_invariant refMechanism refConfig refMechanismCorrect refConfigMatches

/-- 参考实例满足 `NoUnmediatedEffect`。 -/
theorem refNoUnmediatedEffect :
    SecarchCore.Invariant refMechanism.step refMechanism.init
      (NoUnmediatedEffect refMechanism refConfig) :=
  noUnmediatedEffect_invariant refMechanism refConfig refMechanismCorrect

/-- 参考实例满足 `NoEscape`。 -/
theorem refNoEscape :
    SecarchCore.Invariant refMechanism.step refMechanism.init
      (NoEscape refMechanism refConfig) :=
  noEscape_invariant refMechanism refConfig refMechanismCorrect refConfigMatches

/-- 参考实例满足 `EffectBounded`。 -/
theorem refEffectBounded :
    SecarchCore.Invariant refMechanism.step refMechanism.init
      (EffectBounded refMechanism refConfig) :=
  effectBounded_invariant refMechanism refConfig refMechanismCorrect refConfigMatches


end SecarchHook