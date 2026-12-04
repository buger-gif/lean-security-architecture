/-
  ConfigMatches：部署配置与理论包 `ConfigMatches` 的对应关系。

本文件给出：

1. 通用引理：两侧策略一致、策略幂等、保护前缀良构时，`ConfigMatches` 成立；
2. 三份严格对齐快照（Java / Python / Go）的 `ConfigMatches` 证明；
3. 两份「`ConfigMatches` 成立但机制契约失败」的单侧失败配置；
4. 差分配置的 `ConfigMatches` 反例（策略不一致或策略非幂等），
   它们同时是 `Companions.lean` 中 `discriminates` 的证据来源。

所有 `ConfigMatches` 证明都使用 `deploymentMechanism` 的投影定义
（`deploymentMechanism.proxyView` 等），不引入额外公理。
-/
import SecarchAdapterHttpProxy.Model
import SecarchAdapterHttpProxy.Snapshot

namespace SecarchAdapterHttpProxy

open SecarchCanonicalization

/-! ## 1. 通用引理 -/

/-- **通用 `ConfigMatches` 引理**：若代理与后端使用同一策略、该策略幂等、
保护前缀非空且每个前缀非空，则部署机制满足理论包 `ConfigMatches`。 -/
theorem configMatches_of_aligned (d : Deployment)
    (hagree : d.proxyPolicy = d.backendPolicy)
    (hidem : IdempotentPolicy d.proxyPolicy)
    (hne : d.protectedPrefixes ≠ [])
    (hwf : ∀ pre ∈ d.protectedPrefixes, pre ≠ []) :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism d) d.toTheory := by
  refine ⟨hagree, hne, hwf, hidem, ?_⟩
  intro s hs
  exact hs.1

/-- 对齐配置的初始化投影为空：`deploymentMechanism` 的初始状态投影为 `{}`。 -/
theorem aligned_init_proj_empty (d : Deployment) (s : MechanismState)
    (hs : (deploymentMechanism d).init s) : (deploymentMechanism d).proj s = {} :=
  hs.1

/-! ## 2. 三份严格对齐快照的 `ConfigMatches` -/

/-- **strictJava**：nginx 规范化视图 + Tomcat/Servlet 同策略。 -/
theorem strictJavaConfigMatches :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory := by
  refine configMatches_of_aligned strictJava rfl servletPolicy_idempotent ?_ ?_
  · decide
  · intro pre hpre
    simp only [strictJava, List.mem_singleton] at hpre
    subst hpre
    decide

/-- **strictPython**：nginx 规范化视图 + WSGI/Werkzeug 同策略。 -/
theorem strictPythonConfigMatches :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism strictPython) strictPython.toTheory := by
  refine configMatches_of_aligned strictPython rfl wsgiPolicy_idempotent ?_ ?_
  · decide
  · intro pre hpre
    simp only [strictPython, List.mem_singleton] at hpre
    subst hpre
    decide

/-- **strictGo**：nginx 规范化视图 + Go 1.22 `net/http` 同策略。 -/
theorem strictGoConfigMatches :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism strictGo) strictGo.toTheory := by
  refine configMatches_of_aligned strictGo rfl goPolicy_idempotent ?_ ?_
  · decide
  · intro pre hpre
    simp only [strictGo, List.mem_singleton] at hpre
    subst hpre
    decide

/-! ## 3. 契约单侧失败：`ConfigMatches` 仍成立 -/

/-- **laxCacheRaw**：两端策略一致且幂等，`ConfigMatches` 成立；
失败的是机制契约的 `cache_step`（缓存键取原始 target）。 -/
theorem laxCacheRawConfigMatches :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism laxCacheRaw) laxCacheRaw.toTheory := by
  refine configMatches_of_aligned laxCacheRaw rfl wsgiPolicy_idempotent ?_ ?_
  · decide
  · intro pre hpre
    simp only [laxCacheRaw, List.mem_singleton] at hpre
    subst hpre
    decide

