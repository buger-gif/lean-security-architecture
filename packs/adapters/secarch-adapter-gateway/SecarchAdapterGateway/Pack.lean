/-
# SecarchAdapterGateway.Pack — 包清单、条目元数据

本文件是网关适配器包的「公开接口」：`pack` 给出包级元数据与排除项，
`entries` 是本包九条机器检查条目（2 条 config-matches + 7 条实例化定理）的
元数据；假设账本在 `Assumptions.lean`（`premises` / `mediationPremises` /
`trustPremises` / `configPremises`），条目定理在 `ConfigMatches.lean` 与
`Theorems.lean`，伴随定理在 `Companions.lean`，公理审计在 `Audit.lean`。

条目规则（`packs/SPEC.md` §6/§9）：

- `id` 形如 `<line>.<kebab>`，`line` 与 `Entry.layer` 一致（本包 `layer := "adapter"`）；
- `theoremName` 是真实存在的 Lean 常量（`#check` 通过）；
- `status := .modelChecked`、`confidence := .verified`、`evidenceSubject := some .model`：
  定理已在 `lake build` 中机器检查，但证明的是模型，不是实现；
- `premises` 映射 `hMech` / `hCfg` / `hCover`：实例化定理用 `hMech`（机制正确性，
  未证、适配器登记）与 `hCover`（威胁模型覆盖，未证），`hCfg` 由
  `ConfigMatches` 见证定理消去；
- `satisfiableBy` / `discriminates` 指向理论包或本包的伴随定理。
-/

import SecarchCore

import SecarchAdapterGateway.Standard
import SecarchAdapterGateway.Model
import SecarchAdapterGateway.Snapshot
import SecarchAdapterGateway.ConfigMatches
import SecarchAdapterGateway.Assumptions
import SecarchAdapterGateway.Theorems
import SecarchAdapterGateway.Companions

namespace SecarchAdapterGateway

/-! ## 一、包清单 -/

/-- 网关适配器包的包级元数据。

`excludes` 明确本包**不**主张的内容：实现层漏洞、模型-实现差距、
`MechanismCorrect` / `ConfigMatches` 的登记性质，以及密码学原语的基础假设。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-gateway"
    title := "Secarch Adapter — API Gateway (Envoy-class ext_authz / JWT filter)"
    version := "0.1.0"
    categories := ["policy-enforcement", "trust-boundary", "cryptography"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现漏洞不在模型内：HTTP/1.1、HTTP/2 与头字段解析漏洞，请求走私，过滤器并发竞态，JWT 库实现缺陷均不建模"
      , "MechanismCorrect（网关机制行为落在抽象契约内）是未证的迁移前提，由适配器登记；本包不证明真实 Envoy 二进制与该模型等价"
      , "MechanismCorrect 与 ConfigMatches 由适配器登记：ConfigMatches 仅在模型的配置取值上可证，部署侧配置快照仍需人工复核"
      , "密码学原语（RS256/ES256 的签名与摘要）只作不可攻破的基础假设：不形式化密码学，不提供任何具体算法的安全性证明"
      , "动态配置（xDS 热更新）与 ext_authz 不可用时的 fail-open/fail-closed 竞态不在模型内，只作为部署约束在 README 登记"
      , "TLS 握手细节与会话恢复不在模型内：只假设 mTLS 通道身份由数据面认证后作为 chanBound 输入"
      , "威胁模型只覆盖模型内可表达的网关攻击向量；控制面（Istio/PDP）实现漏洞不在范围" ] }

/-! ## 二、条目清单 -/

/- 本包九条机器检查条目的前提映射在 `Assumptions.lean`：
`mediationPremises`（hMech=mediation, hCfg, hCover）与
`trustPremises`（hMech=trust-boundary, hCfg, hCover）、`configPremises`（hCfg）。 -/

