/-
# SecarchAdapterGateway.Audit — 公理审计入口

本文件覆盖 `Pack.lean` 全部 `theoremName`，以及 `ConfigMatches.lean`、
`Theorems.lean`、`Companions.lean`、`Compat.lean` 中的全部定理。
审计口径（`packs/SPEC.md` §11、仓库 R2）：

- 只允许 `propext`、`Classical.choice`、`Quot.sound` 三条标准公理；
- 若出现 `sorryAx` 或任何自定义公理，审计失败；
- 本文件由构建门禁运行：`lake env lean Audit.lean`。
- 全部目标写全限定名，便于检查器（`packs/scripts/check_packs.py`）解析覆盖性。 -/

import SecarchAdapterGateway

/-! ## 一、Pack 条目定理（2 条 config-matches + 7 条实例化） -/

#print axioms SecarchAdapterGateway.strictBaseline_trust_matches
#print axioms SecarchAdapterGateway.agileEs256_trust_matches
#print axioms SecarchAdapterGateway.gateway_complete_mediation_instantiated
#print axioms SecarchAdapterGateway.gateway_default_deny_instantiated
#print axioms SecarchAdapterGateway.gateway_pep_pdp_consistent_instantiated
#print axioms SecarchAdapterGateway.gateway_no_bypass_instantiated
#print axioms SecarchAdapterGateway.gateway_auth_binding_instantiated
#print axioms SecarchAdapterGateway.gateway_token_context_bound_instantiated
#print axioms SecarchAdapterGateway.gateway_replay_impossible_instantiated

/-! ## 二、ConfigMatches.lean -/

#print axioms SecarchAdapterGateway.mediationConfigMatches
#print axioms SecarchAdapterGateway.trustConfigMatches
#print axioms SecarchAdapterGateway.strictBaseline_mediation_matches
#print axioms SecarchAdapterGateway.strictBaseline_trust_matches
#print axioms SecarchAdapterGateway.agileEs256_mediation_matches
#print axioms SecarchAdapterGateway.agileEs256_trust_matches
#print axioms SecarchAdapterGateway.laxNoAuthz_mediation_config_not_matches
#print axioms SecarchAdapterGateway.laxNoAuthz_trust_config_not_matches
#print axioms SecarchAdapterGateway.misalignedAlg_trust_config_not_matches
#print axioms SecarchAdapterGateway.config_agility_witness

/-! ## 三、Companions.lean（算法敏捷性、非空虚与必要性/区分） -/

#print axioms SecarchAdapterGateway.strictBaseline_selectedAlg
#print axioms SecarchAdapterGateway.agileEs256_selectedAlg
#print axioms SecarchAdapterGateway.gateway_algorithm_agility
#print axioms SecarchAdapterGateway.gateway_agileEs256_auth_binding_instantiated
#print axioms SecarchAdapterGateway.gateway_agileEs256_no_bypass_instantiated
#print axioms SecarchAdapterGateway.gateway_mediation_nonvacuous
#print axioms SecarchAdapterGateway.gateway_trust_nonvacuous
#print axioms SecarchAdapterGateway.bypassMediationMech_not_correct
#print axioms SecarchAdapterGateway.gateway_bypass_mechanism_required
#print axioms SecarchAdapterGateway.laxMediationMech_not_config_matches
#print axioms SecarchAdapterGateway.default_deny_requires_config
#print axioms SecarchAdapterGateway.unboundedTokenMech_not_config_matches
#print axioms SecarchAdapterGateway.token_context_bound_requires_config

/-! ## 四、Compat.lean（三态裁决示例定理） -/

#print axioms SecarchAdapterGateway.gateway_compat_applicable
#print axioms SecarchAdapterGateway.gateway_compat_degraded
#print axioms SecarchAdapterGateway.gateway_compat_noGo
#print axioms SecarchAdapterGateway.gateway_compat_noGo_constructive