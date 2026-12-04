import SecarchCore.Companions
import SecarchCore.Threats
import SecarchMediation.Interface
import SecarchMediation.Model
import SecarchMediation.Threats
import SecarchMediation.Theorems.Mediation

/-!
# SecarchMediation.Companions — 可满足性、区分力与非平凡性

本文件为六条 entry 提供伴随证据（`packs/SPEC.md` §10）：

- **satisfiableBy**（每条 entry 一个）：给出具体小模型，同时满足 `MechanismCorrect`、
  `ConfigMatches`、威胁模型覆盖性与该条目不变量——证明定理前提可同时成立，
  不是空真；
- **discriminates**（每条 entry 一个）：给出反例模型，说明放松机制契约或配置契约后
  相应不变量确实会破——证明定理前提是必要的，不是装饰；
- **包级必要性**：`mechanism_necessity`（机制契约必要）、`config_necessity`（配置契约必要）；
- **非平凡性**：`nonvacuity` 与 `reference_effect_reachable`，说明存在真实迁移路径
  能产生执行效果，从而"执行历史"不总是空表。

## 反例构造约定

`satisfiableBy` 使用参考机制 `referenceMechanism`（`Model.lean`）配良构配置，
威胁模型取空表（空覆盖，`covers_nil`）。

`discriminates` 使用 `unsafeMechanism`：初始化仍满足 `ReferenceInit`（因此
仍可满足 `ConfigMatches`），但迁移关系是任意真（不记账、不检查、不推进代数），
因此不满足 `MechanismCorrect`；再配合 `jumpTM` 一条从初态跳到坏状态的威胁向量，
使坏状态在攻击闭包下可达。对 `default-deny` 的区分力落在配置侧：机制用参考机制
（契约成立），只把 `defaultDeny` 关掉（fail-open）。
-/

namespace SecarchMediation

/-! ## 测试配置与请求 -/

/-- 允许一切请求的规则表。 -/
def allowAllPolicy : Request → Option Decision := fun _ => some .allow

/-- 无匹配规则的规则表（所有请求都落到默认策略）。 -/
def emptyPolicy : Request → Option Decision := fun _ => none

/-- 固定测试请求：主体 0 访问动作 0。 -/
def req0 : Request := { subject := 0, action := 0 }

/-- 允许一切、默认拒绝、PEP 启用的良构配置。 -/
def permissiveConfig : Config :=
  { pdpPolicy := allowAllPolicy, defaultDeny := true, pepEnabled := true }

/-- 无匹配规则、默认拒绝的良构配置（默认拒绝可被非平凡验证）。 -/
def denyByDefaultConfig : Config :=
  { pdpPolicy := emptyPolicy, defaultDeny := true, pepEnabled := true }

/-- 无匹配规则、默认允许的错配配置（`defaultDeny` 关闭，用于区分力反例）。 -/
def openByDefaultConfig : Config :=
  { pdpPolicy := emptyPolicy, defaultDeny := false, pepEnabled := true }

@[simp] theorem permissiveConfig_defaultDeny : permissiveConfig.defaultDeny = true := rfl

@[simp] theorem permissiveConfig_pepEnabled : permissiveConfig.pepEnabled = true := rfl

@[simp] theorem denyByDefaultConfig_defaultDeny : denyByDefaultConfig.defaultDeny = true := rfl

@[simp] theorem denyByDefaultConfig_pepEnabled : denyByDefaultConfig.pepEnabled = true := rfl

@[simp] theorem openByDefaultConfig_defaultDeny : openByDefaultConfig.defaultDeny = false := rfl

@[simp] theorem permissive_pdpDecide_nil (r : Request) :
    pdpDecide permissiveConfig [] r = .allow := by
  simp [pdpDecide, permissiveConfig, allowAllPolicy]

@[simp] theorem denyByDefault_pdpDecide_nil (r : Request) :
    pdpDecide denyByDefaultConfig [] r = .deny := by
  simp [pdpDecide, denyByDefaultConfig, emptyPolicy]

@[simp] theorem openByDefault_pdpDecide_nil (r : Request) :
    pdpDecide openByDefaultConfig [] r = .allow := by
  simp [pdpDecide, openByDefaultConfig, emptyPolicy]

/-! ## 反例状态 -/

