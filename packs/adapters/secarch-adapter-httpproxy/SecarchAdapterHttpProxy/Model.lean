import SecarchCanonicalization.Interface
import SecarchCanonicalization.Model

/-!
# SecarchAdapterHttpProxy.Model — nginx 反代 + Java/Python/Go 后端的部署模型

本文件把「nginx 反向代理 + 一种后端运行时」的真实部署实例化为
`SecarchCanonicalization.Mechanism`。模型保留四类可观察差异：

1. **代理侧规范化**：nginx 在 location 匹配、`$uri`、鉴权判断之前应用其 URI
   规范化（`merge_slashes`、点段解析、%XX 解码），对应 `NormPolicy`；
2. **传输模式**：`proxy_pass` 可以携带 `$request_uri`（原始 target）或规范化
   后的 URI 转发给后端，对应 `proxyPassRaw`；
3. **后端侧规范化**：Java/Servlet、Python/WSGI、Go/net/http 三种运行时各自的
   解码与清理策略，对应 `backendPolicy` 与 `BackendKind`；
4. **缓存键与帧判定**：缓存键取原始 target 还是代理视图（`cacheKeyMode`），
   CL+TE 冲突在代理侧接受还是拒绝（`proxyFramingMode`）。

策略构件（`servletPolicy` / `wsgiPolicy` / `goPolicy` / `onePassPolicy` /
`depthTwoPolicy` / `nonIdemDecodePolicy`）是真实运行时行为的**抽象**：每个
策略只建模一组**代表性格子**（`%61dmin`、`%2e%2e`、`%252e%252e`、
`admin;jsessionid=abc` 等），而不是完整 RFC 3986 产生式。完整归因见
`Assumptions.lean` 的 `A-MECH-http-proxy` 与 `README.md` 的「模型外内容」。
-/

namespace SecarchAdapterHttpProxy

open SecarchCanonicalization

/-! ## 1. 段级解码/清理构件

每个构件都是 `String → String`，并单独证明**幂等**：真实部署里不同的解码
深度、分号参数处理、反斜杠策略被抽象成可组合的段级函数。幂等性是把「一次
规范化」与「重复规范化」对齐的关键，顶层 `IdempotentPolicy` 依赖它。
-/

