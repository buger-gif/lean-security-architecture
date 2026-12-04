/-
# SecarchTrustBoundary.Pack — 包清单、假设账本与条目元数据

本文件是信任边界理论包的「公开接口」：`pack` 给出包级元数据与排除项，
`premises` 是假设账本（未证内容全部登记），`entries` 是本包四条机器检查条目的
元数据。条目对应的定理在 `Theorems/TrustBoundary.lean`，满足性/区分反例在
`Companions.lean`，公理审计在 `Audit.lean`。

条目规则（`packs/SPEC.md` §9）：

- `id` 形如 `<line>.<kebab>`，`line` 与 `Entry.layer` 一致；
- `theoremName` 是真实存在的 Lean 常量（`#check` 通过），签名满足 SPEC §5.2 的
  `hMech` / `hCfg` / `hCover` 三前提形状；
- `status := .modelChecked`、`confidence := .verified`、`evidenceSubject := some .model`；
- `premises` 至少映射 `hMech`（机制正确性，未证，适配器登记）；
- `satisfiableBy` / `discriminates` 指向 `Companions.lean` 中的伴随定理。
-/

import SecarchCore

import SecarchTrustBoundary.Standard
import SecarchTrustBoundary.Interface
import SecarchTrustBoundary.Model
import SecarchTrustBoundary.Theorems.TrustBoundary
import SecarchTrustBoundary.Threats
import SecarchTrustBoundary.Companions

namespace SecarchTrustBoundary

/-! ## 一、包清单 -/

/-- 信任边界理论包的包级元数据。

`excludes` 明确本包**不**主张的内容：实现层漏洞、密码学原语的强度、机制正确性
与威胁模型覆盖性这四项都只有模型级/假设级证据，不能当作已证安全上线。 -/
def pack : PackMeta :=
  { id := "secarch-trust-boundary"
    title := "Secarch Trust Boundary: channel binding, token context, replay and confused deputy"
    version := "0.1.0"
    categories := ["trust-boundary", "identity-auth", "cryptography"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（认证逻辑缺陷、令牌解析/序列化缺陷、配置注入、时序侧信道）不在模型内",
        "密码学原语（签名/摘要/HMAC/密钥派生）按基础假设不可攻破：不形式化密码学，不声称任何具体算法安全",
        "MechanismCorrect（机制行为落在抽象契约内）是未证的迁移前提，由适配器登记；本包只在参考机制 refMech 上证明其可满足",
        "ThreatModelCovers（威胁模型覆盖真实攻击）是未证的覆盖前提，由场景包登记",
        "令牌签发方（IdP）与校验方之间的信任建立、密钥分发与撤销、传输层握手与会话恢复均不在模型内",
        "模型不约束主体命名空间（Principal 为不透明 String），同名主体的现实唯一性由部署保证" ] }

/-! ## 二、假设账本 -/

/-- 本包全部未证假设。`MechanismCorrect` 与威胁模型覆盖性是迁移前提；
`ConfigMatches` 在参考机制上可证但部署配置仍需登记；密码学原语只作基础假设。 -/
def premises : List Premise :=
  [ { id := "A-MECH-trust-boundary"
      kind := .mechanism
      statement :=
        "适配器把真实认证/令牌校验机制实例化为 Mechanism 时满足 MechanismCorrect：认证事件只建立通道绑定，携带令牌的 call 只接受通过语境校验且 nonce/序号未消费的令牌，重放是恒等迁移，代表调用需要显式授权且只追加日志。"
      owner := "lean-security-architecture"
      evidence :=
        "未证；适配器侧 transfer premise（本包在参考机制 SecarchTrustBoundary.refMech 上证明 MechanismCorrect 可满足：refMechCorrect）"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "trust-boundary.auth-binding"
        , "trust-boundary.token-context-bound"
        , "trust-boundary.replay-impossible"
        , "trust-boundary.confused-deputy-impossible" ] }
  , { id := "A-CFG-trust-boundary"
      kind := .config
      statement :=
        "部署配置快照满足 ConfigMatches：selectedAlg 在 allowedAlgs 白名单内、issuer ≠ audience、maxTokenAge > 0，且机制的 checkToken 恰好实现 issuer/audience/算法/有效期四项语境检查。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证；参考配置 SecarchTrustBoundary.refCfgMatches（另 refCfgRsaMatches 演示算法可更换）"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "trust-boundary.auth-binding"
        , "trust-boundary.token-context-bound"
        , "trust-boundary.replay-impossible"
        , "trust-boundary.confused-deputy-impossible" ] }
  , { id := "A-CRYPTO-primitives"
      kind := .primitiveAssumption
      statement :=
        "密码学原语按基础假设不可攻破：令牌的签名/消息认证在假设强度下不能被伪造，摘要不能碰撞。本包不形式化密码学、不声称任何具体算法安全；算法身份与可接受集合由 allowedAlgs / selectedAlg 配置项承载，换算法不需要改安全定理。"
      owner := "lean-security-architecture"
      evidence := "基础假设，不证（primitiveAssumption；证据等级 E0，见 README「密码学假设与算法敏捷性」）"
      validUntil := ""
      ifFalse :=
        [ "trust-boundary.token-context-bound"
        , "trust-boundary.replay-impossible" ] }
  , { id := "A-COVER-threat-model"
      kind := .hypothesis
      statement :=
        "部署场景的实际攻击者行为被 threatVectors 覆盖：跨通道复用凭证、令牌语境不符、重放产生新效果、未授权代表调用这四类攻击都是机制迁移系统的一步（ThreatModelCovers）。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证；SecarchTrustBoundary.threatModelCovers（攻击迁移逐条附带机制 step 合取）"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "trust-boundary.auth-binding"
        , "trust-boundary.token-context-bound"
        , "trust-boundary.replay-impossible"
        , "trust-boundary.confused-deputy-impossible" ] } ]

