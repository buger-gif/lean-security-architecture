/-
  MCP 委托授权边界的判定模型（L2：抽象模型 + 机器检查，不是实现级 refinement）。

  来源与抽象：
  * MCP 规范（2025-06-18）：OAuth 2.1 授权、token 必须带 audience 绑定、
    Server 不得把收到的 token 原样转发给下游。
  * 企业 MCP Hub 的参考架构：员工 → Agent → MCP Hub → GitHub / 业务库 / 工单
    三类 MCP Server；Server 代表员工向外部 API 行事。

  本文件只抽象“一次 MCP 工具调用是否被允许”的判定，不建模 OAuth 协议细节、
  日志与 SIEM、出口网关实现、以及人类确认 UI 的行为；这些由
  ../assumptions.md 的假设账本与 ../proof-certificate.md §12 的残余风险承担。
  模型是 L2，不得当作系统安全的证明；见 ../proof-certificate.md §1。
-/

namespace Mcp

/-- 下游工具调用会产生的副作用能力（请求方向）。 -/
inductive Capability
  | readRepo   -- 只读代码仓库/issue
  | writeRepo  -- 写代码仓库（push、合并 PR、改 CI）
  | readDb     -- 只读业务库
  | writeDb    -- 写业务库（改数据、跑迁移）
  | adminTool  -- 管理类工具（邀请成员、改权限、删除资源）
deriving DecidableEq, Repr

/-- 一次委托：员工被显式授予的能力集合。布尔位显式展开，便于 kernel 判定。 -/
structure Grant where
  readRepo : Bool
  writeRepo : Bool
  readDb : Bool
  writeDb : Bool
  adminTool : Bool
deriving DecidableEq, Repr

/-- MCP 工具调用请求中与授权边界相关的字段（从 token 与 tool 参数提取）。 -/
structure Request where
  subject : Nat       -- token 的 sub：员工 id
  grantOwner : Nat    -- grant 归属的员工 id
  audience : Nat      -- token 的 aud：签发时绑定的 MCP Server 身份
  receiver : Nat      -- 实际接收并执行该 token 的 Server 身份
  effect : Capability -- 工具调用实际产生的副作用能力
  delegated : Bool    -- 是否来自上游 Server 的转发（token passthrough）
  depth : Nat         -- 委托链长度（0 = 员工直连 Hub）
deriving DecidableEq, Repr

/-- Hub 策略：按员工下发 grant、允许的最大委托深度。 -/
structure Policy where
  grantOf : Nat → Grant
  maxDepth : Nat

/-- 判定结果。 -/
inductive Decision
  | allow
  | deny
deriving DecidableEq, Repr

/-- grant 是否覆盖某项能力。 -/
def permitted (g : Grant) : Capability → Bool
  | .readRepo => g.readRepo
  | .writeRepo => g.writeRepo
  | .readDb => g.readDb
  | .writeDb => g.writeDb
  | .adminTool => g.adminTool

/-- 判定核心。四道门全部通过才 Allow：
    ① 用户绑定（confused deputy 门）：sub 必须等于 grant 归属；
    ② audience 绑定（委托链门）：token 的 aud 必须等于实际接收方；
    ③ 拒绝转发（passthrough 门）：delegated 必须为 false；
    ④ 能力边界（capability 门）：副作用能力必须在 grant 内，且深度不超限。 -/
def check (p : Policy) (r : Request) : Decision :=
  if r.subject = r.grantOwner then
    if r.audience = r.receiver then
      if r.delegated then .deny
      else if r.depth ≤ p.maxDepth then
        if permitted (p.grantOf r.subject) r.effect then .allow else .deny
      else .deny
    else .deny
  else .deny

/-! ## 具体取值：用于可判定（`by decide`）的具体用例 -/

def emptyGrant : Grant := ⟨false, false, false, false, false⟩

def readOnlyGrant : Grant := ⟨true, false, true, false, false⟩

def opsGrant : Grant := ⟨true, true, true, true, false⟩

def alice : Nat := 7
def bob : Nat := 8
def githubServer : Nat := 101
def dbServer : Nat := 102

def emptyPolicy : Policy := { grantOf := fun _ => emptyGrant, maxDepth := 0 }

def readOnlyPolicy : Policy :=
  { grantOf := fun u => if u = alice then readOnlyGrant else emptyGrant, maxDepth := 1 }

def opsPolicy : Policy :=
  { grantOf := fun u => if u = alice then opsGrant else emptyGrant, maxDepth := 1 }

def readRequest : Request :=
  { subject := alice, grantOwner := alice, audience := githubServer,
    receiver := githubServer, effect := .readRepo, delegated := false, depth := 0 }

def writeRequest : Request :=
  { subject := alice, grantOwner := alice, audience := githubServer,
    receiver := githubServer, effect := .writeRepo, delegated := false, depth := 0 }

end Mcp