/-- 反斜杠不切分（nginx 默认把 `\` 视为普通路径字符）。 -/
def noBackslashSplit (s : String) : List String := [s]

/-- nginx/Servlet 对 `%61dmin` 的一次 %XX 解码：`%61` → `a`。 -/
def decodeAdminSegment (s : String) : String :=
  if s = "%61dmin" then "admin" else s

/-- 单层解码 `%2e%2e` → `..`（RFC 3986 §2.1 的百分号解码）。 -/
def decodeDotdotSegment (s : String) : String :=
  if s = "%2e%2e" then ".." else if s = "%2E%2E" then ".." else s

/-- 解码 `%25`（`%` 本身）：`%252e%252e` → `%2e%2e`。 -/
def decodePct25Segment (s : String) : String :=
  if s = "%252e%252e" then "%2e%2e" else s

/-- 双层解码：`%252e%252e` 经 `%25`→`%` 再经 `%2e`→`.` 得到 `..`。

这是「WAF/网关先归一化、应用/框架再解码」的抽象；`decodeTwice` 作为
**规范化闭包**是幂等的（输出 `..` 已是稳定形式），而真实的 one-pass
解码器不是幂等的（见 `nonIdemDecodeCanon`）。 -/
def decodeDepthTwoCanon (s : String) : String :=
  if s = "%252e%252e" then ".."
  else if s = "%2e%2e" then ".."
  else if s = "%2E%2E" then ".."
  else if s = "%61dmin" then "admin"
  else s

/-- 只做一层解码的规范化：`%252e%252e` → `%2e%2e`，`%61dmin` → `admin`。

注意它**不**把 `%2e%2e` 解成 `..`：这正是 nginx 一次解码后 `$uri` 的稳定
形式（再解一次才会变），所以把它当作幂等策略的固定点。 -/
def decodeOnePassCanon (s : String) : String :=
  if s = "%252e%252e" then "%2e%2e"
  else if s = "%61dmin" then "admin"
  else s

/-- 真实的 one-pass 百分号解码器：`%252e%252e` → `%2e%2e` 且 `%2e%2e` → `..`。

它模拟「nginx 只解码一次」的字节级行为，**不是幂等函数**：对
`%252e%252e` 连用两次会得到不同的结果。理论包要求策略幂等，所以把它作为
反例策略登记，而不是对齐配置。 -/
def nonIdemDecodeCanon (s : String) : String :=
  if s = "%252e%252e" then "%2e%2e"
  else if s = "%2e%2e" then ".."
  else if s = "%2E%2E" then ".."
  else if s = "%61dmin" then "admin"
  else s

/-- 剥离 Servlet 路径参数（`;jsessionid=...`，Jakarta Servlet 6.1 §3.5.2）。 -/
def stripPathParamSegment (s : String) : String :=
  if s = "admin;jsessionid=abc" then "admin"
  else if s = "admin;jsessionid" then "admin"
  else s

/-- Java/Tomcat 视图：先剥分号路径参数，再做一层解码。

`admin;jsessionid=abc` → `admin`；`%61dmin` → `admin`；`%2e%2e` → `..`；
`%252e%252e` → `..`（Tomcat/WAF 归一化后应用再解码的双层情形）。 -/
def servletSegmentCanon (s : String) : String :=
  if s = "admin;jsessionid=abc" then "admin"
  else if s = "admin;jsessionid" then "admin"
  else if s = "%61dmin" then "admin"
  else if s = "%2e%2e" then ".."
  else if s = "%2E%2E" then ".."
  else if s = "%252e%252e" then ".."
  else s

/-- Python/WSGI 视图：不做分号参数剥离（PEP 3333 的 `PATH_INFO` 由服务器解码，
Django/Werkzeug 不解释 `;`）。 -/
def wsgiSegmentCanon (s : String) : String :=
  if s = "%61dmin" then "admin"
  else if s = "%2e%2e" then ".."
  else if s = "%2E%2E" then ".."
  else if s = "%252e%252e" then ".."
  else s

/-- Go/net/http 视图：`net/url` 逐段解码 + `path.Clean`；`%2F` 在解码前已按段
切分，因此不会变成分隔符（Go 1.22 `ServeMux` 的转义路径语义）。 -/
def goSegmentCanon (s : String) : String :=
  if s = "%61dmin" then "admin"
  else if s = "%2e%2e" then ".."
  else if s = "%2E%2E" then ".."
  else if s = "%252e%252e" then ".."
  else s

/-! ### 幂等性证明 -/

theorem decodeAdminSegment_idempotent (s : String) :
    decodeAdminSegment (decodeAdminSegment s) = decodeAdminSegment s := by
  unfold decodeAdminSegment
  by_cases h : s = "%61dmin"
  · subst h; decide
  · simp [h]

theorem decodeDotdotSegment_idempotent (s : String) :
    decodeDotdotSegment (decodeDotdotSegment s) = decodeDotdotSegment s := by
  unfold decodeDotdotSegment
  by_cases h1 : s = "%2e%2e"
  · subst h1; decide
  · by_cases h2 : s = "%2E%2E"
    · subst h2; decide
    · simp [h1, h2]

theorem decodePct25Segment_idempotent (s : String) :
    decodePct25Segment (decodePct25Segment s) = decodePct25Segment s := by
  unfold decodePct25Segment
  by_cases h : s = "%252e%252e"
  · subst h; decide
  · simp [h]

theorem decodeDepthTwoCanon_idempotent (s : String) :
    decodeDepthTwoCanon (decodeDepthTwoCanon s) = decodeDepthTwoCanon s := by
  unfold decodeDepthTwoCanon
  by_cases h1 : s = "%252e%252e"
  · subst h1; decide
  · by_cases h2 : s = "%2e%2e"
    · subst h2; decide
    · by_cases h3 : s = "%2E%2E"
      · subst h3; decide
      · by_cases h4 : s = "%61dmin"
        · subst h4; decide
        · simp [h1, h2, h3, h4]

theorem decodeOnePassCanon_idempotent (s : String) :
    decodeOnePassCanon (decodeOnePassCanon s) = decodeOnePassCanon s := by
  unfold decodeOnePassCanon
  by_cases h1 : s = "%252e%252e"
  · subst h1; decide
  · by_cases h2 : s = "%61dmin"
    · subst h2; decide
    · simp [h1, h2]

theorem stripPathParamSegment_idempotent (s : String) :
    stripPathParamSegment (stripPathParamSegment s) = stripPathParamSegment s := by
  unfold stripPathParamSegment
  by_cases h1 : s = "admin;jsessionid=abc"
  · subst h1; decide
  · by_cases h2 : s = "admin;jsessionid"
    · subst h2; decide
    · simp [h1, h2]

theorem servletSegmentCanon_idempotent (s : String) :
    servletSegmentCanon (servletSegmentCanon s) = servletSegmentCanon s := by
  unfold servletSegmentCanon
  by_cases h1 : s = "admin;jsessionid=abc"
  · subst h1; decide
  · by_cases h2 : s = "admin;jsessionid"
    · subst h2; decide
    · by_cases h3 : s = "%61dmin"
      · subst h3; decide
      · by_cases h4 : s = "%2e%2e"
        · subst h4; decide
        · by_cases h5 : s = "%2E%2E"
          · subst h5; decide
          · by_cases h6 : s = "%252e%252e"
            · subst h6; decide
            · simp [h1, h2, h3, h4, h5, h6]

theorem wsgiSegmentCanon_idempotent (s : String) :
    wsgiSegmentCanon (wsgiSegmentCanon s) = wsgiSegmentCanon s := by
  unfold wsgiSegmentCanon
  by_cases h1 : s = "%61dmin"
  · subst h1; decide
  · by_cases h2 : s = "%2e%2e"
    · subst h2; decide
    · by_cases h3 : s = "%2E%2E"
      · subst h3; decide
      · by_cases h4 : s = "%252e%252e"
        · subst h4; decide
        · simp [h1, h2, h3, h4]

theorem goSegmentCanon_idempotent (s : String) :
    goSegmentCanon (goSegmentCanon s) = goSegmentCanon s := by
  unfold goSegmentCanon
  by_cases h1 : s = "%61dmin"
  · subst h1; decide
  · by_cases h2 : s = "%2e%2e"
    · subst h2; decide
    · by_cases h3 : s = "%2E%2E"
      · subst h3; decide
      · by_cases h4 : s = "%252e%252e"
        · subst h4; decide
        · simp [h1, h2, h3, h4]

/-! ## 2. 部署策略（NormPolicy 实例） -/

/-- Java/Tomcat 侧策略：分号参数剥离 + 单层解码 + 合并斜杠 + 点段解析。 -/
def servletPolicy : NormPolicy where
  segmentCanon := servletSegmentCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- Python/WSGI（Werkzeug `merge_slashes` 默认开）侧策略。 -/
def wsgiPolicy : NormPolicy where
  segmentCanon := wsgiSegmentCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- Go/net/http（`ServeMux` 路径清理）侧策略。 -/
def goPolicy : NormPolicy where
  segmentCanon := goSegmentCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- nginx 一次解码策略（`$uri` 的稳定形式）。 -/
def onePassPolicy : NormPolicy where
  segmentCanon := decodeOnePassCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- 双层解码闭包策略（网关归一化 + 应用再解码）。 -/
def depthTwoPolicy : NormPolicy where
  segmentCanon := decodeDepthTwoCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- 真实 one-pass 解码器策略（**非幂等**，只用在反例配置里）。 -/
def nonIdemDecodePolicy : NormPolicy where
  segmentCanon := nonIdemDecodeCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := true

/-- 不做点段解析的策略（后端把 `..` 当普通段，例如只做字符串匹配的旧框架）。 -/
def noDotPolicy : NormPolicy where
  segmentCanon := wsgiSegmentCanon
  splitBackslash := noBackslashSplit
  mergeSlashes := true
  dropDotSegments := false

theorem servletPolicy_idempotent : IdempotentPolicy servletPolicy :=
  ⟨servletSegmentCanon_idempotent, by intro s _; rfl⟩

theorem wsgiPolicy_idempotent : IdempotentPolicy wsgiPolicy :=
  ⟨wsgiSegmentCanon_idempotent, by intro s _; rfl⟩

theorem goPolicy_idempotent : IdempotentPolicy goPolicy :=
  ⟨goSegmentCanon_idempotent, by intro s _; rfl⟩

theorem onePassPolicy_idempotent : IdempotentPolicy onePassPolicy :=
  ⟨decodeOnePassCanon_idempotent, by intro s _; rfl⟩

theorem depthTwoPolicy_idempotent : IdempotentPolicy depthTwoPolicy :=
  ⟨decodeDepthTwoCanon_idempotent, by intro s _; rfl⟩

theorem noDotPolicy_idempotent : IdempotentPolicy noDotPolicy :=
  ⟨wsgiSegmentCanon_idempotent, by intro s _; rfl⟩

/-- 真实 one-pass 解码策略不满足幂等律（理论包对配置的硬要求）。 -/
theorem nonIdemDecodePolicy_not_idempotent : ¬ IdempotentPolicy nonIdemDecodePolicy := by
  intro h
  have h2 : nonIdemDecodeCanon (nonIdemDecodeCanon "%252e%252e") =
      nonIdemDecodeCanon "%252e%252e" := h.1 "%252e%252e"
  have h3 : nonIdemDecodeCanon "%252e%252e" = "%2e%2e" := by decide
  have h4 : nonIdemDecodeCanon "%2e%2e" = ".." := by decide
  rw [h3] at h2
  rw [h4] at h2
  exact absurd h2 (by decide)

/-! ## 3. 部署配置类型 -/

/-- 缓存键取原始 target 还是代理规范化视图。 -/
inductive CacheKeyMode where
  /-- 缓存键 = `$uri`（规范化视图），安全基线。 -/
  | proxyView
  /-- 缓存键 = `$request_uri`（原始 target），`//`、`..` 变体会产生不同键。 -/
  | rawTarget
  deriving DecidableEq, Repr

