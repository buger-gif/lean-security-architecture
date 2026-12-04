/-
  SecarchAdapterK8s.Companions
  Kubernetes 适配器的伴随定理：可满足性、区分性、必要性与非空虚性。

  本文件满足 SPEC §10 的伴随定理要求，并为 `Pack.lean` 中每个安全性质
  条目提供 `satisfiableBy` / `discriminates` 见证：

  1. **可满足性**（`*_satisfiable`）：在具体 Kubernetes 模型
     （`isoMechanism` / `medMechanism`）与 `restrictedBaseline` 配置上，
     `MechanismCorrect`、`ConfigMatches`、空威胁模型覆盖性同时成立，
     且六条不变量在攻击闭包下成立 —— 主定理的前提组非空洞。
  2. **区分性**（`*_discriminates`）：
     - `k8s_no_cross_read_discriminates` 是适配器自证反例：在隔离机制上把
       租户投影篡改为 `tenantOf p + 10`（机制正确性保持、配置匹配失败），
       攻击闭包下可达的读授权状态破坏 `NoCrossRead`；
     - 写/共享面/策略执行三类的区分反例复用理论包已证条目，通过别名
       登记（类型与具体模型无关，属于通用必要性见证）。
  3. **必要性**：机制必要性（`MechanismCorrect` 假 ⇒ 不变量破）与配置必要性
     （`ConfigMatches` 假 ⇒ 不变量破）各一条；适配器层面复用理论包通用见证，
     在其上补充 Kubernetes 模型下的读授权反例。
  4. **非空虚性**（`k8s_nonvacuity`）：攻击闭包下存在非平凡可达状态
     （主体 `⟨100⟩` 获得资源 `⟨101⟩` 的读授权），该状态不是初始空状态，
     且隔离三不变量同时成立。

  模型事实：主体 `⟨100⟩` 属于租户 1，资源 `⟨101⟩` 归属租户 1，
  `⟨900⟩` 为共享面资源；`restrictedBaseline` 投影的读策略在
  `isoPolicy` 基础上仅多出 `|| false`。
-/
import SecarchAdapterK8s.Theorems

namespace SecarchAdapterK8s

open SecarchIsolation SecarchMediation

/-! ## 1. 空威胁模型与可满足性见证 -/

/-- 空威胁模型对任意机制的迁移关系都是覆盖的（列表为空，逐条消去）。 -/
theorem covers_nil {S E : Type} (step : S → E → S → Prop) :
    SecarchCore.ThreatModelCovers step
      ([] : List (SecarchCore.ThreatVector S E)) := by
  intro tv htv
  cases htv

/-- `no_cross_read` 条目的可满足性：前提组与攻击闭包下的 `NoCrossRead` 同时成立。 -/
theorem k8s_no_cross_read_satisfiable :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) := by
  refine ⟨isoMechanism, restrictedBaseline.toIsolationConfig, [],
    restrictedBaseline_isoMechanismCorrect,
    restrictedBaseline_isolationConfigMatches,
    covers_nil isoMechanism.step, ?_⟩
  exact k8s_no_cross_read_instantiated []
    restrictedBaseline_isoMechanismCorrect
    (covers_nil isoMechanism.step)

/-- `no_cross_write` 条目的可满足性。 -/
theorem k8s_no_cross_write_satisfiable :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossWrite M cfg) := by
  refine ⟨isoMechanism, restrictedBaseline.toIsolationConfig, [],
    restrictedBaseline_isoMechanismCorrect,
    restrictedBaseline_isolationConfigMatches,
    covers_nil isoMechanism.step, ?_⟩
  exact k8s_no_cross_write_instantiated []
    restrictedBaseline_isoMechanismCorrect
    (covers_nil isoMechanism.step)

