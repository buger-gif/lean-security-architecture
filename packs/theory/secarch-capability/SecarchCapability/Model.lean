import SecarchCapability.Interface

/-!
# SecarchCapability.Model — 参考机制与安全不变量

本文件给出 capability 理论包的**参考机制**（reference mechanism），并证明它满足
`Interface.lean` 中的两个契约 `MechanismCorrect` / `ConfigMatches`。参考机制的作用：

1. **非空洞性**：证明契约不是自相矛盾的（存在满足契约的机制与配置）；
2. **可满足性见证**：每条安全定理的 `satisfiableBy` 都用参考机制实例化；
3. **语义锚点**：把 `caps` / `honored` / `usedCaps` / `derivedPair` 等投影的
   含义固定在可检查的小模型上。

参考机制的设计（刻意保持小且可证伪）：

* 状态是 `Principal → List Capability` 的显式权限映射，加一个可审计的派生记录
  `derivedLog`（ghost 视图，见 `Interface.lean` 的建模边界说明）；
* 事件只有 `grant` / `revoke` / `derive` / `use` 四种；
* `RawStep` 只描述原始状态迁移，**不含**授权判断；
* `Step := RawStep ∧ Authorized`，授权判断是独立谓词 `Authorized`，
  这样 `use_held` 等契约不是靠构造子定义直接成立的，而是需要证明的性质；
* `derives`（派生关系）= `NoStronger`，即派生只能保持资源并降低或保持强度。

反例机制与配置见 `Companions.lean`，安全定理见 `Theorems/Capability.lean`。
-/

namespace SecarchCapability

/-! ## 参考机制的权限序 -/

/-- 参考机制的派生关系：子权限不严格强于父权限。 -/
def derives (c parent : Capability) : Prop :=
  NoStronger c parent

theorem derives_iff_noStronger (c parent : Capability) :
    derives c parent ↔ NoStronger c parent :=
  Iff.rfl

/-! ## 参考机制的状态与事件 -/

/-- 参考机制状态：各主体显式持有的权限，以及可审计的派生记录。 -/
structure State where
  /-- 各主体显式持有的权限。 -/
  held : Principal → List Capability
  /-- 派生记录（ghost 视图）：每次派生事件追加一对（子权限, 父权限）。 -/
  derivedLog : List (Capability × Capability)

/-- 参考机制事件：授权、吊销、派生、使用。 -/
inductive Event where
  | grant (grantor to : Principal) (c : Capability)
  | revoke (grantor to : Principal) (c : Capability)
  | derive (grantor : Principal) (child parent : Capability)
  | use (grantor : Principal) (c : Capability)

/-! ## 原始迁移关系 -/

/-- 参考机制的原始迁移关系（**不含授权检查**；授权由 `Authorized` 独立给出）。 -/
inductive RawStep : State → Event → State → Prop where
  | grant (s : State) (grantor to : Principal) (c : Capability) :
      RawStep s (.grant grantor to c)
        { held := fun p => if p = to then s.held to ++ [c] else s.held p
          derivedLog := s.derivedLog }
  | revoke (s : State) (grantor to : Principal) (c : Capability) :
      RawStep s (.revoke grantor to c)
        { held := fun p => if p = to then (s.held to).filter (fun x => decide (x ≠ c))
                          else s.held p
          derivedLog := s.derivedLog }
  | derive (s : State) (grantor : Principal) (child parent : Capability) :
      RawStep s (.derive grantor child parent)
        { held := fun p => if p = grantor then s.held grantor ++ [child] else s.held p
          derivedLog := s.derivedLog ++ [(child, parent)] }
  | use (s : State) (grantor : Principal) (c : Capability) :
      RawStep s (.use grantor c) s

/-- 参考机制的授权判断：每次事件在状态 `s` 是否被允许发生。 -/
def Authorized (cfg : Config) (s : State) : Event → Prop
  | .grant grantor to c =>
      c ∈ s.held grantor ∧ c ∈ cfg.grantUniverse ∧ cfg.grantPolicy grantor to c ∧
        (s.held to).length < cfg.maxCaps
  | .revoke _ to c => c ∈ s.held to
  | .derive grantor child parent => derives child parent ∧ parent ∈ s.held grantor
  | .use grantor c => c ∈ s.held grantor