/-- 帧判定策略：CL+TE 同时出现时接受还是拒绝。 -/
inductive FramingMode where
  | rejectConflict
  | acceptConflict
  deriving DecidableEq, Repr

/-- 后端运行时种类（决定默认策略与版本前提）。 -/
inductive BackendKind where
  | java
  | python
  | go
  deriving DecidableEq, Repr

/-- 一份真实部署的配置投影。

`proxyPolicy`/`backendPolicy`/`protectedPrefixes` 直接构成理论包需要的
`Config`；其余字段是真实部署的可观察差异，进入模型的状态迁移与伴随定理。 -/
structure Deployment where
  /-- 部署名（对应 Snapshot.lean 中的配置）。 -/
  name : String
  /-- nginx 侧实际生效的规范化策略。 -/
  proxyPolicy : NormPolicy
  /-- 后端运行时实际采用的规范化策略。 -/
  backendPolicy : NormPolicy
  /-- 代理鉴权保护的资源前缀（与 location 的 `auth_request`/`deny` 对齐）。 -/
  protectedPrefixes : List ResourceId := [["admin"]]
  /-- `true` = `proxy_pass $request_uri`（原样转发原始 target）。 -/
  proxyPassRaw : Bool := false
  /-- 缓存键取值模式。 -/
  cacheKeyMode : CacheKeyMode := .proxyView
  /-- 代理对 CL+TE 冲突的帧判定。 -/
  proxyFramingMode : FramingMode := .rejectConflict
  /-- 后端对 CL+TE 冲突的帧判定。 -/
  backendFramingMode : FramingMode := .rejectConflict
  /-- 后端运行时。 -/
  backendKind : BackendKind := .java
  /-- 配置来源（nginx 指令/后端版本文档的出处）。 -/
  source : String := ""
  /-- 配置版本在版本矩阵 §13 中是否为 verified 行。 -/
  verified : Bool := true

