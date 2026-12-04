import SecarchCore.Basic
import SecarchCore.Threats
import SecarchMediation.Interface

/-!
# SecarchMediation.Model — 参考实现模型与不变量定义

本文件给出 `secarch-mediation` 的**参考实现模型**与六条不变量：

- `State`：策略代数 `gen`、撤销名单 `revoked`、PEP 在位标志 `pepOn`、
  有效凭据 `tokens`、检查记录 `checks`、执行记录 `effects`；
- `Event`：`check r`（PEP 请 PDP 判定）、`commit r`（执行已裁决请求）、
  `advance subj`（策略推进/撤销主体，清空全部旧凭据）；
- `ReferenceStep cfg`：参考迁移关系，忠实实现"先检查、后执行"；
- `referenceMechanism cfg`：把参考迁移关系打包成 `Mechanism` 接口。

模型刻意保持最小化：撤销用"主体出现在 `revoked` 名单"表征，策略变化用
自然数代数 `gen` 表征（凭据带代数，代数变化后旧凭据不再匹配），
状态与迁移都是可判定的有限结构，便于构造反例。

## 不变量

六条不变量与 SPEC §5.2 的条目一一对应，见各 `def` 的文档注释；它们都只
断言**历史记录/当前状态**的性质，不直接引用实现控制流，从而可以被不同
机制实现复用。
-/

namespace SecarchMediation

/-! ### 参考实现状态与事件 -/

/-- 参考实现状态。 -/
structure State where
  /-- 当前策略代数。 -/
  gen : Nat
  /-- 当前被撤销的主体。 -/
  revoked : List Subject
  /-- PEP 是否在位。 -/
  pepOn : Bool
  /-- 有效凭据表：请求 × 签发代数。 -/
  tokens : List (Request × Nat)
  /-- 检查历史。 -/
  checks : List CheckRecord
  /-- 执行历史。 -/
  effects : List EffectRecord
  deriving DecidableEq, Repr

/-- 参考实现事件。 -/
inductive Event where
  /-- 检查事件：PEP 请 PDP 对请求做判定。 -/
  | check (r : Request)
  /-- 执行事件：执行一个已裁决（且被允许）的请求。 -/
  | commit (r : Request)
  /-- 管理事件：推进策略代数并撤销一个主体。 -/
  | advance (subj : Subject)
  deriving DecidableEq, Repr

/-- 事件携带的请求投影（参考实现）。 -/
def eventRequest : Event → Option Request
  | .check r => some r
  | .commit r => some r
  | .advance _ => none

/-- 事件施加的效果投影（参考实现）。 -/
def eventEffect : Event → Option Effect
  | .check _ => none
  | .commit r => some { req := r }
  | .advance _ => none

/-- 参考实现初始状态谓词：代数 0、无撤销、无凭据/历史、PEP 与配置一致。 -/
structure ReferenceInit (cfg : Config) (s : State) : Prop where
  /-- 初始策略代数为 0。 -/
  gen : s.gen = 0
  /-- 初始无撤销主体。 -/
  revoked : s.revoked = []
  /-- 初始 PEP 状态与配置一致。 -/
  pepOn : s.pepOn = cfg.pepEnabled
  /-- 初始无凭据。 -/
  tokens : s.tokens = []
  /-- 初始无检查历史。 -/
  checks : s.checks = []
  /-- 初始无执行历史。 -/
  effects : s.effects = []

/-- 参考实现初始状态。 -/
def referenceInitState (cfg : Config) : State where
  gen := 0
  revoked := []
  pepOn := cfg.pepEnabled
  tokens := []
  checks := []
  effects := []

/-- 参考实现迁移关系：先检查、后执行、管理事件推进代数并清空凭据。 -/
inductive ReferenceStep (cfg : Config) : State → Event → State → Prop where
  /-- 检查：记录 PDP 判定；`allow` 时签发同代凭据，`deny` 时清掉旧凭据（无可用许可）。 -/
  | check (s : State) (r : Request) :
      ReferenceStep cfg s (.check r)
        { s with
            checks := s.checks ++ [{ req := r, dec := pdpDecide cfg s.revoked r, gen := s.gen }]
            tokens :=
              if pdpDecide cfg s.revoked r = .allow then (r, s.gen) :: s.tokens else s.tokens }
  /-- 执行：要求 PEP 在位、持当前代凭据、PDP 判定为 allow。 -/
  | commit (s : State) (r : Request)
      (_hpep : s.pepOn = true)
      (_htok : (r, s.gen) ∈ s.tokens)
      (hdec : pdpDecide cfg s.revoked r = .allow) :
      ReferenceStep cfg s (.commit r)
        { s with
            effects :=
              s.effects ++
                [{ req := r
                   pepDec := pdpDecide cfg s.revoked r
                   pdpDec := pdpDecide cfg s.revoked r
                   checkGen := s.gen
                   useGen := s.gen
                   pepOn := s.pepOn }] }
  /-- 管理：推进策略代数、登记撤销主体、清空全部旧凭据。 -/
  | advance (s : State) (subj : Subject) :
      ReferenceStep cfg s (.advance subj)
        { s with
            gen := s.gen + 1
            revoked := subj :: s.revoked
            tokens := [] }

