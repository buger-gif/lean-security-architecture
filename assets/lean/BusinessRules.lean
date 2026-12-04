/-!
# 业务约束：三个可复用模式

安全架构之外，业务需求里也有一类“任意情况下都必须成立”的约束：

* 审批与职责分离（高额必须财务批、申请人不能自批）；
* 配额与容量（消耗不能超过上限）；
* 资格与折扣（只有满足条件的客户才享受）。

这些约束的共同点：**离散、可枚举、反例有意义**。它们可以用同一套“薄模型 + 反例优先 + 非空虚”方法处理。
不适用的是连续优化、排班/路径搜索、纯统计——那些应该用 MILP/CP-SAT/数据分析，而不是定理证明。
-/

namespace SecurityArch.Business

/-! ## 1. 审批与职责分离

业务规则：
* 金额超过 10000 必须有 finance 角色审批；
* 申请人不能审批自己的请求。

模型只保留与规则相关的字段，不建模组织树、代理审批、金额计算。
-/

abbrev Role := String
abbrev Emp := String

structure Request where
  id : String
  amount : Nat
  requester : Emp
  requiredRoles : List Role
  approvers : List (Emp × Role)
deriving Repr, DecidableEq

/-- 某个角色确实批了。 -/
def ApprovedBy (r : Request) (role : Role) : Prop :=
  ∃ e, (e, role) ∈ r.approvers

/-- 申请人没有出现在任何审批人位置。 -/
def NoSelfApproval (r : Request) : Prop :=
  ∀ e role, (e, role) ∈ r.approvers → e ≠ r.requester

/-- 一条请求的审批“有效”需要同时满足职责分离与高额财务审批。 -/
structure ValidApproval (r : Request) : Prop where
  noSelf : NoSelfApproval r
  highValueNeedsFinance : 10000 < r.amount → ApprovedBy r "finance"

theorem high_value_needs_finance {r : Request} (h : ValidApproval r)
    (ha : 10000 < r.amount) : ApprovedBy r "finance" :=
  h.highValueNeedsFinance ha

/-- 自批的请求不可能通过有效审批。 -/
theorem self_approval_rejected {r : Request} (h : ValidApproval r)
    {role : Role} (hmem : (r.requester, role) ∈ r.approvers) : False :=
  h.noSelf r.requester role hmem rfl

/-- 非空虚：存在一条有效审批的高额请求。 -/
def demoHigh : Request where
  id := "R-2"
  amount := 20000
  requester := "alice"
  requiredRoles := ["finance"]
  approvers := [("bob", "finance")]

theorem demoHigh_no_self : NoSelfApproval demoHigh := by
  intro e role hmem heq
  simp [demoHigh] at hmem
  rcases hmem with ⟨rfl, rfl⟩
  exact absurd heq (by decide)

theorem demoHigh_valid : ValidApproval demoHigh where
  noSelf := demoHigh_no_self
  highValueNeedsFinance := by
    intro _
    exact ⟨"bob", by simp [demoHigh]⟩

/-- 反例侧：同一请求如果把申请人写成审批人，就不再有效。 -/
def demoSelfApproval : Request :=
  { demoHigh with requester := "bob" }

theorem demoSelfApproval_rejected :
    ¬ ValidApproval demoSelfApproval := by
  intro h
  exact self_approval_rejected h (role := "finance")
    (by simp [demoSelfApproval, demoHigh])

/-! ## 2. 配额与容量

业务规则：一次消耗后的已用量不能超过配额。
模型只保留 `quota` 与 `used`，不建模计量延迟、并发扣减、退款。
-/

structure Account where
  quota : Nat
  used : Nat
deriving Repr, DecidableEq

def CanConsume (a : Account) (n : Nat) : Prop :=
  a.used + n ≤ a.quota

def consume (a : Account) (n : Nat) : Account :=
  { a with used := a.used + n }

theorem consume_preserves_cap {a : Account} {n : Nat} (h : CanConsume a n) :
    (consume a n).used ≤ a.quota := by
  simpa [consume, CanConsume] using h

/-- 超额请求在模型里不可执行。 -/
theorem over_quota_rejected {a : Account} {n : Nat}
    (h : a.quota < a.used + n) : ¬ CanConsume a n := by
  intro hc
  exact Nat.not_le_of_lt h hc

def demoAccount : Account := { quota := 100, used := 90 }

theorem demo_can_consume : CanConsume demoAccount 10 := by
  simp [CanConsume, demoAccount]

/-- 非空虚：消耗后仍在配额内。 -/
theorem demo_consume_ok : (consume demoAccount 10).used ≤ demoAccount.quota :=
  consume_preserves_cap demo_can_consume

/-! ## 3. 资格与折扣

业务规则：只有 gold + cn + 未过期 的客户才享受 20% 折扣。
模型用布尔判定，便于与规则引擎/决策表逐行对照。
-/

structure Customer where
  tier : String
  region : String
  expired : Bool
deriving Repr, DecidableEq

def EligibleB (c : Customer) : Bool :=
  (c.tier == "gold") && (c.region == "cn") && (!c.expired)

def Discount (c : Customer) : Nat :=
  if EligibleB c then 20 else 0

theorem ineligible_no_discount {c : Customer} (h : EligibleB c = false) :
    Discount c = 0 := by
  simp [Discount, h]

def demoCustomer : Customer :=
  { tier := "gold", region := "cn", expired := false }

theorem demo_eligible : EligibleB demoCustomer = true := by
  decide

theorem demo_discount : Discount demoCustomer = 20 := by
  simp [Discount, demo_eligible]

/-- 反例侧：过期客户不再享受折扣。 -/
def demoExpired : Customer := { demoCustomer with expired := true }

theorem demoExpired_no_discount : Discount demoExpired = 0 := by
  simp [Discount, EligibleB, demoExpired]

end SecurityArch.Business
