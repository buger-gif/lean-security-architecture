import BusinessRules
import Contract
import Scenarios.K8sAdmission
import SecurityArch
import SecurityArch.Basic.Step
import SecurityArch.Basic.Trace
import SecurityArch.Basic.Types
import SecurityArch.Props.Authorization
import SecurityArch.Props.Isolation
import SecurityArch.Props.Mediation
import SecurityArch.Props.Noninterference
import SecurityArch.Scenarios.DeviceBoundProof
import SecurityArch.Scenarios.K8sEscape
import SecurityArch.Scenarios.Microservice
import SecurityArch.Scenarios.ObjectStorage
import SecurityArch.Scenarios.OssExposure
import SecurityArch.Scenarios.ZeroTrust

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
#check SecurityArch.forbid_overrides
#check SecurityArch.default_deny
#check SecurityArch.permit_allows
#check SecurityArch.cross_tenant_write_impossible
#check SecurityArch.cross_tenant_delete_impossible
#check SecurityArch.reachable_no_cross_tenant_write
#check SecurityArch.step_authorized
#check SecurityArch.no_unauthorized_step
#check SecurityArch.read_preserves_data
#check SecurityArch.write_changes_only_target
#check SecurityArch.lowEq_refl
#check SecurityArch.lowObs_congr
#check SecurityArch.registered_unique
#check SecurityArch.conflicting_registration_rejected
#check SecurityArch.jti_single_use
#check SecurityArch.proof_bound_to_request
#check SecurityArch.token_proof_mismatch_rejected
#check SecurityArch.bound_device_mismatch_rejected
#check SecurityArch.no_key_only_replay
#check SecurityArch.key_breaks_binding
#check SecurityArch.registered_A
#check SecurityArch.admit_export
#check SecurityArch.empty_registry_rejects
#check SecurityArch.device_binding_not_user_binding
#check SecurityArch.l4_admits_unverified_request
#check SecurityArch.admit_delete_by_forgery
#check SecurityArch.exported_key_breaks_binding
#check SecurityArch.local_presence_not_evidence
#check SecurityArch.accepted_attributable
#check SecurityArch.strict_compliant_not_escapable
#check SecurityArch.strict_witness
#check SecurityArch.lax_admits_escape
#check SecurityArch.privileged_escapable
#check SecurityArch.no_edge_no_call
#check SecurityArch.no_mtls_no_call
#check SecurityArch.empty_edges_deny_all
#check SecurityArch.hardened_not_public
#check SecurityArch.public_read_is_public
#check SecurityArch.presigned_wrong_bucket
#check SecurityArch.presigned_too_long
#check SecurityArch.acl_subset_no_extra
#check SecurityArch.exposed_binding
#check SecurityArch.private_private_origin_still_readable
#check SecurityArch.private_origin_does_not_shrink_cdn
#check SecurityArch.account_block_does_not_affect_cdn
#check SecurityArch.remove_key_not_cdn_readable
#check SecurityArch.readable_determined_by_binding_and_holds
#check SecurityArch.prefix_policy_not_a_boundary
#check SecurityArch.cdn_face_orthogonal
#check SecurityArch.direct_face_orthogonal
#check SecurityArch.closing_domain_keeps_other
#check SecurityArch.multi_host_shared_bucket
#check SecurityArch.closing_one_host_keeps_other
#check SecurityArch.existence_distinguishable
#check SecurityArch.sequential_keys_enumerable
#check SecurityArch.publish_uploads_every_item
#check SecurityArch.context_item_reaches_bucket
#check SecurityArch.cred_scope_independent_of_host_bucket
#check SecurityArch.cred_reaches_beyond_host_bucket
#check SecurityArch.account_wide_reads_all
#check SecurityArch.cdn_role_breaks_bucket_isolation
#check SecurityArch.narrowing_needed
#check SecurityArch.readable_implies_served_or_direct
#check SecurityArch.converged_no_internal_in_served
#check SecurityArch.expired_link_no_access
#check SecurityArch.any_viewer_within_window
#check SecurityArch.presigned_has_no_revocation_channel
#check SecurityArch.no_uniform_switch_for_heterogeneous_origins
#check SecurityArch.keeping_anon_provider_requires_open_direct
#check SecurityArch.redirect_keeps_link_alive
#check SecurityArch.moved_without_redirect_breaks
#check SecurityArch.revoked_token_denied
#check SecurityArch.sso_empty_for_external
#check SecurityArch.token_works_for_external
#check SecurityArch.unguarded_write_before_gate
#check SecurityArch.migration_before_gate_leaves_window
#check SecurityArch.unattested_no_access
#check SecurityArch.unmanaged_no_access
#check SecurityArch.missing_scope_no_access
#check SecurityArch.shrink_subset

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
#print axioms SecurityArch.forbid_overrides
#print axioms SecurityArch.default_deny
#print axioms SecurityArch.permit_allows
#print axioms SecurityArch.cross_tenant_write_impossible
#print axioms SecurityArch.cross_tenant_delete_impossible
#print axioms SecurityArch.reachable_no_cross_tenant_write
#print axioms SecurityArch.step_authorized
#print axioms SecurityArch.no_unauthorized_step
#print axioms SecurityArch.read_preserves_data
#print axioms SecurityArch.write_changes_only_target
#print axioms SecurityArch.lowEq_refl
#print axioms SecurityArch.lowObs_congr
#print axioms SecurityArch.registered_unique
#print axioms SecurityArch.conflicting_registration_rejected
#print axioms SecurityArch.jti_single_use
#print axioms SecurityArch.proof_bound_to_request
#print axioms SecurityArch.token_proof_mismatch_rejected
#print axioms SecurityArch.bound_device_mismatch_rejected
#print axioms SecurityArch.no_key_only_replay
#print axioms SecurityArch.key_breaks_binding
#print axioms SecurityArch.registered_A
#print axioms SecurityArch.admit_export
#print axioms SecurityArch.empty_registry_rejects
#print axioms SecurityArch.device_binding_not_user_binding
#print axioms SecurityArch.l4_admits_unverified_request
#print axioms SecurityArch.admit_delete_by_forgery
#print axioms SecurityArch.exported_key_breaks_binding
#print axioms SecurityArch.local_presence_not_evidence
#print axioms SecurityArch.accepted_attributable
#print axioms SecurityArch.strict_compliant_not_escapable
#print axioms SecurityArch.strict_witness
#print axioms SecurityArch.lax_admits_escape
#print axioms SecurityArch.privileged_escapable
#print axioms SecurityArch.no_edge_no_call
#print axioms SecurityArch.no_mtls_no_call
#print axioms SecurityArch.empty_edges_deny_all
#print axioms SecurityArch.hardened_not_public
#print axioms SecurityArch.public_read_is_public
#print axioms SecurityArch.presigned_wrong_bucket
#print axioms SecurityArch.presigned_too_long
#print axioms SecurityArch.acl_subset_no_extra
#print axioms SecurityArch.exposed_binding
#print axioms SecurityArch.private_private_origin_still_readable
#print axioms SecurityArch.private_origin_does_not_shrink_cdn
#print axioms SecurityArch.account_block_does_not_affect_cdn
#print axioms SecurityArch.remove_key_not_cdn_readable
#print axioms SecurityArch.readable_determined_by_binding_and_holds
#print axioms SecurityArch.prefix_policy_not_a_boundary
#print axioms SecurityArch.cdn_face_orthogonal
#print axioms SecurityArch.direct_face_orthogonal
#print axioms SecurityArch.closing_domain_keeps_other
#print axioms SecurityArch.multi_host_shared_bucket
#print axioms SecurityArch.closing_one_host_keeps_other
#print axioms SecurityArch.existence_distinguishable
#print axioms SecurityArch.sequential_keys_enumerable
#print axioms SecurityArch.publish_uploads_every_item
#print axioms SecurityArch.context_item_reaches_bucket
#print axioms SecurityArch.cred_scope_independent_of_host_bucket
#print axioms SecurityArch.cred_reaches_beyond_host_bucket
#print axioms SecurityArch.account_wide_reads_all
#print axioms SecurityArch.cdn_role_breaks_bucket_isolation
#print axioms SecurityArch.narrowing_needed
#print axioms SecurityArch.readable_implies_served_or_direct
#print axioms SecurityArch.converged_no_internal_in_served
#print axioms SecurityArch.expired_link_no_access
#print axioms SecurityArch.any_viewer_within_window
#print axioms SecurityArch.presigned_has_no_revocation_channel
#print axioms SecurityArch.no_uniform_switch_for_heterogeneous_origins
#print axioms SecurityArch.keeping_anon_provider_requires_open_direct
#print axioms SecurityArch.redirect_keeps_link_alive
#print axioms SecurityArch.moved_without_redirect_breaks
#print axioms SecurityArch.revoked_token_denied
#print axioms SecurityArch.sso_empty_for_external
#print axioms SecurityArch.token_works_for_external
#print axioms SecurityArch.unguarded_write_before_gate
#print axioms SecurityArch.migration_before_gate_leaves_window
#print axioms SecurityArch.unattested_no_access
#print axioms SecurityArch.unmanaged_no_access
#print axioms SecurityArch.missing_scope_no_access
#print axioms SecurityArch.shrink_subset
