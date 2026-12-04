import SecarchAdapterIdentity.Model

/-!
# SecarchAdapterIdentity.Snapshot — 三份参考配置样例

本文件给出三份**具体配置样例**，全部只引用公开规范中的配置键与 claim 名称，
不绑定任何厂商实现：

* `oidcRsaBaseline`：RS256（RSASSA-PKCS1-v1_5 + SHA-256）基线配置——issuer/audience
  绑定、算法白名单只含 RS256、令牌有效期上限 300 秒；
* `oidcEs256Baseline`：ES256（ECDSA P-256 + SHA-256）基线配置——除算法族外策略与
  `oidcRsaBaseline` 完全相同。两份配置同时通过 `ConfigMatches` 证明"算法是
  `ConfigItem` 可替换项，而非硬编码进机制"，即算法敏捷性（algorithm agility）；
* `laxNoAudience`：反例配置——不校验 audience（关闭 `aud` 绑定）且 `selectedAlg`
  不在算法白名单中。它**故意**不满足 `ConfigMatches`，用于证明配置匹配的必要性
  （见 `Companions.lean`）。

真实部署中这些字段的来源（公开规范）：

* `issuer` ↔ JWT `iss` Claim（RFC 7519 §4.1.1）与 OIDC Discovery 的 `issuer`
  （OpenID Connect Core 1.0 §3 / OpenID Connect Discovery 1.0 §3）；
* `audience` ↔ JWT `aud` Claim（RFC 7519 §4.1.3）与 OIDC ID Token 的 `aud`
  （OpenID Connect Core 1.0 §2、§3.1.3.7）；
* `selectedAlg` / `allowedAlgs` ↔ JWT Header `alg`（RFC 7519 §4.1.1、§5.1；
  `"alg":"RS256"` / `"alg":"ES256"`）与 OIDC Discovery 的
  `id_token_signing_alg_values_supported`（OpenID Connect Discovery 1.0 §3）；
  `none` 必须在白名单之外（RFC 7519 §5.2 的 `none` 是未受保护 JWT 的标记）；
* `maxTokenAge` ↔ 令牌有效期 `exp - iat`（RFC 7519 §4.1.4 `exp`、§4.1.6 `iat`）；
  OIDC Core 1.0 §2 只要求短生命周期，未规定具体秒数，300 秒是本包的部署策略值，
  **不是**规范门槛值；
* 签名算法套件与传输通道 ↔ TLS 1.3（RFC 8446）；RSA/ECDSA 公钥分发格式 ↔ JWK
  （RFC 7517），`kty`/`alg`/`kid` 字段见 RFC 7517 §4。

版本/规范状态：JWT 是 RFC 7519（2015-05）、JWS 是 RFC 7518（2015-05）、JWK 是
RFC 7517（2015-05）、OIDC Core 是 1.0（2014-11 Final）、TLS 1.3 是 RFC 8446
（2018-08），均为已发布标准（verified）。OIDC Discovery 1.0 的勘误状态按官方
规范页为准；本文件对其只作说明性引用，不作为 `requires` 门槛值。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-- OIDC RSA 基线：RS256 + issuer/audience 绑定 + 300 秒有效期上限。

对应真实配置键：`issuer`（Discovery `issuer`）、`audience`（ID Token `aud`）、
`selectedAlg`（JWT `alg: RS256`）、`maxTokenAge`（`exp - iat ≤ 300`）。 -/
def oidcRsaBaseline : Config where
  issuer := "issuer.example"
  audience := "api.example"
  allowedAlgs := ["RS256"]
  selectedAlg := "RS256"
  maxTokenAge := 300

/-- OIDC ES256 基线：除算法族外与 `oidcRsaBaseline` 完全相同的策略。

对应真实配置键：`alg: ES256`（ECDSA P-256 + SHA-256，RFC 7518 §3.4）；
`id_token_signing_alg_values_supported` 只含 ES256。 -/
def oidcEs256Baseline : Config where
  issuer := "issuer.example"
  audience := "api.example"
  allowedAlgs := ["ES256"]
  selectedAlg := "ES256"
  maxTokenAge := 300

/-- 反例配置：关闭 audience 绑定（`aud` 不校验，值为空串表示"任意"），
且 `selectedAlg` 不在算法白名单中（白名单为空）。

它故意不满足 `ConfigMatches`：`selectedAlg = "RS256"` 不在 `allowedAlgs = []` 中；
并且由于未校验 `aud`，令牌校验会接受 audience 不匹配的令牌。真实部署中这对应
"只校验签名与过期时间、不校验 `aud`"的常见误配置。 -/
def laxNoAudience : Config where
  issuer := "issuer.example"
  audience := ""
  allowedAlgs := []
  selectedAlg := "RS256"
  maxTokenAge := 3600

/-! ## 配置键 → claim 映射（文档用，不参与证明）

* `issuer` → JWT `iss`（RFC 7519 §4.1.1）；
* `audience` → JWT `aud`（RFC 7519 §4.1.3）；
* `selectedAlg` / `allowedAlgs` → JWT Header `alg`（RFC 7519 §5.1；RFC 7518 §3）；
* `maxTokenAge` → `exp - iat`（RFC 7519 §4.1.4 / §4.1.6）；
* 令牌唯一标识 `nonce` → JWT `jti`（RFC 7519 §4.1.7，重放防护）；
* 主体 `subject` → JWT `sub`（RFC 7519 §4.1.2）；
* 通道绑定 ↔ TLS 1.3 连接（RFC 8446）与 mTLS/SPIFFE SVID（SPIFFE 规范）。
-/

end SecarchAdapterIdentity