/-- 坏状态：有执行效果但完全没有检查记录（破坏完全中介）。 -/
def uncheckedEffectState : State :=
  { gen := 0
    revoked := []
    pepOn := true
    tokens := []
    checks := []
    effects :=
      [{ req := req0, pepDec := .allow, pdpDec := .allow, checkGen := 0, useGen := 0, pepOn := true }] }

/-- 坏状态：执行记录显示 PEP 不在位（破坏无绕过）。 -/
def bypassedEffectState : State :=
  { gen := 0
    revoked := []
    pepOn := false
    tokens := []
    checks := []
    effects :=
      [{ req := req0, pepDec := .deny, pdpDec := .deny, checkGen := 0, useGen := 0, pepOn := false }] }

/-- 坏状态：执行记录的 PEP 判定与 PDP 判定不一致（破坏 PEP/PDP 一致性）。 -/
def inconsistentDecisionState : State :=
  { gen := 0
    revoked := []
    pepOn := true
    tokens := []
    checks := []
    effects :=
      [{ req := req0, pepDec := .deny, pdpDec := .allow, checkGen := 0, useGen := 0, pepOn := true }] }

/-- 坏状态：持有旧代凭据（破坏撤销生效）。 -/
def staleGenerationState : State :=
  { gen := 1
    revoked := []
    pepOn := true
    tokens := [(req0, 0)]
    checks := []
    effects := [] }

/-- 坏状态：执行记录的决策代与执行代不同（破坏无 TOCTOU 间隙）。 -/
def toctouState : State :=
  { gen := 0
    revoked := []
    pepOn := true
    tokens := []
    checks := []
    effects :=
      [{ req := req0, pepDec := .allow, pdpDec := .allow, checkGen := 0, useGen := 1, pepOn := true }] }

/-! ## 不满足机制契约、但初始化仍满足配置契约的反例机制 -/

/-- 反例机制：初始化与参考实现相同，但迁移关系任意真——不记账、不检查、
不推进策略代数，因此 `MechanismCorrect` 不成立；初始化仍满足 `ConfigMatches`。 -/
def unsafeMechanism (cfg : Config) : Mechanism where
  State := State
  Event := Event
  init := ReferenceInit cfg
  step := fun _ _ _ => True
  request := eventRequest
  decision := fun s r => pdpDecide cfg s.revoked r
  effect := eventEffect
  gen := fun s => s.gen
  revoked := fun s => s.revoked
  pepOn := fun s => s.pepOn
  tokens := fun s => s.tokens
  checks := fun s => s.checks
  effects := fun s => s.effects

/-- `unsafeMechanism` 的初始化仍满足配置契约。 -/
theorem unsafeMechanism_configMatches (cfg : Config)
    (hd : cfg.defaultDeny = true) (hp : cfg.pepEnabled = true) :
    ConfigMatches (unsafeMechanism cfg) cfg := by
  refine ⟨hd, hp, ?_⟩
  intro s hs
  exact ⟨hs.gen, hs.revoked, hs.tokens, hs.checks, hs.effects, hs.pepOn⟩

/-- `unsafeMechanism` 不满足机制契约（检查步不记账，检查记录等式不成立）。 -/
theorem unsafeMechanism_not_correct (cfg : Config) :
    ¬ MechanismCorrect (unsafeMechanism cfg) cfg := by
  intro h
  obtain ⟨h1, _⟩ :=
    h.check (referenceInitState cfg) (.check req0) (referenceInitState cfg) req0 trivial rfl rfl
  simp [unsafeMechanism, referenceInitState] at h1

/-- 从初态一步跳到指定坏状态的威胁向量。 -/
def jumpAttack (cfg : Config) (bad : State) : State → Event → State → Prop :=
  fun s _ s' => s = referenceInitState cfg ∧ s' = bad

/-- "跳到坏状态"威胁向量的具名实例（固定 `State`/`Event`，避免机制投影带来的
宇宙级定义等价问题）。 -/
def jumpVector (cfg : Config) (bad : State) : SecarchCore.ThreatVector State Event :=
  { id := "TV-MECH-RELAX", source := "机制契约放松：任意迁移不记账",
    attack := jumpAttack cfg bad }

/-- 只含"跳到坏状态"一条威胁的威胁模型。 -/
def jumpTM (cfg : Config) (bad : State) : List (SecarchCore.ThreatVector State Event) :=
  [jumpVector cfg bad]

