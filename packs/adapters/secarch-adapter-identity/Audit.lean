import SecarchAdapterIdentity

/-!
# SecarchAdapterIdentity.Audit — 公理审计

对 `Pack.lean` 中全部 8 条 `theoremName`，以及 `Model` / `ConfigMatches` / `Compat` /
`Theorems` / `Companions` 中的全部定理执行 `#print axioms`（`Assumptions` / `Snapshot`
只有 def，无定理可审）。

通过标准（SPEC §11 / `AGENTS.md` R2）：每个声明输出
`'Name' does not depend on any axioms`，或只依赖白名单
`propext`、`Classical.choice`、`Quot.sound`。任何 `sorryAx` / 自定义 `axiom` 即失败。
-/

-- Pack 条目 theoremName（8 条）
#print axioms SecarchAdapterIdentity.oidcRsaBaseline_configMatches
#print axioms SecarchAdapterIdentity.oidcEs256Baseline_configMatches
#print axioms SecarchAdapterIdentity.identity_auth_binding_instantiated_rs256
#print axioms SecarchAdapterIdentity.identity_token_context_bound_instantiated_rs256
#print axioms SecarchAdapterIdentity.identity_replay_impossible_instantiated_rs256
#print axioms SecarchAdapterIdentity.identity_confused_deputy_impossible_instantiated_rs256
#print axioms SecarchAdapterIdentity.identity_auth_binding_instantiated_es256
#print axioms SecarchAdapterIdentity.identity_token_context_bound_instantiated_es256

-- Model
#print axioms SecarchAdapterIdentity.init_emptyState

-- ConfigMatches（Pack 已覆盖 2 条；这里补算法敏捷性与可满足性）
#print axioms SecarchAdapterIdentity.identity_algorithm_agility
#print axioms SecarchAdapterIdentity.identity_config_matches_satisfiable
#print axioms SecarchAdapterIdentity.identity_baselines_differ_only_in_alg

-- Compat（三态裁决）
#print axioms SecarchAdapterIdentity.identity_applicable
#print axioms SecarchAdapterIdentity.identity_degraded
#print axioms SecarchAdapterIdentity.identity_noGo
#print axioms SecarchAdapterIdentity.identity_noGo_of_blocked

-- Theorems：Pack 已覆盖全部 6 条实例化，无额外定理

-- Companions（P2 伴生定理：配置必要性 / 机制必要性 / 可满足性 / 区分反例）
#print axioms SecarchAdapterIdentity.laxNoAudience_not_config_matches
#print axioms SecarchAdapterIdentity.lax_checkToken_eq
#print axioms SecarchAdapterIdentity.lax_auth_step
#print axioms SecarchAdapterIdentity.lax_accept_step
#print axioms SecarchAdapterIdentity.lax_bound_reachable
#print axioms SecarchAdapterIdentity.lax_accepted_reachable
#print axioms SecarchAdapterIdentity.lax_no_audience_breaks_token_context_bound
#print axioms SecarchAdapterIdentity.identity_config_necessity
#print axioms SecarchAdapterIdentity.badInit_not_correct
#print axioms SecarchAdapterIdentity.badInit_not_invariant
#print axioms SecarchAdapterIdentity.identity_mechanism_necessity
#print axioms SecarchAdapterIdentity.identity_auth_binding_satisfiable
#print axioms SecarchAdapterIdentity.identity_token_context_bound_satisfiable
#print axioms SecarchAdapterIdentity.identity_replay_impossible_satisfiable
#print axioms SecarchAdapterIdentity.identity_confused_deputy_impossible_satisfiable
#print axioms SecarchAdapterIdentity.identity_auth_binding_discriminates
#print axioms SecarchAdapterIdentity.identity_token_context_bound_discriminates
#print axioms SecarchAdapterIdentity.identity_replay_impossible_discriminates
#print axioms SecarchAdapterIdentity.identity_confused_deputy_impossible_discriminates