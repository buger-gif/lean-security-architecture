/-
# 伴随定理：满足性实例、区分反例、必要性与非空虚性

本文件为信任边界理论包的 P2 伴随定理层，配合 `Theorems/TrustBoundary.lean` 的四条安全条目：

1. 满足性（satisfiableBy）：参考机制 `refMech` 与参考配置 `refCfg` 构成真实满足实例，
   说明条目定理的前提非空、结论非空虚；
2. 区分反例（discriminates）：放松机制语义（`MechanismCorrect` 不成立）或放松配置匹配
   （`ConfigMatches` 不成立）后，对应不变量在同一运行上被破坏；
3. 必要性：至少一条机制必要性（机制正确性为假 ⇒ 认证绑定不变量破）与一条配置必要性
   （配置不匹配 ⇒ 令牌语境不变量破）；
4. 非空虚性：参考机制存在初始状态与可达状态。

与安全条目一致，这里仍然只把密码学原语视为不可攻破的基础假设（`primitiveAssumption`），
不形式化密码学、不声称任何算法安全；算法选择（`selectedAlg`/`allowedAlgs`）是配置项，
`algorithm_agility` 说明它可以在允许集合内更换。
-/

import SecarchCore

import SecarchTrustBoundary.Interface
import SecarchTrustBoundary.Model
import SecarchTrustBoundary.Theorems.TrustBoundary
import SecarchTrustBoundary.Threats

namespace SecarchTrustBoundary

/-! ## 一、参考配置与参考机制实例 -/

/-- 参考配置：演示用的 issuer / audience / 算法白名单 / 令牌最长有效期。

`selectedAlg := "ES256"` 在 `allowedAlgs` 白名单内，令牌有效期为 300 秒。
这些具体值只用于构造满足性实例，不对应任何真实部署。 -/
def refCfg : Config where
  issuer := "issuer.example"
  audience := "api.example"
  allowedAlgs := ["ES256", "RS256"]
  selectedAlg := "ES256"
  maxTokenAge := 300

/-- 参考机制满足配置匹配：选定算法在允许集合内、issuer 与 audience 不同、
令牌有效期为正、`checkToken` 恰好在令牌语境完全匹配时返回 `true`。 -/
theorem refCfgMatches : ConfigMatches (refMech refCfg) refCfg := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · decide
  · intro tok
    simp only [refCheckToken, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq,
      and_assoc]

/-- 演示算法敏捷性的换算法配置：白名单不变，只用白名单里的 `RS256`。 -/
def refCfgRsa : Config :=
  { refCfg with selectedAlg := "RS256" }

/-- 换算法后的参考机制同样满足配置匹配：算法选择是配置项，可更换。 -/
theorem refCfgRsaMatches : ConfigMatches (refMech refCfgRsa) refCfgRsa := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · decide
  · intro tok
    simp only [refCheckToken, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq,
      and_assoc]

/-- 算法敏捷性：同一机制语义下，白名单内两种不同 `selectedAlg` 都能构成
`ConfigMatches` 满足实例（算法选择不写死在机制里）。 -/
theorem algorithm_agility :
    ConfigMatches (refMech refCfg) refCfg ∧
      ConfigMatches (refMech refCfgRsa) refCfgRsa :=
  ⟨refCfgMatches, refCfgRsaMatches⟩

/-! ## 二、满足性实例（satisfiableBy） -/

