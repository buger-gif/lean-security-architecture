/-
  Companions：每条 `modelChecked` 条目的伴随证据。

对六条规范化不变量，本文件给出：

- `*_satisfiable`：存在机制、配置与威胁模型使不变量成立（输入为严格对齐部署
  strictJava 与空威胁模型，直接复用 `Theorems.lean` 的实例化定理）；
- `*_discriminates`：存在配置使该不变量失败，且失败状态可达（反例路径对应
  `Snapshot.lean` 中真实部署差异）；
- `mechanism_necessity`：配置满足但机制契约失败时，`no_smuggling` 可被破坏
  （looseFraming：代理接受 CL+TE 冲突）；
- `config_necessity`：机制契约满足但 `ConfigMatches` 失败时，
  `no_differential_bypass` 可被破坏（laxBackendDecodes：双重解码）；
- `nonvacuity`：存在机制、配置、可达状态与已转发请求，模型不空转。
-/
import SecarchAdapterHttpProxy.ConfigMatches
import SecarchAdapterHttpProxy.Theorems
import SecarchCore.Threats

namespace SecarchAdapterHttpProxy

open SecarchCanonicalization

/-! ## 1. 基础：初始状态与空威胁模型 -/

/-- 初始部署状态：空投影、无上游记录、未落点。 -/
def deployInit : MechanismState := {}

/-- 初始状态满足 `deploymentMechanism.init`。 -/
theorem deployInit_init (d : Deployment) : (deploymentMechanism d).init deployInit :=
  ⟨rfl, rfl, rfl⟩

/-- 初始状态可达。 -/
theorem deployInit_reachable (d : Deployment) :
    SecarchCore.Reachable (deploymentMechanism d).step (deploymentMechanism d).init deployInit :=
  SecarchCore.Reachable.init (deployInit_init d)

/-- 空威胁模型覆盖：没有任何向量需要被捕获。 -/
theorem deployment_covers_nil (d : Deployment) :
    SecarchCore.ThreatModelCovers (deploymentMechanism d).step [] := by
  intro tv h
  simp at h

/-! ## 2. 六条不变量的可满足性（`satisfiableBy`） -/

