import SecarchCore
import SecarchTrustBoundary

/-!
# SecarchAdapterIdentity.Model — OIDC / JWT 身份方案的公开标准模型

本文件给出一个**公开标准**身份认证方案的可执行抽象模型，用来实例化
`SecarchTrustBoundary`（信任边界线，`packs/theory/secarch-trust-boundary/`）的
`Mechanism` 接口。模型只使用规范文本（OpenID Connect Core 1.0、RFC 7519 JWT、
RFC 7517 JWKS、RFC 8446 TLS 1.3）中的抽象概念，不绑定任何厂商或具体实现：

* 主体认证（`authenticate`）：一条通道（`Channel`，对应一个 TLS 连接 / 会话）
  绑定到一个主体（`Principal`），凭据（`Credential`）记录主体与通道；
* 令牌签发（`issue`）：IdP 为某主体签发 JWT（`iss`/`aud`/`sub`/`alg`/`jti`/`exp`-`iat`）；
* 令牌校验（`call` with token）：资源服务器在通道上校验令牌的 issuer/audience/
  algorithm/有效期，并把已验证令牌绑定到通道；
* 代表 / 委派（`delegateCall`、`grant`）：主体以自身身份代表另一主体行动，或预先
  授权代表关系；
* 重放尝试（`replay`）：重放已接受的令牌必须不产生任何状态变化；
* 其它事件（`other`）：背景噪声，只用于测试投影的 frame 性质。

本模型是**适配器级模型**，编号 `secarch-adapter-identity`。它不证明
`SecarchTrustBoundary.MechanismCorrect`（转换期契约）——那是适配器登记到信任边界线
的登记前提（见 `Assumptions.lean` 的 `A-MECH-trust-boundary`）；本包真正证明的是
`ConfigMatches`（配置匹配）以及信任边界线四条不变量的实例化。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-! ## 类型投影 -/

abbrev Principal : Type := String
abbrev Channel : Type := String
abbrev Nonce : Type := String
abbrev Action : Type := String
abbrev EventKind : Type := SecarchTrustBoundary.EventKind
abbrev Credential : Type := SecarchTrustBoundary.Credential
abbrev Token : Type := SecarchTrustBoundary.Token
abbrev Config : Type := SecarchTrustBoundary.Config
abbrev Mechanism := SecarchTrustBoundary.Mechanism

/-! ## 状态

状态记录通道绑定（`sessions` / `creds`）、通道上的已接受令牌（`tokens`）、
已消费的令牌唯一标识（`jtiSeen`，对应 RFC 7519 `jti` 重放防护）、主体的单调
序列号（`seqs`，对应令牌 `seq` 声明）、授权表（`authz`）与代表行动日志（`acted`）。
`issued` 记录 IdP 签发过的 `jti`，用于建模签发事件与重放尝试的区分。
-/

structure State where
  sessions : Channel → Option Principal
  creds : Channel → Option Credential
  tokens : Channel → Option Token
  jtiSeen : Nonce → Bool
  seqs : Principal → Nat
  authz : Principal → Principal → Action → Bool
  acted : Principal → Principal → Action → Bool
  issued : List Nonce

/-- 初始状态：无任何会话、令牌、授权或代表行动；所有计数器为零。 -/
def emptyState : State where
  sessions := fun _ => none
  creds := fun _ => none
  tokens := fun _ => none
  jtiSeen := fun _ => false
  seqs := fun _ => 0
  authz := fun _ _ _ => false
  acted := fun _ _ _ => false
  issued := []

/-- 主体认证成功：通道 `c` 绑定主体 `cred.subject`，并清空该通道上的旧令牌。 -/
def bindChannel (s : State) (c : Channel) (cred : Credential) : State where
  sessions := fun ch => if ch = c then some cred.subject else s.sessions ch
  creds := fun ch => if ch = c then some cred else s.creds ch
  tokens := fun ch => if ch = c then none else s.tokens ch
  jtiSeen := s.jtiSeen
  seqs := s.seqs
  authz := s.authz
  acted := s.acted
  issued := s.issued

