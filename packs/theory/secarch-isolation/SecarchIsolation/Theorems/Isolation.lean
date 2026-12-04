import SecarchIsolation.Model
import SecarchIsolation.Threats
import SecarchCore.Basic
import SecarchCore.Threats

/-!
# SecarchIsolation.Theorems.Isolation — 五条隔离主定理

本文件把 `Model.lean` 中针对抽象机制证明的「初态 + 单步保持」引理，
经由 `SecarchCore.attacks_preserve_invariant` 提升为「攻击闭包下的不变量」
定理。

每条定理的形状（SPEC §5.2）：

    (M : Mechanism) (cfg : Config) (tm : List (ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (X M cfg)

其中攻击闭包 `∃ tv ∈ tm, tv.attack s e s'` 是 `SecarchCore.Invariant`
要求的攻击者迁移关系；`hMech` 给出机制语义约束（机制正确），
`hCfg` 把机制投影接到配置（适配器），`hCover` 说明威胁模型中的
每个向量都只能触发机制迁移。

建模边界：不变量是**单步状态约束**——它们不说「系统没有侧信道」，
只说攻击闭包下的每个可达状态都满足隔离矩阵性质；非干扰定理也只做
单步观察等价（见 `NoninterferenceTrace` 的文档）。
-/

namespace SecarchIsolation

/-- 条目 `isolation.no-cross-read`：读访问不可能跨租户，
除非该资源被显式标记为共享面。 -/
theorem no_cross_read
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoCrossRead M cfg) := by
  refine SecarchCore.attacks_preserve_invariant ?_ ?_ hCover
  · refine SecarchCore.invariant_of_init_and_step ?_ ?_
    · intro s hs
      exact no_cross_read_init hMech s hs
    · intro s e s' hI hstep
      exact no_cross_read_step hMech hCfg hI hstep
  · intro s e s' hI hstep
    exact no_cross_read_step hMech hCfg hI hstep

/-- 条目 `isolation.no-cross-write`：写访问不可能跨租户，
且共享面只读。 -/
theorem no_cross_write
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoCrossWrite M cfg) := by
  refine SecarchCore.attacks_preserve_invariant ?_ ?_ hCover
  · refine SecarchCore.invariant_of_init_and_step ?_ ?_
    · intro s hs
      exact no_cross_write_init hMech s hs
    · intro s e s' hI hstep
      exact no_cross_write_step hMech hCfg hI hstep
  · intro s e s' hI hstep
    exact no_cross_write_step hMech hCfg hI hstep

/-- 条目 `isolation.noninterference-trace`：攻击闭包下的单步非干扰——
若事件由其他租户的主体触发，则任一主体的观察行不变。 -/
theorem noninterference_trace
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoninterferenceTrace M cfg tm) := by
  -- `hCfg` 是 SPEC §5.2 要求的固定前提形状；非干扰结论只依赖机制契约与
  -- 威胁模型覆盖，配置匹配在证明中不被使用（保留 binder 以便统一引用）。
  let _hCfg := hCfg
  refine SecarchCore.attacks_preserve_invariant ?_ ?_ hCover
  · refine SecarchCore.invariant_of_init_and_step ?_ ?_
    · intro s hs p tv e s' htv ha hcross
      exact noninterference_step hMech (SecarchCore.captured_of_mem hCover htv s e s' ha) hcross
    · intro s e s' _ hstep p tv e' s'' htv ha hcross
      exact noninterference_step hMech (SecarchCore.captured_of_mem hCover htv s' e' s'' ha) hcross
  · intro s e s' _ hstep p tv e' s'' htv ha hcross
    exact noninterference_step hMech (SecarchCore.captured_of_mem hCover htv s' e' s'' ha) hcross

/-- 条目 `isolation.shared-surface-controlled`：共享面只读，
跨租户读共享资源必须来自显式共享授权。 -/
theorem shared_surface_controlled
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (SharedSurfaceControlled M cfg) := by
  refine SecarchCore.attacks_preserve_invariant ?_ ?_ hCover
  · refine SecarchCore.invariant_of_init_and_step ?_ ?_
    · intro s hs
      exact shared_surface_controlled_init hMech s hs
    · intro s e s' hI hstep
      exact shared_surface_controlled_step hMech hCfg hI hstep
  · intro s e s' hI hstep
    exact shared_surface_controlled_step hMech hCfg hI hstep

/-- 条目 `isolation.resource-bounded`：读授权只授予主体域内资源，
写授权只授予主体域内的非共享资源。 -/
theorem resource_bounded
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (ResourceBounded M cfg) := by
  refine SecarchCore.attacks_preserve_invariant ?_ ?_ hCover
  · refine SecarchCore.invariant_of_init_and_step ?_ ?_
    · intro s hs
      exact resource_bounded_init hMech s hs
    · intro s e s' hI hstep
      exact resource_bounded_step hMech hCfg hI hstep
  · intro s e s' hI hstep
    exact resource_bounded_step hMech hCfg hI hstep

end SecarchIsolation