import SecarchAdapterIdentity.Snapshot

/-!
# SecarchAdapterIdentity.ConfigMatches — 两份算法配置的匹配证明

`SecarchTrustBoundary.ConfigMatches` 要求四条：选定算法在白名单内、issuer 与
audience 不同、有效期上限为正、以及 `checkToken` 为真**当且仅当**令牌满足
issuer/audience/算法/有效期四项语境检查。

本文件对 `oidcRsaBaseline`（RS256）与 `oidcEs256Baseline`（ES256）分别给出独立等式
证明。两份证明都不依赖对方，体现算法（`selectedAlg`）是可以替换的 `ConfigItem`，
而不是硬编码在机制里的常量：同一份 `identityMech` 代码在两份配置上各自满足
`ConfigMatches`。这就是本适配器要证明的算法敏捷性。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-- RS256 基线配置满足 `ConfigMatches`。 -/
theorem oidcRsaBaseline_configMatches :
    ConfigMatches (identityMech oidcRsaBaseline) oidcRsaBaseline := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · decide
  · intro tok
    simp only [identityMech_checkToken, identityCheckToken, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq, and_assoc]

/-- ES256 基线配置满足 `ConfigMatches`（独立于 RS256 的证明）。

与 RS256 的差别只在 `selectedAlg` / `allowedAlgs` 两个 `ConfigItem`；本证明说明
算法敏捷性成立：机制代码不变，换算法配置后仍满足同一配置匹配契约。 -/
theorem oidcEs256Baseline_configMatches :
    ConfigMatches (identityMech oidcEs256Baseline) oidcEs256Baseline := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · decide
  · intro tok
    simp only [identityMech_checkToken, identityCheckToken, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq, and_assoc]

/-- 算法敏捷性：同一机制代码在两份仅算法不同的配置上分别满足 `ConfigMatches`，
且两份配置选定的算法不同。 -/
theorem identity_algorithm_agility :
    ConfigMatches (identityMech oidcRsaBaseline) oidcRsaBaseline ∧
      ConfigMatches (identityMech oidcEs256Baseline) oidcEs256Baseline ∧
      oidcRsaBaseline.selectedAlg ≠ oidcEs256Baseline.selectedAlg :=
  ⟨oidcRsaBaseline_configMatches, oidcEs256Baseline_configMatches, by decide⟩

/-- 非空性：至少存在一份具体配置（RS256 基线）满足配置匹配契约。 -/
theorem identity_config_matches_satisfiable :
    ∃ (M : Mechanism) (cfg : Config), ConfigMatches M cfg :=
  ⟨identityMech oidcRsaBaseline, oidcRsaBaseline, oidcRsaBaseline_configMatches⟩

/-- 配置项比较：两份基线只在算法相关 `ConfigItem` 上不同，其余策略相同。 -/
theorem identity_baselines_differ_only_in_alg :
    oidcRsaBaseline.issuer = oidcEs256Baseline.issuer ∧
      oidcRsaBaseline.audience = oidcEs256Baseline.audience ∧
      oidcRsaBaseline.maxTokenAge = oidcEs256Baseline.maxTokenAge ∧
      oidcRsaBaseline.allowedAlgs ≠ oidcEs256Baseline.allowedAlgs :=
  ⟨rfl, rfl, rfl, by decide⟩

end SecarchAdapterIdentity