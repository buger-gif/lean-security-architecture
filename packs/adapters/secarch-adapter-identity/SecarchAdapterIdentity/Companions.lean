import SecarchAdapterIdentity.Theorems

/-!
# SecarchAdapterIdentity.Companions — 配套对照定理

本文件给出 `Pack.lean` 条目所需的四类配套证据：

1. **可满足性（satisfiable）**：每类条目都有具体见证——用理论包参考机制
   `refMech` + 参考配置 `refCfg` 与威胁向量表 `threatVectors`，证明该条目的
   三前提同时成立、不变量非空；
2. **机制必要性（mechanism necessity）**：本适配器的具体反例机制
   `badInitMech`——它把参考模型的初始状态换成一个"通道绑定与凭据主体不一致"
   的部署状态，违反 `MechanismCorrect` 的 `initEmpty` 子句；于是认证绑定不变量
   在初始状态就被破坏，说明机制登记前提 `A-MECH-trust-boundary` 不可省；
3. **配置必要性（config necessity）**：反例配置 `laxNoAudience`（不校验 `aud`
   且算法白名单为空）不满足 `ConfigMatches`；且用具体模型路径（认证 → 校验一条
   `aud`/算法不受约束的 JWT）可以到达"通道上生效令牌的算法不在白名单"的状态，
   从而破坏 `TokenContextBound`，说明配置匹配前提 `A-CFG-identity` 不可省；
4. **区分反例（discriminates）**：为四条实例化条目的条目层区分反例提供统一包装，
   供 `Pack.lean` 的 `discriminates` 字段引用。

注意：机制正确性 `MechanismCorrect` 本身是**登记前提**（见 `Assumptions.lean`），
本包不证明它；第 2 类反例只说明"如果缺少该前提，绑定会被破坏"，这是公理式前提的
必要性证据，不是本模型正确性的反例。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-! ## 反例配置的必要性 -/

/-- `laxNoAudience` 不满足 `ConfigMatches`：选定算法 `"RS256"` 不在空白名单中。 -/
theorem laxNoAudience_not_config_matches :
    ¬ ConfigMatches (identityMech laxNoAudience) laxNoAudience := by
  intro h
  exact absurd h.selectedAlg_mem (by simp [laxNoAudience])

/-! ## 具体模型路径：lax 配置下接受一条越权令牌 -/

/-- 示例凭据：通道 `"c0"` 上的主体 `"alice"`（对应 OIDC 已认证会话）。 -/
def exampleCred : Credential := { subject := "alice", channel := "c0" }

/-- 示例令牌：`aud` 为空串（与 `laxNoAudience.audience` 一致，即"不校验 aud"），
`alg` 为 `"RS256"`（不在 `laxNoAudience.allowedAlgs` 中），`jti`/`seq` 合法。 -/
def laxToken : Token where
  issuer := "issuer.example"
  audience := ""
  subject := "alice"
  alg := "RS256"
  nonce := "jti-lax-0001"
  seq := 0
  age := 10

/-- 认证后的状态：通道 `"c0"` 绑定 `"alice"`。 -/
def boundExample : State := bindChannel emptyState "c0" exampleCred

/-- 接受 `laxToken` 后的状态：令牌被写入通道生效槽。 -/
def laxAccepted : State := acceptToken boundExample "c0" laxToken

/-- `laxNoAudience` 下 `identityCheckToken` 对 `laxToken` 返回 `true`（`aud` 约定一致、
`alg` 与选定算法一致、未过期）——这正是"关闭 aud 绑定 + 白名单空"的误配置效果。 -/
theorem lax_checkToken_eq :
    identityCheckToken laxNoAudience laxToken = true := by
  decide

/-- 认证步可达：空状态经 `authenticate` 到达 `boundExample`。 -/
theorem lax_auth_step :
    (identityMech laxNoAudience).step emptyState (.authenticate "c0" exampleCred) boundExample := by
  simp [boundExample, exampleCred]

/-- 校验步可达：`boundExample` 经带令牌的 `call` 到达 `laxAccepted`（令牌校验通过，
写入通道生效槽）。 -/
theorem lax_accept_step :
    (identityMech laxNoAudience).step boundExample
      (.call "c0" exampleCred (some laxToken) "read") laxAccepted := by
  rw [identityMech_step_apply, identityStep_call_some]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · simp [boundExample, bindChannel, emptyState]
  · simp [boundExample, bindChannel, emptyState]
  · exact lax_checkToken_eq
  · rfl
  · simp [boundExample, bindChannel, emptyState]
  · simp [boundExample, bindChannel, emptyState, laxToken]

