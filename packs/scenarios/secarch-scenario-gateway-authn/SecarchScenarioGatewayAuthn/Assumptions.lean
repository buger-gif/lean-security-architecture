/-
  SecarchScenarioGatewayAuthn.Assumptions
  ========================================

  场景包的**假设账本**（SPEC §7 / AGENTS.md R3）。

  「API 网关 + 统一身份认证」场景把两个不同模型（网关适配器的 mediation /
  trust-boundary 实例，身份适配器的 trust-boundary 实例）组合成一个
  `ScenarioState`，并复用两者的实例化定理。因此本包的假设分三类：

  1. 场景级前提：威胁模型完备性（A-THRESHOLD）与部署约束
     （A-DEPLOY-gateway-authn）。这两条是这个场景「为什么能落到真实架构」
     的全部未证内容。
  2. 机制迁移前提：A-MECH-mediation / A-MECH-trust-boundary，显式引用
     `secarch-adapter-gateway` 与 `secarch-adapter-identity` 两个适配器包
     各自登记的 attestation（不是在本包里重新论证）。
  3. 底座前提：密码学原语（A-CRYPTO-gateway-authn）、公开规范与产品版本
     （A-VER-envoy / A-VER-oidc）、信任计算基（A-TCB-gateway-idp）。

  每条假设都写明 owner、证据等级（E1–E3）、有效期与「不成立时失效的条目」。
-/
import SecarchScenarioGatewayAuthn.Standard

namespace SecarchScenarioGatewayAuthn

open SecarchCore

set_option maxRecDepth 10000
set_option maxHeartbeats 2000000

/-- 本场景包全部未证假设（8 条）。

  分类：
  * 威胁/覆盖前提：A-THRESHOLD；
  * 部署约束：A-DEPLOY-gateway-authn；
  * 机制迁移：A-MECH-mediation、A-MECH-trust-boundary（引用适配器 attestation）；
  * 密码学基础假设：A-CRYPTO-gateway-authn（primitiveAssumption）；
  * 版本门槛：A-VER-envoy、A-VER-oidc（版本矩阵 verified 行）；
  * 信任计算基：A-TCB-gateway-idp（网关二进制、JWT 库、IdP 实现）。 -/
