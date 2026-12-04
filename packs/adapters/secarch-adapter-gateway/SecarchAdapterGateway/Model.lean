/-
  SecarchAdapterGateway.Model
  ===========================

  公开标准 API 边缘网关（Envoy 类）模型（**只建模公开文档描述的请求路径行为，
  不建模任何真实部署**）。

  统一状态 / 事件
  ---------------
  本适配器在**同一个** `GatewayState` / `GatewayEvent` 上构造两个抽象机制：

  * `gatewayMediationMech : SecarchMediation.Mechanism`
    —— 中介面（PEP/PDP）：ext_authz 检查（`check`）→ 路由/上游效果
    （`commit`）→ 策略代数推进（`reload` / 其它管理事件）；
  * `gatewayTrustMech : SecarchTrustBoundary.Mechanism`
    —— 信任边界面（认证/令牌投影）：`jwt_authn` 认证（`authenticate`）、
    携带 JWT 的调用（`check` 带令牌）、令牌重放拒绝（`replay`）、
    代表调用（`delegate`）与显式授权（`grant`）。

  两个机制共享同一条迁移关系 `gatewayStep cfg`：`cfg : GatewayConfig` 是同一份
  部署配置（中介侧策略 / 默认拒绝 / PEP 开关 + 信任边界侧 issuer/audience/
  算法集合/选定算法/最大令牌时龄）。因此「换算法」只是换配置值，状态机与
  证明代码不变。

  公开字段语义（对应 Envoy 配置，仅作投影）：

  * `gen`：策略/配置代数（对应 `ext_authz` 策略版本 / 路由配置版本）；
  * `revoked`：被撤销的主体（对应 PDP 撤销列表）；
  * `pepOn`：路由上是否启用 `ext_authz`（PEP 是否在位）；
  * `tickets`：已签发的授权许可（请求 × 代数，对应 `ext_authz` 允许判定缓存）；
  * `checks`：`ext_authz` 检查记录（PEP 判定流水）；
  * `effects`：实际到达上游的请求记录（上游效果）；
  * `chanBound` / `chanCred`：连接/通道层面的 mTLS 客户端身份绑定
    （对应 `downstream_peer` 与 `jwt_authn` 的 principal 绑定投影）；
  * `tokenOn`：通道上当前生效的 JWT（`jwt_authn` 校验通过后的投影）；
  * `seenNonce`：JWT `jti`（nonce）是否已被消费（重放防护投影）；
  * `seqNo`：主体视角的 JWT 序号下界（对应单调序号声明）；
  * `authorizedFor` / `actedFor`：显式委派授权与代表行为日志
    （对应 RBAC/`ext_authz` 委派判定的抽象投影）。

  建模边界（README「已知限制」详述）：不建模 HTTP 解析漏洞、动态配置、
  TLS 握手细节、ext_authz 不可用时的 fail-open 竞态、JWT 库实现缺陷；
  签名/摘要原语只作基础假设（见 `A-CRYPTO-gateway`）。
-/
import SecarchCore.Basic
import SecarchCore.Threats
import SecarchMediation
import SecarchTrustBoundary

namespace SecarchAdapterGateway

open SecarchTrustBoundary (Principal Channel Nonce Alg EventKind Credential Token)

/-! ## 1. 部署配置 record（两个机制共用同一份配置） -/

/-- 网关部署配置（公开字段投影）。

    中介侧：`pdpPolicy`（策略表）、`defaultDeny`（未命中策略是否默认拒绝）、
    `pepEnabled`（路由上是否启用 `ext_authz`，即 PEP 是否在位）。

    信任边界侧：`issuer` / `audience`（`jwt_authn` 的 `issuer` 与 `audiences`）、
    `allowedAlgs`（`allowed_algorithms` 白名单）、`selectedAlg`（本部署选定并
    强制校验的算法）、`maxTokenAge`（`max_token_age`，秒）、`jwtRequired`
    （路由是否强制校验 JWT）。

    算法是**配置值**而不是硬编码常量：`strictBaseline` 与 `agileEs256` 只在此
    record 的 `allowedAlgs` / `selectedAlg` 上不同（见 `Snapshot` 与 `Companions`）。 -/