/-- 该威胁模型被任意迁移关系覆盖（反例机制的迁移是任意真）。 -/
theorem jumpTM_covers (cfg : Config) (bad : State) :
    SecarchCore.ThreatModelCovers (unsafeMechanism cfg).step (jumpTM cfg bad) := by
  intro tv hmem s e s' hatk
  have hmem' : tv ∈ ([jumpVector cfg bad] : List (SecarchCore.ThreatVector State Event)) := hmem
  have htv : tv = jumpVector cfg bad := List.mem_singleton.mp hmem'
  subst htv
  trivial

/-- 坏状态在反例机制的威胁闭包下可达。 -/
theorem jumpTM_reachable (cfg : Config) (bad : State) :
    SecarchCore.Reachable
      (fun s e s' => ∃ tv, tv ∈ jumpTM cfg bad ∧ tv.attack s e s')
      (unsafeMechanism cfg).init bad := by
  apply SecarchCore.Reachable.step (e := Event.commit req0)
  · exact SecarchCore.Reachable.init (referenceInitState_init cfg)
  · refine ⟨jumpVector cfg bad, ?_, ?_⟩
    · show jumpVector cfg bad ∈ ([jumpVector cfg bad] : List (SecarchCore.ThreatVector State Event))
      exact List.mem_singleton.mpr rfl
    · exact ⟨rfl, rfl⟩

/-! ## 可满足性（satisfiableBy） -/

/-- 条目 1 可满足：参考机制 + 允许一切配置 + 空威胁模型。 -/
theorem complete_mediation_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (CompleteMediation M cfg) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct permissiveConfig
  · exact referenceMechanism_configMatches permissiveConfig rfl rfl
  · exact covers_nil _
  · exact complete_mediation _ _ []
      (referenceMechanism_correct permissiveConfig)
      (referenceMechanism_configMatches permissiveConfig rfl rfl)
      (covers_nil _)

/-- 条目 2 可满足：参考机制 + 无匹配规则且默认拒绝的配置（默认拒绝非空真）。 -/
theorem default_deny_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (DefaultDeny M cfg) := by
  refine ⟨referenceMechanism denyByDefaultConfig, denyByDefaultConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct denyByDefaultConfig
  · exact referenceMechanism_configMatches denyByDefaultConfig rfl rfl
  · exact covers_nil _
  · exact default_deny _ _ []
      (referenceMechanism_correct denyByDefaultConfig)
      (referenceMechanism_configMatches denyByDefaultConfig rfl rfl)
      (covers_nil _)

/-- 条目 3 可满足：参考机制 + 允许一切配置 + 空威胁模型。 -/
theorem pep_pdp_consistent_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (PepPdpConsistent M cfg) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct permissiveConfig
  · exact referenceMechanism_configMatches permissiveConfig rfl rfl
  · exact covers_nil _
  · exact pep_pdp_consistent _ _ []
      (referenceMechanism_correct permissiveConfig)
      (referenceMechanism_configMatches permissiveConfig rfl rfl)
      (covers_nil _)

/-- 条目 4 可满足：参考机制 + 允许一切配置 + 空威胁模型。 -/
theorem no_bypass_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoBypass M cfg) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct permissiveConfig
  · exact referenceMechanism_configMatches permissiveConfig rfl rfl
  · exact covers_nil _
  · exact no_bypass _ _ []
      (referenceMechanism_correct permissiveConfig)
      (referenceMechanism_configMatches permissiveConfig rfl rfl)
      (covers_nil _)

/-- 条目 5 可满足：参考机制 + 允许一切配置 + 空威胁模型。 -/
theorem revocation_effective_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (RevocationEffective M cfg) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct permissiveConfig
  · exact referenceMechanism_configMatches permissiveConfig rfl rfl
  · exact covers_nil _
  · exact revocation_effective _ _ []
      (referenceMechanism_correct permissiveConfig)
      (referenceMechanism_configMatches permissiveConfig rfl rfl)
      (covers_nil _)

/-- 条目 6 可满足：参考机制 + 允许一切配置 + 空威胁模型。 -/
theorem toctou_free_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (ToctouFree M cfg) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig, [], ?_, ?_, ?_, ?_⟩
  · exact referenceMechanism_correct permissiveConfig
  · exact referenceMechanism_configMatches permissiveConfig rfl rfl
  · exact covers_nil _
  · exact toctou_free _ _ []
      (referenceMechanism_correct permissiveConfig)
      (referenceMechanism_configMatches permissiveConfig rfl rfl)
      (covers_nil _)

