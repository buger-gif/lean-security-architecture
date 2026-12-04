/-
  SecarchScenarioGatewayAuthn.Pack
  =================================

  场景包的 **Pack 元数据与条目**（SPEC §7 / §9）。

  本包是「公开标准的 API 网关 + 统一身份认证」场景：外网请求经网关（Envoy 类）
  做认证（JWT/OIDC、可选 mTLS）与授权（ext_authz，默认拒绝），后端服务只信任
  网关转发的身份上下文；IdP 签发/校验令牌（RS256/ES256 可换）。不绑定厂商。

  条目全部 `layer := "scenario"`：它们把 `secarch-adapter-gateway`（网关模型）
  与 `secarch-adapter-identity`（IdP 模型）的实例化定理，经统一 `ScenarioState`
  组合后重述为端到端结论。定理前提里的 `hMech`（机制迁移）保留为显式参数，
  `hCfg`（配置匹配）由适配器已证常量消去，`hCover`（威胁覆盖）由本包 `coverage`
  消去；`premises` 字段登记这三类前提，`assumptions` 登记场景假设。
-/
import SecarchScenarioGatewayAuthn.Standard

namespace SecarchScenarioGatewayAuthn

open SecarchCore

/-- 场景包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-scenario-gateway-authn"
    title := "API 网关 + 统一身份认证场景（公开标准，不绑定厂商）"
    version := "0.1.0"
    categories := ["policy-enforcement", "trust-boundary", "identity-auth"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现漏洞不在模型内：HTTP 解析差异、请求走私（RFC 9112 §3.3 边界）、JWT/JWS 库解析缺陷、IdP 实现漏洞；这些属于 A-TCB-gateway-idp，不由本包定理覆盖。"
      , "密码学原语仅作基础假设（A-CRYPTO-gateway-authn）：本包不形式化 RS256/ES256，不提供任何具体算法的安全性证明；算法身份只作为配置值参与语境校验。"
      , "MechanismCorrect 是转移前提（A-MECH-mediation / A-MECH-trust-boundary）：真实网关与 IdP 的抽象机与适配器模型之间的一致性未在本包证明，由两个适配器包的 attestation 承担。"
      , "威胁完备性为假设（A-THRESHOLD）：`tm` 是真实威胁模型的下界；未列入 9 条向量（SGA-TV-01…09）的攻击者行为不在结论范围内。" ] }

/-- 场景包条目（18 条，全部 `layer := "scenario"`）。

  覆盖：网关 mediation 四条（complete_mediation / default_deny /
  pep_pdp_consistent / no_bypass）、网关 trust-boundary 四条（auth_binding /
  token_context_bound / replay_impossible / confused_deputy_impossible）、
  IdP RS256 四条 + ES256 两条、聚合一条、算法敏捷性两条、机制前提可满足一条。 -/