structure GatewayConfig where
  /-- 中介侧：PDP 策略表（`ext_authz` 授权策略的抽象）。 -/
  pdpPolicy : SecarchMediation.Request → Option SecarchMediation.Decision
  /-- 中介侧：策略未命中时是否默认拒绝（fail-closed）。 -/
  defaultDeny : Bool
  /-- 中介侧：路由上是否启用 `ext_authz`（PEP 是否在位）。 -/
  pepEnabled : Bool
  /-- 信任边界侧：路由上是否强制 JWT 校验（`jwt_authn` 是否挂载）。 -/
  jwtRequired : Bool
  /-- 信任边界侧：期望的令牌签发者（`issuer`）。 -/
  issuer : Principal
  /-- 信任边界侧：期望的受众（`audiences`）。 -/
  audience : Principal
  /-- 信任边界侧：允许的签名算法白名单（`allowed_algorithms`）。 -/
  allowedAlgs : List Alg
  /-- 信任边界侧：本部署选定并强制校验的算法。 -/
  selectedAlg : Alg
  /-- 信任边界侧：令牌最大时龄（秒）。 -/
  maxTokenAge : Nat

/-- 中介侧配置投影（`SecarchMediation.Config`）。 -/
def mediationConfigOf (cfg : GatewayConfig) : SecarchMediation.Config where
  pdpPolicy := cfg.pdpPolicy
  defaultDeny := cfg.defaultDeny
  pepEnabled := cfg.pepEnabled

/-- 信任边界侧配置投影（`SecarchTrustBoundary.Config`）。 -/
def trustConfigOf (cfg : GatewayConfig) : SecarchTrustBoundary.Config where
  issuer := cfg.issuer
  audience := cfg.audience
  allowedAlgs := cfg.allowedAlgs
  selectedAlg := cfg.selectedAlg
  maxTokenAge := cfg.maxTokenAge

/-! ## 2. 统一状态与事件 -/

/-- 网关公开模型状态（两个机制共用；字段含义见文件头注释）。 -/
structure GatewayState where
  /-- 策略/配置代数。 -/
  gen : Nat
  /-- 被撤销的主体（PDP 撤销列表投影）。 -/
  revoked : List SecarchMediation.Subject
  /-- 路由上 ext_authz（PEP）是否在位。 -/
  pepOn : Bool
  /-- 已签发的授权许可（请求 × 代数）。 -/
  tickets : List (SecarchMediation.Request × Nat)
  /-- ext_authz 检查记录。 -/
  checks : List SecarchMediation.CheckRecord
  /-- 到达上游的请求记录（上游效果）。 -/
  effects : List SecarchMediation.EffectRecord
  /-- 通道 → 绑定主体（mTLS 客户端身份投影）。 -/
  chanBound : Channel → Option Principal
  /-- 通道 → 绑定凭证。 -/
  chanCred : Channel → Option Credential
  /-- 通道 → 当前生效的 JWT。 -/
  tokenOn : Channel → Option Token
  /-- JWT 一次性 nonce（`jti`）是否已消费。 -/
  seenNonce : Nonce → Bool
  /-- 主体视角的期望序号下界。 -/
  seqNo : Principal → Nat
  /-- 显式授权「actor 代表 target 执行 act」。 -/
  authorizedFor : Principal → Principal → SecarchTrustBoundary.Action → Bool
  /-- 代表行为日志。 -/
  actedFor : Principal → Principal → SecarchTrustBoundary.Action → Bool

/-- 统一事件：同时被两个机制投影。

