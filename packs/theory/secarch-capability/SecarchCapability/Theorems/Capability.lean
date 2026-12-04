import SecarchCapability.Model
import SecarchCore.Threats

/-!
# SecarchCapability.Theorems.Capability — 四条能力（capability）安全定理

本文件给出理论包的四条安全定理，全部按 SPEC §5.2 的三前提形状书写：

```
theorem <name> (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (I M cfg)
```

其中：
* `hMech` / `hCfg` 是机制与配置契约（均需在证明中使用）；
* `hCover` 把威胁模型中的攻击迁移嵌入系统迁移，用于把「机制内一步」的
  保持性提升为「威胁模型内一步」的保持性（`SecarchCore.attacks_preserve_invariant`）；
* 结论是：所有攻击可达的状态都满足对应安全不变量。

四条定理与条目标题的对应：

| entry id | 定理 | 不变量 |
| --- | --- | --- |
| `capability.access-subset-granted` | `access_subset_granted` | 动作使用的权限 ⊆ 行为者当前显式持有 |
| `capability.no-amplification` | `no_amplification` | 派生记录中的每对（子, 父）都不放大 |
| `capability.unforgeable` | `unforgeable` | 显式权限必来自初始权限或授权全域 |
| `capability.no-ambient-authority` | `no_ambient_authority` | 认可权限 ⊆ 显式权限 |

证明结构：每条定理先证「初态成立」与「单步保持」，再交给 core 的
`invariant_of_init_and_step` 得到机制内归纳不变量，最后经 `attacks_preserve_invariant`
沿威胁闭包扩展。
-/

namespace SecarchCapability

open SecarchCore

/-! ## 安全不变量 -/

