/-
  SecarchGovernance —— 公理审计入口（SPEC §11）。

  对 Pack.lean 中每个 theoremName、每个 satisfiableBy/discriminates、
  必要性与非空虚逐条 `#print axioms`。允许：无公理，或
  propext / Classical.choice / Quot.sound。
-/

import SecarchGovernance

namespace SecarchGovernance

/-! ## 1 条目定理 -/

#print axioms SecarchGovernance.bounded_reversible

/-! ## 2 satisfiableBy 与 discriminates -/

#print axioms SecarchGovernance.bounded_reversible_satisfiable
#print axioms SecarchGovernance.bounded_discriminates
#print axioms SecarchGovernance.restorable_discriminates

/-! ## 3 不变式归纳与参考实现 -/

#print axioms SecarchGovernance.governed_init
#print axioms SecarchGovernance.governed_step
#print axioms SecarchGovernance.governed_invariant
#print axioms SecarchGovernance.refUndo_step
#print axioms SecarchGovernance.refMechanismCorrect
#print axioms SecarchGovernance.refConfigMatches
#print axioms SecarchGovernance.governanceVectors_captured

end SecarchGovernance
