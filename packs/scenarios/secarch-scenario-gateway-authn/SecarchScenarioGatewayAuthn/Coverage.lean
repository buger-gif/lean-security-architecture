import SecarchScenarioGatewayAuthn.TM

/-!
# SecarchScenarioGatewayAuthn.Coverage — 威胁模型覆盖性

本文件证明场景威胁模型 `tm` 被场景迁移关系 `scenarioStep` 捕获：

```
theorem coverage (idpCfg) : ThreatModelCovers (scenarioStep idpCfg) (tm idpCfg)
```

覆盖性来自三层组合：
* 网关侧向量 —— 经 `liftGatewayThreat` 提升后，由网关适配器的 `gatewayStep` 捕获；
* 身份侧向量 —— 经 `liftIdentityThreat` 提升后，由身份适配器的 `identityStep` 捕获；
* 跨模型向量 —— 直接以 `scenarioStep` 收尾，故自捕获。

同时给出 9 条逐向量覆盖定理（`coverage_sga_tv_01` … `coverage_sga_tv_09`）和
「攻击闭包 ⊆ 真实迁移」引理，供 `Scenario.lean` 的端到端定理使用。
-/

namespace SecarchScenarioGatewayAuthn

open SecarchCore (ThreatVector Captured ThreatModelCovers)
open SecarchTrustBoundary (Principal Channel Action Credential Token)
open SecarchMediation (Request Decision)

/-! ## 1. 逐向量覆盖定理（统一场景形态） -/

/-- SGA-TV-01：令牌伪造/签名绕过（网关侧）。 -/
theorem coverage_sga_tv_01 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga01)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga01 (by simp [gatewaySpecs]))

/-- SGA-TV-02：跨受众/跨签发方重放（网关侧）。 -/
theorem coverage_sga_tv_02 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga02)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga02 (by simp [gatewaySpecs]))

/-- SGA-TV-03：过期令牌复用（网关侧）。 -/
theorem coverage_sga_tv_03 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga03)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga03 (by simp [gatewaySpecs]))

/-- SGA-TV-04：confused deputy（网关侧）。 -/
theorem coverage_sga_tv_04 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga04)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga04 (by simp [gatewaySpecs]))

/-- SGA-TV-05：授权旁路 / 未走 ext_authz（网关侧）。 -/
theorem coverage_sga_tv_05 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga05)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga05 (by simp [gatewaySpecs]))

/-- SGA-TV-06：算法降级 / 算法混淆（网关侧）。 -/
theorem coverage_sga_tv_06 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftGatewayThreat (ThreatSpec.toVector specSga06)) :=
  captured_lift_gateway idpCfg
    (gatewaySpecs_captured specSga06 (by simp [gatewaySpecs]))

/-- SGA-TV-07：IdP 越权签发 / 跨受众令牌签发（身份侧）。 -/
theorem coverage_sga_tv_07 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftIdentityThreat (ThreatSpec.toVector (specSga07 idpCfg))) :=
  captured_lift_identity idpCfg
    (identitySpecs_captured idpCfg (specSga07 idpCfg) (by simp [identitySpecs]))

/-- SGA-TV-08：凭据跨通道使用 / 认证绑定破坏（身份侧）。 -/
theorem coverage_sga_tv_08 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg)
      (tm.liftIdentityThreat (ThreatSpec.toVector (specSga08 idpCfg))) :=
  captured_lift_identity idpCfg
    (identitySpecs_captured idpCfg (specSga08 idpCfg) (by simp [identitySpecs]))

/-- SGA-TV-09：令牌跨通道重放 / channel binding 破坏（跨模型）。 -/
theorem coverage_sga_tv_09 (idpCfg : IdentityConfig) :
    Captured (scenarioStep idpCfg) (ThreatSpec.toVector (specSga09 idpCfg)) :=
  crossModelSpecs_captured idpCfg (specSga09 idpCfg) (by simp [crossModelSpecs])

