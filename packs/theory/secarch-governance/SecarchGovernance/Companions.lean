import SecarchGovernance.Model
import SecarchGovernance.Threats

/-!
# SecarchGovernance.Companions — 非空虚与区分力

* `bounded_reversible_satisfiable`：治理型不变式存在可达见证，模型非空虚；
* `bounded_discriminates`：去掉累计上限门后损失有界不再成立；
* `restorable_discriminates`：去掉撤销登记后可撤销性不再成立。
-/

namespace SecarchGovernance

/-- 参考迁移的一步：从零状态执行一次可撤销动作（成本 5）。 -/
theorem refStep_witness :
    refMechanism.step { spent := 0, history := [] } ⟨5, true⟩
      { spent := 5, history := [5] } := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  · change (5 : Nat) ≤ 10
    decide
  · change (0 : Nat) + 5 ≤ 100
    decide
  · change ({ spent := 5, history := [5] } : State) =
      ({ spent := 0 + 5, history := 5 :: [] } : State)
    rfl

/-- 非空虚：治理型不变式存在可达见证（消耗 5，单次限额 10、累计限额 100）。 -/
theorem bounded_reversible_satisfiable :
    ∃ s : State,
      SecarchCore.Reachable refMechanism.step refMechanism.init s ∧
        Governed refMechanism refConfig s := by
  refine ⟨{ spent := 5, history := [5] }, ?_, ?_⟩
  · exact SecarchCore.Reachable.step (SecarchCore.Reachable.init rfl) refStep_witness
  · constructor
    · change (5 : Nat) ≤ 100
      decide
    · refine ⟨1, ?_⟩
      change refUndo { spent := 5, history := [5] } = { spent := 0, history := [] }
      simp [refUndo]

/-- 不受累计上限门约束的迁移：直接记账，不检查累计上限。 -/
def ungovernedStep (s : State) (a : Action) (s' : State) : Prop :=
  s' = { spent := s.spent + a.cost, history := a.cost :: s.history }

/-- 区分力一：去掉累计上限门，损失有界不再成立（101 > 100）。 -/
theorem bounded_discriminates :
    ∃ (s : State) (a : Action) (s' : State),
      SecarchCore.Reachable ungovernedStep refInit s ∧ ungovernedStep s a s' ∧
        ¬ LossBounded refConfig s' := by
  refine ⟨{ spent := 0, history := [] }, ⟨101, false⟩,
    { spent := 101, history := [101] }, ?_, ?_, ?_⟩
  · exact SecarchCore.Reachable.init rfl
  · change ({ spent := 101, history := [101] } : State) =
      ({ spent := 0 + 101, history := 101 :: [] } : State)
    rfl
  · change ¬ (101 ≤ 100)
    decide

/-- 没有撤销能力的机制：undo 为空操作。 -/
def nonUndoableMechanism : Mechanism :=
  { init := refInit, step := refStep, undo := fun s => s }

/-- 无撤销机制的一步：仍满足限额门（成本 5）。 -/
theorem nonUndoableStep_witness :
    nonUndoableMechanism.step { spent := 0, history := [] } ⟨5, true⟩
      { spent := 5, history := [5] } := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  · change (5 : Nat) ≤ 10
    decide
  · change (0 : Nat) + 5 ≤ 100
    decide
  · change ({ spent := 5, history := [5] } : State) =
      ({ spent := 0 + 5, history := 5 :: [] } : State)
    rfl

/-- 区分力二：去掉撤销登记，可撤销性不再成立。 -/
theorem restorable_discriminates :
    ∃ s : State,
      SecarchCore.Reachable nonUndoableMechanism.step nonUndoableMechanism.init s ∧
        ¬ Restorable nonUndoableMechanism s := by
  refine ⟨{ spent := 5, history := [5] }, ?_, ?_⟩
  · exact SecarchCore.Reachable.step (SecarchCore.Reachable.init rfl)
      nonUndoableStep_witness
  · intro h
    rcases h with ⟨k, hk⟩
    have hfix : ∀ n : Nat,
        iterate nonUndoableMechanism.undo n { spent := 5, history := [5] } =
          { spent := 5, history := [5] } := by
      intro n
      induction n with
      | zero => rfl
      | succ n ih =>
          rw [iterate_succ_apply]
          simpa [nonUndoableMechanism] using ih
    have hEq := hfix k
    rw [hEq] at hk
    have h5 : (5 : Nat) = 0 := by
      have hs := congrArg State.spent hk
      exact hs
    omega

end SecarchGovernance
