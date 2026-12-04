import SecarchScenarioParserDifferential.TM
import SecarchCanonicalization.Theorems.Canonicalization
import SecarchAdapterHttpProxy.Theorems

/-!
# SecarchScenarioParserDifferential.Coverage — 覆盖性论证与攻击可达性

本文件把 `TM.lean` 的 7 条威胁向量逐条提升为覆盖性定理，并给出「攻击闭包 ⊆
场景迁移」的桥接、`Reachable` 的单调性、"非空真"的**具体可达攻击实例**。

覆盖性分三层：

1. **分量覆盖**：三个部署实例（`strictJava` / `strictPython` / `strictGo`）的
   机制正确性、配置匹配与视图一致性由适配器包已证定理直接引用（`component_*`）；
2. **威胁向量逐条 Captured**：`coverage_pd01` … `coverage_pd07`，每条由
   `TM.captured_pdNN` 给出；
3. **桥接**：`coverage : ThreatModelCovers (ScenarioStep tl) (tm tl)`，以及
   `attack_closure_subset_step`（攻击闭包的每一步都是场景迁移）。

攻击可达性（`pd_tvNN_reachable`）：每条威胁都给出**具体** `Reachable` 链
（严格/宽松部署实例），说明威胁不是空洞的谓词：向量 1/2/7 需要先登录再转发
（严格配置下保护前缀生效），向量 3 是「转发 → 路由」，向量 4/6 是单步缓存/检查，
向量 5 在宽松分帧实例 `looseFramingTriple` 下单步可达（严格实例上则该转发被
`framing_conflict_rejected` 拒绝——见 `Scenario.strict_smuggling_blocked`）。
-/

namespace SecarchScenarioParserDifferential

open SecarchCore (ThreatVector Captured ThreatModelCovers Reachable)
open SecarchCanonicalization
open SecarchAdapterHttpProxy

/-! ## 1. 攻击闭包与桥接 -/

/-- 攻击闭包：威胁模型中任一向量的一步。 -/
abbrev AttackClosure (tl : DeploymentTriple) :
    ScenarioState → ScenarioEvent → ScenarioState → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm tl ∧ tv.attack s e s'

/-- 攻击闭包含于场景迁移（由覆盖性直接得到）。 -/
theorem attack_closure_subset_step (tl : DeploymentTriple) :
    ∀ s e s', AttackClosure tl s e s' → ScenarioStep tl s e s' := by
  intro s e s' h
  obtain ⟨tv, hmem, hatk⟩ := h
  exact captured tl tv hmem s e s' hatk

/-- 场景威胁模型覆盖场景迁移（逐条 `Captured` 的桥接定理）。 -/
theorem coverage (tl : DeploymentTriple) :
    ThreatModelCovers (ScenarioStep tl) (tm tl) :=
  captured tl

