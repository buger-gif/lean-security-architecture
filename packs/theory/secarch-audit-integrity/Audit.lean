/-
  SecarchAuditIntegrity —— 公理审计入口（SPEC §11）。

  对 Pack.lean 中每个 theoremName、每个 satisfiableBy/discriminates、
  必要性与非空虚逐条 `#print axioms`。允许：无公理，或
  propext / Classical.choice / Quot.sound。
-/

import SecarchAuditIntegrity

namespace SecarchAuditIntegrity

/-! ## 1 三条条目定理 -/

#print axioms SecarchAuditIntegrity.local_self_consistent
#print axioms SecarchAuditIntegrity.local_rewrite_undetected_wrong
#print axioms SecarchAuditIntegrity.external_anchor_detects_rewrite

/-! ## 2 satisfiableBy 与 discriminates -/

#print axioms SecarchAuditIntegrity.audit_local_satisfiable
#print axioms SecarchAuditIntegrity.audit_external_anchor_satisfiable
#print axioms SecarchAuditIntegrity.audit_local_rewrite_discriminates
#print axioms SecarchAuditIntegrity.audit_external_anchor_discriminates
#print axioms SecarchAuditIntegrity.audit_anchor_only_discriminates
#print axioms SecarchAuditIntegrity.audit_log_only_discriminates
#print axioms SecarchAuditIntegrity.co_located_anchor_rewrite_undetected

/-! ## 3 必要性与非空虚 -/

#print axioms SecarchAuditIntegrity.audit_mechanism_necessity
#print axioms SecarchAuditIntegrity.audit_config_necessity
#print axioms SecarchAuditIntegrity.audit_nonvacuity

end SecarchAuditIntegrity
