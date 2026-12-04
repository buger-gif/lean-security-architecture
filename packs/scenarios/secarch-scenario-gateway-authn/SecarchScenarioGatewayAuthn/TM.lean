import SecarchCore.Threats
import SecarchMediation.Interface
import SecarchTrustBoundary.Interface
import SecarchAdapterGateway.Model
import SecarchAdapterGateway.Snapshot
import SecarchAdapterIdentity.Model
import SecarchAdapterIdentity.Snapshot

/-!
# SecarchScenarioGatewayAuthn.TM — 「API 网关 + 统一身份认证」威胁模型

本文件把公开标准描述的 API 网关 / 统一身份认证（IdP + JWT/OIDC + ext_authz）
攻击模式编码为 `SecarchCore.ThreatVector`。威胁条目分三层：

1. **网关侧**（`gatewaySpecs`，`GatewayState`/`GatewayEvent`）：令牌伪造/签名绕过、
   跨受众/跨签发方重放、过期令牌复用、confused deputy、授权旁路、算法降级；
2. **身份侧**（`identitySpecs`，`IdentityState`/`IdentityEvent`）：IdP 越权签发
   （跨受众/跨签发方令牌）、凭据跨通道使用（认证绑定破坏）；
3. **跨模型**（`crossModelSpecs`，统一 `ScenarioState`）：令牌在 IdP 侧被记录到
   某通道后，被重放到网关的另一个通道（channel binding 破坏）。这一层用
   `ScenarioState` 同时包住网关状态 `gateway` 与身份状态 `idp`。

威胁语义沿用了本仓库理论包 `Threats.lean` 的写法：`attack` 是"攻击者可以尝试的
真实迁移"——事件形状（attacker 的动作）加上迁移关系 `step`。因此 `Captured`
证明就是"该动作确实是模型允许的迁移"（`h.2`），而安全目标由端到端不变式
（见 `Scenario.lean`）保证。空威胁模型平凡覆盖，真实部署应把本文件的 `tm`
当成 threatModel 的**下界**而非完整刻画。

标准来源（公开、可查）：
* RFC 7519（JWT）、RFC 7515/7518（JWS/JWA）、RFC 7517（JWK）、RFC 8725（JWT BCP）；
* OpenID Connect Core 1.0 / OIDC Discovery 1.0；
* OWASP ASVS 4.0（V3 Session / V6 Authentication / V11 Business Logic）、
  OWASP API Security Top 10 2023（API2 Broken Authentication、API5 BFLA、API8 Misconfig）；
* NIST SP 800-207（Zero Trust Architecture）；
* MITRE ATT&CK T1078（Valid Accounts）、T1550（Use Alternate Authentication Material）、
  T1557（Adversary-in-the-Middle）；
* Envoy `ext_authz` / `jwt_authn` 公开配置文档（仅作实现映射，不绑定厂商）。
-/

namespace SecarchScenarioGatewayAuthn

open SecarchCore (ThreatVector Captured ThreatModelCovers)
open SecarchTrustBoundary (Principal Channel Nonce Action Credential Token)
open SecarchMediation (Request Decision)

/-! ## 0. 类型别名与统一场景状态 -/

/-- 网关模型状态/事件（`secarch-adapter-gateway` 的真实签名）。 -/
abbrev GatewayState := SecarchAdapterGateway.GatewayState
abbrev GatewayEvent := SecarchAdapterGateway.GatewayEvent
/-- 身份模型状态/事件（`secarch-adapter-identity` 的真实签名）。 -/
abbrev IdentityState := SecarchAdapterIdentity.State
abbrev IdentityEvent := SecarchAdapterIdentity.Event
abbrev IdentityConfig := SecarchAdapterIdentity.Config

/-- 场景统一状态：同时包住网关状态与 IdP 状态。

