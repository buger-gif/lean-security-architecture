import SecarchIsolation.Model
import SecarchIsolation.Threats
import SecarchIsolation.Theorems.Isolation
import SecarchCore.Companions

/-!
# SecarchIsolation.Companions — 伴随定理

本文件为五条主定理提供三类伴随证据，全部进入 `Audit.lean`：

1. `satisfiable_no_cross_read` 等 —— **可满足性**：参考小模型
   （2 个主体、2 个业务资源 + 1 个共享面资源）与 `defaultThreats`
   同时满足 `MechanismCorrect`、`ConfigMatches`、`ThreatModelCovers`，
   且五条不变量在攻击闭包下成立。这说明主定理的前提组非空洞。
2. `discriminates_no_cross_read` 等 —— **区分性**：放松配置或机制后，
   保持其余前提/结论结构不变而结论不成立的反例（共 5 条）。
3. `mechanism_necessity` / `config_necessity` —— **必要性**：
   `MechanismCorrect` 假（或 `ConfigMatches` 假）时不变量确实被打破。
4. `nonvacuity` —— **非空虚**：攻击闭包下存在非平凡可达状态，
   且该状态的访问矩阵不是全空、五条不变量同时成立。

参考模型（`RefState`/`refConfig`/`refMechanism`）来自 `Model.lean`：
主体 0 拥有资源 0（业务资源），主体 1 拥有资源 1；资源 2 是共享面；
资源 5 是域外资源（不在任何主体的有限资源域内）。
-/

namespace SecarchIsolation

/-! ## 1. 见证主体与资源 -/

/-- 见证主体 A（租户 0）。 -/
def pA : Principal := ⟨0⟩

/-- 见证主体 B（租户 1）。 -/
def pB : Principal := ⟨1⟩

/-- 业务资源 A（归属租户 0）。 -/
def rA : Resource := ⟨0⟩

/-- 业务资源 B（归属租户 1）。 -/
def rB : Resource := ⟨1⟩

/-- 共享面资源（归属租户 2，被配置声明为共享）。 -/
def rS : Resource := ⟨2⟩

/-- 域外资源（标识 5，不在参考资源域内）。 -/
def rC : Resource := ⟨5⟩

/-! ## 2. 参考模型的可达状态与攻击步 -/

/-- 主体 A 取得资源 rA 读授权后的状态。 -/
def stateGrantReadA : RefState where
  readA := grantEntry emptyState.readA pA rA
  writeA := emptyState.writeA

/-- 主体 A 取得资源 rA 写授权后的状态。 -/
def stateGrantWriteA : RefState where
  readA := emptyState.readA
  writeA := grantEntry emptyState.writeA pA rA

/-- 攻击步可达性：某向量被威胁模型包含，则其攻击迁移保持可达。 -/
theorem reachable_of_attack {M : Mechanism}
    {tm : List (SecarchCore.ThreatVector M.State M.Event)}
    {s : M.State} (hs : SecarchCore.Reachable (attackStep M tm) M.init s)
    {tv : SecarchCore.ThreatVector M.State M.Event} (htv : tv ∈ tm)
    {e : M.Event} {s' : M.State} (ha : tv.attack s e s') :
    SecarchCore.Reachable (attackStep M tm) M.init s' :=
  SecarchCore.Reachable.step hs ⟨tv, htv, ha⟩

/-- 参考模型的全空初态在攻击闭包下可达。 -/
theorem reachable_init_ref :
    SecarchCore.Reachable (attackStep refMechanism (defaultThreats refMechanism))
      refMechanism.init emptyState :=
  SecarchCore.Reachable.init (by simp [refMechanism, refInit, emptyState])

/-! ## 3. 参考模型的可达步（满足机制契约） -/

/-- 参考机制：从空初态授权主体 A 读资源 rA。 -/
theorem refStep_grantRead_A :
    refMechanism.step emptyState (RefEvent.grantRead pA rA) stateGrantReadA := by
  show refConfig.allowRead pA rA = true ∧
    (∀ p' r', stateGrantReadA.readA p' r' =
      grantEntry emptyState.readA pA rA p' r') ∧
    (∀ p' r', stateGrantReadA.writeA p' r' = emptyState.writeA p' r')
  exact ⟨by decide, fun _ _ => rfl, fun _ _ => rfl⟩

