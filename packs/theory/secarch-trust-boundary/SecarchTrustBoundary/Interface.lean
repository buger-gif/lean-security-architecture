import SecarchCore
import SecarchTrustBoundary.Standard

/-!
# SecarchTrustBoundary.Interface — 信任边界机制契约

本文件定义 `trust-boundary` 线（信任边界与 TCB）的抽象机制契约，等价于
`packs/SPEC.md` §5.1 的固定四符号：

* `Mechanism`：状态/事件/初始谓词/迁移关系，外加本线语义投影；
* `Config`：信任边界配置（issuer / audience / allowedAlgs / maxTokenAge）；
* `MechanismCorrect`：机制语义契约（未证，由适配器登记为 transfer premise）；
* `ConfigMatches`：配置快照与模型前提的匹配（可证，由适配器给出证明）。

## 建模边界

本线只建模**信任边界两侧的身份语境**：谁在什么通道上以什么身份行事、凭证/令牌
的语境是否与配置一致、一次性 nonce 与序号是否单调、代表他人行事是否有显式授权。
以下内容不在模型内（见 `Pack.lean` 的 `excludes`）：

* 密码学原语的实现与算法强度：只以 `primitiveAssumption` 表达「原语不可伪造」，
  不形式化密码学、不声称具体算法安全；
* 传输层握手、凭据签发流程、密钥管理、实现漏洞（RCE/内存破坏/解析器缺陷/竞态）。

## 事件类别

`EventKind` 把真实事件映射为五类受契约约束的语义事件加一类「其它」：

| kind | 含义 | 由契约保证的效果 |
|---|---|---|
| `authenticate` | 认证事件，建立通道 ↔ 主体绑定 | 记录该通道的绑定与凭证；清空该通道旧令牌 |
| `call` | 已认证调用；可携带 bearer token | 携带令牌时按配置校验语境并记录一次性 nonce/序号 |
| `delegateCall` | 代表他人行事 | 必须显式授权；记录「代表行为」日志 |
| `replay` | 重放尝试（重发旧令牌） | 恒等迁移：不产生新效果 |
| `grant` | 主体为自己签发显式授权 | 追加授权记录（不可撤回，单调） |
| `other` | 与安全状态无关的其它事件 | 不改变任何被投影的安全状态 |

「拒绝」类行为不建模为迁移：被机制拒绝的尝试没有后继状态；重放则显式建模为
恒等迁移，以便「重放不产生新效果」成为可达状态上的性质而不是模型外的断言。
-/

namespace SecarchTrustBoundary

/-! ## 一、抽象标识符 -/

/-- 主体标识（认证后的身份）。实现绑定由适配器完成。 -/
abbrev Principal : Type := String

/-- 通道 / 会话标识。信任边界在本模型中表现为「通道」这一身份语境载体。 -/
abbrev Channel : Type := String

/-- 一次性随机数（nonce）标识。 -/
abbrev Nonce : Type := String

/-- 动作标识（受保护资源 + 操作的抽象）。 -/
abbrev Action : Type := String

/-- 密码算法标识。算法是**配置值**而不是硬编码常量（算法敏捷性）。 -/
abbrev Alg : Type := String

/-- 通道绑定凭证：主体 `subject` 只在通道 `channel` 上有效。 -/
structure Credential where
  /-- 凭证认证出的主体。 -/
  subject : Principal
  /-- 凭证被签发绑定到的通道；跨通道复用即违反通道绑定。 -/
  channel : Channel
  deriving Repr, DecidableEq

/-- 持有型令牌（bearer token）的抽象。 -/
structure Token where
  /-- 令牌签发者。 -/
  issuer : Principal
  /-- 令牌受众。 -/
  audience : Principal
  /-- 令牌主体（被断言的身份）。 -/
  subject : Principal
  /-- 签名/校验算法标识（配置项，不是硬编码常量）。 -/
  alg : Alg
  /-- 一次性随机数：同一 nonce 的令牌只能被接受一次。 -/
  nonce : Nonce
  /-- 主体视角的单调序号：接受时要求等于当前期望序号。 -/
  seq : Nat
  /-- 已颁发时长（抽象时钟单位）；必须不超过配置的 `maxTokenAge`。 -/
  age : Nat
  deriving Repr, DecidableEq

/-- 受机制契约约束的事件类别。 -/
inductive EventKind where
  /-- 认证事件：建立通道 ↔ 主体绑定。 -/
  | authenticate
  /-- 已认证调用事件（可携带 bearer token）。 -/
  | call
  /-- 代表他人行事的调用事件。 -/
  | delegateCall
  /-- 重放尝试（旧令牌/旧凭证重发）。 -/
  | replay
  /-- 主体为自己签发显式授权。 -/
  | grant
  /-- 与安全状态无关的其它事件。 -/
  | other
  deriving Repr, DecidableEq