/-- 权限最小化（access subset）：任何动作使用的权限都在行为者当前**显式持有**的
权限内。注意这里用 `caps` 而不是 `honored`：后者包含环境权限，本不变量配合
`no_ambient_authority` 才能排除隐式权限。 -/
def AccessSubsetGranted (M : Mechanism) : M.State → Prop :=
  fun s => ∀ (e : M.Event) (s' : M.State), M.step s e s' →
    ∀ c, c ∈ M.usedCaps e → c ∈ M.caps s (M.actor e)

/-- 无权限放大（no amplification）：机制可审计派生记录中的每一对权限都不放大，
即子权限不严格强于父权限。 -/
def NoAmplification (M : Mechanism) : M.State → Prop :=
  fun s => ∀ pr, pr ∈ M.derivedLog s → NoStronger pr.1 pr.2

/-- 权限不可伪造（unforgeable）：任何主体显式持有的任何权限，要么来自配置的
初始权限，要么来自授权全域（即只能由授权事件产生，不能凭空出现）。 -/
def Unforgeable (M : Mechanism) (cfg : Config) : M.State → Prop :=
  fun s => ∀ (p : Principal) (c : Capability), c ∈ M.caps s p →
    c ∈ cfg.initialCaps p ∨ c ∈ cfg.grantUniverse

/-- 无环境（隐式）权限（no ambient authority）：机制实际认可的权限不超出主体
显式持有的权限。 -/
def NoAmbientAuthority (M : Mechanism) : M.State → Prop :=
  fun s => ∀ (p : Principal) (c : Capability), c ∈ M.honored s p → c ∈ M.caps s p

/-! ## 1. `access_subset_granted`：动作使用的权限 ⊆ 显式持有 -/

/-- 初态：由 `init_honored` + `no_ambient` 把认可权限化为显式权限。 -/
theorem access_subset_granted_base (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → AccessSubsetGranted M s := by
  intro s hs e s' hstep c hc
  have h1 := hMech.use_held s e s' hstep c hc
  rw [hMech.init_honored s hs (M.actor e), hCfg.no_ambient (M.actor e)] at h1
  simpa using h1

/-- 单步保持：下一步的认可权限由 `honored_step` 与 `no_ambient` 化为显式权限。 -/
theorem access_subset_granted_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      AccessSubsetGranted M s → M.step s e s' → AccessSubsetGranted M s' := by
  intro s e s' _ hstep e' s'' hstep' c hc
  have h1 := hMech.use_held s' e' s'' hstep' c hc
  rw [hMech.honored_step s e s' hstep (M.actor e'), hCfg.no_ambient (M.actor e')] at h1
  simpa using h1

/-- **`capability.access-subset-granted`**：任何动作使用的权限都是主体显式持有的权限。 -/
theorem access_subset_granted (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (AccessSubsetGranted M) := by
  apply SecarchCore.attacks_preserve_invariant
  · apply SecarchCore.invariant_of_init_and_step
    · exact access_subset_granted_base M cfg hMech hCfg
    · intro s e s' hI hstep
      exact access_subset_granted_step M cfg hMech hCfg s e s' hI hstep
  · intro s e s' hI hstep
    exact access_subset_granted_step M cfg hMech hCfg s e s' hI hstep
  · exact hCover

/-! ## 2. `no_amplification`：派生权限不能强于父权限 -/

/-- 初态：派生记录为空，命题空洞成立。 -/
theorem no_amplification_base (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → NoAmplification M s := by
  intro s hs pr hpr
  rw [hMech.derived_log_init s hs] at hpr
  cases hpr

/-- 单步保持：派生事件追加的每对权限经 `derivation_attenuates` 衰减；
非派生事件不改变派生记录。 -/
theorem no_amplification_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      NoAmplification M s → M.step s e s' → NoAmplification M s' := by
  intro s e s' hI hstep pr hpr
  by_cases hk : M.kind e = .derive
  · rcases hMech.derive_sound s e s' hstep hk with ⟨_, _, hpair, hgrowth⟩
    rcases hgrowth pr hpr with h | h
    · exact hI pr h
    · have hder : M.derivation pr.1 pr.2 := (hpair pr.1 pr.2 h).1
      exact hMech.derivation_attenuates pr.1 pr.2 hder
  · rw [hMech.derived_log_stable s e s' hstep hk] at hpr
    exact hI pr hpr

/-- **`capability.no-amplification`**：派生历史中的权限关系不放大。 -/
theorem no_amplification (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (NoAmplification M) := by
  apply SecarchCore.attacks_preserve_invariant
  · apply SecarchCore.invariant_of_init_and_step
    · exact no_amplification_base M cfg hMech
    · intro s e s' hI hstep
      exact no_amplification_step M cfg hMech s e s' hI hstep
  · intro s e s' hI hstep
    exact no_amplification_step M cfg hMech s e s' hI hstep
  · exact hCover

/-! ## 3. `unforgeable`：权限只能由授权事件产生 -/

/-- 初态：显式权限就是配置的初始权限。 -/
theorem unforgeable_base (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → Unforgeable M cfg s := by
  intro s hs p c hc
  left
  rw [hMech.init_caps s hs p] at hc
  exact hc

/-- 单步保持：按事件类别分情形。

* `use` / `other`：显式权限不变，用归纳假设；
* `grant`：新增权限在授权全域内，其余主体不变；
* `revoke`：显式权限只收缩，用归纳假设；
* `derive`：新增的派生权限来自某个被持有的父权限；父权限由归纳假设来自
  初始权限或授权全域，再由 `initial_in_universe` / `universe_derivation_closed`
  落在授权全域内。
-/
theorem unforgeable_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      Unforgeable M cfg s → M.step s e s' → Unforgeable M cfg s' := by
  intro s e s' hI hstep p c hc
  cases hk : M.kind e with
  | use =>
      have hst := hMech.caps_stable s e s' hstep (Or.inl hk) p
      rw [← hst] at hc
      exact hI p c hc
  | other =>
      have hst := hMech.caps_stable s e s' hstep (Or.inr hk) p
      rw [← hst] at hc
      exact hI p c hc
  | grant =>
      rcases hMech.grant_sound s e s' hstep hk with ⟨hothers, hgranted, hgrowth⟩
      by_cases hp : p = M.target e
      · subst p
        rcases hgrowth c hc with h | h
        · exact hI (M.target e) c h
        · exact Or.inr (hgranted c h)
      · rw [← hothers p hp] at hc
        exact hI p c hc
  | revoke =>
      rcases hMech.revoke_sound s e s' hstep hk with ⟨hothers, hshr⟩
      by_cases hp : p = M.target e
      · subst p
        exact hI (M.target e) c (hshr c hc)
      · rw [← hothers p hp] at hc
        exact hI p c hc
  | derive =>
      rcases hMech.derive_sound s e s' hstep hk with ⟨hothers, hgrowth, hpair, _⟩
      by_cases hp : p = M.actor e
      · subst p
        rcases hgrowth c hc with h | h
        · exact hI (M.actor e) c h
        · obtain ⟨parent, hparent⟩ := hMech.derivedCap_witness e c h
          have hspec := hpair c parent hparent
          rcases hI (M.actor e) parent hspec.2 with hinit | huniv
          · exact Or.inr (hCfg.universe_derivation_closed c parent hspec.1
              (hCfg.initial_in_universe (M.actor e) parent hinit))
          · exact Or.inr (hCfg.universe_derivation_closed c parent hspec.1 huniv)
      · rw [← hothers p hp] at hc
        exact hI p c hc

/-- **`capability.unforgeable`**：显式权限只能来自初始权限或授权全域。 -/
theorem unforgeable (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (Unforgeable M cfg) := by
  apply SecarchCore.attacks_preserve_invariant
  · apply SecarchCore.invariant_of_init_and_step
    · exact unforgeable_base M cfg hMech
    · intro s e s' hI hstep
      exact unforgeable_step M cfg hMech hCfg s e s' hI hstep
  · intro s e s' hI hstep
    exact unforgeable_step M cfg hMech hCfg s e s' hI hstep
  · exact hCover

/-! ## 4. `no_ambient_authority`：不存在未显式持有的隐式权限 -/

/-- 初态：`init_honored` + `no_ambient` 说明初始认可权限就是显式权限。 -/
theorem no_ambient_authority_base (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → NoAmbientAuthority M s := by
  intro s hs p c hc
  rw [hMech.init_honored s hs p, hCfg.no_ambient p] at hc
  simpa using hc

/-- 单步保持：`honored_step` + `no_ambient` 把下一步的认可权限化为显式权限。 -/
theorem no_ambient_authority_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      NoAmbientAuthority M s → M.step s e s' → NoAmbientAuthority M s' := by
  intro s e s' _ hstep p c hc
  rw [hMech.honored_step s e s' hstep p, hCfg.no_ambient p] at hc
  simpa using hc

/-- **`capability.no-ambient-authority`**：机制认可的权限不超出主体显式持有的权限。 -/
theorem no_ambient_authority (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (NoAmbientAuthority M) := by
  apply SecarchCore.attacks_preserve_invariant
  · apply SecarchCore.invariant_of_init_and_step
    · exact no_ambient_authority_base M cfg hMech hCfg
    · intro s e s' hI hstep
      exact no_ambient_authority_step M cfg hMech hCfg s e s' hI hstep
  · intro s e s' hI hstep
    exact no_ambient_authority_step M cfg hMech hCfg s e s' hI hstep
  · exact hCover

end SecarchCapability