/-
# 规范化差异的理论定理：六条安全条目

本文件把 `Interface.lean` 的迁移语义契约（`MechanismCorrect`）与配置契约
（`ConfigMatches`）提升为对攻击闭包成立的安全不变量：

1. `canonicalization_idempotent`：规范化幂等；
2. `canonicalization_canonical_agreement`：受保护面上两侧视图资源 id 一致；
3. `canonicalization_no_differential_bypass`：不存在“代理放行、后端越权落点”；
4. `canonicalization_no_route_confusion`：后端实际路由与代理判定资源一致；
5. `canonicalization_no_cache_confusion`：缓存键只由规范资源 id 决定；
6. `canonicalization_no_smuggling`：被转发的请求不存在 CL/TE 帧冲突。

所有条目都写成三前提形状 `hMech`/`hCfg`/`hCover`。`hMech` 与 `hCfg` 是迁移前
必须核对的机制契约与配置契约（`hMech` 本身未证，登记为 A-MECH 前提）；`hCover`
声明威胁模型覆盖，用于把攻击闭包语义接进归纳。证明统一通过
`invariant_of_strong`：先对迁移保持的强不变量做归纳，再弱化到目标不变量。
-/

import SecarchCore.Threats
import SecarchCanonicalization.Interface
import SecarchCanonicalization.Model
import SecarchCanonicalization.Threats

namespace SecarchCanonicalization

/-! ## 1 攻击闭包不变量提升框架 -/

/-- 从“迁移保持的强不变量”提升到“攻击闭包下的目标不变量”。

