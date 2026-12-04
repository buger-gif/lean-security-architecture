/-
  Audit：适配器包的机械审计入口。
  ================================

  覆盖范围（对应 `packs/SPEC.md` §11 验收要求）：

  1. `Pack.lean` 全部 7 条条目的 `theoremName`；
  2. `ConfigMatches.lean`、`Theorems.lean`、`Companions.lean` 中的全部定理；
  3. `Assumptions.lean` 的前提账本与引用；
  4. `Compat.lean` 的能力表与三态裁决示例。

  对每个定理执行 `#print axioms`：输出只允许「does not depend on any
  axioms」或公理集合 ⊆ {`propext`, `Classical.choice`, `Quot.sound`}；
  出现未登记的未证公理即审计失败。
-/
import SecarchAdapterK8s

open SecarchAdapterK8s

/-! ## 1. Pack.lean 条目定理 -/

#check SecarchAdapterK8s.k8s_config_matches
#check SecarchAdapterK8s.k8s_no_cross_read_instantiated
#check SecarchAdapterK8s.k8s_no_cross_write_instantiated
#check SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated
#check SecarchAdapterK8s.k8s_complete_mediation_instantiated
#check SecarchAdapterK8s.k8s_default_deny_instantiated
#check SecarchAdapterK8s.k8s_no_bypass_instantiated

/-! ## 2. ConfigMatches.lean：配置匹配与反例 -/

#check SecarchAdapterK8s.restrictedBaseline_toIsolationConfig_eq
#check SecarchAdapterK8s.restrictedBaseline_toMediationConfig_eq
#check SecarchAdapterK8s.restrictedBaseline_isoMechanismCorrect
#check SecarchAdapterK8s.restrictedBaseline_medMechanismCorrect
#check SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches
#check SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches
#check SecarchAdapterK8s.k8s_config_matches
#check SecarchAdapterK8s.k8s_config_matches_satisfiable
#check SecarchAdapterK8s.laxBaseline_not_isolationConfigMatches
#check SecarchAdapterK8s.laxBaseline_not_mediationConfigMatches
#check SecarchAdapterK8s.restrictedBaseline_configMatches

/-! ## 3. Theorems.lean：理论定理实例化（消去 hCfg） -/

#check SecarchAdapterK8s.k8s_no_cross_read_instantiated
#check SecarchAdapterK8s.k8s_no_cross_write_instantiated
#check SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated
#check SecarchAdapterK8s.k8s_complete_mediation_instantiated
#check SecarchAdapterK8s.k8s_default_deny_instantiated
#check SecarchAdapterK8s.k8s_no_bypass_instantiated

/-! ## 4. Companions.lean：满足性、区分性与必要性 -/

#check SecarchAdapterK8s.covers_nil
#check SecarchAdapterK8s.k8s_no_cross_read_satisfiable
#check SecarchAdapterK8s.k8s_no_cross_write_satisfiable
#check SecarchAdapterK8s.k8s_shared_surface_controlled_satisfiable
#check SecarchAdapterK8s.k8s_complete_mediation_satisfiable
#check SecarchAdapterK8s.k8s_default_deny_satisfiable
#check SecarchAdapterK8s.k8s_no_bypass_satisfiable
#check SecarchAdapterK8s.k8s_config_matches_witness

#check SecarchAdapterK8s.readThreat
#check SecarchAdapterK8s.writeThreat
#check SecarchAdapterK8s.grantReadThreat
#check SecarchAdapterK8s.grantWriteThreat
#check SecarchAdapterK8s.revokeThreat
#check SecarchAdapterK8s.defaultThreats
#check SecarchAdapterK8s.readThreat_captured
#check SecarchAdapterK8s.writeThreat_captured
#check SecarchAdapterK8s.grantReadThreat_captured
#check SecarchAdapterK8s.grantWriteThreat_captured
#check SecarchAdapterK8s.revokeThreat_captured
#check SecarchAdapterK8s.defaultThreats_covered
#check SecarchAdapterK8s.grantReadThreat_mem_default

#check SecarchAdapterK8s.badK8sIsolationConfig
#check SecarchAdapterK8s.badK8sIsolationConfig_mechanismCorrect
#check SecarchAdapterK8s.badK8sIsolationConfig_not_matches
#check SecarchAdapterK8s.stateGrantReadA
#check SecarchAdapterK8s.isoStep_grantRead_A
#check SecarchAdapterK8s.reachable_stateGrantReadA

#check SecarchAdapterK8s.k8s_no_cross_read_discriminates
#check SecarchAdapterK8s.k8s_no_cross_write_discriminates
#check SecarchAdapterK8s.k8s_shared_surface_controlled_discriminates
#check SecarchAdapterK8s.k8s_complete_mediation_discriminates
#check SecarchAdapterK8s.k8s_default_deny_discriminates
#check SecarchAdapterK8s.k8s_no_bypass_discriminates

#check SecarchAdapterK8s.k8s_isolation_mechanism_necessity
#check SecarchAdapterK8s.k8s_isolation_config_necessity
#check SecarchAdapterK8s.k8s_mediation_mechanism_necessity
#check SecarchAdapterK8s.k8s_mediation_config_necessity
#check SecarchAdapterK8s.k8s_nonvacuity

/-! ## 5. Assumptions.lean：前提账本 -/

