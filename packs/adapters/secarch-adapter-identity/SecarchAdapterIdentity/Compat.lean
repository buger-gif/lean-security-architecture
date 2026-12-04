import SecarchAdapterIdentity.Standard
import SecarchCore.Compat

/-!
# SecarchAdapterIdentity.Compat — 版本门槛与三态裁决

本文件把「OIDC / JWT 身份认证方案」依赖的外部组件能力登记为
`SecarchCore.Capability`（SPEC §8）：每条能力带最低规范版本、**真实可执行的检查命令**、
降级 / 阻断策略与公开来源说明。

来源与状态（不编造 URL）：

* 6 条行全部取自 `references/open-source-version-matrix.md` §2.5 / §2.6 的
  **verified** 行（核实日期 2026-12-04）：`oidc.discovery`、`jwt.rfc7519`、
  `oauth.pkce`、`spiffe.standard`、`tls13.rfc8446`、`tls13.aead`；
* 标准类能力的 `minVersion` 是**规范版本字符串**（OIDC 1.0 / RFC 编号 + 年份），
  因为公开标准本身没有数字版本号；
* `check` 是本机可直接跑的命令；`fallback` 是门槛不满足时公开文档支持的降级路径；
* 这些行只用于运行环境门槛裁决，**不被** `modelChecked` 条目引用为证明前提
  （模型证明只用 `Assumptions.lean` 的 A-VER-* 前提登记规范版本语义）。

三态裁决：`overall` 把各能力的探测结果映射成 `applicable` / `degraded` / `noGo`，
并保证「任一 noGo ⇒ 整体 noGo」。
-/

namespace SecarchAdapterIdentity

/-! ## 能力门槛清单 -/

/-- OIDC Discovery 与 JWKS 端点：`issuer` 必须与配置一致，`jwks_uri` 必须可取。
Discovery 文档格式见 OpenID Connect Discovery 1.0 §3；JWKS 格式见 RFC 7517 §5。 -/
def oidcDiscovery : SecarchCore.Capability where
  id := "oidc.discovery"
  component := "idp-discovery"
  minVersion := "OIDC Core 1.0（2014-11 Final）+ OpenID Connect Discovery 1.0"
  check :=
    "curl -sf https://<idp>/.well-known/openid-configuration | jq -e '.issuer, .jwks_uri'; \
     curl -sf \"$(curl -s https://<idp>/.well-known/openid-configuration | jq -r .jwks_uri)\" \
     | jq '.keys | length'（JWKS 必须非空且可用 `kid` 定位签名密钥，RFC 7517 §4.5）"
  fallback := "静态配置 issuer/JWKS 并登记密钥轮换风险；核心联邦场景 blocked"
  note :=
    "来源 https://openid.net/specs/openid-connect-core-1_0.html（Discovery 文档为 \
     OIDC Discovery 1.0；JWKS 端点格式见 https://www.rfc-editor.org/rfc/rfc7517）；\
     版本矩阵 §2.5 verified，2026-12-04 整理"

/-- JWT 解析与 claim 校验：`alg` 必须在白名单、`exp`/`iat` 给出有效期、`aud` 匹配。 -/
def jwtRfc7519 : SecarchCore.Capability where
  id := "jwt.rfc7519"
  component := "jwt-validator"
  minVersion := "RFC 7519（2015-05）"
  check :=
    "hdr=$(echo \"$TOKEN\" | cut -d. -f1 | base64 -d 2>/dev/null); \
     pay=$(echo \"$TOKEN\" | cut -d. -f2 | base64 -d 2>/dev/null); \
     jq -e --arg alg \"RS256\" '.alg == $alg' <<<\"$hdr\"; \
     jq -e 'has(\"exp\") and has(\"iat\") and ((.exp - .iat) <= 300)' <<<\"$pay\"; \
     jq -e --arg aud \"api.example\" '(.aud == $aud or (.aud | type) == \"array\" and (.aud | index($aud)))' <<<\"$pay\""
  fallback := "不透明令牌 + 令牌内省（RFC 7662）端点并登记性能/可用性差异"
  note :=
    "来源 https://www.rfc-editor.org/rfc/rfc7519；签名算法语义见 RFC 7518；\
     版本矩阵 §2.5 verified，2026-12-04 整理"

/-- OAuth 2.0 PKCE（公共客户端授权码流）：`code_challenge_method=S256` + `code_verifier`。 -/
def oauthPkce : SecarchCore.Capability where
  id := "oauth.pkce"
  component := "oidc-client"
  minVersion := "RFC 7636（2015-09）"
  check :=
    "grep -R 'code_challenge_method=S256' <客户端配置目录>; \
     curl -s \"<authorize_endpoint>?response_type=code&client_id=<id>&redirect_uri=<uri>\
     &code_challenge=$(openssl rand -base64 32 | tr -d '=+/' | cut -c1-43)&code_challenge_method=S256\" \
     -o /dev/null -w '%{http_code}'（预期 302 授权页；不支持 PKCE 的端点报 invalid_request）; \
     令牌请求体必须含 code_verifier"
  fallback := "禁用公共客户端授权码流（仅允许机密客户端）或改写为设备码流"
  note :=
    "来源 https://www.rfc-editor.org/rfc/rfc7636；OIDC Core 1.0 §3.1 授权码流；\
     版本矩阵 §2.5 verified，2026-12-04 整理"