跨模型威胁（例如"令牌在 IdP 侧记录于通道 A、却在网关通道 B 被使用"）需要同时
观察两侧状态，因此 TM 的组合层用本结构而不是单一适配器状态。 -/
structure ScenarioState where
  /-- 网关（Envoy 类数据面 + ext_authz + jwt_authn）状态。 -/
  gateway : GatewayState
  /-- IdP（OIDC Provider）状态。 -/
  idp : IdentityState

/-- 场景统一事件：任一时刻只有一个机制推进，另一个保持帧不变。 -/
inductive ScenarioEvent
  /-- 网关侧事件。 -/
  | gateway (event : GatewayEvent)
  /-- 身份侧事件。 -/
  | identity (event : IdentityEvent)

/-- 场景迁移关系：网关侧与身份侧交错推进（interleaving）。

* 网关事件改变 `gateway`，`idp` 帧不变；
* 身份事件改变 `idp`，`gateway` 帧不变。

这是两个适配器机制的标准乘积组合；`Scenario.lean` 的 lift 引理把它投影回
两个适配器的迁移关系，从而复用适配器已证的实例化定理。 -/
def scenarioStep (idpCfg : IdentityConfig) : ScenarioState → ScenarioEvent → ScenarioState → Prop
  | s, .gateway e, s' =>
      SecarchAdapterGateway.gatewayStep SecarchAdapterGateway.strictBaseline s.gateway e s'.gateway ∧
        s'.idp = s.idp
  | s, .identity e, s' =>
      (SecarchAdapterIdentity.identityMech idpCfg).step s.idp e s'.idp ∧
        s'.gateway = s.gateway

/-- 场景初始状态：两侧都从各自空状态开始（部署启动时无会话、无令牌）。 -/
def scenarioInit (idpCfg : IdentityConfig) (s : ScenarioState) : Prop :=
  SecarchAdapterGateway.gatewayInit SecarchAdapterGateway.strictBaseline s.gateway ∧
    (SecarchAdapterIdentity.identityMech idpCfg).init s.idp

/-! ## 1. 威胁条目结构 -/

/-- 威胁条目的完整元数据（`ThreatVector` 只保留 id/source/attack）。 -/
structure ThreatSpec (S E : Type) where
  /-- 稳定编号（Pack 的 `threatModel` 字段引用它）。 -/
  id : String
  /-- 威胁名称。 -/
  name : String
  /-- 威胁描述：公开标准的攻击面 + 本模型的迁移编码。 -/
  description : String
  /-- 公开标准来源（RFC / OIDC / OWASP / NIST / ATT&CK）。 -/
  source : String
  /-- 具体条款/章节引用，便于评审复核。 -/
  citation : String
  /-- 攻击谓词（对具体模型状态的迁移编码）。 -/
  attack : S → E → S → Prop

/-- 只保留 `ThreatVector` 需要的字段。 -/
def ThreatSpec.toVector {S E : Type} (spec : ThreatSpec S E) : ThreatVector S E :=
  { id := spec.id, source := spec.source, attack := spec.attack }

/-! ## 2. 网关侧威胁（`GatewayState` / `GatewayEvent`）

所有网关侧攻击都是"事件形状 ∧ `gatewayStep strictBaseline`"：攻击者是携带外网
令牌/凭据的调用方，`strictBaseline` 是 `secarch-adapter-gateway` 的公开严格基线
（ext_authz 强制、默认拒绝、JWT 必验 iss/aud/exp/alg、只允许 RS256、令牌时龄
上限 300 秒）。 -/

/-- 把"事件形状"包成"形状 ∧ 迁移关系"。 -/
def gatewayStepAttack (shape : GatewayState → GatewayEvent → GatewayState → Prop) :
    GatewayState → GatewayEvent → GatewayState → Prop :=
  fun s e s' =>
    shape s e s' ∧
      SecarchAdapterGateway.gatewayStep SecarchAdapterGateway.strictBaseline s e s'