#check SecarchAdapterK8s.premises
#check SecarchAdapterK8s.isolationPremises
#check SecarchAdapterK8s.mediationPremises
#check SecarchAdapterK8s.configPremises

/-! ## 6. Compat.lean：能力表与三态裁决 -/

#check SecarchAdapterK8s.networkPolicyCapability
#check SecarchAdapterK8s.rbacCapability
#check SecarchAdapterK8s.auditCapability
#check SecarchAdapterK8s.psaCapability
#check SecarchAdapterK8s.pspRemovedCapability
#check SecarchAdapterK8s.seccompDefaultCapability
#check SecarchAdapterK8s.usernsCapability
#check SecarchAdapterK8s.seccompNotifyCapability
#check SecarchAdapterK8s.capabilities
#check SecarchAdapterK8s.allChecksPass
#check SecarchAdapterK8s.usernsUnsupported
#check SecarchAdapterK8s.networkPolicyMissing
#check SecarchAdapterK8s.compat_applicable_example
#check SecarchAdapterK8s.compat_degraded_example
#check SecarchAdapterK8s.compat_noGo_example

/-! ## 7. Pack 清单结构 -/

#check SecarchAdapterK8s.pack
#check SecarchAdapterK8s.entries
#check SecarchAdapterK8s.entriesIn

/-! ## 8. 公理审计
   只有 `propext` / `Classical.choice` / `Quot.sound` 是允许出现的公理；
   其余任何未证公理都会使审计失败。
-/

#print axioms SecarchAdapterK8s.k8s_config_matches
#print axioms SecarchAdapterK8s.k8s_no_cross_read_instantiated
#print axioms SecarchAdapterK8s.k8s_no_cross_write_instantiated
#print axioms SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated
#print axioms SecarchAdapterK8s.k8s_complete_mediation_instantiated
#print axioms SecarchAdapterK8s.k8s_default_deny_instantiated
#print axioms SecarchAdapterK8s.k8s_no_bypass_instantiated

#print axioms SecarchAdapterK8s.restrictedBaseline_toIsolationConfig_eq
#print axioms SecarchAdapterK8s.restrictedBaseline_toMediationConfig_eq
#print axioms SecarchAdapterK8s.restrictedBaseline_isoMechanismCorrect
#print axioms SecarchAdapterK8s.restrictedBaseline_medMechanismCorrect
#print axioms SecarchAdapterK8s.restrictedBaseline_isolationConfigMatches
#print axioms SecarchAdapterK8s.restrictedBaseline_mediationConfigMatches
#print axioms SecarchAdapterK8s.k8s_config_matches_satisfiable
#print axioms SecarchAdapterK8s.laxBaseline_not_isolationConfigMatches
#print axioms SecarchAdapterK8s.laxBaseline_not_mediationConfigMatches
#print axioms SecarchAdapterK8s.restrictedBaseline_configMatches

#print axioms SecarchAdapterK8s.covers_nil
#print axioms SecarchAdapterK8s.k8s_no_cross_read_satisfiable
#print axioms SecarchAdapterK8s.k8s_no_cross_write_satisfiable
#print axioms SecarchAdapterK8s.k8s_shared_surface_controlled_satisfiable
#print axioms SecarchAdapterK8s.k8s_complete_mediation_satisfiable
#print axioms SecarchAdapterK8s.k8s_default_deny_satisfiable
#print axioms SecarchAdapterK8s.k8s_no_bypass_satisfiable
#print axioms SecarchAdapterK8s.k8s_config_matches_witness

#print axioms SecarchAdapterK8s.defaultThreats_covered
#print axioms SecarchAdapterK8s.readThreat_captured
#print axioms SecarchAdapterK8s.writeThreat_captured
#print axioms SecarchAdapterK8s.grantReadThreat_captured
#print axioms SecarchAdapterK8s.grantWriteThreat_captured
#print axioms SecarchAdapterK8s.revokeThreat_captured
#print axioms SecarchAdapterK8s.grantReadThreat_mem_default
#print axioms SecarchAdapterK8s.badK8sIsolationConfig_mechanismCorrect
#print axioms SecarchAdapterK8s.badK8sIsolationConfig_not_matches
#print axioms SecarchAdapterK8s.isoStep_grantRead_A
#print axioms SecarchAdapterK8s.reachable_stateGrantReadA
#print axioms SecarchAdapterK8s.k8s_no_cross_read_discriminates
#print axioms SecarchAdapterK8s.k8s_no_cross_write_discriminates
#print axioms SecarchAdapterK8s.k8s_shared_surface_controlled_discriminates
#print axioms SecarchAdapterK8s.k8s_complete_mediation_discriminates
#print axioms SecarchAdapterK8s.k8s_default_deny_discriminates
#print axioms SecarchAdapterK8s.k8s_no_bypass_discriminates
#print axioms SecarchAdapterK8s.k8s_isolation_mechanism_necessity
#print axioms SecarchAdapterK8s.k8s_isolation_config_necessity
#print axioms SecarchAdapterK8s.k8s_mediation_mechanism_necessity
#print axioms SecarchAdapterK8s.k8s_mediation_config_necessity
#print axioms SecarchAdapterK8s.k8s_nonvacuity

#print axioms SecarchAdapterK8s.compat_applicable_example
#print axioms SecarchAdapterK8s.compat_degraded_example
#print axioms SecarchAdapterK8s.compat_noGo_example