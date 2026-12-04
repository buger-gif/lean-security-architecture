import BusinessRules
import Contract
import Scenarios.K8sAdmission

/-!
# 公理审计（自动生成，请勿手工编辑）

本文件由 `scripts/gen_axiom_audit.py --write` 生成；CI 用同脚本的 `--check`
模式校验它没有过期。覆盖目标目录下全部 `theorem`/`lemma` 声明：
先逐条 `#check`（把定理陈述锁进 `statements.lock`），再逐条 `#print axioms`。

允许的公理：`propext`、`Classical.choice`、`Quot.sound`
出现白名单以外的公理（例如 `sorryAx`、`Lean.ofReduceBool`），表示引入了未声明的
假设、未闭合的证明占位符或绕过 kernel 的判定。
-/

-- 1) 锁定定理陈述：每条定理的 `#check` 输出写入 statements.lock
#check SecurityArch.Business.high_value_needs_finance
#check SecurityArch.Business.self_approval_rejected
#check SecurityArch.Business.demoHigh_no_self
#check SecurityArch.Business.demoHigh_valid
#check SecurityArch.Business.demoSelfApproval_rejected
#check SecurityArch.Business.consume_preserves_cap
#check SecurityArch.Business.over_quota_rejected
#check SecurityArch.Business.demo_can_consume
#check SecurityArch.Business.demo_consume_ok
#check SecurityArch.Business.ineligible_no_discount
#check SecurityArch.Business.demo_eligible
#check SecurityArch.Business.demo_discount
#check SecurityArch.Business.demoExpired_no_discount
#check SecurityArch.Kit.forbid_overrides
#check SecurityArch.Kit.default_deny
#check SecurityArch.Kit.permit_allows
#check SecurityArch.Kit.step_iff_raw_authorized
#check SecurityArch.Kit.wellformed_step_authorized
#check SecurityArch.Kit.step_authorized
#check SecurityArch.Kit.no_unauthorized_step
#check SecurityArch.Kit.unauthorized_no_step
#check SecurityArch.Kit.reachable_step_authorized
#check SecurityArch.Kit.cross_tenant_write_impossible
#check SecurityArch.Kit.cross_tenant_write_no_step
#check SecurityArch.Kit.cross_tenant_delete_impossible
#check SecurityArch.Kit.reachable_no_cross_tenant_write
#check SecurityArch.Kit.read_only_same_tenant
#check SecurityArch.Kit.cross_tenant_read_impossible
#check SecurityArch.Kit.read_stutter
#check SecurityArch.Kit.read_preserves_data
#check SecurityArch.Kit.write_frame
#check SecurityArch.Kit.setData_frame
#check SecurityArch.Kit.write_preserves_subjects
#check SecurityArch.Kit.write_preserves_objects
#check SecurityArch.Kit.grant_preserves_objects
#check SecurityArch.Kit.grant_preserves_data
#check SecurityArch.Kit.lowEq_refl
#check SecurityArch.Kit.lowEq_symm
#check SecurityArch.Kit.lowEq_trans
#check SecurityArch.Kit.observes_other_tenant_denied
#check SecurityArch.Kit.other_tenant_change_invisible
#check SecurityArch.Kit.write_other_tenant_invisible
#check SecurityArch.Kit.delete_other_tenant_invisible
#check SecurityArch.Kit.demo_has_write
#check SecurityArch.Kit.demo_same_tenant
#check SecurityArch.Kit.demo_step
#check SecurityArch.Kit.demo_write_changes_observation
#check SecurityArch.Kit.demo_reachable_step
#check SecurityArch.Kit.no_cap_no_write
#check SecurityArch.Kit.empty_policy_denies_all
#check SecurityArch.Kit.demo_cross_raw
#check SecurityArch.Kit.demo_cross_unauthorized
#check SecurityArch.Kit.raw_unauthorized_possible
#check SecurityArch.Kit.reference_contract
#check SecurityArch.Scenarios.K8sAdmission.strict_no_escape
#check SecurityArch.Scenarios.K8sAdmission.strict_not_enabled
#check SecurityArch.Scenarios.K8sAdmission.strict_blocks_all_modeled_vectors
#check SecurityArch.Scenarios.K8sAdmission.strict_witness
#check SecurityArch.Scenarios.K8sAdmission.lax_admits_escape
#check SecurityArch.Scenarios.K8sAdmission.policies_distinguishable
#check SecurityArch.Scenarios.K8sAdmission.strict_lax_disjoint

-- 2) 锁定公理依赖：白名单外的公理即失败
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