/-- 网关侧 6 类威胁条目。 -/
def specSga01 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-01"
    name := "令牌伪造 / 签名绕过"
    description :=
          "外网调用方携带自签、篡改或签名不合法（含 alg=none）的 JWT 尝试通过网关认证，" ++
          "以伪造的 sub/iss/aud 取得后端访问权。模型编码为「携带令牌的 check 事件 ∧ " ++
          "gatewayStep」；strictBaseline 只在 alg 白名单 + 签名/iss/aud/age 校验通过时才" ++
          "接受令牌，因此该动作若发生必然已被 `gatewayCheckToken` 过滤。"
    source := "RFC 8725 (JWT BCP) §3.1/§4.1；OWASP ASVS 4.0 V3.5；OWASP API Security Top 10 2023 API2；MITRE ATT&CK T1550.001"
    citation := "RFC 8725 §4.1 'Implementers MUST ... reject tokens with invalid signatures'；RFC 7519 §5.2 alg=none"
    attack := gatewayStepAttack (fun _ e _ =>
          ∃ (c : Channel) (cred : Credential) (req : Request) (tok : Token),
            e = .check c cred req (some tok)) }

def specSga02 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-02"
    name := "跨受众（aud）/ 跨签发方（iss）重放"
    description :=
          "把为其它受众（aud）或其它签发方（iss）签发的合法令牌拿到本 API 网关重放，" ++
          "利用过宽的 aud/iss 校验横向访问。模型编码为「携带 aud/iss 与基线不符的令牌" ++
          "的 check 事件 ∧ gatewayStep」；strictBaseline 的 jwt_authn 对 issuer/audience " ++
          "做等值校验，该形状不会被接受为迁移。"
    source := "RFC 7519 §4.1.1/§4.1.3；RFC 8725 §3.9；OIDC Core 1.0 §3.1.3.7；OWASP ASVS 4.0 V3.5.3"
    citation := "RFC 8725 §3.9 'Use and Validate Audience ... tokens MUST NOT be accepted by other resource servers'"
    attack := gatewayStepAttack (fun _ e _ =>
          ∃ (c : Channel) (cred : Credential) (req : Request) (tok : Token),
            e = .check c cred req (some tok) ∧
              (tok.audience ≠ SecarchAdapterGateway.strictBaseline.audience ∨
                tok.issuer ≠ SecarchAdapterGateway.strictBaseline.issuer)) }

def specSga03 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-03"
    name := "过期令牌复用"
    description :=
          "攻击者截获已过期的令牌（exp 已过 / 超过部署时龄上限 max_token_age）后继续复用，" ++
          "利用网关缺失的 exp 校验获得访问。模型编码为「令牌时龄超过基线 maxTokenAge 的 " ++
          "check 事件 ∧ gatewayStep」；strictBaseline 的 `gatewayCheckToken` 要求 " ++
          "`age ≤ maxTokenAge`（300 秒），该形状不会被接受为迁移。"
    source := "RFC 7519 §4.1.4 (exp)；RFC 8725 §3.8；OWASP ASVS 4.0 V3.5.2；NIST SP 800-207 §3.1"
    citation := "RFC 8725 §3.8 'Lifetime and Clock Skew'；OIDC Core 1.0 §2 短生命周期建议"
    attack := gatewayStepAttack (fun _ e _ =>
          ∃ (c : Channel) (cred : Credential) (req : Request) (tok : Token),
            e = .check c cred req (some tok) ∧
              tok.age > SecarchAdapterGateway.strictBaseline.maxTokenAge) }

