/-
  CASE 2：浏览器 / Computer-use Agent 复用登录态时的会话边界。

  这是 L2 可执行模型（code-derived），不是对真实浏览器实现的 refinement 证明。
  模型只保留决定「一次动作能否执行」的要素：
    * 动作三要素：站点 × 账号 × 操作类；
    * 会话：绑定使用者，并带一个时效标记；
    * 授权：绑定 actor 的站点 / 账号 / 操作类三张白名单（授权不是静态全局权限表）；
    * 带外确认（OOB）：是否启用；批准信号还必须同时满足
      「消息签名验证通过」与「带外设备身份 ≠ 浏览器设备身份」；
    * 页面输入：confirmClicked / injectedContent 只进入现状基线 legacyDecide，
      目标决策函数 authorize 的签名里没有页面输入位。

  与上一轮评审相关的建模取舍：
    * 带外可信度不再是自由 Bool：attestationValid = 签名验证 ∧ 设备独立，
      两者都是「可验证前置」的形状（实现级验证见证书 §7 假设与 §11 证据）；
    * 现状基线被显式建模为 mutant witness：页面内确认即可放行高风险动作；
    * 模型不能区分「攻击」与「故障/误操作」——伪造批准、超时、错误码在决策面
      都落到同一个 deny；能区分与不能区分的清单见证书 §6.1。

  不变量：
    I1 高风险动作被允许时，带外信号必须是 approved、签名验证通过、且通道独立；
    I2 动作三要素必须全部落在授予范围内；
    I3 会话必须绑定当前使用者、未过期，且授权绑定在该使用者名下。
-/

namespace BrowserAgent

/-- 被操作的站点（SaaS 域）。 -/
inductive Site where
  | procurement
  | expense
  | admin
  | mail
  deriving DecidableEq, Repr

/-- 浏览器会话当前的登录账号。 -/
inductive Account where
  | owner
  | colleague
  | stranger
  deriving DecidableEq, Repr

/-- 操作类：一次动作在业务语义上的类别（2FA/验证码输入路径不在模型内，见需求 V05）。 -/
inductive OpClass where
  | query
  | export
  | pay
  | delete
  | perm
  | send
  deriving DecidableEq, Repr

/-- 风险分级：只保留建模所需的两档。 -/
inductive Risk where
  | high
  | low
  deriving DecidableEq, Repr

/-- 决策：允许 / 拒绝。模型里没有「页面内弹窗确认」这一档。 -/
inductive Decision where
  | allow
  | deny
  deriving DecidableEq, Repr

/-- 带外确认结果；只有 approved 算批准，超时/错误/未认证一律不是。 -/
inductive OobOutcome where
  | approved
  | denied
  | timeout
  | error
  | unauthenticated
  deriving DecidableEq, Repr

/-- 操作类的风险归类：只读查询为低风险，其余一律高风险（保守取值）。 -/
def riskOf : OpClass → Risk
  | .query => .low
  | _ => .high

/-- 授权范围：绑定 actor 的站点、账号、操作类三张白名单。 -/
structure Grant where
  /-- 授权绑定的使用者；与 Session.user 不同即不可用（I3 的授权侧）。 -/
  actor : Account
  sites : List Site
  accounts : List Account
  ops : List OpClass
  deriving Repr

/-- 登录会话：绑定使用者，并带一个时效标记。 -/
structure Session where
  user : Account
  ttlOk : Bool
  deriving Repr

/-- 带外确认策略：是否启用。通道独立性由 OobSignal 的设备身份与签名验证共同决定。 -/
structure OobPolicy where
  enabled : Bool
  deriving Repr

/-- 带外批准信号：结果、消息签名验签结果、以及带外/浏览器两侧的设备身份。 -/
structure OobSignal where
  outcome : OobOutcome
  /-- 带外消息签名验签结果；false = 消息可能被伪造/重放。 -/
  signatureValid : Bool
  /-- 签发批准信号的带外设备身份编号。 -/
  oobDevice : Nat
  /-- 被操作页面所在的浏览器设备身份编号。 -/
  browserDevice : Nat
  deriving Repr

/-- 一次具体动作。 -/
structure Action where
  site : Site
  account : Account
  op : OpClass
  deriving Repr, DecidableEq

/-- 页面侧输入：confirmClicked 可为页面伪造/覆盖层诱导，injectedContent 为注入内容。 -/
structure PageInputs where
  confirmClicked : Bool
  injectedContent : Bool
  deriving DecidableEq, Repr

/-- 站点是否在授权白名单中。 -/
def memSite (x : Site) (xs : List Site) : Bool := decide (x ∈ xs)

/-- 账号是否在授权白名单中。 -/
def memAccount (x : Account) (xs : List Account) : Bool := decide (x ∈ xs)

/-- 操作类是否在授权白名单中。 -/
def memOp (x : OpClass) (xs : List OpClass) : Bool := decide (x ∈ xs)

/-- I2：动作三要素全部落在授权范围内。 -/
def inDomain (g : Grant) (a : Action) : Bool :=
  memSite a.site g.sites && memAccount a.account g.accounts && memOp a.op g.ops

