import SecarchAdapterAgentPlugin.Theorems

/-!
# SecarchAdapterAgentPlugin.Companions — 可满足性见证与判别性反例（SPEC §10 的 P2）

本文件放三类「伴生」结论，证明本包的不变量不是空洞的、配置前提不是免费的：

1. **非空洞性**：`plugin_initialState_nonempty`、`plugin_emptyThreatModelCovers` 与
   两个 `*_premises_satisfiable` 展示契约可同时满足；
2. **配置判别性**：`plugin_optionalWideHookConfig_not_matches`（宽松 hook 快照不满足
   `ConfigMatches`）、`plugin_ambientCapabilityConfig_not_matches`（环境权限非空 →
   不满足 `ConfigMatches`）；
3. **基线行为见证**：基线允许已授权读、拒绝未授权写，说明授权判断不是恒真/恒假。

这些定理同时作为 `Pack.lean` 中 `satisfiableBy` / `discriminates` 的引用目标。
-/

namespace SecarchAdapterAgentPlugin

/-! ## 1. 非空洞性 -/

/-- 初始状态满足初始谓词（不变量有起点）。 -/
theorem plugin_initialState_nonempty : init initialState := rfl

/-- 空威胁模型被平凡覆盖（用于展示 `hCover` 可满足）。 -/
theorem plugin_emptyThreatModelCovers :
    SecarchCore.ThreatModelCovers Step
      ([] : List (SecarchCore.ThreatVector State Event)) := by
  intro tv htv
  simp at htv

/-- hook 侧前提可同时满足：机制正确性（已证）+ 空威胁模型覆盖（平凡）。 -/
theorem plugin_hook_premises_satisfiable :
    ∃ _hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig,
      SecarchCore.ThreatModelCovers Step
        ([] : List (SecarchCore.ThreatVector State Event)) :=
  ⟨hookMechanismCorrect, plugin_emptyThreatModelCovers⟩

/-- capability 侧前提可同时满足：机制正确性（已证）+ 空威胁模型覆盖（平凡）。 -/
theorem plugin_capability_premises_satisfiable :
    ∃ _hMech : SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig,
      SecarchCore.ThreatModelCovers Step
        ([] : List (SecarchCore.ThreatVector State Event)) :=
  ⟨capMechanismCorrect, plugin_emptyThreatModelCovers⟩

/-! ## 2. 配置判别性反例 -/

/-- 宽松 hook 快照**不**满足 `ConfigMatches`：默认动作是 `allow` 而非 `deny`。

（另一个独立原因是 `plugin.fail_closed = false`；这里用 `default_deny` 字段判别。） -/
theorem plugin_optionalWideHookConfig_not_matches :
    ¬ SecarchHook.ConfigMatches hookMechanism optionalWideHookConfig := by
  intro h
  exact absurd h.default_deny (by decide)

/-- 环境权限非空的 capability 配置（反例配置）：在基线上追加环境 admin 权限。 -/
def ambientCapabilityConfig : SecarchCapability.Config :=
  { minimalCapabilityConfig with ambientCaps := fun _ => [.admin 0] }

/-- 含环境权限的配置**不**满足 `ConfigMatches`（`no_ambient` 字段被破坏）。 -/
theorem plugin_ambientCapabilityConfig_not_matches :
    ¬ SecarchCapability.ConfigMatches capMechanism ambientCapabilityConfig := by
  intro h
  exact absurd (h.no_ambient 0) (by decide)

/-! ## 3. 基线行为见证 -/

/-- 基线状态下，未授予的工作区写操作**不**被授权（`plugin.allowlist` 只给读）。 -/
theorem plugin_ungranted_write_denied :
    ¬ Authorized initialState (.toolCall 0 .writeWorkspace) := by
  intro h
  exact absurd h.2 (by decide)

/-- 基线状态下，已授予的工作区读操作被授权。 -/
theorem plugin_granted_read_allowed :
    Authorized initialState (.toolCall agentPrincipal .readWorkspace) := by
  exact ⟨by decide, by decide⟩

end SecarchAdapterAgentPlugin