* `authenticate`：`jwt_authn` 认证（信任边界 `authenticate`；中介侧视为管理事件）；
* `check`：携带/不携带 JWT 的请求进入 `ext_authz` 检查（中介 `check`；
  信任边界 `call`）；
* `commit`：PEP 允许后请求到达上游（中介 `commit`；信任边界 `call`）；
* `delegate` / `grant`：代表调用与显式委派授权；
* `reload`：策略配置重载并撤销主体（管理事件）；
* `replay`：重放一个已消费 nonce 的 JWT（**被拒绝，不建模为迁移**）；
* `other`：其它不改变安全状态的管理事件（推进代数）。 -/
inductive GatewayEvent where
  /-- 认证事件：在通道 `channel` 上用凭证 `cred` 完成认证。 -/
  | authenticate (channel : Channel) (cred : Credential)
  /-- `ext_authz` 检查事件：通道、调用方、请求、可选 JWT。 -/
  | check (channel : Channel) (cred : Credential)
      (req : SecarchMediation.Request) (token : Option Token)
  /-- 上游效果事件：PEP 允许后把请求转发到 upstream。 -/
  | commit (channel : Channel) (cred : Credential) (req : SecarchMediation.Request)
  /-- 代表调用事件：调用方代表 `onBehalfOf` 执行 `action`。 -/
  | delegate (channel : Channel) (cred : Credential)
      (onBehalfOf : Principal) (action : SecarchTrustBoundary.Action)
  /-- 显式授权事件：调用方为自己被授权执行 `action`。 -/
  | grant (channel : Channel) (cred : Credential)
      (onBehalfOf : Principal) (action : SecarchTrustBoundary.Action)
  /-- 配置重载并撤销主体（推进代数、清空授权许可）。 -/
  | reload (revokedSubject : SecarchMediation.Subject)
  /-- 重放一个已消费 nonce 的 JWT（被拒绝，不产生迁移）。 -/
  | replay (channel : Channel) (cred : Credential) (token : Token)
  /-- 其它管理事件（推进代数、清空授权许可）。 -/
  | other

/-! ## 3. 令牌语境校验（配置驱动，算法不硬编码） -/

/-- 令牌语境校验：issuer / audience / 选定算法 / 最大时龄四项检查。
    `selectedAlg` 来自配置，因此同一函数同时服务 RS256 与 ES256 部署。 -/
def gatewayCheckToken (cfg : SecarchTrustBoundary.Config) (tok : Token) : Bool :=
  (tok.issuer == cfg.issuer) && (tok.audience == cfg.audience) &&
    (tok.alg == cfg.selectedAlg) && decide (tok.age ≤ cfg.maxTokenAge)

/-! ## 4. PDP 判定与状态更新函数 -/

/-- PDP 判定投影：撤销优先，其次策略表，最后默认拒绝。 -/
def gatewayDecision (cfg : GatewayConfig) (s : GatewayState)
    (r : SecarchMediation.Request) : SecarchMediation.Decision :=
  SecarchMediation.pdpDecide (mediationConfigOf cfg) s.revoked r

/-- 认证后的状态：推进代数、清空授权许可、绑定通道、清空该通道令牌。 -/
def gatewayAuthenticate (s : GatewayState) (c : Channel) (cred : Credential) :
    GatewayState where
  gen := s.gen + 1
  revoked := s.revoked
  pepOn := s.pepOn
  tickets := []
  checks := s.checks
  effects := s.effects
  chanBound := fun c' => if c' = c then some cred.subject else s.chanBound c'
  chanCred := fun c' => if c' = c then some cred else s.chanCred c'
  tokenOn := fun c' => if c' = c then none else s.tokenOn c'
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := s.actedFor

/-- `ext_authz` 检查后的状态：记录检查与（允许时）签发授权许可；
    信任边界状态不变（无令牌消费）。 -/
