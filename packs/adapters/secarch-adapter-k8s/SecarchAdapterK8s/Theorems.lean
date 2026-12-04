/-
  SecarchAdapterK8s.Theorems
  用理论包条目实例化适配器结论。

  每条定理沿用理论包的「攻击闭包」形状：
  `Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (Inv M cfg)`，
  其中 `hMech`（机制正确性转移前提）与 `hCover`（威胁模型覆盖）保留为参数，
  `hCfg`（配置匹配）由本包 ConfigMatches.lean 对 `restrictedBaseline` 投影消去。

  条目 id ↔ 定理名见 Pack.lean 与本文件各定理的文档注释。
-/
import SecarchAdapterK8s.ConfigMatches

namespace SecarchAdapterK8s

/-! ## 隔离面（`SecarchIsolation`） -/

/-- 条目 `adapter.no-cross-read`：收紧基线下跨租户读不可达
    （攻击闭包包含威胁模型中的全部攻击）。 -/
theorem k8s_no_cross_read_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism
      restrictedBaseline.toIsolationConfig)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.NoCrossRead isoMechanism
        restrictedBaseline.toIsolationConfig) :=
  SecarchIsolation.no_cross_read isoMechanism
    restrictedBaseline.toIsolationConfig tm hMech
    restrictedBaseline_isolationConfigMatches hCover

/-- 条目 `adapter.no-cross-write`：收紧基线下跨租户写不可达。 -/
theorem k8s_no_cross_write_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism
      restrictedBaseline.toIsolationConfig)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.NoCrossWrite isoMechanism
        restrictedBaseline.toIsolationConfig) :=
  SecarchIsolation.no_cross_write isoMechanism
    restrictedBaseline.toIsolationConfig tm hMech
    restrictedBaseline_isolationConfigMatches hCover

/-- 条目 `adapter.shared-surface-controlled`：共享面（只读共享资源）被策略约束。
    内容与理论包同名定理一致，显式实例化到收紧基线。 -/
theorem k8s_shared_surface_controlled_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism
      restrictedBaseline.toIsolationConfig)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.SharedSurfaceControlled isoMechanism
        restrictedBaseline.toIsolationConfig) :=
  SecarchIsolation.shared_surface_controlled isoMechanism
    restrictedBaseline.toIsolationConfig tm hMech
    restrictedBaseline_isolationConfigMatches hCover

/-! ## 策略执行面（`SecarchMediation`） -/

/-- 条目 `adapter.complete-mediation`：admission 作为 PEP 时不存在未检查的效果。 -/
theorem k8s_complete_mediation_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchMediation.MechanismCorrect medMechanism
      restrictedBaseline.toMediationConfig)
    (hCover : SecarchCore.ThreatModelCovers medMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      medMechanism.init
      (SecarchMediation.CompleteMediation medMechanism
        restrictedBaseline.toMediationConfig) :=
  SecarchMediation.complete_mediation medMechanism
    restrictedBaseline.toMediationConfig tm hMech
    restrictedBaseline_mediationConfigMatches hCover

/-- 条目 `adapter.default-deny`：无匹配 admission 策略时默认拒绝。 -/
theorem k8s_default_deny_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchMediation.MechanismCorrect medMechanism
      restrictedBaseline.toMediationConfig)
    (hCover : SecarchCore.ThreatModelCovers medMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      medMechanism.init
      (SecarchMediation.DefaultDeny medMechanism
        restrictedBaseline.toMediationConfig) :=
  SecarchMediation.default_deny medMechanism
    restrictedBaseline.toMediationConfig tm hMech
    restrictedBaseline_mediationConfigMatches hCover

/-- 条目 `adapter.no-bypass`：所有已执行效果都经过 PEP（`pepOn` 为 true）。 -/
theorem k8s_no_bypass_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchMediation.MechanismCorrect medMechanism
      restrictedBaseline.toMediationConfig)
    (hCover : SecarchCore.ThreatModelCovers medMechanism.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      medMechanism.init
      (SecarchMediation.NoBypass medMechanism
        restrictedBaseline.toMediationConfig) :=
  SecarchMediation.no_bypass medMechanism
    restrictedBaseline.toMediationConfig tm hMech
    restrictedBaseline_mediationConfigMatches hCover

end SecarchAdapterK8s