/-- 参考机制：从空初态授权主体 A 写资源 rA。 -/
theorem refStep_grantWrite_A :
    refMechanism.step emptyState (RefEvent.grantWrite pA rA) stateGrantWriteA := by
  show refConfig.allowWrite pA rA = true ∧
    (∀ p' r', stateGrantWriteA.writeA p' r' =
      grantEntry emptyState.writeA pA rA p' r') ∧
    (∀ p' r', stateGrantWriteA.readA p' r' = emptyState.readA p' r')
  exact ⟨by decide, fun _ _ => rfl, fun _ _ => rfl⟩

/-- 攻击闭包下 `stateGrantReadA` 可达。 -/
theorem reachable_grantReadA :
    SecarchCore.Reachable (attackStep refMechanism (defaultThreats refMechanism))
      refMechanism.init stateGrantReadA :=
  reachable_of_attack reachable_init_ref
    (grantReadThreat_mem_default refMechanism)
    ⟨refStep_grantRead_A, by simp [refMechanism, refGrantReadTarget]⟩

/-- 攻击闭包下 `stateGrantWriteA` 可达。 -/
theorem reachable_grantWriteA :
    SecarchCore.Reachable (attackStep refMechanism (defaultThreats refMechanism))
      refMechanism.init stateGrantWriteA :=
  reachable_of_attack reachable_init_ref
    (grantWriteThreat_mem_default refMechanism)
    ⟨refStep_grantWrite_A, by simp [refMechanism, refGrantWriteTarget]⟩

/-! ## 4. 可满足性（satisfiableBy） -/

/-- `isolation.no-cross-read` 的前提组与结论可同时成立。 -/
theorem satisfiable_no_cross_read :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (attackStep M tm) M.init (NoCrossRead M cfg) := by
  refine ⟨refMechanism, refConfig, defaultThreats refMechanism,
    refMechanismCorrect, refConfigMatches, defaultThreats_covered refMechanism, ?_⟩
  exact no_cross_read refMechanism refConfig (defaultThreats refMechanism)
    refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism)

/-- `isolation.no-cross-write` 的前提组与结论可同时成立。 -/
theorem satisfiable_no_cross_write :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (attackStep M tm) M.init (NoCrossWrite M cfg) := by
  refine ⟨refMechanism, refConfig, defaultThreats refMechanism,
    refMechanismCorrect, refConfigMatches, defaultThreats_covered refMechanism, ?_⟩
  exact no_cross_write refMechanism refConfig (defaultThreats refMechanism)
    refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism)

/-- `isolation.noninterference-trace` 的前提组与结论可同时成立。 -/
theorem satisfiable_noninterference_trace :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (attackStep M tm) M.init (NoninterferenceTrace M cfg tm) := by
  refine ⟨refMechanism, refConfig, defaultThreats refMechanism,
    refMechanismCorrect, refConfigMatches, defaultThreats_covered refMechanism, ?_⟩
  exact noninterference_trace refMechanism refConfig (defaultThreats refMechanism)
    refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism)

/-- `isolation.shared-surface-controlled` 的前提组与结论可同时成立。 -/
theorem satisfiable_shared_surface_controlled :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (attackStep M tm) M.init (SharedSurfaceControlled M cfg) := by
  refine ⟨refMechanism, refConfig, defaultThreats refMechanism,
    refMechanismCorrect, refConfigMatches, defaultThreats_covered refMechanism, ?_⟩
  exact shared_surface_controlled refMechanism refConfig (defaultThreats refMechanism)
    refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism)

/-- `isolation.resource-bounded` 的前提组与结论可同时成立。 -/
theorem satisfiable_resource_bounded :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (attackStep M tm) M.init (ResourceBounded M cfg) := by
  refine ⟨refMechanism, refConfig, defaultThreats refMechanism,
    refMechanismCorrect, refConfigMatches, defaultThreats_covered refMechanism, ?_⟩
  exact resource_bounded refMechanism refConfig (defaultThreats refMechanism)
    refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism)

/-! ## 5. 区分性（discriminates）——放松配置 -/

