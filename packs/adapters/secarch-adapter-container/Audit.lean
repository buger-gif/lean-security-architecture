import SecarchAdapterContainer

/-!
# Audit — 公理审计（SPEC §11 / AGENTS R2）

本文件 `#check` 并 `#print axioms` 覆盖：
* `Pack.entries` 全部 `theoremName`（8 条：1 条 config-matches + 7 条实例化）；
* `Assumptions.lean` 的前提账本自检定理；
* `ConfigMatches.lean` 的匹配/判别性/可满足性定理；
* `Theorems.lean` 的实例化定理与伴生结论；
* `Compat.lean` 的三态裁决示例定理。

白名单：`propext`、`Classical.choice`、`Quot.sound`，或无公理。生成器
`packs/scripts/check_packs.py` 会运行本文件并检查输出中没有其它公理。
-/

namespace SecarchAdapterContainer

/-! ## 1. 包条目引用的定理（`Pack.entries` 的 8 个 theoremName） -/

#check @container_strict_config_matches
#check @container_no_cross_read_instantiated
#check @container_no_cross_write_instantiated
#check @container_noninterference_trace_instantiated
#check @container_shared_surface_controlled_instantiated
#check @container_resource_bounded_instantiated
#check @container_access_subset_granted_instantiated
#check @container_no_ambient_authority_instantiated

#print axioms container_strict_config_matches
#print axioms container_no_cross_read_instantiated
#print axioms container_no_cross_write_instantiated
#print axioms container_noninterference_trace_instantiated
#print axioms container_shared_surface_controlled_instantiated
#print axioms container_resource_bounded_instantiated
#print axioms container_access_subset_granted_instantiated
#print axioms container_no_ambient_authority_instantiated

/-! ## 2. ConfigMatches / 配置判别性与可满足性 -/

#check @strictIsoConfigMatches
#check @strictCapConfigMatches
#check @container_premises_satisfiable
#check @container_iso_lax_not_matches
#check @container_cap_lax_not_matches
#check @container_lax_config_not_matches

#print axioms strictIsoConfigMatches
#print axioms strictCapConfigMatches
#print axioms container_premises_satisfiable
#print axioms container_iso_lax_not_matches
#print axioms container_cap_lax_not_matches
#print axioms container_lax_config_not_matches

/-! ## 3. Theorems.lean 的伴生结论（机制必要性 / 空模型覆盖 / 非空洞性） -/

#check @container_emptyThreatModelCovers
#check @container_iso_premises_satisfiable
#check @container_cap_premises_satisfiable
#check @container_iso_nonvacuity
#check @container_iso_mechanism_necessity
#check @container_cap_mechanism_necessity

#print axioms container_emptyThreatModelCovers
#print axioms container_iso_premises_satisfiable
#print axioms container_cap_premises_satisfiable
#print axioms container_iso_nonvacuity
#print axioms container_iso_mechanism_necessity
#print axioms container_cap_mechanism_necessity

/-! ## 4. Assumptions.lean 的前提账本自检 -/

#check @container_premises_registered
#check @container_all_premises_have_ifFalse
#check @container_all_premises_bookkept

#print axioms container_premises_registered
#print axioms container_all_premises_have_ifFalse
#print axioms container_all_premises_bookkept

/-! ## 5. Compat.lean 三态裁决示例 -/

#check @container_compat_table_has_seven
#check @container_compat_all_applicable
#check @container_compat_landlock_degraded
#check @container_compat_bpf_lsm_no_go
#check @container_compat_no_go_absorbs_degraded
#check @container_compat_bpf_lsm_applicable

#print axioms container_compat_table_has_seven
#print axioms container_compat_all_applicable
#print axioms container_compat_landlock_degraded
#print axioms container_compat_bpf_lsm_no_go
#print axioms container_compat_no_go_absorbs_degraded
#print axioms container_compat_bpf_lsm_applicable

/-! ## 6. 快照/模型基础引理与 Pack 结构 -/

#check @mem_defaultCapUniverse
#check @emptyState_init
#check @initializedState_init
#check @strictBaseline_iso_toTheory
#check @strictBaseline_cap_initialCaps
#check @container_entries_count

#print axioms mem_defaultCapUniverse
#print axioms emptyState_init
#print axioms initializedState_init
#print axioms strictBaseline_iso_toTheory
#print axioms strictBaseline_cap_initialCaps
#print axioms container_entries_count

end SecarchAdapterContainer