/-
  SecarchAdapterK8s.ConfigMatches
  `restrictedBaseline` 投影配置的配置匹配定理，以及 `laxBaseline` 的不匹配反例。

  证明策略：
  - 隔离面与策略执行面的机制正确性已在 Model.lean 中对规范配置证出；
  - 快照投影与规范配置扩展相等（读写字段仅差 `|| false`），因此
    `ConfigMatches` 逐字段消去；
  - 宽松基线没有默认拒绝 NetworkPolicy、admission 未启用，
    `allowRead`/`allowWrite` 恒为 true、`defaultDeny` 为 false，
    直接违反两个 `ConfigMatches`。
-/
import SecarchAdapterK8s.Snapshot

namespace SecarchAdapterK8s

/-! ## 快照投影与规范配置的关系 -/

/-- `restrictedBaseline` 的隔离投影等于规范隔离配置
    （读写字段只多出 `|| false`，`Bool.or_false` 消去）。 -/
theorem restrictedBaseline_toIsolationConfig_eq :
    restrictedBaseline.toIsolationConfig = canonicalIsolationConfig := by
  change (⟨tenantOfPrincipal, resourceOwner, isSharedResource, shareAllowFor,
            (fun p r => isoPolicy p r || false),
            (fun p r => isoWritePolicy p r || false), domainOf⟩ : SecarchIsolation.Config)
        = ⟨tenantOfPrincipal, resourceOwner, isSharedResource, shareAllowFor,
            isoPolicy, isoWritePolicy, domainOf⟩
  rw [SecarchIsolation.Config.mk.injEq]
  refine ⟨rfl, rfl, rfl, rfl, ?_, ?_, rfl⟩
  · funext p r
    exact Bool.or_false (isoPolicy p r)
  · funext p r
    exact Bool.or_false (isoWritePolicy p r)

/-- `restrictedBaseline` 的策略执行投影等于规范策略执行配置：三个 admission 拒绝
    开关、默认拒绝、PEP 启用均为 true。 -/
theorem restrictedBaseline_toMediationConfig_eq :
    restrictedBaseline.toMediationConfig = canonicalMediationConfig := rfl

/-- 收紧基线下隔离机制满足 `MechanismCorrect`（机制正确性由 Model.lean 证出，
    配置只影响 `shared`/`shareAllow`/`domain` 三个字段，而投影保持一致）。 -/
theorem restrictedBaseline_isoMechanismCorrect :
    SecarchIsolation.MechanismCorrect isoMechanism
      restrictedBaseline.toIsolationConfig :=
  isoMechanismCorrect_of _ (fun _ => rfl) (fun _ _ => rfl)

/-- 收紧基线下策略执行机制满足 `MechanismCorrect`。 -/
theorem restrictedBaseline_medMechanismCorrect :
    SecarchMediation.MechanismCorrect medMechanism
      restrictedBaseline.toMediationConfig :=
  medMechanismCorrect

/-! ## 配置匹配（主结论） -/

/-- 收紧基线的隔离投影满足 `SecarchIsolation.ConfigMatches`。 -/
theorem restrictedBaseline_isolationConfigMatches :
    SecarchIsolation.ConfigMatches isoMechanism
      restrictedBaseline.toIsolationConfig := by
  refine ⟨fun _ => rfl, fun _ => rfl, ?_, ?_, fun _ _ => Iff.rfl⟩
  · intro p r
    exact (Bool.or_false (isoPolicy p r)).symm
  · intro p r
    exact (Bool.or_false (isoWritePolicy p r)).symm

/-- 收紧基线的策略执行投影满足 `SecarchMediation.ConfigMatches`。 -/
theorem restrictedBaseline_mediationConfigMatches :
    SecarchMediation.ConfigMatches medMechanism
      restrictedBaseline.toMediationConfig :=
  medConfigMatches_canonical

/-- `adapter.config-matches` 条目的主定理：在 `restrictedBaseline` 投影配置下，
    两个机制的机制正确性与配置匹配同时成立。

    `hMech*` 参数对应假设账本中的 A-MECH-isolation / A-MECH-mediation：
    它们是「真实集群行为与本模型一致」的转移前提，由平台侧证据承担。 -/