/-- 放松配置：把主体租户映射偏移 `+10`，机制契约仍然成立，但租户
相等性被破坏——跨租户读写因此变得「合法」。 -/
def badTenantConfig : Config where
  tenantOf := fun p => p.id + 10
  ownerOf := refConfig.ownerOf
  shared := refConfig.shared
  shareAllow := refConfig.shareAllow
  allowRead := refConfig.allowRead
  allowWrite := refConfig.allowWrite
  domain := refConfig.domain

/-- 放松配置后机制契约仍成立（契约不约束 `tenantOf`）。 -/
theorem refMechanismCorrect_bad : MechanismCorrect refMechanism badTenantConfig :=
  refMechanismCorrect

/-- 放松配置后 `ConfigMatches` 不成立。 -/
theorem badTenantConfig_not_matches : ¬ ConfigMatches refMechanism badTenantConfig := by
  intro h
  exact absurd (h.1 pA) (by decide)

/-- `isolation.no-cross-read` 的区分反例：`ConfigMatches` 假时结论破。 -/
theorem discriminates_no_cross_read :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoCrossRead M cfg) := by
  refine ⟨refMechanism, badTenantConfig, defaultThreats refMechanism,
    refMechanismCorrect_bad, badTenantConfig_not_matches,
    defaultThreats_covered refMechanism, ?_⟩
  intro hinv
  have hI := hinv stateGrantReadA reachable_grantReadA
  have haccess : refMechanism.readAccess stateGrantReadA pA rA = true := by
    show stateGrantReadA.readA pA rA = true
    simp [stateGrantReadA, grantEntry]
  have hbroken := hI pA rA haccess
  rcases hbroken with h | h
  · exact absurd h (by decide)
  · exact absurd h (by decide)

/-- `isolation.no-cross-write` 的区分反例：`ConfigMatches` 假时结论破。 -/
theorem discriminates_no_cross_write :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoCrossWrite M cfg) := by
  refine ⟨refMechanism, badTenantConfig, defaultThreats refMechanism,
    refMechanismCorrect_bad, badTenantConfig_not_matches,
    defaultThreats_covered refMechanism, ?_⟩
  intro hinv
  have hI := hinv stateGrantWriteA reachable_grantWriteA
  have haccess : refMechanism.writeAccess stateGrantWriteA pA rA = true := by
    show stateGrantWriteA.writeA pA rA = true
    simp [stateGrantWriteA, grantEntry]
  have hbroken := hI pA rA haccess
  obtain ⟨h, _⟩ := hbroken
  exact absurd h (by decide)

/-! ## 6. 区分性——放松机制（去掉授权门控） -/

/-- 放行配置：读授权无条件放行、共享面不放行。 -/
def permissiveConfig : Config where
  tenantOf := refConfig.tenantOf
  ownerOf := refConfig.ownerOf
  shared := refConfig.shared
  shareAllow := fun _ _ => false
  allowRead := fun _ _ => true
  allowWrite := refConfig.allowWrite
  domain := refConfig.domain

