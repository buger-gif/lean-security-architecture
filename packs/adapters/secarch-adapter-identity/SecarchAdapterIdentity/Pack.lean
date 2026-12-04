import SecarchAdapterIdentity.Standard

/-!
# SecarchAdapterIdentity.Pack — 包元数据与条目清单

本文件给出适配器包的 `PackMeta` 与 `Entry` 字面量（SPEC §6/§9）。条目分两类：

* 2 条 `config-matches`：`layer = "adapter"`、`category = "identity-auth"`，分别声明
  RS256 与 ES256 两份基线配置与 `identityMech` 的匹配证明（`ConfigMatches`）——
  两条独立等式证明说明签名算法是可换配置项而非硬编码；
* 6 条实例化条目：`layer = "adapter"`，每条引用 `Theorems.lean` 中一条
  `identity_<定理>_instantiated_<alg>`，`premises` 把 `hMech` / `hCfg` / `hCover`
  映射到 `Assumptions.premises` 的前提 id。

所有条目的 `status = .modelChecked`、`confidence = .verified`、
`evidenceSubject = some .model`：定理已在 `lake build` 中机器检查，但证明的是模型，
不是实现。实现漏洞、模型-实现差距、IdP/密钥管理/撤销与会话管理不在本包范围内
（见 `excludes` 与 README「已知限制」）。
-/

namespace SecarchAdapterIdentity

/-- 适配器包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-identity"
    title := "Secarch Adapter — OIDC / JWT Identity"
    version := "0.1.0"
    categories := ["trust-boundary", "identity-auth", "cryptography"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现漏洞不在模型内：OIDC/JWT 校验器实现缺陷、解析器/序列化漏洞、依赖供应链、并发竞态/TOCTOU 均不建模"
      , "密码学原语仅作为不可攻破的基础假设（A-CRYPTO-identity），不形式化签名/HMAC/摘要原语的安全性，也不证明原语实现正确性"
      , "MechanismCorrect 是适配器登记的转移前提；运行时代码与 identityMech 模型的等价性未形式化，模型-实现差距不在本包证明范围"
      , "IdP 实现、密钥分发/轮换/撤销管理、JWKS 发布延迟不在本包范围；撤销传播延迟与会话管理不建模"
      , "威胁模型只覆盖模型内可表达的身份攻击向量；IdP 漏洞、密钥泄露、网络层攻击与传输层实现缺陷不在范围" ] }