/-- 令牌校验成功：把已校验令牌写入通道 `c`，消费其 `jti`，推进主体序列号。 -/
def acceptToken (s : State) (c : Channel) (tok : Token) : State where
  sessions := s.sessions
  creds := s.creds
  tokens := fun ch => if ch = c then some tok else s.tokens ch
  jtiSeen := fun n => if n = tok.nonce then true else s.jtiSeen n
  seqs := fun p => if p = tok.subject then tok.seq + 1 else s.seqs p
  authz := s.authz
  acted := s.acted
  issued := s.issued

/-- 记录一次代表行动（委派调用）。 -/
def markActed (s : State) (actor target : Principal) (act : Action) : State where
  sessions := s.sessions
  creds := s.creds
  tokens := s.tokens
  jtiSeen := s.jtiSeen
  seqs := s.seqs
  authz := s.authz
  acted := fun a b c => (a = actor ∧ b = target ∧ c = act) ∨ s.acted a b c
  issued := s.issued

/-- 登记一条授权：`actor` 授权 `delegatee` 执行 `act`。 -/
def addGrant (s : State) (actor delegatee : Principal) (act : Action) : State where
  sessions := s.sessions
  creds := s.creds
  tokens := s.tokens
  jtiSeen := s.jtiSeen
  seqs := s.seqs
  authz := fun a b c => (a = actor ∧ b = delegatee ∧ c = act) ∨ s.authz a b c
  acted := s.acted
  issued := s.issued

/-- 签发事件：把令牌的唯一标识追加到签发日志（不影响任何生效状态）。 -/
def appendIssued (s : State) (tok : Token) : State where
  sessions := s.sessions
  creds := s.creds
  tokens := s.tokens
  jtiSeen := s.jtiSeen
  seqs := s.seqs
  authz := s.authz
  acted := s.acted
  issued := tok.nonce :: s.issued

/-- 初始状态由唯一空状态给出。 -/
def init (s : State) : Prop := s = emptyState

theorem init_emptyState : init emptyState := rfl

/-! ## 事件

每个事件构造子对应一类公开标准中的身份动作；`other` 是不改变投影的场景噪声，
用于检验契约对未知事件的 frame 要求。
-/

inductive Event where
  | authenticate (channel : Channel) (cred : Credential)
  | issue (channel : Option Channel) (token : Token)
  | call (channel : Channel) (cred : Credential) (token : Option Token) (action : Action)
  | delegateCall (channel : Channel) (cred : Credential) (target : Principal) (action : Action)
  | replay (channel : Channel) (token : Token)
  | grant (channel : Channel) (cred : Credential) (delegatee : Principal) (action : Action)
  | other (channel : Option Channel) (caller : Option Credential) (action : Option Action)

/-! ## 投影

以下 19 个投影即 `SecarchTrustBoundary.Mechanism` 接口要求的全部字段
（`kind` 到 `checkToken`）。`boundIdentity` 表示"事件自身声明的、用于与通道绑定
核对的主体"：认证事件是凭据主体，带令牌的调用/重放事件是令牌主体。 -/

def kind : Event → EventKind
  | .authenticate _ _ => .authenticate
  | .issue _ _ => .other
  | .call _ _ _ _ => .call
  | .delegateCall _ _ _ _ => .delegateCall
  | .replay _ _ => .replay
  | .grant _ _ _ _ => .grant
  | .other _ _ _ => .other

def caller : Event → Option Credential
  | .authenticate _ cred => some cred
  | .issue _ _ => none
  | .call _ cred _ _ => some cred
  | .delegateCall _ cred _ _ => some cred
  | .replay _ _ => none
  | .grant _ cred _ _ => some cred
  | .other _ caller _ => caller

def channel : Event → Option Channel
  | .authenticate c _ => some c
  | .issue ch _ => ch
  | .call c _ _ _ => some c
  | .delegateCall c _ _ _ => some c
  | .replay c _ => some c
  | .grant c _ _ _ => some c
  | .other ch _ _ => ch

def token : Event → Option Token
  | .authenticate _ _ => none
  | .issue _ tok => some tok
  | .call _ _ tok _ => tok
  | .delegateCall _ _ _ _ => none
  | .replay _ tok => some tok
  | .grant _ _ _ _ => none
  | .other _ _ _ => none