/-- `boundExample` 在机制迁移下可达。 -/
theorem lax_bound_reachable :
    SecarchCore.Reachable (identityMech laxNoAudience).step
      (identityMech laxNoAudience).init boundExample :=
  SecarchCore.reachable_step
    (SecarchCore.reachable_init (by rfl : (identityMech laxNoAudience).init emptyState))
    lax_auth_step

/-- `laxAccepted` 在机制迁移下可达（认证 → 校验两步）。 -/
theorem lax_accepted_reachable :
    SecarchCore.Reachable (identityMech laxNoAudience).step
      (identityMech laxNoAudience).init laxAccepted :=
  SecarchCore.reachable_step lax_bound_reachable lax_accept_step

/-- 配置必要性（令牌语境绑定）：存在配置不匹配的部署，其可达状态上
`TokenContextBound` 被破坏——通道生效令牌的算法不在白名单。 -/
theorem lax_no_audience_breaks_token_context_bound :
    ¬ SecarchCore.Invariant
        (AttackClosure (identityMech laxNoAudience) (anyStepThreats (identityMech laxNoAudience)))
        (identityMech laxNoAudience).init
        (TokenContextBound (identityMech laxNoAudience) laxNoAudience) := by
  intro hinv
  have hreach :=
    SecarchTrustBoundary.reachable_anyStepThreats (identityMech laxNoAudience) lax_accepted_reachable
  have hctx := hinv laxAccepted hreach
  have hb : (identityMech laxNoAudience).tokenOn laxAccepted "c0" = some laxToken := by
    simp [laxAccepted, acceptToken]
  have hbad := hctx "c0" laxToken hb
  exact absurd hbad.2.2.1 (by simp [laxNoAudience, laxToken])

/-- 配置必要性（存在性形式）：存在一份不满足 `ConfigMatches` 的配置，其部署上
`TokenContextBound` 不成立。 -/
theorem identity_config_necessity :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (TokenContextBound M cfg) :=
  ⟨identityMech laxNoAudience, laxNoAudience, laxNoAudience_not_config_matches,
    lax_no_audience_breaks_token_context_bound⟩

/-! ## 机制必要性：错误的初始状态破坏认证绑定 -/

/-- 错误凭据：主体与通道不一致（`"alice"` 声明在通道 `"c1"` 上）。 -/
def wrongCred : Credential := { subject := "alice", channel := "c1" }

/-- 错误部署的初始状态：通道 `"c0"` 绑定了主体 `"bob"`，但通道凭据却是
`wrongCred`（主体 `"alice"`、通道 `"c1"`）——违反了机制契约的 `initEmpty`。 -/
def badBoundState : State where
  sessions := fun c => if c = "c0" then some "bob" else none
  creds := fun c => if c = "c0" then some wrongCred else none
  tokens := fun _ => none
  jtiSeen := fun _ => false
  seqs := fun _ => 0
  authz := fun _ _ _ => false
  acted := fun _ _ _ => false
  issued := []

/-- 反例机制：与 RS256 身份模型相同，但初始状态被替换为 `badBoundState`。 -/
def badInitMech : Mechanism where
  State := State
  Event := Event
  init := fun s => s = badBoundState
  step := identityStep oidcRsaBaseline
  kind := kind
  caller := caller
  channel := channel
  token := token
  claimedIdentity := claimedIdentity
  boundIdentity := boundIdentity
  onBehalfOf := onBehalfOf
  action := action
  chanBound := chanBound
  chanCred := chanCred
  tokenOn := tokenOn
  seenNonce := seenNonce
  seqNo := seqNo
  authorizedFor := authorizedFor
  actedFor := actedFor
  checkToken := identityCheckToken

/-- 反例机制不满足 `MechanismCorrect`（`initEmpty` 子句被破坏）。 -/
theorem badInit_not_correct : ¬ MechanismCorrect badInitMech oidcRsaBaseline := by
  intro hMC
  obtain ⟨hinit, _, _, _, _, _⟩ := hMC.initEmpty badBoundState rfl
  have hbad : badInitMech.chanBound badBoundState "c0" = none := hinit "c0"
  have hsome : badInitMech.chanBound badBoundState "c0" = some "bob" := by
    show badBoundState.sessions "c0" = some "bob"
    simp [badBoundState]
  rw [hsome] at hbad
  cases hbad

