import SecarchScenarioGatewayAuthn.Coverage
import SecarchAdapterGateway.Theorems
import SecarchAdapterIdentity.Theorems
import SecarchMediation.Model
import SecarchMediation.Threats
import SecarchTrustBoundary.Model

/-!
# SecarchScenarioGatewayAuthn.Scenario — 「API 网关 + 统一身份认证」端到端定理

本文件在场景威胁模型 `tm` 的攻击闭包

```
attackClosure idpCfg s e s' := ∃ tv, tv ∈ tm idpCfg ∧ tv.attack s e s'
```

下证明「网关（ext_authz + JWT/OIDC）+ 统一身份认证（IdP）」架构的安全目标。
证明分两层：

1. **lift/投影**：把组合场景 `ScenarioState` 的可达性分别投影回网关状态
   `s.gateway` 与 IdP 状态 `s.idp`。场景迁移关系 `scenarioStep` 是两机制的
   交错乘积，因此任一场景步只推进一侧，另一侧保持帧不变；
2. **实例化**：把 `secarch-adapter-gateway` 与 `secarch-adapter-identity`
   已证的实例化定理（中介 4 条 + 信任边界 4 条 + 身份 6 条）套到投影后的
   状态上，`hCover` 用本包的 `coverage` 常量消去，`hCfg` 用适配器
   `ConfigMatches` 常量消去，只保留机制登记前提 `hMech`。

端到端定理保留适配器定理的**攻击闭包形状**：结论是
`SecarchCore.Invariant attackClosure scenarioInit <安全目标>`，即"场景威胁
模型下所有可达状态都满足目标"。

算法敏捷性：身份侧对 RS256 与 ES256 两个算法配置各证认证绑定
（`scenario_gateway_authn_auth_binding_rs256` / `..._es256`），
并在 `scenario_gateway_authn_algorithm_agility` 中显式给出
"同一机制、不同算法配置均匹配"的结论；网关侧由
`scenario_gateway_authn_gateway_algorithm_agility` 给出 RS256/ES256 两条
`ConfigMatches`。
-/

namespace SecarchScenarioGatewayAuthn

open SecarchCore (ThreatVector Captured ThreatModelCovers Invariant Reachable)
open SecarchTrustBoundary (Principal Channel Action Credential Token)
open SecarchMediation (Request Decision)

/-! ## 0. 机制与配置缩写

这些缩写只是把适配器 `strictBaseline` / `oidcRsaBaseline` / `oidcEs256Baseline`
的机制与配置固定下来，便于定理签名阅读；展开后与适配器定义逐字相同。 -/

/-- 网关中介机制（`secarch-mediation` 契约在网关模型上的实例）。 -/
abbrev gatewayMedMech : SecarchMediation.Mechanism :=
  SecarchAdapterGateway.gatewayMediationMech SecarchAdapterGateway.strictBaseline

/-- 网关信任边界机制（`secarch-trust-boundary` 契约在网关模型上的实例）。 -/
abbrev gatewayTrustMech : SecarchTrustBoundary.Mechanism :=
  SecarchAdapterGateway.gatewayTrustMech SecarchAdapterGateway.strictBaseline

/-- 网关中介配置（ext_authz 强制 + 默认拒绝 + PEP 启用）。 -/
abbrev gatewayMedCfg : SecarchMediation.Config :=
  SecarchAdapterGateway.mediationConfigOf SecarchAdapterGateway.strictBaseline

/-- 网关信任边界配置（JWT 必验 iss/aud/exp/alg，只允许 RS256，时龄上限 300s）。 -/
abbrev gatewayTrustCfg : SecarchTrustBoundary.Config :=
  SecarchAdapterGateway.trustConfigOf SecarchAdapterGateway.strictBaseline

/-- IdP 的 RS256 基线机制。 -/
abbrev idpRsaMech : SecarchTrustBoundary.Mechanism :=
  SecarchAdapterIdentity.identityMech SecarchAdapterIdentity.oidcRsaBaseline

/-- IdP 的 ES256 基线机制（同一机制代码、不同算法配置）。 -/
abbrev idpEs256Mech : SecarchTrustBoundary.Mechanism :=
  SecarchAdapterIdentity.identityMech SecarchAdapterIdentity.oidcEs256Baseline

/-- IdP 的 RS256 基线配置。 -/
abbrev idpRsaCfg : SecarchTrustBoundary.Config := SecarchAdapterIdentity.oidcRsaBaseline

