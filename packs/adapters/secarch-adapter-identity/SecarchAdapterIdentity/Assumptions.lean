import SecarchTrustBoundary
import SecarchCore.Standard
import SecarchAdapterIdentity.Standard

/-!
# SecarchAdapterIdentity.Assumptions — 前提账本

本文件登记本包**未在 Lean 中证明**、但结论成立所依赖的前提（`packs/SPEC.md` §6/§9，
`AGENTS.md` R3）。每条前提含 owner（谁负责在现实中维持它）、evidence（证据等级与
核对方式）、validUntil（复评日期）、ifFalse（被破坏时失效的条目 id）。

核对清单（与 README「前提账本摘要」一致）：

* `A-MECH-trust-boundary`：适配器**登记**的机制契约 `MechanismCorrect`——身份校验
  器的部署实现（OIDC/JWT 校验路径）与被实例化的 `identityMech` 模型语义一致。
  这是登记前提（E2 工程证据），不是形式证明；
* `A-CFG-identity`：生产配置与 `Snapshot.lean` 的基线逐字段一致（RS256 或 ES256
  基线），键 `iss`/`aud`/`alg`/`exp` 的取值由配置导出脚本核对；
* `A-CRYPTO-identity`：签名/HMAC/摘要原语（RSASSA-PKCS1-v1_5-SHA256、
  ECDSA-P256-SHA256、HMAC-SHA256/SHA-256）按不可攻破的基础假设处理，本包**不**形式化
  密码学（无 `A-CRYPTO-primitives` 的证明，只有假设登记）；
* `A-VER-oidc` / `A-VER-tls`：公开规范版本（OIDC Core 1.0 / RFC 7519 / RFC 8446）
  与运行环境门槛；标准本身没有数字版本号，故用规范版本字符串；
* `A-TCB-idp`：IdP 与密钥分发/撤销属于信任的基（TCB），其实现漏洞、密钥轮换时序
  与撤销传播延迟不在本模型内；
* `A-COVER-identity`：场景给出的威胁模型 `tm` 覆盖模型内可表达的身份攻击向量
  （跨通道冒用、令牌语境错配、重放、未授权代表），即实例化定理的 `hCover` 前提。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-- 前提账本：本适配器包的全部非形式化假设。 -/
