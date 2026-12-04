import SecarchCore.Standard

/-!
# SecarchCore.Basic — 通用迁移系统

所有安全定理包的公共语言：
- `Reachable`：初始状态的可达闭包；
- `Invariant`：所有可达状态满足不变式；
- 归纳规则：初态成立 + 单步保持 ⇒ 可达状态保持。
-/

namespace SecarchCore

/-- 迁移系统：任意状态类型 `S`、事件类型 `E`、初始谓词 `init`、迁移关系 `step`。 -/
structure TransitionSystem where
  State : Type
  Event : Type
  init : State → Prop
  step : State → Event → State → Prop

/-- 从 `init` 出发经有限步 `step` 可达。 -/
inductive Reachable {S E : Type} (step : S → E → S → Prop) (init : S → Prop) : S → Prop where
  | init {s : S} : init s → Reachable step init s
  | step {s : S} {e : E} {s' : S} : Reachable step init s → step s e s' → Reachable step init s'

/-- 不变式：所有可达状态都满足 `I`。 -/
def Invariant {S E : Type} (step : S → E → S → Prop) (init : S → Prop) (I : S → Prop) : Prop :=
  ∀ s, Reachable step init s → I s

/-- 初态可达。 -/
theorem reachable_init {S E : Type} {step : S → E → S → Prop} {init : S → Prop} {s : S}
    (h : init s) : Reachable step init s :=
  Reachable.init h

/-- 可达状态经一步仍然可达。 -/
theorem reachable_step {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    {s : S} {e : E} {s' : S}
    (hr : Reachable step init s) (h : step s e s') : Reachable step init s' :=
  Reachable.step hr h

/-- 归纳规则：初态满足 `I`，且 `step` 保持 `I`，则 `I` 是不变式。 -/
theorem invariant_of_init_and_step {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    {I : S → Prop}
    (hInit : ∀ s, init s → I s)
    (hStep : ∀ s e s', I s → step s e s' → I s') : Invariant step init I := by
  intro s hs
  induction hs with
  | init h => exact hInit _ h
  | step _ hstep ih => exact hStep _ _ _ ih hstep

/-- 不变式消去：从任意可达状态回到 `I`。 -/
theorem invariant_elim {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    {I : S → Prop} (hI : Invariant step init I) {s : S} (hinit : init s) : I s :=
  hI s (Reachable.init hinit)

end SecarchCore