def entries : List Entry :=
  [ { id := "scenario.gateway-authn-complete-mediation"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_complete_mediation"
      layer := "scenario"
      category := "mediation"
      statement :=
        "在场景威胁模型 SGA-TV-01…09 下，网关组合态满足完整中介（CompleteMediation）：每个已提交效果都能在检查日志里找到同请求、允许且同代数的检查记录。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-mediation", "A-TCB-gateway-idp"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library", "oidc-idp-implementation"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-02", "SGA-TV-03", "SGA-TV-04", "SGA-TV-05", "SGA-TV-06"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-default-deny"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_default_deny"
      layer := "scenario"
      category := "mediation"
      statement :=
        "在场景威胁模型下，PDP 未命中策略时网关一律拒绝（DefaultDeny）：不允许隐式放行，覆盖授权旁路向量 SGA-TV-05。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-mediation"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-05"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-pep-pdp-consistent"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_pep_pdp_consistent"
      layer := "scenario"
      category := "mediation"
      statement :=
        "在场景威胁模型下，网关 PEP 记录的判定与 PDP 判定一致（PepPdpConsistent）：PEP 不能自行改写或绕过 PDP 决策。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-mediation"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-04", "SGA-TV-05"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-no-bypass"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_no_bypass"
      layer := "scenario"
      category := "mediation"
      statement :=
        "在场景威胁模型下，网关所有效果都经过 PEP（NoBypass）：不存在未走 ext_authz 就到达上游的请求路径，覆盖授权旁路向量 SGA-TV-05。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-mediation", "A-TCB-gateway-idp"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "control-plane"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-05"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-auth-binding"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_auth_binding"
      layer := "scenario"
      category := "trust-boundary"
      statement :=
        "在场景威胁模型下，网关通道凭据与身份绑定（AuthBinding）：凭据只能在其认证通道上使用，且通道始终绑定到该主体；覆盖令牌跨通道重放与凭据跨通道向量 SGA-TV-08/09。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-08", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-token-context-bound"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_token_context_bound"
      layer := "scenario"
      category := "trust-boundary"
      statement :=
        "在场景威胁模型下，被接受的令牌满足语境约束（TokenContextBound）：iss/aud 精确匹配、alg 在白名单内、未过期、绑定到当前通道主体；覆盖令牌伪造、跨受众/签发方重放、过期复用、算法降级向量 SGA-TV-01/02/03/06。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn", "A-VER-oidc"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library", "oidc-idp-implementation"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-02", "SGA-TV-03", "SGA-TV-06"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-replay-impossible"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_replay_impossible"
      layer := "scenario"
      category := "trust-boundary"
      statement :=
        "在场景威胁模型下，令牌重放不可能（ReplayImpossible）：已接受令牌的 nonce 已消费且序号严格推进，重放事件不产生状态迁移；覆盖过期复用与跨通道重放向量 SGA-TV-03/09。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-03", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-confused-deputy-impossible"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_confused_deputy_impossible"
      layer := "scenario"
      category := "trust-boundary"
      statement :=
        "在场景威胁模型下，混淆代理不可能（ConfusedDeputyImpossible）：代表调用要么主体就是被代理者，要么持有显式授权，不允许低权限用户借网关身份访问高权限接口；覆盖 SGA-TV-04。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-trust-boundary"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-04"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-auth-binding-rs256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_auth_binding_rs256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 RS256 配置（oidcRsaBaseline）下，IdP 组合态满足 AuthBinding：身份通道凭据只能在其认证通道上使用且绑定到该主体；这是算法敏捷性的 RS256 一侧。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-08", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-token-context-bound-rs256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_token_context_bound_rs256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 RS256 配置下，IdP 组合态满足 TokenContextBound：被接受令牌的 iss/aud/alg/时龄符合配置且绑定到通道主体；RS256 一侧的语境绑定结论。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-01", "SGA-TV-02", "SGA-TV-03"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-replay-impossible-rs256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_replay_impossible_rs256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 RS256 配置下，IdP 组合态满足 ReplayImpossible：已接受令牌的 nonce 已消费且序号推进，重放不产生迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-03", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-confused-deputy-impossible-rs256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_confused_deputy_impossible_rs256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 RS256 配置下，IdP 组合态满足 ConfusedDeputyImpossible：代表调用需要显式授权，IdP 侧不允许混淆代理。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-04"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-auth-binding-es256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_auth_binding_es256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 ES256 配置（oidcEs256Baseline）下，IdP 组合态满足 AuthBinding：同一机制在 ECDSA 算法下保持通道绑定结论，演示算法敏捷性（换算法不改定理）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-08", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-token-context-bound-es256"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_token_context_bound_es256"
      layer := "scenario"
      category := "identity-auth"
      statement :=
        "在 ES256 配置下，IdP 组合态满足 TokenContextBound：iss/aud/alg/时龄与通道绑定结论在 ECDSA 下保持。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-VER-oidc", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-VER-oidc", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"]
      threatModel := ["SGA-TV-01", "SGA-TV-02", "SGA-TV-03"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-all-properties"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_all_properties"
      layer := "scenario"
      category := "aggregate"
      statement :=
        "聚合定理：在三个机制前提（网关 mediation、网关 trust-boundary、IdP trust-boundary）与场景威胁模型下，场景组合态同时满足 12 项安全性质（网关 4 条中介 + 4 条信任边界 + IdP RS256 4 条）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-gateway-authn", "A-MECH-mediation", "A-MECH-trust-boundary", "A-CRYPTO-gateway-authn", "A-VER-oidc", "A-TCB-gateway-idp"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library", "oidc-idp-implementation", "control-plane"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMechMed" }
        , { premiseId := "A-MECH-trust-boundary", binder := "hMechTrust" }
        , { premiseId := "A-MECH-trust-boundary", binder := "hMechIdp" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-02", "SGA-TV-03", "SGA-TV-04", "SGA-TV-05", "SGA-TV-06", "SGA-TV-07", "SGA-TV-08", "SGA-TV-09"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-gateway-algorithm-agility"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_gateway_algorithm_agility"
      layer := "scenario"
      category := "algorithm-agility"
      statement :=
        "网关算法敏捷性：同一机制在 RS256 基线（strictBaseline）与 ES256 基线（agileEs256）下各有一份 ConfigMatches 证明，且两者选定算法不同；换算法只改配置，不改信任边界定理。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-DEPLOY-gateway-authn", "A-CRYPTO-gateway-authn", "A-VER-envoy"]
      tcb := ["lean-4.36.0-kernel", "envoy-1.7.0-binary", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-CRYPTO-gateway-authn", binder := "strictBaseline" }
        , { premiseId := "A-VER-envoy", binder := "agileEs256" }
        , { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_config_matches"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-06"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-idp-algorithm-agility"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_idp_algorithm_agility"
      layer := "scenario"
      category := "algorithm-agility"
      statement :=
        "IdP 算法敏捷性：身份机制在 RS256 与 ES256 两个配置下各有一份 ConfigMatches 证明，且选定算法不同（直接引用身份适配器已证的 identity_algorithm_agility）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-VER-oidc", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel", "oidc-idp-implementation", "jwt-jws-library"]
      premises :=
        [ { premiseId := "A-CRYPTO-gateway-authn", binder := "oidcRsaBaseline" }
        , { premiseId := "A-VER-oidc", binder := "oidcEs256Baseline" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_config_matches"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-06"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.gateway-authn-mechanism-premises-satisfiable"
      theoremName := "SecarchScenarioGatewayAuthn.scenario_gateway_authn_mechanism_premises_satisfiable"
      layer := "scenario"
      category := "nonvacuity"
      statement :=
        "非空洞性：中介与信任边界两个机制前提各自可满足——理论包在参考机制上证明的 MechanismCorrect 见证（referenceMechanism_correct / refMechCorrect）分别适用于本场景使用的配置，说明端到端定理不是空真结论。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-DEPLOY-gateway-authn", "A-CRYPTO-gateway-authn"]
      tcb := ["lean-4.36.0-kernel"]
      premises :=
        [ { premiseId := "A-DEPLOY-gateway-authn", binder := "hCfg" } ]
      satisfiableBy := some "SecarchScenarioGatewayAuthn.scenario_gateway_authn_config_matches"
      discriminates := ["SecarchScenarioGatewayAuthn.scenario_gateway_authn_lax_config_discriminator"]
      threatModel := ["SGA-TV-01", "SGA-TV-05"]
      source := "SecarchScenarioGatewayAuthn/Scenario.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按 layer 过滤条目（本包全部为 `"scenario"`）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun entry => entry.layer = layer)

/-- 按类别索引条目 id。 -/
def categoryIndex : List (String × List String) :=
  [ ("mediation", ["scenario.gateway-authn-complete-mediation",
                   "scenario.gateway-authn-default-deny",
                   "scenario.gateway-authn-pep-pdp-consistent",
                   "scenario.gateway-authn-no-bypass"])
  , ("trust-boundary", ["scenario.gateway-authn-auth-binding",
                        "scenario.gateway-authn-token-context-bound",
                        "scenario.gateway-authn-replay-impossible",
                        "scenario.gateway-authn-confused-deputy-impossible"])
  , ("identity-auth", ["scenario.gateway-authn-auth-binding-rs256",
                       "scenario.gateway-authn-token-context-bound-rs256",
                       "scenario.gateway-authn-replay-impossible-rs256",
                       "scenario.gateway-authn-confused-deputy-impossible-rs256",
                       "scenario.gateway-authn-auth-binding-es256",
                       "scenario.gateway-authn-token-context-bound-es256"])
  , ("algorithm-agility", ["scenario.gateway-authn-gateway-algorithm-agility",
                           "scenario.gateway-authn-idp-algorithm-agility"])
  , ("aggregate", ["scenario.gateway-authn-all-properties"])
  , ("nonvacuity", ["scenario.gateway-authn-mechanism-premises-satisfiable"]) ]

/-- 条目数：18 条，全部 layer "scenario"。 -/
theorem entries_all_scenario : (entriesIn "scenario").length = 18 := by
  decide

/-- 引用格式示例（SPEC §4）：`pack.cite entryId`。 -/
example :
    pack.cite "scenario.gateway-authn-complete-mediation" =
      "secarch-scenario-gateway-authn@0.1.0#scenario.gateway-authn-complete-mediation" :=
  rfl

end SecarchScenarioGatewayAuthn