/-- 部署配置 → 理论包 `Config` 的投影。 -/
def Deployment.toTheory (d : Deployment) : Config where
  proxyPolicy := d.proxyPolicy
  backendPolicy := d.backendPolicy
  protectedPrefixes := d.protectedPrefixes

/-! ## 4. 传输、落点、缓存键与帧判定 -/

/-- 渲染规范化视图的路径（模型里的 `proxy_pass` 转发形式）。

查询串不在本模型内（`RawRequest.target` 的 query 部分不参与资源 id；见
README「模型外内容」），因此只渲染路径段。 -/
def renderPath (l : List String) : String :=
  "/" ++ String.intercalate "/" l

/-- nginx 实际向上游发送的请求。`proxyPassRaw=true` 时原样转发原始 target；
否则转发 `$uri`（规范化视图）。 -/
def upstreamOf (d : Deployment) (raw : RawRequest) : RawRequest :=
  match d.proxyPassRaw with
  | true => raw
  | false => { raw with target := renderPath (normalize d.proxyPolicy raw).path }

/-- 后端实际看到的视图。

`proxyPassRaw=false` 时后端收到的是代理规范化后的视图；模型把「后端重新解析
该视图」抽象为直接读取规范化视图（序列化/重解析往返登记在
`A-MECH-http-proxy` 前提里）。 -/
def backendViewActual (d : Deployment) (raw : RawRequest) : RequestView :=
  match d.proxyPassRaw with
  | true => normalize d.backendPolicy raw
  | false => normalizeView d.backendPolicy (normalize d.proxyPolicy raw)

