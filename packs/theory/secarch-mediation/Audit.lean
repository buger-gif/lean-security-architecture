/-
  SecarchMediation —— 公理审计入口（SPEC §11）。

  本文件对 Pack.lean 中每个 `theoremName`、每个伴随定理（satisfiableBy /
  discriminates / 必要性 / 非空虚）以及支撑它们的参考机制与不变式保持引理
  逐条执行 `#print axioms`。允许输出：无公理，或 propext / Classical.choice /
  Quot.sound。

  运行：`export PATH="$HOME/.elan/bin:$PATH" && lake env lean Audit.lean`
-/

import SecarchMediation

namespace SecarchMediation

/-! ## 1 六条条目定理（Pack.lean 的 theoremName） -/

#print axioms SecarchMediation.complete_mediation
#print axioms SecarchMediation.default_deny
#print axioms SecarchMediation.pep_pdp_consistent
#print axioms SecarchMediation.no_bypass
#print axioms SecarchMediation.revocation_effective
#print axioms SecarchMediation.toctou_free

/-! ## 2 satisfiableBy 见证（非空虚：六条各有可满足实例） -/

#print axioms SecarchMediation.complete_mediation_satisfiable
#print axioms SecarchMediation.default_deny_satisfiable
#print axioms SecarchMediation.pep_pdp_consistent_satisfiable
#print axioms SecarchMediation.no_bypass_satisfiable
#print axioms SecarchMediation.revocation_effective_satisfiable
#print axioms SecarchMediation.toctou_free_satisfiable

/-! ## 3 discriminates 见证（区分力：放松机制/配置后对应不变量被破坏） -/

#print axioms SecarchMediation.complete_mediation_discriminates
#print axioms SecarchMediation.default_deny_discriminates
#print axioms SecarchMediation.pep_pdp_consistent_discriminates
#print axioms SecarchMediation.no_bypass_discriminates
#print axioms SecarchMediation.revocation_effective_discriminates
#print axioms SecarchMediation.toctou_free_discriminates

/-! ## 4 机制必要性、配置必要性与非空虚 -/

#print axioms SecarchMediation.mechanism_necessity
#print axioms SecarchMediation.config_necessity
#print axioms SecarchMediation.nonvacuity
#print axioms SecarchMediation.reference_effect_reachable

/-! ## 5 威胁向量覆盖 -/

#print axioms SecarchMediation.threatModel_covers
#print axioms SecarchMediation.covers_nil
#print axioms SecarchMediation.jumpTM_covers
#print axioms SecarchMediation.jumpTM_reachable

/-! ## 6 参考机制满足契约（Companions 见证的地基） -/

#print axioms SecarchMediation.referenceMechanism_correct
#print axioms SecarchMediation.referenceMechanism_configMatches
#print axioms SecarchMediation.referenceInitState_init
#print axioms SecarchMediation.unsafeMechanism_configMatches
#print axioms SecarchMediation.unsafeMechanism_not_correct

/-! ## 7 参考迁移的语义投影引理 -/

#print axioms SecarchMediation.eventRequest_check
#print axioms SecarchMediation.eventRequest_commit
#print axioms SecarchMediation.eventRequest_advance
#print axioms SecarchMediation.eventEffect_check
#print axioms SecarchMediation.eventEffect_commit
#print axioms SecarchMediation.eventEffect_advance
#print axioms SecarchMediation.refStep_check_sound
#print axioms SecarchMediation.refStep_effect_sound
#print axioms SecarchMediation.refStep_admin_sound

/-! ## 8 不变式归纳保持引理（每条条目定理的 init / step 组成部分） -/

#print axioms SecarchMediation.invariant_of_strong
#print axioms SecarchMediation.complete_mediation_init
#print axioms SecarchMediation.complete_mediation_step
#print axioms SecarchMediation.default_deny_state
#print axioms SecarchMediation.pep_pdp_consistent_init
#print axioms SecarchMediation.pep_pdp_consistent_step
#print axioms SecarchMediation.no_bypass_init
#print axioms SecarchMediation.no_bypass_step
#print axioms SecarchMediation.revoked_denied_state
#print axioms SecarchMediation.token_current_step
#print axioms SecarchMediation.revocation_effective_init
#print axioms SecarchMediation.revocation_effective_step
#print axioms SecarchMediation.toctou_free_init
#print axioms SecarchMediation.toctou_free_step

/-! ## 9 契约投影引理 -/

#print axioms SecarchMediation.MechanismCorrect.decision
#print axioms SecarchMediation.MechanismCorrect.check
#print axioms SecarchMediation.MechanismCorrect.effect
#print axioms SecarchMediation.MechanismCorrect.admin
#print axioms SecarchMediation.ConfigMatches.defaultDeny
#print axioms SecarchMediation.ConfigMatches.pepEnabled
#print axioms SecarchMediation.ConfigMatches.init


/-! ## 10 失败分支条目（Failures.lean） -/

#print axioms SecarchMediation.fail_policy_missing_denies
#print axioms SecarchMediation.fail_pdp_error_denies
#print axioms SecarchMediation.fail_closed_of_unavailable
#print axioms SecarchMediation.fail_observe_mode_admits
#print axioms SecarchMediation.fail_observe_mode_only
#print axioms SecarchMediation.fail_open_only_by_switch

/-! ## 11 失败分支伴随定理（FailCompanions.lean） -/

#print axioms SecarchMediation.fail_policy_missing_denies_satisfiable
#print axioms SecarchMediation.fail_policy_missing_discriminates
#print axioms SecarchMediation.fail_pdp_error_denies_satisfiable
#print axioms SecarchMediation.fail_pdp_error_discriminates
#print axioms SecarchMediation.fail_observe_mode_admits_satisfiable
#print axioms SecarchMediation.fail_observe_mode_discriminates
#print axioms SecarchMediation.fail_open_only_by_switch_satisfiable
#print axioms SecarchMediation.fail_open_only_by_switch_discriminates
#print axioms SecarchMediation.fail_mode_mechanism_necessity
#print axioms SecarchMediation.fail_mode_config_necessity
#print axioms SecarchMediation.fail_mode_nonvacuity

end SecarchMediation