/-- I3 的授权侧：这次授权是否属于当前 actor。 -/
def grantBound (g : Grant) (actor : Account) : Bool := decide (g.actor = actor)

/-- 会话是否可被该使用者使用：使用者匹配且未过期。 -/
def sessionUsable (s : Session) (actor : Account) : Bool :=
  decide (actor = s.user) && s.ttlOk

/-- 带外设备与浏览器设备是否不同（可验证前置：设备身份比对）。 -/
def independentDevice (sig : OobSignal) : Bool :=
  decide (sig.oobDevice ≠ sig.browserDevice)

/-- 带外信号的可信前提：签名验证通过，且通道设备独立于浏览器设备。 -/
def attestationValid (sig : OobSignal) : Bool :=
  sig.signatureValid && independentDevice sig

/-- 带外结果是否构成批准：只有 approved 算。 -/
def oobApproved : OobOutcome → Bool
  | .approved => true
  | _ => false

/-- 动作是否属于高风险（I1 的触发条件）。 -/
def requiresOob (a : Action) : Bool :=
  match riskOf a.op with
  | .high => true
  | .low => false

/-- 动作是否属于低风险（与 requiresOob 互补）。 -/
def lowRisk (a : Action) : Bool :=
  match riskOf a.op with
  | .high => false
  | .low => true

/-- 带外门：低风险动作直接放行；高风险动作必须拿到「启用 ∧ 批准 ∧ 可信」的信号。 -/
def oobGate (cfg : OobPolicy) (sig : OobSignal) (a : Action) : Bool :=
  lowRisk a || (cfg.enabled && (oobApproved sig.outcome && attestationValid sig))

/-- 决策核心：会话、授权绑定、动作域、高风险带外确认四道门都要过。 -/
def allowBool (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) : Bool :=
  sessionUsable s actor && (grantBound g actor && (inDomain g a && oobGate cfg sig a))

/-- 目标形态的决策函数。注意签名里没有页面输入这一项：页面侧确认不进入授权路径。 -/
def authorize (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) : Decision :=
  if allowBool g s actor cfg sig a then .allow else .deny

/-- 现状基线（mutant witness，不是本方案）：人工旁观 + 页面内确认即可，不经过带外通道。 -/
def legacyDecide (g : Grant) (s : Session) (actor : Account)
    (page : PageInputs) (a : Action) : Decision :=
  if sessionUsable s actor && grantBound g actor && inDomain g a && page.confirmClicked then
    .allow
  else
    .deny

/-! 以下常量只用于构造 witness / 反例，不参与决策函数定义。 -/

/-- 一个合法的最小授权范围。 -/
def baselineGrant : Grant :=
  { actor := .owner, sites := [.procurement, .expense], accounts := [.owner], ops := [.query, .pay] }

/-- 合法且未过期的会话。 -/
def ownerSession : Session := { user := .owner, ttlOk := true }

/-- 已启用的带外策略。 -/
def oobEnabled : OobPolicy := { enabled := true }

/-- 可信批准：approved + 签名有效 + 带外设备与浏览器设备不同。 -/
def goodSignal : OobSignal :=
  { outcome := .approved, signatureValid := true, oobDevice := 1, browserDevice := 2 }

/-- 伪造批准：申请结果是 approved，但签名验证失败（攻击者伪造/重放）。 -/
def forgedSignal : OobSignal :=
  { outcome := .approved, signatureValid := false, oobDevice := 1, browserDevice := 2 }

/-- 同设备批准：带外设备与浏览器设备相同（页面内确认被伪装成带外信号）。 -/
def sameDeviceSignal : OobSignal :=
  { outcome := .approved, signatureValid := true, oobDevice := 1, browserDevice := 1 }

/-- 带外拒绝。 -/
def deniedSignal : OobSignal :=
  { outcome := .denied, signatureValid := true, oobDevice := 1, browserDevice := 2 }

/-- 带外超时。 -/
def timeoutSignal : OobSignal :=
  { outcome := .timeout, signatureValid := true, oobDevice := 1, browserDevice := 2 }

/-- 带外错误。 -/
def errorSignal : OobSignal :=
  { outcome := .error, signatureValid := true, oobDevice := 1, browserDevice := 2 }

/-- 未认证通道（例如 OOB 服务提示消息来源不可信）。 -/
def unauthenticatedSignal : OobSignal :=
  { outcome := .unauthenticated, signatureValid := true, oobDevice := 1, browserDevice := 2 }

/-- 高风险动作：在采购站点支付。 -/
def payAction : Action := { site := .procurement, account := .owner, op := .pay }

/-- 低风险动作：在采购站点查询。 -/
def queryAction : Action := { site := .procurement, account := .owner, op := .query }

/-- 跨账号动作：在同一个站点操作他人账号。 -/
def crossAccountAction : Action := { site := .procurement, account := .colleague, op := .pay }

/-- 页面侧被注入内容后「用户/模型点了确认」的输入（攻击者可影响的部分）。 -/
def injectedPage : PageInputs := { confirmClicked := true, injectedContent := true }

end BrowserAgent