def gatewayCheck (cfg : GatewayConfig) (s : GatewayState)
    (req : SecarchMediation.Request) : GatewayState where
  gen := s.gen
  revoked := s.revoked
  pepOn := s.pepOn
  tickets :=
    if gatewayDecision cfg s req = .allow then (req, s.gen) :: s.tickets else s.tickets
  checks := s.checks ++ [{ req := req, dec := gatewayDecision cfg s req, gen := s.gen }]
  effects := s.effects
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := s.actedFor

/-- 带 JWT 的检查：在 `gatewayCheck` 之上消费 nonce、记录令牌、推进序号。 -/
def gatewayCheckWithToken (cfg : GatewayConfig) (s : GatewayState) (c : Channel)
    (req : SecarchMediation.Request) (tok : Token) : GatewayState :=
  { gatewayCheck cfg s req with
    tokenOn := fun c' => if c' = c then some tok else s.tokenOn c'
    seenNonce := fun n => if n = tok.nonce then true else s.seenNonce n
    seqNo := fun p => if p = tok.subject then tok.seq + 1 else s.seqNo p }

/-- 上游效果后的状态：追加效果记录；其它状态不变。 -/
def gatewayCommit (cfg : GatewayConfig) (s : GatewayState)
    (req : SecarchMediation.Request) : GatewayState where
  gen := s.gen
  revoked := s.revoked
  pepOn := s.pepOn
  tickets := s.tickets
  checks := s.checks
  effects := s.effects ++
    [{ req := req
       pepDec := gatewayDecision cfg s req
       pdpDec := gatewayDecision cfg s req
       checkGen := s.gen
       useGen := s.gen
       pepOn := s.pepOn }]
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := s.actedFor

/-- 代表行为后的状态：推进代数、清空授权许可、追加代表行为日志。 -/
def gatewayDelegate (s : GatewayState) (cred : Credential) (onBehalfOf : Principal)
    (action : SecarchTrustBoundary.Action) : GatewayState where
  gen := s.gen + 1
  revoked := s.revoked
  pepOn := s.pepOn
  tickets := []
  checks := s.checks
  effects := s.effects
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := fun a b act =>
    if a = cred.subject ∧ b = onBehalfOf ∧ act = action then true
    else s.actedFor a b act

/-- 显式授权后的状态：推进代数、清空授权许可、追加显式授权。 -/
def gatewayGrant (s : GatewayState) (cred : Credential) (onBehalfOf : Principal)
    (action : SecarchTrustBoundary.Action) : GatewayState where
  gen := s.gen + 1
  revoked := s.revoked
  pepOn := s.pepOn
  tickets := []
  checks := s.checks
  effects := s.effects
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := fun a b act =>
    if a = cred.subject ∧ b = onBehalfOf ∧ act = action then true
    else s.authorizedFor a b act
  actedFor := s.actedFor

/-- 配置重载后的状态：推进代数、追加撤销主体、清空授权许可。 -/
def gatewayReload (s : GatewayState) (revokedSubject : SecarchMediation.Subject) :
    GatewayState where
  gen := s.gen + 1
  revoked := revokedSubject :: s.revoked
  pepOn := s.pepOn
  tickets := []
  checks := s.checks
  effects := s.effects
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := s.actedFor

/-- 其它管理事件后的状态：推进代数、清空授权许可。 -/
def gatewayOther (s : GatewayState) : GatewayState where
  gen := s.gen + 1
  revoked := s.revoked
  pepOn := s.pepOn
  tickets := []
  checks := s.checks
  effects := s.effects
  chanBound := s.chanBound
  chanCred := s.chanCred
  tokenOn := s.tokenOn
  seenNonce := s.seenNonce
  seqNo := s.seqNo
  authorizedFor := s.authorizedFor
  actedFor := s.actedFor

/-! ## 5. 统一迁移关系 -/

/-- 统一迁移关系。配置 `cfg` 同时决定 PDP 判定（`mediationConfigOf`）与
    JWT 校验（`trustConfigOf`）；`replay` 事件被拒绝，没有迁移。 -/
