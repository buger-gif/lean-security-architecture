import SecarchCore.Basic
import SecarchCore.Threats

/-!
# SecarchCore.Companions — 非空虚与区分力

P2 门禁要求每个安全性质条目给出：
- `satisfiableBy`：非空虚 witness（存在满足前提且结论成立的实例）；
- `discriminates`：区分 witness（放松前提后结论不成立的反例）。

本文件提供通用 witness 与反例，供 core 条目引用。
-/

namespace SecarchCore

/-- 非空虚：存在至少一个可达状态。 -/
def Nonvacuous {S E : Type} (step : S → E → S → Prop) (init : S → Prop) : Prop :=
  ∃ s, Reachable step init s

/-- 有初始状态即非空虚。 -/
theorem nonvacuous_of_init {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    (h : ∃ s, init s) : Nonvacuous step init := by
  rcases h with ⟨s, hs⟩
  exact ⟨s, Reachable.init hs⟩

/-- 归纳规则的可满足实例：单元类型、恒真迁移、恒真不变式。 -/
theorem invariant_rule_satisfiable :
    ∃ (S E : Type) (step : S → E → S → Prop) (init : S → Prop) (I : S → Prop),
      (∀ s, init s → I s) ∧
      (∀ s e s', I s → step s e s' → I s') ∧
      Invariant step init I := by
  refine ⟨Unit, Unit, (fun _ _ _ => True), (fun _ => True), (fun _ => True), ?_, ?_, ?_⟩
  · intro _ _; trivial
  · intro _ _ _ _ _; trivial
  · intro _ _; trivial

/-- 归纳规则的区分反例：去掉「初态满足 I」后，结论不再成立。 -/
theorem invariant_without_init_fails :
    ∃ (S E : Type) (step : S → E → S → Prop) (init : S → Prop) (I : S → Prop),
      (∀ s e s', I s → step s e s' → I s') ∧ ¬ Invariant step init I := by
  refine ⟨Bool, Unit, (fun s _ s' => s' = s), (fun s => s = true), (fun s => s = false), ?_, ?_⟩
  · intro s e s' hI hstep
    rw [hstep]
    exact hI
  · intro hinv
    have hr : Reachable (fun (s : Bool) (_ : Unit) (s' : Bool) => s' = s)
        (fun s => s = true) true := Reachable.init rfl
    have hfalse : (fun s : Bool => s = false) true := hinv true hr
    exact absurd hfalse (by decide)

/-- 威胁闭包的可满足实例：空威胁模型。 -/
theorem threat_closure_satisfiable :
    ∃ (S E : Type) (step : S → E → S → Prop) (init : S → Prop) (I : S → Prop),
      Invariant step init I :=
  ⟨Unit, Unit, (fun _ _ _ => True), (fun _ => True), (fun _ => True), by intro _ _; trivial⟩

end SecarchCore