def claimedIdentity : Event → Option Principal
  | .authenticate _ cred => some cred.subject
  | .issue _ _ => none
  | .call _ cred _ _ => some cred.subject
  | .delegateCall _ cred _ _ => some cred.subject
  | .replay _ _ => none
  | .grant _ cred _ _ => some cred.subject
  | .other _ _ _ => none

def boundIdentity : Event → Option Principal
  | .authenticate _ cred => some cred.subject
  | .issue _ _ => none
  | .call _ _ (some tok) _ => some tok.subject
  | .call _ _ none _ => none
  | .delegateCall _ _ _ _ => none
  | .replay _ tok => some tok.subject
  | .grant _ _ _ _ => none
  | .other _ _ _ => none

def onBehalfOf : Event → Option Principal
  | .delegateCall _ _ target _ => some target
  | .grant _ _ delegatee _ => some delegatee
  | .authenticate _ _ => none
  | .issue _ _ => none
  | .call _ _ _ _ => none
  | .replay _ _ => none
  | .other _ _ _ => none

def action : Event → Option Action
  | .authenticate _ _ => none
  | .issue _ _ => none
  | .call _ _ _ act => some act
  | .delegateCall _ _ _ act => some act
  | .replay _ _ => none
  | .grant _ _ _ act => some act
  | .other _ _ act => act

/-- 通道绑定主体（对应 OIDC 已认证会话 `sub`）。 -/
def chanBound (s : State) (c : Channel) : Option Principal := s.sessions c

/-- 通道上的凭据（对应 TLS 客户端证书 / 已认证会话凭据）。 -/
def chanCred (s : State) (c : Channel) : Option Credential := s.creds c

/-- 通道上生效的已校验令牌。 -/
def tokenOn (s : State) (c : Channel) : Option Token := s.tokens c

/-- 令牌 `jti`（`nonce` 投影）是否已被消费。 -/
def seenNonce (s : State) (n : Nonce) : Prop := s.jtiSeen n = true

/-- 主体令牌序列号的当前值。 -/
def seqNo (s : State) (p : Principal) : Nat := s.seqs p

/-- 主体 `a` 是否被授权代表 `b` 执行 `act`。 -/
def authorizedFor (s : State) (a b : Principal) (act : Action) : Prop := s.authz a b act = true

/-- 主体 `a` 是否实际代表 `b` 执行过 `act`。 -/
def actedFor (s : State) (a b : Principal) (act : Action) : Prop := s.acted a b act = true

/-- 令牌校验：`iss`、`aud`、`alg`（必须等于当前选定算法）与有效期（`exp - iat` 上限）四项检查。
对应 OIDC Core 1.0 §3.1.3.7 的 ID Token 校验与 RFC 7519 §4.1 的 claim 语义。 -/
def identityCheckToken (cfg : Config) (tok : Token) : Bool :=
  (tok.issuer == cfg.issuer) && (tok.audience == cfg.audience) &&
    (tok.alg == cfg.selectedAlg) && decide (tok.age ≤ cfg.maxTokenAge)

/-! ## 转移关系（转换期契约）

每个事件分支都显式检查通道绑定、令牌语境、重放与委派授权；`replay` 与 `other`
保持状态不变。契约的完整形式化由 `SecarchTrustBoundary.MechanismCorrect` 给出，
本模型只声明它（作为登记前提），不在本文件证明。
-/

def identityStep (cfg : Config) : State → Event → State → Prop
  | s, .authenticate c cred, s' =>
      cred.channel = c ∧ s' = bindChannel s c cred
  | s, .issue _ tok, s' => s' = appendIssued s tok
  | s, .call _ _ none _, s' => s' = s
  | s, .call c cred (some tok) _, s' =>
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        identityCheckToken cfg tok = true ∧
        tok.subject = cred.subject ∧
        s.jtiSeen tok.nonce = false ∧
        s.seqs tok.subject = tok.seq ∧
        s' = acceptToken s c tok
  | s, .delegateCall c cred target act, s' =>
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        (cred.subject = target ∨ s.authz cred.subject target act = true) ∧
        s' = markActed s cred.subject target act
  | s, .replay _ _, s' => s' = s
  | s, .grant c cred delegatee act, s' =>
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        s' = addGrant s cred.subject delegatee act
  | s, .other _ _ _, s' => s' = s

