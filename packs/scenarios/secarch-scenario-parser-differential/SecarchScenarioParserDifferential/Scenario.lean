import SecarchScenarioParserDifferential.Coverage
import SecarchAdapterHttpProxy.Companions
import SecarchAdapterHttpProxy.Theorems

set_option linter.unusedVariables false

/-!
# SecarchScenarioParserDifferential.Scenario — 端到端定理

本文件在组合场景上证明「解析差异不可利用」的端到端结论。证明结构：

1. **支撑**：把理论包的六条 `canonicalization_*` 定理实例化到**组件级**——
   用「全迁移威胁模型」`[universalThreat step]` 使攻击闭包恰等于机制步本身
   （`universalClosure_eq`），因此得到
   `component_<prop> : Invariant step init (Prop M cfg)`；
2. **投影**：`reachable_java/python/go` 把组合场景的可达状态投影到各后端
   机制状态（交错语义的帧等式）；
3. **端到端**：攻击闭包 `AttackClosure strictTriple` 的每一步都是场景迁移
   （由 `hCover`），故可达性沿 `ScenarioStep` 保持；再对三个后端分别施加
   组件级不变量并合取。

配置常量消费方式与 `gateway-authn` / `multitenant-agent` 场景一致：严格配置的
`ConfigMatches` 已由适配器包证明（`strict*ConfigMatches`），端到端定理直接引用；
`hMech` 保留为条目前提 `A-MECH-http-proxy` 的 binder，`hCover` 为
`A-THREAT-MODEL` 的 binder。`A-CFG-http-proxy` / `A-DEPLOY-parser-differential`
在 `Pack.lean` 的 `premises` 中登记，运行时不需要额外 binder（配置证据已内化）。
-/

namespace SecarchScenarioParserDifferential

open SecarchCore (ThreatVector Captured ThreatModelCovers Reachable Invariant)
open SecarchCanonicalization
open SecarchAdapterHttpProxy

/-! ## 1. 全迁移威胁模型（组件级实例化支撑） -/

/-- 全迁移威胁向量：攻击谓词就是机制步本身。 -/
def universalThreat {S E : Type} (step : S → E → S → Prop) : ThreatVector S E where
  id := "support.universal-transition"
  source := "support"
  attack := step

/-- 全迁移向量被捕获（平凡）。 -/
theorem universalThreat_captured {S E : Type} (step : S → E → S → Prop) :
    Captured step (universalThreat step) :=
  fun _ _ _ h => h

/-- 全迁移模型的攻击闭包恰等于机制步（用于把理论定理实例化到组件级）。 -/
theorem universalClosure_eq {S E : Type} (step : S → E → S → Prop) :
    (fun s e s' => ∃ tv : ThreatVector S E, tv ∈ [universalThreat step] ∧ tv.attack s e s')
      = step := by
  funext s e s'
  apply propext
  constructor
  · intro h
    obtain ⟨tv, hmem, hatk⟩ := h
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hmem
    rw [hmem] at hatk
    exact hatk
  · intro h
    exact ⟨universalThreat step, by simp, h⟩

/-- 组件级覆盖：全迁移模型覆盖机制步。 -/
theorem universalThreat_covers {S E : Type} (step : S → E → S → Prop) :
    ThreatModelCovers step [universalThreat step] := by
  intro tv htv
  simp only [List.mem_cons, List.not_mem_nil, or_false] at htv
  rw [htv]
  exact universalThreat_captured step

/-! ## 2. 组件级不变量（理论定理的实例化） -/