/-- `canonicalization_idempotent` 可满足：strictJava + 空威胁模型。 -/
theorem canonicalization_idempotent_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (NormalizeIdempotent M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_idempotent_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-- `canonicalization_canonical_agreement` 可满足。 -/
theorem canonicalization_canonical_agreement_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (CanonicalAgreement M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_canonical_agreement_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-- `canonicalization_no_differential_bypass` 可满足。 -/
theorem canonicalization_no_differential_bypass_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (NoDifferentialBypass M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_no_differential_bypass_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-- `canonicalization_no_route_confusion` 可满足。 -/
theorem canonicalization_no_route_confusion_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (NoRouteConfusion M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_no_route_confusion_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-- `canonicalization_no_cache_confusion` 可满足。 -/
theorem canonicalization_no_cache_confusion_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (NoCacheConfusion M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_no_cache_confusion_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-- `canonicalization_no_smuggling` 可满足。 -/
theorem canonicalization_no_smuggling_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      SecarchCore.ThreatModelCovers M.step tm ∧
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (NoSmuggling M cfg) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, [], strictJavaMechanismCorrect,
    strictJavaConfigMatches, deployment_covers_nil strictJava, ?_⟩
  exact canonicalization_no_smuggling_instantiated [] strictJavaMechanismCorrect
    strictJavaConfigMatches (deployment_covers_nil strictJava)

/-! ## 3. 反例路径：可达状态与不变量失败 -/

/-- `laxBackendDecodes` 把 `/%252e%252e/admin` 转发出去后的状态。 -/
def stLaxBackendForwarded : MechanismState where
  proj := { forwarded := [rawDoubleEncodedDotdot] }
  upstream := [upstreamOf laxBackendDecodes rawDoubleEncodedDotdot]
  landed := [landedOf laxBackendDecodes rawDoubleEncodedDotdot]

/-- `laxBackendDecodes`：原始 target 被转发（`proxy_pass $request_uri`）。 -/
theorem laxBackendDecodes_reach_forward :
    SecarchCore.Reachable (deploymentMechanism laxBackendDecodes).step
      (deploymentMechanism laxBackendDecodes).init stLaxBackendForwarded := by
  exact SecarchCore.Reachable.step (deployInit_reachable laxBackendDecodes)
    (DeploymentStep.forward deployInit rawDoubleEncodedDotdot (by decide) (by decide))

/-- `laxBackendDecodes` 的差分包绕过：原始请求被转发，后端视图命中 `/admin`
而代理视图不命中。 -/
theorem laxBackendDecodes_differential_fails :
    ¬ NoDifferentialBypass (deploymentMechanism laxBackendDecodes)
        laxBackendDecodes.toTheory stLaxBackendForwarded := by
  intro h
  have hmem : rawDoubleEncodedDotdot ∈
      ((deploymentMechanism laxBackendDecodes).proj stLaxBackendForwarded).forwarded := by
    simp [stLaxBackendForwarded, deploymentMechanism]
  have hprot : (deploymentMechanism laxBackendDecodes).isProtected
      ((deploymentMechanism laxBackendDecodes).backendView rawDoubleEncodedDotdot) := by
    unfold deploymentMechanism
    decide
  have hconcl := h rawDoubleEncodedDotdot hmem hprot
  have hnot : ¬ (deploymentMechanism laxBackendDecodes).isProtected
      ((deploymentMechanism laxBackendDecodes).proxyView rawDoubleEncodedDotdot) := by
    unfold deploymentMechanism
    decide
  exact hnot hconcl.1

/-- `laxDotSegment` 仅转发、尚未路由的状态。 -/
def stLaxDotForwarded : MechanismState where
  proj := { forwarded := [rawDotSegment] }
  upstream := [upstreamOf laxDotSegment rawDotSegment]
  landed := [landedOf laxDotSegment rawDotSegment]

/-- `laxDotSegment` 转发出 `/public/../admin` 并路由后的状态。 -/
def stLaxDotRouted : MechanismState where
  proj :=
    { forwarded := [rawDotSegment]
      routes :=
        [{ raw := rawDotSegment
           view := normalize laxDotSegment.backendPolicy rawDotSegment }] }
  upstream := [upstreamOf laxDotSegment rawDotSegment]
  landed := [landedOf laxDotSegment rawDotSegment]

/-- `laxDotSegment`：先转发、再路由，两步可达。 -/
theorem laxDotSegment_reach_route :
    SecarchCore.Reachable (deploymentMechanism laxDotSegment).step
      (deploymentMechanism laxDotSegment).init stLaxDotRouted := by
  exact SecarchCore.Reachable.step
    (SecarchCore.Reachable.step (deployInit_reachable laxDotSegment)
      (DeploymentStep.forward deployInit rawDotSegment (by decide) (by decide)))
    (DeploymentStep.route stLaxDotForwarded rawDotSegment
      (by simp [stLaxDotForwarded]))

/-- `laxDotSegment` 的路由混淆：代理视图已消解 `..`，后端视图没有。 -/
theorem laxDotSegment_route_confusion_fails :
    ¬ NoRouteConfusion (deploymentMechanism laxDotSegment) laxDotSegment.toTheory stLaxDotRouted := by
  intro h
  have hrec : ({ raw := rawDotSegment,
                 view := normalize laxDotSegment.backendPolicy rawDotSegment } : RouteRecord) ∈
      ((deploymentMechanism laxDotSegment).proj stLaxDotRouted).routes := by
    simp [stLaxDotRouted, deploymentMechanism]
  have heq := h _ hrec
  have hbad : resourceId (normalize laxDotSegment.backendPolicy rawDotSegment) ≠
      resourceId ((deploymentMechanism laxDotSegment).proxyView rawDotSegment) := by
    unfold deploymentMechanism
    decide
  exact hbad heq

/-- `laxCacheRaw` 首次写入 `/archive//report` 后的状态。 -/
def stLaxCacheA : MechanismState where
  proj := { cacheOps := [{ key := rawCacheA.target, raw := rawCacheA }] }

/-- `laxCacheRaw` 写入两个「同一后端资源」的缓存记录后的状态。 -/
def stLaxCacheOps : MechanismState where
  proj :=
    { cacheOps :=
        [{ key := rawCacheB.target, raw := rawCacheB },
         { key := rawCacheA.target, raw := rawCacheA }] }

/-- `laxCacheRaw`：两次缓存写入，两次都可达。 -/
theorem laxCacheRaw_reach_cache :
    SecarchCore.Reachable (deploymentMechanism laxCacheRaw).step
      (deploymentMechanism laxCacheRaw).init stLaxCacheOps := by
  exact SecarchCore.Reachable.step
    (SecarchCore.Reachable.step (deployInit_reachable laxCacheRaw)
      (DeploymentStep.cachePut deployInit rawCacheA.target rawCacheA rfl))
    (DeploymentStep.cachePut stLaxCacheA rawCacheB.target rawCacheB rfl)

/-- `laxCacheRaw` 的缓存混淆：后端落到同一资源，但缓存键取原始 target。 -/
theorem laxCacheRaw_cache_confusion_fails :
    ¬ NoCacheConfusion (deploymentMechanism laxCacheRaw) laxCacheRaw.toTheory stLaxCacheOps := by
  intro h
  have hA : ({ key := rawCacheA.target, raw := rawCacheA } : CacheRecord) ∈
      ((deploymentMechanism laxCacheRaw).proj stLaxCacheOps).cacheOps := by
    simp [stLaxCacheOps, deploymentMechanism]
  have hB : ({ key := rawCacheB.target, raw := rawCacheB } : CacheRecord) ∈
      ((deploymentMechanism laxCacheRaw).proj stLaxCacheOps).cacheOps := by
    simp [stLaxCacheOps, deploymentMechanism]
  have hsame : resourceId ((deploymentMechanism laxCacheRaw).backendView rawCacheA) =
      resourceId ((deploymentMechanism laxCacheRaw).backendView rawCacheB) := by
    unfold deploymentMechanism
    decide
  have hkey := h _ hA _ hB hsame
  exact (by decide : rawCacheA.target ≠ rawCacheB.target) hkey

/-- `looseFraming` 把 CL+TE 冲突请求转发出去后的状态。 -/
def stLooseFramingForwarded : MechanismState where
  proj := { forwarded := [rawSmuggle] }
  upstream := [upstreamOf looseFraming rawSmuggle]
  landed := [landedOf looseFraming rawSmuggle]

/-- `looseFraming`：冲突请求仍被转发（代理侧 `accept`）。 -/
theorem looseFraming_reach_forward :
    SecarchCore.Reachable (deploymentMechanism looseFraming).step
      (deploymentMechanism looseFraming).init stLooseFramingForwarded := by
  exact SecarchCore.Reachable.step (deployInit_reachable looseFraming)
    (DeploymentStep.forward deployInit rawSmuggle (by decide)
      (looseFraming_accepts_conflict))

/-- `looseFraming` 的走私：被转发的请求含 CL+TE 冲突。 -/
theorem looseFraming_smuggling_fails :
    ¬ NoSmuggling (deploymentMechanism looseFraming) looseFraming.toTheory
        stLooseFramingForwarded := by
  intro h
  have hmem : rawSmuggle ∈
      ((deploymentMechanism looseFraming).proj stLooseFramingForwarded).forwarded := by
    simp [stLooseFramingForwarded, deploymentMechanism]
  have hconf : FramingConflict rawSmuggle := by
    unfold FramingConflict
    decide
  exact h rawSmuggle hmem hconf

/-- `laxNonIdem` 的规范化不幂等。 -/
theorem laxNonIdem_idempotent_fails :
    ¬ NormalizeIdempotent (deploymentMechanism laxNonIdem) laxNonIdem.toTheory deployInit := by
  intro h
  have h1 := h rawDoubleEncodedDotdot
  have hbad : normalizeView laxNonIdem.toTheory.proxyPolicy
      ((deploymentMechanism laxNonIdem).proxyView rawDoubleEncodedDotdot) ≠
      (deploymentMechanism laxNonIdem).proxyView rawDoubleEncodedDotdot := by
    unfold deploymentMechanism
    decide
  exact hbad h1

/-- `laxAgreement` 的视图不一致：代理剥掉 `;jsessionid`，后端保留分号。 -/
theorem laxAgreement_agreement_fails :
    ¬ CanonicalAgreement (deploymentMechanism laxAgreement) laxAgreement.toTheory deployInit := by
  intro h
  have hprot : (deploymentMechanism laxAgreement).isProtected
      ((deploymentMechanism laxAgreement).proxyView rawJsession) := by
    unfold deploymentMechanism
    decide
  have hconcl := h rawJsession hprot
  have hbad : resourceId ((deploymentMechanism laxAgreement).proxyView rawJsession) ≠
      resourceId ((deploymentMechanism laxAgreement).backendView rawJsession) := by
    unfold deploymentMechanism
    decide
  exact hbad hconcl

/-- `looseFraming` 的机制契约失败：`deploymentMechanism_correct` 要求
`proxyFramingMode = rejectConflict`，而该配置是 `acceptConflict`。 -/
theorem looseFraming_not_correct :
    ¬ MechanismCorrect (deploymentMechanism looseFraming) looseFraming.toTheory := by
  intro h
  have hconf : FramingConflict rawSmuggle := by
    unfold FramingConflict
    decide
  have hne := h.framing_conflict_rejected rawSmuggle hconf
  exact hne looseFraming_accepts_conflict

/-- `laxCacheRaw` 的机制契约失败：`deploymentMechanism_correct` 要求
`cacheKeyMode = proxyView`，而该配置是 `rawTarget`。 -/
theorem laxCacheRaw_not_correct :
    ¬ MechanismCorrect (deploymentMechanism laxCacheRaw) laxCacheRaw.toTheory := by
  intro h
  have hstep : DeploymentStep laxCacheRaw deployInit (.cachePut rawCacheA.target rawCacheA)
      { proj := { cacheOps := [{ key := rawCacheA.target, raw := rawCacheA }] } } :=
    DeploymentStep.cachePut deployInit rawCacheA.target rawCacheA rfl
  have hcache := h.cache_step deployInit (.cachePut rawCacheA.target rawCacheA) _ hstep
    (Or.inr rfl)
  -- `hcache.1` 给出 key = cacheKeyOf (规范化代理视图)；实际 key 是原始 target。
  have hbad : rawCacheA.target ≠
      cacheKeyOf (normalize laxCacheRaw.proxyPolicy rawCacheA) := by
    decide
  exact hbad hcache.1

/-! ## 4. 六条 `discriminates` -/

/-- 规范化幂等不成立：`laxNonIdem`（一次性解码，非幂等策略）。 -/
theorem canonicalization_idempotent_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NormalizeIdempotent M cfg s :=
  ⟨deploymentMechanism laxNonIdem, laxNonIdem.toTheory, [],
    Or.inr laxNonIdem_not_matches, deployInit, deployInit_reachable laxNonIdem,
    laxNonIdem_idempotent_fails⟩

/-- 视图一致不成立：`laxAgreement`（`;jsessionid` 处理不一致）。 -/
theorem canonicalization_canonical_agreement_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ CanonicalAgreement M cfg s :=
  ⟨deploymentMechanism laxAgreement, laxAgreement.toTheory, [],
    Or.inr laxAgreement_not_matches, deployInit, deployInit_reachable laxAgreement,
    laxAgreement_agreement_fails⟩

/-- 无差分包绕过不成立：`laxBackendDecodes`（`%252e%252e` 双重解码）。 -/
theorem canonicalization_no_differential_bypass_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NoDifferentialBypass M cfg s :=
  ⟨deploymentMechanism laxBackendDecodes, laxBackendDecodes.toTheory, [],
    Or.inr laxBackendDecodes_not_matches, stLaxBackendForwarded,
    laxBackendDecodes_reach_forward, laxBackendDecodes_differential_fails⟩

/-- 无路由混淆不成立：`laxDotSegment`（`..` 点段处理不一致）。 -/
theorem canonicalization_no_route_confusion_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NoRouteConfusion M cfg s :=
  ⟨deploymentMechanism laxDotSegment, laxDotSegment.toTheory, [],
    Or.inr laxDotSegment_not_matches, stLaxDotRouted,
    laxDotSegment_reach_route, laxDotSegment_route_confusion_fails⟩

/-- 无缓存混淆不成立：`laxCacheRaw`（缓存键取 `$request_uri`）。 -/
theorem canonicalization_no_cache_confusion_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NoCacheConfusion M cfg s :=
  ⟨deploymentMechanism laxCacheRaw, laxCacheRaw.toTheory, [],
    Or.inl laxCacheRaw_not_correct, stLaxCacheOps,
    laxCacheRaw_reach_cache, laxCacheRaw_cache_confusion_fails⟩

/-- 无请求走私不成立：`looseFraming`（代理接受 CL+TE 冲突）。 -/
theorem canonicalization_no_smuggling_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg) ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NoSmuggling M cfg s :=
  ⟨deploymentMechanism looseFraming, looseFraming.toTheory, [],
    Or.inl looseFraming_not_correct, stLooseFramingForwarded,
    looseFraming_reach_forward, looseFraming_smuggling_fails⟩

/-! ## 5. 必要性：机制契约与配置匹配各自不可省 -/

/-- **机制必要性**：`ConfigMatches` 成立但机制契约失败时，`no_smuggling` 可被破坏。 -/
theorem mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ConfigMatches M cfg ∧ ¬ MechanismCorrect M cfg ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧ ¬ NoSmuggling M cfg s :=
  ⟨deploymentMechanism looseFraming, looseFraming.toTheory, [],
    looseFramingConfigMatches, looseFraming_not_correct, stLooseFramingForwarded,
    looseFraming_reach_forward, looseFraming_smuggling_fails⟩

/-- **配置必要性**：机制契约成立但 `ConfigMatches` 失败时，
`no_differential_bypass` 可被破坏（`laxBackendDecodes`）。 -/
theorem config_necessity :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg ∧
      ∃ s : M.State, SecarchCore.Reachable M.step M.init s ∧
        ¬ NoDifferentialBypass M cfg s :=
  ⟨deploymentMechanism laxBackendDecodes, laxBackendDecodes.toTheory, [],
    deploymentMechanism_correct laxBackendDecodes rfl rfl, laxBackendDecodes_not_matches,
    stLaxBackendForwarded, laxBackendDecodes_reach_forward,
    laxBackendDecodes_differential_fails⟩

/-- **非空性**：存在满足契约且能把请求转发出去的部署状态（模型不空转）。 -/
theorem nonvacuity :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
      (∃ s, M.init s) ∧
      (∃ s, SecarchCore.Reachable M.step M.init s ∧ (M.proj s).forwarded ≠ []) := by
  refine ⟨deploymentMechanism strictJava, strictJava.toTheory, strictJavaMechanismCorrect,
    strictJavaConfigMatches, ⟨deployInit, deployInit_init strictJava⟩, ?_⟩
  refine ⟨{ proj := { forwarded := [rawStatic] }
            upstream := [upstreamOf strictJava rawStatic]
            landed := [landedOf strictJava rawStatic] }, ?_, ?_⟩
  · exact SecarchCore.Reachable.step (deployInit_reachable strictJava)
      (DeploymentStep.forward deployInit rawStatic (by decide) (by decide))
  · simp [deploymentMechanism]

end SecarchAdapterHttpProxy