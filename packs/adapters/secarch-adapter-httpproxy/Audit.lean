import SecarchAdapterHttpProxy

/-!
# Audit — 公理审计（SPEC §11 / AGENTS R2）

本文件 `#check` 并 `#print axioms` 覆盖：

* `Pack.entries` 全部 `theoremName`（9 条：3 条 config-matches + 6 条实例化）；
* 全部 `satisfiableBy` / `discriminates` 伴随定理；
* `ConfigMatches.lean` 的匹配、策略分离与反例定理；
* `Companions.lean` 的六条 `discriminates`、机制必要性、配置必要性、非空洞性；
* `Assumptions.lean` 的前提账本自检；
* `Compat.lean` 的三态裁决；
* `Snapshot.lean` / `Model.lean` 的配置引理与 `Pack.entries` 计数。

白名单：`propext`、`Classical.choice`、`Quot.sound`，或无公理依赖。生成器
`packs/scripts/check_packs.py` 会运行本文件并检查输出中没有其它公理。
-/

namespace SecarchAdapterHttpProxy

/-! ## 1. 包条目引用的定理（`Pack.entries` 的 9 个 theoremName） -/

#check @strictJavaConfigMatches
#check @strictPythonConfigMatches
#check @strictGoConfigMatches
#check @canonicalization_idempotent_instantiated
#check @canonicalization_canonical_agreement_instantiated
#check @canonicalization_no_differential_bypass_instantiated
#check @canonicalization_no_route_confusion_instantiated
#check @canonicalization_no_cache_confusion_instantiated
#check @canonicalization_no_smuggling_instantiated

#print axioms strictJavaConfigMatches
#print axioms strictPythonConfigMatches
#print axioms strictGoConfigMatches
#print axioms canonicalization_idempotent_instantiated
#print axioms canonicalization_canonical_agreement_instantiated
#print axioms canonicalization_no_differential_bypass_instantiated
#print axioms canonicalization_no_route_confusion_instantiated
#print axioms canonicalization_no_cache_confusion_instantiated
#print axioms canonicalization_no_smuggling_instantiated

/-! ## 2. `satisfiableBy` 伴随定理（9 条） -/

#check @strictJava_config_matches_satisfiable
#check @strictPython_config_matches_satisfiable
#check @strictGo_config_matches_satisfiable
#check @canonicalization_idempotent_satisfiable
#check @canonicalization_canonical_agreement_satisfiable
#check @canonicalization_no_differential_bypass_satisfiable
#check @canonicalization_no_route_confusion_satisfiable
#check @canonicalization_no_cache_confusion_satisfiable
#check @canonicalization_no_smuggling_satisfiable

#print axioms strictJava_config_matches_satisfiable
#print axioms strictPython_config_matches_satisfiable
#print axioms strictGo_config_matches_satisfiable
#print axioms canonicalization_idempotent_satisfiable
#print axioms canonicalization_canonical_agreement_satisfiable
#print axioms canonicalization_no_differential_bypass_satisfiable
#print axioms canonicalization_no_route_confusion_satisfiable
#print axioms canonicalization_no_cache_confusion_satisfiable
#print axioms canonicalization_no_smuggling_satisfiable

/-! ## 3. `discriminates` 伴随定理（6 条存在性 + 3 条配置判别性） -/

#check @canonicalization_idempotent_discriminates
#check @canonicalization_canonical_agreement_discriminates
#check @canonicalization_no_differential_bypass_discriminates
#check @canonicalization_no_route_confusion_discriminates
#check @canonicalization_no_cache_confusion_discriminates
#check @canonicalization_no_smuggling_discriminates
#check @laxBackendDecodes_not_matches
#check @laxAgreement_not_matches
#check @laxDotSegment_not_matches
#check @laxNonIdem_not_matches

#print axioms canonicalization_idempotent_discriminates
#print axioms canonicalization_canonical_agreement_discriminates
#print axioms canonicalization_no_differential_bypass_discriminates
#print axioms canonicalization_no_route_confusion_discriminates
#print axioms canonicalization_no_cache_confusion_discriminates
#print axioms canonicalization_no_smuggling_discriminates
#print axioms laxBackendDecodes_not_matches
#print axioms laxAgreement_not_matches
#print axioms laxDotSegment_not_matches
#print axioms laxNonIdem_not_matches