def premises : List Premise :=
  [ { id := "A-THRESHOLD"
      kind := .hypothesis
      statement :=
        "本包 `tm` 是「API 网关 + 统一身份认证」真实威胁模型的下界：9 条威胁向量\
         （SGA-TV-01…09）覆盖令牌伪造/签名绕过、跨受众/跨签发方重放、过期令牌复用、\
         令牌跨通道重放、confused deputy、授权旁路、算法降级/混淆、IdP 越权签发、\
         凭据跨通道使用；且每条向量在 Lean 中都可证被场景迁移系统捕获\
         （`SecarchCore.Captured`）。未列入向量集合的攻击者行为不在本包结论范围内。"
      owner := "threat-model-review"
      evidence :=
        "E2 工程证据：按 RFC 7519 / RFC 8725（JWT BCP）/ OIDC Core 1.0 / RFC 8705 / \
         OWASP ASVS 4.0 V3/V4 / OWASP API Security Top10 2023 / NIST SP 800-207 / \
         MITRE ATT&CK T1078、T1550、T1557 逐条映射，并由威胁建模评审 \
         （攻击树 + 滥用用例）核对；映射表见 README「威胁模型表」。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-complete-mediation"
        , "scenario.gateway-authn-default-deny"
        , "scenario.gateway-authn-auth-binding"
        , "scenario.gateway-authn-all-properties" ] }
  , { id := "A-DEPLOY-gateway-authn"
      kind := .config
      statement :=
        "部署约束（本场景全部结论的落地条件）：(1) 所有外网入口必须经网关，\
         后端服务不直接暴露公网；(2) ext_authz 在全部路由上强制启用、PDP 未命中\
         默认拒绝（default deny）；(3) JWT 必须校验 iss/aud/exp/alg，alg 只允许\
         RS256/ES256 白名单；(4) 令牌短有效期（≤ 300s）且 nonce/jti 只消费一次；\
         (5) 后端只信任网关转发的身份上下文，不自行解析令牌；(6) mTLS 可选但启用时\
         通道绑定必须生效。模型侧的等价配置由 `strictBaseline`/`agileEs256` 快照给出，\
         其 `SecarchMediation.ConfigMatches` 与 `SecarchTrustBoundary.ConfigMatches`\
         已在适配器包中证明。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：网关配置基线（ext_authz/jwt_authn/mTLS 开关）与配置审计\
         （`envoy --mode validate -c` + `istioctl proxy-config`）、路由清单核对\
         「无未过 ext_authz 的路由」、渗透测试（绕过 ext_authz 直连后端失败）、\
         令牌生命周期评审；配置漂移风险由 A-TCB-gateway-idp 与 README 已知限制覆盖。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-complete-mediation"
        , "scenario.gateway-authn-default-deny"
        , "scenario.gateway-authn-no-bypass"
        , "scenario.gateway-authn-pep-pdp-consistent"
        , "scenario.gateway-authn-token-context-bound"
        , "scenario.gateway-authn-config-matches" ] }
  , { id := "A-MECH-mediation"
      kind := .mechanism
      statement :=
        "网关适配器登记的机制迁移前提（引用 `secarch-adapter-gateway` 包的\
         A-MECH-mediation，attestation 见该包 Pack.lean）：真实网关中介路径\
         （ext_authz 检查 → 路由/上游效果 → 策略代数推进）实例化为\
         `SecarchMediation.Mechanism` 时满足 `MechanismCorrect`；本场景不重新\
         论证，只把该前提作为 `hMech` 传入四条中介端到端定理。"
      owner := "lean-security-architecture"
      evidence :=
        "E2 迁移声明：适配器包已登记 A-MECH-mediation（未证，transfer premise）；\
         理论包在参考机制上证明可满足（`SecarchMediation.referenceMechanism_correct`）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-complete-mediation"
        , "scenario.gateway-authn-default-deny"
        , "scenario.gateway-authn-pep-pdp-consistent"
        , "scenario.gateway-authn-no-bypass"
        , "scenario.gateway-authn-all-properties" ] }
  , { id := "A-MECH-trust-boundary"
      kind := .mechanism
      statement :=
        "网关与 IdP 两侧登记的机制迁移前提（引用 `secarch-adapter-gateway` 与\
         `secarch-adapter-identity` 两个包的 A-MECH-trust-boundary，attestation 见\
         各自 Pack.lean）：真实认证/JWT 路径（jwt_authn 认证、携带 JWT 的调用、\
         重放拒绝、代表调用/显式授权，以及 IdP 的签发/校验会话）实例化为\
         `SecarchTrustBoundary.Mechanism` 时满足 `MechanismCorrect`。本场景把该\
         前提分别作为 hMech 传入网关与身份两侧的信任边界端到端定理。"
      owner := "lean-security-architecture"
      evidence :=
        "E2 迁移声明：两个适配器包均登记 A-MECH-trust-boundary（未证，transfer\
         premise）；理论包在参考机制上证明可满足（`SecarchTrustBoundary.refMechCorrect`）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-auth-binding"
        , "scenario.gateway-authn-token-context-bound"
        , "scenario.gateway-authn-replay-impossible"
        , "scenario.gateway-authn-confused-deputy-impossible"
        , "scenario.gateway-authn-auth-binding-rs256"
        , "scenario.gateway-authn-auth-binding-es256" ] }
  , { id := "A-CRYPTO-gateway-authn"
      kind := .primitiveAssumption
      statement :=
        "签名/消息认证原语（RS256 的 RSASSA-PKCS1-v1_5-SHA256 与 ES256 的\
         ECDSA-P256-SHA256）按不可攻破的基础假设处理：签名不能被伪造、摘要不能\
         碰撞、密钥不可从公开信息恢复。本包不形式化密码学、不提供任何具体算法的\
         安全性证明；算法身份只作为配置值（allowedAlgs / selectedAlg）被语境校验\
         引用，因此换算法（RSA→ECDSA）不需要改安全定理，只需要换配置并重新确认\
         本假设与 A-TCB-gateway-idp 的密钥管理。"
      owner := "crypto-review"
      evidence :=
        "基础假设，不提供算法安全性证明（primitiveAssumption；无形式化证据）。\
         算法选型依据 RFC 7518（JWA）§3.3/§3.4 与 NIST SP 800-57 的密钥管理建议；\
         密钥生成/轮换/存储的实际强度由 A-TCB-gateway-idp 覆盖。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-token-context-bound"
        , "scenario.gateway-authn-auth-binding"
        , "scenario.gateway-authn-auth-binding-rs256"
        , "scenario.gateway-authn-auth-binding-es256" ] }
  , { id := "A-VER-envoy"
      kind := .version
      statement :=
        "网关二进制的公开版本门槛取自版本矩阵 verified 行：envoy.ext-authz ≥ 1.6.0、\
         envoy.jwt-authn ≥ 1.7.0、envoy.ext-proc ≥ 1.17.0、envoy.mtls ≥ 1.0.0；\
         本场景统一以 envoy 1.7.0 作为网关基线（ext_proc 改写路径另需 1.17.0）。\
         低版本缺少对应 proto/语义时，ext_authz 强制与 jwt_authn 语义不在本包\
         结论范围内。"
      owner := "platform-security"
      evidence :=
        "E2 公开版本矩阵：`references/open-source-version-matrix.md` §2.4 的\
         verified 行——envoy.ext-authz 1.6.0 源码存在（v1.5.0 无）、envoy.jwt-authn\
         1.7.0 proto 存在（v1.6.0 404）、envoy.ext-proc 1.17.0 proto 存在（v1.16.0\
         404）、envoy.mtls 1.0.0；核实日期 2026-12-04。"
      validUntil := "2027-06-04"
      component :=
        some { name := "envoy"
               spec := "≥1.7.0（ext_authz / jwt_authn / mTLS）；ext_proc 需 ≥1.17.0"
               upstream := "https://github.com/envoyproxy/envoy"
               version := "1.7.0"
               commit := ""
               license := "Apache-2.0" }
      ifFalse :=
        [ "scenario.gateway-authn-complete-mediation"
        , "scenario.gateway-authn-no-bypass"
        , "scenario.gateway-authn-token-context-bound" ] }
  , { id := "A-VER-oidc"
      kind := .version
      statement :=
        "身份标准版本：OpenID Connect Core 1.0（2014-11 Final，errata 按官方规范页）、\
         RFC 7519 JWT（2015-05）、RFC 7517 JWK（2015-05）、RFC 7518 JWA（2015-05）、\
         RFC 8705（mTLS 绑定令牌）、RFC 7636 PKCE（2015-09）。运行环境必须实现上述\
         规范语义；令牌的 iss/aud/exp/alg/nonce 校验按这些规范解释，规范版本漂移\
         （如新增算法或变更校验规则）时本包结论需重新评估。"
      owner := "platform-security"
      evidence :=
        "E2 公开规范版本：`references/open-source-version-matrix.md` §2.5 对应行为\
         verified（oidc.discovery、jwt.rfc7519、oauth.pkce 等）；核实日期 2026-12-04。"
      validUntil := "2027-06-04"
      component :=
        some { name := "oidc-provider"
               spec := "OIDC Core 1.0 / RFC 7519 / RFC 7518 / RFC 8705"
               upstream := "https://openid.net/specs/openid-connect-core-1_0.html"
               version := "OIDC-Core-1.0"
               commit := ""
               license := "N/A" }
      ifFalse :=
        [ "scenario.gateway-authn-auth-binding-rs256"
        , "scenario.gateway-authn-token-context-bound-rs256"
        , "scenario.gateway-authn-auth-binding-es256"
        , "scenario.gateway-authn-idp-algorithm-agility" ] }
  , { id := "A-TCB-gateway-idp"
      kind := .tcb
      statement :=
        "信任计算基：网关二进制（Envoy 及 ext_authz/jwt_authn 扩展）、JWT/JWS 库实现、\
         IdP 实现（含密钥分发与撤销端点）、证书/密钥管理、控制面（配置下发）与\
         主机运行时均按可信处理。本包只建模抽象请求路径与会话状态，不建模这些\
         组件的实现缺陷（HTTP 解析、请求走私、JWT 库解析漏洞、IdP 实现漏洞等）。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：二进制来源与版本校验、`envoy --mode validate -c` 配置校验、\
         构建溯源与 SBOM、JWT 库版本公告跟踪、渗透测试与红队演练（证据登记在部署\
         侧，不在本包）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.gateway-authn-complete-mediation"
        , "scenario.gateway-authn-no-bypass"
        , "scenario.gateway-authn-auth-binding"
        , "scenario.gateway-authn-replay-impossible"
        , "scenario.gateway-authn-all-properties" ] } ]

/-- 假设条数：8 条（威胁/部署/机制×2/密码学/版本×2/TCB）。 -/
theorem premises_length : premises.length = 8 := rfl

/-- 假设账本完整性：每条都有 owner、evidence、validUntil。 -/
theorem premises_complete :
    premises.all
      (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty) = true :=
  rfl

/-- 假设 id 清单长度：8 条（可被 `Pack.lean` 的 `premises` 引用）。 -/
theorem premise_ids_length : (premises.map (fun p => p.id)).length = 8 := rfl

end SecarchScenarioGatewayAuthn