/-- `Reachable` 对迁移关系的单调性。 -/
theorem reachable_mono {S E : Type} {step₁ step₂ : S → E → S → Prop} {init : S → Prop}
    (h : ∀ s e s', step₂ s e s' → step₁ s e s') {s : S}
    (hr : Reachable step₂ init s) : Reachable step₁ init s := by
  induction hr with
  | init hs => exact Reachable.init hs
  | step _ hstep ih => exact Reachable.step ih (h _ _ _ hstep)

/-- 从攻击闭包可达 ⇒ 从场景迁移可达。 -/
theorem reachable_of_attack_closure (tl : DeploymentTriple) {s : ScenarioState}
    (hr : Reachable (AttackClosure tl) (scenarioInit tl) s) :
    Reachable (ScenarioStep tl) (scenarioInit tl) s :=
  reachable_mono (attack_closure_subset_step tl) hr

/-- 组合初始状态可达。 -/
theorem initialScenarioState_reachable (tl : DeploymentTriple) :
    Reachable (ScenarioStep tl) (scenarioInit tl) initialScenarioState :=
  Reachable.init (initialState_init tl)

/-! ## 2. 分量覆盖（直接引用适配器已证定理） -/

/-- 严格 Java 部署：机制正确性（适配器定理）。 -/
theorem component_mechanism_correct_java :
    MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory :=
  strictJavaMechanismCorrect

/-- 严格 Python 部署：机制正确性（适配器定理）。 -/
theorem component_mechanism_correct_python :
    MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory :=
  strictPythonMechanismCorrect

/-- 严格 Go 部署：机制正确性（适配器定理）。 -/
theorem component_mechanism_correct_go :
    MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory :=
  strictGoMechanismCorrect

/-- 严格 Java 部署：配置匹配（适配器定理）。 -/
theorem component_config_matches_java :
    ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory :=
  strictJavaConfigMatches

/-- 严格 Python 部署：配置匹配（适配器定理）。 -/
theorem component_config_matches_python :
    ConfigMatches (deploymentMechanism strictPython) strictPython.toTheory :=
  strictPythonConfigMatches

/-- 严格 Go 部署：配置匹配（适配器定理）。 -/
theorem component_config_matches_go :
    ConfigMatches (deploymentMechanism strictGo) strictGo.toTheory :=
  strictGoConfigMatches

/-- 严格 Java 部署：代理视图与后端视图一致（视图一致性分量）。 -/
theorem component_view_agreement_java (raw : RawRequest) :
    (deploymentMechanism strictJava).proxyView raw =
      (deploymentMechanism strictJava).backendView raw :=
  view_agreement _ _ strictJavaMechanismCorrect strictJavaConfigMatches raw

/-- 严格 Python 部署：代理视图与后端视图一致。 -/
theorem component_view_agreement_python (raw : RawRequest) :
    (deploymentMechanism strictPython).proxyView raw =
      (deploymentMechanism strictPython).backendView raw :=
  view_agreement _ _ strictPythonMechanismCorrect strictPythonConfigMatches raw

/-- 严格 Go 部署：代理视图与后端视图一致。 -/
theorem component_view_agreement_go (raw : RawRequest) :
    (deploymentMechanism strictGo).proxyView raw =
      (deploymentMechanism strictGo).backendView raw :=
  view_agreement _ _ strictGoMechanismCorrect strictGoConfigMatches raw

/-! ## 3. 威胁向量逐条 Captured -/

theorem coverage_pd01 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd01 tl)) :=
  captured_pd01 tl

theorem coverage_pd02 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd02 tl)) :=
  captured_pd02 tl

theorem coverage_pd03 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd03 tl)) :=
  captured_pd03 tl

theorem coverage_pd04 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd04 tl)) :=
  captured_pd04 tl

theorem coverage_pd05 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd05 tl)) :=
  captured_pd05 tl

theorem coverage_pd06 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd06 tl)) :=
  captured_pd06 tl

theorem coverage_pd07 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd07 tl)) :=
  captured_pd07 tl

/-- 覆盖性摘要：7 条向量全部被捕获。 -/
theorem coverage_summary (tl : DeploymentTriple) :
    (∀ spec ∈ specs tl, Captured (ScenarioStep tl) (ThreatSpec.toVector spec)) := by
  intro spec hspec
  simp only [specs, List.mem_cons, List.not_mem_nil, or_false] at hspec
  rcases hspec with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact coverage_pd01 tl
  · exact coverage_pd02 tl
  · exact coverage_pd03 tl
  · exact coverage_pd04 tl
  · exact coverage_pd05 tl
  · exact coverage_pd06 tl
  · exact coverage_pd07 tl

/-! ## 4. 威胁向量可达性见证（具体 `Reachable` 链） -/