/-- SPIFFE 工作负载身份：SVID 经 Workload API 获取（mTLS / JWT-SVID）。 -/
def spiffeStandard : SecarchCore.Capability where
  id := "spiffe.standard"
  component := "spiffe"
  minVersion := "SPIFFE 规范 Stable（官方规范未给数字版本号）"
  check :=
    "spire-agent api fetch x509 -socketPath /run/spire/sockets/agent.sock，\
     并校验 SVID 的 SPIFFE ID 在预期的 trust domain 内（spiffe://<td>/...）"
  fallback := "回退 mTLS 静态证书并降等级；登记证书轮换与身份生命周期差异"
  note :=
    "来源 https://spiffe.io/docs/latest/spiffe-specs/；版本矩阵 §2.5 verified，\
     2026-12-04 整理"

/-- TLS 1.3：传输层必须协商 TLS 1.3。 -/
def tls13Rfc8446 : SecarchCore.Capability where
  id := "tls13.rfc8446"
  component := "tls"
  minVersion := "RFC 8446（2018-08）"
  check :=
    "openssl s_client -connect <host>:443 -servername <host> -tls1_3 </dev/null 2>&1 \
     | grep -E 'Protocol|Cipher'；openssl version（OpenSSL ≥ 1.1.1 才支持 TLS 1.3）"
  fallback := "仅 TLS 1.2 + 强套件降级并登记；核心链路不可用则 blocked"
  note :=
    "来源 https://www.rfc-editor.org/rfc/rfc8446；版本矩阵 §2.6 verified，\
     2026-12-04 整理"

/-- TLS 1.3 强制 AEAD 套件：不得协商非 AEAD 套件（RFC 8446 §9.1 强制）。 -/
def tls13Aead : SecarchCore.Capability where
  id := "tls13.aead"
  component := "tls"
  minVersion := "RFC 8446 §9.1（TLS 1.3 强制 AEAD 套件）+ RFC 5116（AEAD 接口）"
  check :=
    "openssl s_client -connect <host>:443 -tls1_3 </dev/null 2>&1 | grep -E '^ *Cipher *:' \
     | grep -Ev 'AES-128-GCM|AES-256-GCM|CHACHA20-POLY1305'（无输出 = 通过；\
     负例：强制 TLS 1.2 弱套件应被拒绝）"
  fallback := "不可上线（无安全降级路径）"
  blocked := true
  note :=
    "来源 https://www.rfc-editor.org/rfc/rfc8446#section-9.1 与 \
     https://www.rfc-editor.org/rfc/rfc5116；版本矩阵 §2.6 verified，2026-12-04 整理"

/-- 适配器依赖的外部能力清单（全部 verified 行，见文件头）。 -/
def capabilities : List SecarchCore.Capability :=
  [ oidcDiscovery, jwtRfc7519, oauthPkce, spiffeStandard, tls13Rfc8446, tls13Aead ]

/-- 三态裁决入口：`ok` 是能力探测结果（`id → 是否通过`）。 -/
def identityGate (ok : String → Bool) : SecarchCore.Verdict :=
  SecarchCore.overall capabilities ok

/-! ## 三态裁决示例定理 -/

/-- 全部能力探测通过 ⇒ 整体 `applicable`。 -/
theorem identity_applicable :
    identityGate (fun _ => true) = SecarchCore.Verdict.applicable := rfl

/-- Discovery 探测失败（可静态配置降级）⇒ 整体 `degraded`。 -/
theorem identity_degraded :
    identityGate (fun id => id ≠ "oidc.discovery") = SecarchCore.Verdict.degraded := by
  decide

/-- TLS 1.3 AEAD 门槛失败（`blocked = true`，无降级路径）⇒ 整体 `noGo`。 -/
theorem identity_noGo :
    identityGate (fun id => id ≠ "tls13.aead") = SecarchCore.Verdict.noGo := by
  decide

/-- 任一能力 `blocked` 且探测失败 ⇒ 整体 `noGo`（核心 `noGo_of_mem` 的适配器用法）。 -/
theorem identity_noGo_of_blocked
    (c : SecarchCore.Capability) (ok : String → Bool)
    (hmem : c ∈ capabilities) (hblocked : c.blocked = true) (hok : ok c.id = false) :
    SecarchCore.overall capabilities ok = SecarchCore.Verdict.noGo := by
  have hv : c.verdict (ok c.id) = SecarchCore.Verdict.noGo := by
    simp [SecarchCore.Capability.verdict, hblocked, hok]
  exact SecarchCore.noGo_of_mem hmem hv

end SecarchAdapterIdentity