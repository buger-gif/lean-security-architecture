/-
  SecarchAuditIntegrity.Companions —— 条目测试、可满足见证、区分力与必要性。
-/

import SecarchAuditIntegrity.Model

namespace SecarchAuditIntegrity

/-! ## 1 可满足见证 -/

/-- 本地一致可满足。 -/
theorem audit_local_satisfiable : ∃ (s : Store), storeOk s :=
  local_self_consistent_satisfiable

/-- 外部锚定可满足。 -/
theorem audit_external_anchor_satisfiable :
    ∃ (s : Store) (published : Log), storeOk s ∧ s.entries = published :=
  externally_anchored_satisfiable

/-! ## 2 区分力（控制开启/关闭的差别） -/

/-- 只做本地校验时，日志与锚点一起改写不可检出。 -/
theorem audit_local_rewrite_discriminates :
    ∃ (s : Store) (es : Log), es ≠ s.entries ∧ storeOk (localRewrite s es) :=
  local_rewrite_discriminates

/-- 外部锚定能拒绝本地改写。 -/
theorem audit_external_anchor_discriminates :
    ∃ (s : Store) (published : Log),
      storeOk s ∧ s.entries ≠ published ∧ s.anchor ≠ published :=
  external_anchor_discriminates

/-- 仅比较本地锚点与 published 仍不够：本地日志可与 published 不同。 -/
theorem audit_anchor_only_discriminates :
    ∃ (s : Store) (published : Log), s.anchor = published ∧ s.entries ≠ published :=
  ⟨⟨[0], [1]⟩, [1], rfl, by decide⟩

/-! ## 3 边界 -/

/-- 日志等于 published 但本地锚点不同：只比日志不比锚点仍不满足外部锚定。 -/
theorem audit_log_only_discriminates :
    ∃ (s : Store) (published : Log),
      s.entries = published ∧ ¬ externallyAnchored s published :=
  audit_config_necessity

end SecarchAuditIntegrity
