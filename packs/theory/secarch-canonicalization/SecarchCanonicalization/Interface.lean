import SecarchCore.Standard

/-!
# SecarchCanonicalization.Interface — 请求解析与规范化一致性机制接口

本文件定义理论包 `secarch-canonicalization` 的机制接口（`pack/SPEC.md` §5.1）：

| 元件 | 含义 |
|------|------|
| `RawRequest` | 原始 HTTP 请求的抽象：方法、请求目标（target）、头部、帧元数据 |
| `RequestView` | 某一解析器视角下的请求视图：路径段列表、查询串 |
| `NormPolicy` | 规范化策略：段内规范化算法、反斜杠切分算法、合并斜杠开关、消除点段开关 |
| `Config` | 部署配置：代理侧规范化策略、后端侧规范化策略、受保护资源前缀列表 |
| `Mechanism` | 被建模的「代理 + 后端」机制：状态、事件、迁移关系、两类解析视图、受保护判定、鉴权、缓存键、帧判定、语义投影 |
| `MechanismCorrect` | 机制契约（不证，由适配器以 `mechanism` 前提登记）：解析视图 = 配置指定的规范化、受保护面只读规范化资源 id、缓存键/鉴权只依赖规范化资源 id、CL/TE 冲突拒绝、各事件迁移只改对应投影 |
| `ConfigMatches` | 配置契约：两侧规范化策略一致、受保护前缀良构、策略幂等、初始状态投影为空 |

与 `secarch-trust-boundary` / `secarch-mediation` 的差别：本包不建模单点鉴权
决策，而建模**同一原始请求被两个解析器分别解释**时的不一致；安全结论依赖
「两侧归一到同一资源 id」而非「策略判定正确」。

## 设计原则

- 规范化不是硬编码的一条算法，而是可替换的 `NormPolicy`：`segmentCanon`
  承载百分号解码/大小写折叠/Unicode 归一化/参数分号剥离等段内变换，
  `splitBackslash` 承载反斜杠分隔策略；两个开关分别对应 nginx 的
  `merge_slashes` 与点段消除策略。换实现只需换策略，不动定理。
- 机制契约是合取条款：每条条款独立可检查，适配器可逐条登记证据。
- 不变量只引用机制投影，不引用具体语言运行时；因此同一组定理可覆盖
  nginx/Tomcat/Go/Python 等不同实现组合（差异体现在策略与配置上）。

## 可信基础

`MechanismCorrect` 与 `ConfigMatches` 的差别：

- `MechanismCorrect` 描述机制实现内部保证（解析视图确实由配置策略计算、
  迁移关系只按契约改写投影），本包**不证明**它，要求适配器在条目
  `premises` 中以 `binder := "hMech"`、`kind := .mechanism` 登记；
- `ConfigMatches` 描述部署配置保证，在参考模型上可证（见 `Model.lean`）。
-/

namespace SecarchCanonicalization

/-! ## 1 原始请求与解析视图 -/

structure RawRequest where
  method : String := "GET"
  target : String := "/"
  headers : List (String × String) := []
  contentLength : Option Nat := none
  transferEncodings : List String := []
  deriving DecidableEq, Repr

structure RequestView where
  path : List String := []
  query : String := ""
  deriving DecidableEq, Repr

abbrev ResourceId := List String
def resourceId (v : RequestView) : ResourceId := v.path

/-- split a list of chars on a separator char -/
def splitOnCharAux (sep : Char) : List Char → List Char → List String → List String
  | [], cur, acc => (String.ofList cur.reverse) :: acc
  | c :: cs, cur, acc =>
      if c = sep then splitOnCharAux sep cs [] (String.ofList cur.reverse :: acc)
      else splitOnCharAux sep cs (c :: cur) acc

def splitOnChar (sep : Char) (s : String) : List String :=
  (splitOnCharAux sep s.toList [] []).reverse

def segmentsOf (r : RawRequest) : List String := splitOnChar '/' r.target

def queryOf (r : RawRequest) : String :=
  String.ofList ((r.target.toList.dropWhile (fun c => c ≠ '?')).drop 1)

structure NormPolicy where
  segmentCanon : String → String
  splitBackslash : String → List String
  mergeSlashes : Bool := true
  dropDotSegments : Bool := true

def strictPolicy : NormPolicy :=
  { segmentCanon := id
    splitBackslash := fun s => [s]
    mergeSlashes := true
    dropDotSegments := true }