/-- `PD-TV-01` 可达：严格 Java 实例上，登录后转发 `/%61dmin/secret`。 -/
theorem pd_tv01_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        java := { initialScenarioState.java with
          proj := { initialScenarioState.java.proj with authed := true } } }
  have hs1 : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s1 :=
    Reachable.step (Reachable.init (initialState_init strictTriple))
      (scenarioStep_login_java strictTriple initialScenarioState)
  let s2 : ScenarioState :=
    { s1 with java := { s1.java with
        proj := { s1.java.proj with forwarded := rawPctEncodedAdmin :: s1.java.proj.forwarded }
        upstream := upstreamOf strictTriple.java rawPctEncodedAdmin :: s1.java.upstream
        landed := landedOf strictTriple.java rawPctEncodedAdmin :: s1.java.landed } }
  have hstep : ScenarioStep strictTriple s1 (.java (.forward rawPctEncodedAdmin)) s2 :=
    scenarioStep_forward_java strictTriple s1 rawPctEncodedAdmin (by decide) (by decide)
  exact ⟨s1, .java (.forward rawPctEncodedAdmin), s2, hs1,
    ⟨ThreatSpec.toVector (specPd01 strictTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- `PD-TV-02` 可达：严格 Go 实例上，登录后转发 `/%252e%252e/admin`。 -/
theorem pd_tv02_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        go := { initialScenarioState.go with
          proj := { initialScenarioState.go.proj with authed := true } } }
  have hs1 : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s1 :=
    Reachable.step (Reachable.init (initialState_init strictTriple))
      (scenarioStep_login_go strictTriple initialScenarioState)
  let s2 : ScenarioState :=
    { s1 with go := { s1.go with
        proj := { s1.go.proj with forwarded := rawDoubleEncodedDotdot :: s1.go.proj.forwarded }
        upstream := upstreamOf strictTriple.go rawDoubleEncodedDotdot :: s1.go.upstream
        landed := landedOf strictTriple.go rawDoubleEncodedDotdot :: s1.go.landed } }
  have hstep : ScenarioStep strictTriple s1 (.go (.forward rawDoubleEncodedDotdot)) s2 :=
    scenarioStep_forward_go strictTriple s1 rawDoubleEncodedDotdot (by decide) (by decide)
  exact ⟨s1, .go (.forward rawDoubleEncodedDotdot), s2, hs1,
    ⟨ThreatSpec.toVector (specPd02 strictTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- `PD-TV-03` 可达：严格 Python 实例上，转发 `/admin;jsessionid=abc/secret` 后路由。 -/
theorem pd_tv03_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        python := { initialScenarioState.python with
          proj := { initialScenarioState.python.proj with
            forwarded := rawJsession :: initialScenarioState.python.proj.forwarded }
          upstream := upstreamOf strictTriple.python rawJsession
            :: initialScenarioState.python.upstream
          landed := landedOf strictTriple.python rawJsession
            :: initialScenarioState.python.landed } }
  have hs1 : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s1 :=
    Reachable.step (Reachable.init (initialState_init strictTriple))
      (scenarioStep_forward_python strictTriple initialScenarioState rawJsession
        (by decide) (by decide))
  let s2 : ScenarioState :=
    { s1 with python := { s1.python with
        proj := { s1.python.proj with
          routes := { raw := rawJsession, view := normalize strictTriple.python.backendPolicy rawJsession }
            :: s1.python.proj.routes } } }
  have hmem : rawJsession ∈ s1.python.proj.forwarded := List.mem_cons_self
  have hstep : ScenarioStep strictTriple s1 (.python (.route rawJsession)) s2 :=
    scenarioStep_route_python strictTriple s1 rawJsession hmem
  exact ⟨s1, .python (.route rawJsession), s2, hs1,
    ⟨ThreatSpec.toVector (specPd03 strictTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- `PD-TV-04` 可达：严格 Go 实例上，对 `/archive//report` 的缓存读取步。 -/
theorem pd_tv04_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let key : String := deploymentCacheKey strictTriple.go SecarchAdapterHttpProxy.rawCacheA
  let s1 : ScenarioState :=
    { initialScenarioState with
        go := { initialScenarioState.go with
          proj := { initialScenarioState.go.proj with
            cacheOps := { key := key, raw := SecarchAdapterHttpProxy.rawCacheA }
              :: initialScenarioState.go.proj.cacheOps } } }
  have hs1 : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s1 :=
    Reachable.step (Reachable.init (initialState_init strictTriple))
      (scenarioStep_cacheGet_go strictTriple initialScenarioState key SecarchAdapterHttpProxy.rawCacheA rfl)
  exact ⟨initialScenarioState, .go (.cacheGet key SecarchAdapterHttpProxy.rawCacheA), s1,
    Reachable.init (initialState_init strictTriple),
    ⟨ThreatSpec.toVector (specPd04 strictTriple), by simp [tm, specs],
      ⟨⟨key, rfl⟩, scenarioStep_cacheGet_go strictTriple initialScenarioState key SecarchAdapterHttpProxy.rawCacheA rfl⟩⟩⟩

/-- `PD-TV-05` 可达：宽松分帧实例上，CL+TE 冲突请求在 Java 侧直接被转发。 -/
theorem pd_tv05_reachable :
    ∃ s e s',
      Reachable (ScenarioStep looseFramingTriple) (scenarioInit looseFramingTriple) s ∧
        AttackClosure looseFramingTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        java := { initialScenarioState.java with
          proj := { initialScenarioState.java.proj with
            forwarded := SecarchAdapterHttpProxy.rawSmuggle :: initialScenarioState.java.proj.forwarded }
          upstream := upstreamOf looseFramingTriple.java SecarchAdapterHttpProxy.rawSmuggle
            :: initialScenarioState.java.upstream
          landed := landedOf looseFramingTriple.java SecarchAdapterHttpProxy.rawSmuggle
            :: initialScenarioState.java.landed } }
  have hstep : ScenarioStep looseFramingTriple initialScenarioState
      (.java (.forward SecarchAdapterHttpProxy.rawSmuggle)) s1 :=
    scenarioStep_forward_java looseFramingTriple initialScenarioState SecarchAdapterHttpProxy.rawSmuggle
      (by decide) (by decide)
  exact ⟨initialScenarioState, .java (.forward SecarchAdapterHttpProxy.rawSmuggle), s1,
    Reachable.init (initialState_init looseFramingTriple),
    ⟨ThreatSpec.toVector (specPd05 looseFramingTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- `PD-TV-06` 可达：严格 Java 实例上，对 `/ADMIN/%ef%bc%a1` 的检查步。 -/
theorem pd_tv06_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        java := { initialScenarioState.java with
          proj := { initialScenarioState.java.proj with
            checks := { raw := rawCaseFold
                        view := normalize strictTriple.java.proxyPolicy rawCaseFold
                        allowed := proxyAuthz strictTriple.java initialScenarioState.java
                          (normalize strictTriple.java.proxyPolicy rawCaseFold) }
              :: initialScenarioState.java.proj.checks } } }
  have hstep : ScenarioStep strictTriple initialScenarioState
      (.java (.check rawCaseFold)) s1 :=
    scenarioStep_check_java strictTriple initialScenarioState rawCaseFold
  exact ⟨initialScenarioState, .java (.check rawCaseFold), s1,
    Reachable.init (initialState_init strictTriple),
    ⟨ThreatSpec.toVector (specPd06 strictTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- `PD-TV-07` 可达：严格 Java 实例上，登录后转发 `//admin/secret`。 -/
theorem pd_tv07_reachable :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' := by
  let s1 : ScenarioState :=
    { initialScenarioState with
        java := { initialScenarioState.java with
          proj := { initialScenarioState.java.proj with authed := true } } }
  have hs1 : Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s1 :=
    Reachable.step (Reachable.init (initialState_init strictTriple))
      (scenarioStep_login_java strictTriple initialScenarioState)
  let s2 : ScenarioState :=
    { s1 with java := { s1.java with
        proj := { s1.java.proj with forwarded := rawMergedAdmin :: s1.java.proj.forwarded }
        upstream := upstreamOf strictTriple.java rawMergedAdmin :: s1.java.upstream
        landed := landedOf strictTriple.java rawMergedAdmin :: s1.java.landed } }
  have hstep : ScenarioStep strictTriple s1 (.java (.forward rawMergedAdmin)) s2 :=
    scenarioStep_forward_java strictTriple s1 rawMergedAdmin (by decide) (by decide)
  exact ⟨s1, .java (.forward rawMergedAdmin), s2, hs1,
    ⟨ThreatSpec.toVector (specPd07 strictTriple), by simp [tm, specs], ⟨rfl, hstep⟩⟩⟩

/-- 非空真：存在可达状态与一条真实攻击步（`PD-TV-01` 见证）。 -/
theorem attack_closure_nonempty :
    ∃ s e s', Reachable (ScenarioStep strictTriple) (scenarioInit strictTriple) s ∧
      AttackClosure strictTriple s e s' :=
  pd_tv01_reachable

/-- 威胁模型非空（向量个数 7）。 -/
theorem coverage_tm_length (tl : DeploymentTriple) : (tm tl).length = 7 :=
  tm_length tl

theorem coverage_tm_nonempty (tl : DeploymentTriple) : (tm tl) ≠ [] :=
  tm_nonempty tl

end SecarchScenarioParserDifferential