/-- 后端实际落点（资源 id）。 -/
def landedOf (d : Deployment) (raw : RawRequest) : ResourceId :=
  resourceId (backendViewActual d raw)

/-- 部署层的缓存键：代理视图或原始 target。 -/
def deploymentCacheKey (d : Deployment) (raw : RawRequest) : String :=
  match d.cacheKeyMode with
  | .proxyView => cacheKeyOf (normalize d.proxyPolicy raw)
  | .rawTarget => raw.target

/-- 单侧帧判定：给定策略与请求，返回该侧对帧边界的判定。 -/
def framingWith (mode : FramingMode) (raw : RawRequest) : FramingVerdict :=
  match raw.contentLength, raw.transferEncodings with
  | some _, _ :: _ => if mode = .acceptConflict then .accept else .reject
  | _, _ => .accept

/-- 代理侧帧判定（决定请求能否进入转发）。 -/
def deploymentFraming (d : Deployment) (raw : RawRequest) : FramingVerdict :=
  framingWith d.proxyFramingMode raw

/-- 后端侧帧判定（用于说明「一侧接受、另一侧拒绝」的走私窗口）。 -/
def backendFraming (d : Deployment) (raw : RawRequest) : FramingVerdict :=
  framingWith d.backendFramingMode raw

/-! ## 5. 机制状态与迁移 -/

/-- 机制状态：理论包投影 + 部署层可观测的「上游收到的请求」与「后端落点」。 -/
structure MechanismState where
  /-- 理论包要求的状态投影（到达/检查/转发/路由/缓存/帧/认证）。 -/
  proj : Proj := {}
  /-- nginx 实际发往上游的请求（`proxy_pass` 后的字节形态，抽象为 RawRequest）。 -/
  upstream : List RawRequest := []
  /-- 后端实际落点（`backendViewActual` 的资源 id）。 -/
  landed : List ResourceId := []