/-- `shared_surface_controlled` 条目的可满足性。 -/
theorem k8s_shared_surface_controlled_satisfiable :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.SharedSurfaceControlled M cfg) := by
  refine ⟨isoMechanism, restrictedBaseline.toIsolationConfig, [],
    restrictedBaseline_isoMechanismCorrect,
    restrictedBaseline_isolationConfigMatches,
    covers_nil isoMechanism.step, ?_⟩
  exact k8s_shared_surface_controlled_instantiated []
    restrictedBaseline_isoMechanismCorrect
    (covers_nil isoMechanism.step)

/-- `complete_mediation` 条目的可满足性（admission 作为 PEP）。 -/
theorem k8s_complete_mediation_satisfiable :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      SecarchMediation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.CompleteMediation M cfg) := by
  refine ⟨medMechanism, restrictedBaseline.toMediationConfig, [],
    restrictedBaseline_medMechanismCorrect,
    restrictedBaseline_mediationConfigMatches,
    covers_nil medMechanism.step, ?_⟩
  exact k8s_complete_mediation_instantiated []
    restrictedBaseline_medMechanismCorrect
    (covers_nil medMechanism.step)

/-- `default_deny` 条目的可满足性。 -/
theorem k8s_default_deny_satisfiable :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      SecarchMediation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.DefaultDeny M cfg) := by
  refine ⟨medMechanism, restrictedBaseline.toMediationConfig, [],
    restrictedBaseline_medMechanismCorrect,
    restrictedBaseline_mediationConfigMatches,
    covers_nil medMechanism.step, ?_⟩
  exact k8s_default_deny_instantiated []
    restrictedBaseline_medMechanismCorrect
    (covers_nil medMechanism.step)

/-- `no_bypass` 条目的可满足性。 -/
theorem k8s_no_bypass_satisfiable :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      SecarchMediation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.NoBypass M cfg) := by
  refine ⟨medMechanism, restrictedBaseline.toMediationConfig, [],
    restrictedBaseline_medMechanismCorrect,
    restrictedBaseline_mediationConfigMatches,
    covers_nil medMechanism.step, ?_⟩
  exact k8s_no_bypass_instantiated []
    restrictedBaseline_medMechanismCorrect
    (covers_nil medMechanism.step)

/-- `config-matches` 条目的可满足性：两条机制正确性前提与四条结论同时成立。 -/
theorem k8s_config_matches_witness :
    ∃ (_hMechIso : SecarchIsolation.MechanismCorrect isoMechanism
        restrictedBaseline.toIsolationConfig)
      (_hMechMed : SecarchMediation.MechanismCorrect medMechanism
        restrictedBaseline.toMediationConfig),
      SecarchIsolation.MechanismCorrect isoMechanism
          restrictedBaseline.toIsolationConfig ∧
        SecarchIsolation.ConfigMatches isoMechanism
          restrictedBaseline.toIsolationConfig ∧
        SecarchMediation.MechanismCorrect medMechanism
          restrictedBaseline.toMediationConfig ∧
        SecarchMediation.ConfigMatches medMechanism
          restrictedBaseline.toMediationConfig :=
  ⟨restrictedBaseline_isoMechanismCorrect, restrictedBaseline_medMechanismCorrect,
    k8s_config_matches restrictedBaseline_isoMechanismCorrect
      restrictedBaseline_medMechanismCorrect⟩

/-! ## 2. 隔离威胁模型（用于区分反例的可达性） -/

