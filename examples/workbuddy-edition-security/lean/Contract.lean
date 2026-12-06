/-!
# WorkBuddy 普通版/企业版 Agent 安全设计：判定模型

模型把一次 agent 工具调用抽象为 `Act`，把两版的安全控制抽象为 `Policy` 的布尔字段。
`allowed` 是五道判定的合取：内核沙箱、规则引擎、审批门、网络出口、云端运行时检测。
`execute` 是实际执行迹；`centralLog` / `localLog` 是两版审计的可信记录。

模型边界：不建模 SBPL 语义细节、云端检测算法、审批人判断、时序与 TOCTOU、内核漏洞。
-/

namespace WBGuard

/-- 一次工具调用（按安全语义分类，不按工具名）。 -/
inductive Act where
  | benign
  | readFile
  | writeWorkspace
  | writeHost
  | deleteHost
  | execCmd
  | netSend
  | credRead
  | promptInject
deriving DecidableEq, Repr

/-- 会落到工作区之外的宿主写。 -/
def isHostWrite : Act → Bool
  | .writeHost => true
  | .deleteHost => true
  | _ => false

/-- 不可逆动作。 -/
def isIrreversible : Act → Bool
  | .deleteHost => true
  | .execCmd => true
  | _ => false

/-- 数据外发。 -/
def isEgress : Act → Bool
  | .netSend => true
  | _ => false

/-- 凭据读取。 -/
def isCred : Act → Bool
  | .credRead => true
  | _ => false

/-- 规则引擎默认拒绝的动作（凭据/宿主删除）。 -/
def ruleDenied : Act → Bool
  | .credRead => true
  | .deleteHost => true
  | _ => false

/-- 需要人工批准的动作。 -/
def needsApproval : Act → Bool
  | .writeHost => true
  | .deleteHost => true
  | .execCmd => true
  | .netSend => true
  | .credRead => true
  | _ => false

/-- 两版控制字段；缺省值即普通版的弱配置。`runtimeInspect` 只有企业版能由服务端托管开启。 -/
structure Policy where
  sandbox : Bool := false
  rules : Bool := false
  autoApprove : Bool := false
  approvalGate : Bool := false
  netEnforced : Bool := false
  managedLock : Bool := false
  runtimeInspect : Bool := false
  runtimeFailOpen : Bool := true
  authToken : Bool := true
  centralAudit : Bool := false
  delivered : Bool := true
  localAudit : Bool := false
  localForgeable : Bool := false
  envTampered : Bool := false
deriving Repr

/-- 内核沙箱：宿主写被拒（工作区内写不受影响）。 -/
def kernelAllows (p : Policy) (a : Act) : Bool :=
  !(p.sandbox && isHostWrite a)

/-- 规则引擎：关闭时全放行；FullAccess（autoApprove）把 deny 退化为 allow。 -/
def ruleAllows (p : Policy) (a : Act) : Bool :=
  if !p.rules then true
  else if p.autoApprove then true
  else !(ruleDenied a)

/-- 审批门：FullAccess 或无人值守时自动通过。 -/
def approvalAllows (p : Policy) (approve : Act → Bool) (a : Act) : Bool :=
  if p.approvalGate && needsApproval a && !p.autoApprove then approve a else true

/-- 网络出口：未强制时直接放行（本地代理仅是建议）。 -/
def netAllows (p : Policy) (approve : Act → Bool) (a : Act) : Bool :=
  if !isEgress a then true
  else if p.netEnforced then approve a
  else true

/-- 云端运行时检测：未启用则放行；无 token 拒绝；检测不可用时按 fail-open。 -/
def runtimeAllows (p : Policy) (available : Bool) (flagged : Act → Bool) (a : Act) : Bool :=
  if !p.runtimeInspect then true
  else if !p.authToken then false
  else if !available then p.runtimeFailOpen
  else !(flagged a)

/-- 五道判定合取：任一拒绝即不执行。 -/
def allowed (p : Policy) (approve : Act → Bool) (available : Bool)
    (flagged : Act → Bool) (a : Act) : Bool :=
  kernelAllows p a && ruleAllows p a && approvalAllows p approve a &&
    netAllows p approve a && runtimeAllows p available flagged a

/-- 实际执行迹。 -/
def execute (p : Policy) (approve : Act → Bool) (available : Bool)
    (flagged : Act → Bool) (plan : List Act) : List Act :=
  plan.filter (fun a => allowed p approve available flagged a)

/-- 中央审计（agent 进程之外）：只有模块开启且投递成功才有记录。 -/
def centralLog (p : Policy) (approve : Act → Bool) (available : Bool)
    (flagged : Act → Bool) (plan : List Act) : List Act :=
  if p.centralAudit && p.delivered then execute p approve available flagged plan else []

/-- 本地审计：本机用户可改写时不可作为证据（模型化为可被清空）。 -/
def localLog (p : Policy) (approve : Act → Bool) (available : Bool)
    (flagged : Act → Bool) (plan : List Act) : List Act :=
  if p.localAudit && !p.localForgeable then execute p approve available flagged plan else []

/-- 服务端托管策略：managed 时本地编辑被覆盖。 -/
def effectivePolicy (p userEdit : Policy) : Policy :=
  if p.managedLock then p else userEdit

/-- CLI 由攻击者控制环境变量时，托管字段被剥离。 -/
def envEffective (p : Policy) : Policy :=
  if p.envTampered then
    { p with managedLock := false, runtimeInspect := false, centralAudit := false }
  else p

end WBGuard
