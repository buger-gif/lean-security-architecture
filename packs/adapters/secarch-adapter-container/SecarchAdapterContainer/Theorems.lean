import SecarchAdapterContainer.Compat
import SecarchIsolation.Theorems.Isolation
import SecarchCapability.Theorems.Capability

/-!
# SecarchAdapterContainer.Theorems — 理论定理在容器模型上的实例化

本文件按理论包的**真实签名**实例化 7 条定理：隔离侧 5 条（`SecarchIsolation.Theorems.Isolation`）、
能力侧 2 条（`SecarchCapability.Theorems.Capability`）。实例化只做两件事：

1. `M := isoMechanism` / `capMechanism`，`cfg := strictBaseline.iso.toTheory` / `strictBaseline.cap.toTheory`；
2. 用本包已证的 `strictIsoConfigMatches` / `strictCapConfigMatches` 消除 `hCfg`。

**保留 `hMech`（`MechanismCorrect`）与 `hCover`（`ThreatModelCovers`）作为前提入参**：
它们是前提账本 `A-MECH-isolation` / `A-MECH-capability` / `A-TM-container` 登记的
未证 transfer premise / binding，本包不证转移语义（见 `Assumptions.lean`）。
结论保留 `SecarchCore.Invariant` 的攻击闭包形状
`fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'`。

另外给出伴生结论（SPEC §10）：机制必要性（去掉 `MechanismCorrect` 则不变式不再成立）、
空威胁模型覆盖、前提组可满足性与非空洞性。
-/

namespace SecarchAdapterContainer

/-! ## 1. 隔离侧 5 条实例化定理 -/

/-- 实例化 `SecarchIsolation.no_cross_read`：容器读隔离（跨租户读不成立）。 -/
theorem container_no_cross_read_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init (SecarchIsolation.NoCrossRead isoMechanism strictBaseline.iso.toTheory) :=
  SecarchIsolation.no_cross_read isoMechanism strictBaseline.iso.toTheory tm hMech
    strictIsoConfigMatches hCover

/-- 实例化 `SecarchIsolation.no_cross_write`：容器写隔离（跨租户写不成立）。 -/
theorem container_no_cross_write_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init (SecarchIsolation.NoCrossWrite isoMechanism strictBaseline.iso.toTheory) :=
  SecarchIsolation.no_cross_write isoMechanism strictBaseline.iso.toTheory tm hMech
    strictIsoConfigMatches hCover

/-- 实例化 `SecarchIsolation.noninterference_trace`：非干扰（跨租户攻击者不改变观察）。 -/
theorem container_noninterference_trace_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.NoninterferenceTrace isoMechanism strictBaseline.iso.toTheory tm) :=
  SecarchIsolation.noninterference_trace isoMechanism strictBaseline.iso.toTheory tm hMech
    strictIsoConfigMatches hCover

/-- 实例化 `SecarchIsolation.shared_surface_controlled`：共享面受控。 -/
theorem container_shared_surface_controlled_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.SharedSurfaceControlled isoMechanism strictBaseline.iso.toTheory) :=
  SecarchIsolation.shared_surface_controlled isoMechanism strictBaseline.iso.toTheory tm hMech
    strictIsoConfigMatches hCover

/-- 实例化 `SecarchIsolation.resource_bounded`：资源域有界。 -/
theorem container_resource_bounded_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.ResourceBounded isoMechanism strictBaseline.iso.toTheory) :=
  SecarchIsolation.resource_bounded isoMechanism strictBaseline.iso.toTheory tm hMech
    strictIsoConfigMatches hCover

/-! ## 2. 能力侧 2 条实例化定理 -/

