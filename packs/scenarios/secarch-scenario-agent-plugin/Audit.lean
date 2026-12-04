import SecarchScenarioAgentPlugin

/-!
# Audit — 公理审计清单

对场景包全部对外定理执行 `#print axioms`。审计标准：只允许
`propext` / `Classical.choice` / `Quot.sound`，或输出「does not depend on any
axioms」。本包不引入任何公理，全部定理为构造性证明。

覆盖范围：
* `Pack.lean` 全部 `theoremName`（6 条端到端定理）；
* `TM.lean` / `Coverage.lean` / `Scenario.lean` / `Assumptions.lean` 全部定理。
-/

/-! ## Pack 条目 theoremName（layer := "scenario"） -/
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_completeness
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_no_unmediated_effect
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_escape_impossible
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_effect_bounded
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_access_subset_granted
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_no_ambient_authority

/-! ## TM.lean -/
#print axioms SecarchScenarioAgentPlugin.tm_eq_specs_map
#print axioms SecarchScenarioAgentPlugin.tm_length
#print axioms SecarchScenarioAgentPlugin.captured_prompt_injection
#print axioms SecarchScenarioAgentPlugin.captured_unhooked_surface
#print axioms SecarchScenarioAgentPlugin.captured_sandbox_escape
#print axioms SecarchScenarioAgentPlugin.captured_privilege_borrowing
#print axioms SecarchScenarioAgentPlugin.captured_ambient_authority
#print axioms SecarchScenarioAgentPlugin.all_vectors_captured

/-! ## Coverage.lean -/
#print axioms SecarchScenarioAgentPlugin.coverage
#print axioms SecarchScenarioAgentPlugin.coverage_specs
#print axioms SecarchScenarioAgentPlugin.coverage_prompt_injection
#print axioms SecarchScenarioAgentPlugin.coverage_unhooked_surface
#print axioms SecarchScenarioAgentPlugin.coverage_sandbox_escape
#print axioms SecarchScenarioAgentPlugin.coverage_privilege_borrowing
#print axioms SecarchScenarioAgentPlugin.coverage_ambient_authority
#print axioms SecarchScenarioAgentPlugin.attack_closure_subset_step
#print axioms SecarchScenarioAgentPlugin.tm_nonempty
#print axioms SecarchScenarioAgentPlugin.witness_prompt_injection
#print axioms SecarchScenarioAgentPlugin.witness_unhooked_surface
#print axioms SecarchScenarioAgentPlugin.witness_sandbox_escape
#print axioms SecarchScenarioAgentPlugin.witness_privilege_borrowing
#print axioms SecarchScenarioAgentPlugin.witness_ambient_authority
#print axioms SecarchScenarioAgentPlugin.tm_nonvacuous

/-! ## Scenario.lean -/
#print axioms SecarchScenarioAgentPlugin.attackClosure_subset_step
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_all_properties
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_initialState_nonempty
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_mechanism_premises_satisfiable
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_premises_satisfiable
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_config_matches
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_config_discriminator
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_config_discriminator
#print axioms SecarchScenarioAgentPlugin.scenario_agent_plugin_attack_closure_nonempty

/-! ## Assumptions.lean -/
#print axioms SecarchScenarioAgentPlugin.premises_length
#print axioms SecarchScenarioAgentPlugin.premises_complete
#print axioms SecarchScenarioAgentPlugin.premise_ids_nodup

/-! ## Pack.lean -/
#print axioms SecarchScenarioAgentPlugin.entries_all_scenario