def gatewayStep (cfg : GatewayConfig) (s : GatewayState) :
    GatewayEvent → GatewayState → Prop
  | .authenticate c cred, s' =>
      cred.channel = c ∧ s' = gatewayAuthenticate s c cred
  | .check c cred req none, s' =>
      cred.channel = c ∧ s.chanBound c = some cred.subject ∧
        s' = gatewayCheck cfg s req
  | .check c cred req (some tok), s' =>
      cred.channel = c ∧ s.chanBound c = some cred.subject ∧
        gatewayCheckToken (trustConfigOf cfg) tok = true ∧
        tok.subject = cred.subject ∧ s.seenNonce tok.nonce = false ∧
        s.seqNo tok.subject = tok.seq ∧
        s' = gatewayCheckWithToken cfg s c req tok
  | .commit c cred req, s' =>
      cred.channel = c ∧ s.pepOn = true ∧ (req, s.gen) ∈ s.tickets ∧
        gatewayDecision cfg s req = .allow ∧ s' = gatewayCommit cfg s req
  | .delegate c cred behalf act, s' =>
      cred.channel = c ∧ s.chanBound c = some cred.subject ∧
        (cred.subject = behalf ∨ s.authorizedFor cred.subject behalf act = true) ∧
        s' = gatewayDelegate s cred behalf act
  | .grant c cred behalf act, s' =>
      cred.channel = c ∧ s.chanBound c = some cred.subject ∧
        cred.subject = behalf ∧ s' = gatewayGrant s cred behalf act
  | .reload revokedSubject, s' => s' = gatewayReload s revokedSubject
  | .replay _ _ _, _ => False
  | .other, s' => s' = gatewayOther s

/-! ## 6. 事件向两个机制的投影 -/

/-- 事件类别投影（信任边界）。 -/
def gatewayKind : GatewayEvent → EventKind
  | .authenticate _ _ => .authenticate
  | .check _ _ _ _ => .call
  | .commit _ _ _ => .call
  | .delegate _ _ _ _ => .delegateCall
  | .grant _ _ _ _ => .grant
  | .replay _ _ _ => .replay
  | .reload _ => .other
  | .other => .other

/-- 调用方凭证投影。 -/
def gatewayCaller : GatewayEvent → Option Credential
  | .authenticate _ cred => some cred
  | .check _ cred _ _ => some cred
  | .commit _ cred _ => some cred
  | .delegate _ cred _ _ => some cred
  | .grant _ cred _ _ => some cred
  | .replay _ cred _ => some cred
  | .reload _ => none
  | .other => none

/-- 通道投影。 -/
def gatewayChannel : GatewayEvent → Option Channel
  | .authenticate c _ => some c
  | .check c _ _ _ => some c
  | .commit c _ _ => some c
  | .delegate c _ _ _ => some c
  | .grant c _ _ _ => some c
  | .replay c _ _ => some c
  | .reload _ => none
  | .other => none

/-- 事件携带的 JWT 投影。 -/
def gatewayToken : GatewayEvent → Option Token
  | .check _ _ _ tok => tok
  | .replay _ _ tok => some tok
  | _ => none

/-- 事件声明的主体身份（认证事件声明的身份）。 -/
def gatewayClaimedIdentity : GatewayEvent → Option Principal
  | .authenticate _ cred => some cred.subject
  | _ => none

/-- 机制解析后绑定到通道的主体身份。 -/
def gatewayBoundIdentity : GatewayEvent → Option Principal
  | .authenticate _ cred => some cred.subject
  | _ => none

/-- 事件对应的被代表主体（代表调用/显式授权）。 -/
def gatewayOnBehalfOf : GatewayEvent → Option Principal
  | .delegate _ _ behalf _ => some behalf
  | .grant _ _ behalf _ => some behalf
  | _ => none