/-! ## 二、配置 -/

/-- 信任边界配置。字段全部是**配置项**，更换值不需要改机制代码：
`issuer`/`audience` 定义令牌语境，`allowedAlgs` 是允许算法集合，
`selectedAlg` 是当前选定算法，`maxTokenAge` 是令牌有效期上限。 -/
structure Config where
  /-- 期望的令牌签发者。 -/
  issuer : Principal
  /-- 期望的令牌受众（本信任边界的资源服务）。 -/
  audience : Principal
  /-- 允许的签名/校验算法集合（算法敏捷性的配置面）。 -/
  allowedAlgs : List Alg
  /-- 当前选定的算法；必须属于 `allowedAlgs`。 -/
  selectedAlg : Alg
  /-- 令牌最大有效期（抽象时钟单位）。 -/
  maxTokenAge : Nat
  deriving Repr, DecidableEq

/-! ## 三、机制模型 -/

/-- 信任边界机制。`State`/`Event`/`init`/`step` 是 SPEC §5.1 固定四符号；
其余字段是本线的语义投影，适配器负责把真实机制的事件与状态映射到这些投影。 -/
structure Mechanism where
  /-- 抽象状态。 -/
  State : Type
  /-- 抽象事件。 -/
  Event : Type
  /-- 初始谓词。 -/
  init : State → Prop
  /-- 迁移关系。 -/
  step : State → Event → State → Prop
  /-- 事件类别投影。 -/
  kind : Event → EventKind
  /-- 事件携带的调用方凭证（若有）。 -/
  caller : Event → Option Credential
  /-- 事件发生的通道 / 会话（若有）。 -/
  channel : Event → Option Channel
  /-- 事件携带的 bearer token（若有）。 -/
  token : Event → Option Token
  /-- 事件声明的主体身份（凭证/令牌断言的身份）。 -/
  claimedIdentity : Event → Option Principal
  /-- 机制解析后绑定到通道的主体身份（经校验后的身份）。 -/
  boundIdentity : Event → Option Principal
  /-- 代表他人行事时的被代表主体（若有）。 -/
  onBehalfOf : Event → Option Principal
  /-- 事件对应的动作（若有）。 -/
  action : Event → Option Action
  /-- 状态投影：通道当前绑定的主体。 -/
  chanBound : State → Channel → Option Principal
  /-- 状态投影：通道当前绑定所依据的凭证。 -/
  chanCred : State → Channel → Option Credential
  /-- 状态投影：通道上当前生效的令牌。 -/
  tokenOn : State → Channel → Option Token
  /-- 状态投影：nonce 是否已被消费。 -/
  seenNonce : State → Nonce → Prop
  /-- 状态投影：主体视角的期望序号下界（已接受最大序号 + 1）。 -/
  seqNo : State → Principal → Nat
  /-- 状态投影：显式授权关系「actor 代表 target 执行 act」。 -/
  authorizedFor : State → Principal → Principal → Action → Prop
  /-- 状态投影：代表行为日志「actor 代表 target 执行过 act」。 -/
  actedFor : State → Principal → Principal → Action → Prop
  /-- 令牌语境校验函数：配置 + 令牌 → 是否接受。 -/
  checkToken : Config → Token → Bool

/-- 事件是否为「携带令牌的 call」。 -/
def IsTokenCall (M : Mechanism) (e : M.Event) : Prop :=
  M.kind e = .call ∧ ∃ tok, M.token e = some tok

/-- 威胁闭包：威胁模型 `tm` 中的攻击迁移的并。条目定理的结论以此关系为迁移系统，
把「模型内归纳」扩展到「威胁模型攻击可达」。 -/
def AttackClosure (M : Mechanism)
    (tm : List (SecarchCore.ThreatVector M.State M.Event)) :
    M.State → M.Event → M.State → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'

/-! ## 四、机制语义契约（未证，适配器登记） -/

/-- 初始状态为空：无绑定、无令牌、无已消费 nonce、序号为 0、无代表行为日志。
（授权关系可以预置：授权是显式配置，不算「已发生的行为」。） -/
def InitEmpty (M : Mechanism) : Prop :=
  ∀ s, M.init s →
    (∀ c, M.chanBound s c = none) ∧
    (∀ c, M.chanCred s c = none) ∧
    (∀ c, M.tokenOn s c = none) ∧
    (∀ n, ¬ M.seenNonce s n) ∧
    (∀ p, M.seqNo s p = 0) ∧
    (∀ a b act, ¬ M.actedFor s a b act)

