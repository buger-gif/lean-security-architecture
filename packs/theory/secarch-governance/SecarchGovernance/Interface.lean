import SecarchGovernance.Standard

/-!
# SecarchGovernance.Interface — 治理型保证的接口

本文件只声明抽象类型与结构，不引入任何证明策略。

治理型保证关心的不是「谁能进入系统」，而是「已获授权的动作在累计意义上是否
仍然有界、是否可撤销」：限额（perActionCap / totalCap）与撤销登记（undo）是
核心机制。它对应失败类 F2（授权内滥用）与 F4（非预期行为）的损失控制建模。
-/

namespace SecarchGovernance

/-- 迭代应用 `f` 共 `n` 次（Lean 4 核心不含 `Function.iterate`，本包自带）。 -/
def iterate {α : Type} (f : α → α) : Nat → α → α
  | 0 => id
  | n + 1 => f ∘ iterate f n

@[simp] theorem iterate_zero {α : Type} (f : α → α) : iterate f 0 = id := rfl

@[simp] theorem iterate_zero_apply {α : Type} (f : α → α) (x : α) : iterate f 0 x = x := rfl

theorem iterate_succ {α : Type} (f : α → α) (n : Nat) :
    iterate f (n + 1) = f ∘ iterate f n := rfl

theorem iterate_succ_apply {α : Type} (f : α → α) (n : Nat) (x : α) :
    iterate f (n + 1) x = f (iterate f n x) := rfl

/-- `f` 连续作用 `n+1` 次 = 先作用一次再作用 `n` 次；治理型撤销回放靠它把
    「已撤销一步」接回原有撤销序列。 -/
theorem iterate_succ_apply' {α : Type} (f : α → α) (n : Nat) (x : α) :
    iterate f (n + 1) x = iterate f n (f x) := by
  induction n generalizing x with
  | zero => rfl
  | succ n ih =>
      rw [iterate_succ_apply]
      rw [ih]
      rw [iterate_succ_apply]

/-- 损失额度（以可比较的资源单位计，如金额、条数、额度）。 -/
abbrev Loss := Nat

/-- 一次被治理的动作：单次最坏损失 + 是否登记了撤销/补偿路径。 -/
structure Action where
  /-- 单次动作的最坏损失。 -/
  cost : Loss
  /-- 该动作是否登记了可执行的撤销/补偿路径。 -/
  reversible : Bool
  deriving Repr, DecidableEq

/-- 治理机制配置：单次动作上限与累计损失上限。 -/
structure Config where
  /-- 单次动作允许的最大损失。 -/
  perActionCap : Loss
  /-- 窗口内允许的累计损失。 -/
  totalCap : Loss
  deriving Repr, DecidableEq

/-- 治理状态：已发生的累计损失与按时间顺序登记的动作损失（供撤销回放）。 -/
structure State where
  /-- 已累计的损失。 -/
  spent : Loss
  /-- 动作损失登记表，最近的动作在最前。 -/
  history : List Loss
  deriving Repr, DecidableEq

/-- 治理机制抽象：初始状态、受控迁移、撤销算子。 -/
structure Mechanism where
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 受控迁移关系：事件是 `Action`。 -/
  step : State → Action → State → Prop
  /-- 撤销算子：把最近一次登记的动作回退掉。 -/
  undo : State → State

/-- 机制正确性：初态零损失；每个迁移经过限额门且动作可撤销；撤销精确恢复前一状态。 -/
structure MechanismCorrect (M : Mechanism) (cfg : Config) : Prop where
  /-- 初始状态是且只是零损失状态。 -/
  init_zero : ∀ s, M.init s → s = { spent := 0, history := [] }
  /-- 每个受控迁移都满足：动作可撤销、单次损失不超限、累计损失不超限、状态按登记表推进。 -/
  step_gated :
    ∀ (s : State) (a : Action) (s' : State), M.step s a s' →
      a.reversible = true ∧
      a.cost ≤ cfg.perActionCap ∧
      s.spent + a.cost ≤ cfg.totalCap ∧
      s' = { spent := s.spent + a.cost, history := a.cost :: s.history }
  /-- 每个受控迁移都能被撤销回前一状态。 -/
  undo_step :
    ∀ (s : State) (a : Action) (s' : State), M.step s a s' → M.undo s' = s

/-- 配置匹配：单次上限不超过累计上限（限额自洽）。 -/
structure ConfigMatches (M : Mechanism) (cfg : Config) : Prop where
  /-- 单次限额不超过累计限额。 -/
  cap_le_total : cfg.perActionCap ≤ cfg.totalCap

end SecarchGovernance