/-- 合并斜杠时保留的段：非空段。 -/
def keepNonEmpty (s : String) : Bool := decide (s ≠ "")

/-- 消除点段时保留的段：既不是 `.` 也不是 `..`。 -/
def keepNonDot (s : String) : Bool := decide (s ≠ ".") && decide (s ≠ "..")

def normSegs (p : NormPolicy) (segs : List String) : List String :=
  let s1 := (segs.flatMap p.splitBackslash).map p.segmentCanon
  let s2 := if p.mergeSlashes then s1.filter keepNonEmpty else s1
  if p.dropDotSegments then s2.filter keepNonDot else s2

def normalize (p : NormPolicy) (r : RawRequest) : RequestView :=
  { path := normSegs p (segmentsOf r), query := queryOf r }

def normalizeView (p : NormPolicy) (v : RequestView) : RequestView :=
  { v with path := normSegs p v.path }

def isPrefixB : List String → List String → Bool
  | [], _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs => (a == b) && isPrefixB as bs

def isProtectedB (prefixes : List (List String)) (id : ResourceId) : Bool :=
  prefixes.any (fun pre => isPrefixB pre id)

/-! ## 2 路径分段与规范化算法 -/

def IdempotentPolicy (p : NormPolicy) : Prop :=
  (∀ s, p.segmentCanon (p.segmentCanon s) = p.segmentCanon s) ∧
  (∀ s, p.segmentCanon s = s → p.splitBackslash s = [s])

def CanonicalList (p : NormPolicy) (l : List String) : Prop :=
  (∀ x, x ∈ l → p.segmentCanon x = x) ∧
  (∀ x, x ∈ l → p.splitBackslash x = [x]) ∧
  (p.mergeSlashes = true → ("" : String) ∉ l) ∧
  (p.dropDotSegments = true → ∀ x, x ∈ l → x ≠ "." ∧ x ≠ "..")

theorem map_fixed_of_fixed {f : String → String} (hf : ∀ s, f (f s) = f s) :
    ∀ (l : List String) (x : String), x ∈ l.map f → f x = x := by
  intro l x hx
  obtain ⟨y, _, hxy⟩ := List.mem_map.mp hx
  rw [← hxy]
  exact hf y