`Strong` 是我们真正做归纳的不变量（通常含 `CanonicalAgreement` 之类的加强条件），
`I` 是条目要陈述的不变量；`hCover` 把威胁模型中的攻击迁移限制为机制真实迁移，
从而攻击闭包上的可达状态都落在 `Strong`。 -/
theorem invariant_of_strong {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    {tm : List (SecarchCore.ThreatVector S E)} {Strong : S → Prop} {I : S → Prop}
    (hSub : ∀ s, Strong s → I s)
    (hInit : ∀ s, init s → Strong s)
    (hStep : ∀ s e s', Strong s → step s e s' → Strong s')
    (hCover : SecarchCore.ThreatModelCovers step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init I := by
  have hStrong : SecarchCore.Invariant step init Strong :=
    SecarchCore.invariant_of_init_and_step hInit hStep
  have hAtt : SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init Strong :=
    SecarchCore.attacks_preserve_invariant hStrong hStep hCover
  exact fun s hs => hSub s (hAtt s hs)

/-! ## 2 视图一致性与受保护面 -/

/-- 两侧视图一致：一致性配置下，同一原始请求在代理与后端得到同一规范化视图。 -/
theorem view_agreement (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) (raw : RawRequest) :
    M.proxyView raw = M.backendView raw := by
  rw [hMech.proxyView_canonical raw, hMech.backendView_canonical raw, hCfg.policy_agreed]

/-- 两侧资源 id 一致。 -/
theorem resource_agreement (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) (raw : RawRequest) :
    resourceId (M.proxyView raw) = resourceId (M.backendView raw) :=
  congrArg resourceId (view_agreement M cfg hMech hCfg raw)

/-- 受保护判定的两侧等价：受保护面只看规范化资源 id。 -/
theorem protected_iff (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) (raw : RawRequest) :
    M.isProtected (M.proxyView raw) ↔ M.isProtected (M.backendView raw) := by
  rw [hMech.protected_canonical (M.proxyView raw),
    hMech.protected_canonical (M.backendView raw),
    resource_agreement M cfg hMech hCfg raw]

/-- 异构解析造成的“代理放行、后端越权落点”不可能成立的核心引理：
    后端认为受保护，则代理也认为受保护，且两侧资源 id 相同。 -/
theorem no_differential_bypass_conclusion (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) (raw : RawRequest)
    (hprot : M.isProtected (M.backendView raw)) :
    M.isProtected (M.proxyView raw)
      ∧ resourceId (M.proxyView raw) = resourceId (M.backendView raw) :=
  ⟨(protected_iff M cfg hMech hCfg raw).mpr hprot,
    resource_agreement M cfg hMech hCfg raw⟩

/-- 幂等条目用的状态无关引理：代理视图已是规范形式。 -/
theorem normalize_view_fixed (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) (raw : RawRequest) :
    normalizeView cfg.proxyPolicy (M.proxyView raw) = M.proxyView raw := by
  rw [hMech.proxyView_canonical raw]
  exact normalize_idempotent cfg.proxyPolicy hCfg.policy_idempotent raw

/-! ## 3 非相关事件不改变对应投影（迁移投影辅助引理） -/

/-- 非转发事件不改变 `forwarded` 投影。 -/
theorem proj_forwarded_step_other (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) {s : M.State} {e : M.Event} {s' : M.State}
    (hstep : M.step s e s') (hkind : (M.describe e).kind ≠ .forward) :
    (M.proj s').forwarded = (M.proj s).forwarded := by
  cases hk : (M.describe e).kind with
  | forward => exact absurd hk hkind
  | arrive => rw [hMech.arrive_step s e s' hstep hk]
  | check => rw [hMech.check_step s e s' hstep hk]
  | route => rw [(hMech.route_step s e s' hstep hk).2]
  | cacheGet => rw [(hMech.cache_step s e s' hstep (Or.inl hk)).2]
  | cachePut => rw [(hMech.cache_step s e s' hstep (Or.inr hk)).2]
  | frame => rw [hMech.frame_step s e s' hstep hk]
  | login => rw [hMech.login_step s e s' hstep hk]

/-- 非路由事件不改变 `routes` 投影。 -/
theorem proj_routes_step_other (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) {s : M.State} {e : M.Event} {s' : M.State}
    (hstep : M.step s e s') (hkind : (M.describe e).kind ≠ .route) :
    (M.proj s').routes = (M.proj s).routes := by
  cases hk : (M.describe e).kind with
  | forward => rw [(hMech.forward_step s e s' hstep hk).2.2]
  | arrive => rw [hMech.arrive_step s e s' hstep hk]
  | check => rw [hMech.check_step s e s' hstep hk]
  | route => exact absurd hk hkind
  | cacheGet => rw [(hMech.cache_step s e s' hstep (Or.inl hk)).2]
  | cachePut => rw [(hMech.cache_step s e s' hstep (Or.inr hk)).2]
  | frame => rw [hMech.frame_step s e s' hstep hk]
  | login => rw [hMech.login_step s e s' hstep hk]

/-- 非缓存事件不改变 `cacheOps` 投影。 -/
theorem proj_cacheOps_step_other (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) {s : M.State} {e : M.Event} {s' : M.State}
    (hstep : M.step s e s') (hg : (M.describe e).kind ≠ .cacheGet)
    (hp : (M.describe e).kind ≠ .cachePut) :
    (M.proj s').cacheOps = (M.proj s).cacheOps := by
  cases hk : (M.describe e).kind with
  | forward => rw [(hMech.forward_step s e s' hstep hk).2.2]
  | arrive => rw [hMech.arrive_step s e s' hstep hk]
  | check => rw [hMech.check_step s e s' hstep hk]
  | route => rw [(hMech.route_step s e s' hstep hk).2]
  | cacheGet => exact absurd hk hg
  | cachePut => exact absurd hk hp
  | frame => rw [hMech.frame_step s e s' hstep hk]
  | login => rw [hMech.login_step s e s' hstep hk]

/-! ## 4 六条安全条目 -/

/-- 条目 `canonicalization.idempotent`：代理视图的规范化映射幂等。 -/
theorem canonicalization_idempotent (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NormalizeIdempotent M cfg) :=
  invariant_of_strong (Strong := fun _ : M.State => True) (I := NormalizeIdempotent M cfg)
    (fun _ _ => normalize_view_fixed M cfg hMech hCfg)
    (fun _ _ => trivial) (fun _ _ _ _ _ => trivial) hCover

/-- 条目 `canonicalization.canonical-agreement`：受保护面上两侧视图归一到同一资源 id。 -/
theorem canonicalization_canonical_agreement (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (CanonicalAgreement M cfg) :=
  invariant_of_strong (Strong := fun _ : M.State => True) (I := CanonicalAgreement M cfg)
    (fun _ _ raw _ => congrArg resourceId (view_agreement M cfg hMech hCfg raw))
    (fun _ _ => trivial) (fun _ _ _ _ _ => trivial) hCover

/-- 条目 `canonicalization.no-differential-bypass`：代理放行、后端越权落点的差分绕过不存在。 -/
theorem canonicalization_no_differential_bypass (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoDifferentialBypass M cfg) :=
  invariant_of_strong (Strong := fun _ : M.State => True) (I := NoDifferentialBypass M cfg)
    (fun _ _ raw _ hprot => no_differential_bypass_conclusion M cfg hMech hCfg raw hprot)
    (fun _ _ => trivial) (fun _ _ _ _ _ => trivial) hCover

/-- 条目 `canonicalization.no-route-confusion`：后端实际落点与代理判定资源一致。 -/
theorem canonicalization_no_route_confusion (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoRouteConfusion M cfg) := by
  refine invariant_of_strong (Strong := NoRouteConfusion M cfg) (I := NoRouteConfusion M cfg)
    ?_ ?_ ?_ hCover
  · intro s hs
    exact hs
  · intro s hs rec hmem
    have hempty : (M.proj s).routes = [] := by rw [hCfg.init_proj_empty s hs]
    rw [hempty] at hmem
    simp at hmem
  · intro s e s' hs hstep rec hmem
    by_cases hkind : (M.describe e).kind = .route
    · have hproj := (hMech.route_step s e s' hstep hkind).2
      have hroutes : (M.proj s').routes =
          { raw := (M.describe e).raw, view := M.backendView (M.describe e).raw }
            :: (M.proj s).routes := by
        rw [hproj]
      rw [hroutes] at hmem
      simp only [List.mem_cons] at hmem
      rcases hmem with rfl | hmem
      · exact (congrArg resourceId
          (view_agreement M cfg hMech hCfg (M.describe e).raw)).symm
      · exact hs rec hmem
    · have hroutes := proj_routes_step_other M cfg hMech hstep hkind
      rw [hroutes] at hmem
      exact hs rec hmem

/-- 条目 `canonicalization.no-cache-confusion`：编码变体不产生不同缓存键。

归纳加强为 `NoCacheConfusion ∧ CacheKeyCanonical`：后者记录“缓存历史中每条键都等于
其代理视图的缓存键”，用于把新旧缓存记录比较时接到 `MechanismCorrect.cacheKey_canonical`。 -/
theorem canonicalization_no_cache_confusion (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoCacheConfusion M cfg) := by
  refine invariant_of_strong
    (Strong := fun s => NoCacheConfusion M cfg s ∧ CacheKeyCanonical M s)
    (I := NoCacheConfusion M cfg) ?_ ?_ ?_ hCover
  · intro s hs
    exact hs.1
  · intro s hs
    have hempty : (M.proj s).cacheOps = [] := by rw [hCfg.init_proj_empty s hs]
    constructor
    · intro e1 h1 e2 h2 hres
      rw [hempty] at h1
      simp at h1
    · intro rec hmem
      rw [hempty] at hmem
      simp at hmem
  · intro s e s' hs hstep
    obtain ⟨hnc, hck⟩ := hs
    by_cases hkind : (M.describe e).kind = .cacheGet ∨ (M.describe e).kind = .cachePut
    · obtain ⟨hkey, hproj⟩ := hMech.cache_step s e s' hstep hkind
      have hcacheOps : (M.proj s').cacheOps =
          { key := (M.describe e).key, raw := (M.describe e).raw } :: (M.proj s).cacheOps := by
        rw [hproj]
      constructor
      · intro e1 h1 e2 h2 hres
        rw [hcacheOps] at h1 h2
        simp only [List.mem_cons] at h1 h2
        rcases h1 with rfl | h1 <;> rcases h2 with rfl | h2
        · rfl
        · rw [hkey, hck e2 h2]
          have hE : resourceId (M.proxyView (M.describe e).raw) =
              resourceId (M.proxyView e2.raw) := by
            rw [resource_agreement M cfg hMech hCfg (M.describe e).raw,
              resource_agreement M cfg hMech hCfg e2.raw]
            exact hres
          exact hMech.cacheKey_canonical _ _ hE
        · rw [hck e1 h1, hkey]
          have hE : resourceId (M.proxyView e1.raw) =
              resourceId (M.proxyView (M.describe e).raw) := by
            rw [resource_agreement M cfg hMech hCfg e1.raw,
              resource_agreement M cfg hMech hCfg (M.describe e).raw]
            exact hres
          exact hMech.cacheKey_canonical _ _ hE
        · exact hnc e1 h1 e2 h2 hres
      · intro rec hmem
        rw [hcacheOps] at hmem
        simp only [List.mem_cons] at hmem
        rcases hmem with rfl | hmem
        · exact hkey
        · exact hck rec hmem
    · have hco := proj_cacheOps_step_other M cfg hMech hstep
        (fun h => hkind (Or.inl h)) (fun h => hkind (Or.inr h))
      constructor
      · intro e1 h1 e2 h2 hres
        rw [hco] at h1 h2
        exact hnc e1 h1 e2 h2 hres
      · intro rec hmem
        rw [hco] at hmem
        exact hck rec hmem

/-- 条目 `canonicalization.no-smuggling`：CL/TE 帧冲突的请求不会进入转发历史。 -/
theorem canonicalization_no_smuggling (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (NoSmuggling M cfg) := by
  refine invariant_of_strong (Strong := NoSmuggling M cfg) (I := NoSmuggling M cfg)
    ?_ ?_ ?_ hCover
  · intro s hs
    exact hs
  · intro s hs raw hmem
    have hempty : (M.proj s).forwarded = [] := by rw [hCfg.init_proj_empty s hs]
    rw [hempty] at hmem
    simp at hmem
  · intro s e s' hs hstep raw hmem
    by_cases hkind : (M.describe e).kind = .forward
    · obtain ⟨_ha, hf, hproj⟩ := hMech.forward_step s e s' hstep hkind
      have hfw : (M.proj s').forwarded =
          (M.describe e).raw :: (M.proj s).forwarded := by
        rw [hproj]
      rw [hfw] at hmem
      simp only [List.mem_cons] at hmem
      rcases hmem with rfl | hmem
      · intro hconf
        exact hMech.framing_conflict_rejected (M.describe e).raw hconf hf
      · exact hs raw hmem
    · have hfw := proj_forwarded_step_other M cfg hMech hstep hkind
      rw [hfw] at hmem
      exact hs raw hmem

end SecarchCanonicalization