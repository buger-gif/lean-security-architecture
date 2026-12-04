import SecurityArch.Basic.Step

namespace SecurityArch

/-- 从初始状态 s0 出发的可达状态。所有安全属性都相对于它陈述。 -/
inductive Reachable (s0 : State) : State → Prop
  | refl : Reachable s0 s0
  | step {s s' e} : Reachable s0 s → Step s e s' → Reachable s0 s'

end SecurityArch