def premises : List Premise :=
  [ { id := "A-MECH-trust-boundary"
      kind := .mechanism
      statement :=
        "身份校验器（OIDC Relying Party / JWT 资源服务器）真实执行与 identityMech 模型一致的\
         转移契约：认证事件把通道绑定到凭据主体；带令牌的调用在写入通道生效槽前校验\
         iss/aud/alg/有效期、令牌主体与通道主体一致、jti 未消费、序列号匹配；重放事件不\
         改变状态；委派/授权事件要求通道已绑定且（自代表或已授权）。MechanismCorrect 是\
         适配器登记到信任边界线的模型断言，其与运行时代码的等价性由工程证据支撑。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：OIDC/JWT 校验库装配审查 + 单元测试 + 运行时观测；\
         等价性未形式化，见 README「已知限制」。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ] },
    { id := "A-CFG-identity"
      kind := .config
      statement :=
        "生产身份校验配置与 Snapshot.lean 的基线逐字段一致：issuer（`iss`）= 目标 IdP、\
         audience（`aud`）= 目标资源服务器、selectedAlg（JWT `alg`）∈ allowedAlgs\
         （OIDC Discovery `id_token_signing_alg_values_supported`）、maxTokenAge\
         （`exp - iat` 上限）按部署策略取值（基线 300 秒）；且未采用关闭 `aud` 校验或\
         白名单为空的误配置（laxNoAudience 是反例，不是部署基线）。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：配置导出脚本生成配置快照并与 Snapshot.lean 比对；\
         见 README「两份算法配置说明」与「前提账本摘要」。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.identity-rs256-config-matches"
        , "adapter.identity-es256-config-matches"
        , "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ] },
    { id := "A-CRYPTO-identity"
      kind := .primitiveAssumption
      statement :=
        "签名、HMAC 与摘要原语按不可攻破的基础假设处理：RSASSA-PKCS1-v1_5 配 SHA-256\
         （RFC 8017 / FIPS 186-4）、ECDSA P-256 配 SHA-256（RFC 6979 / FIPS 186-4）、\
         HMAC-SHA256（RFC 2104 / FIPS 198-1）、SHA-256（FIPS 180-4）在模型的有效期内\
         不可被伪造/碰撞。本包不形式化密码学，也不证明原语实现正确性。"
      owner := "crypto-team"
      evidence :=
        "E1 基础假设：公开标准算法 + 团队密码学审阅记录；不提供形式证明，\
         只登记为 primitiveAssumption（SPEC `A-CRYPTO-primitives` 模式）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ] },
    { id := "A-VER-oidc"
      kind := .version
      statement :=
        "身份标准版本：OpenID Connect Core 1.0（2014-11 Final，errata 按官方规范页）、\
         RFC 7519 JWT（2015-05）、RFC 7517 JWK（2015-05）、RFC 7518 JWA（2015-05）、\
         RFC 7636 PKCE（2015-09）。这些标准本身没有数字版本号，故 minVersion 使用\
         规范版本字符串；运行环境必须实现上述版本语义，门槛与检查命令见 Compat.lean\
         的 oidc.discovery / jwt.rfc7519 / oauth.pkce 行，来源状态见 README\
         「版本适用性表」（verified，2026-12-04 按公开规范页整理）。"
      owner := "platform-security"
      evidence :=
        "E2 公开规范版本：版本矩阵 `references/open-source-version-matrix.md` §2.5\
         对应行为 verified；未在本环境逐个联网复核。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.identity-rs256-config-matches"
        , "adapter.identity-es256-config-matches"
        , "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ]
      component :=
        some { name := "openid-connect-core"
               spec := "OpenID Connect Core 1.0 / RFC 7519 / RFC 7517 / RFC 7518 / RFC 7636"
               upstream := "https://openid.net/specs/openid-connect-core-1_0.html"
               version := "1.0 (2014-11 Final)"
               commit := ""
               license := "public-spec" } },
    { id := "A-VER-tls"
      kind := .version
      statement :=
        "传输层版本：TLS 1.3（RFC 8446，2018-08）及其强制 AEAD 套件（RFC 8446 §9.1；\
         套件定义见 RFC 5116 / TLS 1.3 cipher suites）。运行环境必须支持 TLS 1.3；\
         若只能回退到 TLS 1.2 强套件，降级并登记（见 Compat.lean 的 tls13.rfc8446 行），\
         非 AEAD 套件不得上线（tls13.aead 行 blocked = true）。"
      owner := "platform-security"
      evidence :=
        "E2 公开规范版本：版本矩阵 §2.6 对应行为 verified；\
         检查命令 `openssl s_client -connect <host>:443 -tls1_3`。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ]
      component :=
        some { name := "openssl"
               spec := "TLS 1.3（RFC 8446）"
               upstream := "https://www.rfc-editor.org/rfc/rfc8446"
               version := "RFC 8446 (2018-08)"
               commit := ""
               license := "public-spec" } },
    { id := "A-TCB-idp"
      kind := .tcb
      statement :=
        "身份提供方（IdP）、其密钥分发（JWKS 发布、`kid` 轮换）与令牌撤销属于信任的基：\
         假设 IdP 正确签发令牌、JWKS 端点完整性受 TLS 1.3 保护、撤销状态最终一致。\
         IdP 实现漏洞、密钥轮换时序、撤销传播延迟与会话管理不在本模型内（见 README\
         「模型外内容」与「已知限制」）。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：IdP 选型与配置审查（OIDC Discovery / JWKS 检查）+ 密钥轮换\
         运维流程；撤销传播延迟无形式保证。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ] },
    { id := "A-COVER-identity"
      kind := .hypothesis
      statement :=
        "威胁模型覆盖：场景给出的威胁向量表 tm 覆盖模型内可表达的身份攻击向量——\
         跨通道凭据冒用、令牌语境错配（iss/aud/alg/有效期/主体不符）、令牌重放、\
         无授权代表（confused deputy）。tm 不含 IdP 实现漏洞、密钥泄露、撤销延迟、\
         会话固定与密码学原语攻击（见 README「模型外内容」）。"
      owner := "security-architecture"
      evidence :=
        "E2 威胁建模评审：威胁向量清单与 SecarchTrustBoundary.Threats 的四类向量对齐；\
         场景包须提供自己的 tm 并证明 ThreatModelCovers。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.identity-auth-binding-rs256"
        , "adapter.identity-token-context-rs256"
        , "adapter.identity-replay-impossible-rs256"
        , "adapter.identity-confused-deputy-rs256"
        , "adapter.identity-auth-binding-es256"
        , "adapter.identity-token-context-es256" ] } ]

/-- 实例化定理的三前提 → 条目前提映射（hMech / hCfg / hCover）。 -/
def triplePremises : List PremiseRef :=
  [ { premiseId := "A-MECH-trust-boundary", binder := "hMech" }
  , { premiseId := "A-CFG-identity", binder := "hCfg" }
  , { premiseId := "A-COVER-identity", binder := "hCover" } ]

/-- 配置匹配条目的前提映射（配置匹配不需 threat model 覆盖前提）。 -/
def configPremises : List PremiseRef :=
  [ { premiseId := "A-CFG-identity", binder := "hCfg" }
  , { premiseId := "A-VER-oidc", binder := "hVer" } ]

end SecarchAdapterIdentity