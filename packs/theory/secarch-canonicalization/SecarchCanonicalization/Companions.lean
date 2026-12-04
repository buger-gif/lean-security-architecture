import SecarchCore.Threats
import SecarchCanonicalization.Interface
import SecarchCanonicalization.Model
import SecarchCanonicalization.Threats
import SecarchCanonicalization.Theorems.Canonicalization

/-!
# SecarchCanonicalization.Companions — 满足性见证与差异反例

本文件为 `Pack.lean` 中每条安全条目提供两类伴随证据：

* `satisfiableBy`：参考机制 + 参考配置 + 空威胁模型，同时满足
  `MechanismCorrect` / `ConfigMatches` / 威胁模型覆盖（非空虚性），
  再由该条目的三前提定理得到不变量成立。
* `discriminates`：构造**不一致配置**或**宽松机制**，沿真实可复现的迁移
  路径到达破坏不变量的状态，从而说明前提（配置一致 / 机制契约）不可省略。

差异反例取材于公开的部署事实（不在定理里断言任何具体实现缺陷）：

* `badDifferentialConfig`：代理侧（nginx 风格）不解码 `%61`、后端侧
  （Tomcat/WSGI 风格）解码百分号编码 —— `/%61dmin` 在代理眼里不是 `/admin`，
  在后端眼里就是 `/admin`。
* `badAgreementConfig`：后端把 `admin` 段重映射为 `admin2`（模拟路径参数
  `;` 重写 / `path.Clean` 差异），受保护面两侧资源 id 不再一致。
* `nonIdemConfig`：段归一化不幂等（模拟“解码后再合并斜杠”的二次规范化），
  规范化视图并非固定点。
* `looseMechanism`：迁移关系无契约约束（模拟“只看原始 target 做鉴权、转发后
  再解析”的宽松网关），CL/TE 冲突的请求仍可被转发，因此可到达走私状态。
-/

namespace SecarchCanonicalization

/-! ## 1. 差异化配置与宽松机制 -/

/-- 后端把 `admin` 段重映射为 `admin2`（幂等，但两侧不一致）。 -/
def adminRemap (s : String) : String :=
  if s = "admin" then "admin2" else s

/-- 带 `admin ↦ admin2` 重映射的后端规范化策略。 -/
def adminRemapPolicy : NormPolicy :=
  { strictPolicy with segmentCanon := adminRemap }

/-- 代理严格、后端重映射的错配配置。 -/
def badAgreementConfig : Config where
  proxyPolicy := strictPolicy
  backendPolicy := adminRemapPolicy
  protectedPrefixes := [["admin"]]

/-- 后端解码 `%61dmin` 为 `admin`（代理严格不解码）的错配配置，
    对应“nginx 不解码 `%XX`、后端框架解码”的真实差异。 -/
def laxSegmentCanon (s : String) : String :=
  if s = "%61dmin" then "admin" else s

/-- 宽松解码策略。 -/
def laxPolicy : NormPolicy :=
  { strictPolicy with segmentCanon := laxSegmentCanon }

/-- 代理严格、后端宽松解码的错配配置。 -/
def badDifferentialConfig : Config where
  proxyPolicy := strictPolicy
  backendPolicy := laxPolicy
  protectedPrefixes := [["admin"]]

/-- 不幂等的段归一化：`admin ↦ x ↦ admin`，二次规范化会翻转结果。 -/
def nonIdemCanon (s : String) : String :=
  if s = "admin" then "x" else if s = "x" then "admin" else s

/-- 不幂等的规范化策略（模拟“解码 + 合并斜杠”分两遍执行时的二次改写）。 -/
def nonIdemPolicy : NormPolicy :=
  { strictPolicy with segmentCanon := nonIdemCanon }

/-- 两侧使用不幂等策略的配置。 -/
def nonIdemConfig : Config where
  proxyPolicy := nonIdemPolicy
  backendPolicy := nonIdemPolicy
  protectedPrefixes := [["admin"]]

/-- 宽松机制：迁移关系无任何约束（机制缺失的最小反例）。

