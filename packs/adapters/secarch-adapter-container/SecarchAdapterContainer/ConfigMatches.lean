import SecarchAdapterContainer.Snapshot

/-!
# SecarchAdapterContainer.ConfigMatches — 严格基线配置匹配证明

本文件证明两份**真实可过**的配置匹配结论（结构等式，`rfl` / `simp` 可判）：

* `strictIsoConfigMatches`：`SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory`；
* `strictCapConfigMatches`：`SecarchCapability.ConfigMatches capMechanism strictBaseline.cap.toTheory`。

同时给出配置判别性反例（SPEC §10 P2 的伴生结论）：宽松遗留快照 `laxLegacy`
不满足两侧 `ConfigMatches`，说明配置前提不是免费的。

注意：`ConfigMatches` 只断言「机制投影 = 配置视图」，不证 `MechanismCorrect`；
后者是前提账本 `A-MECH-isolation` / `A-MECH-capability` 登记的未证 transfer premise。
-/

namespace SecarchAdapterContainer

/-! ## 1. 严格基线：两侧配置匹配 -/

/-- 隔离侧配置匹配：严格基线的配置视图与 `isoMechanism` 的投影逐字段相等。 -/
theorem strictIsoConfigMatches :
    SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p
    rfl
  · intro r
    rfl
  · intro p r
    rfl
  · intro p r
    rfl
  · intro p r
    exact Iff.rfl

/-- capability 侧配置匹配：严格基线初始能力为空且在允许域内、派生关系闭包成立、
环境能力为空、初始能力数不超上限。 -/
theorem strictCapConfigMatches :
    SecarchCapability.ConfigMatches capMechanism strictBaseline.cap.toTheory where
  initial_in_universe := by
    intro p c hc
    simp [strictBaseline, strictCap, CapabilityConfig.toTheory, strictInitialCaps] at hc
  universe_derivation_closed := by
    intro c parent hder hmem
    have hparent : parent ∈ defaultCapUniverse := by
      simpa [strictBaseline, strictCap, CapabilityConfig.toTheory] using hmem
    have hp : parent.resource = 1 := mem_defaultCapUniverse.mp hparent
    have hres : c.resource = parent.resource := hder.1
    have hcres : c.resource = 1 := by rw [hres, hp]
    exact mem_defaultCapUniverse.mpr hcres
  no_ambient := by
    intro p
    rfl
  maxCaps_bounds_initial := by
    intro p
    simp [strictBaseline, strictCap, CapabilityConfig.toTheory, strictInitialCaps]

/-- 严格基线两侧配置同时匹配（包条目 `container.config-matches` 的结论）。 -/
theorem container_strict_config_matches :
    SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory ∧
      SecarchCapability.ConfigMatches capMechanism strictBaseline.cap.toTheory :=
  ⟨strictIsoConfigMatches, strictCapConfigMatches⟩

/-! ## 2. 非空洞性：前提组（除未证的机制契约外）可同时满足 -/

/-- 存在含真实容器的初态，且两侧 `ConfigMatches` 同时成立；`hCover` 取空威胁模型
可平凡满足（见 `Theorems.lean` 的 `container_emptyThreatModelCovers`）。
机制契约 `hMech` 未在此证明，它是前提账本里的 E2 transfer premise。 -/
theorem container_premises_satisfiable :
    (∃ s : State, isoMechanism.init s ∧ capMechanism.init s) ∧
      SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory ∧
      SecarchCapability.ConfigMatches capMechanism strictBaseline.cap.toTheory :=
  ⟨⟨initializedState, initializedState_init, initializedState_init⟩,
   strictIsoConfigMatches, strictCapConfigMatches⟩

/-! ## 3. 配置判别性反例：宽松遗留快照不满足 `ConfigMatches` -/

/-- 隔离侧配置判别性：`laxLegacy` 把主体 1 的租户映射为 0（而机制投影为 10），
`ConfigMatches` 的第一条不成立。 -/
theorem container_iso_lax_not_matches :
    ¬ SecarchIsolation.ConfigMatches isoMechanism laxLegacy.iso.toTheory := by
  intro h
  have h1 : tenantA = (0 : SecarchIsolation.Tenant) := by
    simpa [isoMechanism, laxLegacy, laxIso, IsolationConfig.toTheory, tenantOfPrincipal] using
      h.1 ⟨1⟩
  exact absurd h1 (by decide)

/-- capability 侧配置判别性：`laxLegacy` 的环境能力非空（主体 1 带 admin 1），
`ConfigMatches.no_ambient` 不成立。 -/
theorem container_cap_lax_not_matches :
    ¬ SecarchCapability.ConfigMatches capMechanism laxLegacy.cap.toTheory := by
  intro h
  have h1 : ([SecarchCapability.Capability.admin 1] : List Cap) = [] := by
    simpa [laxLegacy, laxCap, CapabilityConfig.toTheory] using h.no_ambient 1
  exact List.cons_ne_nil _ _ h1

/-- 宽松遗留快照两侧配置判别性（包条目 `container.config-matches` 的 discriminates）。 -/
theorem container_lax_config_not_matches :
    ¬ SecarchIsolation.ConfigMatches isoMechanism laxLegacy.iso.toTheory ∧
      ¬ SecarchCapability.ConfigMatches capMechanism laxLegacy.cap.toTheory :=
  ⟨container_iso_lax_not_matches, container_cap_lax_not_matches⟩

end SecarchAdapterContainer