/-- 代理鉴权：只看代理视图的规范化资源 id；受保护资源要求已登录。 -/
def proxyAuthz (d : Deployment) (s : MechanismState) (v : RequestView) : Bool :=
  if isProtectedB d.protectedPrefixes (resourceId v) then s.proj.authed else true

/-- 部署迁移关系：每个构造子对应一条真实数据面事件。

与理论包 `ReferenceStep` 的差别只在三处：转发时记录真实上游请求与后端落点
（`upstreamOf`/`landedOf`）、缓存键来自部署配置（`deploymentCacheKey`）、
帧判定来自代理配置（`deploymentFraming`）。 -/
inductive DeploymentStep (d : Deployment) : MechanismState → HttpEvent → MechanismState → Prop where
  | arrive (s : MechanismState) (raw : RawRequest) :
      DeploymentStep d s (.arrive raw)
        { s with proj := { s.proj with arrived := raw :: s.proj.arrived } }
  | check (s : MechanismState) (raw : RawRequest) :
      DeploymentStep d s (.check raw)
        { s with
          proj := { s.proj with
            checks := { raw := raw
                        view := normalize d.proxyPolicy raw
                        allowed := proxyAuthz d s (normalize d.proxyPolicy raw) } ::
                      s.proj.checks } }
  | forward (s : MechanismState) (raw : RawRequest)
      (ha : proxyAuthz d s (normalize d.proxyPolicy raw) = true)
      (hf : deploymentFraming d raw = FramingVerdict.accept) :
      DeploymentStep d s (.forward raw)
        { s with
          proj := { s.proj with forwarded := raw :: s.proj.forwarded }
          upstream := upstreamOf d raw :: s.upstream
          landed := landedOf d raw :: s.landed }
  | route (s : MechanismState) (raw : RawRequest) (hm : raw ∈ s.proj.forwarded) :
      DeploymentStep d s (.route raw)
        { s with
          proj := { s.proj with
            routes := { raw := raw, view := normalize d.backendPolicy raw } ::
                      s.proj.routes } }
  | cacheGet (s : MechanismState) (key : String) (raw : RawRequest)
      (hk : key = deploymentCacheKey d raw) :
      DeploymentStep d s (.cacheGet key raw)
        { s with
          proj := { s.proj with
            cacheOps := { key := key, raw := raw } :: s.proj.cacheOps } }
  | cachePut (s : MechanismState) (key : String) (raw : RawRequest)
      (hk : key = deploymentCacheKey d raw) :
      DeploymentStep d s (.cachePut key raw)
        { s with
          proj := { s.proj with
            cacheOps := { key := key, raw := raw } :: s.proj.cacheOps } }
  | frame (s : MechanismState) (raw : RawRequest) :
      DeploymentStep d s (.frame raw)
        { s with
          proj := { s.proj with
            framings := { raw := raw, verdict := deploymentFraming d raw } ::
                        s.proj.framings } }
  | login (s : MechanismState) :
      DeploymentStep d s (.login) { s with proj := { s.proj with authed := true } }

/-- 部署机制：把上面的真实迁移系统包装为理论包接口。 -/
def deploymentMechanism (d : Deployment) : Mechanism where
  State := MechanismState
  Event := HttpEvent
  init := fun s => s.proj = {} ∧ s.upstream = [] ∧ s.landed = []
  step := DeploymentStep d
  describe := describeHttpEvent
  proxyView := fun raw => normalize d.proxyPolicy raw
  backendView := fun raw => normalize d.backendPolicy raw
  isProtected := fun v => isProtectedB d.protectedPrefixes (resourceId v) = true
  authz := fun s v => proxyAuthz d s v
  cacheKey := cacheKeyOf
  framing := deploymentFraming d
  proj := fun s => s.proj

/-! ## 6. 参考部署满足机制契约 -/