它保留参考配置对应的视图与投影，但 `step` 恒真、帧判定恒接受，
因此不满足 `MechanismCorrect`；`ConfigMatches` 仍可成立，用来隔离
“机制必要性”与“配置必要性”。 -/
def looseMechanism : Mechanism where
  State := Proj
  Event := HttpEvent
  init := fun s => s = {}
  step := fun _ _ _ => True
  describe := describeHttpEvent
  proxyView := fun raw => normalize strictPolicy raw
  backendView := fun raw => normalize strictPolicy raw
  isProtected := fun v => isProtectedB [["admin"]] (resourceId v) = true
  authz := fun _ _ => true
  cacheKey := cacheKeyOf
  framing := fun _ => FramingVerdict.accept
  proj := fun s => s

/-! ## 2. 配置与策略的分离性引理 -/

theorem adminRemap_idempotent (s : String) :
    adminRemap (adminRemap s) = adminRemap s := by
  unfold adminRemap
  by_cases h : s = "admin" <;> simp [h]

theorem laxSegmentCanon_idempotent (s : String) :
    laxSegmentCanon (laxSegmentCanon s) = laxSegmentCanon s := by
  unfold laxSegmentCanon
  by_cases h : s = "%61dmin" <;> simp [h]

theorem strictPolicy_ne_adminRemapPolicy : strictPolicy ≠ adminRemapPolicy := by
  intro h
  have hval : strictPolicy.segmentCanon "admin" = adminRemapPolicy.segmentCanon "admin" :=
    congrFun (congrArg NormPolicy.segmentCanon h) "admin"
  simp only [strictPolicy, adminRemapPolicy, adminRemap, id] at hval
  exact absurd hval (by decide)

theorem strictPolicy_ne_laxPolicy : strictPolicy ≠ laxPolicy := by
  intro h
  have hval : strictPolicy.segmentCanon "%61dmin" = laxPolicy.segmentCanon "%61dmin" :=
    congrFun (congrArg NormPolicy.segmentCanon h) "%61dmin"
  simp only [strictPolicy, laxPolicy, laxSegmentCanon, id] at hval
  exact absurd hval (by decide)

theorem nonIdemCanon_flip : nonIdemCanon (nonIdemCanon "admin") ≠ nonIdemCanon "admin" := by
  decide

theorem nonIdemPolicy_not_idempotent : ¬ IdempotentPolicy nonIdemPolicy :=
  fun h => nonIdemCanon_flip (h.1 "admin")

theorem badAgreementConfig_not_matches :
    ¬ ConfigMatches (referenceMechanism badAgreementConfig) badAgreementConfig :=
  fun h => strictPolicy_ne_adminRemapPolicy h.policy_agreed

theorem badDifferentialConfig_not_matches :
    ¬ ConfigMatches (referenceMechanism badDifferentialConfig) badDifferentialConfig :=
  fun h => strictPolicy_ne_laxPolicy h.policy_agreed

theorem nonIdemConfig_not_matches :
    ¬ ConfigMatches (referenceMechanism nonIdemConfig) nonIdemConfig :=
  fun h => nonIdemPolicy_not_idempotent h.policy_idempotent

theorem looseMechanism_configMatches :
    ConfigMatches looseMechanism referenceConfig := by
  refine
    { policy_agreed := rfl
      protected_prefixes_nonempty := ?_
      protected_prefixes_wf := ?_
      policy_idempotent := strictPolicy_idempotent
      init_proj_empty := ?_ }
  · decide
  · intro pre hpre
    have hpre' : pre = ["admin"] := by simpa [referenceConfig] using hpre
    subst hpre'
    decide
  · intro s hs
    exact hs

theorem looseMechanism_not_correct : ¬ MechanismCorrect looseMechanism referenceConfig := by
  intro h
  have hconf : FramingConflict rawSmuggle := by
    unfold FramingConflict
    decide
  have hne := h.framing_conflict_rejected rawSmuggle hconf
  exact hne rfl

/-! ## 3. 原始请求与可达状态见证 -/

/-- 代理不解码、后端解码的编码 `admin` 请求。 -/
def rawEncodedAdmin : RawRequest :=
  { target := "/%61dmin" }

/-- 明文 `admin` 请求。 -/
def rawPlainAdmin : RawRequest :=
  { target := "/admin" }