/-! ## 2. 组合覆盖定理 -/

/-- 网关侧威胁模型（作为 `tm` 的第一段）被场景迁移捕获。 -/
theorem coverage_gateway_part (idpCfg : IdentityConfig) :
    ∀ tv, tv ∈ gatewayThreats.map tm.liftGatewayThreat →
      Captured (scenarioStep idpCfg) tv := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  exact captured_lift_gateway idpCfg (gatewayThreats_captured spec hspec)

/-- 身份侧威胁模型（作为 `tm` 的第二段）被场景迁移捕获。 -/
theorem coverage_identity_part (idpCfg : IdentityConfig) :
    ∀ tv, tv ∈ (identityThreats idpCfg).map tm.liftIdentityThreat →
      Captured (scenarioStep idpCfg) tv := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  exact captured_lift_identity idpCfg (identityThreats_captured idpCfg spec hspec)

/-- 跨模型段被场景迁移捕获。 -/
theorem coverage_cross_part (idpCfg : IdentityConfig) :
    ∀ tv, tv ∈ crossModelThreats idpCfg → Captured (scenarioStep idpCfg) tv :=
  crossModelThreats_captured idpCfg

/-- **总覆盖定理**：场景威胁模型 `tm` 被 `scenarioStep` 捕获。

`tm` 的展开是 `gatewayThreats.map lift ++ (identityThreats.map lift ++ crossModelThreats)`；
三段分别由上述引理覆盖。 -/
theorem coverage (idpCfg : IdentityConfig) :
    ThreatModelCovers (scenarioStep idpCfg) (tm idpCfg) := by
  intro tv htv
  simp only [tm, List.mem_append] at htv
  rcases htv with (hmem | hmem) | hmem
  · exact coverage_gateway_part idpCfg tv hmem
  · exact coverage_identity_part idpCfg tv hmem
  · exact coverage_cross_part idpCfg tv hmem

/-- 攻击闭包（`tm` 中任一攻击谓词的并）是场景真实迁移的子集。

这是端到端定理的基础：攻击闭包中的每一步都走 `scenarioStep`，故适配器实例化
定理（对各自 `step` 的 `Invariant`）经 lift 后覆盖场景。 -/
theorem attack_closure_subset_step (idpCfg : IdentityConfig) {s : ScenarioState}
    {e : ScenarioEvent} {s' : ScenarioState} :
    (∃ tv, tv ∈ tm idpCfg ∧ tv.attack s e s') → scenarioStep idpCfg s e s' := by
  intro h
  obtain ⟨tv, hmem, hatk⟩ := h
  exact coverage idpCfg tv hmem s e s' hatk

/-! ## 3. 非空洞性 / 结构检查 -/

/-- 场景威胁模型恰好 9 条（6 网关 + 2 身份 + 1 跨模型）。 -/
theorem tm_length (idpCfg : IdentityConfig) : (tm idpCfg).length = 9 := by
  simp [tm, gatewayThreats, identityThreats, crossModelThreats, gatewaySpecs,
    identitySpecs, crossModelSpecs]

/-- 场景威胁模型非空（真实部署的 threatModel 至少应达到该下界）。 -/
theorem tm_nonempty (idpCfg : IdentityConfig) : ∃ tv, tv ∈ tm idpCfg := by
  refine ⟨tm.liftGatewayThreat (ThreatSpec.toVector specSga01), ?_⟩
  simp [tm, gatewayThreats, gatewaySpecs, List.mem_map]

/-- 网关侧条目数。 -/
theorem gatewaySpecs_length : gatewaySpecs.length = 6 := rfl

/-- 身份侧条目数。 -/
theorem identitySpecs_length (idpCfg : IdentityConfig) :
    (identitySpecs idpCfg).length = 2 := rfl

/-- 跨模型条目数。 -/
theorem crossModelSpecs_length (idpCfg : IdentityConfig) :
    (crossModelSpecs idpCfg).length = 1 := rfl

end SecarchScenarioGatewayAuthn