theorem flatMap_split_singleton {g : String → List String} {l : List String}
    (h : ∀ x, x ∈ l → g x = [x]) : l.flatMap g = l := by
  induction l with
  | nil => rfl
  | cons a as ih =>
    rw [List.flatMap_cons, h a List.mem_cons_self]
    have h' : ∀ x, x ∈ as → g x = [x] := fun x hx => h x (List.mem_cons_of_mem a hx)
    rw [ih h']
    rfl

theorem filter_eq_of_all {p : String → Bool} {l : List String}
    (h : ∀ x, x ∈ l → p x = true) : l.filter p = l := List.filter_eq_self.mpr h

theorem mem_filter_left {p : String → Bool} {l : List String} {x : String}
    (hx : x ∈ l.filter p) : x ∈ l := (List.mem_filter.mp hx).1
theorem filter_sat {p : String → Bool} {l : List String} {x : String}
    (hx : x ∈ l.filter p) : p x = true := (List.mem_filter.mp hx).2

theorem canon_fixed_of_map_mem {f : String → String} (hf : ∀ s, f (f s) = f s)
    {l : List String} {x : String} (hx : x ∈ l.map f) : f x = x :=
  map_fixed_of_fixed hf l x hx

theorem keepNonEmpty_ne {l : List String} {x : String}
    (hx : x ∈ l.filter keepNonEmpty) : x ≠ "" :=
  of_decide_eq_true (filter_sat hx : keepNonEmpty x = true)

theorem keepNonDot_props {l : List String} {x : String}
    (hx : x ∈ l.filter keepNonDot) : x ≠ "." ∧ x ≠ ".." := by
  have h : (decide (x ≠ ".") && decide (x ≠ "..")) = true := filter_sat hx
  obtain ⟨h1, h2⟩ := Bool.and_eq_true_iff.mp h
  exact ⟨of_decide_eq_true h1, of_decide_eq_true h2⟩

theorem keepNonEmpty_true {x : String} (h : x ≠ "") : keepNonEmpty x = true :=
  decide_eq_true_eq.mpr h

theorem keepNonDot_true {x : String} (h1 : x ≠ ".") (h2 : x ≠ "..") : keepNonDot x = true := by
  rw [keepNonDot, Bool.and_eq_true_iff]
  exact ⟨decide_eq_true_eq.mpr h1, decide_eq_true_eq.mpr h2⟩

theorem normSegs_canonical (p : NormPolicy) (hp : IdempotentPolicy p) (l : List String) :
    CanonicalList p (normSegs p l) := by
  unfold normSegs
  by_cases hms : p.mergeSlashes = true
  · simp only [hms, ite_true]
    by_cases hds : p.dropDotSegments = true
    · simp only [hds, ite_true]
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro x hx
        exact canon_fixed_of_map_mem hp.1 (mem_filter_left (mem_filter_left hx))
      · intro x hx
        have hx' : x ∈ (l.flatMap p.splitBackslash).map p.segmentCanon :=
          mem_filter_left (mem_filter_left hx)
        exact hp.2 x (canon_fixed_of_map_mem hp.1 hx')
      · intro _ hx
        exact (keepNonEmpty_ne (mem_filter_left hx)) rfl
      · intro _ x hx
        exact keepNonDot_props hx
    · have hds' : p.dropDotSegments = false := by
        cases h : p.dropDotSegments <;> simp_all
      simp only [hds', Bool.false_eq_true, ite_false]
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro x hx
        exact canon_fixed_of_map_mem hp.1 (mem_filter_left hx)
      · intro x hx
        exact hp.2 x (canon_fixed_of_map_mem hp.1 (mem_filter_left hx))
      · intro _ hx
        exact (keepNonEmpty_ne hx) rfl
      · intro h
        exact absurd h hds
  · have hms' : p.mergeSlashes = false := by
      cases h : p.mergeSlashes <;> simp_all
    simp only [hms', Bool.false_eq_true, ite_false]
    by_cases hds : p.dropDotSegments = true
    · simp only [hds, ite_true]
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro x hx
        exact canon_fixed_of_map_mem hp.1 (mem_filter_left hx)
      · intro x hx
        exact hp.2 x (canon_fixed_of_map_mem hp.1 (mem_filter_left hx))
      · intro h
        exact absurd h hms
      · intro _ x hx
        exact keepNonDot_props hx
    · have hds' : p.dropDotSegments = false := by
        cases h : p.dropDotSegments <;> simp_all
      simp only [hds', Bool.false_eq_true, ite_false]
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro x hx
        exact canon_fixed_of_map_mem hp.1 hx
      · intro x hx
        exact hp.2 x (canon_fixed_of_map_mem hp.1 hx)
      · intro h
        exact absurd h hms
      · intro h
        exact absurd h hds

theorem map_id_of_fixed {f : String → String} :
    ∀ (l : List String), (∀ x, x ∈ l → f x = x) → l.map f = l
  | [], _ => rfl
  | a :: as, h => by
    simp only [List.map_cons, List.cons.injEq]
    exact ⟨h a List.mem_cons_self,
      map_id_of_fixed as (fun x hx => h x (List.mem_cons_of_mem a hx))⟩

theorem normSegs_of_canonical (p : NormPolicy) (_hp : IdempotentPolicy p) {l : List String}
    (hl : CanonicalList p l) : normSegs p l = l := by
  obtain ⟨hcanon, hsplit, hempty, hdot⟩ := hl
  unfold normSegs
  have h1 : l.flatMap p.splitBackslash = l := flatMap_split_singleton hsplit
  have h2 : l.map p.segmentCanon = l := map_id_of_fixed l hcanon
  rw [h1, h2]
  by_cases hms : p.mergeSlashes = true
  · simp only [hms, ite_true]
    rw [filter_eq_of_all (fun x hx => keepNonEmpty_true (fun he => hempty hms (by rw [← he]; exact hx)))]
    by_cases hds : p.dropDotSegments = true
    · simp only [hds, ite_true]
      rw [filter_eq_of_all (fun x hx => by
        obtain ⟨h1, h2⟩ := hdot hds x hx
        exact keepNonDot_true h1 h2)]
    · have hds' : p.dropDotSegments = false := by cases h : p.dropDotSegments <;> simp_all
      simp only [hds', Bool.false_eq_true, ite_false]
  · have hms' : p.mergeSlashes = false := by cases h : p.mergeSlashes <;> simp_all
    simp only [hms', Bool.false_eq_true, ite_false]
    by_cases hds : p.dropDotSegments = true
    · simp only [hds, ite_true]
      rw [filter_eq_of_all (fun x hx => by
        obtain ⟨h1, h2⟩ := hdot hds x hx
        exact keepNonDot_true h1 h2)]
    · have hds' : p.dropDotSegments = false := by cases h : p.dropDotSegments <;> simp_all
      simp only [hds', Bool.false_eq_true, ite_false]

theorem normSegs_idempotent (p : NormPolicy) (hp : IdempotentPolicy p) (l : List String) :
    normSegs p (normSegs p l) = normSegs p l :=
  normSegs_of_canonical p hp (normSegs_canonical p hp l)

theorem normalize_idempotent (p : NormPolicy) (hp : IdempotentPolicy p) (r : RawRequest) :
    normalizeView p (normalize p r) = normalize p r := by
  unfold normalizeView normalize
  rw [normSegs_idempotent p hp]

theorem strictPolicy_idempotent : IdempotentPolicy strictPolicy := by
  refine ⟨?_, ?_⟩
  · intro s; rfl
  · intro s _; rfl

/-! ## 3 受保护面与帧语义 -/

def IsProtected (prefixes : List ResourceId) (id : ResourceId) : Prop :=
  ∃ pre, pre ∈ prefixes ∧ isPrefixB pre id = true

/-- 帧冲突：同时携带 `Content-Length` 与 `Transfer-Encoding` 的请求。 -/
def FramingConflict (r : RawRequest) : Prop :=
  r.contentLength.isSome = true ∧ r.transferEncodings ≠ []

/-- 帧判定：接受 / 拒绝 / 歧义（不产生确定边界）。 -/
inductive FramingVerdict where
  | accept
  | reject
  | ambiguous
  deriving DecidableEq, Repr

/-! ## 4 规范化幂等性证明

`normSegs` 的结构是「反斜杠切分 → 段内规范化 → 合并空段 → 消除点段」。
幂等性拆成两个引理：`normSegs_canonical`（输出满足 `CanonicalList` 不变量）
与 `normSegs_of_canonical`（满足 `CanonicalList` 的输入不再被改变）。
两者所需配置律收在 `IdempotentPolicy` 中，避免把幂等性当成无条件事实。
-/


/-! ## 5 部署配置 -/

/-- 代理 + 后端部署配置。 -/
structure Config where
  /-- 代理侧（如 nginx）使用的规范化策略。 -/
  proxyPolicy : NormPolicy
  /-- 后端侧（如某语言运行时/框架）使用的规范化策略。 -/
  backendPolicy : NormPolicy
  /-- 受保护资源前缀列表（资源 id 为路径段列表，前缀按段比较）。 -/
  protectedPrefixes : List ResourceId

/-! ## 6 语义投影 -/

/-- 事件种类：请求到达、代理鉴权决策、转发、后端路由、缓存读写、帧判定、登录。 -/
inductive EventKind where
  | arrive
  | check
  | forward
  | route
  | cacheGet
  | cachePut
  | frame
  | login
  deriving DecidableEq, Repr

/-- 事件描述：种类 + 携带的原始请求（无请求的事件使用默认原始请求）+ 缓存键。 -/
structure EventDesc where
  /-- 事件种类。 -/
  kind : EventKind
  /-- 事件携带的原始请求。 -/
  raw : RawRequest := {}
  /-- 缓存事件携带的缓存键。 -/
  key : String := ""
  deriving DecidableEq, Repr

/-- 代理鉴权检查记录。 -/
structure CheckRecord where
  /-- 被检查的原始请求。 -/
  raw : RawRequest
  /-- 代理视角的请求视图。 -/
  view : RequestView
  /-- 鉴权判定（`true` 为放行）。 -/
  allowed : Bool
  deriving DecidableEq, Repr

/-- 后端路由记录：后端视角的请求视图与实际落点。 -/
structure RouteRecord where
  /-- 被路由的原始请求。 -/
  raw : RawRequest
  /-- 后端视角的请求视图。 -/
  view : RequestView
  deriving DecidableEq, Repr

/-- 缓存操作记录。 -/
structure CacheRecord where
  /-- 缓存键。 -/
  key : String
  /-- 产生该缓存键的原始请求。 -/
  raw : RawRequest
  deriving DecidableEq, Repr

/-- 帧判定记录。 -/
structure FrameRecord where
  /-- 被判定的原始请求。 -/
  raw : RawRequest
  /-- 帧判定结果。 -/
  verdict : FramingVerdict
  deriving DecidableEq, Repr

/-- 机制状态的可观测投影：各类历史记录与认证状态。 -/
structure Proj where
  /-- 到达的原始请求（按到达顺序记录）。 -/
  arrived : List RawRequest := []
  /-- 代理鉴权检查历史。 -/
  checks : List CheckRecord := []
  /-- 已转发给后端的原始请求。 -/
  forwarded : List RawRequest := []
  /-- 后端路由历史。 -/
  routes : List RouteRecord := []
  /-- 缓存操作历史。 -/
  cacheOps : List CacheRecord := []
  /-- 帧判定历史。 -/
  framings : List FrameRecord := []
  /-- 当前认证状态。 -/
  authed : Bool := false
  deriving DecidableEq, Repr

/-- 「代理 + 后端」机制的抽象接口。 -/
structure Mechanism where
  /-- 机制状态。 -/
  State : Type
  /-- 机制可观测事件。 -/
  Event : Type
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 迁移关系：一步迁移允许非确定（每个中间状态都必须满足不变量）。 -/
  step : State → Event → State → Prop
  /-- 事件描述（种类、携带的原始请求、缓存键）。 -/
  describe : Event → EventDesc
  /-- 代理侧解析视图。 -/
  proxyView : RawRequest → RequestView
  /-- 后端侧解析视图。 -/
  backendView : RawRequest → RequestView
  /-- 受保护资源判定（基于视图）。 -/
  isProtected : RequestView → Prop
  /-- 鉴权判定：当前状态对某视图是否放行。 -/
  authz : State → RequestView → Bool
  /-- 缓存键函数（只应由规范化资源 id 决定）。 -/
  cacheKey : RequestView → String
  /-- 帧判定函数。 -/
  framing : RawRequest → FramingVerdict
  /-- 当前状态的可观测投影。 -/
  proj : State → Proj

/-! ## 7 机制契约与配置契约 -/

/-- 机制契约：代理/后端解析视图由配置策略计算、受保护面只读规范化资源 id、
缓存键与鉴权只依赖规范化资源 id、帧冲突拒绝，且各事件只按契约改写对应投影。 -/
structure MechanismCorrect (M : Mechanism) (cfg : Config) : Prop where
  /-- 代理视图由代理侧规范化策略计算。 -/
  proxyView_canonical : ∀ raw : RawRequest, M.proxyView raw = normalize cfg.proxyPolicy raw
  /-- 后端视图由后端侧规范化策略计算。 -/
  backendView_canonical : ∀ raw : RawRequest, M.backendView raw = normalize cfg.backendPolicy raw
  /-- 受保护判定只看规范化资源 id。 -/
  protected_canonical : ∀ v : RequestView,
    M.isProtected v ↔ isProtectedB cfg.protectedPrefixes (resourceId v) = true
  /-- 缓存键只由规范化资源 id 决定。 -/
  cacheKey_canonical : ∀ v w : RequestView, resourceId v = resourceId w → M.cacheKey v = M.cacheKey w
  /-- 鉴权只由规范化资源 id 决定。 -/
  authz_canonical : ∀ (s : M.State) (v w : RequestView),
    resourceId v = resourceId w → M.authz s v = M.authz s w
  /-- CL/TE 冲突的请求不被接受。 -/
  framing_conflict_rejected : ∀ raw : RawRequest, FramingConflict raw → M.framing raw ≠ .accept
  /-- 到达事件只追加到达记录。 -/
  arrive_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .arrive →
      M.proj s' = { M.proj s with arrived := (M.describe e).raw :: (M.proj s).arrived }
  /-- 鉴权检查事件记录代理视图与判定，不改其它投影。 -/
  check_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .check →
      M.proj s' = { M.proj s with
        checks := { raw := (M.describe e).raw
                    view := M.proxyView (M.describe e).raw
                    allowed := M.authz s (M.proxyView (M.describe e).raw) } :: (M.proj s).checks }
  /-- 转发事件：鉴权通过、帧判定接受，只追加转发记录。 -/
  forward_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .forward →
      M.authz s (M.proxyView (M.describe e).raw) = true
      ∧ M.framing (M.describe e).raw = .accept
      ∧ M.proj s' = { M.proj s with forwarded := (M.describe e).raw :: (M.proj s).forwarded }
  /-- 路由事件：只路由已转发的原始请求，记录后端视图。 -/
  route_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .route →
      (M.describe e).raw ∈ (M.proj s).forwarded
      ∧ M.proj s' = { M.proj s with
        routes := { raw := (M.describe e).raw
                    view := M.backendView (M.describe e).raw } :: (M.proj s).routes }
  /-- 缓存事件：缓存键由代理规范化视图决定，只追加缓存操作记录。 -/
  cache_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → ((M.describe e).kind = .cacheGet ∨ (M.describe e).kind = .cachePut) →
      (M.describe e).key = M.cacheKey (M.proxyView (M.describe e).raw)
      ∧ M.proj s' = { M.proj s with
        cacheOps := { key := (M.describe e).key
                      raw := (M.describe e).raw } :: (M.proj s).cacheOps }
  /-- 帧判定事件只追加帧判定记录。 -/
  frame_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .frame →
      M.proj s' = { M.proj s with
        framings := { raw := (M.describe e).raw
                      verdict := M.framing (M.describe e).raw } :: (M.proj s).framings }
  /-- 登录事件只置认证状态为真。 -/
  login_step : ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → (M.describe e).kind = .login →
      M.proj s' = { M.proj s with authed := true }

/-- 配置契约：两侧策略一致、受保护前缀良构、策略幂等、初始投影为空。 -/
structure ConfigMatches (M : Mechanism) (cfg : Config) : Prop where
  /-- 代理与后端使用同一份规范化策略。 -/
  policy_agreed : cfg.proxyPolicy = cfg.backendPolicy
  /-- 受保护前缀列表非空。 -/
  protected_prefixes_nonempty : cfg.protectedPrefixes ≠ []
  /-- 每个受保护前缀都是非空段列表。 -/
  protected_prefixes_wf : ∀ pre : ResourceId, pre ∈ cfg.protectedPrefixes → pre ≠ []
  /-- 规范化策略满足幂等律。 -/
  policy_idempotent : IdempotentPolicy cfg.proxyPolicy
  /-- 初始状态的投影为空。 -/
  init_proj_empty : ∀ s : M.State, M.init s → M.proj s = {}

/-! ## 8 安全不变量 -/

/-- `normalize.idempotent` 不变量：代理视图已是规范形式，再规范化不变。 -/
def NormalizeIdempotent (M : Mechanism) (cfg : Config) (_s : M.State) : Prop :=
  ∀ raw : RawRequest, normalizeView cfg.proxyPolicy (M.proxyView raw) = M.proxyView raw

/-- `canonical-agreement` 不变量：受保护面上，两侧视图归一到同一资源 id。 -/
def CanonicalAgreement (M : Mechanism) (_cfg : Config) (_s : M.State) : Prop :=
  ∀ raw : RawRequest,
    M.isProtected (M.proxyView raw) →
      resourceId (M.proxyView raw) = resourceId (M.backendView raw)

/-- `no-differential-bypass` 不变量：代理放行的已转发请求，后端落点同样受保护且资源 id 相同。 -/
def NoDifferentialBypass (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ raw : RawRequest,
    raw ∈ (M.proj s).forwarded →
      M.isProtected (M.backendView raw) →
        M.isProtected (M.proxyView raw)
        ∧ resourceId (M.proxyView raw) = resourceId (M.backendView raw)

/-- `no-route-confusion` 不变量：后端实际落点与代理对同一原始请求的规范化资源 id 一致。 -/
def NoRouteConfusion (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ rec : RouteRecord,
    rec ∈ (M.proj s).routes → resourceId rec.view = resourceId (M.proxyView rec.raw)

/-- `no-cache-confusion` 不变量：后端落点相同的两个请求不产生不同缓存键。 -/
def NoCacheConfusion (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ e1 : CacheRecord, e1 ∈ (M.proj s).cacheOps →
    ∀ e2 : CacheRecord, e2 ∈ (M.proj s).cacheOps →
      resourceId (M.backendView e1.raw) = resourceId (M.backendView e2.raw) →
        e1.key = e2.key

/-- `no-smuggling` 不变量：被转发的请求没有 CL/TE 帧冲突。 -/
def NoSmuggling (M : Mechanism) (_cfg : Config) (s : M.State) : Prop :=
  ∀ raw : RawRequest, raw ∈ (M.proj s).forwarded → ¬ FramingConflict raw

/-- 辅助不变量：缓存历史中每条记录的键等于其对代理视图的缓存键（供 `no-cache-confusion` 加强归纳）。 -/
def CacheKeyCanonical (M : Mechanism) (s : M.State) : Prop :=
  ∀ rec : CacheRecord, rec ∈ (M.proj s).cacheOps → rec.key = M.cacheKey (M.proxyView rec.raw)

end SecarchCanonicalization