/-- 走私测试请求：同时携带 `Content-Length` 与 `Transfer-Encoding`。 -/
theorem rawSmuggle_conflict : FramingConflict rawSmuggle := by
  unfold FramingConflict
  decide

/-- 空威胁模型被任何迁移系统覆盖（非空虚见证使用）。 -/
theorem covers_nil {S E : Type} (step : S → E → S → Prop) :
    SecarchCore.ThreatModelCovers step ([] : List (SecarchCore.ThreatVector S E)) := by
  intro tv htv
  exact absurd htv (by simp)

/-- `badDifferentialConfig` 下被代理放行的转发后状态（`/%61dmin`）。 -/
def stDifferentialForward : Proj where
  forwarded := [rawEncodedAdmin]

/-- `badDifferentialConfig` 下被代理放行并已由后端路由的状态。 -/
def stDifferentialRouted : Proj where
  forwarded := [rawEncodedAdmin]
  routes :=
    [{ raw := rawEncodedAdmin,
       view := normalize badDifferentialConfig.backendPolicy rawEncodedAdmin }]

/-- 缓存差分：先写入编码请求、再写入明文请求的两个缓存状态。 -/
def cacheKeyEncoded : String :=
  cacheKeyOf (normalize strictPolicy rawEncodedAdmin)

/-- 明文请求的代理侧缓存键。 -/
def cacheKeyPlain : String :=
  cacheKeyOf (normalize strictPolicy rawPlainAdmin)

/-- 只含编码请求缓存操作的状态。 -/
def stCacheEncoded : Proj where
  cacheOps := [{ key := cacheKeyEncoded, raw := rawEncodedAdmin }]

/-- 同时含编码与明文请求缓存操作的状态。 -/
def stCacheBoth : Proj where
  cacheOps :=
    [{ key := cacheKeyPlain, raw := rawPlainAdmin },
     { key := cacheKeyEncoded, raw := rawEncodedAdmin }]

/-- 宽松机制可到达的走私状态：已转发 CL/TE 冲突请求。 -/
def stSmuggled : Proj where
  forwarded := [rawSmuggle]

/-- 参考机制下已转发一个普通请求的状态。 -/
def stReferenceForward : Proj where
  forwarded := [rawPctDotDot]

/-- 参考机制下先到达再转发的状态（非空虚见证用）。 -/
def stReferenceArrived : Proj where
  arrived := [rawPctDotDot]

/-- 参考机制下先到达再转发的状态。 -/
def stReferenceArriveForward : Proj where
  arrived := [rawPctDotDot]
  forwarded := [rawPctDotDot]

theorem badDifferential_reach_forward :
    SecarchCore.Reachable (referenceMechanism badDifferentialConfig).step
      (referenceMechanism badDifferentialConfig).init stDifferentialForward :=
  SecarchCore.reachable_step
    (SecarchCore.Reachable.init (by rfl))
    (ReferenceStep.forward ({} : Proj) rawEncodedAdmin (by decide) (by decide))

theorem badDifferential_reach_routed :
    SecarchCore.Reachable (referenceMechanism badDifferentialConfig).step
      (referenceMechanism badDifferentialConfig).init stDifferentialRouted :=
  SecarchCore.reachable_step badDifferential_reach_forward
    (ReferenceStep.route stDifferentialForward rawEncodedAdmin (by simp [stDifferentialForward]))

theorem badDifferential_reach_cache_encoded :
    SecarchCore.Reachable (referenceMechanism badDifferentialConfig).step
      (referenceMechanism badDifferentialConfig).init stCacheEncoded :=
  SecarchCore.reachable_step
    (SecarchCore.Reachable.init (by rfl))
    (ReferenceStep.cachePut ({} : Proj) cacheKeyEncoded rawEncodedAdmin rfl)

theorem badDifferential_reach_cache_both :
    SecarchCore.Reachable (referenceMechanism badDifferentialConfig).step
      (referenceMechanism badDifferentialConfig).init stCacheBoth :=
  SecarchCore.reachable_step badDifferential_reach_cache_encoded
    (ReferenceStep.cachePut stCacheEncoded cacheKeyPlain rawPlainAdmin rfl)

