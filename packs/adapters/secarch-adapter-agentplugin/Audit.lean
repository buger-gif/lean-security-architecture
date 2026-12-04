import SecarchAdapterAgentPlugin

/-!
# SecarchAdapterAgentPlugin.Audit — 公理审计

对 `Pack.lean` 中全部 `theoremName`，以及 `Snapshot` / `Model` / `ConfigMatches` /
`Assumptions`（无定理，前提账本为 def）/ `Compat` / `Theorems` / `Companions` 中的
全部定理执行 `#print axioms`。

通过标准（SPEC §11 / `AGENTS.md` R2）：每个声明输出
`'Name' does not depend on any axioms`，或只依赖白名单
`propext`、`Classical.choice`、`Quot.sound`。任何 `sorryAx` / 自定义 `axiom` 即失败。
-/

-- Pack 条目 theoremName
#print axioms SecarchAdapterAgentPlugin.hookConfigMatches
#print axioms SecarchAdapterAgentPlugin.plugin_hook_completeness_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_no_unmediated_effect_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_escape_impossible_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_effect_bounded_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_access_subset_granted_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_no_ambient_authority_instantiated

-- Snapshot
#print axioms SecarchAdapterAgentPlugin.ofSurface_mem_mediatedHookPoints

-- Model
#print axioms SecarchAdapterAgentPlugin.effectSurface_toEffect_mem_mediatedSurfaces
#print axioms SecarchAdapterAgentPlugin.hookMechanismCorrect
#print axioms SecarchAdapterAgentPlugin.capMechanismCorrect

-- ConfigMatches
#print axioms SecarchAdapterAgentPlugin.mem_capabilityUniverseMinimal
#print axioms SecarchAdapterAgentPlugin.mem_capabilityUniverseDerived
#print axioms SecarchAdapterAgentPlugin.capabilityInitialCaps_subset
#print axioms SecarchAdapterAgentPlugin.derivedReadOnlyInitialCaps_subset
#print axioms SecarchAdapterAgentPlugin.capabilityConfigMatches
#print axioms SecarchAdapterAgentPlugin.derivedReadOnlyConfigMatches

-- Compat
#print axioms SecarchAdapterAgentPlugin.baselineVerdict
#print axioms SecarchAdapterAgentPlugin.degradedVerdict
#print axioms SecarchAdapterAgentPlugin.blockedVerdict
#print axioms SecarchAdapterAgentPlugin.plugin_noGo_of_blocked

-- Theorems（Pack 已覆盖 6 条；这里补第二份能力快照的 2 条）
#print axioms SecarchAdapterAgentPlugin.plugin_access_subset_granted_derived_instantiated
#print axioms SecarchAdapterAgentPlugin.plugin_no_ambient_authority_derived_instantiated

-- Companions（P2 伴生定理）
#print axioms SecarchAdapterAgentPlugin.plugin_initialState_nonempty
#print axioms SecarchAdapterAgentPlugin.plugin_emptyThreatModelCovers
#print axioms SecarchAdapterAgentPlugin.plugin_hook_premises_satisfiable
#print axioms SecarchAdapterAgentPlugin.plugin_capability_premises_satisfiable
#print axioms SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches
#print axioms SecarchAdapterAgentPlugin.plugin_ambientCapabilityConfig_not_matches
#print axioms SecarchAdapterAgentPlugin.plugin_ungranted_write_denied
#print axioms SecarchAdapterAgentPlugin.plugin_granted_read_allowed