/-- 本包条目清单：2 条 config-matches（RS256 / ES256）+ 7 条实例化定理。 -/
def entries : List Entry :=
  [ { id := "adapter.gateway-trust-config-rs256"
      theoremName := "SecarchAdapterGateway.strictBaseline_trust_matches"
      layer := "adapter"
      category := "trust-boundary"
      statement :=
        "严格基线配置（strictBaseline）满足 SecarchTrustBoundary.ConfigMatches：\
         selectedAlg = RS256 在 allowedAlgs 白名单内、issuer ≠ audience、\
         maxTokenAge = 300 > 0，且网关 checkToken 恰好实现 issuer/audience/\
         算法/有效期四项语境检查。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-gateway"]
      premises :=
        [ { premiseId := "A-CFG-gateway", binder := "hCfg" } ]
      satisfiableBy := some "SecarchAdapterGateway.gateway_algorithm_agility"
      discriminates := ["SecarchAdapterGateway.laxNoAuthz_trust_config_not_matches"]
      source := "SecarchAdapterGateway/ConfigMatches.lean; RFC 7519 §4.1.1/4.1.3"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-trust-config-es256"
      theoremName := "SecarchAdapterGateway.agileEs256_trust_matches"
      layer := "adapter"
      category := "cryptography"
      statement :=
        "算法敏捷性配置（agileEs256）满足 SecarchTrustBoundary.ConfigMatches：\
         selectedAlg = ES256 在 allowedAlgs 白名单内、issuer ≠ audience、\
         maxTokenAge = 300 > 0，且网关 checkToken 的实现不依赖具体算法身份。\
         换算法只改配置，不改机制与定理。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-gateway"]
      premises :=
        [ { premiseId := "A-CFG-gateway", binder := "hCfg" } ]
      satisfiableBy := some "SecarchAdapterGateway.gateway_algorithm_agility"
      discriminates := ["SecarchAdapterGateway.misalignedAlg_trust_config_not_matches"]
      source := "SecarchAdapterGateway/ConfigMatches.lean; RFC 7518 §3.4 (ES256)"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-complete-mediation"
      theoremName := "SecarchAdapterGateway.gateway_complete_mediation_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement :=
        "完整中介实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上每个已执行的效果都有同一请求的允许检查记录与之对应——\
         网关不存在绕过 PEP 的效果。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-gateway", "A-COVER-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "ext_authz / jwt_authn HTTP 过滤器"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchMediation.complete_mediation_satisfiable"
      discriminates := ["SecarchMediation.complete_mediation_discriminates"]
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"]
      source := "SecarchAdapterGateway/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-default-deny"
      theoremName := "SecarchAdapterGateway.gateway_default_deny_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement :=
        "默认拒绝实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上 PDP 未给出策略的请求一律被拒绝——网关不会因策略缺失\
         而放行。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-gateway", "A-COVER-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "ext_authz / jwt_authn HTTP 过滤器"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchMediation.default_deny_satisfiable"
      discriminates := ["SecarchAdapterGateway.default_deny_requires_config"]
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"]
      source := "SecarchAdapterGateway/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-pep-pdp-consistent"
      theoremName := "SecarchAdapterGateway.gateway_pep_pdp_consistent_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement :=
        "PEP/PDP 一致实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上每个效果记录的 PEP 决策与 PDP 决策相同——数据面执行\
         与策略面判定不漂移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-gateway", "A-COVER-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "ext_authz / jwt_authn HTTP 过滤器"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchMediation.pep_pdp_consistent_satisfiable"
      discriminates :=
        ["SecarchAdapterGateway.bypassMediationMech_not_correct"]
      threatModel := ["TV-MED-EFFECT"]
      source := "SecarchAdapterGateway/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-no-bypass"
      theoremName := "SecarchAdapterGateway.gateway_no_bypass_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement :=
        "不可绕过实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上每个已执行的效果都带 pepOn = true 标记——PEP 关闭时\
         网关不产生 upstream 效果。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-gateway", "A-COVER-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "ext_authz / jwt_authn HTTP 过滤器"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchMediation.no_bypass_satisfiable"
      discriminates := ["SecarchAdapterGateway.gateway_bypass_mechanism_required"]
      threatModel := ["TV-MED-EFFECT"]
      source := "SecarchAdapterGateway/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-auth-binding"
      theoremName := "SecarchAdapterGateway.gateway_auth_binding_instantiated"
      layer := "adapter"
      category := "trust-boundary"
      statement :=
        "认证绑定实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上通道上的凭证只能绑定它被签发的通道，且通道绑定主体\
         等于凭证主体——已认证身份不能跨连接复用。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-gateway", "A-COVER-gateway",
         "A-VER-envoy-1.7.0"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "jwt_authn / mTLS 通道身份"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.auth_binding_satisfiable"
      discriminates := ["SecarchTrustBoundary.auth_binding_discriminates"]
      threatModel := ["TV-AUTH-CROSS-CHANNEL"]
      source := "SecarchAdapterGateway/Theorems.lean; RFC 8446 §2.2"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-token-context-bound"
      theoremName := "SecarchAdapterGateway.gateway_token_context_bound_instantiated"
      layer := "adapter"
      category := "trust-boundary"
      statement :=
        "令牌语境绑定实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一\
         可达（含攻击闭包）状态上通道上生效的令牌 issuer/audience 等于配置、算法\
         在 allowedAlgs 白名单内、未超 maxTokenAge，且令牌主体等于通道绑定主体——\
         语境不符的令牌不能被接受。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-gateway", "A-COVER-gateway",
         "A-CRYPTO-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "jwt_authn 令牌校验"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.token_context_bound_satisfiable"
      discriminates := ["SecarchAdapterGateway.token_context_bound_requires_config"]
      threatModel := ["TV-TOKEN-CONTEXT-MISMATCH"]
      source := "SecarchAdapterGateway/Theorems.lean; RFC 7519 §4.1.1/4.1.3"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.gateway-replay-impossible"
      theoremName := "SecarchAdapterGateway.gateway_replay_impossible_instantiated"
      layer := "adapter"
      category := "trust-boundary"
      statement :=
        "重放不可能实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任一可达\
         （含攻击闭包）状态上通道上生效令牌的 nonce 已被消费且序号低于该主体的\
         期望序号，并且任何 replay 事件都是恒等迁移——重放不产生新的 upstream 效果。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-gateway", "A-COVER-gateway",
         "A-CRYPTO-gateway"]
      tcb := ["lean-4.36.0-kernel", "envoy-binary"]
      components :=
        [ { name := "envoy", spec := "jwt_authn 令牌校验"
            upstream := "https://github.com/envoyproxy/envoy"
            version := "1.7.0", commit := "", license := "Apache-2.0" } ]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-gateway", binder := "hCfg" }
        , { premiseId := "A-COVER-gateway", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.replay_impossible_satisfiable"
      discriminates := ["SecarchTrustBoundary.replay_impossible_discriminates"]
      threatModel := ["TV-REPLAY-EFFECT"]
      source := "SecarchAdapterGateway/Theorems.lean; RFC 7519 §4.1.7"
      reviewedAt := "2026-12-04" } ]

/-- 按层过滤（供工具/文档生成）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

end SecarchAdapterGateway