theorem looseMechanism_reach_smuggled :
    SecarchCore.Reachable looseMechanism.step looseMechanism.init stSmuggled :=
  SecarchCore.reachable_step
    (SecarchCore.Reachable.init (by rfl))
    (by trivial : looseMechanism.step ({} : Proj) (.forward rawSmuggle) stSmuggled)

theorem reference_reach_forward :
    SecarchCore.Reachable (referenceMechanism referenceConfig).step
      (referenceMechanism referenceConfig).init stReferenceForward :=
  SecarchCore.reachable_step
    (SecarchCore.Reachable.init (by rfl))
    (ReferenceStep.forward ({} : Proj) rawPctDotDot (by decide) (by decide))

theorem reference_reach_arrive_forward :
    SecarchCore.Reachable (referenceMechanism referenceConfig).step
      (referenceMechanism referenceConfig).init stReferenceArriveForward :=
  SecarchCore.reachable_step
    (SecarchCore.reachable_step
      (SecarchCore.Reachable.init (by rfl))
      (ReferenceStep.arrive ({} : Proj) rawPctDotDot))
    (ReferenceStep.forward stReferenceArrived rawPctDotDot (by decide) (by decide))

theorem nonIdem_reach_init :
    SecarchCore.Reachable (referenceMechanism nonIdemConfig).step
      (referenceMechanism nonIdemConfig).init ({} : Proj) :=
  SecarchCore.Reachable.init (by rfl)

theorem agreement_reach_init :
    SecarchCore.Reachable (referenceMechanism badAgreementConfig).step
      (referenceMechanism badAgreementConfig).init ({} : Proj) :=
  SecarchCore.Reachable.init (by rfl)

/-! ## 4. 不变量失败见证 -/

theorem nonIdem_idempotent_fails :
    ¬ NormalizeIdempotent (referenceMechanism nonIdemConfig) nonIdemConfig ({} : Proj) := by
  intro h
  have hraw := h rawPlainAdmin
  simp only [referenceMechanism] at hraw
  have hbad :
      normalizeView nonIdemConfig.proxyPolicy (normalize nonIdemConfig.proxyPolicy rawPlainAdmin)
        ≠ normalize nonIdemConfig.proxyPolicy rawPlainAdmin := by
    decide
  exact hbad hraw

theorem badAgreement_canonical_agreement_fails :
    ¬ CanonicalAgreement (referenceMechanism badAgreementConfig) badAgreementConfig ({} : Proj) := by
  intro h
  have hprot :
      (referenceMechanism badAgreementConfig).isProtected
        ((referenceMechanism badAgreementConfig).proxyView rawPlainAdmin) := by
    simp only [referenceMechanism]
    decide
  have hres := h rawPlainAdmin hprot
  simp only [referenceMechanism] at hres
  exact absurd hres (by decide)

theorem badDifferential_no_differential_bypass_fails :
    ¬ NoDifferentialBypass (referenceMechanism badDifferentialConfig) badDifferentialConfig
      stDifferentialForward := by
  intro h
  have hmem : rawEncodedAdmin ∈ ((referenceMechanism badDifferentialConfig).proj stDifferentialForward).forwarded := by
    simp only [referenceMechanism, stDifferentialForward, List.mem_singleton]
  have hprot :
      (referenceMechanism badDifferentialConfig).isProtected
        ((referenceMechanism badDifferentialConfig).backendView rawEncodedAdmin) := by
    simp only [referenceMechanism]
    decide
  have hconcl := h rawEncodedAdmin hmem hprot
  have hnot :
      ¬ (referenceMechanism badDifferentialConfig).isProtected
        ((referenceMechanism badDifferentialConfig).proxyView rawEncodedAdmin) := by
    simp only [referenceMechanism]
    decide
  exact hnot hconcl.1

theorem badDifferential_no_route_confusion_fails :
    ¬ NoRouteConfusion (referenceMechanism badDifferentialConfig) badDifferentialConfig
      stDifferentialRouted := by
  intro h
  have hmem :
      ({ raw := rawEncodedAdmin,
         view := normalize badDifferentialConfig.backendPolicy rawEncodedAdmin } : RouteRecord)
        ∈ ((referenceMechanism badDifferentialConfig).proj stDifferentialRouted).routes := by
    simp only [referenceMechanism, stDifferentialRouted]
    decide
  have hres := h _ hmem
  simp only [referenceMechanism] at hres
  have hbad :
      resourceId (normalize badDifferentialConfig.backendPolicy rawEncodedAdmin)
        ≠ resourceId (normalize badDifferentialConfig.proxyPolicy rawEncodedAdmin) := by
    decide
  exact hbad hres