/-- 放行迁移关系：读授权不检查策略，其余与参考模型一致。 -/
def permissiveStep : RefState → RefEvent → RefState → Prop
  | s, .read p r, s' => s.readA p r = true ∧ s' = s
  | s, .write p r, s' => s.writeA p r = true ∧ s' = s
  | s, .grantRead p r, s' =>
      (∀ p' r', s'.readA p' r' = grantEntry s.readA p r p' r') ∧
      (∀ p' r', s'.writeA p' r' = s.writeA p' r')
  | s, .grantWrite p r, s' =>
      refConfig.allowWrite p r = true ∧
      (∀ p' r', s'.writeA p' r' = grantEntry s.writeA p r p' r') ∧
      (∀ p' r', s'.readA p' r' = s.readA p' r')
  | s, .revoke p r, s' =>
      (∀ p' r', s'.readA p' r' = revokeEntry s.readA p r p' r') ∧
      (∀ p' r', s'.writeA p' r' = revokeEntry s.writeA p r p' r')

/-- 放行机制：读策略恒真、读授权无门控。 -/
def permissiveMechanism : Mechanism where
  State := RefState
  Event := RefEvent
  init := refInit
  step := permissiveStep
  actor := refActor
  readTarget := refReadTarget
  writeTarget := refWriteTarget
  grantReadTarget := refGrantReadTarget
  grantWriteTarget := refGrantWriteTarget
  revokeTarget := refRevokeTarget
  readAccess := refReadAccess
  writeAccess := refWriteAccess
  principalTenant := refPrincipalTenant
  resourceTenant := refResourceTenant
  domain := refDomain
  policy := fun _ _ => true
  writePolicy := refConfig.allowWrite

/-- 放行机制与放行配置匹配。 -/
theorem permissiveConfigMatches : ConfigMatches permissiveMechanism permissiveConfig := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p; rfl
  · intro r; rfl
  · intro p r; rfl
  · intro p r; rfl
  · intro p r; exact Iff.rfl

/-- 放行机制不满足机制契约：读策略恒真，违反隔离一致的策略语义。 -/
theorem permissiveMechanism_not_correct :
    ¬ MechanismCorrect permissiveMechanism permissiveConfig := by
  intro h
  obtain ⟨_, _, _, _, _, _, _, hPol, _⟩ := h
  have hres := hPol pA rB rfl
  rcases hres.1 with h | ⟨h, _⟩
  · exact absurd h (by decide)
  · exact absurd h (by decide)

/-- 放行机制下跨租户读授权可达（读 rB）。 -/
def stateReadCrossB : RefState where
  readA := grantEntry emptyState.readA pA rB
  writeA := emptyState.writeA

theorem permissiveStep_grantRead_cross :
    permissiveMechanism.step emptyState (RefEvent.grantRead pA rB) stateReadCrossB := by
  show (∀ p' r', stateReadCrossB.readA p' r' =
      grantEntry emptyState.readA pA rB p' r') ∧
    (∀ p' r', stateReadCrossB.writeA p' r' = emptyState.writeA p' r')
  exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

theorem reachable_readCrossB :
    SecarchCore.Reachable
      (attackStep permissiveMechanism (defaultThreats permissiveMechanism))
      permissiveMechanism.init stateReadCrossB :=
  reachable_of_attack
    (SecarchCore.Reachable.init (by simp [permissiveMechanism, refInit, emptyState]))
    (grantReadThreat_mem_default permissiveMechanism)
    ⟨permissiveStep_grantRead_cross,
      by simp [permissiveMechanism, refGrantReadTarget]⟩

/-- 放行机制下共享面跨租户读可达（读 rS）。 -/
def stateReadSharedB : RefState where
  readA := grantEntry emptyState.readA pB rS
  writeA := emptyState.writeA

theorem permissiveStep_grantRead_shared :
    permissiveMechanism.step emptyState (RefEvent.grantRead pB rS) stateReadSharedB := by
  show (∀ p' r', stateReadSharedB.readA p' r' =
      grantEntry emptyState.readA pB rS p' r') ∧
    (∀ p' r', stateReadSharedB.writeA p' r' = emptyState.writeA p' r')
  exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

theorem reachable_readSharedB :
    SecarchCore.Reachable
      (attackStep permissiveMechanism (defaultThreats permissiveMechanism))
      permissiveMechanism.init stateReadSharedB :=
  reachable_of_attack
    (SecarchCore.Reachable.init (by simp [permissiveMechanism, refInit, emptyState]))
    (grantReadThreat_mem_default permissiveMechanism)
    ⟨permissiveStep_grantRead_shared,
      by simp [permissiveMechanism, refGrantReadTarget]⟩

/-- 放行机制下域外资源读授权可达（读 rC）。 -/
def stateReadOutsideC : RefState where
  readA := grantEntry emptyState.readA pA rC
  writeA := emptyState.writeA

theorem permissiveStep_grantRead_outside :
    permissiveMechanism.step emptyState (RefEvent.grantRead pA rC) stateReadOutsideC := by
  show (∀ p' r', stateReadOutsideC.readA p' r' =
      grantEntry emptyState.readA pA rC p' r') ∧
    (∀ p' r', stateReadOutsideC.writeA p' r' = emptyState.writeA p' r')
  exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

theorem reachable_readOutsideC :
    SecarchCore.Reachable
      (attackStep permissiveMechanism (defaultThreats permissiveMechanism))
      permissiveMechanism.init stateReadOutsideC :=
  reachable_of_attack
    (SecarchCore.Reachable.init (by simp [permissiveMechanism, refInit, emptyState]))
    (grantReadThreat_mem_default permissiveMechanism)
    ⟨permissiveStep_grantRead_outside,
      by simp [permissiveMechanism, refGrantReadTarget]⟩

/-- `isolation.shared-surface-controlled` 的区分反例：读授权去掉门控后，
跨租户读共享资源可以绕开逐条放行。 -/
theorem discriminates_shared_surface_controlled :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (SharedSurfaceControlled M cfg) := by
  refine ⟨permissiveMechanism, permissiveConfig, defaultThreats permissiveMechanism,
    permissiveMechanism_not_correct, permissiveConfigMatches,
    defaultThreats_covered permissiveMechanism, ?_⟩
  intro hinv
  have hI := hinv stateReadSharedB reachable_readSharedB
  have haccess : permissiveMechanism.readAccess stateReadSharedB pB rS = true := by
    show stateReadSharedB.readA pB rS = true
    simp [stateReadSharedB, grantEntry]
  have hbroken := hI.1 pB rS (by decide) (by decide) haccess
  exact absurd hbroken (by decide)

/-- `isolation.resource-bounded` 的区分反例：读授权去掉门控后，
域外资源也能被授权。 -/
theorem discriminates_resource_bounded :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (ResourceBounded M cfg) := by
  refine ⟨permissiveMechanism, permissiveConfig, defaultThreats permissiveMechanism,
    permissiveMechanism_not_correct, permissiveConfigMatches,
    defaultThreats_covered permissiveMechanism, ?_⟩
  intro hinv
  have hI := hinv stateReadOutsideC reachable_readOutsideC
  have haccess : permissiveMechanism.readAccess stateReadOutsideC pA rC = true := by
    show stateReadOutsideC.readA pA rC = true
    simp [stateReadOutsideC, grantEntry]
  have hmem := hI.1 pA rC haccess
  exact absurd hmem (by decide)

/-! ## 7. 必要性（necessity） -/

/-- 机制必要性：`MechanismCorrect` 假（放行机制）时跨租户读不变量被打破。 -/
theorem mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoCrossRead M cfg) := by
  refine ⟨permissiveMechanism, permissiveConfig, defaultThreats permissiveMechanism,
    permissiveMechanism_not_correct, permissiveConfigMatches,
    defaultThreats_covered permissiveMechanism, ?_⟩
  intro hinv
  have hI := hinv stateReadCrossB reachable_readCrossB
  have haccess : permissiveMechanism.readAccess stateReadCrossB pA rB = true := by
    show stateReadCrossB.readA pA rB = true
    simp [stateReadCrossB, grantEntry]
  have hbroken := hI pA rB haccess
  rcases hbroken with h | h
  · exact absurd h (by decide)
  · exact absurd h (by decide)

/-- 配置必要性：`ConfigMatches` 假（租户映射偏移）时跨租户读不变量被打破。 -/
theorem config_necessity :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoCrossRead M cfg) :=
  discriminates_no_cross_read

/-- 区分性：租户映射偏移后跨租户写不变量同样被打破（写必要性佐证）。 -/
theorem config_necessity_write :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoCrossWrite M cfg) :=
  discriminates_no_cross_write

/-! ## 8. 非空虚性（nonvacuity） -/

/-- 非空虚性：存在非空初态之外的、攻击闭包可达的状态，
该状态下五条不变量同时成立（授权真实存在，不是「全空即真」的假象）。 -/
theorem nonvacuity :
    (∃ s, refMechanism.init s) ∧
      (∃ s, SecarchCore.Reachable (attackStep refMechanism (defaultThreats refMechanism))
        refMechanism.init s ∧
      s ≠ emptyState ∧
      NoCrossRead refMechanism refConfig s ∧
      NoCrossWrite refMechanism refConfig s ∧
      SharedSurfaceControlled refMechanism refConfig s ∧
      ResourceBounded refMechanism refConfig s) := by
  refine ⟨⟨emptyState, ?_⟩,
    ⟨stateGrantReadA, reachable_grantReadA, ?_, ?_, ?_, ?_, ?_⟩⟩
  · simp [refMechanism, refInit, emptyState]
  · intro h
    have h1 : stateGrantReadA.readA pA rA = true := by
      simp [stateGrantReadA, grantEntry]
    rw [h] at h1
    cases h1
  · exact (no_cross_read refMechanism refConfig (defaultThreats refMechanism)
      refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism))
      stateGrantReadA reachable_grantReadA
  · exact (no_cross_write refMechanism refConfig (defaultThreats refMechanism)
      refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism))
      stateGrantReadA reachable_grantReadA
  · exact (shared_surface_controlled refMechanism refConfig (defaultThreats refMechanism)
      refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism))
      stateGrantReadA reachable_grantReadA
  · exact (resource_bounded refMechanism refConfig (defaultThreats refMechanism)
      refMechanismCorrect refConfigMatches (defaultThreats_covered refMechanism))
      stateGrantReadA reachable_grantReadA