/-- IdP 的 ES256 基线配置。 -/
abbrev idpEs256Cfg : SecarchTrustBoundary.Config := SecarchAdapterIdentity.oidcEs256Baseline

/-! ## 1. 攻击闭包 -/

/-- 场景威胁模型的攻击闭包：`tm` 中任一威胁向量的攻击谓词之并。

端到端定理的证明对象是「攻击闭包下的可达状态」。由 `coverage`，闭包中的
每一步都是场景真实迁移（`scenarioStep`），所以结论不是空谈：
攻击者被限制在模型允许的迁移内。 -/
def attackClosure (idpCfg : IdentityConfig) :
    ScenarioState → ScenarioEvent → ScenarioState → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm idpCfg ∧ tv.attack s e s'

/-- 攻击闭包是场景真实迁移的子集（`Coverage.lean` 的总覆盖定理的别名）。 -/
theorem attackClosure_subset_step (idpCfg : IdentityConfig) {s : ScenarioState}
    {e : ScenarioEvent} {s' : ScenarioState}
    (h : attackClosure idpCfg s e s') : scenarioStep idpCfg s e s' :=
  attack_closure_subset_step idpCfg h

/-! ## 2. 场景攻击到单模型攻击的 lift 引理

组合场景的威胁模型 `tm` 由三段组成：网关侧提升、身份侧提升、跨模型。
要把场景攻击闭包的一步投影回某一侧适配器的攻击闭包，需要从 `tm` 的
析取结构里拆出对应的一段。 -/

/-- 场景攻击闭包中的一个「网关事件」步，投影为网关侧攻击闭包的一步。 -/
theorem gateway_attack_of_tm_gateway (idpCfg : IdentityConfig) {s : ScenarioState}
    {eg : GatewayEvent} {s' : ScenarioState}
    (h : ∃ tv, tv ∈ tm idpCfg ∧ tv.attack s (.gateway eg) s') :
    ∃ tvG, tvG ∈ gatewayThreats ∧ tvG.attack s.gateway eg s'.gateway := by
  obtain ⟨tv, hmem, hatk⟩ := h
  have hsplit :
      (tv ∈ gatewayThreats.map tm.liftGatewayThreat ∨
          tv ∈ (identityThreats idpCfg).map tm.liftIdentityThreat) ∨
        tv ∈ crossModelThreats idpCfg := by
    simpa only [tm, List.mem_append] using hmem
  rcases hsplit with (hmemG | hmemI) | hmemX
  · -- 网关侧提升段：直接投影回 `GatewayState`
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemG
    subst hEq
    obtain ⟨eg', heq, hatkG, _⟩ := hatk
    cases heq
    exact ⟨spec, hspec, hatkG⟩
  · -- 身份侧提升段不可能是网关事件
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemI
    subst hEq
    obtain ⟨ei, heq, _⟩ := hatk
    cases heq
  · -- 跨模型段：形状是「网关 check 事件 + 跨通道令牌」，其网关投影由
    -- SGA-TV-01（令牌伪造/签名绕过）的"任意携带令牌的 check 事件"覆盖
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemX
    have hspec9 : spec = specSga09 idpCfg := by
      simpa [crossModelSpecs] using hspec
    subst hspec9
    subst hEq
    obtain ⟨⟨c, cred, req, tok, heq, _⟩, hstep⟩ := hatk
    have heg : eg = .check c cred req (some tok) := by
      cases heq
      rfl
    subst heg
    refine ⟨ThreatSpec.toVector specSga01, ?_, ?_⟩
    · simp [gatewayThreats, gatewaySpecs]
    · exact ⟨⟨c, cred, req, tok, rfl⟩, hstep.1⟩

/-- 场景攻击闭包中的一个「身份事件」步，投影为 IdP 侧攻击闭包的一步。 -/
theorem identity_attack_of_tm_identity (idpCfg : IdentityConfig) {s : ScenarioState}
    {ei : IdentityEvent} {s' : ScenarioState}
    (h : ∃ tv, tv ∈ tm idpCfg ∧ tv.attack s (.identity ei) s') :
    ∃ tvI, tvI ∈ identityThreats idpCfg ∧ tvI.attack s.idp ei s'.idp := by
  obtain ⟨tv, hmem, hatk⟩ := h
  have hsplit :
      (tv ∈ gatewayThreats.map tm.liftGatewayThreat ∨
          tv ∈ (identityThreats idpCfg).map tm.liftIdentityThreat) ∨
        tv ∈ crossModelThreats idpCfg := by
    simpa only [tm, List.mem_append] using hmem
  rcases hsplit with (hmemG | hmemI) | hmemX
  · -- 网关侧提升段不可能是身份事件
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemG
    subst hEq
    obtain ⟨eg, heq, _⟩ := hatk
    cases heq
  · -- 身份侧提升段：直接投影回 `IdentityState`
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemI
    subst hEq
    obtain ⟨ei', heq, hatkI, _⟩ := hatk
    cases heq
    exact ⟨spec, hspec, hatkI⟩
  · -- 跨模型段的事件形状是网关 check 事件，不是身份事件
    obtain ⟨spec, hspec, hEq⟩ := List.mem_map.mp hmemX
    have hspec9 : spec = specSga09 idpCfg := by
      simpa [crossModelSpecs] using hspec
    subst hspec9
    subst hEq
    obtain ⟨⟨c, cred, req, tok, heq, _⟩, _⟩ := hatk
    cases heq

/-! ## 3. 可达性投影引理

`ScenarioState` 的可达性投影为各侧适配器机制的可达性。证明按场景可达性
归纳：每一步只推进一侧，另一侧由 `scenarioStep` 的帧等式保持。 -/

/-- 场景攻击闭包下的可达状态，其网关投影在网关侧攻击闭包下可达。 -/
theorem reachable_gateway_attack (idpCfg : IdentityConfig) {s : ScenarioState}
    (h : Reachable (attackClosure idpCfg) (scenarioInit idpCfg) s) :
    Reachable (fun g e g' => ∃ tv, tv ∈ gatewayThreats ∧ tv.attack g e g')
      (SecarchAdapterGateway.gatewayMediationMech
        SecarchAdapterGateway.strictBaseline).init s.gateway := by
  induction h with
  | init hs =>
      -- 场景初态的两侧投影分别是两个适配器的初态
      exact Reachable.init hs.1
  | step hr hstep ih =>
      rename_i s0 e0 s0'
      cases e0 with
      | gateway eg =>
          obtain ⟨tvG, hmemG, hatkG⟩ := gateway_attack_of_tm_gateway idpCfg hstep
          exact Reachable.step ih ⟨tvG, hmemG, hatkG⟩
      | identity ei =>
          -- 身份步不推进网关状态：用帧等式把目标状态换回 `s0.gateway`
          have hs : scenarioStep idpCfg s0 (.identity ei) s0' :=
            attack_closure_subset_step idpCfg hstep
          rw [hs.2]
          exact ih

/-- 场景攻击闭包下的可达状态，其 IdP 投影在 IdP 侧攻击闭包下可达。 -/
theorem reachable_identity_attack (idpCfg : IdentityConfig) {s : ScenarioState}
    (h : Reachable (attackClosure idpCfg) (scenarioInit idpCfg) s) :
    Reachable (fun i e i' => ∃ tv, tv ∈ identityThreats idpCfg ∧ tv.attack i e i')
      (SecarchAdapterIdentity.identityMech idpCfg).init s.idp := by
  induction h with
  | init hs =>
      exact Reachable.init hs.2
  | step hr hstep ih =>
      rename_i s0 e0 s0'
      cases e0 with
      | gateway eg =>
          have hs : scenarioStep idpCfg s0 (.gateway eg) s0' :=
            attack_closure_subset_step idpCfg hstep
          rw [hs.2]
          exact ih
      | identity ei =>
          obtain ⟨tvI, hmemI, hatkI⟩ := identity_attack_of_tm_identity idpCfg hstep
          exact Reachable.step ih ⟨tvI, hmemI, hatkI⟩

/-! ## 4. 端到端定理：网关中介侧（ext_authz × PDP）

这四条对应 `secarch-mediation` 的四个安全目标；网关适配器已把它们实例化到
`strictBaseline`（消去 `hCfg`），本文件再把"网关可达性"lift 到"场景可达性"。
`hMech` 是机制登记前提（适配器 A-MECH-mediation），`hCover` 由本包
`coverage` 消去。 -/

/-- 完全中介：到达上游的每个效果都有对应的 allow 检查记录。 -/
theorem scenario_gateway_authn_complete_mediation (idpCfg : IdentityConfig)
    (hMech : SecarchMediation.MechanismCorrect gatewayMedMech gatewayMedCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchMediation.CompleteMediation gatewayMedMech gatewayMedCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_complete_mediation_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- 默认拒绝：PDP 策略未命中时判定为拒绝（不默认放行）。 -/
theorem scenario_gateway_authn_default_deny (idpCfg : IdentityConfig)
    (hMech : SecarchMediation.MechanismCorrect gatewayMedMech gatewayMedCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchMediation.DefaultDeny gatewayMedMech gatewayMedCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_default_deny_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- PEP/PDP 一致：效果记录里 PEP 判定与 PDP 判定一致。 -/
theorem scenario_gateway_authn_pep_pdp_consistent (idpCfg : IdentityConfig)
    (hMech : SecarchMediation.MechanismCorrect gatewayMedMech gatewayMedCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchMediation.PepPdpConsistent gatewayMedMech gatewayMedCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_pep_pdp_consistent_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- 无旁路：到达上游的效果都经过启用的 PEP。 -/
theorem scenario_gateway_authn_no_bypass (idpCfg : IdentityConfig)
    (hMech : SecarchMediation.MechanismCorrect gatewayMedMech gatewayMedCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchMediation.NoBypass gatewayMedMech gatewayMedCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_no_bypass_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-! ## 5. 端到端定理：网关信任边界（JWT/mTLS 认证与令牌语境）

`auth_binding` / `token_context_bound` / `replay_impossible` 三条由网关适配器
实例化；`confused_deputy_impossible` 网关适配器没有实例化（其证明项与理论包
完全相同），本文件直接用 `SecarchTrustBoundary` 的理论定理 + 适配器的
`strictBaseline_trust_matches` 组合。 -/

/-- 认证绑定：通道上的凭证与该通道绑定的主体一致（mTLS/TLS 会话绑定）。 -/
theorem scenario_gateway_authn_auth_binding (idpCfg : IdentityConfig)
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchTrustBoundary.AuthBinding gatewayTrustMech gatewayTrustCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_auth_binding_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- 令牌语境绑定：网关接受的令牌 iss/aud/alg/exp 均符合配置且主体与通道绑定主体一致。 -/
theorem scenario_gateway_authn_token_context_bound (idpCfg : IdentityConfig)
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchTrustBoundary.TokenContextBound gatewayTrustMech gatewayTrustCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_token_context_bound_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- 重放不可能：已消费的令牌不能再次被接受，`replay` 事件没有迁移。 -/
theorem scenario_gateway_authn_replay_impossible (idpCfg : IdentityConfig)
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchTrustBoundary.ReplayImpossible gatewayTrustMech gatewayTrustCfg s.gateway) := by
  intro s hs
  exact SecarchAdapterGateway.gateway_replay_impossible_instantiated hMech gatewayThreats
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-- 混淆代理不可能：已执行的委托动作要么是主体本人，要么被显式授权。 -/
theorem scenario_gateway_authn_confused_deputy_impossible (idpCfg : IdentityConfig)
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchTrustBoundary.ConfusedDeputyImpossible gatewayTrustMech
        gatewayTrustCfg s.gateway) := by
  intro s hs
  exact SecarchTrustBoundary.confused_deputy_impossible gatewayTrustMech gatewayTrustCfg
    gatewayThreats hMech SecarchAdapterGateway.strictBaseline_trust_matches
    gatewayThreats_captured s.gateway (reachable_gateway_attack idpCfg hs)

/-! ## 6. 端到端定理：IdP 侧（RS256 / ES256 算法敏捷性）

身份机制对 RS256 证全四条，对 ES256 证认证绑定与令牌语境绑定两条
（`secarch-adapter-identity` 的覆盖矩阵；SPEC §4.6 要求至少两种算法配置
各证一次）。两条算法路径共用同一机制定义，只换配置对象，因此这组定理同
时是「算法敏捷性」的形式化证据。 -/

/-- RS256：认证绑定。 -/
theorem scenario_gateway_authn_auth_binding_rs256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpRsaMech idpRsaCfg) :
    Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s => SecarchTrustBoundary.AuthBinding idpRsaMech idpRsaCfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_auth_binding_instantiated_rs256
    (identityThreats idpRsaCfg) hMech (identityThreats_captured idpRsaCfg)
    s.idp (reachable_identity_attack idpRsaCfg hs)

/-- RS256：令牌语境绑定。 -/
theorem scenario_gateway_authn_token_context_bound_rs256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpRsaMech idpRsaCfg) :
    Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s => SecarchTrustBoundary.TokenContextBound idpRsaMech idpRsaCfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_token_context_bound_instantiated_rs256
    (identityThreats idpRsaCfg) hMech (identityThreats_captured idpRsaCfg)
    s.idp (reachable_identity_attack idpRsaCfg hs)

/-- RS256：重放不可能。 -/
theorem scenario_gateway_authn_replay_impossible_rs256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpRsaMech idpRsaCfg) :
    Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s => SecarchTrustBoundary.ReplayImpossible idpRsaMech idpRsaCfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_replay_impossible_instantiated_rs256
    (identityThreats idpRsaCfg) hMech (identityThreats_captured idpRsaCfg)
    s.idp (reachable_identity_attack idpRsaCfg hs)

/-- RS256：混淆代理不可能。 -/
theorem scenario_gateway_authn_confused_deputy_impossible_rs256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpRsaMech idpRsaCfg) :
    Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s => SecarchTrustBoundary.ConfusedDeputyImpossible idpRsaMech idpRsaCfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_confused_deputy_impossible_instantiated_rs256
    (identityThreats idpRsaCfg) hMech (identityThreats_captured idpRsaCfg)
    s.idp (reachable_identity_attack idpRsaCfg hs)

/-- ES256：认证绑定（算法敏捷性的"第二种算法"认证结论）。 -/
theorem scenario_gateway_authn_auth_binding_es256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpEs256Mech idpEs256Cfg) :
    Invariant (attackClosure idpEs256Cfg) (scenarioInit idpEs256Cfg)
      (fun s => SecarchTrustBoundary.AuthBinding idpEs256Mech idpEs256Cfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_auth_binding_instantiated_es256
    (identityThreats idpEs256Cfg) hMech (identityThreats_captured idpEs256Cfg)
    s.idp (reachable_identity_attack idpEs256Cfg hs)

/-- ES256：令牌语境绑定。 -/
theorem scenario_gateway_authn_token_context_bound_es256
    (hMech : SecarchTrustBoundary.MechanismCorrect idpEs256Mech idpEs256Cfg) :
    Invariant (attackClosure idpEs256Cfg) (scenarioInit idpEs256Cfg)
      (fun s => SecarchTrustBoundary.TokenContextBound idpEs256Mech idpEs256Cfg s.idp) := by
  intro s hs
  exact SecarchAdapterIdentity.identity_token_context_bound_instantiated_es256
    (identityThreats idpEs256Cfg) hMech (identityThreats_captured idpEs256Cfg)
    s.idp (reachable_identity_attack idpEs256Cfg hs)

/-! ## 7. 聚合定理

把网关侧 8 条（4 中介 + 4 信任边界）与 IdP 侧 RS256 4 条合取成一个
不变式：只要三条机制登记前提成立，场景威胁模型下所有可达状态同时满足
全部安全目标。 -/

/-- **聚合端到端定理**：网关 + IdP 架构在场景威胁模型下同时满足
完全中介、默认拒绝、PEP/PDP 一致、无旁路、认证绑定、令牌语境绑定、
重放不可能、混淆代理不可能（两侧各自成立）。 -/
theorem scenario_gateway_authn_all_properties
    (hMechMed : SecarchMediation.MechanismCorrect gatewayMedMech gatewayMedCfg)
    (hMechTrust : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg)
    (hMechIdp : SecarchTrustBoundary.MechanismCorrect idpRsaMech idpRsaCfg) :
    Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s =>
        SecarchMediation.CompleteMediation gatewayMedMech gatewayMedCfg s.gateway ∧
        SecarchMediation.DefaultDeny gatewayMedMech gatewayMedCfg s.gateway ∧
        SecarchMediation.PepPdpConsistent gatewayMedMech gatewayMedCfg s.gateway ∧
        SecarchMediation.NoBypass gatewayMedMech gatewayMedCfg s.gateway ∧
        SecarchTrustBoundary.AuthBinding gatewayTrustMech gatewayTrustCfg s.gateway ∧
        SecarchTrustBoundary.TokenContextBound gatewayTrustMech gatewayTrustCfg s.gateway ∧
        SecarchTrustBoundary.ReplayImpossible gatewayTrustMech gatewayTrustCfg s.gateway ∧
        SecarchTrustBoundary.ConfusedDeputyImpossible gatewayTrustMech
          gatewayTrustCfg s.gateway ∧
        SecarchTrustBoundary.AuthBinding idpRsaMech idpRsaCfg s.idp ∧
        SecarchTrustBoundary.TokenContextBound idpRsaMech idpRsaCfg s.idp ∧
        SecarchTrustBoundary.ReplayImpossible idpRsaMech idpRsaCfg s.idp ∧
        SecarchTrustBoundary.ConfusedDeputyImpossible idpRsaMech idpRsaCfg s.idp) := by
  intro s hs
  exact
    ⟨scenario_gateway_authn_complete_mediation idpRsaCfg hMechMed s hs,
     scenario_gateway_authn_default_deny idpRsaCfg hMechMed s hs,
     scenario_gateway_authn_pep_pdp_consistent idpRsaCfg hMechMed s hs,
     scenario_gateway_authn_no_bypass idpRsaCfg hMechMed s hs,
     scenario_gateway_authn_auth_binding idpRsaCfg hMechTrust s hs,
     scenario_gateway_authn_token_context_bound idpRsaCfg hMechTrust s hs,
     scenario_gateway_authn_replay_impossible idpRsaCfg hMechTrust s hs,
     scenario_gateway_authn_confused_deputy_impossible idpRsaCfg hMechTrust s hs,
     scenario_gateway_authn_auth_binding_rs256 hMechIdp s hs,
     scenario_gateway_authn_token_context_bound_rs256 hMechIdp s hs,
     scenario_gateway_authn_replay_impossible_rs256 hMechIdp s hs,
     scenario_gateway_authn_confused_deputy_impossible_rs256 hMechIdp s hs⟩

/-! ## 8. 算法敏捷性 -/

/-- 网关侧算法敏捷性：RS256 与 ES256 两个配置都满足 `ConfigMatches`，
且 `selectedAlg` 不同——同一机制定义、两套算法配置都可实例化。 -/
theorem scenario_gateway_authn_gateway_algorithm_agility :
    SecarchTrustBoundary.ConfigMatches
        (SecarchAdapterGateway.gatewayTrustMech SecarchAdapterGateway.strictBaseline)
        (SecarchAdapterGateway.trustConfigOf SecarchAdapterGateway.strictBaseline) ∧
      SecarchTrustBoundary.ConfigMatches
        (SecarchAdapterGateway.gatewayTrustMech SecarchAdapterGateway.agileEs256)
        (SecarchAdapterGateway.trustConfigOf SecarchAdapterGateway.agileEs256) ∧
      SecarchAdapterGateway.strictBaseline.selectedAlg ≠
        SecarchAdapterGateway.agileEs256.selectedAlg :=
  ⟨SecarchAdapterGateway.strictBaseline_trust_matches,
   SecarchAdapterGateway.agileEs256_trust_matches, by decide⟩

/-- IdP 侧算法敏捷性：RS256 与 ES256 两个配置都满足 `ConfigMatches`，
且 `selectedAlg` 不同（直接复用身份适配器的敏捷性定理）。 -/
theorem scenario_gateway_authn_idp_algorithm_agility :
    SecarchTrustBoundary.ConfigMatches idpRsaMech idpRsaCfg ∧
      SecarchTrustBoundary.ConfigMatches idpEs256Mech idpEs256Cfg ∧
      idpRsaCfg.selectedAlg ≠ idpEs256Cfg.selectedAlg :=
  SecarchAdapterIdentity.identity_algorithm_agility

/-! ## 9. 前提可满足性 / 配置匹配 / 反例判别

场景定理的 `hMech`（机制登记）是部署证据前提，模型内不证明；但
`hCfg`（配置匹配）由适配器常量消去，`hCover`（威胁覆盖）由本包
`coverage` 消去。下面给出可满足性见证与"放松配置即被判别"的反例。 -/

/-- 机制正确性前提族非空：理论包的参考机制 `referenceMechanism` / `refMech`
证明 `MechanismCorrect` 的类型是可满足的（具体部署机制由 A-MECH 登记）。 -/
theorem scenario_gateway_authn_mechanism_premises_satisfiable :
    (∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config),
        SecarchMediation.MechanismCorrect M cfg) ∧
      (∃ (M : SecarchTrustBoundary.Mechanism) (cfg : SecarchTrustBoundary.Config),
        SecarchTrustBoundary.MechanismCorrect M cfg) := by
  refine ⟨?_, ?_⟩
  · exact
      ⟨SecarchMediation.referenceMechanism
          (SecarchAdapterGateway.mediationConfigOf SecarchAdapterGateway.strictBaseline),
       SecarchAdapterGateway.mediationConfigOf SecarchAdapterGateway.strictBaseline,
       SecarchMediation.referenceMechanism_correct _⟩
  · exact
      ⟨SecarchTrustBoundary.refMech
          (SecarchAdapterGateway.trustConfigOf SecarchAdapterGateway.strictBaseline),
       SecarchAdapterGateway.trustConfigOf SecarchAdapterGateway.strictBaseline,
       SecarchTrustBoundary.refMechCorrect _⟩

/-- 场景网关的两条配置前提（mediate/trust）由适配器常量直接满足。 -/
theorem scenario_gateway_authn_config_matches :
    SecarchMediation.ConfigMatches gatewayMedMech gatewayMedCfg ∧
      SecarchTrustBoundary.ConfigMatches gatewayTrustMech gatewayTrustCfg :=
  ⟨SecarchAdapterGateway.strictBaseline_mediation_matches,
   SecarchAdapterGateway.strictBaseline_trust_matches⟩

/-- 配置判别反例：把网关放松成 `laxNoAuthz`（默认放行、PEP 关闭、无时龄上限）
后，`ConfigMatches` 不再成立——说明上面定理的配置前提是**实质性**的，
不是对任意配置都成立。 -/
theorem scenario_gateway_authn_lax_config_discriminator :
    ¬ SecarchMediation.ConfigMatches
        (SecarchAdapterGateway.gatewayMediationMech SecarchAdapterGateway.laxNoAuthz)
        (SecarchAdapterGateway.mediationConfigOf SecarchAdapterGateway.laxNoAuthz) :=
  SecarchAdapterGateway.laxNoAuthz_mediation_config_not_matches

/-- 攻击闭包非空：从场景初态出发存在一个 `tm` 中的真实迁移（IdP 为错误受众
签发令牌，SGA-TV-07），所以端到端定理不是对空关系成立。 -/
theorem scenario_gateway_authn_attack_closure_nonempty :
    ∃ (s : ScenarioState) (e : ScenarioEvent) (s' : ScenarioState),
      scenarioInit idpRsaCfg s ∧ attackClosure idpRsaCfg s e s' := by
  let tok : Token :=
    { issuer := "", audience := "", subject := "", alg := "", nonce := "",
      seq := 0, age := 0 }
  let s0 : ScenarioState :=
    { gateway := SecarchAdapterGateway.gatewayEmptyState SecarchAdapterGateway.strictBaseline,
      idp := SecarchAdapterIdentity.emptyState }
  let s1 : ScenarioState :=
    { s0 with idp := SecarchAdapterIdentity.appendIssued s0.idp tok }
  refine ⟨s0, .identity (.issue none tok), s1, ?_, ?_⟩
  · -- 场景初态：网关空状态 ∧ IdP 空状态
    exact ⟨rfl, rfl⟩
  · -- SGA-TV-07：IdP 签发了与本配置 aud 不符的令牌
    refine ⟨tm.liftIdentityThreat
      (ThreatSpec.toVector (specSga07 SecarchAdapterIdentity.oidcRsaBaseline)), ?_, ?_⟩
    · -- 该向量属于 `tm` 的身份侧提升段
      refine List.mem_append.mpr (Or.inl ?_)
      refine List.mem_append.mpr (Or.inr ?_)
      refine List.mem_map_of_mem (f := tm.liftIdentityThreat) ?_
      refine List.mem_map_of_mem (f := ThreatSpec.toVector) ?_
      simp [identitySpecs]
    · -- 攻击谓词：issue 事件 ∧ aud 不符 ∧ 身份迁移
      refine ⟨.issue none tok, rfl, ?_, rfl⟩
      refine ⟨⟨none, tok, rfl, Or.inl ?_⟩, rfl⟩
      decide

/-- 场景初态非空：部署启动时两侧都是空状态。 -/
theorem scenario_gateway_authn_initialState_nonempty :
    ∃ s : ScenarioState, scenarioInit idpRsaCfg s :=
  ⟨{ gateway := SecarchAdapterGateway.gatewayEmptyState SecarchAdapterGateway.strictBaseline,
     idp := SecarchAdapterIdentity.emptyState }, rfl, rfl⟩

end SecarchScenarioGatewayAuthn