theorem badDifferential_no_cache_confusion_fails :
    ¬ NoCacheConfusion (referenceMechanism badDifferentialConfig) badDifferentialConfig
      stCacheBoth := by
  intro h
  have hmem1 :
      ({ key := cacheKeyEncoded, raw := rawEncodedAdmin } : CacheRecord)
        ∈ ((referenceMechanism badDifferentialConfig).proj stCacheBoth).cacheOps := by
    simp only [referenceMechanism, stCacheBoth]
    decide
  have hmem2 :
      ({ key := cacheKeyPlain, raw := rawPlainAdmin } : CacheRecord)
        ∈ ((referenceMechanism badDifferentialConfig).proj stCacheBoth).cacheOps := by
    simp only [referenceMechanism, stCacheBoth]
    decide
  have hbeq :
      resourceId ((referenceMechanism badDifferentialConfig).backendView rawEncodedAdmin)
        = resourceId ((referenceMechanism badDifferentialConfig).backendView rawPlainAdmin) := by
    simp only [referenceMechanism]
    decide
  have hkeys :=
    h { key := cacheKeyEncoded, raw := rawEncodedAdmin } hmem1
      { key := cacheKeyPlain, raw := rawPlainAdmin } hmem2 hbeq
  exact absurd hkeys (by decide)

theorem looseMechanism_no_smuggling_fails :
    ¬ NoSmuggling looseMechanism referenceConfig stSmuggled := by
  intro h
  have hmem : rawSmuggle ∈ (looseMechanism.proj stSmuggled).forwarded := by
    simp only [looseMechanism, stSmuggled, List.mem_singleton]
  have hnot := h rawSmuggle hmem
  exact hnot (by
    unfold FramingConflict
    decide)

/-! ## 5. `satisfiableBy`：参考机制 + 参考配置 + 空威胁模型 -/