/-- 越权读探测：触发读事件。 -/
def readThreat (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-K8S-READ"
  source := "Kubernetes 隔离威胁表：跨租户读取面（攻击者触发读事件）"
  attack := fun s e s' => M.step s e s' ∧ M.readTarget e ≠ none

/-- 越权写尝试：触发写事件。 -/
def writeThreat (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-K8S-WRITE"
  source := "Kubernetes 隔离威胁表：跨租户写入面（攻击者触发写事件）"
  attack := fun s e s' => M.step s e s' ∧ M.writeTarget e ≠ none

/-- 读权限提升尝试：触发读授权（RBAC/NetworkPolicy 放行）事件。 -/
def grantReadThreat (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-K8S-GRANT-READ"
  source := "Kubernetes 隔离威胁表：读授权提升面（攻击者尝试获得读授权）"
  attack := fun s e s' => M.step s e s' ∧ M.grantReadTarget e ≠ none

/-- 写权限提升尝试：触发写授权事件。 -/
def grantWriteThreat (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-K8S-GRANT-WRITE"
  source := "Kubernetes 隔离威胁表：写授权提升面（攻击者尝试获得写授权）"
  attack := fun s e s' => M.step s e s' ∧ M.grantWriteTarget e ≠ none

/-- 撤销操作：触发撤销事件（撤销不产生权限，但改变状态）。 -/
def revokeThreat (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-K8S-REVOKE"
  source := "Kubernetes 隔离威胁表：撤销面（攻击者尝试撤销授权）"
  attack := fun s e s' => M.step s e s' ∧ M.revokeTarget e ≠ none

/-- 默认威胁模型：覆盖隔离机制的完整事件面。 -/
def defaultThreats (M : SecarchIsolation.Mechanism) :
    List (SecarchCore.ThreatVector M.State M.Event) :=
  [readThreat M, writeThreat M, grantReadThreat M, grantWriteThreat M, revokeThreat M]

/-- 攻击步：威胁模型中某个向量的攻击迁移。 -/
abbrev attackStep (M : SecarchIsolation.Mechanism)
    (tm : List (SecarchCore.ThreatVector M.State M.Event)) :
    M.State → M.Event → M.State → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'

theorem readThreat_captured (M : SecarchIsolation.Mechanism) :
    SecarchCore.Captured M.step (readThreat M) := by
  intro s e s' h
  exact h.1

theorem writeThreat_captured (M : SecarchIsolation.Mechanism) :
    SecarchCore.Captured M.step (writeThreat M) := by
  intro s e s' h
  exact h.1

theorem grantReadThreat_captured (M : SecarchIsolation.Mechanism) :
    SecarchCore.Captured M.step (grantReadThreat M) := by
  intro s e s' h
  exact h.1

theorem grantWriteThreat_captured (M : SecarchIsolation.Mechanism) :
    SecarchCore.Captured M.step (grantWriteThreat M) := by
  intro s e s' h
  exact h.1

theorem revokeThreat_captured (M : SecarchIsolation.Mechanism) :
    SecarchCore.Captured M.step (revokeThreat M) := by
  intro s e s' h
  exact h.1

/-- 默认威胁模型被隔离机制的迁移关系覆盖。 -/
theorem defaultThreats_covered (M : SecarchIsolation.Mechanism) :
    SecarchCore.ThreatModelCovers M.step (defaultThreats M) := by
  intro tv hmem
  simp only [defaultThreats, List.mem_cons, List.not_mem_nil, or_false] at hmem
  obtain rfl | rfl | rfl | rfl | rfl := hmem
  · exact readThreat_captured M
  · exact writeThreat_captured M
  · exact grantReadThreat_captured M
  · exact grantWriteThreat_captured M
  · exact revokeThreat_captured M

/-- 默认威胁模型包含读授权向量（witness 可达性用）。 -/
theorem grantReadThreat_mem_default (M : SecarchIsolation.Mechanism) :
    grantReadThreat M ∈ defaultThreats M := by
  simp [defaultThreats]

/-! ## 3. 配置必要性：租户投影篡改的区分反例 -/

/-- 篡改租户投影的隔离配置：租户标签不再与资源归属可比。 -/
def badK8sIsolationConfig : SecarchIsolation.Config :=
  { restrictedBaseline.toIsolationConfig with
      tenantOf := fun p => tenantOfPrincipal p + 10 }

/-- 篡改配置后隔离机制仍然满足 `MechanismCorrect`（策略与共享面字段未变）。 -/
theorem badK8sIsolationConfig_mechanismCorrect :
    SecarchIsolation.MechanismCorrect isoMechanism badK8sIsolationConfig :=
  isoMechanismCorrect_of badK8sIsolationConfig (fun _ => rfl) (fun _ _ => rfl)

/-- 篡改后的配置不满足 `ConfigMatches`。 -/
theorem badK8sIsolationConfig_not_matches :
    ¬ SecarchIsolation.ConfigMatches isoMechanism badK8sIsolationConfig := by
  intro h
  have h1 := h.1 ⟨100⟩
  exact absurd h1 (by decide)

/-- 主体 `⟨100⟩` 获得资源 `⟨101⟩` 读授权后的状态。 -/
def stateGrantReadA : K8sState :=
  { emptyK8sState with
      readAccess := grantEntry emptyK8sState.readAccess ⟨100⟩ ⟨101⟩ }

/-- 上述状态由 `grantRead` 事件从初始状态一步可达。 -/
theorem isoStep_grantRead_A :
    isoMechanism.step emptyK8sState (K8sEvent.grantRead ⟨100⟩ ⟨101⟩)
      stateGrantReadA := by
  show isoPolicy ⟨100⟩ ⟨101⟩ = true ∧
    (∀ p' r',
      stateGrantReadA.readAccess p' r' =
        grantEntry emptyK8sState.readAccess ⟨100⟩ ⟨101⟩ p' r') ∧
    (∀ p' r', stateGrantReadA.writeAccess p' r' =
      emptyK8sState.writeAccess p' r')
  exact ⟨by decide, fun _ _ => rfl, fun _ _ => rfl⟩

/-- 攻击闭包下该读授权状态可达。 -/
theorem reachable_stateGrantReadA :
    SecarchCore.Reachable (attackStep isoMechanism (defaultThreats isoMechanism))
      isoMechanism.init stateGrantReadA :=
  SecarchCore.Reachable.step (SecarchCore.Reachable.init emptyK8sState_init)
    ⟨grantReadThreat isoMechanism, grantReadThreat_mem_default isoMechanism,
      ⟨isoStep_grantRead_A, by simp [isoMechanism, isoGrantReadTarget]⟩⟩

/-- `NoCrossRead` 的区分反例：机制正确、配置不匹配时读隔离不变量被打破。 -/
theorem k8s_no_cross_read_discriminates :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      ¬ SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) := by
  refine ⟨isoMechanism, badK8sIsolationConfig, defaultThreats isoMechanism,
    badK8sIsolationConfig_mechanismCorrect,
    badK8sIsolationConfig_not_matches,
    defaultThreats_covered isoMechanism, ?_⟩
  intro hinv
  have hstate := hinv stateGrantReadA reachable_stateGrantReadA
  have hacc : isoMechanism.readAccess stateGrantReadA ⟨100⟩ ⟨101⟩ = true := by
    show grantEntry emptyK8sState.readAccess ⟨100⟩ ⟨101⟩ ⟨100⟩ ⟨101⟩ = true
    simp [grantEntry]
  have hbroken := hstate ⟨100⟩ ⟨101⟩ hacc
  rcases hbroken with h | h
  · have h1 : (1 : Nat) + 10 = 1 := h
    omega
  · have hshared : isSharedResource ⟨101⟩ = true := h
    rw [show isSharedResource ⟨101⟩ = false by decide] at hshared
    exact Bool.false_ne_true hshared

/-! ## 4. 其余区分反例（复用理论包的通用见证） -/

/-- `no_cross_write` 的区分反例（理论包通用见证，配置被放松写面）。 -/
theorem k8s_no_cross_write_discriminates :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      ¬ SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossWrite M cfg) :=
  SecarchIsolation.config_necessity_write

/-- `shared_surface_controlled` 的区分反例（理论包通用见证，共享面被放松）。 -/
theorem k8s_shared_surface_controlled_discriminates :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.SharedSurfaceControlled M cfg) :=
  SecarchIsolation.discriminates_shared_surface_controlled

/-- `complete_mediation` 的区分反例（PEP 记账被跳过）。 -/
theorem k8s_complete_mediation_discriminates :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.CompleteMediation M cfg) :=
  SecarchMediation.complete_mediation_discriminates

/-- `default_deny` 的区分反例（打开默认放行）。 -/
theorem k8s_default_deny_discriminates :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchMediation.ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.DefaultDeny M cfg) :=
  SecarchMediation.default_deny_discriminates