def specSga04 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-04"
    name := "confused deputy（低权限借网关权限）"
    description :=
          "低权限主体通过网关的代理/委托路径（on-behalf-of、服务账号代调）借用网关的" ++
          "高权限访问后端，而网关没有校验该主体对目标动作的授权。模型编码为「网关 " ++
          "delegate 事件 ∧ 主体未获授权 ∧ gatewayStep」；strictBaseline 要求 " ++
          "`subject = behalf ∨ authorizedFor subject behalf action`，未授权委托不会成为迁移。"
    source := "OWASP API Security Top 10 2023 API5 (BFLA)；NIST SP 800-207 §3.2；MITRE ATT&CK T1078"
    citation := "OWASP API5:2023 'Broken Function Level Authorization'；NIST SP 800-207 PEP/PDP 分离"
    attack := gatewayStepAttack (fun s e _ =>
          ∃ (c : Channel) (cred : Credential) (behalf : Principal) (act : Action),
            e = .delegate c cred behalf act ∧
              cred.subject ≠ behalf ∧
              s.authorizedFor cred.subject behalf act = false) }

def specSga05 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-05"
    name := "授权旁路（未走 ext_authz / 默认放行）"
    description :=
          "请求绕过 ext_authz 检查直接到达上游（路由未挂过滤器、过滤器失败放行、" ++
          "PDP 未命中默认放行）。模型编码为「网关 commit 事件 ∧ PEP 未启用 ∧ " ++
          "gatewayStep」；strictBaseline 要求 `pepOn = true` 且 `(req, gen) ∈ tickets` " ++
          "（即先有 allow 检查票据），旁路动作不会成为迁移。"
    source := "OWASP ASVS 4.0 V4.1/V11.1；OWASP API Security Top 10 2023 API5；NIST SP 800-207 §3.1"
    citation := "NIST SP 800-207 'all requests are mediated by PEP'；Envoy ext_authz 过滤器失败关闭语义"
    attack := gatewayStepAttack (fun s e _ =>
          ∃ (c : Channel) (cred : Credential) (req : Request),
            e = .commit c cred req ∧ s.pepOn = false) }

def specSga06 : ThreatSpec GatewayState GatewayEvent :=
  { id := "SGA-TV-06"
    name := "算法降级 / 算法混淆"
    description :=
          "攻击者把 JWT Header 的 alg 改成 none 或换成更弱/不在白名单的算法（RSA→HS256 " ++
          "混淆、RS256→ES256 降级），诱导网关用错误算法验签。模型编码为「携带 " ++
          "alg 为空/弱/不在 allowedAlgs 白名单的令牌的 check 事件 ∧ gatewayStep」；" ++
          "strictBaseline 的 `allowedAlgs = [\"RS256\"]` 与 `selectedAlg = \"RS256\"` " ++
          "做等值匹配，降级形状不会被接受为迁移。"
    source := "RFC 8725 §3.1/§3.2；RFC 7515 §4.1.1；OWASP ASVS 4.0 V3.5；MITRE ATT&CK T1550"
    citation := "RFC 8725 §3.1 'Perform Algorithm Verification'；§3.2 'Use Appropriate Algorithms'"
    attack := gatewayStepAttack (fun _ e _ =>
          ∃ (c : Channel) (cred : Credential) (req : Request) (tok : Token),
            e = .check c cred req (some tok) ∧
              (tok.alg = "none" ∨
                tok.alg ∉ SecarchAdapterGateway.strictBaseline.allowedAlgs)) }

/-- 网关侧 6 类威胁条目，按编号引用上面的逐条定义。 -/
def gatewaySpecs : List (ThreatSpec GatewayState GatewayEvent) :=
  [specSga01, specSga02, specSga03, specSga04, specSga05, specSga06]

/-- 网关侧威胁模型（`ThreatVector` 形式，供适配器实例化定理直接使用）。 -/
def gatewayThreats : List (ThreatVector GatewayState GatewayEvent) :=
  gatewaySpecs.map ThreatSpec.toVector

/-! ## 3. 身份侧威胁（`IdentityState` / `IdentityEvent`） -/

