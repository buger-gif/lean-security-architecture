import SecarchScenarioAgentPlugin.Coverage
import SecarchAdapterAgentPlugin.Theorems

/-!
# SecarchScenarioAgentPlugin.Scenario — 端到端场景定理

本文件把三层证据组合成场景级结论：

1. **机制正确性前提**：适配器已证 `hookMechanismCorrect` /
   `capMechanismCorrect`（`packs/adapters/secarch-adapter-agentplugin/SecarchAdapterAgentPlugin/Model.lean`）；
2. **配置匹配**：适配器已证 `hookConfigMatches` / `capabilityConfigMatches`
   （同目录 `ConfigMatches.lean`，配置常量来自 `Snapshot.lean`）；
3. **场景威胁覆盖**：本包 `Coverage.coverage : ThreatModelCovers Step tm`。

把三者喂给适配器已实例化的 4 条 hook 定理 + 2 条 capability 定理，得到场景
威胁模型下的端到端结论。攻击闭包形状保留为
`attackClosure := fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'`，
即「场景威胁模型中的任一攻击迁移」；这正是 `SecarchCore.attacks_preserve_invariant`
所需要的 `hStep` 形状（见 `attackClosure_subset_step`）。

结论覆盖任务要求的六项性质：

| # | 定理 | 性质 |
|---|------|------|
| 1 | `scenario_agent_plugin_hook_completeness` | hook 完整性（所有效果事件都经过注册的钩子点） |
| 2 | `scenario_agent_plugin_no_unmediated_effect` | 无未中介副作用 |
| 3 | `scenario_agent_plugin_escape_impossible` | 不可逃逸（不存在绕过 hook 的效果路径） |
| 4 | `scenario_agent_plugin_effect_bounded` | 效果有界（效果落在允许中介面内且被允许） |
| 5 | `scenario_agent_plugin_access_subset_granted` | 访问最小（使用 ⊆ 调用主体持有） |
| 6 | `scenario_agent_plugin_no_ambient_authority` | 无环境权限（被认可 ⊆ 显式持有） |

另附场景层前提可满足性 / 配置反例（Pack.lean 的 `satisfiableBy` /
`discriminates` 引用）。
-/

namespace SecarchScenarioAgentPlugin

open SecarchAdapterAgentPlugin

/-- 场景攻击闭包：场景威胁模型中的任一攻击迁移。端到端定理的不变量在这一
迁移关系上成立，保持理论包与适配器的攻击闭包形状。 -/
def attackClosure : State → Event → State → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'