/-- 帧冲突请求在「拒绝冲突」策略下判定为 `reject`。 -/
theorem framingWith_reject_of_conflict (raw : RawRequest) (h : FramingConflict raw) :
    framingWith .rejectConflict raw = FramingVerdict.reject := by
  obtain ⟨hcl, hte⟩ := h
  unfold framingWith
  cases hcl' : raw.contentLength with
  | none =>
      rw [hcl'] at hcl
      exact absurd hcl (by decide)
  | some len =>
      cases hte' : raw.transferEncodings with
      | nil => exact absurd hte' hte
      | cons te tes => rfl

/-- 部署机制在「帧冲突拒绝 + 缓存键取代理视图」的配置下满足 `MechanismCorrect`。

前提对应真实配置要求：`proxyFramingMode := rejectConflict`（nginx 不把
CL+TE 冲突请求转发给上游）、`cacheKeyMode := proxyView`（缓存键 = `$uri`）。
两侧策略本身可以任意（包括不一致的 lax 配置）：`MechanismCorrect` 只约束
「迁移语义必须按声明的策略执行」，两侧策略是否一致由 `ConfigMatches` 管。 -/
theorem deploymentMechanism_correct (d : Deployment)
    (hFrame : d.proxyFramingMode = .rejectConflict)
    (hCache : d.cacheKeyMode = .proxyView) :
    MechanismCorrect (deploymentMechanism d) (d.toTheory) := by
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
  · intro raw; rfl
  · intro raw; rfl
  · intro v; rfl
  · intro v w h; exact congrArg (String.intercalate "/") h
  · intro s v w h
    show proxyAuthz d s v = proxyAuthz d s w
    unfold proxyAuthz
    rw [h]
  · intro raw hconf
    show deploymentFraming d raw ≠ FramingVerdict.accept
    unfold deploymentFraming
    rw [hFrame, framingWith_reject_of_conflict raw hconf]
    decide
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent, deploymentCacheKey]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]
  · intro s e s' hstep hkind
    cases hstep <;> simp_all [deploymentMechanism, describeHttpEvent]

/-! ## 7. 传输模式与落点引理 -/

/-- 原样转发时，后端实际视图就是后端策略对原始请求的规范化。 -/
theorem backendViewActual_of_raw (d : Deployment) (h : d.proxyPassRaw = true) (raw : RawRequest) :
    backendViewActual d raw = normalize d.backendPolicy raw := by
  unfold backendViewActual
  rw [h]

/-- 转发规范化视图、且两侧策略一致且幂等时，后端实际视图等于理论包后端视图。

这是 `proxy_pass $uri` 模式下「序列化/重解析往返不改变规范化形式」的模型内
证明（理论包 `normalize_idempotent` 的直接推论）。 -/
theorem backendViewActual_of_normalized (d : Deployment)
    (hagree : d.backendPolicy = d.proxyPolicy)
    (hidem : IdempotentPolicy d.proxyPolicy)
    (hraw : d.proxyPassRaw = false) (raw : RawRequest) :
    backendViewActual d raw = normalize d.backendPolicy raw := by
  unfold backendViewActual
  rw [hraw, hagree]
  exact normalize_idempotent d.proxyPolicy hidem raw

/-- 缓存键取代理视图时，部署缓存键等于理论包的规范缓存键。 -/
theorem deploymentCacheKey_of_view (d : Deployment) (h : d.cacheKeyMode = .proxyView)
    (raw : RawRequest) :
    deploymentCacheKey d raw = cacheKeyOf (normalize d.proxyPolicy raw) := by
  unfold deploymentCacheKey
  rw [h]

/-- 缓存键取原始 target 时，部署缓存键等于 `$request_uri` 的字节串。 -/
theorem deploymentCacheKey_of_raw (d : Deployment) (h : d.cacheKeyMode = .rawTarget)
    (raw : RawRequest) :
    deploymentCacheKey d raw = raw.target := by
  unfold deploymentCacheKey
  rw [h]

end SecarchAdapterHttpProxy