/-- 参考实现打包为机制接口。 -/
def referenceMechanism (cfg : Config) : Mechanism where
  State := State
  Event := Event
  init := ReferenceInit cfg
  step := ReferenceStep cfg
  request := eventRequest
  decision := fun s r => pdpDecide cfg s.revoked r
  effect := eventEffect
  gen := fun s => s.gen
  revoked := fun s => s.revoked
  pepOn := fun s => s.pepOn
  tokens := fun s => s.tokens
  checks := fun s => s.checks
  effects := fun s => s.effects

/-! ### 参考实现：事件投影化简引理 -/

@[simp] theorem eventRequest_check (r : Request) : eventRequest (.check r) = some r := rfl

@[simp] theorem eventRequest_commit (r : Request) : eventRequest (.commit r) = some r := rfl

@[simp] theorem eventRequest_advance (subj : Subject) : eventRequest (.advance subj) = none := rfl

@[simp] theorem eventEffect_check (r : Request) : eventEffect (.check r) = none := rfl

@[simp] theorem eventEffect_commit (r : Request) : eventEffect (.commit r) = some { req := r } := rfl

@[simp] theorem eventEffect_advance (subj : Subject) : eventEffect (.advance subj) = none := rfl

/-! ### 参考实现：机制契约各分量的证明 -/