/-! ## 4. 必要性、非空洞性与反例路径 -/

#check @mechanism_necessity
#check @config_necessity
#check @nonvacuity
#check @looseFraming_not_correct
#check @laxCacheRaw_not_correct
#check @laxBackendDecodes_differential_fails
#check @laxDotSegment_route_confusion_fails
#check @laxCacheRaw_cache_confusion_fails
#check @looseFraming_smuggling_fails
#check @laxNonIdem_idempotent_fails
#check @laxAgreement_agreement_fails

#print axioms mechanism_necessity
#print axioms config_necessity
#print axioms nonvacuity
#print axioms looseFraming_not_correct
#print axioms laxCacheRaw_not_correct
#print axioms laxBackendDecodes_differential_fails
#print axioms laxDotSegment_route_confusion_fails
#print axioms laxCacheRaw_cache_confusion_fails
#print axioms looseFraming_smuggling_fails
#print axioms laxNonIdem_idempotent_fails
#print axioms laxAgreement_agreement_fails

/-! ## 5. 机制契约与配置匹配 -/

#check @deploymentMechanism_correct
#check @strictJavaMechanismCorrect
#check @strictPythonMechanismCorrect
#check @strictGoMechanismCorrect
#check @configMatches_of_aligned
#check @aligned_deployment_mechanism_correct
#check @strictJava_cache
#check @strictJava_framing
#check @strictPython_cache
#check @strictPython_framing
#check @strictGo_cache
#check @strictGo_framing
#check @laxCacheRaw_mode
#check @laxBackendDecodes_raw
#check @looseFraming_accepts_conflict
#check @looseFraming_backend_rejects
#check @strictJava_rejects_conflict

#print axioms deploymentMechanism_correct
#print axioms strictJavaMechanismCorrect
#print axioms strictPythonMechanismCorrect
#print axioms strictGoMechanismCorrect
#print axioms configMatches_of_aligned
#print axioms aligned_deployment_mechanism_correct
#print axioms strictJava_cache
#print axioms strictJava_framing
#print axioms laxCacheRaw_mode
#print axioms laxBackendDecodes_raw
#print axioms looseFraming_accepts_conflict
#print axioms looseFraming_backend_rejects

/-! ## 6. 前提账本自检 -/

#check @premises_registered
#check @all_premises_have_ifFalse
#check @all_premises_bookkept
#check @premiseIds_count
#check @versionConstraints_count

#print axioms premises_registered
#print axioms all_premises_have_ifFalse
#print axioms all_premises_bookkept
#print axioms premiseIds_count
#print axioms versionConstraints_count

/-! ## 7. Compat 三态裁决 -/

#check @capabilities_applicable
#check @capabilities_degraded_when_merge_slashes_missing
#check @capabilities_noGo_when_framing_missing
#check @hardRequirements_applicable
#check @hardRequirement_missing_noGo
#check @applicable_and
#check @capabilities_count
#check @capabilityIds_count
#check @hardRequirements_count

#print axioms capabilities_applicable
#print axioms capabilities_degraded_when_merge_slashes_missing
#print axioms capabilities_noGo_when_framing_missing
#print axioms hardRequirements_applicable
#print axioms hardRequirement_missing_noGo
#print axioms applicable_and
#print axioms capabilities_count
#print axioms capabilityIds_count
#print axioms hardRequirements_count

/-! ## 8. Pack 结构与策略基础引理 -/

#check @entries_count
#check @servletPolicy_idempotent
#check @wsgiPolicy_idempotent
#check @goPolicy_idempotent
#check @nonIdemDecodePolicy_not_idempotent
#check @framingWith_reject_of_conflict

#print axioms entries_count
#print axioms servletPolicy_idempotent
#print axioms wsgiPolicy_idempotent
#print axioms goPolicy_idempotent
#print axioms nonIdemDecodePolicy_not_idempotent
#print axioms framingWith_reject_of_conflict

/-! ## 9. SecarchMediation 鉴权链实例化（可选扩展） -/

#check @complete_mediation_instantiated
#check @no_bypass_instantiated

#print axioms complete_mediation_instantiated
#print axioms no_bypass_instantiated

end SecarchAdapterHttpProxy