/-- 认证事件契约：只接受与本通道绑定的凭证；绑定该通道、清空该通道旧令牌；
其它通道与其它安全状态不变。 -/
def AuthStep (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e = .authenticate →
    ∃ c cred p,
      M.channel e = some c ∧
      M.caller e = some cred ∧
      M.claimedIdentity e = some p ∧
      M.boundIdentity e = some p ∧
      cred.subject = p ∧
      cred.channel = c ∧
      M.chanBound s' c = some p ∧
      M.chanCred s' c = some cred ∧
      (∀ c', c' ≠ c → M.chanBound s' c' = M.chanBound s c' ∧
                       M.chanCred s' c' = M.chanCred s c') ∧
      M.tokenOn s' c = none ∧
      (∀ c', c' ≠ c → M.tokenOn s' c' = M.tokenOn s c') ∧
      (∀ n, M.seenNonce s' n ↔ M.seenNonce s n) ∧
      (∀ p', M.seqNo s' p' = M.seqNo s p')

/-- 非认证事件不改变通道 ↔ 主体/凭证绑定。 -/
def BindFrame (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e ≠ .authenticate →
    (∀ c, M.chanBound s' c = M.chanBound s c) ∧
    (∀ c, M.chanCred s' c = M.chanCred s c)

/-- 携带令牌的 call 事件契约：调用方必须在通道上已认证且主体一致；令牌必须通过
配置语境校验、主体与调用方一致、nonce 未消费、序号等于期望值；接受后记录令牌、
消费 nonce、推进序号；空闲通道的令牌状态与其它安全状态不变。 -/
def TokenAcceptStep (M : Mechanism) (cfg : Config) : Prop :=
  ∀ s e s' (tok : Token), M.step s e s' → M.kind e = .call → M.token e = some tok →
    ∃ c cred,
      M.channel e = some c ∧
      M.caller e = some cred ∧
      M.chanBound s c = some cred.subject ∧
      M.checkToken cfg tok = true ∧
      tok.subject = cred.subject ∧
      ¬ M.seenNonce s tok.nonce ∧
      M.seqNo s tok.subject = tok.seq ∧
      M.tokenOn s' c = some tok ∧
      (∀ c', c' ≠ c → M.tokenOn s' c' = M.tokenOn s c') ∧
      (∀ n, M.seenNonce s' n ↔ (n = tok.nonce ∨ M.seenNonce s n)) ∧
      (∀ p, M.seqNo s' p = if p = tok.subject then tok.seq + 1 else M.seqNo s p)

/-- 非认证、非令牌接受的迁移不改变令牌状态（认证会改写通道绑定并清空该通道令牌）。 -/
def TokenFrame (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e ≠ .authenticate → ¬ IsTokenCall M e →
    ∀ c, M.tokenOn s' c = M.tokenOn s c

/-- 一次性 nonce 与序号只增不减：已消费的 nonce 不会被「复原」，序号不会回退。 -/
def MonotoneState (M : Mechanism) : Prop :=
  (∀ s e s', M.step s e s' → ∀ n, M.seenNonce s n → M.seenNonce s' n) ∧
  (∀ s e s', M.step s e s' → ∀ p, M.seqNo s p ≤ M.seqNo s' p)

/-- 重放事件的契约：恒等迁移，不产生新效果。 -/
def ReplayStep (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e = .replay → s' = s

/-- 代表调用契约：调用方必须已在该通道认证；被代表主体 = 调用方本人，或状态中
存在显式授权；接受后追加代表行为日志；其余安全状态不变。 -/
def DelegateStep (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e = .delegateCall →
    ∃ c cred b act,
      M.channel e = some c ∧
      M.caller e = some cred ∧
      M.chanBound s c = some cred.subject ∧
      M.onBehalfOf e = some b ∧
      M.action e = some act ∧
      (cred.subject = b ∨ M.authorizedFor s cred.subject b act) ∧
      M.actedFor s' cred.subject b act ∧
      (∀ a b' act', M.actedFor s' a b' act' ↔
        ((a = cred.subject ∧ b' = b ∧ act' = act) ∨ M.actedFor s a b' act')) ∧
      (∀ c, M.chanBound s' c = M.chanBound s c) ∧
      (∀ c, M.tokenOn s' c = M.tokenOn s c) ∧
      (∀ n, M.seenNonce s' n ↔ M.seenNonce s n) ∧
      (∀ p, M.seqNo s' p = M.seqNo s p)

/-- 授权事件契约：主体只能为自己签发显式授权（把自己授权给他人代表）；
授权只能追加、不能撤回。 -/
def GrantStep (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e = .grant →
    ∃ c cred b act,
      M.channel e = some c ∧
      M.caller e = some cred ∧
      M.chanBound s c = some cred.subject ∧
      M.onBehalfOf e = some b ∧
      M.action e = some act ∧
      cred.subject = b ∧
      M.authorizedFor s' cred.subject b act ∧
      (∀ a b' act', M.authorizedFor s a b' act' → M.authorizedFor s' a b' act') ∧
      (∀ c, M.chanBound s' c = M.chanBound s c) ∧
      (∀ c, M.tokenOn s' c = M.tokenOn s c) ∧
      (∀ n, M.seenNonce s' n ↔ M.seenNonce s n) ∧
      (∀ p, M.seqNo s' p = M.seqNo s p) ∧
      (∀ a b' act', M.actedFor s' a b' act' ↔ M.actedFor s a b' act')

/-- 其它事件契约：不改变任何被投影的安全状态。 -/
def OtherStep (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e = .other →
    (∀ c, M.chanBound s' c = M.chanBound s c) ∧
    (∀ c, M.chanCred s' c = M.chanCred s c) ∧
    (∀ c, M.tokenOn s' c = M.tokenOn s c) ∧
    (∀ n, M.seenNonce s' n ↔ M.seenNonce s n) ∧
    (∀ p, M.seqNo s' p = M.seqNo s p) ∧
    (∀ a b act, M.actedFor s' a b act ↔ M.actedFor s a b act)

/-- 日志追加性：授权关系与代表行为日志只增不减（审计/授权不可被后续事件抹除）。 -/
def LogFrame (M : Mechanism) : Prop :=
  (∀ s e s', M.step s e s' → ∀ a b act,
      M.authorizedFor s a b act → M.authorizedFor s' a b act) ∧
  (∀ s e s', M.step s e s' → ∀ a b act,
      M.actedFor s a b act → M.actedFor s' a b act)

/-- 代表行为日志只由 `delegateCall` 迁移产生，其它迁移不改变它。 -/
def ActedFrame (M : Mechanism) : Prop :=
  ∀ s e s', M.step s e s' → M.kind e ≠ .delegateCall →
    ∀ a b act, M.actedFor s' a b act ↔ M.actedFor s a b act

/-- `MechanismCorrect` 的合取体。 -/
structure MechanismClauses (M : Mechanism) (cfg : Config) : Prop where
  /-- 初始状态为空。 -/
  initEmpty : InitEmpty M
  /-- 认证事件只建立通道绑定。 -/
  authStep : AuthStep M
  /-- 非认证事件不改绑定。 -/
  bindFrame : BindFrame M
  /-- 令牌接受事件按语境校验并推进一次性状态。 -/
  tokenAccept : TokenAcceptStep M cfg
  /-- 其它事件不改令牌状态。 -/
  tokenFrame : TokenFrame M
  /-- nonce 与序号单调。 -/
  monotone : MonotoneState M
  /-- 重放是恒等迁移。 -/
  replayStep : ReplayStep M
  /-- 代表调用需要显式授权。 -/
  delegateStep : DelegateStep M
  /-- 授权只能自我签发并追加。 -/
  grantStep : GrantStep M
  /-- 其它事件不改安全状态。 -/
  otherStep : OtherStep M
  /-- 日志追加性。 -/
  logFrame : LogFrame M
  /-- 代表行为日志只由代表调用产生。 -/
  actedFrame : ActedFrame M

/-- **机制语义契约**（SPEC §5.1 固定符号）：现实机制行为落在抽象模型内。
本前提**不证**，由适配器登记为 `Premise`（kind = mechanism）；本包
`Model.lean` 给出一个满足该契约的参考机制，`Companions.lean` 用它证明前提可满足。 -/
def MechanismCorrect (M : Mechanism) (cfg : Config) : Prop :=
  MechanismClauses M cfg

/-! ## 五、配置匹配（可证） -/

/-- `ConfigMatches` 的合取体：配置内部一致 + 机制的令牌校验函数与配置语义一致。 -/
structure ConfigMatchesSpec (M : Mechanism) (cfg : Config) : Prop where
  /-- 算法敏捷性：选定算法必须落在允许集合内。 -/
  selectedAlg_mem : cfg.selectedAlg ∈ cfg.allowedAlgs
  /-- issuer 与 audience 是两个不同的信任方。 -/
  distinct_parties : cfg.issuer ≠ cfg.audience
  /-- 有效期上限必须为正（禁用永不过期令牌）。 -/
  positive_lifetime : cfg.maxTokenAge > 0
  /-- 机制的令牌校验函数恰好实现「issuer/audience/算法/有效期」四项语境检查。 -/
  checkToken_iff : ∀ tok : Token,
    M.checkToken cfg tok = true ↔
      (tok.issuer = cfg.issuer ∧
       tok.audience = cfg.audience ∧
       tok.alg = cfg.selectedAlg ∧
       tok.age ≤ cfg.maxTokenAge)

/-- **配置匹配**（SPEC §5.1 固定符号）：配置快照与模型前提一致。可由适配器证明，
是理论包定理的第二个前提（`hCfg`）。 -/
def ConfigMatches (M : Mechanism) (cfg : Config) : Prop :=
  ConfigMatchesSpec M cfg

end SecarchTrustBoundary