/-- 参考实现满足检查步语义。 -/
theorem refStep_check_sound (cfg : Config) (s s' : State) (e : Event) (r : Request)
    (hstep : ReferenceStep cfg s e s')
    (hreq : eventRequest e = some r) (heff : eventEffect e = none) :
    s'.checks = s.checks ++ [{ req := r, dec := pdpDecide cfg s.revoked r, gen := s.gen }]
    ∧ s'.tokens = (if pdpDecide cfg s.revoked r = .allow then (r, s.gen) :: s.tokens else s.tokens)
    ∧ s'.gen = s.gen
    ∧ s'.revoked = s.revoked
    ∧ s'.pepOn = s.pepOn
    ∧ s'.effects = s.effects := by
  cases hstep with
  | check r0 =>
      simp only [eventRequest, Option.some.injEq] at hreq
      subst hreq
      simp only [eventEffect] at heff
      exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
  | commit r0 hpep htok hdec =>
      simp only [eventEffect] at heff
      cases heff
  | advance subj =>
      simp only [eventRequest] at hreq
      cases hreq

/-- 参考实现满足执行步语义。 -/
theorem refStep_effect_sound (cfg : Config) (s s' : State) (e : Event) (ef : Effect)
    (hstep : ReferenceStep cfg s e s') (heff : eventEffect e = some ef) :
    eventRequest e = some ef.req
    ∧ s.pepOn = true
    ∧ (ef.req, s.gen) ∈ s.tokens
    ∧ pdpDecide cfg s.revoked ef.req = .allow
    ∧ s'.effects = s.effects ++
        [{ req := ef.req
           pepDec := pdpDecide cfg s.revoked ef.req
           pdpDec := pdpDecide cfg s.revoked ef.req
           checkGen := s.gen
           useGen := s.gen
           pepOn := s.pepOn }]
    ∧ s'.gen = s.gen
    ∧ s'.revoked = s.revoked
    ∧ s'.pepOn = s.pepOn
    ∧ s'.checks = s.checks
    ∧ s'.tokens = s.tokens := by
  cases hstep with
  | check r0 =>
      simp only [eventEffect] at heff
      cases heff
  | commit r0 hpep htok hdec =>
      simp only [eventEffect, Option.some.injEq] at heff
      subst heff
      exact ⟨rfl, hpep, htok, hdec, rfl, rfl, rfl, rfl, rfl, rfl⟩
  | advance subj =>
      simp only [eventEffect] at heff
      cases heff

/-- 参考实现满足管理步语义。 -/
theorem refStep_admin_sound (cfg : Config) (s s' : State) (e : Event)
    (hstep : ReferenceStep cfg s e s')
    (hreq : eventRequest e = none) (heff : eventEffect e = none) :
    s'.gen = s.gen + 1
    ∧ (∀ x : Subject, x ∈ s.revoked → x ∈ s'.revoked)
    ∧ s'.tokens = []
    ∧ s'.checks = s.checks
    ∧ s'.effects = s.effects
    ∧ s'.pepOn = s.pepOn := by
  cases hstep with
  | check r0 =>
      simp only [eventRequest] at hreq
      cases hreq
  | commit r0 hpep htok hdec =>
      simp only [eventRequest] at hreq
      cases hreq
  | advance subj =>
      simp only [eventRequest] at hreq
      simp only [eventEffect] at heff
      exact ⟨rfl, by intro x hx; exact List.mem_cons_of_mem _ hx, rfl, rfl, rfl, rfl⟩

/-- 参考实现满足机制契约。 -/
theorem referenceMechanism_correct (cfg : Config) :
    MechanismCorrect (referenceMechanism cfg) cfg := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro s r
    rfl
  · intro s e s' r hstep hreq heff
    exact refStep_check_sound cfg s s' e r hstep hreq heff
  · intro s e s' ef hstep heff
    exact refStep_effect_sound cfg s s' e ef hstep heff
  · intro s e s' hstep hreq heff
    exact refStep_admin_sound cfg s s' e hstep hreq heff

/-- 参考实现的初始状态满足 `ReferenceInit`。 -/
theorem referenceInitState_init (cfg : Config) : ReferenceInit cfg (referenceInitState cfg) :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 参考实现在良构配置上满足配置契约。 -/
theorem referenceMechanism_configMatches (cfg : Config)
    (hd : cfg.defaultDeny = true) (hp : cfg.pepEnabled = true) :
    ConfigMatches (referenceMechanism cfg) cfg := by
  refine ⟨hd, hp, ?_⟩
  intro s hs
  exact ⟨hs.gen, hs.revoked, hs.tokens, hs.checks, hs.effects, hs.pepOn⟩

/-! ### 不变量定义 -/

/-- 不变量 1（complete-mediation）：每个执行效果都必须有对应的 allow 检查记录。 -/
def CompleteMediation (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ ef, ef ∈ M.effects s →
    ∃ c, c ∈ M.checks s ∧ c.req = ef.req ∧ c.dec = .allow ∧ c.gen = ef.checkGen

/-- 不变量 2（default-deny）：PDP 无匹配规则时判定必须为拒绝。 -/
def DefaultDeny (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ r, cfg.pdpPolicy r = none → M.decision s r = .deny

/-- 不变量 3（pep-pdp-consistent）：执行点采用的判定与 PDP 判定一致。 -/
def PepPdpConsistent (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ ef, ef ∈ M.effects s → ef.pepDec = ef.pdpDec

/-- 不变量 4（no-bypass）：执行效果一律经过在位的 PEP。 -/
def NoBypass (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ ef, ef ∈ M.effects s → ef.pepOn = true

/-- 凭据新鲜性：凭据表只含当前代凭据。 -/
def TokenCurrent (M : Mechanism) (s : M.State) : Prop :=
  ∀ (r : Request) (g : Nat), (r, g) ∈ M.tokens s → g = M.gen s

/-- 撤销即时生效：被撤销主体的任何请求判定为拒绝。 -/
def RevokedDenied (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ r, r.subject ∈ M.revoked s → M.decision s r = .deny

/-- 不变量 5（revocation-effective）：凭据全为当前代，且被撤销主体一律拒绝。 -/
def RevocationEffective (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  TokenCurrent M s ∧ RevokedDenied M cfg s

/-- 不变量 6（toctou-free）：决策与执行基于同一状态，无 check-use 间隙。 -/
def ToctouFree (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ ef, ef ∈ M.effects s → ef.checkGen = ef.useGen

/-- 辅助不变量：凭据表中的每条凭据都有对应的 allow 检查记录。 -/
def TokenSound (M : Mechanism) (s : M.State) : Prop :=
  ∀ (r : Request) (g : Nat), (r, g) ∈ M.tokens s →
    ∃ c, c ∈ M.checks s ∧ c.req = r ∧ c.dec = .allow ∧ c.gen = g

end SecarchMediation