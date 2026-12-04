/-
  SecarchAdapterGateway.Companions
  ================================

  伴随定理（SPEC §10）：

  1. **算法敏捷性见证**：`strictBaseline`（RS256）与 `agileEs256`（ES256）用
     *同一* 状态机、*同一* 机制、*同一* 证明项，只换配置值就各自满足
     `ConfigMatches`；同一实例化定理形状对两份配置各证一次（`agileEs256`
     版本在下面），且两条算法选择等式给出 `selectedAlg` 的实际取值。
  2. **非空虚**：两个机制在 `strictBaseline` 下都有可达初始状态。
  3. **机制必要性**：存在机制变体使 `MechanismCorrect` 不成立、且 `NoBypass`
     不变量被破坏——没有机制前提，结论不成立。
  4. **配置必要性**：存在配置（`laxNoAuthz` 投影）使 `ConfigMatches` 不成立、
     且 `DefaultDeny` / `TokenContextBound` 不变量被破坏——没有配置前提，
     结论不成立。

  这些定理全部进入 `Audit.lean` 与 `Pack.lean` 的伴随/区分引用。 -/
import SecarchAdapterGateway.Snapshot
import SecarchAdapterGateway.ConfigMatches
import SecarchAdapterGateway.Theorems
import SecarchCore.Companions

namespace SecarchAdapterGateway

/-! ## 1. 算法敏捷性 -/

/-- 严格基线选定的算法是 RS256（配置值，不是硬编码常量）。 -/
theorem strictBaseline_selectedAlg : strictBaseline.selectedAlg = "RS256" := rfl

/-- 敏捷样例选定的算法是 ES256（同一状态机、同一证明，只换配置值）。 -/
theorem agileEs256_selectedAlg : agileEs256.selectedAlg = "ES256" := rfl

/-- 算法敏捷性见证：两份配置各证一次 `ConfigMatches`（中介侧 + 信任边界侧），
    并给出两条 `selectedAlg` 等式。 -/
theorem gateway_algorithm_agility :
    SecarchMediation.ConfigMatches (gatewayMediationMech strictBaseline)
        (mediationConfigOf strictBaseline) ∧
      SecarchTrustBoundary.ConfigMatches (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline) ∧
      SecarchMediation.ConfigMatches (gatewayMediationMech agileEs256)
        (mediationConfigOf agileEs256) ∧
      SecarchTrustBoundary.ConfigMatches (gatewayTrustMech agileEs256)
        (trustConfigOf agileEs256) ∧
      strictBaseline.selectedAlg = "RS256" ∧
      agileEs256.selectedAlg = "ES256" :=
  ⟨strictBaseline_mediation_matches, strictBaseline_trust_matches,
    agileEs256_mediation_matches, agileEs256_trust_matches,
    strictBaseline_selectedAlg, agileEs256_selectedAlg⟩

/-- 同一认证绑定实例化定理对 ES256 配置同样成立（证明项与 RS256 版本相同，
    只是 `ConfigMatches` 输入换成 `agileEs256_trust_matches`）——换算法不改代码。 -/
theorem gateway_agileEs256_auth_binding_instantiated
    (hMech : SecarchTrustBoundary.MechanismCorrect (gatewayTrustMech agileEs256)
      (trustConfigOf agileEs256))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep agileEs256) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayTrustMech agileEs256).init
      (SecarchTrustBoundary.AuthBinding (gatewayTrustMech agileEs256)
        (trustConfigOf agileEs256)) :=
  SecarchTrustBoundary.auth_binding (gatewayTrustMech agileEs256)
    (trustConfigOf agileEs256) tm hMech agileEs256_trust_matches hCover

/-- 同一无旁路实例化定理对 ES256 配置同样成立。 -/
theorem gateway_agileEs256_no_bypass_instantiated
    (hMech : SecarchMediation.MechanismCorrect (gatewayMediationMech agileEs256)
      (mediationConfigOf agileEs256))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep agileEs256) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayMediationMech agileEs256).init
      (SecarchMediation.NoBypass (gatewayMediationMech agileEs256)
        (mediationConfigOf agileEs256)) :=
  SecarchMediation.no_bypass (gatewayMediationMech agileEs256)
    (mediationConfigOf agileEs256) tm hMech agileEs256_mediation_matches hCover

