import SecarchScenarioParserDifferential

/-!
# SecarchScenarioParserDifferential.Audit — 公理审计

本文件对场景包的**全部公开定理**（Pack 条目的 `theoremName`、TM/Coverage/
Scenario 的模块定理、Assumptions/Pack 的自检定理）逐一执行 `#print axioms`。

验收标准（仓库规则 R2 / packs/SPEC.md §11）：

* 每个定理的公理集 ⊆ `{propext, Classical.choice, Quot.sound}`；
* 无占位证明、无自定义公理；
* 无编译器逃逸、无不透明实现绑定、无求值逃逸（SPEC 禁止项）。

`Audit.lean` 只读包入口，不引入新公理；由 `lake env lean Audit.lean` 检查。
-/

namespace SecarchScenarioParserDifferential

/-! ## 1. TM：组合场景与威胁向量 -/

#print axioms strictTriple
#print axioms laxTriple
#print axioms cacheRawTriple
#print axioms looseFramingTriple
#print axioms scenarioInit
#print axioms initialScenarioState
#print axioms initialState_init
#print axioms scenarioStep_login_java
#print axioms scenarioStep_login_python
#print axioms scenarioStep_login_go
#print axioms scenarioStep_forward_java
#print axioms scenarioStep_forward_python
#print axioms scenarioStep_forward_go
#print axioms scenarioStep_route_java
#print axioms scenarioStep_route_python
#print axioms scenarioStep_check_java
#print axioms scenarioStep_cacheGet_go
#print axioms rawCaseFold
#print axioms rawCaseFold_target
#print axioms specPd01
#print axioms specPd02
#print axioms specPd03
#print axioms specPd04
#print axioms specPd05
#print axioms specPd06
#print axioms specPd07
#print axioms specs
#print axioms tm
#print axioms captured_pd01
#print axioms captured_pd02
#print axioms captured_pd03
#print axioms captured_pd04
#print axioms captured_pd05
#print axioms captured_pd06
#print axioms captured_pd07
#print axioms captured
#print axioms specs_length
#print axioms tm_length
#print axioms tm_nonempty

/-! ## 2. Coverage：分量覆盖、桥接与逐向量可达性 -/

#print axioms attack_closure_subset_step
#print axioms coverage
#print axioms reachable_mono
#print axioms reachable_of_attack_closure
#print axioms initialScenarioState_reachable
#print axioms component_mechanism_correct_java
#print axioms component_mechanism_correct_python
#print axioms component_mechanism_correct_go
#print axioms component_config_matches_java
#print axioms component_config_matches_python
#print axioms component_config_matches_go
#print axioms component_view_agreement_java
#print axioms component_view_agreement_python
#print axioms component_view_agreement_go
#print axioms coverage_pd01
#print axioms coverage_pd02
#print axioms coverage_pd03
#print axioms coverage_pd04
#print axioms coverage_pd05
#print axioms coverage_pd06
#print axioms coverage_pd07
#print axioms coverage_summary
#print axioms pd_tv01_reachable
#print axioms pd_tv02_reachable
#print axioms pd_tv03_reachable
#print axioms pd_tv04_reachable
#print axioms pd_tv05_reachable
#print axioms pd_tv06_reachable
#print axioms pd_tv07_reachable
#print axioms attack_closure_nonempty
#print axioms coverage_tm_length
#print axioms coverage_tm_nonempty

/-! ## 3. Scenario：端到端定理与见证/反例 -/

#print axioms universalThreat
#print axioms universalThreat_captured
#print axioms universalClosure_eq
#print axioms universalThreat_covers
#print axioms component_normalize_idempotent
#print axioms component_canonical_agreement
#print axioms component_no_differential_bypass
#print axioms component_no_route_confusion
#print axioms component_no_cache_confusion
#print axioms component_no_smuggling
#print axioms reachable_java
#print axioms reachable_python
#print axioms reachable_go
#print axioms noDifferentialBypassAll
#print axioms noRouteConfusionAll
#print axioms noCacheConfusionAll
#print axioms noSmugglingAll
#print axioms normalizeIdempotentAll
#print axioms canonicalAgreementAll
#print axioms attack_closure_le_scenario_step
#print axioms scenario_parser_differential_no_differential_bypass
#print axioms scenario_parser_differential_no_route_confusion
#print axioms scenario_parser_differential_no_cache_confusion
#print axioms scenario_parser_differential_no_smuggling
#print axioms scenario_parser_differential_normalize_idempotent
#print axioms scenario_parser_differential_canonical_agreement
#print axioms scenario_parser_differential_strict_java
#print axioms scenario_parser_differential_strict_python
#print axioms scenario_parser_differential_strict_go
#print axioms scenario_parser_differential_all_properties
#print axioms scenario_parser_differential_initial_state_nonempty
#print axioms scenario_parser_differential_attack_closure_nonempty
#print axioms scenario_parser_differential_lax_bypass_witness
#print axioms scenario_parser_differential_strict_bypass_unreachable
#print axioms scenario_parser_differential_strict_smuggling_blocked
#print axioms scenario_parser_differential_mechanism_necessity
#print axioms scenario_parser_differential_config_discriminator
#print axioms scenario_parser_differential_premises_satisfiable
#print axioms scenario_parser_differential_backends_satisfiable

/-! ## 4. Assumptions：前提账本自检 -/

#print axioms nginxComponent
#print axioms tomcatComponent
#print axioms cpythonComponent
#print axioms goComponent
#print axioms httpSpecComponent
#print axioms versionConstraints
#print axioms premises
#print axioms premiseIds
#print axioms premises_length
#print axioms premises_complete
#print axioms premises_have_ifFalse
#print axioms premises_have_component
#print axioms premise_ids_nodup
#print axioms premiseIds_eq
#print axioms versionConstraints_length
#print axioms premises_cover_required_ids

/-! ## 5. Pack：包清单与条目自检 -/

#print axioms pack
#print axioms nginxStrictConfig
#print axioms tomcatStrictConfig
#print axioms pythonStrictConfig
#print axioms goStrictConfig
#print axioms entries
#print axioms entries_length
#print axioms entries_all_modelChecked
#print axioms entries_all_evidence_model
#print axioms entries_all_premises_nonempty
#print axioms entries_all_satisfiableBy
#print axioms entries_all_reviewedAt
#print axioms pack_id
#print axioms pack_version
#print axioms pack_license
#print axioms pack_reviewedAt

end SecarchScenarioParserDifferential