/-! ## 区分力（discriminates） -/

/-- 条目 1 的区分力：放松机制契约后，完全中介可破（有执行无检查）。 -/
theorem complete_mediation_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (CompleteMediation M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig uncheckedEffectState, ?_, ?_⟩
  · exact unsafeMechanism_not_correct permissiveConfig
  · intro hinv
    have hbad := hinv uncheckedEffectState (jumpTM_reachable permissiveConfig uncheckedEffectState)
    have hmem : ({ req := req0, pepDec := .allow, pdpDec := .allow, checkGen := 0, useGen := 0, pepOn := true }
        : EffectRecord) ∈ uncheckedEffectState.effects := by simp [uncheckedEffectState]
    obtain ⟨c, hc, _⟩ := hbad _ hmem
    simp [unsafeMechanism, uncheckedEffectState] at hc

/-- 条目 2 的区分力：关掉 `defaultDeny`（fail-open）后，默认拒绝可破；
机制本身仍满足契约。 -/
theorem default_deny_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (DefaultDeny M cfg) := by
  refine ⟨referenceMechanism openByDefaultConfig, openByDefaultConfig,
    jumpTM openByDefaultConfig (referenceInitState openByDefaultConfig),
    referenceMechanism_correct openByDefaultConfig, ?_, ?_⟩
  · intro hcm
    exact Bool.noConfusion hcm.defaultDeny
  · intro hinv
    have hdd := hinv (referenceInitState openByDefaultConfig)
      (SecarchCore.Reachable.init (referenceInitState_init openByDefaultConfig))
    have hdec := hdd req0 rfl
    simp [referenceMechanism, referenceInitState, pdpDecide, openByDefaultConfig, emptyPolicy]
      at hdec

/-- 条目 3 的区分力：放松机制契约后，PEP/PDP 一致性可破（记录两侧判定不同）。 -/
theorem pep_pdp_consistent_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (PepPdpConsistent M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig inconsistentDecisionState, ?_, ?_⟩
  · exact unsafeMechanism_not_correct permissiveConfig
  · intro hinv
    have hbad := hinv inconsistentDecisionState (jumpTM_reachable permissiveConfig inconsistentDecisionState)
    have hmem : ({ req := req0, pepDec := .deny, pdpDec := .allow, checkGen := 0, useGen := 0, pepOn := true }
        : EffectRecord) ∈ inconsistentDecisionState.effects := by simp [inconsistentDecisionState]
    have hdec := hbad _ hmem
    simp at hdec

/-- 条目 4 的区分力：放松机制契约后，无绕过可破（执行记录的 PEP 不在位）。 -/
theorem no_bypass_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (NoBypass M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig bypassedEffectState, ?_, ?_⟩
  · exact unsafeMechanism_not_correct permissiveConfig
  · intro hinv
    have hbad := hinv bypassedEffectState (jumpTM_reachable permissiveConfig bypassedEffectState)
    have hmem : ({ req := req0, pepDec := .deny, pdpDec := .deny, checkGen := 0, useGen := 0, pepOn := false }
        : EffectRecord) ∈ bypassedEffectState.effects := by simp [bypassedEffectState]
    have hpep := hbad _ hmem
    simp at hpep

/-- 条目 5 的区分力：放松机制契约后，撤销生效可破（旧代凭据仍被持有）。 -/
theorem revocation_effective_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (RevocationEffective M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig staleGenerationState, ?_, ?_⟩
  · exact unsafeMechanism_not_correct permissiveConfig
  · intro hinv
    have hbad := hinv staleGenerationState (jumpTM_reachable permissiveConfig staleGenerationState)
    have htok : (req0, 0) ∈ staleGenerationState.tokens := by simp [staleGenerationState]
    have hstale : (0 : Nat) = 1 := by
      simpa [unsafeMechanism, staleGenerationState] using hbad.1 req0 0 htok
    cases hstale

/-- 条目 6 的区分力：放松机制契约后，无 TOCTOU 可破（决策代与执行代不同）。 -/
theorem toctou_free_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (ToctouFree M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig toctouState, ?_, ?_⟩
  · exact unsafeMechanism_not_correct permissiveConfig
  · intro hinv
    have hbad := hinv toctouState (jumpTM_reachable permissiveConfig toctouState)
    have hmem : ({ req := req0, pepDec := .allow, pdpDec := .allow, checkGen := 0, useGen := 1, pepOn := true }
        : EffectRecord) ∈ toctouState.effects := by simp [toctouState]
    have hgen := hbad _ hmem
    simp at hgen

/-! ## 包级必要性 -/

/-- 机制必要性：存在满足 `ConfigMatches` 但不满足 `MechanismCorrect` 的机制，
其完全中介不变量在攻击闭包下被破坏。 -/
theorem mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ConfigMatches M cfg ∧ ¬ MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (CompleteMediation M cfg) := by
  refine ⟨unsafeMechanism permissiveConfig, permissiveConfig,
    jumpTM permissiveConfig uncheckedEffectState,
    unsafeMechanism_configMatches permissiveConfig rfl rfl,
    unsafeMechanism_not_correct permissiveConfig, ?_⟩
  intro hinv
  have hbad := hinv uncheckedEffectState (jumpTM_reachable permissiveConfig uncheckedEffectState)
  have hmem : ({ req := req0, pepDec := .allow, pdpDec := .allow, checkGen := 0, useGen := 0, pepOn := true }
      : EffectRecord) ∈ uncheckedEffectState.effects := by simp [uncheckedEffectState]
  obtain ⟨c, hc, _⟩ := hbad _ hmem
  simp [unsafeMechanism, uncheckedEffectState] at hc

/-- 配置必要性：存在满足 `MechanismCorrect` 但不满足 `ConfigMatches` 的配置，
其默认拒绝不变量被破坏。 -/
theorem config_necessity :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (DefaultDeny M cfg) :=
  default_deny_discriminates

/-! ## 非平凡性 -/

/-- 参考机制存在真实的两步执行路径：检查后执行，产生非空执行历史。 -/
theorem reference_effect_reachable :
    ∃ s : State,
      SecarchCore.Reachable (ReferenceStep permissiveConfig) (ReferenceInit permissiveConfig) s
      ∧ s.effects ≠ [] := by
  let s0 : State := referenceInitState permissiveConfig
  let s1 : State :=
    { s0 with
        checks :=
          s0.checks ++ [{ req := req0, dec := pdpDecide permissiveConfig s0.revoked req0, gen := s0.gen }]
        tokens :=
          if pdpDecide permissiveConfig s0.revoked req0 = .allow then
            (req0, s0.gen) :: s0.tokens
          else s0.tokens }
  let s2 : State :=
    { s1 with
        effects :=
          s1.effects ++
            [{ req := req0
               pepDec := pdpDecide permissiveConfig s1.revoked req0
               pdpDec := pdpDecide permissiveConfig s1.revoked req0
               checkGen := s1.gen
               useGen := s1.gen
               pepOn := s1.pepOn }] }
  refine ⟨s2, ?_, ?_⟩
  · apply SecarchCore.Reachable.step (e := Event.commit req0)
    · apply SecarchCore.Reachable.step (e := Event.check req0)
      · exact SecarchCore.Reachable.init (referenceInitState_init permissiveConfig)
      · exact ReferenceStep.check s0 req0
    · refine ReferenceStep.commit s1 req0 ?_ ?_ ?_
      · simp [s1, s0, referenceInitState, permissiveConfig]
      · simp [s1, s0, referenceInitState, permissiveConfig, pdpDecide, allowAllPolicy]
      · simp [s1, s0, referenceInitState, permissiveConfig, pdpDecide, allowAllPolicy]
  · simp [s2]

/-- 非平凡性：存在同时满足两条契约、有初始状态、且有可达非空执行历史的模型。 -/
theorem nonvacuity :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
      ∧ (∃ s, M.init s)
      ∧ (∃ s, SecarchCore.Reachable M.step M.init s ∧ M.effects s ≠ []) := by
  refine ⟨referenceMechanism permissiveConfig, permissiveConfig,
    referenceMechanism_correct permissiveConfig,
    referenceMechanism_configMatches permissiveConfig rfl rfl,
    ⟨referenceInitState permissiveConfig, referenceInitState_init permissiveConfig⟩, ?_⟩
  exact reference_effect_reachable

end SecarchMediation