/-- 包条目清单：2 条 config-matches + 6 条理论定理实例化（RS256 四条、ES256 两条）。 -/
def entries : List Entry :=
  [ { id := "adapter.identity-rs256-config-matches"
      theoremName := "SecarchAdapterIdentity.oidcRsaBaseline_configMatches"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "RS256 基线配置匹配：oidcRsaBaseline 的 issuer（`iss`）/ audience（`aud`）/ \
         selectedAlg（JWT `alg` = RS256，且 ∈ allowedAlgs）/ maxTokenAge（`exp - iat`）\
         四项与 identityMech.checkToken 精确等价，即满足 SecarchTrustBoundary.ConfigMatches。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-identity", "A-VER-oidc", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-VER-oidc", binder := "hVer" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_config_matches_satisfiable"
      discriminates := ["SecarchAdapterIdentity.laxNoAudience_not_config_matches"]
      source := "SecarchAdapterIdentity/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-es256-config-matches"
      theoremName := "SecarchAdapterIdentity.oidcEs256Baseline_configMatches"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "ES256 基线配置匹配：与 RS256 基线同策略、仅签名算法不同（allowedAlgs = \
         [\"ES256\"]、selectedAlg = ES256），同样满足 SecarchTrustBoundary.ConfigMatches；\
         两条独立证明说明算法是配置项而非硬编码（算法敏捷性）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-identity", "A-VER-oidc", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-VER-oidc", binder := "hVer" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_config_matches_satisfiable"
      discriminates := ["SecarchAdapterIdentity.laxNoAudience_not_config_matches"]
      source := "SecarchAdapterIdentity/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-auth-binding-rs256"
      theoremName := "SecarchAdapterIdentity.identity_auth_binding_instantiated_rs256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "主体绑定实例化（RS256 基线）：对场景威胁模型中的全部攻击向量，攻击闭包不变量 \
         保持 auth_binding——通道生效的凭据主体与通道绑定主体一致，即凭据不能跨通道冒用。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_auth_binding_satisfiable"
      discriminates := ["SecarchAdapterIdentity.identity_auth_binding_discriminates"]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-token-context-rs256"
      theoremName := "SecarchAdapterIdentity.identity_token_context_bound_instantiated_rs256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "令牌语境绑定实例化（RS256 基线）：对场景威胁模型中的全部攻击向量，攻击闭包不变量 \
         保持 token_context_bound——通道上的令牌 issuer/audience 匹配配置白名单、算法在 \
         allowedAlgs 内、有效期不超上限，且令牌主体等于该通道绑定主体。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_token_context_bound_satisfiable"
      discriminates :=
        [ "SecarchAdapterIdentity.identity_token_context_bound_discriminates"
        , "SecarchAdapterIdentity.lax_no_audience_breaks_token_context_bound" ]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-replay-impossible-rs256"
      theoremName := "SecarchAdapterIdentity.identity_replay_impossible_instantiated_rs256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "重放不可能实例化（RS256 基线）：对场景威胁模型中的全部攻击向量，攻击闭包不变量 \
         保持 replay_impossible——已消费 jti（nonce）不会再次被接受、令牌序列号与通道 \
         序列号一致、重放事件不改变状态。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_replay_impossible_satisfiable"
      discriminates := ["SecarchAdapterIdentity.identity_replay_impossible_discriminates"]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-confused-deputy-rs256"
      theoremName := "SecarchAdapterIdentity.identity_confused_deputy_impossible_instantiated_rs256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "混淆代理不可能实例化（RS256 基线）：对场景威胁模型中的全部攻击向量，攻击闭包 \
         不变量保持 confused_deputy_impossible——代表/委派动作要么是主体自代表，要么已被 \
         显式授权（授权集只增不减）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_confused_deputy_impossible_satisfiable"
      discriminates := ["SecarchAdapterIdentity.identity_confused_deputy_impossible_discriminates"]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-auth-binding-es256"
      theoremName := "SecarchAdapterIdentity.identity_auth_binding_instantiated_es256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "主体绑定实例化（ES256 基线）：同一机制语义在 ES256 配置下复制实例化——算法切换 \
         不改变 auth_binding 结论，验证「配置可变、机制约束不变」的算法敏捷性主张。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_auth_binding_satisfiable"
      discriminates := ["SecarchAdapterIdentity.identity_mechanism_necessity"]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.identity-token-context-es256"
      theoremName := "SecarchAdapterIdentity.identity_token_context_bound_instantiated_es256"
      layer := "adapter"
      category := "identity-auth"
      statement :=
        "令牌语境绑定实例化（ES256 基线）：token_context_bound 在 ES256 配置下同样成立；\
         若关闭 audience 校验或把选中算法移出白名单（laxNoAudience 反例），该不变量在 \
         2 步可达状态即被破坏，说明配置匹配是必要性条件而非装饰。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-trust-boundary", "A-CFG-identity", "A-COVER-identity", "A-CRYPTO-identity"]
      tcb := ["lean-4.36.0-kernel", "idp-key-distribution"]
      premises :=
        [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
        , { premiseId := "A-CFG-identity", binder := "hCfg" }
        , { premiseId := "A-COVER-identity", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterIdentity.identity_token_context_bound_satisfiable"
      discriminates :=
        [ "SecarchAdapterIdentity.identity_config_necessity"
        , "SecarchAdapterIdentity.lax_no_audience_breaks_token_context_bound" ]
      source := "SecarchAdapterIdentity/Theorems.lean"
      reviewedAt := "2026-12-04" } ]

end SecarchAdapterIdentity