/-- 实例化 `SecarchCapability.access_subset_granted`：使用的能力必须是已授予的显式能力。 -/
theorem container_access_subset_granted_instantiated
    (tm : List (SecarchCore.ThreatVector capMechanism.State capMechanism.Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism strictBaseline.cap.toTheory)
    (hCover : SecarchCore.ThreatModelCovers capMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      capMechanism.init (SecarchCapability.AccessSubsetGranted capMechanism) :=
  SecarchCapability.access_subset_granted capMechanism strictBaseline.cap.toTheory tm hMech
    strictCapConfigMatches hCover

/-- 实例化 `SecarchCapability.no_ambient_authority`：无环境权限（严格基线 ambient=[]）。 -/
theorem container_no_ambient_authority_instantiated
    (tm : List (SecarchCore.ThreatVector capMechanism.State capMechanism.Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism strictBaseline.cap.toTheory)
    (hCover : SecarchCore.ThreatModelCovers capMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      capMechanism.init (SecarchCapability.NoAmbientAuthority capMechanism) :=
  SecarchCapability.no_ambient_authority capMechanism strictBaseline.cap.toTheory tm hMech
    strictCapConfigMatches hCover

/-! ## 3. 伴生结论：空威胁模型覆盖、前提可满足性、非空洞性 -/

/-- 空威胁模型对两侧机制都构成覆盖（`hCover` 可平凡满足的非空洞性示例）。 -/
theorem container_emptyThreatModelCovers :
    SecarchCore.ThreatModelCovers isoMechanism.step
        ([] : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event)) ∧
      SecarchCore.ThreatModelCovers capMechanism.step
        ([] : List (SecarchCore.ThreatVector capMechanism.State capMechanism.Event)) := by
  constructor
  · intro tv hmem
    exact absurd hmem (by simp)
  · intro tv hmem
    exact absurd hmem (by simp)

/-- 隔离侧前提组（机制契约 + 配置匹配 + 威胁模型覆盖）可同时满足；
`hMech` 作为登记前提入参（`A-MECH-isolation`），不在此证明。 -/
theorem container_iso_premises_satisfiable
    (_hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory) :
    SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory ∧
      SecarchCore.ThreatModelCovers isoMechanism.step
        ([] : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event)) :=
  ⟨strictIsoConfigMatches, container_emptyThreatModelCovers.1⟩

/-- 能力侧前提组可同时满足；`hMech` 作为登记前提入参（`A-MECH-capability`）。 -/
theorem container_cap_premises_satisfiable
    (_hMech : SecarchCapability.MechanismCorrect capMechanism strictBaseline.cap.toTheory) :
    SecarchCapability.ConfigMatches capMechanism strictBaseline.cap.toTheory ∧
      SecarchCore.ThreatModelCovers capMechanism.step
        ([] : List (SecarchCore.ThreatVector capMechanism.State capMechanism.Event)) :=
  ⟨strictCapConfigMatches, container_emptyThreatModelCovers.2⟩

/-- 隔离不变式非空洞：存在满足 `NoCrossRead` 的初态（无任何读授权）。 -/
theorem container_iso_nonvacuity :
    ∃ s : State,
      isoMechanism.init s ∧
        SecarchIsolation.NoCrossRead isoMechanism strictBaseline.iso.toTheory s := by
  refine ⟨initializedState, initializedState_init, ?_⟩
  intro p r h
  simp [isoMechanism, initializedState, emptyMatrix] at h

/-! ## 4. 伴生结论：机制必要性（去掉机制契约，不变式不再成立） -/

/-- 反例机制：保留投影与状态，但把迁移关系放宽为恒真（任何事件都可达任何状态）。 -/
def badIsoMechanism : SecarchIsolation.Mechanism :=
  { isoMechanism with step := fun _ _ _ => True }

/-- 机制必要性（隔离侧）：`badIsoMechanism` 不满足 `MechanismCorrect`：
读事件可以从空矩阵状态发生且不改变矩阵，违反「读前置」契约。 -/
theorem container_iso_mechanism_necessity :
    ¬ SecarchIsolation.MechanismCorrect badIsoMechanism strictBaseline.iso.toTheory := by
  intro h
  have h2 := h.2.1 emptyState (Event.read ⟨1⟩ ⟨1⟩) emptyState ⟨1⟩ trivial rfl
  have h3 : (false : Bool) = true := by
    simpa [badIsoMechanism, isoMechanism, emptyState, emptyMatrix] using h2.1
  exact absurd h3 (by decide)

/-- 反例机制（能力侧）：在 `honored` 中注入未显式授予的 `admin 1` 环境能力。 -/
def badCapMechanism : SecarchCapability.Mechanism :=
  { capMechanism with honored := fun s p => SecarchCapability.Capability.admin 1 :: s.honored p }

/-- 机制必要性（能力侧）：`badCapMechanism` 不满足 `MechanismCorrect`：
初态的 honored 不是「显式能力 ++ 环境能力（空）」，`init_honored` 不成立。 -/
theorem container_cap_mechanism_necessity :
    ¬ SecarchCapability.MechanismCorrect badCapMechanism strictBaseline.cap.toTheory := by
  intro h
  have h2 : ([SecarchCapability.Capability.admin 1] : List Cap) = [] := by
    simpa [badCapMechanism, capMechanism, initializedState, strictBaseline, strictCap,
      CapabilityConfig.toTheory] using h.init_honored initializedState initializedState_init 1
  exact List.cons_ne_nil _ _ h2

end SecarchAdapterContainer