theorem canonicalization_idempotent_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (NormalizeIdempotent M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_idempotent (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

theorem canonicalization_canonical_agreement_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (CanonicalAgreement M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_canonical_agreement (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

theorem canonicalization_no_differential_bypass_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (NoDifferentialBypass M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_no_differential_bypass (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

theorem canonicalization_no_route_confusion_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (NoRouteConfusion M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_no_route_confusion (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

theorem canonicalization_no_cache_confusion_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (NoCacheConfusion M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_no_cache_confusion (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

theorem canonicalization_no_smuggling_satisfiable :
    ∃ (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ SecarchCore.ThreatModelCovers M.step tm
        ∧ SecarchCore.Invariant
            (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
            (NoSmuggling M cfg) :=
  ⟨referenceMechanism referenceConfig, referenceConfig, [],
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    covers_nil (referenceMechanism referenceConfig).step,
    canonicalization_no_smuggling (referenceMechanism referenceConfig) referenceConfig []
      (referenceMechanism_correct referenceConfig) referenceConfig_matches
      (covers_nil (referenceMechanism referenceConfig).step)⟩

/-! ## 6. `discriminates`：不一致配置 / 宽松机制到达坏状态 -/

theorem canonicalization_idempotent_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NormalizeIdempotent M cfg s :=
  ⟨referenceMechanism nonIdemConfig, nonIdemConfig, [],
    Or.inr nonIdemConfig_not_matches, ({} : Proj), nonIdem_reach_init, nonIdem_idempotent_fails⟩

theorem canonicalization_canonical_agreement_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ CanonicalAgreement M cfg s :=
  ⟨referenceMechanism badAgreementConfig, badAgreementConfig, [],
    Or.inr badAgreementConfig_not_matches, ({} : Proj), agreement_reach_init,
    badAgreement_canonical_agreement_fails⟩

theorem canonicalization_no_differential_bypass_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoDifferentialBypass M cfg s :=
  ⟨referenceMechanism badDifferentialConfig, badDifferentialConfig, [],
    Or.inr badDifferentialConfig_not_matches, stDifferentialForward,
    badDifferential_reach_forward, badDifferential_no_differential_bypass_fails⟩

theorem canonicalization_no_route_confusion_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoRouteConfusion M cfg s :=
  ⟨referenceMechanism badDifferentialConfig, badDifferentialConfig, [],
    Or.inr badDifferentialConfig_not_matches, stDifferentialRouted,
    badDifferential_reach_routed, badDifferential_no_route_confusion_fails⟩

theorem canonicalization_no_cache_confusion_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoCacheConfusion M cfg s :=
  ⟨referenceMechanism badDifferentialConfig, badDifferentialConfig, [],
    Or.inr badDifferentialConfig_not_matches, stCacheBoth,
    badDifferential_reach_cache_both, badDifferential_no_cache_confusion_fails⟩

theorem canonicalization_no_smuggling_discriminates :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      (¬ MechanismCorrect M cfg ∨ ¬ ConfigMatches M cfg)
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoSmuggling M cfg s :=
  ⟨looseMechanism, referenceConfig, [], Or.inl looseMechanism_not_correct,
    stSmuggled, looseMechanism_reach_smuggled, looseMechanism_no_smuggling_fails⟩

/-! ## 7. 机制必要性、配置必要性与非空虚性 -/

/-- 机制必要性：`ConfigMatches` 成立但 `MechanismCorrect` 不成立时，
    仍可到达违反 `NoSmuggling` 的状态（宽松网关把 CL/TE 冲突请求转发出去）。 -/
theorem mechanism_necessity :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      ConfigMatches M cfg ∧ ¬ MechanismCorrect M cfg
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoSmuggling M cfg s :=
  ⟨looseMechanism, referenceConfig, [], looseMechanism_configMatches,
    looseMechanism_not_correct, stSmuggled, looseMechanism_reach_smuggled,
    looseMechanism_no_smuggling_fails⟩

/-- 配置必要性：`MechanismCorrect` 成立但 `ConfigMatches` 不成立时，
    仍可到达违反 `NoDifferentialBypass` 的状态（代理不解码、后端解码）。 -/
theorem config_necessity :
    ∃ (M : Mechanism) (cfg : Config) (_tm : List (SecarchCore.ThreatVector M.State M.Event)),
      MechanismCorrect M cfg ∧ ¬ ConfigMatches M cfg
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ ¬ NoDifferentialBypass M cfg s :=
  ⟨referenceMechanism badDifferentialConfig, badDifferentialConfig, [],
    referenceMechanism_correct badDifferentialConfig, badDifferentialConfig_not_matches,
    stDifferentialForward, badDifferential_reach_forward,
    badDifferential_no_differential_bypass_fails⟩

/-- 非空虚性：参考机制 + 参考配置有初始状态，且经真实迁移可达“已转发请求”的状态。 -/
theorem nonvacuity :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ (∃ s : M.State, M.init s)
        ∧ (∃ s : M.State,
            SecarchCore.Reachable M.step M.init s ∧ (M.proj s).forwarded ≠ []) :=
  ⟨referenceMechanism referenceConfig, referenceConfig,
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    ⟨({} : Proj), by rfl⟩,
    ⟨stReferenceForward, reference_reach_forward,
      by simp [referenceMechanism, stReferenceForward]⟩⟩

/-- 真实效应可达：参考机制可经“到达 → 转发”两步产生非空历史。 -/
theorem reference_effect_reachable :
    ∃ (M : Mechanism) (cfg : Config),
      MechanismCorrect M cfg ∧ ConfigMatches M cfg
        ∧ ∃ s : M.State,
            SecarchCore.Reachable M.step M.init s
              ∧ (M.proj s).arrived ≠ [] ∧ (M.proj s).forwarded ≠ [] :=
  ⟨referenceMechanism referenceConfig, referenceConfig,
    referenceMechanism_correct referenceConfig, referenceConfig_matches,
    stReferenceArriveForward, reference_reach_arrive_forward,
    by simp [referenceMechanism, stReferenceArriveForward],
    by simp [referenceMechanism, stReferenceArriveForward]⟩

end SecarchCanonicalization