/-- 本适配器对 `SecarchTrustBoundary.Mechanism` 接口的完整实例：19 个投影全部给出。 -/
def identityMech (cfg : Config) : Mechanism where
  State := State
  Event := Event
  init := init
  step := identityStep cfg
  kind := kind
  caller := caller
  channel := channel
  token := token
  claimedIdentity := claimedIdentity
  boundIdentity := boundIdentity
  onBehalfOf := onBehalfOf
  action := action
  chanBound := chanBound
  chanCred := chanCred
  tokenOn := tokenOn
  seenNonce := seenNonce
  seqNo := seqNo
  authorizedFor := authorizedFor
  actedFor := actedFor
  checkToken := identityCheckToken

/-! ## 投影化简引理 -/

@[simp] theorem identityMech_step_apply (cfg : Config) (s : State) (e : Event) (s' : State) :
    (identityMech cfg).step s e s' ↔ identityStep cfg s e s' := Iff.rfl

@[simp] theorem identityMech_init (cfg : Config) (s : State) :
    (identityMech cfg).init s ↔ s = emptyState := Iff.rfl

@[simp] theorem identityMech_kind (cfg : Config) (e : Event) : (identityMech cfg).kind e = kind e := rfl
@[simp] theorem identityMech_caller (cfg : Config) (e : Event) : (identityMech cfg).caller e = caller e := rfl
@[simp] theorem identityMech_channel (cfg : Config) (e : Event) : (identityMech cfg).channel e = channel e := rfl
@[simp] theorem identityMech_token (cfg : Config) (e : Event) : (identityMech cfg).token e = token e := rfl
@[simp] theorem identityMech_claimedIdentity (cfg : Config) (e : Event) :
    (identityMech cfg).claimedIdentity e = claimedIdentity e := rfl
@[simp] theorem identityMech_boundIdentity (cfg : Config) (e : Event) :
    (identityMech cfg).boundIdentity e = boundIdentity e := rfl
@[simp] theorem identityMech_onBehalfOf (cfg : Config) (e : Event) :
    (identityMech cfg).onBehalfOf e = onBehalfOf e := rfl
@[simp] theorem identityMech_action (cfg : Config) (e : Event) : (identityMech cfg).action e = action e := rfl
@[simp] theorem identityMech_chanBound (cfg : Config) (s : State) (c : Channel) :
    (identityMech cfg).chanBound s c = s.sessions c := rfl
@[simp] theorem identityMech_chanCred (cfg : Config) (s : State) (c : Channel) :
    (identityMech cfg).chanCred s c = s.creds c := rfl
@[simp] theorem identityMech_tokenOn (cfg : Config) (s : State) (c : Channel) :
    (identityMech cfg).tokenOn s c = s.tokens c := rfl
@[simp] theorem identityMech_seenNonce (cfg : Config) (s : State) (n : Nonce) :
    (identityMech cfg).seenNonce s n ↔ s.jtiSeen n = true := Iff.rfl
@[simp] theorem identityMech_seqNo (cfg : Config) (s : State) (p : Principal) :
    (identityMech cfg).seqNo s p = s.seqs p := rfl
@[simp] theorem identityMech_authorizedFor (cfg : Config) (s : State) (a b : Principal) (act : Action) :
    (identityMech cfg).authorizedFor s a b act ↔ s.authz a b act = true := Iff.rfl
@[simp] theorem identityMech_actedFor (cfg : Config) (s : State) (a b : Principal) (act : Action) :
    (identityMech cfg).actedFor s a b act ↔ s.acted a b act = true := Iff.rfl
@[simp] theorem identityMech_checkToken (cfg : Config) (tok : Token) :
    (identityMech cfg).checkToken cfg tok = identityCheckToken cfg tok := rfl

/-! ## 转移分支化简引理

这些引理把 `identityStep` 对不同事件构造子的归约结果暴露给证明，供
`Companions.lean` 构造具体可达状态使用。
-/

@[simp] theorem identityStep_authenticate (cfg : Config) (s s' : State) (c : Channel) (cred : Credential) :
    identityStep cfg s (.authenticate c cred) s' ↔ cred.channel = c ∧ s' = bindChannel s c cred :=
  Iff.rfl

@[simp] theorem identityStep_issue (cfg : Config) (s s' : State) (ch : Option Channel) (tok : Token) :
    identityStep cfg s (.issue ch tok) s' ↔ s' = appendIssued s tok := Iff.rfl

@[simp] theorem identityStep_call_none (cfg : Config) (s s' : State) (c : Channel) (cred : Credential)
    (act : Action) :
    identityStep cfg s (.call c cred none act) s' ↔ s' = s := Iff.rfl

@[simp] theorem identityStep_call_some (cfg : Config) (s s' : State) (c : Channel) (cred : Credential)
    (tok : Token) (act : Action) :
    identityStep cfg s (.call c cred (some tok) act) s' ↔
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        identityCheckToken cfg tok = true ∧
        tok.subject = cred.subject ∧
        s.jtiSeen tok.nonce = false ∧
        s.seqs tok.subject = tok.seq ∧
        s' = acceptToken s c tok := Iff.rfl

@[simp] theorem identityStep_delegateCall (cfg : Config) (s s' : State) (c : Channel) (cred : Credential)
    (target : Principal) (act : Action) :
    identityStep cfg s (.delegateCall c cred target act) s' ↔
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        (cred.subject = target ∨ s.authz cred.subject target act = true) ∧
        s' = markActed s cred.subject target act := Iff.rfl

@[simp] theorem identityStep_replay (cfg : Config) (s s' : State) (c : Channel) (tok : Token) :
    identityStep cfg s (.replay c tok) s' ↔ s' = s := Iff.rfl

@[simp] theorem identityStep_grant (cfg : Config) (s s' : State) (c : Channel) (cred : Credential)
    (delegatee : Principal) (act : Action) :
    identityStep cfg s (.grant c cred delegatee act) s' ↔
      s.sessions c = some cred.subject ∧
        s.creds c = some cred ∧
        s' = addGrant s cred.subject delegatee act := Iff.rfl

@[simp] theorem identityStep_other (cfg : Config) (s s' : State) (ch : Option Channel)
    (cl : Option Credential) (act : Option Action) :
    identityStep cfg s (.other ch cl act) s' ↔ s' = s := Iff.rfl

/-! ## 状态更新引理 -/

@[simp] theorem bindChannel_sessions (s : State) (c : Channel) (cred : Credential) :
    (bindChannel s c cred).sessions c = some cred.subject := by
  simp [bindChannel]

@[simp] theorem bindChannel_creds (s : State) (c : Channel) (cred : Credential) :
    (bindChannel s c cred).creds c = some cred := by
  simp [bindChannel]

@[simp] theorem bindChannel_tokens (s : State) (c : Channel) (cred : Credential) :
    (bindChannel s c cred).tokens c = none := by
  simp [bindChannel]

@[simp] theorem acceptToken_tokens (s : State) (c : Channel) (tok : Token) :
    (acceptToken s c tok).tokens c = some tok := by
  simp [acceptToken]

@[simp] theorem acceptToken_sessions (s : State) (c : Channel) (tok : Token) :
    (acceptToken s c tok).sessions c = s.sessions c := by
  simp [acceptToken]

@[simp] theorem acceptToken_jti (s : State) (c : Channel) (tok : Token) :
    (acceptToken s c tok).jtiSeen tok.nonce = true := by
  simp [acceptToken]

@[simp] theorem acceptToken_jti_other (s : State) (c : Channel) (tok : Token) (n : Nonce) (h : n ≠ tok.nonce) :
    (acceptToken s c tok).jtiSeen n = s.jtiSeen n := by
  simp [acceptToken, h]

@[simp] theorem acceptToken_seqs (s : State) (c : Channel) (tok : Token) :
    (acceptToken s c tok).seqs tok.subject = tok.seq + 1 := by
  simp [acceptToken]

@[simp] theorem appendIssued_sessions (s : State) (tok : Token) :
    (appendIssued s tok).sessions = s.sessions := rfl

@[simp] theorem emptyState_sessions : emptyState.sessions = fun _ => none := rfl
@[simp] theorem emptyState_creds : emptyState.creds = fun _ => none := rfl
@[simp] theorem emptyState_tokens : emptyState.tokens = fun _ => none := rfl

end SecarchAdapterIdentity