/-- 反例机制破坏认证绑定不变量（初始状态即违反
`chanCred c = some cred → cred.channel = c`）。 -/
theorem badInit_not_invariant :
    ¬ SecarchCore.Invariant
        (AttackClosure badInitMech (anyStepThreats badInitMech))
        badInitMech.init (AuthBinding badInitMech oidcRsaBaseline) := by
  intro hinv
  have hreach :=
    SecarchTrustBoundary.reachable_anyStepThreats badInitMech
      (SecarchCore.reachable_init (by rfl : badInitMech.init badBoundState))
  have hbind := hinv badBoundState hreach
  have hcred : badInitMech.chanCred badBoundState "c0" = some wrongCred := by
    show badBoundState.creds "c0" = some wrongCred
    simp [badBoundState]
  have hpair := hbind "c0" wrongCred hcred
  exact absurd hpair.1 (by decide)

/-- 机制必要性（存在性形式）：存在不满足 `MechanismCorrect` 的机制，其部署上
`AuthBinding` 不成立。 -/
theorem identity_mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (AuthBinding M cfg) :=
  ⟨badInitMech, oidcRsaBaseline, badInit_not_correct, badInit_not_invariant⟩

/-! ## 可满足性见证（参考机制 + 参考配置） -/

/-- 认证绑定条目可满足：参考机制在参考配置下满足三前提，且不变量成立。 -/
theorem identity_auth_binding_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant (AttackClosure M tm) M.init (AuthBinding M cfg) :=
  ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    refMechCorrect refCfg, refCfgMatches, threatModelCovers (refMech refCfg) refCfg,
    auth_binding (refMech refCfg) refCfg _ (refMechCorrect refCfg) refCfgMatches
      (threatModelCovers (refMech refCfg) refCfg)⟩

/-- 令牌语境绑定条目可满足。 -/
theorem identity_token_context_bound_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant (AttackClosure M tm) M.init (TokenContextBound M cfg) :=
  ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    refMechCorrect refCfg, refCfgMatches, threatModelCovers (refMech refCfg) refCfg,
    token_context_bound (refMech refCfg) refCfg _ (refMechCorrect refCfg) refCfgMatches
      (threatModelCovers (refMech refCfg) refCfg)⟩

/-- 重放不可能条目可满足。 -/
theorem identity_replay_impossible_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant (AttackClosure M tm) M.init (ReplayImpossible M cfg) :=
  ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    refMechCorrect refCfg, refCfgMatches, threatModelCovers (refMech refCfg) refCfg,
    replay_impossible (refMech refCfg) refCfg _ (refMechCorrect refCfg) refCfgMatches
      (threatModelCovers (refMech refCfg) refCfg)⟩

/-- 混淆代理不可能条目可满足。 -/
theorem identity_confused_deputy_impossible_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
        SecarchCore.ThreatModelCovers M.step tm ∧
        SecarchCore.Invariant (AttackClosure M tm) M.init (ConfusedDeputyImpossible M cfg) :=
  ⟨refMech refCfg, refCfg, threatVectors (refMech refCfg) refCfg,
    refMechCorrect refCfg, refCfgMatches, threatModelCovers (refMech refCfg) refCfg,
    confused_deputy_impossible (refMech refCfg) refCfg _ (refMechCorrect refCfg) refCfgMatches
      (threatModelCovers (refMech refCfg) refCfg)⟩

/-! ## 条目层区分反例 -/

/-- 认证绑定条目的区分反例：放松机制前提后认证绑定被破坏。 -/
theorem identity_auth_binding_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (AuthBinding M cfg) :=
  identity_mechanism_necessity

/-- 令牌语境绑定条目的区分反例：放松配置前提后令牌语境绑定被破坏。 -/
theorem identity_token_context_bound_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (TokenContextBound M cfg) :=
  identity_config_necessity

/-- 重放不可能条目的区分反例：放松机制前提后重放不可能被破坏
（复用理论包的公理必要性对照定理）。 -/
theorem identity_replay_impossible_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (ReplayImpossible M cfg) :=
  SecarchTrustBoundary.replay_impossible_discriminates

/-- 混淆代理不可能条目的区分反例：放松机制前提后混淆代理不可能被破坏
（复用理论包的公理必要性对照定理）。 -/
theorem identity_confused_deputy_impossible_discriminates :
    ∃ (M : Mechanism) (cfg : Config),
      ¬ MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant (AttackClosure M (anyStepThreats M)) M.init
            (ConfusedDeputyImpossible M cfg) :=
  SecarchTrustBoundary.confused_deputy_impossible_discriminates

end SecarchAdapterIdentity