/-- 攻击闭包包含于系统迁移（`Coverage.attack_closure_subset_step` 的别名，
供阅读端到端定理时对照）。 -/
theorem attackClosure_subset_step :
    ∀ {s e s'}, attackClosure s e s' → Step s e s' :=
  attack_closure_subset_step

/-! ## hook 组：4 条端到端定理 -/

/-- **端到端 1（hook 完整性）**：在场景威胁模型 `tm` 下，agent 插件运行时
对所有效果事件都经过已注册的 hook 点。 -/
theorem scenario_agent_plugin_hook_completeness :
    SecarchCore.Invariant attackClosure init
      (SecarchHook.HookComplete hookMechanism strictHookConfig) :=
  plugin_hook_completeness_instantiated tm hookMechanismCorrect coverage

/-- **端到端 2（无未中介副作用）**：在场景威胁模型 `tm` 下，不存在不经
hook 中介的效果事件。 -/
theorem scenario_agent_plugin_no_unmediated_effect :
    SecarchCore.Invariant attackClosure init
      (SecarchHook.NoUnmediatedEffect hookMechanism strictHookConfig) :=
  plugin_no_unmediated_effect_instantiated tm hookMechanismCorrect coverage

/-- **端到端 3（不可逃逸）**：在场景威胁模型 `tm` 下，不存在绕过 hook 中
介的效果路径。 -/
theorem scenario_agent_plugin_escape_impossible :
    SecarchCore.Invariant attackClosure init
      (SecarchHook.NoEscape hookMechanism strictHookConfig) :=
  plugin_escape_impossible_instantiated tm hookMechanismCorrect coverage

/-- **端到端 4（效果有界）**：在场景威胁模型 `tm` 下，每个效果都落在配置允
许的中介面内且被 hook 允许。 -/
theorem scenario_agent_plugin_effect_bounded :
    SecarchCore.Invariant attackClosure init
      (SecarchHook.EffectBounded hookMechanism strictHookConfig) :=
  plugin_effect_bounded_instantiated tm hookMechanismCorrect coverage

/-! ## capability 组：2 条端到端定理 -/

/-- **端到端 5（访问最小）**：在场景威胁模型 `tm` 下，每次工具调用使用的权
限都属于调用主体当前持有的权限。 -/
theorem scenario_agent_plugin_access_subset_granted :
    SecarchCore.Invariant attackClosure init
      (SecarchCapability.AccessSubsetGranted capMechanism) :=
  plugin_access_subset_granted_instantiated tm capMechanismCorrect coverage

/-- **端到端 6（无环境权限）**：在场景威胁模型 `tm` 下，机制认可的权限都是
主体显式持有的权限，没有 ambient authority 来源。 -/
theorem scenario_agent_plugin_no_ambient_authority :
    SecarchCore.Invariant attackClosure init
      (SecarchCapability.NoAmbientAuthority capMechanism) :=
  plugin_no_ambient_authority_instantiated tm capMechanismCorrect coverage

/-! ## 汇总定理与前提/反例见证 -/

/-- **端到端汇总**：在场景威胁模型 `tm` 下，六项性质同时成立。 -/
theorem scenario_agent_plugin_all_properties :
    SecarchCore.Invariant attackClosure init
      (fun s =>
        SecarchHook.HookComplete hookMechanism strictHookConfig s ∧
        SecarchHook.NoUnmediatedEffect hookMechanism strictHookConfig s ∧
        SecarchHook.NoEscape hookMechanism strictHookConfig s ∧
        SecarchHook.EffectBounded hookMechanism strictHookConfig s ∧
        SecarchCapability.AccessSubsetGranted capMechanism s ∧
        SecarchCapability.NoAmbientAuthority capMechanism s) := by
  intro s hs
  exact
    ⟨scenario_agent_plugin_hook_completeness s hs,
     scenario_agent_plugin_no_unmediated_effect s hs,
     scenario_agent_plugin_escape_impossible s hs,
     scenario_agent_plugin_effect_bounded s hs,
     scenario_agent_plugin_access_subset_granted s hs,
     scenario_agent_plugin_no_ambient_authority s hs⟩

/-- 初始状态非空（`init` 可满足）。 -/
theorem scenario_agent_plugin_initialState_nonempty : init initialState := rfl

/-- 场景层机制前提可满足：存在 hook 机制正确性见证，且威胁模型覆盖性成立
（`Pack.lean` hook 组条目的 `satisfiableBy`）。 -/
theorem scenario_agent_plugin_mechanism_premises_satisfiable :
    ∃ _hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig,
      SecarchCore.ThreatModelCovers Step tm :=
  ⟨hookMechanismCorrect, coverage⟩

/-- 场景层 capability 机制前提可满足（`Pack.lean` capability 组条目的
`satisfiableBy`）。 -/
theorem scenario_agent_plugin_capability_premises_satisfiable :
    ∃ _hMech : SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig,
      SecarchCore.ThreatModelCovers Step tm :=
  ⟨capMechanismCorrect, coverage⟩

/-- 场景层配置匹配见证（`hCfg` 由已证常量直接给出）。 -/
theorem scenario_agent_plugin_config_matches :
    SecarchHook.ConfigMatches hookMechanism strictHookConfig ∧
      SecarchCapability.ConfigMatches capMechanism minimalCapabilityConfig :=
  ⟨hookConfigMatches, capabilityConfigMatches⟩

/-- **配置反例（hook 组）**：若把 hook 配置放宽为不做 fail-closed 的
`optionalWideHookConfig`，配置匹配不再成立——端到端定理的 `hCfg` 前提是实质的
（`Pack.lean` hook 组 `discriminates`）。 -/
theorem scenario_agent_plugin_hook_config_discriminator :
    ¬ SecarchHook.ConfigMatches hookMechanism optionalWideHookConfig :=
  fun h => absurd h.default_deny (by decide)

/-- 放宽的环境权限配置反例：给每个主体环境授予 `.admin 0`。 -/
def scenarioAmbientCapabilityConfig : SecarchCapability.Config :=
  { minimalCapabilityConfig with ambientCaps := fun _ => [.admin 0] }

/-- **配置反例（capability 组）**：环境权限非空时 `ConfigMatches` 不成立——
capability 组 `hCfg` 前提是实质的（`Pack.lean` capability 组 `discriminates`）。 -/
theorem scenario_agent_plugin_capability_config_discriminator :
    ¬ SecarchCapability.ConfigMatches capMechanism scenarioAmbientCapabilityConfig :=
  fun h => absurd (h.no_ambient 0) (by decide)

/-- 攻击闭包非空（初始状态上存在场景攻击实例）。 -/
theorem scenario_agent_plugin_attack_closure_nonempty :
    ∃ e s', attackClosure initialState e s' := by
  refine ⟨.toolCall agentPrincipal .spawnTool,
    { initialState with journal := initialState.journal ++ [.spawnTool] }, ?_⟩
  exact ⟨toVector specPromptInjection, by simp [tm], witness_prompt_injection⟩

end SecarchScenarioAgentPlugin