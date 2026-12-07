import SecarchGovernance.Interface
import SecarchCore.Basic

/-!
# SecarchGovernance.Model — 损失有界与可撤销

治理型不变式 `Governed` 由两条性质组成：
1. 损失有界（`LossBounded`）：累计损失不超过配置的累计上限；
2. 可撤销（`Restorable`）：存在有限次撤销，使状态回到初始零状态。

`governed_init` / `governed_step` / `governed_invariant` 证明它是机制迁移系统的
归纳不变式；`ref*` 给出一个可满足的参考实现（限额 10 / 累计 100）。
-/

namespace SecarchGovernance

/-- 损失有界：累计损失不超过累计上限。 -/
def LossBounded (cfg : Config) (s : State) : Prop :=
  s.spent ≤ cfg.totalCap

/-- 可撤销：存在有限次撤销，使状态回到初始零状态。 -/
def Restorable (M : Mechanism) (s : State) : Prop :=
  ∃ k : Nat, iterate M.undo k s = { spent := 0, history := [] }

/-- 治理型不变式：损失有界且可撤销。 -/
def Governed (M : Mechanism) (cfg : Config) (s : State) : Prop :=
  LossBounded cfg s ∧ Restorable M s

/-- 初态满足治理型不变式。 -/
theorem governed_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (_hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → Governed M cfg s := by
  intro s hs
  have hzero : s = { spent := 0, history := [] } := hMech.init_zero s hs
  subst hzero
  constructor
  · exact Nat.zero_le _
  · exact ⟨0, by simp⟩

/-- 单步保持治理型不变式：限额门给有界，撤销登记给可撤销。 -/
theorem governed_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ (s : State) (a : Action) (s' : State),
      Governed M cfg s → M.step s a s' → Governed M cfg s' := by
  intro s a s' hI hstep
  rcases hMech.step_gated s a s' hstep with ⟨_hrev, _hcap, htotal, rfl⟩
  constructor
  · exact htotal
  · rcases hI.2 with ⟨k, hk⟩
    refine ⟨k + 1, ?_⟩
    rw [iterate_succ_apply']
    rw [hMech.undo_step s a _ hstep]
    exact hk

/-- 治理型不变式：任意可达状态都损失有界且可撤销。 -/
theorem governed_invariant (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    SecarchCore.Invariant M.step M.init (Governed M cfg) := by
  apply SecarchCore.invariant_of_init_and_step
  · exact governed_init M cfg hMech hCfg
  · exact governed_step M cfg hMech

/-! ## 参考实现（限额 10 / 累计 100） -/

/-- 参考撤销算子：弹出最近一次动作并按额度回退。 -/
def refUndo (s : State) : State :=
  match s.history with
  | [] => s
  | a :: as => { spent := s.spent - a, history := as }

/-- 参考初始状态：零损失。 -/
def refInit (s : State) : Prop :=
  s = { spent := 0, history := [] }

/-- 参考迁移：限额门 + 撤销登记。 -/
def refStep (s : State) (a : Action) (s' : State) : Prop :=
  a.reversible = true ∧
    a.cost ≤ 10 ∧
      s.spent + a.cost ≤ 100 ∧
        s' = { spent := s.spent + a.cost, history := a.cost :: s.history }

/-- 参考机制。 -/
def refMechanism : Mechanism := { init := refInit, step := refStep, undo := refUndo }

/-- 参考配置：单次 10、累计 100。 -/
def refConfig : Config := { perActionCap := 10, totalCap := 100 }

/-- 撤销一步：回退最近登记的动作损失。 -/
theorem refUndo_step (s : State) (a : Action) :
    refUndo { spent := s.spent + a.cost, history := a.cost :: s.history } = s := by
  cases s with
  | mk spent history =>
      simp [refUndo, Nat.add_sub_cancel]

/-- 参考机制满足机制正确性。 -/
theorem refMechanismCorrect : MechanismCorrect refMechanism refConfig where
  init_zero := by
    intro s hs
    exact hs
  step_gated := by
    intro s a s' h
    exact h
  undo_step := by
    intro s a s' h
    have h' : s' = { spent := s.spent + a.cost, history := a.cost :: s.history } :=
      h.2.2.2
    rw [h']
    exact refUndo_step s a

/-- 参考配置匹配（10 ≤ 100）。 -/
theorem refConfigMatches : ConfigMatches refMechanism refConfig where
  cap_le_total := by decide

end SecarchGovernance