/-! ## 参考配置 -/

/-- 参考机制的授权全域：资源 0 上的读 / 写 / 管理权限。 -/
def referenceUniverse : List Capability :=
  [.read 0, .write 0, .admin 0]

theorem mem_referenceUniverse {c : Capability} :
    c ∈ referenceUniverse ↔ c.resource = 0 := by
  cases c <;> simp [referenceUniverse, Capability.resource]

/-- 参考配置：初始无显式权限；授权全域是资源 0 上的三种权限；无环境权限。 -/
def refConfig : Config where
  initialCaps := fun _ => []
  grantUniverse := referenceUniverse
  grantPolicy := fun _ _ c => c ∈ referenceUniverse
  ambientCaps := fun _ => []
  maxCaps := 4

/-- 参考机制的完整迁移：原始迁移 + 授权检查。 -/
def Step (s : State) (e : Event) (s' : State) : Prop :=
  RawStep s e s' ∧ Authorized refConfig s e

/-! ## 参考机制 -/

/-- 参考机制：实例化 `Interface.Mechanism` 的全部投影。 -/
abbrev refMechanism : Mechanism where
  State := State
  Event := Event
  init := fun s => s.held = refConfig.initialCaps ∧ s.derivedLog = []
  step := Step
  caps := fun s p => s.held p
  honored := fun s p => s.held p ++ refConfig.ambientCaps p
  actor : Event → Principal
    | .grant grantor _ _ => grantor
    | .revoke grantor _ _ => grantor
    | .derive grantor _ _ => grantor
    | .use grantor _ => grantor
  target : Event → Principal
    | .grant _ to _ => to
    | .revoke _ to _ => to
    | .derive _ _ _ => 0
    | .use _ _ => 0
  kind : Event → EventKind
    | .grant _ _ _ => .grant
    | .revoke _ _ _ => .revoke
    | .derive _ _ _ => .derive
    | .use _ _ => .use
  usedCaps : Event → List Capability
    | .use _ c => [c]
    | _ => []
  grantedCaps : Event → List Capability
    | .grant _ _ c => [c]
    | _ => []
  derivedPair : Event → Option (Capability × Capability)
    | .derive _ child parent => some (child, parent)
    | _ => none
  derivedLog := fun s => s.derivedLog
  derivation := derives

/-- 参考机制的初始状态：无显式权限、无派生记录。 -/
def initialState : State where
  held := fun _ => []
  derivedLog := []

/-! ## 参考机制的契约证明 -/

/-- `filter` 的结果是原列表的子集（参考机制 `revoke` 的显式权限收缩）。 -/
theorem filter_ne_subset (l : List Capability) (c : Capability) :
    l.filter (fun x => decide (x ≠ c)) ⊆ l := by
  intro x hx
  rw [List.mem_filter] at hx
  exact hx.1

/-- 参考机制满足机制契约 `MechanismCorrect`。 -/
theorem referenceMechanismCorrect : MechanismCorrect refMechanism refConfig where
  init_caps := by
    intro s hs p
    exact congrFun hs.1 p
  init_honored := by
    intro s hs p
    simp [refMechanism, refConfig]
  honored_step := by
    intro s e s' hstep p
    simp [refMechanism, refConfig]
  use_held := by
    intro s e s' hstep c hc
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 =>
        cases hraw
        have hc' : c = c0 := by simpa [refMechanism] using hc
        subst hc'
        simpa [refMechanism, refConfig, Authorized] using hauth
    | grant grantor to c0 => cases hc
    | revoke grantor to c0 => cases hc
    | derive grantor child parent => cases hc
  caps_stable := by
    intro s e s' hstep hkind p
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 =>
        cases hraw
        rfl
    | grant grantor to c0 => rcases hkind with h | h <;> cases h
    | revoke grantor to c0 => rcases hkind with h | h <;> cases h
    | derive grantor child parent => rcases hkind with h | h <;> cases h
  grant_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 => cases hkind
    | grant grantor to c0 =>
        cases hraw
        refine ⟨?_, ?_, ?_⟩
        · intro p hp
          have hp' : p ≠ to := by simpa [refMechanism] using hp
          simp [refMechanism, hp']
        · intro c' hc'
          have hc'' : c' = c0 := by simpa [refMechanism] using hc'
          subst hc''
          exact hauth.2.1
        · intro c' hc'
          simp only [refMechanism] at hc' ⊢
          rw [if_pos trivial] at hc'
          rw [List.mem_append] at hc'
          exact hc'
    | revoke grantor to c0 => cases hkind
    | derive grantor child parent => cases hkind
  revoke_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 => cases hkind
    | grant grantor to c0 => cases hkind
    | revoke grantor to c0 =>
        cases hraw
        refine ⟨?_, ?_⟩
        · intro p hp
          have hp' : p ≠ to := by simpa [refMechanism] using hp
          simp [refMechanism, hp']
        · intro c' hc'
          exact filter_ne_subset (s.held to) c0 (by simpa [refMechanism] using hc')
    | derive grantor child parent => cases hkind
  derive_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 => cases hkind
    | grant grantor to c0 => cases hkind
    | revoke grantor to c0 => cases hkind
    | derive grantor child parent =>
        cases hraw
        have hauth' : derives child parent ∧ parent ∈ s.held grantor := hauth
        refine ⟨?_, ?_, ?_, ?_⟩
        · intro p hp
          have hp' : p ≠ grantor := by simpa [refMechanism] using hp
          simp [refMechanism, hp']
        · intro c' hc'
          simp only [refMechanism] at hc' ⊢
          rw [if_pos trivial] at hc'
          rw [List.mem_append] at hc'
          rcases hc' with h | h
          · left
            exact h
          · right
            have hc'' : c' = child := by simpa using h
            subst hc''
            rfl
        · intro c' parent' hpair
          simp only [refMechanism, Option.some.injEq, Prod.mk.injEq] at hpair
          rcases hpair with ⟨h1, h2⟩
          subst h1
          subst h2
          simpa [refMechanism, derives] using hauth'
        · intro pr hpr
          simp only [refMechanism] at hpr ⊢
          rw [List.mem_append] at hpr
          rcases hpr with h | h
          · left
            exact h
          · right
            rcases pr with ⟨a, b⟩
            have hab : (a, b) = (child, parent) := by simpa using h
            rw [hab]
  derivation_attenuates := by
    intro c parent h
    exact h
  derivedCap_witness := by
    intro e c h
    cases e with
    | use grantor c0 => simp [Mechanism.derivedCap, refMechanism] at h
    | grant grantor to c0 => simp [Mechanism.derivedCap, refMechanism] at h
    | revoke grantor to c0 => simp [Mechanism.derivedCap, refMechanism] at h
    | derive grantor child parent =>
        have hc : child = c := by simpa [Mechanism.derivedCap, refMechanism] using h
        subst c
        exact ⟨parent, rfl⟩
  derived_log_init := by
    intro s hs
    exact hs.2
  derived_log_stable := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hraw, hauth⟩
    cases e with
    | use grantor c0 =>
        cases hraw
        rfl
    | grant grantor to c0 =>
        cases hraw
        rfl
    | revoke grantor to c0 =>
        cases hraw
        rfl
    | derive grantor child parent =>
        exact absurd rfl hkind

/-- 参考配置满足配置契约 `ConfigMatches`。 -/
theorem referenceConfigMatches : ConfigMatches refMechanism refConfig where
  initial_in_universe := by
    intro p c hc
    cases hc
  universe_derivation_closed := by
    intro c parent hder hmem
    have hres : c.resource = parent.resource := hder.1
    have hparent : parent.resource = 0 := mem_referenceUniverse.mp hmem
    exact mem_referenceUniverse.mpr (by rw [hres, hparent])
  no_ambient := by
    intro p
    rfl
  maxCaps_bounds_initial := by
    intro p
    simp [refConfig]

/-- 参考机制存在初始状态。 -/
theorem reference_init : refMechanism.init initialState :=
  ⟨rfl, rfl⟩

end SecarchCapability