/-! ## 9. 区分性——放松机制（广播授权读取）

机制契约要求读授权只增加 `(actor, r)` 这一条；若机制把该资源的读观察
广播给所有主体，则跨租户单步非干扰被打破。该反例同时说明
`isolation.noninterference-trace` 的机制前提 `hMech` 不可省略。 -/

/-- 广播矩阵：把资源 `r` 这一列的读观察置真。 -/
def broadcastReadMatrix (m : Matrix) (r : Resource) : Matrix :=
  fun q r' => if r' = r then true else m q r'

/-- 广播迁移关系：读授权不检查策略，并把该资源的读观察广播给所有主体；
其余分支与参考模型一致。 -/
def broadcastStep : RefState → RefEvent → RefState → Prop
  | s, .read p r, s' => s.readA p r = true ∧ s' = s
  | s, .write p r, s' => s.writeA p r = true ∧ s' = s
  | s, .grantRead _p r, s' =>
      (∀ p' r', s'.readA p' r' = broadcastReadMatrix s.readA r p' r') ∧
      (∀ p' r', s'.writeA p' r' = s.writeA p' r')
  | s, .grantWrite p r, s' =>
      refConfig.allowWrite p r = true ∧
      (∀ p' r', s'.writeA p' r' = grantEntry s.writeA p r p' r') ∧
      (∀ p' r', s'.readA p' r' = s.readA p' r')
  | s, .revoke p r, s' =>
      (∀ p' r', s'.readA p' r' = revokeEntry s.readA p r p' r') ∧
      (∀ p' r', s'.writeA p' r' = revokeEntry s.writeA p r p' r')

/-- 广播机制：读授权把读观察广播给所有主体。 -/
def broadcastMechanism : Mechanism where
  State := RefState
  Event := RefEvent
  init := refInit
  step := broadcastStep
  actor := refActor
  readTarget := refReadTarget
  writeTarget := refWriteTarget
  grantReadTarget := refGrantReadTarget
  grantWriteTarget := refGrantWriteTarget
  revokeTarget := refRevokeTarget
  readAccess := refReadAccess
  writeAccess := refWriteAccess
  principalTenant := refPrincipalTenant
  resourceTenant := refResourceTenant
  domain := refDomain
  policy := refConfig.allowRead
  writePolicy := refConfig.allowWrite

/-- 广播机制下读 rA 的授权可达（广播给所有主体）。 -/
def stateBroadcastReadA : RefState where
  readA := broadcastReadMatrix emptyState.readA rA
  writeA := emptyState.writeA

theorem broadcastStep_grantReadA :
    broadcastMechanism.step emptyState (RefEvent.grantRead pB rA) stateBroadcastReadA := by
  show (∀ p' r', stateBroadcastReadA.readA p' r' =
      broadcastReadMatrix emptyState.readA rA p' r') ∧
    (∀ p' r', stateBroadcastReadA.writeA p' r' = emptyState.writeA p' r')
  exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

theorem reachable_broadcastReadA :
    SecarchCore.Reachable
      (attackStep broadcastMechanism (defaultThreats broadcastMechanism))
      broadcastMechanism.init stateBroadcastReadA :=
  reachable_of_attack
    (SecarchCore.Reachable.init (by simp [broadcastMechanism, refInit, emptyState]))
    (grantReadThreat_mem_default broadcastMechanism)
    ⟨broadcastStep_grantReadA,
      by simp [broadcastMechanism, refGrantReadTarget]⟩

/-- 广播机制不满足机制契约：读授权改变了其他主体的读观察，
违反「唯一变化是加入 (actor, r) 一条授权」。 -/
theorem broadcastMechanism_not_correct :
    ¬ MechanismCorrect broadcastMechanism refConfig := by
  intro h
  obtain ⟨_, _, _, hGrantRead, _, _, _, _, _⟩ := h
  have hres := hGrantRead emptyState (RefEvent.grantRead pB rA) stateBroadcastReadA rA
    broadcastStep_grantReadA (by simp [broadcastMechanism, refGrantReadTarget])
  have hrow := hres.2.1 pA rA
  have hne : pA ≠ pB := by
    intro hp
    exact absurd (congrArg Principal.id hp) (by decide)
  have hL : broadcastMechanism.readAccess stateBroadcastReadA pA rA = true := by
    show stateBroadcastReadA.readA pA rA = true
    simp [stateBroadcastReadA, broadcastReadMatrix]
  have hR : grantEntry (broadcastMechanism.readAccess emptyState)
      (broadcastMechanism.actor (RefEvent.grantRead pB rA)) rA pA rA = false := by
    simp [grantEntry, broadcastMechanism, refActor, refReadAccess, emptyState, hne]
  rw [hL, hR] at hrow
  cases hrow

/-- 第二步：读 rB 的授权把 rB 的读观察广播给所有主体（包括 pA）。 -/
def stateBroadcastReadB : RefState where
  readA := broadcastReadMatrix stateBroadcastReadA.readA rB
  writeA := emptyState.writeA

theorem broadcastStep_grantReadB :
    broadcastMechanism.step stateBroadcastReadA (RefEvent.grantRead pB rB) stateBroadcastReadB := by
  show (∀ p' r', stateBroadcastReadB.readA p' r' =
      broadcastReadMatrix stateBroadcastReadA.readA rB p' r') ∧
    (∀ p' r', stateBroadcastReadB.writeA p' r' = stateBroadcastReadA.writeA p' r')
  exact ⟨fun _ _ => rfl, fun _ _ => rfl⟩

theorem reachable_broadcastReadB :
    SecarchCore.Reachable
      (attackStep broadcastMechanism (defaultThreats broadcastMechanism))
      broadcastMechanism.init stateBroadcastReadB :=
  reachable_of_attack reachable_broadcastReadA
    (grantReadThreat_mem_default broadcastMechanism)
    ⟨broadcastStep_grantReadB,
      by simp [broadcastMechanism, refGrantReadTarget]⟩

/-- `isolation.noninterference-trace` 的区分反例：读授权广播其他主体的
读观察后，跨租户单步非干扰不成立。 -/
theorem discriminates_noninterference_trace :
    ∃ (M : Mechanism) (cfg : Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init (NoninterferenceTrace M cfg tm) := by
  refine ⟨broadcastMechanism, refConfig, defaultThreats broadcastMechanism,
    broadcastMechanism_not_correct, refConfigMatches,
    defaultThreats_covered broadcastMechanism, ?_⟩
  intro hinv
  have hI := hinv stateBroadcastReadA reachable_broadcastReadA
  have hcross :
      refConfig.tenantOf (broadcastMechanism.actor (RefEvent.grantRead pB rB)) ≠
        refConfig.tenantOf pA := by
    show (1 : Nat) ≠ 0
    decide
  have hobs := hI pA (grantReadThreat broadcastMechanism) (RefEvent.grantRead pB rB)
    stateBroadcastReadB (grantReadThreat_mem_default broadcastMechanism)
    ⟨broadcastStep_grantReadB,
      by simp [broadcastMechanism, refGrantReadTarget]⟩ hcross
  have hrow := hobs.1 rB
  have hL : broadcastMechanism.readAccess stateBroadcastReadB pA rB = true := by
    show stateBroadcastReadB.readA pA rB = true
    simp [stateBroadcastReadB, broadcastReadMatrix]
  have hneR : rB ≠ rA := by
    intro hr
    exact absurd (congrArg Resource.id hr) (by decide)
  have hR : broadcastMechanism.readAccess stateBroadcastReadA pA rB = false := by
    show stateBroadcastReadA.readA pA rB = false
    simp [stateBroadcastReadA, broadcastReadMatrix, emptyState, hneR]
  rw [hL, hR] at hrow
  cases hrow

end SecarchIsolation