/-- 把"事件形状"包成"形状 ∧ 身份机制迁移关系"。 -/
def identityStepAttack (idpCfg : IdentityConfig)
    (shape : IdentityState → IdentityEvent → IdentityState → Prop) :
    IdentityState → IdentityEvent → IdentityState → Prop :=
  fun s e s' =>
    shape s e s' ∧ (SecarchAdapterIdentity.identityMech idpCfg).step s e s'

/-- 身份侧 2 类威胁条目（IdP 签发面 / 认证绑定面）。 -/
def specSga07 (idpCfg : IdentityConfig) : ThreatSpec IdentityState IdentityEvent :=
  { id := "SGA-TV-07"
    name := "IdP 越权签发 / 跨受众令牌签发"
    description :=
          "IdP 为错误受众或被攻陷的 issuer 签发令牌（配置漂移、多租户串号、签名密钥" ++
          "轮换错误），使下游拿到本不该被本 API 接受的令牌。模型编码为「issue 事件 ∧ " ++
          "令牌 aud/iss 与 IdP 配置不符 ∧ 身份机制迁移」；IdP 的签发动作在模型里不受" ++
          "状态机限制，因此这是 attack 闭包中**可达**的迁移——它的安全后果由网关侧" ++
          "`TokenContextBound` 不变式兜底（网关拒绝 aud/iss 不符的令牌）。"
    source := "OIDC Core 1.0 §3.1.3.7；RFC 7519 §4.1.3；RFC 8725 §3.9；OWASP ASVS 4.0 V3.5.3"
    citation := "OIDC Core 1.0 §3.1.3.7 ID Token Validation；RFC 8725 §3.9 Audience"
    attack := identityStepAttack idpCfg (fun _ e _ =>
          ∃ (ch : Option Channel) (tok : Token),
            e = .issue ch tok ∧
              (tok.audience ≠ idpCfg.audience ∨ tok.issuer ≠ idpCfg.issuer)) }

def specSga08 (idpCfg : IdentityConfig) : ThreatSpec IdentityState IdentityEvent :=
  { id := "SGA-TV-08"
    name := "凭据跨通道使用（认证绑定破坏）"
    description :=
          "攻击者把在通道 A 上认证得到的凭据/令牌拿到通道 B 使用（连接被劫持、代理" ++
          "重用连接、mTLS 终止点错配），破坏 subject ↔ channel 的认证绑定。模型编码为" ++
          "「携带 subject 与调用者不一致令牌的 call 事件 ∧ 身份机制迁移」；身份机制的 " ++
          "call 迁移要求 `tok.subject = cred.subject` 且 `sessions c = some cred.subject`，" ++
          "跨通道形状不会成为迁移。"
    source := "RFC 8705 §3 (certificate-bound access tokens)；RFC 8446 (TLS 1.3)；OWASP ASVS 4.0 V3.2；MITRE ATT&CK T1557"
    citation := "RFC 8705 §3 'Mutual-TLS Client Certificate-Bound Access Tokens'；RFC 8446 §1.2"
    attack := identityStepAttack idpCfg (fun _ e _ =>
          ∃ (c : Channel) (cred : Credential) (tok : Token) (act : Action),
            e = .call c cred (some tok) act ∧ tok.subject ≠ cred.subject) }

/-- 身份侧 2 类威胁条目。 -/
def identitySpecs (idpCfg : IdentityConfig) : List (ThreatSpec IdentityState IdentityEvent) :=
  [specSga07 idpCfg, specSga08 idpCfg]

/-- 身份侧威胁模型（`ThreatVector` 形式，供身份适配器实例化定理使用）。 -/
def identityThreats (idpCfg : IdentityConfig) : List (ThreatVector IdentityState IdentityEvent) :=
  (identitySpecs idpCfg).map ThreatSpec.toVector

/-! ## 4. 跨模型威胁（统一 `ScenarioState`）

这类威胁无法只用一个适配器状态编码：它同时观察 IdP 侧记录的令牌与网关侧的通道。
`ScenarioState` 把两个机制状态组合在一起，`scenarioStep` 保证任一时刻只有一侧推进。 -/

