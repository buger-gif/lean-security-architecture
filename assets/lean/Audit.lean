import BusinessRules
import Contract
import Scenarios.K8sAdmission

/-!
# 公理审计（自动生成，请勿手工编辑）

本文件由 `scripts/gen_axiom_audit.py --write` 生成；CI 用同脚本的 `--check`
模式校验它没有过期。覆盖 `assets/lean` 下全部 `theorem`/`lemma` 声明，
逐条 `#print axioms`。

允许的公理：`propext`、`Classical.choice`、`Quot.sound`
出现白名单以外的公理，表示引入了未声明的假设或未闭合的证明占位符。
-/

-- 逐条 `#print axioms`（顺序由 gen_axiom_audit.py 固定，勿手工调整）
#print axioms SecurityArch.Business.high_value_needs_finance
#print axioms SecurityArch.Business.self_approval_rejected
#print axioms SecurityArch.Business.demoHigh_no_self
#print axioms SecurityArch.Business.demoHigh_valid
#print axioms SecurityArch.Business.demoSelfApproval_rejected
#print axioms SecurityArch.Business.consume_preserves_cap
#print axioms SecurityArch.Business.over_quota_rejected
#print axioms SecurityArch.Business.demo_can_consume
#print axioms SecurityArch.Business.demo_consume_ok
#print axioms SecurityArch.Business.ineligible_no_discount
#print axioms SecurityArch.Business.demo_eligible
#print axioms SecurityArch.Business.demo_discount
#print axioms SecurityArch.Business.demoExpired_no_discount
#print axioms SecurityArch.Kit.forbid_overrides
#print axioms SecurityArch.Kit.default_deny
#print axioms SecurityArch.Kit.permit_allows
#print axioms SecurityArch.Kit.step_iff_raw_authorized
#print axioms SecurityArch.Kit.wellformed_step_authorized
#print axioms SecurityArch.Kit.step_authorized
#print axioms SecurityArch.Kit.no_unauthorized_step
#print axioms SecurityArch.Kit.unauthorized_no_step
#print axioms SecurityArch.Kit.reachable_step_authorized
#print axioms SecurityArch.Kit.cross_tenant_write_impossible
#print axioms SecurityArch.Kit.cross_tenant_write_no_step
#print axioms SecurityArch.Kit.cross_tenant_delete_impossible
#print axioms SecurityArch.Kit.reachable_no_cross_tenant_write
#print axioms SecurityArch.Kit.read_only_same_tenant
#print axioms SecurityArch.Kit.cross_tenant_read_impossible
#print axioms SecurityArch.Kit.read_stutter
#print axioms SecurityArch.Kit.read_preserves_data
#print axioms SecurityArch.Kit.write_frame
#print axioms SecurityArch.Kit.setData_frame
#print axioms SecurityArch.Kit.write_preserves_subjects
#print axioms SecurityArch.Kit.write_preserves_objects
#print axioms SecurityArch.Kit.grant_preserves_objects
#print axioms SecurityArch.Kit.grant_preserves_data
#print axioms SecurityArch.Kit.lowEq_refl
#print axioms SecurityArch.Kit.lowEq_symm
#print axioms SecurityArch.Kit.lowEq_trans
#print axioms SecurityArch.Kit.observes_other_tenant_denied
#print axioms SecurityArch.Kit.other_tenant_change_invisible
#print axioms SecurityArch.Kit.write_other_tenant_invisible
#print axioms SecurityArch.Kit.delete_other_tenant_invisible
#print axioms SecurityArch.Kit.demo_has_write
#print axioms SecurityArch.Kit.demo_same_tenant
#print axioms SecurityArch.Kit.demo_step
#print axioms SecurityArch.Kit.demo_write_changes_observation
#print axioms SecurityArch.Kit.demo_reachable_step
#print axioms SecurityArch.Kit.no_cap_no_write
#print axioms SecurityArch.Kit.empty_policy_denies_all
#print axioms SecurityArch.Kit.demo_cross_raw
#print axioms SecurityArch.Kit.demo_cross_unauthorized
#print axioms SecurityArch.Kit.raw_unauthorized_possible
#print axioms SecurityArch.Kit.reference_contract
#print axioms SecurityArch.Scenarios.K8sAdmission.strict_no_escape
#print axioms SecurityArch.Scenarios.K8sAdmission.strict_not_enabled
#print axioms SecurityArch.Scenarios.K8sAdmission.strict_blocks_all_modeled_vectors
#print axioms SecurityArch.Scenarios.K8sAdmission.strict_witness
#print axioms SecurityArch.Scenarios.K8sAdmission.lax_admits_escape
#print axioms SecurityArch.Scenarios.K8sAdmission.policies_distinguishable
#print axioms SecurityArch.Scenarios.K8sAdmission.strict_lax_disjoint