theorem k8s_config_matches
    (hMechIso : SecarchIsolation.MechanismCorrect isoMechanism
      restrictedBaseline.toIsolationConfig)
    (hMechMed : SecarchMediation.MechanismCorrect medMechanism
      restrictedBaseline.toMediationConfig) :
    SecarchIsolation.MechanismCorrect isoMechanism
        restrictedBaseline.toIsolationConfig ∧
      SecarchIsolation.ConfigMatches isoMechanism
        restrictedBaseline.toIsolationConfig ∧
      SecarchMediation.MechanismCorrect medMechanism
        restrictedBaseline.toMediationConfig ∧
      SecarchMediation.ConfigMatches medMechanism
        restrictedBaseline.toMediationConfig :=
  ⟨hMechIso, restrictedBaseline_isolationConfigMatches,
   hMechMed, restrictedBaseline_mediationConfigMatches⟩

/-- `k8s_config_matches` 的非空可满足见证：无需外部假设，
    两个机制正确性与两个配置匹配在收紧基线上同时成立（模型内已证）。 -/
theorem k8s_config_matches_satisfiable :
    SecarchIsolation.MechanismCorrect isoMechanism
        restrictedBaseline.toIsolationConfig ∧
      SecarchIsolation.ConfigMatches isoMechanism
        restrictedBaseline.toIsolationConfig ∧
      SecarchMediation.MechanismCorrect medMechanism
        restrictedBaseline.toMediationConfig ∧
      SecarchMediation.ConfigMatches medMechanism
        restrictedBaseline.toMediationConfig :=
  ⟨restrictedBaseline_isoMechanismCorrect,
   restrictedBaseline_isolationConfigMatches,
   restrictedBaseline_medMechanismCorrect,
   restrictedBaseline_mediationConfigMatches⟩

/-! ## 不匹配反例（`laxBaseline`） -/

/-- 宽松基线的隔离投影不满足 `ConfigMatches`：
    没有默认拒绝 NetworkPolicy，`allowRead` 恒为 true，
    与机制侧「跨租户默认不可读」的策略冲突（取 `p=100`, `r=200`）。 -/
theorem laxBaseline_not_isolationConfigMatches :
    ¬ SecarchIsolation.ConfigMatches isoMechanism
      laxBaseline.toIsolationConfig := by
  intro h
  have hread := h.2.2.1 ⟨100⟩ ⟨200⟩
  have hlax :
      laxBaseline.toIsolationConfig.allowRead ⟨100⟩ ⟨200⟩ = true := by
    decide
  change isoPolicy ⟨100⟩ ⟨200⟩ = laxBaseline.toIsolationConfig.allowRead ⟨100⟩ ⟨200⟩ at hread
  rw [hlax] at hread
  have hcross : isoPolicy ⟨100⟩ ⟨200⟩ = false := by decide
  rw [hcross] at hread
  exact Bool.false_ne_true hread

/-- 宽松基线的策略执行投影不满足 `ConfigMatches`：
    admission 未启用且默认拒绝关闭，`defaultDeny = false` 直接违反契约。 -/
theorem laxBaseline_not_mediationConfigMatches :
    ¬ SecarchMediation.ConfigMatches medMechanism
      laxBaseline.toMediationConfig := by
  intro h
  have h1 : laxBaseline.toMediationConfig.defaultDeny = true := h.1
  have h2 : laxBaseline.toMediationConfig.defaultDeny = false := rfl
  rw [h2] at h1
  exact Bool.false_ne_true h1

/-! ## 摘要谓词（供 README 与 Pack 条目引用） -/

/-- 收紧基线的两个配置匹配同时成立（供条目陈述直接引用）。 -/
theorem restrictedBaseline_configMatches :
    SecarchIsolation.ConfigMatches isoMechanism
        restrictedBaseline.toIsolationConfig ∧
      SecarchMediation.ConfigMatches medMechanism
        restrictedBaseline.toMediationConfig :=
  ⟨restrictedBaseline_isolationConfigMatches,
   restrictedBaseline_mediationConfigMatches⟩

end SecarchAdapterK8s