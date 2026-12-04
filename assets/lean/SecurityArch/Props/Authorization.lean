import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 授权策略的不变式

对应 Cedar 的两条核心语义：deny-overrides 与 default-deny。
这里用最小的 String 策略演示，后续可替换为 Cedar 的正式语义。
-/

structure Policy where
  permit : List String
  forbid : List String
deriving Repr, DecidableEq

/-- 决策：forbid 优先；未显式 permit 则拒绝。 -/
def decide (pol : Policy) (action : String) : Bool :=
  if action ∈ pol.forbid then false
  else if action ∈ pol.permit then true
  else false

theorem forbid_overrides (pol : Policy) (a : String) (h : a ∈ pol.forbid) :
    decide pol a = false := by
  simp [decide, h]

theorem default_deny (pol : Policy) (a : String)
    (hp : a ∉ pol.permit) (hf : a ∉ pol.forbid) :
    decide pol a = false := by
  simp [decide, hp, hf]

theorem permit_allows (pol : Policy) (a : String)
    (hp : a ∈ pol.permit) (hf : a ∉ pol.forbid) :
    decide pol a = true := by
  simp [decide, hp, hf]

end SecurityArch
