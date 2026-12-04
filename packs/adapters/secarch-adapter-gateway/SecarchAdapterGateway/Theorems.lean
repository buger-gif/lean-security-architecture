/-
  SecarchAdapterGateway.Theorems
  ==============================

  实例化定理：把 `secarch-mediation` / `secarch-trust-boundary` 的两个通用定理
  家族实例化到 `strictBaseline` 部署（Envoy 类网关：ext_authz + JWT）。

  每个定理：

  * **消去** `ConfigMatches`（由 `ConfigMatches` 文件中的具体证明 `hCfg` 提供，
    不在定理里重复证明）；
  * **保留** 机制前提 `hMech`（适配器登记 A-MECH-mediation / A-MECH-trust-boundary，
    见 `Assumptions`）与威胁覆盖前提 `hCover`（适配器部署侧评估，登记 A-COVER）；
  * **保留攻击闭包形状**：结论是对威胁模型攻击闭关包
    `fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'` 的不变式。

  这些定理的 `ConfigMatches` 输入分别是 `strictBaseline_mediation_matches` /
  `strictBaseline_trust_matches`（见 `ConfigMatches`）；算法敏捷性由
  `Companions` 中同一形状的 `agileEs256` 实例化给出（证明项相同，只换配置）。 -/
import SecarchAdapterGateway.Snapshot
import SecarchAdapterGateway.ConfigMatches
import SecarchMediation.Theorems.Mediation
import SecarchTrustBoundary.Theorems.TrustBoundary

namespace SecarchAdapterGateway

/-! ## 1. 中介侧（ext_authz × PDP → 路由/上游效果） -/

/-- 完全中介实例化：每个到达上游的效果都有对应的 allow 检查记录。 -/
theorem gateway_complete_mediation_instantiated
    (hMech : SecarchMediation.MechanismCorrect (gatewayMediationMech strictBaseline)
      (mediationConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayMediationMech strictBaseline).init
      (SecarchMediation.CompleteMediation (gatewayMediationMech strictBaseline)
        (mediationConfigOf strictBaseline)) :=
  SecarchMediation.complete_mediation (gatewayMediationMech strictBaseline)
    (mediationConfigOf strictBaseline) tm hMech strictBaseline_mediation_matches hCover

/-- 默认拒绝实例化：策略未命中时 PDP 判定为拒绝。 -/
theorem gateway_default_deny_instantiated
    (hMech : SecarchMediation.MechanismCorrect (gatewayMediationMech strictBaseline)
      (mediationConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayMediationMech strictBaseline).init
      (SecarchMediation.DefaultDeny (gatewayMediationMech strictBaseline)
        (mediationConfigOf strictBaseline)) :=
  SecarchMediation.default_deny (gatewayMediationMech strictBaseline)
    (mediationConfigOf strictBaseline) tm hMech strictBaseline_mediation_matches hCover

/-- PEP/PDP 一致实例化：到达上游的效果记录里 PEP 判定与 PDP 判定一致。 -/
theorem gateway_pep_pdp_consistent_instantiated
    (hMech : SecarchMediation.MechanismCorrect (gatewayMediationMech strictBaseline)
      (mediationConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayMediationMech strictBaseline).init
      (SecarchMediation.PepPdpConsistent (gatewayMediationMech strictBaseline)
        (mediationConfigOf strictBaseline)) :=
  SecarchMediation.pep_pdp_consistent (gatewayMediationMech strictBaseline)
    (mediationConfigOf strictBaseline) tm hMech strictBaseline_mediation_matches hCover

/-- 无旁路实例化：到达上游的每个效果记录都经过 PEP（`pepOn = true`）。 -/
theorem gateway_no_bypass_instantiated
    (hMech : SecarchMediation.MechanismCorrect (gatewayMediationMech strictBaseline)
      (mediationConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayMediationMech strictBaseline).init
      (SecarchMediation.NoBypass (gatewayMediationMech strictBaseline)
        (mediationConfigOf strictBaseline)) :=
  SecarchMediation.no_bypass (gatewayMediationMech strictBaseline)
    (mediationConfigOf strictBaseline) tm hMech strictBaseline_mediation_matches hCover

/-! ## 2. 信任边界侧（JWT 认证 / 令牌语境 / 重放防护） -/

/-- 认证绑定实例化：通道上认证过的身份与绑定身份一致（M=数据面
    `jwt_authn` 认证投影）。 -/
theorem gateway_auth_binding_instantiated
    (hMech : SecarchTrustBoundary.MechanismCorrect (gatewayTrustMech strictBaseline)
      (trustConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayTrustMech strictBaseline).init
      (SecarchTrustBoundary.AuthBinding (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline)) :=
  SecarchTrustBoundary.auth_binding (gatewayTrustMech strictBaseline)
    (trustConfigOf strictBaseline) tm hMech strictBaseline_trust_matches hCover

/-- 令牌语境绑定实例化：通道上的 JWT 满足 issuer/audience/算法/时龄四项语境，
    且其主体与通道绑定主体一致（`allowed_algorithms` 由配置 `strictBaseline`
    固定为 RS256；换算法见 `Companions` 的 ES256 实例）。 -/
theorem gateway_token_context_bound_instantiated
    (hMech : SecarchTrustBoundary.MechanismCorrect (gatewayTrustMech strictBaseline)
      (trustConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayTrustMech strictBaseline).init
      (SecarchTrustBoundary.TokenContextBound (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline)) :=
  SecarchTrustBoundary.token_context_bound (gatewayTrustMech strictBaseline)
    (trustConfigOf strictBaseline) tm hMech strictBaseline_trust_matches hCover

/-- 重放不可能实例化：生效令牌的 nonce 已消费且序号已推进；`replay` 事件
    没有迁移（被拒绝）。 -/
theorem gateway_replay_impossible_instantiated
    (hMech : SecarchTrustBoundary.MechanismCorrect (gatewayTrustMech strictBaseline)
      (trustConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayTrustMech strictBaseline).init
      (SecarchTrustBoundary.ReplayImpossible (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline)) :=
  SecarchTrustBoundary.replay_impossible (gatewayTrustMech strictBaseline)
    (trustConfigOf strictBaseline) tm hMech strictBaseline_trust_matches hCover

end SecarchAdapterGateway