/-- `no_bypass` 的区分反例（PEP 关闭）。 -/
theorem k8s_no_bypass_discriminates :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.NoBypass M cfg) :=
  SecarchMediation.no_bypass_discriminates

/-! ## 5. 机制必要性与非空虚性 -/

/-- 机制必要性（隔离面）：`MechanismCorrect` 假时不变量可被打破。 -/
theorem k8s_isolation_mechanism_necessity :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ¬ SecarchIsolation.MechanismCorrect M cfg ∧
      SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant (attackStep M tm) M.init
        (SecarchIsolation.NoCrossRead M cfg) :=
  SecarchIsolation.mechanism_necessity

/-- 配置必要性（隔离面）：`ConfigMatches` 假时不变量可被打破（Kubernetes 模型读授权）。 -/
theorem k8s_isolation_config_necessity :
    ∃ (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchIsolation.MechanismCorrect M cfg ∧
      ¬ SecarchIsolation.ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) :=
  k8s_no_cross_read_discriminates

/-- 机制必要性（策略执行面）。 -/
theorem k8s_mediation_mechanism_necessity :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.ConfigMatches M cfg ∧
      ¬ SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.CompleteMediation M cfg) :=
  SecarchMediation.mechanism_necessity

/-- 配置必要性（策略执行面）：默认放行配置下 `DefaultDeny` 被打破。 -/
theorem k8s_mediation_config_necessity :
    ∃ (M : SecarchMediation.Mechanism) (cfg : SecarchMediation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      SecarchMediation.MechanismCorrect M cfg ∧
      ¬ SecarchMediation.ConfigMatches M cfg ∧
      ¬ SecarchCore.Invariant
        (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchMediation.DefaultDeny M cfg) :=
  SecarchMediation.config_necessity

/-- 非空虚性：初始状态存在，且攻击闭包下存在非平凡可达状态，
    隔离三不变量在该状态同时成立。 -/
theorem k8s_nonvacuity :
    (∃ s : K8sState, isoMechanism.init s) ∧
      (∃ s : K8sState,
        SecarchCore.Reachable (attackStep isoMechanism (defaultThreats isoMechanism))
          isoMechanism.init s ∧
        s ≠ emptyK8sState ∧
        SecarchIsolation.NoCrossRead isoMechanism
          restrictedBaseline.toIsolationConfig s ∧
        SecarchIsolation.NoCrossWrite isoMechanism
          restrictedBaseline.toIsolationConfig s ∧
        SecarchIsolation.SharedSurfaceControlled isoMechanism
          restrictedBaseline.toIsolationConfig s) := by
  constructor
  · exact ⟨emptyK8sState, emptyK8sState_init⟩
  · refine ⟨stateGrantReadA, reachable_stateGrantReadA, ?_, ?_, ?_, ?_⟩
    · intro h
      have htrue : stateGrantReadA.readAccess ⟨100⟩ ⟨101⟩ = true := by
        show grantEntry emptyK8sState.readAccess ⟨100⟩ ⟨101⟩ ⟨100⟩ ⟨101⟩ = true
        simp [grantEntry]
      rw [h] at htrue
      exact Bool.false_ne_true htrue
    · exact (k8s_no_cross_read_instantiated (defaultThreats isoMechanism)
        restrictedBaseline_isoMechanismCorrect
        (defaultThreats_covered isoMechanism)) stateGrantReadA
        reachable_stateGrantReadA
    · exact (k8s_no_cross_write_instantiated (defaultThreats isoMechanism)
        restrictedBaseline_isoMechanismCorrect
        (defaultThreats_covered isoMechanism)) stateGrantReadA
        reachable_stateGrantReadA
    · exact (k8s_shared_surface_controlled_instantiated (defaultThreats isoMechanism)
        restrictedBaseline_isoMechanismCorrect
        (defaultThreats_covered isoMechanism)) stateGrantReadA
        reachable_stateGrantReadA

end SecarchAdapterK8s