/-! ## 三、条目清单 -/

/-- 本包四条机器检查条目对应的前提映射（hMech / hCfg / hCover）。 -/
def triplePremises : List PremiseRef :=
  [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
  , { premiseId := "A-CFG-trust-boundary", binder := "hCfg" }
  , { premiseId := "A-COVER-threat-model", binder := "hCover" } ]

/-- 本包条目清单。定理签名均为 SPEC §5.2 形状：
`(M) (cfg) (tm) (hMech) (hCfg) (hCover) : Invariant (攻击闭包 tm) M.init (Inv M cfg)`。 -/
def entries : List Entry :=
  [ { id := "trust-boundary.auth-binding"
      theoremName := "SecarchTrustBoundary.auth_binding"
      layer := "trust-boundary"
      category := "identity-auth"
      statement :=
        "若机制满足认证/令牌/重放/委托契约且配置匹配，则任一可达（含威胁闭包）状态上：通道上的凭证只能绑定它被签发的通道，且通道绑定主体等于凭证主体——已认证身份不能跨通道复用。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-trust-boundary", "A-CFG-trust-boundary", "A-COVER-threat-model"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-trust-boundary", binder := "hCfg" }
        , { premiseId := "A-COVER-threat-model", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.auth_binding_satisfiable"
      discriminates := ["SecarchTrustBoundary.auth_binding_discriminates"]
      threatModel := ["TV-AUTH-CROSS-CHANNEL"]
      source := "RFC 8446 §2.2 channel binding; RFC 9266 tls-exporter"
      reviewedAt := "2026-12-04" }
  , { id := "trust-boundary.token-context-bound"
      theoremName := "SecarchTrustBoundary.token_context_bound"
      layer := "trust-boundary"
      category := "identity-auth"
      statement :=
        "若机制与配置满足契约，则任一可达（含威胁闭包）状态上：通道上生效的令牌 issuer/audience 等于配置、算法在 allowedAlgs 白名单内、未超 maxTokenAge，且令牌主体等于该通道当前绑定的主体——令牌语境不符不能被接受。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-trust-boundary", "A-CFG-trust-boundary", "A-COVER-threat-model"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-trust-boundary", binder := "hCfg" }
        , { premiseId := "A-COVER-threat-model", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.token_context_bound_satisfiable"
      discriminates := ["SecarchTrustBoundary.token_context_bound_discriminates"]
      threatModel := ["TV-TOKEN-CONTEXT-MISMATCH"]
      source := "RFC 7519 §4.1.1/4.1.3 JWT iss/aud; RFC 9068 §2.2 access token claims"
      reviewedAt := "2026-12-04" }
  , { id := "trust-boundary.replay-impossible"
      theoremName := "SecarchTrustBoundary.replay_impossible"
      layer := "trust-boundary"
      category := "identity-auth"
      statement :=
        "若机制与配置满足契约，则任一可达（含威胁闭包）状态上：通道上生效令牌的 nonce 已被消费且序号低于该主体的期望序号，并且任何 replay 事件都是恒等迁移——重放不产生新效果。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-trust-boundary", "A-CFG-trust-boundary", "A-COVER-threat-model"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-trust-boundary", binder := "hCfg" }
        , { premiseId := "A-COVER-threat-model", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.replay_impossible_satisfiable"
      discriminates := ["SecarchTrustBoundary.replay_impossible_discriminates"]
      threatModel := ["TV-REPLAY-EFFECT"]
      source := "RFC 7519 §4.1.7 jti; RFC 8705 §3.2 certificate-bound tokens; RFC 9449 §8 nonce"
      reviewedAt := "2026-12-04" }
  , { id := "trust-boundary.confused-deputy-impossible"
      theoremName := "SecarchTrustBoundary.confused_deputy_impossible"
      layer := "trust-boundary"
      category := "access-control"
      statement :=
        "若机制满足契约（代表调用需要显式授权且只追加日志），则任一可达（含威胁闭包）状态上：所有代表他人行事的记录要么代表的是自己，要么状态中存在针对该 (actor, target, action) 的显式授权——不能借用调用方权限代表他人行事。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-trust-boundary", "A-CFG-trust-boundary", "A-COVER-threat-model"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-trust-boundary", binder := "hCfg" }
        , { premiseId := "A-COVER-threat-model", binder := "hCover" } ]
      satisfiableBy := some "SecarchTrustBoundary.confused_deputy_impossible_satisfiable"
      discriminates := ["SecarchTrustBoundary.confused_deputy_impossible_discriminates"]
      threatModel := ["TV-DEPUTY-UNAUTHORIZED"]
      source := "Hardy 1988 The Confused Deputy (SIGOPS Oper. Syst. Rev.); RFC 6749 §10.3"
      reviewedAt := "2026-12-04" } ]

/-- 按层过滤（供工具/文档生成）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

end SecarchTrustBoundary