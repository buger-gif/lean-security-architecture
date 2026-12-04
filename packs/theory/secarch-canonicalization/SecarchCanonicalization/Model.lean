import SecarchCanonicalization.Interface

/-!
# SecarchCanonicalization.Model — 具体的小状态机参考实现

本文件给出一个**具体的、可执行的**迁移系统，用作三前提定理的满足性见证
（`Companions.satisfiableBy`）：它把接口中的 `Mechanism` / `MechanismCorrect` /
`ConfigMatches` 全部实例化，并证明该实例满足全部契约。

建模要点：

* 状态 `Proj` 是语义投影的可观察历史（到达的原始请求、鉴权检查记录、
  已转发请求、后端路由记录、缓存操作记录、帧判定记录、登录标记）。
  参考实现把机制状态直接取为“投影后历史”，`proj := id`，
  因此凡是迁移产生的历史效应都能被同一条迁移观测到。
* 事件 `HttpEvent` 对应真实数据面的可观察事件：请求到达、代理鉴权检查、
  代理转发、后端路由、缓存读/写、帧边界判定、会话登录。
* 参考机制不偏袒任何一方：代理视图与后端视图都从**同一原始请求**
  `RawRequest` 出发，各自按配置内声明的 `NormPolicy` 归一到 `RequestView`。
* `MechanismCorrect` 把“真实迁移”与“契约条款”绑定：鉴权只读代理视图、
  路由只读后端视图、缓存键只由规范视图决定、CL/TE 冲突不得被接受、
  鉴权通过的请求才转发等。
-/

namespace SecarchCanonicalization

/-! ## 1. 参考配置与视图投影 -/

/-- 参考受保护前缀：`/admin` 及其子路径。 -/
def referenceConfig : Config where
  proxyPolicy := strictPolicy
  backendPolicy := strictPolicy
  protectedPrefixes := [["admin"]]

/-- 参考缓存键：只由规范视图的资源 id（路径段列表）拼接而成。

注意：这里刻意让它**只依赖** `RequestView.path`（经 `resourceId`），
而不依赖原始 `target` 字节串；`MechanismCorrect.cacheKey_canonical` 把这一点
写成契约条款。 -/
def cacheKeyOf (v : RequestView) : String :=
  String.intercalate "/" v.path

/-- 帧边界判定（参考实现）：CL 与 TE 同时出现即拒绝，否则接受。

这是模型层的“冲突即拒绝”策略；`MechanismCorrect.framing_conflict_rejected`
要求所有机制都遵守它，`canonicalization.no-smuggling` 由此得到保护。 -/
def framingOf (raw : RawRequest) : FramingVerdict :=
  match raw.contentLength, raw.transferEncodings with
  | some _, _ :: _ => FramingVerdict.reject
  | _, _ => FramingVerdict.accept

/-! ## 2. 事件与事件描述 -/

/-- 数据面可观察事件。`cacheGet` / `cachePut` 携带缓存键与原始请求；
其余事件只携带原始请求（`login` 不带请求）。 -/
inductive HttpEvent where
  | arrive (raw : RawRequest)
  | check (raw : RawRequest)
  | forward (raw : RawRequest)
  | route (raw : RawRequest)
  | cacheGet (key : String) (raw : RawRequest)
  | cachePut (key : String) (raw : RawRequest)
  | frame (raw : RawRequest)
  | login
deriving DecidableEq, Repr

/-- 事件 → 接口要求的 `EventDesc` 投影。 -/
def describeHttpEvent : HttpEvent → EventDesc
  | .arrive raw => { kind := .arrive, raw := raw }
  | .check raw => { kind := .check, raw := raw }
  | .forward raw => { kind := .forward, raw := raw }
  | .route raw => { kind := .route, raw := raw }
  | .cacheGet key raw => { kind := .cacheGet, raw := raw, key := key }
  | .cachePut key raw => { kind := .cachePut, raw := raw, key := key }
  | .frame raw => { kind := .frame, raw := raw }
  | .login => { kind := .login }

/-! ## 3. 参考鉴权策略 -/

/-- 参考鉴权：受保护资源要求已登录（`authed`），非保护资源放行。

真实系统里 GET 通常对任何人开放，写操作要求会话；这里把“是否已登录”
作为最小可观察状态。关键是：判定只读**代理视图的规范资源 id**，
绝不读原始 `target`。 -/
def referenceAuthz (cfg : Config) (s : Proj) (v : RequestView) : Bool :=
  if isProtectedB cfg.protectedPrefixes (resourceId v) then s.authed else true

/-! ## 4. 参考迁移系统 -/

/-- 参考迁移关系：每个构造子把“真实事件”映射为“可以观测到的状态历史”。

* `forward` 携带两个前置条件：鉴权允许、帧边界判定不是冲突拒绝 ——
  这正是 `canonicalization.no-smuggling` / `no-differential-bypass` 依赖的
  “迁移语义契约”。
