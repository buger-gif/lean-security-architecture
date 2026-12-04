/-
  SecarchAdapterGateway.Assumptions
  =================================

  适配器包的**假设账本**（SPEC §7 / AGENTS.md R3）：所有未在 Lean 中证明的内容
  都在这里登记，每条含 owner、evidence、validUntil、ifFalse（假设不成立时失效的
  条目/定理）。

  `ifFalse` 用本包条目 id 或定理名标注：假设不成立时，依赖它的条目不能作为
  「已证明」证据使用。
-/
import SecarchAdapterGateway.Standard
import SecarchAdapterGateway.Model
import SecarchAdapterGateway.Snapshot

namespace SecarchAdapterGateway

/-- 本适配器包全部未证假设。

分类：
* 机制/配置前提：A-MECH-mediation、A-MECH-trust-boundary、A-CFG-gateway；
* 密码学基础假设：A-CRYPTO-gateway；
* 版本门槛：A-VER-envoy-1.7.0（版本矩阵 verified 行）；
* 信任计算基：A-TCB-gateway（部署/二进制/解析器/控制面）；
* 威胁覆盖：A-COVER-gateway（攻击者行为落在威胁模型内）。 -/
def premises : List Premise :=
  [ { id := "A-MECH-mediation"
      kind := .mechanism
      statement :=
        "适配器把真实网关中介路径（ext_authz 检查 → 路由/上游效果 → 策略代数推进）实例化为 SecarchMediation.Mechanism 时满足 MechanismCorrect：检查步记录 PEP 判定并按 allow 签发授权许可，效果步要求 PEP 在位、许可未过期且 PDP 允许，管理步推进代数并清空许可。"
      owner := "lean-security-architecture"
      evidence :=
        "未证；适配器侧 transfer premise。证据等级 E2：理论包在参考机制上证明可满足（SecarchMediation.referenceMechanism_correct、referenceMechanism_configMatches），真实网关迁移与模型的一致性未证。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.gateway-complete-mediation"
        , "adapter.gateway-default-deny"
        , "adapter.gateway-pep-pdp-consistent"
        , "adapter.gateway-no-bypass" ] }
  , { id := "A-MECH-trust-boundary"
      kind := .mechanism
      statement :=
        "适配器把真实网关认证/JWT 路径（jwt_authn 认证、携带 JWT 的调用、重放拒绝、代表调用与显式授权）实例化为 SecarchTrustBoundary.Mechanism 时满足 MechanismCorrect：认证事件只建立通道绑定，携带令牌的 call 只接受通过语境校验且 nonce/序号未消费的令牌，重放是恒等迁移，代表调用需要显式授权。"
      owner := "lean-security-architecture"
      evidence :=
        "未证；适配器侧 transfer premise。证据等级 E2：理论包在参考机制上证明可满足（SecarchTrustBoundary.refMechCorrect），真实网关迁移与模型的一致性未证。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.gateway-auth-binding"
        , "adapter.gateway-token-context-bound"
        , "adapter.gateway-replay-impossible" ] }
  , { id := "A-CFG-gateway"
      kind := .config
      statement :=
        "部署配置快照与 `strictBaseline`（或 `agileEs256`）一致：ext_authz 在路由上启用、PDP 未命中默认拒绝、jwt_authn 强制校验、签发者/受众/算法白名单/选定算法/最大时龄与该样例逐字段相同。该快照满足 SecarchMediation.ConfigMatches 与 SecarchTrustBoundary.ConfigMatches。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证：strictBaseline_mediation_matches、strictBaseline_trust_matches、agileEs256_mediation_matches、agileEs256_trust_matches（见 ConfigMatches.lean）；配置漂移（部署与快照不一致）由 A-TCB-gateway 与 README 已知限制覆盖。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.gateway-trust-config-rs256"
        , "adapter.gateway-trust-config-es256"
        , "adapter.gateway-complete-mediation"
        , "adapter.gateway-token-context-bound" ] }
  , { id := "A-CRYPTO-gateway"
      kind := .primitiveAssumption
      statement :=
        "签名/消息认证明文原语（RS256 / ES256 的签名与摘要）按不可攻破的基础假设处理：签名不能被伪造、摘要不能碰撞。本包不形式化密码学、不提供任何具体算法的安全性证明；算法身份只作为配置值（allowedAlgs / selectedAlg）被语境校验引用，换算法不需要改安全定理。"
      owner := "lean-security-architecture"
      evidence :=
        "基础假设，不提供算法安全性证明（primitiveAssumption；证据等级：无，未形式化密码学；算法强度与密钥管理由 A-TCB-gateway 的部署流程与外部评审覆盖）"
      validUntil := ""
      ifFalse :=
        [ "adapter.gateway-token-context-bound"
        , "adapter.gateway-replay-impossible"
        , "adapter.gateway-auth-binding" ] }
  , { id := "A-VER-envoy-1.7.0"
      kind := .version
      statement :=
        "网关二进制的公开版本门槛取自版本矩阵 verified 行：envoy.ext-authz ≥ 1.6.0、envoy.jwt-authn ≥ 1.7.0、envoy.ext-proc ≥ 1.17.0、envoy.mtls ≥ 1.0.0；本包统一以 envoy 1.7.0 作为网关基线（ext_proc 改写场景另需 1.17.0，见 Compat）。"
      owner := "lean-security-architecture"
      evidence :=
        "版本矩阵 verified 行（references/open-source-version-matrix.md §2.4）：envoy.ext-authz 1.6.0 源码存在（v1.5.0 无）、envoy.jwt-authn 1.7.0 proto 存在（v1.6.0 404）、envoy.ext-proc 1.17.0 proto 存在（v1.16.0 404）、envoy.mtls 1.0.0；核实日期 2026-12-04。"
      validUntil := "2027-06-30"
      component :=
        some { name := "envoy"
               spec := "≥1.7.0（ext_authz / jwt_authn / mTLS）；ext_proc 需 ≥1.17.0"
               upstream := "https://github.com/envoyproxy/envoy"
               version := "1.7.0"
               commit := ""
               license := "Apache-2.0" }
      ifFalse :=
        [ "SecarchAdapterGateway.gateway_compat_applicable"
        , "SecarchAdapterGateway.gateway_compat_noGo" ] }
  , { id := "A-TCB-gateway"
      kind := .tcb
      statement :=
        "信任计算基：网关二进制（Envoy）、配置解析/校验器、JWT 库实现、控制面（如 Istio 的配置下发）、证书/密钥管理与主机运行时均按可信处理；本包只建模抽象请求路径，不建模这些组件的实现缺陷。"
      owner := "lean-security-architecture"
      evidence :=
        "未形式化；证据等级 E2：二进制来源与版本校验、`envoy --mode validate -c` 配置校验、`istioctl proxy-config` 审计配置、构建溯源与渗透测试（证据登记在部署侧，不在本包）。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.gateway-complete-mediation"
        , "adapter.gateway-no-bypass"
        , "adapter.gateway-auth-binding"
        , "adapter.gateway-replay-impossible" ] }
  , { id := "A-COVER-gateway"
      kind := .hypothesis
      statement :=
        "部署场景的实际攻击者行为落在威胁模型内：绕过 ext_authz 直连上游、重放已消费 JWT、跨通道复用凭证、令牌语境不符、未授权代表调用等攻击都是网关迁移系统的一步；威胁模型的攻击向量必须在适配器登记。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证：Theorems 中 `gatewayStep` 的迁移与威胁向量逐条对应；真实威胁覆盖由部署侧威胁建模评审保证（本包只登记前提）。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.gateway-complete-mediation"
        , "adapter.gateway-default-deny"
        , "adapter.gateway-pep-pdp-consistent"
        , "adapter.gateway-no-bypass"
        , "adapter.gateway-auth-binding"
        , "adapter.gateway-token-context-bound"
        , "adapter.gateway-replay-impossible" ] } ]

/-! ## 前提映射（条目 → binder） -/

/-- 中介侧条目的三前提映射。 -/
def mediationPremises : List PremiseRef :=
  [ { premiseId := "A-MECH-mediation", binder := "hMech" }
  , { premiseId := "A-CFG-gateway", binder := "hCfg" }
  , { premiseId := "A-COVER-gateway", binder := "hCover" } ]

/-- 信任边界侧条目的三前提映射。 -/
def trustPremises : List PremiseRef :=
  [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
  , { premiseId := "A-CFG-gateway", binder := "hCfg" }
  , { premiseId := "A-COVER-gateway", binder := "hCover" } ]

/-- 配置匹配条目的前提映射：配置前提本身（`hCfg` 由具体证明给出，不再依赖机制前提）。 -/
def configPremises : List PremiseRef :=
  [ { premiseId := "A-CFG-gateway", binder := "hCfg" } ]

end SecarchAdapterGateway