/-- 跨模型威胁条目（统一 `ScenarioState` / `ScenarioEvent`）。 -/
def specSga09 (idpCfg : IdentityConfig) : ThreatSpec ScenarioState ScenarioEvent :=
  { id := "SGA-TV-09"
    name := "令牌跨通道重放（channel binding 破坏）"
    description :=
          "攻击者把在某通道被 IdP 接受/记录的令牌，拿到网关的另一个通道重放，利用" ++
          "「令牌有效但通道不同」绕过重放防护。模型编码为「网关 check 事件携带的令牌" ++
          "出现在 IdP 的另一个通道上 ∧ 场景迁移」；该形状需要同时读取 `s.idp.tokens` " ++
          "与网关事件，因此必须在统一 `ScenarioState` 上编码。" ++
          "网关侧 `TokenContextBound` 与 `ReplayImpossible` 不变式要求令牌被 nonce/seq " ++
          "消费且主体与通道绑定主体一致，跨通道重放被拒绝。"
    source := "RFC 8705 §3；OWASP ASVS 4.0 V3.5.3/V3.2；MITRE ATT&CK T1550/T1557；NIST SP 800-207 §3.2"
    citation := "RFC 8705 §3 proof-of-possession；OWASP ASVS 4.0 V3.2 'channel binding'"
    attack := fun s e s' =>
          (∃ (c : Channel) (cred : Credential) (req : Request) (tok : Token),
              e = .gateway (.check c cred req (some tok)) ∧
                ∃ c', s.idp.tokens c' = some tok ∧ c' ≠ c) ∧
            scenarioStep idpCfg s e s' }

/-- 跨模型威胁条目（统一 `ScenarioState`）。 -/
def crossModelSpecs (idpCfg : IdentityConfig) : List (ThreatSpec ScenarioState ScenarioEvent) :=
  [specSga09 idpCfg]

/-- 跨模型威胁模型（`ThreatVector` 形式）。 -/
def crossModelThreats (idpCfg : IdentityConfig) : List (ThreatVector ScenarioState ScenarioEvent) :=
  (crossModelSpecs idpCfg).map ThreatSpec.toVector

/-! ## 5. 统一场景威胁模型 `tm`

`tm` 把三层条目组合成场景唯一威胁模型：
网关侧 6 条 + 身份侧 2 条 + 跨模型 1 条 = 9 条。 -/
def tm (idpCfg : IdentityConfig) : List (ThreatVector ScenarioState ScenarioEvent) :=
  gatewayThreats.map liftGatewayThreat ++
    (identityThreats idpCfg).map liftIdentityThreat ++
    crossModelThreats idpCfg
where
  /-- 把网关侧威胁提升到统一场景状态。 -/
  liftGatewayThreat (tv : ThreatVector GatewayState GatewayEvent) :
      ThreatVector ScenarioState ScenarioEvent :=
    { id := tv.id
      source := tv.source
      attack := fun s e s' =>
        ∃ eg, e = .gateway eg ∧ tv.attack s.gateway eg s'.gateway ∧ s'.idp = s.idp }
  /-- 把身份侧威胁提升到统一场景状态。 -/
  liftIdentityThreat (tv : ThreatVector IdentityState IdentityEvent) :
      ThreatVector ScenarioState ScenarioEvent :=
    { id := tv.id
      source := tv.source
      attack := fun s e s' =>
        ∃ ei, e = .identity ei ∧ tv.attack s.idp ei s'.idp ∧ s'.gateway = s.gateway }

/-! ## 6. 逐向量 `Captured` 证明

因为每条 attack 都以迁移关系收尾，`Captured` 是直接投影（`h.2`）；这正是
"攻击者动作确实是模型允许的迁移"的含义。 -/

/-- 网关侧逐条目覆盖。 -/
theorem gatewaySpecs_captured :
    ∀ spec, spec ∈ gatewaySpecs →
      Captured (SecarchAdapterGateway.gatewayStep SecarchAdapterGateway.strictBaseline)
        (ThreatSpec.toVector spec) := by
  intro spec hspec
  simp only [gatewaySpecs, List.mem_cons, List.not_mem_nil, or_false] at hspec
  rcases hspec with rfl | rfl | rfl | rfl | rfl | rfl <;>
    (intro s e s' hatk; exact hatk.2)

/-- 网关侧威胁模型整体覆盖。 -/
theorem gatewayThreats_captured :
    ∀ tv, tv ∈ gatewayThreats →
      Captured (SecarchAdapterGateway.gatewayStep SecarchAdapterGateway.strictBaseline) tv := by
  intro tv htv
  simp only [gatewayThreats, List.mem_map] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  exact gatewaySpecs_captured spec hspec

/-- 身份侧逐条目覆盖。 -/
theorem identitySpecs_captured (idpCfg : IdentityConfig) :
    ∀ spec, spec ∈ identitySpecs idpCfg →
      Captured (SecarchAdapterIdentity.identityMech idpCfg).step
        (ThreatSpec.toVector spec) := by
  intro spec hspec
  simp only [identitySpecs, List.mem_cons, List.not_mem_nil, or_false] at hspec
  rcases hspec with rfl | rfl <;>
    (intro s e s' hatk; exact hatk.2)

/-- 身份侧威胁模型整体覆盖。 -/
theorem identityThreats_captured (idpCfg : IdentityConfig) :
    ∀ tv, tv ∈ identityThreats idpCfg →
      Captured (SecarchAdapterIdentity.identityMech idpCfg).step tv := by
  intro tv htv
  simp only [identityThreats, List.mem_map] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  exact identitySpecs_captured idpCfg spec hspec

/-- 跨模型威胁条目覆盖。 -/
theorem crossModelSpecs_captured (idpCfg : IdentityConfig) :
    ∀ spec, spec ∈ crossModelSpecs idpCfg →
      Captured (scenarioStep idpCfg) (ThreatSpec.toVector spec) := by
  intro spec hspec
  simp only [crossModelSpecs, List.mem_cons, List.not_mem_nil, or_false] at hspec
  rcases hspec with rfl
  intro s e s' hatk
  exact hatk.2

/-- 把网关侧威胁提升到场景后仍是场景迁移。 -/
theorem captured_lift_gateway (idpCfg : IdentityConfig)
    {tv : ThreatVector GatewayState GatewayEvent}
    (h : Captured (SecarchAdapterGateway.gatewayStep SecarchAdapterGateway.strictBaseline) tv) :
    Captured (scenarioStep idpCfg) (tm.liftGatewayThreat tv) := by
  intro s e s' hatk
  obtain ⟨eg, rfl, hatk', hidp⟩ := hatk
  exact ⟨h s.gateway eg s'.gateway hatk', hidp⟩

/-- 把身份侧威胁提升到场景后仍是场景迁移。 -/
theorem captured_lift_identity (idpCfg : IdentityConfig)
    {tv : ThreatVector IdentityState IdentityEvent}
    (h : Captured (SecarchAdapterIdentity.identityMech idpCfg).step tv) :
    Captured (scenarioStep idpCfg) (tm.liftIdentityThreat tv) := by
  intro s e s' hatk
  obtain ⟨ei, rfl, hatk', hgw⟩ := hatk
  exact ⟨h s.idp ei s'.idp hatk', hgw⟩

/-- 跨模型威胁模型整体覆盖。 -/
theorem crossModelThreats_captured (idpCfg : IdentityConfig) :
    ∀ tv, tv ∈ crossModelThreats idpCfg → Captured (scenarioStep idpCfg) tv := by
  intro tv htv
  simp only [crossModelThreats, List.mem_map] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  exact crossModelSpecs_captured idpCfg spec hspec

end SecarchScenarioGatewayAuthn