* `route` 要求请求已经转发，且后端视图由**同一原始请求**经后端策略归一得到。
* `cacheGet` / `cachePut` 的键被强制等于规范视图的缓存键。 -/
inductive ReferenceStep (cfg : Config) : Proj → HttpEvent → Proj → Prop where
  | arrive (s : Proj) (raw : RawRequest) :
      ReferenceStep cfg s (.arrive raw)
        { s with arrived := raw :: s.arrived }
  | check (s : Proj) (raw : RawRequest) :
      ReferenceStep cfg s (.check raw)
        { s with
          checks :=
            { raw := raw
              view := normalize cfg.proxyPolicy raw
              allowed := referenceAuthz cfg s (normalize cfg.proxyPolicy raw) } ::
              s.checks }
  | forward (s : Proj) (raw : RawRequest)
      (ha : referenceAuthz cfg s (normalize cfg.proxyPolicy raw) = true)
      (hf : framingOf raw = FramingVerdict.accept) :
      ReferenceStep cfg s (.forward raw)
        { s with forwarded := raw :: s.forwarded }
  | route (s : Proj) (raw : RawRequest) (hm : raw ∈ s.forwarded) :
      ReferenceStep cfg s (.route raw)
        { s with routes := { raw := raw, view := normalize cfg.backendPolicy raw } :: s.routes }
  | cacheGet (s : Proj) (key : String) (raw : RawRequest)
      (hk : key = cacheKeyOf (normalize cfg.proxyPolicy raw)) :
      ReferenceStep cfg s (.cacheGet key raw)
        { s with cacheOps := { key := key, raw := raw } :: s.cacheOps }
  | cachePut (s : Proj) (key : String) (raw : RawRequest)
      (hk : key = cacheKeyOf (normalize cfg.proxyPolicy raw)) :
      ReferenceStep cfg s (.cachePut key raw)
        { s with cacheOps := { key := key, raw := raw } :: s.cacheOps }
  | frame (s : Proj) (raw : RawRequest) :
      ReferenceStep cfg s (.frame raw)
        { s with framings := { raw := raw, verdict := framingOf raw } :: s.framings }
  | login (s : Proj) :
      ReferenceStep cfg s .login { s with authed := true }

/-! ## 5. 参考机制与契约的等价性 -/

/-- 参考机制：状态 = 投影历史；初始状态为空投影；迁移 = `ReferenceStep`。 -/
def referenceMechanism (cfg : Config) : Mechanism where
  State := Proj
  Event := HttpEvent
  init := fun s => s = {}
  step := ReferenceStep cfg
  describe := describeHttpEvent
  proxyView := fun raw => normalize cfg.proxyPolicy raw
  backendView := fun raw => normalize cfg.backendPolicy raw
  isProtected := fun v => isProtectedB cfg.protectedPrefixes (resourceId v) = true
  authz := referenceAuthz cfg
  cacheKey := cacheKeyOf
  framing := framingOf
  proj := fun s => s

/-- 参考机制的初始状态就是空投影。 -/
theorem referenceMechanism_init {cfg : Config} {s : Proj} (h : (referenceMechanism cfg).init s) :
    s = {} := h

/-- 参考机制的每一步迁移都可由 `ReferenceStep` 复现，因此 `proj := id` 与
    `MechanismCorrect` 的迁移条款逐条对应。 -/
theorem referenceMechanism_step_iff {cfg : Config} {s e s'} :
    (referenceMechanism cfg).step s e s' ↔ ReferenceStep cfg s e s' :=
  Iff.rfl

/-! ## 6. 参考机制满足 `MechanismCorrect` -/

/-- 参考机制在所有配置下都满足迁移语义契约。

注意：`MechanismCorrect` 是**迁移层契约**，与配置良构性（`ConfigMatches`）
正交；后者由 `referenceConfig_matches` 单独证明。 -/
theorem referenceMechanism_correct (cfg : Config) :
    MechanismCorrect (referenceMechanism cfg) cfg := by
  refine
    { proxyView_canonical := ?_
      backendView_canonical := ?_
      protected_canonical := ?_
      cacheKey_canonical := ?_
      authz_canonical := ?_
      framing_conflict_rejected := ?_
      arrive_step := ?_
      check_step := ?_
      forward_step := ?_
      route_step := ?_
      cache_step := ?_
      frame_step := ?_
      login_step := ?_ }
  · intro raw
    rfl
  · intro raw
    rfl
  · intro v
    rfl
  · intro v w h
    simp only [referenceMechanism, cacheKeyOf]
    exact congrArg (fun p => String.intercalate "/" p) h
  · intro s v w h
    simp only [referenceMechanism, referenceAuthz]
    rw [h]
  · intro raw hconf
    simp only [referenceMechanism]
    intro heq
    simp only [framingOf] at heq
    cases contentLength : raw.contentLength <;> (cases transferEncodings : raw.transferEncodings <;> simp_all [FramingConflict])
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]
  · intro s e s' hstep hkind
    change ReferenceStep cfg s e s' at hstep
    cases hstep <;> simp_all [describeHttpEvent, referenceMechanism]

/-! ## 7. 参考配置良构 -/

/-- `referenceConfig` 与参考机制满足 `ConfigMatches`：两侧策略相同且幂等、
受保护前缀非空非空段、初态投影为空。 -/
theorem referenceConfig_matches :
    ConfigMatches (referenceMechanism referenceConfig) referenceConfig := by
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

end SecarchCanonicalization