/-! ## 2. 非空虚 -/

/-- 中介机制非空虚：规范初始状态可达（`ext_authz` 在位的严格基线）。 -/
theorem gateway_mediation_nonvacuous :
    SecarchCore.Nonvacuous (gatewayMediationMech strictBaseline).step
      (gatewayMediationMech strictBaseline).init :=
  SecarchCore.nonvacuous_of_init ⟨gatewayEmptyState strictBaseline, rfl⟩

/-- 信任边界机制非空虚：同一规范初始状态可达。 -/
theorem gateway_trust_nonvacuous :
    SecarchCore.Nonvacuous (gatewayTrustMech strictBaseline).step
      (gatewayTrustMech strictBaseline).init :=
  SecarchCore.nonvacuous_of_init ⟨gatewayEmptyState strictBaseline, rfl⟩

/-! ## 3. 机制必要性（旁路反例） -/

/-- 一个未经过 PEP 的效果记录（`pepOn := false`）。 -/
def bypassEffect : SecarchMediation.EffectRecord where
  req := { subject := 0, action := 1 }
  pepDec := .allow
  pdpDec := .deny
  checkGen := 0
  useGen := 0
  pepOn := false

/-- 旁路机制：任意迁移都允许，`effects` 恒含一条未经过 PEP 的效果记录，
    代数不推进。它违反 `MechanismCorrect`（管理步代数契约），并破坏
    `NoBypass`。 -/
def bypassMediationMech : SecarchMediation.Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => True
  request := fun _ => none
  decision := fun _ _ => .allow
  effect := fun _ => none
  gen := fun _ => 0
  revoked := fun _ => []
  pepOn := fun _ => false
  tokens := fun _ => []
  checks := fun _ => []
  effects := fun _ => [bypassEffect]

/-- 旁路机制不满足 `MechanismCorrect`：管理步要求代数 +1，而旁路机制代数恒 0。 -/
theorem bypassMediationMech_not_correct :
    ¬ SecarchMediation.MechanismCorrect bypassMediationMech
      (mediationConfigOf strictBaseline) := by
  intro h
  have hadm := h.admin () () () trivial rfl rfl
  exact absurd hadm.1 (by decide)

/-- 机制必要性：去掉 `hMech` 后，`NoBypass` 不变量不再成立。 -/
theorem gateway_bypass_mechanism_required :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config),
      ¬ SecarchMediation.MechanismCorrect M cfg ∧
        ¬ SecarchCore.Invariant M.step M.init (SecarchMediation.NoBypass M cfg) := by
  refine ⟨bypassMediationMech, mediationConfigOf strictBaseline,
    bypassMediationMech_not_correct, ?_⟩
  intro hinv
  have hnb : SecarchMediation.NoBypass bypassMediationMech
      (mediationConfigOf strictBaseline) () :=
    hinv () (SecarchCore.Reachable.init trivial)
  have hpep := hnb bypassEffect (by simp [bypassMediationMech])
  simp [bypassEffect] at hpep

/-! ## 4. 配置必要性（默认拒绝 / 令牌语境） -/

/-- 宽松中介机制：恒允许、无 PEP、代数恒 0。用于配置必要性反例
    （`laxNoAuthz` 投影的 `pdpPolicy` 有无匹配项，`defaultDeny` 为假时
    默认允许）。 -/
def laxMediationMech : SecarchMediation.Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => False
  request := fun _ => none
  decision := fun _ _ => .allow
  effect := fun _ => none
  gen := fun _ => 0
  revoked := fun _ => []
  pepOn := fun _ => false
  tokens := fun _ => []
  checks := fun _ => []
  effects := fun _ => []