/-- 事件对应的信任边界动作投影。

    注意：中介侧 `SecarchMediation.Request.action` 是数值策略标签（`Nat`），
    信任边界侧 `Action` 是资源/操作标识（`String`），二者是不同语境的标签；
    模型只在 `delegate` / `grant` 事件上做信任边界动作投影，`check` / `commit`
    的请求动作由中介侧投影负责（`gatewayRequest`）。 -/
def gatewayAction : GatewayEvent → Option SecarchTrustBoundary.Action
  | .delegate _ _ _ act => some act
  | .grant _ _ _ act => some act
  | _ => none

/-- 中介机制的事件投影：请求（`check` / `commit`）。 -/
def gatewayRequest : GatewayEvent → Option SecarchMediation.Request
  | .check _ _ req _ => some req
  | .commit _ _ req => some req
  | _ => none

/-- 中介机制的事件投影：上游效果（仅 `commit`）。 -/
def gatewayEffect : GatewayEvent → Option SecarchMediation.Effect
  | .commit _ _ req => some ({ req := req } : SecarchMediation.Effect)
  | _ => none

/-! ## 7. 初始状态 -/

/-- 规范初始状态：无绑定、无令牌、无检查/效果记录、代数为 0；
    `pepOn` 由部署配置决定（`ext_authz` 是否在路由上启用）。 -/
def gatewayEmptyState (cfg : GatewayConfig) : GatewayState where
  gen := 0
  revoked := []
  pepOn := cfg.pepEnabled
  tickets := []
  checks := []
  effects := []
  chanBound := fun _ => none
  chanCred := fun _ => none
  tokenOn := fun _ => none
  seenNonce := fun _ => false
  seqNo := fun _ => 0
  authorizedFor := fun _ _ _ => false
  actedFor := fun _ _ _ => false

/-- 初始谓词：仅规范初始状态。 -/
def gatewayInit (cfg : GatewayConfig) (s : GatewayState) : Prop :=
  s = gatewayEmptyState cfg

/-! ## 8. 同一状态/事件上的两个机制 -/

/-- 中介机制（PEP/PDP 投影）：请求 → 决策 → 上游效果，带默认拒绝与 PEP 开关。 -/
def gatewayMediationMech (cfg : GatewayConfig) : SecarchMediation.Mechanism where
  State := GatewayState
  Event := GatewayEvent
  init := gatewayInit cfg
  step := gatewayStep cfg
  request := gatewayRequest
  decision := fun s r => gatewayDecision cfg s r
  effect := gatewayEffect
  gen := fun s => s.gen
  revoked := fun s => s.revoked
  pepOn := fun s => s.pepOn
  tokens := fun s => s.tickets
  checks := fun s => s.checks
  effects := fun s => s.effects

/-- 信任边界机制（认证/令牌投影）：kind/caller/channel/token/checkToken 等。 -/
def gatewayTrustMech (cfg : GatewayConfig) : SecarchTrustBoundary.Mechanism where
  State := GatewayState
  Event := GatewayEvent
  init := gatewayInit cfg
  step := gatewayStep cfg
  kind := gatewayKind
  caller := gatewayCaller
  channel := gatewayChannel
  token := gatewayToken
  claimedIdentity := gatewayClaimedIdentity
  boundIdentity := gatewayBoundIdentity
  onBehalfOf := gatewayOnBehalfOf
  action := gatewayAction
  chanBound := fun s c => s.chanBound c
  chanCred := fun s c => s.chanCred c
  tokenOn := fun s c => s.tokenOn c
  seenNonce := fun s n => s.seenNonce n = true
  seqNo := fun s p => s.seqNo p
  authorizedFor := fun s a b act => s.authorizedFor a b act = true
  actedFor := fun s a b act => s.actedFor a b act = true
  checkToken := fun tcfg tok => gatewayCheckToken tcfg tok

end SecarchAdapterGateway