/-- 认证绑定条目存在满足实例：参考机制 + 参考配置 + 本包威胁模型。 -/
theorem auth_binding_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant
          (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
          (AuthBinding M cfg) := by
  refine ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    ?_, ?_, ?_, ?_⟩
  · exact refMechCorrect refCfg
  · exact refCfgMatches
  · exact threatModelCovers (refMech refCfg) refCfg
  · exact auth_binding (refMech refCfg) refCfg _ (refMechCorrect refCfg)
      refCfgMatches (threatModelCovers (refMech refCfg) refCfg)

/-- 令牌语境绑定条目存在满足实例。 -/
theorem token_context_bound_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant
          (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
          (TokenContextBound M cfg) := by
  refine ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    ?_, ?_, ?_, ?_⟩
  · exact refMechCorrect refCfg
  · exact refCfgMatches
  · exact threatModelCovers (refMech refCfg) refCfg
  · exact token_context_bound (refMech refCfg) refCfg _ (refMechCorrect refCfg)
      refCfgMatches (threatModelCovers (refMech refCfg) refCfg)

/-- 重放不可产生新效果条目存在满足实例。 -/
theorem replay_impossible_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant
          (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
          (ReplayImpossible M cfg) := by
  refine ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    ?_, ?_, ?_, ?_⟩
  · exact refMechCorrect refCfg
  · exact refCfgMatches
  · exact threatModelCovers (refMech refCfg) refCfg
  · exact replay_impossible (refMech refCfg) refCfg _ (refMechCorrect refCfg)
      refCfgMatches (threatModelCovers (refMech refCfg) refCfg)

/-- 混淆代理不可行条目存在满足实例。 -/
theorem confused_deputy_impossible_satisfiable :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant
          (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
          (ConfusedDeputyImpossible M cfg) := by
  refine ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    ?_, ?_, ?_, ?_⟩
  · exact refMechCorrect refCfg
  · exact refCfgMatches
  · exact threatModelCovers (refMech refCfg) refCfg
  · exact confused_deputy_impossible (refMech refCfg) refCfg _ (refMechCorrect refCfg)
      refCfgMatches (threatModelCovers (refMech refCfg) refCfg)

/-! ## 三、非空虚性 -/

/-- 参考机制存在初始状态。 -/
theorem refInit_nonempty : ∃ s, (refMech refCfg).init s :=
  ⟨refEmpty, refEmpty_init refCfg⟩

/-- 参考机制非空虚：存在从初始状态可达的状态（初始状态本身即可达）。 -/
theorem nonvacuity :
    SecarchCore.Nonvacuous (refMech refCfg).step (refMech refCfg).init :=
  SecarchCore.nonvacuous_of_init refInit_nonempty


/-! ## 四、区分反例与必要性

必要性分两类：机制必要性（放松 `MechanismCorrect` ⇒ 不变量破）与配置必要性
（放松 `ConfigMatches` ⇒ 不变量破）。为了让区分反例直接对应条目定理的结论形状，
下面用单元素威胁模型 `anyStepThreats` 把「机制自身的迁移关系」写成威胁闭包：
它的攻击恰好是机制的迁移，于是攻击闭包的可达状态与机制自身的可达状态一致。
-/

/-- 单元素威胁模型：其「攻击」恰好是机制自身的迁移关系。用它把区分反例写成
条目定理结论的形状（威胁闭包上的不变量）。 -/
def anyStepThreats (M : Mechanism) : List (SecarchCore.ThreatVector M.State M.Event) :=
  [{ id := "TV-ANY-STEP", attack := fun s e s' => M.step s e s' }]

/-- `anyStepThreats` 捕获机制的所有迁移。 -/
theorem anyStepThreats_covers (M : Mechanism) :
    SecarchCore.ThreatModelCovers M.step (anyStepThreats M) := by
  intro tv htv s e s' hstep
  simp only [anyStepThreats, List.mem_singleton] at htv
  subst htv
  exact hstep

/-- 机制的一步迁移被 `anyStepThreats` 的攻击闭包捕获。 -/
theorem anyStepThreats_sub (M : Mechanism) :
    ∀ s e s', M.step s e s' → AttackClosure M (anyStepThreats M) s e s' := by
  intro s e s' hstep
  exact ⟨{ id := "TV-ANY-STEP", attack := fun s e s' => M.step s e s' },
    by simp only [anyStepThreats, List.mem_singleton], hstep⟩

/-- 迁移关系包含时，可达状态也包含：`step₁ ⊆ step₂` ⇒ `Reachable step₁ ⊆ Reachable step₂`。 -/
theorem reachable_le {S E : Type} {step₁ step₂ : S → E → S → Prop} {init : S → Prop}
    (h : ∀ s e s', step₁ s e s' → step₂ s e s') :
    ∀ s, SecarchCore.Reachable step₁ init s → SecarchCore.Reachable step₂ init s := by
  intro s hs
  induction hs with
  | init h' => exact SecarchCore.Reachable.init h'
  | step hr hstep ih => exact SecarchCore.Reachable.step ih (h _ _ _ hstep)

/-- 机制自身可达的状态，在 `anyStepThreats` 诱导的攻击闭包下同样可达。 -/
theorem reachable_anyStepThreats (M : Mechanism) {s : M.State}
    (hs : SecarchCore.Reachable M.step M.init s) :
    SecarchCore.Reachable (AttackClosure M (anyStepThreats M)) M.init s :=
  reachable_le (anyStepThreats_sub M) s hs

/-! ### 4.1 机制必要性：放开机制语义后认证绑定不变量被破坏 -/

/-- 一个违反机制语义契约的机制：它把「通道 `c0` 上的凭证」记为一份自己声明
绑定到 `evil` 通道的凭证，且认证事件的通道与凭证通道不一致。它既不满足
`InitEmpty`/`AuthStep` 契约，也直接破坏认证绑定不变量。 -/
def badAuthMech : Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => True
  kind := fun _ => .authenticate
  caller := fun _ => some { subject := "alice", channel := "evil" }
  channel := fun _ => some "c0"
  claimedIdentity := fun _ => some "alice"
  boundIdentity := fun _ => some "alice"
  chanBound := fun _ _ => some "alice"
  chanCred := fun _ _ => some { subject := "alice", channel := "evil" }
  token := fun _ => none
  onBehalfOf := fun _ => none
  action := fun _ => none
  tokenOn := fun _ _ => none
  seenNonce := fun _ _ => False
  seqNo := fun _ _ => 0
  authorizedFor := fun _ _ _ _ => False
  actedFor := fun _ _ _ _ => False
  checkToken := fun _ _ => false

/-- 该机制不满足机制语义契约（初始状态已带通道绑定，`InitEmpty` 不成立）。 -/
theorem badAuth_not_correct : ¬ MechanismCorrect badAuthMech refCfg := by
  intro hMC
  obtain ⟨hb, _hc, _ht, _hn, _hq, _ha⟩ := hMC.initEmpty () trivial
  have hbad : badAuthMech.chanBound () "c0" = none := hb "c0"
  have hsome : badAuthMech.chanBound () "c0" = some "alice" := rfl
  rw [hsome] at hbad
  cases hbad

/-- 认证绑定不变量在该机制上被破坏（初始状态即可达，攻击闭包下同样可达）。 -/
theorem badAuth_not_invariant :
    ¬ SecarchCore.Invariant (AttackClosure badAuthMech (anyStepThreats badAuthMech))
        badAuthMech.init (AuthBinding badAuthMech refCfg) := by
  intro hinv
  have hreach : SecarchCore.Reachable
      (AttackClosure badAuthMech (anyStepThreats badAuthMech))
      badAuthMech.init () :=
    reachable_anyStepThreats badAuthMech
      (SecarchCore.reachable_init (by trivial : badAuthMech.init ()))
  have hb := hinv () hreach
  have hpos : badAuthMech.chanCred () "c0" =
      some { subject := "alice", channel := "evil" } := rfl
  have hpair := hb "c0" { subject := "alice", channel := "evil" } hpos
  exact absurd hpair.1 (by decide)

/-- **机制必要性**：存在一个 `MechanismCorrect` 为假的机制，其认证绑定不变量
（攻击闭包上）同时被破坏。 -/
theorem mechanism_necessary :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (AuthBinding M cfg) :=
  ⟨badAuthMech, refCfg, badAuth_not_correct, badAuth_not_invariant⟩

/-! ### 4.2 配置必要性：配置不匹配后令牌语境绑定不变量被破坏 -/

/-- 一个语境不符的令牌：issuer 不是配置的 issuer，算法不在允许集合内。 -/
def badTok : Token where
  issuer := "evil.example"
  audience := "api.example"
  subject := "alice"
  alg := "none"
  nonce := "n0"
  seq := 0
  age := 10

/-- 一个丢弃令牌语境检查的机制：`tokenOn` 总返回 `badTok`，`checkToken` 恒真。 -/
def badTokenMech : Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => True
  kind := fun _ => .call
  caller := fun _ => some { subject := "alice", channel := "c0" }
  channel := fun _ => some "c0"
  token := fun _ => some badTok
  claimedIdentity := fun _ => none
  boundIdentity := fun _ => none
  onBehalfOf := fun _ => none
  action := fun _ => none
  chanBound := fun _ _ => some "alice"
  chanCred := fun _ _ => some { subject := "alice", channel := "c0" }
  tokenOn := fun _ _ => some badTok
  seenNonce := fun _ _ => False
  seqNo := fun _ _ => 0
  authorizedFor := fun _ _ _ _ => False
  actedFor := fun _ _ _ _ => False
  checkToken := fun _ _ => true

/-- 该机制与参考配置不匹配：`checkToken` 恒真，但 `badTok` 的 issuer 不符，
`checkToken_iff` 的「恒真 ⇒ 语境匹配」方向不成立。 -/
theorem badToken_not_config : ¬ ConfigMatches badTokenMech refCfg := by
  intro h
  have htrue : badTokenMech.checkToken refCfg badTok = true := rfl
  have hreq := (h.checkToken_iff badTok).mp htrue
  have h1 : badTok.issuer = refCfg.issuer := hreq.1
  exact absurd h1 (by decide)

/-- 令牌语境绑定不变量在该机制上被破坏（初始状态即可达）。 -/
theorem badToken_not_invariant :
    ¬ SecarchCore.Invariant (AttackClosure badTokenMech (anyStepThreats badTokenMech))
        badTokenMech.init (TokenContextBound badTokenMech refCfg) := by
  intro hinv
  have hreach : SecarchCore.Reachable
      (AttackClosure badTokenMech (anyStepThreats badTokenMech))
      badTokenMech.init () :=
    reachable_anyStepThreats badTokenMech
      (SecarchCore.reachable_init (by trivial : badTokenMech.init ()))
  have hb := hinv () hreach
  have hpos : badTokenMech.tokenOn () "c0" = some badTok := rfl
  have hctx := hb "c0" badTok hpos
  have halg : badTok.alg ∈ refCfg.allowedAlgs := hctx.2.2.1
  exact absurd halg (by decide)

/-- **配置必要性**：存在一个 `ConfigMatches` 为假的机制/配置组合，其令牌语境
绑定不变量（攻击闭包上）同时被破坏。 -/
theorem config_necessary :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (TokenContextBound M cfg) :=
  ⟨badTokenMech, refCfg, badToken_not_config, badToken_not_invariant⟩

/-! ### 4.3 重放事件的区分反例 -/

/-- 一个让所有迁移都发生的机制（`step` 恒真、事件全为 replay），因而重放事件
会产生非恒等迁移。 -/
def badReplayMech : Mechanism where
  State := Bool
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => True
  kind := fun _ => .replay
  caller := fun _ => none
  channel := fun _ => none
  token := fun _ => none
  claimedIdentity := fun _ => none
  boundIdentity := fun _ => none
  onBehalfOf := fun _ => none
  action := fun _ => none
  chanBound := fun _ _ => none
  chanCred := fun _ _ => none
  tokenOn := fun _ _ => none
  seenNonce := fun _ _ => False
  seqNo := fun _ _ => 0
  authorizedFor := fun _ _ _ _ => False
  actedFor := fun _ _ _ _ => False
  checkToken := fun _ _ => false

/-- 该机制不满足机制语义契约（`ReplayStep` 要求重放是恒等迁移）。 -/
theorem badReplay_not_correct : ¬ MechanismCorrect badReplayMech refCfg := by
  intro hMC
  have hbad : false = true := hMC.replayStep true () false trivial rfl
  exact absurd hbad (by decide)

/-- 重放不可能不变量在该机制上被破坏（存在把状态 `true` 迁到 `false` 的重放事件）。 -/
theorem badReplay_not_invariant :
    ¬ SecarchCore.Invariant (AttackClosure badReplayMech (anyStepThreats badReplayMech))
        badReplayMech.init (ReplayImpossible badReplayMech refCfg) := by
  intro hinv
  have hreach : SecarchCore.Reachable
      (AttackClosure badReplayMech (anyStepThreats badReplayMech))
      badReplayMech.init true :=
    reachable_anyStepThreats badReplayMech
      (SecarchCore.reachable_init (by trivial : badReplayMech.init true))
  have hb := hinv true hreach
  have hsecond := hb.2
  have hbad : false = true := hsecond () rfl false trivial
  exact absurd hbad (by decide)

/-! ### 4.4 混淆代理的区分反例 -/

/-- 一个把「alice 代表 bob 执行 read」写死为已发生代表行为的机制：
代表行为日志不依赖显式授权。 -/
def badDeputyMech : Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => True
  kind := fun _ => .delegateCall
  caller := fun _ => none
  channel := fun _ => none
  token := fun _ => none
  claimedIdentity := fun _ => none
  boundIdentity := fun _ => none
  onBehalfOf := fun _ => none
  action := fun _ => none
  chanBound := fun _ _ => none
  chanCred := fun _ _ => none
  tokenOn := fun _ _ => none
  seenNonce := fun _ _ => False
  seqNo := fun _ _ => 0
  authorizedFor := fun _ _ _ _ => False
  actedFor := fun _ a b act => a = "alice" ∧ b = "bob" ∧ act = "read"
  checkToken := fun _ _ => false

/-- 该机制不满足机制语义契约（初始状态已带代表行为日志，`InitEmpty` 不成立）。 -/
theorem badDeputy_not_correct : ¬ MechanismCorrect badDeputyMech refCfg := by
  intro hMC
  obtain ⟨_hb, _hc, _ht, _hn, _hq, ha⟩ := hMC.initEmpty () trivial
  exact ha "alice" "bob" "read" (by simp [badDeputyMech])

/-- 委托混淆不变量在该机制上被破坏：存在「alice 代表 bob」的代表行为，
但 alice ≠ bob 且没有显式授权。 -/
theorem badDeputy_not_invariant :
    ¬ SecarchCore.Invariant (AttackClosure badDeputyMech (anyStepThreats badDeputyMech))
        badDeputyMech.init (ConfusedDeputyImpossible badDeputyMech refCfg) := by
  intro hinv
  have hreach : SecarchCore.Reachable
      (AttackClosure badDeputyMech (anyStepThreats badDeputyMech))
      badDeputyMech.init () :=
    reachable_anyStepThreats badDeputyMech
      (SecarchCore.reachable_init (by trivial : badDeputyMech.init ()))
  have hb := hinv () hreach
  have hacted : badDeputyMech.actedFor () "alice" "bob" "read" := by
    simp [badDeputyMech]
  have hres := hb "alice" "bob" "read" hacted
  rcases hres with h | h
  · exact absurd h (by decide)
  · exact h

/-! ### 4.5 四条条目的区分反例（discriminates） -/

/-- 认证绑定条目的区分反例：放松机制前提（`MechanismCorrect` 不成立）后，
认证绑定不变量在攻击闭包上被破坏。 -/
theorem auth_binding_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (AuthBinding M cfg) :=
  mechanism_necessary

/-- 令牌语境绑定条目的区分反例：放松配置前提（`ConfigMatches` 不成立）后，
令牌语境绑定不变量在攻击闭包上被破坏。 -/
theorem token_context_bound_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (TokenContextBound M cfg) :=
  config_necessary

/-- 重放不可能条目的区分反例：放松机制前提后，重放不可能不变量被破坏。 -/
theorem replay_impossible_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (ReplayImpossible M cfg) :=
  ⟨badReplayMech, refCfg, badReplay_not_correct, badReplay_not_invariant⟩

/-- 混淆代理不可能条目的区分反例：放松机制前提后，委托混淆不变量被破坏。 -/
theorem confused_deputy_impossible_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (ConfusedDeputyImpossible M cfg) :=
  ⟨badDeputyMech, refCfg, badDeputy_not_correct, badDeputy_not_invariant⟩

end SecarchTrustBoundary