/-- 宽松投影不满足中介侧 `ConfigMatches`（`defaultDeny := false`）。 -/
theorem laxMediationMech_not_config_matches :
    ¬ SecarchMediation.ConfigMatches laxMediationMech (mediationConfigOf laxNoAuthz) := by
  intro h
  have hd : (mediationConfigOf laxNoAuthz).defaultDeny = true := h.defaultDeny
  simp [mediationConfigOf, laxNoAuthz] at hd

/-- 配置必要性：去掉 `hCfg` 后，`DefaultDeny` 不变量不再成立。 -/
theorem default_deny_requires_config :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config),
      ¬ SecarchMediation.ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant M.step M.init (SecarchMediation.DefaultDeny M cfg) := by
  refine ⟨laxMediationMech, mediationConfigOf laxNoAuthz,
    laxMediationMech_not_config_matches, ?_⟩
  intro hinv
  have hdd : SecarchMediation.DefaultDeny laxMediationMech
      (mediationConfigOf laxNoAuthz) () :=
    hinv () (SecarchCore.Reachable.init trivial)
  have hdeny := hdd ({ subject := 0, action := 3 } : SecarchMediation.Request) (by decide)
  simp [laxMediationMech] at hdeny

/-- 一个超出时龄上限的令牌（age = 100），用于宽松部署的语境反例。 -/
def laxToken : SecarchTrustBoundary.Token where
  issuer := "auth.example.internal"
  audience := "auth.example.internal"
  subject := "svc-lax"
  alg := "RS256"
  nonce := "nonce-lax"
  seq := 0
  age := 100

/-- 语境失配机制：通道上恒有一个超龄令牌，迁移为空。 -/
def unboundedTokenMech : SecarchTrustBoundary.Mechanism where
  State := Unit
  Event := Unit
  init := fun _ => True
  step := fun _ _ _ => False
  kind := fun _ => .other
  caller := fun _ => none
  channel := fun _ => none
  token := fun _ => none
  claimedIdentity := fun _ => none
  boundIdentity := fun _ => none
  onBehalfOf := fun _ => none
  action := fun _ => none
  chanBound := fun _ _ => none
  chanCred := fun _ _ => none
  tokenOn := fun _ _ => some laxToken
  seenNonce := fun _ _ => false
  seqNo := fun _ _ => 0
  authorizedFor := fun _ _ _ _ => false
  actedFor := fun _ _ _ _ => false
  checkToken := fun cfg tok => gatewayCheckToken cfg tok

/-- 宽松投影不满足信任边界侧 `ConfigMatches`（`maxTokenAge := 0`，非正）。 -/
theorem unboundedTokenMech_not_config_matches :
    ¬ SecarchTrustBoundary.ConfigMatches unboundedTokenMech
      (trustConfigOf laxNoAuthz) := by
  intro h
  have hpos : (trustConfigOf laxNoAuthz).maxTokenAge > 0 := h.positive_lifetime
  simp [trustConfigOf, laxNoAuthz] at hpos

/-- 配置必要性（信任边界）：去掉 `hCfg` 后，`TokenContextBound` 不变量不再成立。 -/
theorem token_context_bound_requires_config :
    ∃ (M : SecarchTrustBoundary.Mechanism) (cfg : SecarchTrustBoundary.Config),
      ¬ SecarchTrustBoundary.ConfigMatches M cfg ∧
        ¬ SecarchCore.Invariant M.step M.init
          (SecarchTrustBoundary.TokenContextBound M cfg) := by
  refine ⟨unboundedTokenMech, trustConfigOf laxNoAuthz,
    unboundedTokenMech_not_config_matches, ?_⟩
  intro hinv
  have htc : SecarchTrustBoundary.TokenContextBound unboundedTokenMech
      (trustConfigOf laxNoAuthz) () :=
    hinv () (SecarchCore.Reachable.init trivial)
  have htok := htc "chan-1" laxToken (by simp [unboundedTokenMech])
  have hage : laxToken.age ≤ (trustConfigOf laxNoAuthz).maxTokenAge := htok.2.2.2.1
  simp [laxToken, trustConfigOf, laxNoAuthz] at hage

end SecarchAdapterGateway