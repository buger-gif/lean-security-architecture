/-
  SecarchAdapterGateway.ConfigMatches
  ===================================

  两条**配置匹配**证明线：

  * `SecarchMediation.ConfigMatches`：同一 `GatewayConfig` 投影到中介侧后，
    `defaultDeny` / `pepEnabled` 为真、初始状态干净（代数 0、无撤销、无许可、
    无检查/效果记录）；
  * `SecarchTrustBoundary.ConfigMatches`：`selectedAlg ∈ allowedAlgs`、
    issuer ≠ audience、令牌时龄上限为正、`checkToken` 恰好等价于
    「issuer ∧ audience ∧ 选定算法 ∧ 时龄」四项语境检查。

  证明全部是**配置值上的等式/蕴含**，没有把任何具体算法硬编码进证明代码：
  一般引理 `mediationConfigMatches` / `trustConfigMatches` 对任意
  `GatewayConfig` 成立，`strictBaseline`（RS256）与 `agileEs256`（ES256）
  只是两次不同的实例化（见文件末尾）——这就是算法敏捷性的形式化含义。

  反例：`laxNoAuthz`（未启用 ext_authz / 无默认拒绝 / 无时龄上限）不满足任一
  `ConfigMatches`，定理见本文件；算法错配配置（selectedAlg 不在白名单）给出
  信任边界侧的配置区分反例。
-/
import SecarchAdapterGateway.Snapshot

namespace SecarchAdapterGateway

/-! ## 1. 一般配置匹配引理（对任意 GatewayConfig 成立） -/

/-- 中介侧配置匹配：`defaultDeny`、`pepEnabled` 为真即匹配；初始状态由构造
    保证干净。证明不依赖任何具体配置值。 -/
theorem mediationConfigMatches (cfg : GatewayConfig)
    (hd : cfg.defaultDeny = true) (hp : cfg.pepEnabled = true) :
    SecarchMediation.ConfigMatches (gatewayMediationMech cfg) (mediationConfigOf cfg) := by
  refine ⟨hd, hp, ?_⟩
  intro s hs
  rw [hs]
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 信任边界侧配置匹配：四项配置条件成立即匹配。
    `checkToken_iff` 由 `gatewayCheckToken` 的定义直接给出，且 `selectedAlg`
    始终来自配置参数，因此对 RS256 / ES256 等任意算法配置同样成立。 -/
theorem trustConfigMatches (cfg : GatewayConfig)
    (hmem : cfg.selectedAlg ∈ cfg.allowedAlgs)
    (hsep : cfg.issuer ≠ cfg.audience)
    (hpos : cfg.maxTokenAge > 0) :
    SecarchTrustBoundary.ConfigMatches (gatewayTrustMech cfg) (trustConfigOf cfg) where
  selectedAlg_mem := hmem
  distinct_parties := hsep
  positive_lifetime := hpos
  checkToken_iff := by
    intro tok
    simp only [gatewayTrustMech, trustConfigOf, gatewayCheckToken, Bool.and_eq_true,
      beq_iff_eq, decide_eq_true_eq, and_assoc]

/-! ## 2. strictBaseline（RS256）的配置匹配 -/

theorem strictBaseline_mediation_matches :
    SecarchMediation.ConfigMatches (gatewayMediationMech strictBaseline)
      (mediationConfigOf strictBaseline) :=
  mediationConfigMatches strictBaseline (by decide) (by decide)

theorem strictBaseline_trust_matches :
    SecarchTrustBoundary.ConfigMatches (gatewayTrustMech strictBaseline)
      (trustConfigOf strictBaseline) :=
  trustConfigMatches strictBaseline (by decide) (by decide) (by decide)

/-! ## 3. agileEs256（ES256）的配置匹配——同一引理、不同配置值 -/

theorem agileEs256_mediation_matches :
    SecarchMediation.ConfigMatches (gatewayMediationMech agileEs256)
      (mediationConfigOf agileEs256) :=
  mediationConfigMatches agileEs256 (by decide) (by decide)

theorem agileEs256_trust_matches :
    SecarchTrustBoundary.ConfigMatches (gatewayTrustMech agileEs256)
      (trustConfigOf agileEs256) :=
  trustConfigMatches agileEs256 (by decide) (by decide) (by decide)

/-! ## 4. 反例：laxNoAuthz 不匹配 -/

/-- 宽松样例不满足中介侧 `ConfigMatches`：既无默认拒绝也未启用 ext_authz。 -/
theorem laxNoAuthz_mediation_config_not_matches :
    ¬ SecarchMediation.ConfigMatches (gatewayMediationMech laxNoAuthz)
      (mediationConfigOf laxNoAuthz) := by
  intro h
  have hd : (mediationConfigOf laxNoAuthz).defaultDeny = true := h.defaultDeny
  simp [mediationConfigOf, laxNoAuthz] at hd

/-- 宽松样例不满足信任边界侧 `ConfigMatches`：`max_token_age` 非正（不设上限）。 -/
theorem laxNoAuthz_trust_config_not_matches :
    ¬ SecarchTrustBoundary.ConfigMatches (gatewayTrustMech laxNoAuthz)
      (trustConfigOf laxNoAuthz) := by
  intro h
  have hpos : (trustConfigOf laxNoAuthz).maxTokenAge > 0 := h.positive_lifetime
  simp [trustConfigOf, laxNoAuthz] at hpos

/-! ## 5. 算法错配：selectedAlg 不在白名单时不匹配 -/

/-- 算法错配配置：白名单只声明 RS256，却选定 ES256 强校验。
    该配置不是合法部署（`selectedAlg` 必须来自 `allowedAlgs`）。 -/
def misalignedAlgConfig : GatewayConfig where
  pdpPolicy := baselinePolicy
  defaultDeny := true
  pepEnabled := true
  jwtRequired := true
  issuer := "auth.example.internal"
  audience := "api.example.com"
  allowedAlgs := ["RS256"]
  selectedAlg := "ES256"
  maxTokenAge := 300

/-- 配置区分反例：`allowedAlgs` 与 `selectedAlg` 错配时信任边界侧不匹配。 -/
theorem misalignedAlg_trust_config_not_matches :
    ¬ SecarchTrustBoundary.ConfigMatches (gatewayTrustMech misalignedAlgConfig)
      (trustConfigOf misalignedAlgConfig) := by
  intro h
  have hmem : (trustConfigOf misalignedAlgConfig).selectedAlg ∈
      (trustConfigOf misalignedAlgConfig).allowedAlgs := h.selectedAlg_mem
  simp [trustConfigOf, misalignedAlgConfig] at hmem

/-- 同一策略表、两种算法都满足配置匹配：算法是配置参数而不是证明代码的常量。 -/
theorem config_agility_witness :
    SecarchTrustBoundary.ConfigMatches (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline) ∧
      SecarchTrustBoundary.ConfigMatches (gatewayTrustMech agileEs256)
        (trustConfigOf agileEs256) :=
  ⟨strictBaseline_trust_matches, agileEs256_trust_matches⟩

end SecarchAdapterGateway