/-- **looseFraming**：两端策略一致且幂等，`ConfigMatches` 成立；
失败的是机制契约的 `framing_conflict_rejected`（代理接受 CL+TE 冲突）。 -/
theorem looseFramingConfigMatches :
    SecarchCanonicalization.ConfigMatches (deploymentMechanism looseFraming) looseFraming.toTheory := by
  refine configMatches_of_aligned looseFraming rfl wsgiPolicy_idempotent ?_ ?_
  · decide
  · intro pre hpre
    simp only [looseFraming, List.mem_singleton] at hpre
    subst hpre
    decide

/-! ## 4. 策略分离引理 -/

/-- 通用分离引理：两个策略在某一段上取值不同，则两个策略不同。 -/
theorem policy_ne_of_segmentCanon (p q : NormPolicy) (s : String)
    (h : p.segmentCanon s ≠ q.segmentCanon s) : p ≠ q := by
  intro hpq
  exact h (congrFun (congrArg NormPolicy.segmentCanon hpq) s)

/-- `onePassPolicy`（只做一次 `%XX` 解码）不同于 `depthTwoPolicy`
（把 `%252e%252e` 解成 `..`）：在 `%252e%252e` 上分别得到 `%2e%2e` 与 `..`。 -/
theorem onePassPolicy_ne_depthTwoPolicy : onePassPolicy ≠ depthTwoPolicy := by
  have hval : onePassPolicy.segmentCanon "%252e%252e" ≠ depthTwoPolicy.segmentCanon "%252e%252e" := by
    decide
  exact policy_ne_of_segmentCanon onePassPolicy depthTwoPolicy "%252e%252e" hval

/-- `servletPolicy`（Servlet §3.5.2 剥 `;jsessionid`）不同于 `wsgiPolicy`
（PEP 3333 的 `PATH_INFO` 保留分号）。 -/
theorem servletPolicy_ne_wsgiPolicy : servletPolicy ≠ wsgiPolicy := by
  have hval : servletPolicy.segmentCanon "admin;jsessionid" ≠
      wsgiPolicy.segmentCanon "admin;jsessionid" := by
    decide
  exact policy_ne_of_segmentCanon servletPolicy wsgiPolicy "admin;jsessionid" hval

/-- `wsgiPolicy`（解析点段）不同于 `noDotPolicy`（不解析点段）。 -/
theorem wsgiPolicy_ne_noDotPolicy : wsgiPolicy ≠ noDotPolicy := by
  intro h
  have hdrop := congrArg NormPolicy.dropDotSegments h
  exact Bool.noConfusion hdrop

/-! ## 5. 差分配置的 `ConfigMatches` 反例 -/

/-- **laxBackendDecodes**：`ConfigMatches` 失败（两侧策略不一致）。 -/
theorem laxBackendDecodes_not_matches :
    ¬ SecarchCanonicalization.ConfigMatches (deploymentMechanism laxBackendDecodes)
        laxBackendDecodes.toTheory := by
  intro h
  exact onePassPolicy_ne_depthTwoPolicy h.policy_agreed

/-- **laxAgreement**：`ConfigMatches` 失败（分号处理不一致）。 -/
theorem laxAgreement_not_matches :
    ¬ SecarchCanonicalization.ConfigMatches (deploymentMechanism laxAgreement)
        laxAgreement.toTheory := by
  intro h
  exact servletPolicy_ne_wsgiPolicy h.policy_agreed

/-- **laxDotSegment**：`ConfigMatches` 失败（点段处理不一致）。 -/
theorem laxDotSegment_not_matches :
    ¬ SecarchCanonicalization.ConfigMatches (deploymentMechanism laxDotSegment)
        laxDotSegment.toTheory := by
  intro h
  exact wsgiPolicy_ne_noDotPolicy h.policy_agreed

/-- **laxNonIdem**：`ConfigMatches` 失败（策略非幂等）。 -/
theorem laxNonIdem_not_matches :
    ¬ SecarchCanonicalization.ConfigMatches (deploymentMechanism laxNonIdem)
        laxNonIdem.toTheory := by
  intro h
  exact nonIdemDecodePolicy_not_idempotent h.policy_idempotent

end SecarchAdapterHttpProxy