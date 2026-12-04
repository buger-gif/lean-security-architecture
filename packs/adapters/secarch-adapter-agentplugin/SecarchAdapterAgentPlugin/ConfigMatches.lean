import SecarchAdapterAgentPlugin.Model

/-!
# SecarchAdapterAgentPlugin.ConfigMatches — 配置快照与机制前提的匹配证明

本文件证明：`Snapshot.lean` 中的**基线**配置快照与 `Model.lean` 中的机制投影满足
两个理论包的配置契约 `ConfigMatches`（SPEC §6 的 `config_matches` 条目）：

* `hookConfigMatches`：严格基线 hook 配置 ↔ `hookMechanism`；
* `capabilityConfigMatches`：最小权限 capability 配置 ↔ `capMechanism`；
* `derivedReadOnlyConfigMatches`：「含派生只读」capability 配置 ↔ `capMechanism`
  （第二份 capability 快照，说明同一机制可承载两种授权策略）。

这三个定理是**真实证明**：每个 `ConfigMatches` 字段都要么由机制定义直接给出，
要么由权限全域的封闭性引理推出。宽松 hook 配置（`optionalWideHookConfig`）**不**
满足 `ConfigMatches`，反例见 `Companions.lean`。
-/

namespace SecarchAdapterAgentPlugin

/-! ## hook 侧配置匹配 -/

/-- 严格基线 hook 配置与 `hookMechanism` 匹配。

逐字段对应：

* `surfaces_covered`：`ToolOp` 只有 4 个操作，效果面都落在 fs/proc/ipc；
* `hooked_within_allowed`：基线里 hooked 面 = allowed 面；
* `default_deny` / `fail_closed`：快照字面量就是 deny / failClosed。 -/
theorem hookConfigMatches : SecarchHook.ConfigMatches hookMechanism strictHookConfig where
  surfaces_covered := by
    intro e eff heff
    cases e with
    | toolCall caller op =>
        have hEff : ToolOp.toEffect op = eff := by
          simpa [hookMechanism, hookEffect] using heff
        subst hEff
        simpa [strictHookConfig] using effectSurface_toEffect_mem_mediatedSurfaces op
    | attach q =>
        simp [hookEffect] at heff
  hooked_within_allowed := by
    intro p hp
    simpa [strictHookConfig] using hp
  default_deny := rfl
  fail_closed := rfl

/-! ## capability 侧配置匹配

先给两条授权全域的成员刻画，用于证明「全域对派生关系封闭」。
最小权限全域 = 资源 0/1 上的读 / 写；派生只读全域再加上资源 2。 -/

/-- 最小权限授权全域的成员刻画：资源是 0 或 1，强度不超过写。 -/
theorem mem_capabilityUniverseMinimal (c : SecarchCapability.Capability) :
    c ∈ capabilityUniverseMinimal ↔
      (c.resource = 0 ∨ c.resource = 1) ∧ c.strength ≤ 2 := by
  cases c <;>
    simp [capabilityUniverseMinimal, SecarchCapability.Capability.resource,
      SecarchCapability.Capability.strength] <;>
    omega

/-- 「含派生只读」授权全域的成员刻画：资源是 0/1/2，强度不超过写。 -/
theorem mem_capabilityUniverseDerived (c : SecarchCapability.Capability) :
    c ∈ capabilityUniverseDerived ↔
      (c.resource = 0 ∨ c.resource = 1 ∨ c.resource = 2) ∧ c.strength ≤ 2 := by
  cases c <;>
    simp [capabilityUniverseDerived, SecarchCapability.Capability.resource,
      SecarchCapability.Capability.strength] <;>
    omega

/-- 最小权限快照的初始权限是授权全域的子集。 -/
theorem capabilityInitialCaps_subset : capabilityInitialCaps ⊆ capabilityUniverseMinimal := by
  intro c hc
  have hc' : c = .read 0 ∨ c = .write 1 := by
    simpa [capabilityInitialCaps] using hc
  rcases hc' with h | h <;> subst h <;> decide

/-- 「含派生只读」快照的初始权限是授权全域的子集。 -/
theorem derivedReadOnlyInitialCaps_subset :
    derivedReadOnlyInitialCaps ⊆ capabilityUniverseDerived := by
  intro c hc
  have hc' : c = .write 0 ∨ c = .write 1 := by
    simpa [derivedReadOnlyInitialCaps] using hc
  rcases hc' with h | h <;> subst h <;> decide

/-- 最小权限 capability 配置与 `capMechanism` 匹配（**基线** capability 配置）。 -/
theorem capabilityConfigMatches :
    SecarchCapability.ConfigMatches capMechanism minimalCapabilityConfig where
  initial_in_universe := by
    intro p c hc
    exact capabilityInitialCaps_subset (by simpa [minimalCapabilityConfig] using hc)
  universe_derivation_closed := by
    intro c parent hder hmem
    have hmem' : parent ∈ capabilityUniverseMinimal := by
      simpa [minimalCapabilityConfig] using hmem
    have hpar := (mem_capabilityUniverseMinimal parent).mp hmem'
    refine (mem_capabilityUniverseMinimal c).mpr ⟨?_, ?_⟩
    · rcases hpar.1 with h | h
      · left
        rw [hder.1, h]
      · right
        rw [hder.1, h]
    · exact Nat.le_trans hder.2 hpar.2
  no_ambient := by
    intro p
    rfl
  maxCaps_bounds_initial := by
    intro p
    simp [minimalCapabilityConfig, capabilityInitialCaps]

/-- 「含派生只读」capability 配置与 `capMechanism` 匹配（第二份能力快照）。 -/
theorem derivedReadOnlyConfigMatches :
    SecarchCapability.ConfigMatches capMechanism derivedReadOnlyConfig where
  initial_in_universe := by
    intro p c hc
    exact derivedReadOnlyInitialCaps_subset (by simpa [derivedReadOnlyConfig] using hc)
  universe_derivation_closed := by
    intro c parent hder hmem
    have hmem' : parent ∈ capabilityUniverseDerived := by
      simpa [derivedReadOnlyConfig] using hmem
    have hpar := (mem_capabilityUniverseDerived parent).mp hmem'
    refine (mem_capabilityUniverseDerived c).mpr ⟨?_, ?_⟩
    · rcases hpar.1 with h | h | h
      · left
        rw [hder.1, h]
      · right; left
        rw [hder.1, h]
      · right; right
        rw [hder.1, h]
    · exact Nat.le_trans hder.2 hpar.2
  no_ambient := by
    intro p
    rfl
  maxCaps_bounds_initial := by
    intro p
    simp [derivedReadOnlyConfig, derivedReadOnlyInitialCaps]

end SecarchAdapterAgentPlugin