theorem component_normalize_idempotent (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (NormalizeIdempotent (deploymentMechanism d) d.toTheory) := by
  intro s _ raw
  exact normalize_view_fixed _ _ hMech hCfg raw

theorem component_canonical_agreement (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (CanonicalAgreement (deploymentMechanism d) d.toTheory) := by
  intro s _ raw _
  exact resource_agreement _ _ hMech hCfg raw

theorem component_no_differential_bypass (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (NoDifferentialBypass (deploymentMechanism d) d.toTheory) := by
  intro s _ raw _ hprot
  exact no_differential_bypass_conclusion _ _ hMech hCfg raw hprot

theorem component_no_route_confusion (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (NoRouteConfusion (deploymentMechanism d) d.toTheory) := by
  have h := canonicalization_no_route_confusion (deploymentMechanism d) d.toTheory
    [universalThreat (deploymentMechanism d).step] hMech hCfg
    (universalThreat_covers _)
  rwa [universalClosure_eq] at h

theorem component_no_cache_confusion (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (NoCacheConfusion (deploymentMechanism d) d.toTheory) := by
  have h := canonicalization_no_cache_confusion (deploymentMechanism d) d.toTheory
    [universalThreat (deploymentMechanism d).step] hMech hCfg
    (universalThreat_covers _)
  rwa [universalClosure_eq] at h

theorem component_no_smuggling (d : Deployment)
    (hMech : MechanismCorrect (deploymentMechanism d) d.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism d) d.toTheory) :
    Invariant (deploymentMechanism d).step (deploymentMechanism d).init
      (NoSmuggling (deploymentMechanism d) d.toTheory) := by
  have h := canonicalization_no_smuggling (deploymentMechanism d) d.toTheory
    [universalThreat (deploymentMechanism d).step] hMech hCfg
    (universalThreat_covers _)
  rwa [universalClosure_eq] at h

/-! ## 3. 组合可达性投影 -/

theorem reachable_java (tl : DeploymentTriple) {s : ScenarioState}
    (hs : Reachable (ScenarioStep tl) (scenarioInit tl) s) :
    Reachable (deploymentMechanism tl.java).step (deploymentMechanism tl.java).init s.java := by
  induction hs with
  | init h => exact Reachable.init h.1
  | step hr hstep ih =>
      cases hstep with
      | java hstep' _ _ => exact Reachable.step ih hstep'
      | python hstep' hjava _ => rw [hjava]; exact ih
      | go hstep' hjava _ => rw [hjava]; exact ih

theorem reachable_python (tl : DeploymentTriple) {s : ScenarioState}
    (hs : Reachable (ScenarioStep tl) (scenarioInit tl) s) :
    Reachable (deploymentMechanism tl.python).step (deploymentMechanism tl.python).init s.python := by
  induction hs with
  | init h => exact Reachable.init h.2.1
  | step hr hstep ih =>
      cases hstep with
      | java hstep' hpython _ => rw [hpython]; exact ih
      | python hstep' _ _ => exact Reachable.step ih hstep'
      | go hstep' _ hgo => rw [hgo]; exact ih

theorem reachable_go (tl : DeploymentTriple) {s : ScenarioState}
    (hs : Reachable (ScenarioStep tl) (scenarioInit tl) s) :
    Reachable (deploymentMechanism tl.go).step (deploymentMechanism tl.go).init s.go := by
  induction hs with
  | init h => exact Reachable.init h.2.2
  | step hr hstep ih =>
      cases hstep with
      | java hstep' _ hgo => rw [hgo]; exact ih
      | python hstep' _ hgo => rw [hgo]; exact ih
      | go hstep' _ _ => exact Reachable.step ih hstep'

/-! ## 4. 组合谓词 -/

def noDifferentialBypassAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  NoDifferentialBypass (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  NoDifferentialBypass (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  NoDifferentialBypass (deploymentMechanism tl.go) tl.go.toTheory s.go

def noRouteConfusionAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  NoRouteConfusion (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  NoRouteConfusion (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  NoRouteConfusion (deploymentMechanism tl.go) tl.go.toTheory s.go

def noCacheConfusionAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  NoCacheConfusion (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  NoCacheConfusion (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  NoCacheConfusion (deploymentMechanism tl.go) tl.go.toTheory s.go

def noSmugglingAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  NoSmuggling (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  NoSmuggling (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  NoSmuggling (deploymentMechanism tl.go) tl.go.toTheory s.go

def normalizeIdempotentAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  NormalizeIdempotent (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  NormalizeIdempotent (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  NormalizeIdempotent (deploymentMechanism tl.go) tl.go.toTheory s.go

def canonicalAgreementAll (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  CanonicalAgreement (deploymentMechanism tl.java) tl.java.toTheory s.java ∧
  CanonicalAgreement (deploymentMechanism tl.python) tl.python.toTheory s.python ∧
  CanonicalAgreement (deploymentMechanism tl.go) tl.go.toTheory s.go

/-! ## 5. 端到端定理（前缀 `scenario_parser_differential_`） -/

/-- 攻击闭包的每一步都是场景迁移（消费 `hCover`）。 -/
theorem attack_closure_le_scenario_step (tl : DeploymentTriple)
    (hCover : ThreatModelCovers (ScenarioStep tl) (tm tl)) :
    ∀ s e s', AttackClosure tl s e s' → ScenarioStep tl s e s' := by
  intro s e s' h
  obtain ⟨tv, hmem, hatk⟩ := h
  exact hCover tv hmem s e s' hatk

theorem scenario_parser_differential_no_differential_bypass
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (noDifferentialBypassAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_no_differential_bypass strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_no_differential_bypass strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_no_differential_bypass strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

theorem scenario_parser_differential_no_route_confusion
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (noRouteConfusionAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_no_route_confusion strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_no_route_confusion strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_no_route_confusion strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

theorem scenario_parser_differential_no_cache_confusion
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (noCacheConfusionAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_no_cache_confusion strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_no_cache_confusion strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_no_cache_confusion strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

theorem scenario_parser_differential_no_smuggling
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (noSmugglingAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_no_smuggling strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_no_smuggling strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_no_smuggling strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

theorem scenario_parser_differential_normalize_idempotent
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (normalizeIdempotentAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_normalize_idempotent strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_normalize_idempotent strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_normalize_idempotent strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

theorem scenario_parser_differential_canonical_agreement
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (canonicalAgreementAll strictTriple) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_canonical_agreement strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_canonical_agreement strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_canonical_agreement strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

/-! ### 5.1 后端专属结论（Java / Python / Go 各至少 1 条） -/

/-- Java 后端：鉴权绕过与路由混淆都不可能。 -/
theorem scenario_parser_differential_strict_java
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (fun s =>
        NoDifferentialBypass (deploymentMechanism strictJava) strictJava.toTheory s.java ∧
        NoRouteConfusion (deploymentMechanism strictJava) strictJava.toTheory s.java) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_no_differential_bypass strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep),
    component_no_route_confusion strictJava hMechJ strictJavaConfigMatches
      s.java (reachable_java strictTriple hsStep)⟩

/-- Python 后端：视图一致与路由混淆都不可能。 -/
theorem scenario_parser_differential_strict_python
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (fun s =>
        CanonicalAgreement (deploymentMechanism strictPython) strictPython.toTheory s.python ∧
        NoRouteConfusion (deploymentMechanism strictPython) strictPython.toTheory s.python) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_canonical_agreement strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep),
    component_no_route_confusion strictPython hMechP strictPythonConfigMatches
      s.python (reachable_python strictTriple hsStep)⟩

/-- Go 后端：规范化幂等与鉴权绕过都不可能。 -/
theorem scenario_parser_differential_strict_go
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (fun s =>
        NormalizeIdempotent (deploymentMechanism strictGo) strictGo.toTheory s.go ∧
        NoDifferentialBypass (deploymentMechanism strictGo) strictGo.toTheory s.go) := by
  have hSub := attack_closure_le_scenario_step strictTriple hCover
  intro s hs
  have hsStep : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s :=
    reachable_mono hSub hs
  exact ⟨
    component_normalize_idempotent strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep),
    component_no_differential_bypass strictGo hMechG strictGoConfigMatches
      s.go (reachable_go strictTriple hsStep)⟩

/-! ### 5.2 聚合定理 -/

/-- 聚合端到端结论：六类性质在三个后端上同时成立。 -/
theorem scenario_parser_differential_all_properties
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple)
      (fun s =>
        noDifferentialBypassAll strictTriple s ∧
        noRouteConfusionAll strictTriple s ∧
        noCacheConfusionAll strictTriple s ∧
        noSmugglingAll strictTriple s ∧
        normalizeIdempotentAll strictTriple s ∧
        canonicalAgreementAll strictTriple s) := by
  intro s hs
  exact ⟨
    scenario_parser_differential_no_differential_bypass hMechJ hMechP hMechG hCover s hs,
    scenario_parser_differential_no_route_confusion hMechJ hMechP hMechG hCover s hs,
    scenario_parser_differential_no_cache_confusion hMechJ hMechP hMechG hCover s hs,
    scenario_parser_differential_no_smuggling hMechJ hMechP hMechG hCover s hs,
    scenario_parser_differential_normalize_idempotent hMechJ hMechP hMechG hCover s hs,
    scenario_parser_differential_canonical_agreement hMechJ hMechP hMechG hCover s hs⟩

/-! ## 6. 见证与反例（算法/版本无关） -/

/-- 初始状态非空。 -/
theorem scenario_parser_differential_initial_state_nonempty :
    ∃ s : ScenarioState, scenarioInit strictTriple s :=
  ⟨initialScenarioState, initialState_init strictTriple⟩

/-- 攻击闭包非空：存在可达攻击实例（可达状态 + 一条攻击步）。 -/
theorem scenario_parser_differential_attack_closure_nonempty :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' :=
  attack_closure_nonempty

/-- **宽松配置反例**：`laxBackendDecodes`（nginx 原样转发 + 双层解码）下，
转发 `/%252e%252e/admin` 的可达状态违反 `NoDifferentialBypass`。 -/
theorem scenario_parser_differential_lax_bypass_witness :
    ∃ s : ScenarioState,
      Reachable (ScenarioStep laxTriple) (scenarioInit laxTriple) s ∧
      ¬ NoDifferentialBypass (deploymentMechanism laxBackendDecodes)
          laxBackendDecodes.toTheory s.java := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        java := { initialScenarioState.java with
          proj := { initialScenarioState.java.proj with
            forwarded := rawDoubleEncodedDotdot :: initialScenarioState.java.proj.forwarded }
          upstream := upstreamOf laxTriple.java rawDoubleEncodedDotdot
            :: initialScenarioState.java.upstream
          landed := landedOf laxTriple.java rawDoubleEncodedDotdot
            :: initialScenarioState.java.landed } }
  refine ⟨s1, ?_, ?_⟩
  · exact Reachable.step (Reachable.init (initialState_init laxTriple))
      (scenarioStep_forward_java laxTriple initialScenarioState rawDoubleEncodedDotdot
        (by decide) (by decide))
  · intro h
    have hmem : rawDoubleEncodedDotdot ∈ s1.java.proj.forwarded := List.mem_cons_self
    have hprot : (deploymentMechanism laxBackendDecodes).isProtected
        ((deploymentMechanism laxBackendDecodes).backendView rawDoubleEncodedDotdot) := by
      unfold deploymentMechanism
      decide
    have hnot : ¬ (deploymentMechanism laxBackendDecodes).isProtected
        ((deploymentMechanism laxBackendDecodes).proxyView rawDoubleEncodedDotdot) := by
      unfold deploymentMechanism
      decide
    exact hnot (h rawDoubleEncodedDotdot hmem hprot).1

/-- **严格配置不可达**：严格三后端实例下，可达状态里不存在 Java 侧
`NoDifferentialBypass` 违反。 -/
theorem scenario_parser_differential_strict_bypass_unreachable :
    ¬ ∃ s : ScenarioState,
      Reachable (AttackClosure strictTriple) (scenarioInit strictTriple) s ∧
      ¬ NoDifferentialBypass (deploymentMechanism strictJava) strictJava.toTheory s.java := by
  rintro ⟨s, hs, hbad⟩
  have hall := scenario_parser_differential_no_differential_bypass
    strictJavaMechanismCorrect strictPythonMechanismCorrect strictGoMechanismCorrect
    (coverage strictTriple) s hs
  exact hbad hall.1

/-- **严格配置下走私被拒**：CL+TE 冲突请求不能出现在 Java 侧已转发集合中。 -/
theorem scenario_parser_differential_strict_smuggling_blocked :
    ∀ s : ScenarioState,
      Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s →
      SecarchAdapterHttpProxy.rawSmuggle ∉ s.java.proj.forwarded := by
  intro s hs hmem
  have hsStep := reachable_java strictTriple hs
  have h := component_no_smuggling strictJava strictJavaMechanismCorrect
    strictJavaConfigMatches s.java hsStep
  exact (h SecarchAdapterHttpProxy.rawSmuggle hmem) (by
    unfold FramingConflict
    decide)

/-- **机制必要性**：宽松分帧机制即便 `ConfigMatches` 成立，仍可到达违反
`NoSmuggling` 的状态——`hMech`（`MechanismCorrect`）是端到端结论的必要前提。 -/
theorem scenario_parser_differential_mechanism_necessity :
    (∃ cfg : Config, ConfigMatches (deploymentMechanism looseFraming) cfg) ∧
    ¬ MechanismCorrect (deploymentMechanism looseFraming) looseFraming.toTheory ∧
    ∃ s : MechanismState,
      Reachable (deploymentMechanism looseFraming).step
        (deploymentMechanism looseFraming).init s ∧
      ¬ NoSmuggling (deploymentMechanism looseFraming) looseFraming.toTheory s :=
  ⟨⟨looseFraming.toTheory, looseFramingConfigMatches⟩, looseFraming_not_correct,
   ⟨_, looseFraming_reach_forward, looseFraming_smuggling_fails⟩⟩

/-- **配置必要性**：`laxBackendDecodes` 的机制契约成立，但 `ConfigMatches`
失败，可达状态违反 `NoDifferentialBypass`——配置对齐（`A-CFG-http-proxy`）是
结论的必要前提。 -/
theorem scenario_parser_differential_config_discriminator :
    MechanismCorrect (deploymentMechanism laxBackendDecodes) laxBackendDecodes.toTheory ∧
    ¬ ConfigMatches (deploymentMechanism laxBackendDecodes) laxBackendDecodes.toTheory ∧
    ∃ s : MechanismState,
      Reachable (deploymentMechanism laxBackendDecodes).step
        (deploymentMechanism laxBackendDecodes).init s ∧
      ¬ NoDifferentialBypass (deploymentMechanism laxBackendDecodes)
        laxBackendDecodes.toTheory s :=
  ⟨deploymentMechanism_correct laxBackendDecodes rfl rfl, laxBackendDecodes_not_matches,
   ⟨_, laxBackendDecodes_reach_forward, laxBackendDecodes_differential_fails⟩⟩

/-- **前提可满足**：严格三后端部署上机制正确性 + 配置匹配可满足，且威胁模型
覆盖组合场景迁移（`satisfiableBy` 证据）。 -/
theorem scenario_parser_differential_premises_satisfiable :
    (∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg) ∧
    ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple) :=
  ⟨strictJava_config_matches_satisfiable, coverage strictTriple⟩

/-- 三个严格部署实例均满足「机制正确 + 配置匹配」三元组。 -/
theorem scenario_parser_differential_backends_satisfiable :
    (∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg) ∧
    (∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg) ∧
    (∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg) :=
  ⟨strictJava_config_matches_satisfiable,
   strictPython_config_matches_satisfiable,
   strictGo_config_matches_satisfiable⟩

end SecarchScenarioParserDifferential