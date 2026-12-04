import SecarchCore.Threats
import SecarchAdapterHttpProxy.Model
import SecarchAdapterHttpProxy.Snapshot

/-!
# SecarchScenarioParserDifferential.TM — 组合场景威胁模型

本文件把「nginx 反向代理 + Java(Tomcat/Servlet) / Python(WSGI) / Go(net/http)
三类后端」的 URL/HTTP 解析差异建模为一个**组合场景**：

* 同一 nginx 实例把请求路由到三个后端部署实例；
* 每个后端实例是一个独立的 `Deployment` 机制（`SecarchAdapterHttpProxy`），
  共享 nginx 侧的规范化视图，但各自按自己的后端规范化策略解释路径；
* 组合状态 `ScenarioState` 把三个后端的机制状态并列，`ScenarioStep` 允许任一
  后端前进，同时冻结另外两个后端的机制状态（交错语义）；
* 威胁模型 `tm` 把 7 类跨后端解析差异攻击编码为「该后端上的一次具体迁移」。

攻击类别（`references/open-source-version-matrix.md` §13 的差异面）：

| id | 类别 | 差异面 |
| --- | --- | --- |
| `TM-PD-AUTHZ-BYPASS`（PD-TV-01） | AUTHZ-BYPASS | `%61dmin`：代理视图未命中保护前缀，Tomcat 解码后落到 `/admin` |
| `TM-PD-DOUBLE-DECODE`（PD-TV-02） | DOUBLE-DECODE | `%252e%252e`：一次解码 `..`，Go 侧二次规范化穿越 |
| `TM-PD-ROUTE-CONFUSION`（PD-TV-03） | ROUTE-CONFUSION | `;jsessionid`：Servlet 剥路径参数，WSGI 保留，路由/鉴权视图错配 |
| `TM-PD-CACHE-POISON`（PD-TV-04） | CACHE-POISON | `//`：缓存键取规范化视图，后端按解码路径落点，多键/跨用户 |
| `TM-PD-SMUGGLING`（PD-TV-05） | SMUGGLING | CL+TE 冲突：代理与后端分帧语义不一致 |
| `TM-PD-CASE-FOLD`（PD-TV-06） | CASE-FOLD | 大小写/Unicode 折叠：代理与后端大小写敏感性差异 |
| `TM-PD-MERGED-SLASH`（PD-TV-07） | MERGED-SLASH | `//admin`：nginx `merge_slashes on` 与后端合并语义不一致 |

攻击谓词 = 「攻击者能触发的那一步」`shape ∧ ScenarioStep`：`shape` 刻画恶意
事件形状（对哪个后端、发什么事件、带哪个原始 target），`ScenarioStep` 要求它确实
是本场景模型中的一步迁移。`Captured` 因此是「模型覆盖该攻击步」的直接证明；
`Coverage.lean` 给出逐向量可达性见证（在严格/宽松部署实例下均可构造具体
`Reachable` 链）。
-/

namespace SecarchScenarioParserDifferential

open SecarchCore (ThreatVector Captured ThreatModelCovers)
open SecarchCanonicalization
open SecarchAdapterHttpProxy

/-! ## 1. 组合场景状态与迁移 -/

/-- 三个后端部署实例的组合。`java` 用 Servlet/Tomcat 策略，`python` 用 WSGI，
`go` 用 net/http 策略；nginx 代理策略由每个 `Deployment.proxyPolicy` 给出。 -/
structure DeploymentTriple where
  java : Deployment
  python : Deployment
  go : Deployment

/-- 严格对齐实例：nginx `merge_slashes on` + `proxy_pass $uri`，三个后端各自与
自身规范化策略对齐（适配器 `Snapshot.lean` 的 `strictJava` / `strictPython` /
`strictGo`）。 -/
def strictTriple : DeploymentTriple where
  java := strictJava
  python := strictPython
  go := strictGo

/-- 宽松实例：nginx 原样转发 `$request_uri`，Go 后端做双层解码
（适配器 `laxBackendDecodes`），三个槽位都指向该部署。 -/
def laxTriple : DeploymentTriple where
  java := laxBackendDecodes
  python := laxBackendDecodes
  go := laxBackendDecodes

/-- 宽松缓存实例：nginx 缓存键取原始 `$request_uri`（适配器 `laxCacheRaw`）。 -/
def cacheRawTriple : DeploymentTriple where
  java := laxCacheRaw
  python := laxCacheRaw
  go := laxCacheRaw

/-- 宽松分帧实例：nginx 不拒绝 CL+TE 冲突（适配器 `looseFraming`）。 -/
def looseFramingTriple : DeploymentTriple where
  java := looseFraming
  python := looseFraming
  go := looseFraming

/-- 组合场景状态：三个后端机制状态并列（各自独立投影）。 -/
structure ScenarioState where
  java : MechanismState
  python : MechanismState
  go : MechanismState

/-- 组合场景事件：标注事件作用于哪个后端实例。 -/
inductive ScenarioEvent where
  | java (event : HttpEvent)
  | python (event : HttpEvent)
  | go (event : HttpEvent)
  deriving Repr

/-- 组合迁移：一个后端前进，另外两个后端机制状态冻结（交错式组合）。 -/
inductive ScenarioStep (tl : DeploymentTriple) :
    ScenarioState → ScenarioEvent → ScenarioState → Prop where
  | java {s s' : ScenarioState} {e : HttpEvent}
      (hstep : DeploymentStep tl.java s.java e s'.java)
      (hpython : s'.python = s.python) (hgo : s'.go = s.go) :
      ScenarioStep tl s (.java e) s'
  | python {s s' : ScenarioState} {e : HttpEvent}
      (hstep : DeploymentStep tl.python s.python e s'.python)
      (hjava : s'.java = s.java) (hgo : s'.go = s.go) :
      ScenarioStep tl s (.python e) s'
  | go {s s' : ScenarioState} {e : HttpEvent}
      (hstep : DeploymentStep tl.go s.go e s'.go)
      (hjava : s'.java = s.java) (hpython : s'.python = s.python) :
      ScenarioStep tl s (.go e) s'

/-- 组合初始状态：三个后端均为 `deploymentMechanism` 的初始机制状态。 -/
def scenarioInit (tl : DeploymentTriple) (s : ScenarioState) : Prop :=
  (deploymentMechanism tl.java).init s.java ∧
  (deploymentMechanism tl.python).init s.python ∧
  (deploymentMechanism tl.go).init s.go

/-- 组合初始状态实例（三个空机制状态）。 -/
def initialScenarioState : ScenarioState where
  java := {}
  python := {}
  go := {}

/-- 组合初始状态满足 `scenarioInit`。 -/
theorem initialState_init (tl : DeploymentTriple) :
    scenarioInit tl initialScenarioState :=
  ⟨⟨rfl, rfl, rfl⟩, ⟨rfl, rfl, rfl⟩, ⟨rfl, rfl, rfl⟩⟩

/-! ## 2. 迁移构造器（构造可达性见证用） -/

/-- Java 槽位上的登录步。 -/
theorem scenarioStep_login_java (tl : DeploymentTriple) (s : ScenarioState) :
    ScenarioStep tl s (.java .login)
      { s with java := { s.java with proj := { s.java.proj with authed := true } } } :=
  ScenarioStep.java (DeploymentStep.login s.java) rfl rfl

/-- Python 槽位上的登录步。 -/
theorem scenarioStep_login_python (tl : DeploymentTriple) (s : ScenarioState) :
    ScenarioStep tl s (.python .login)
      { s with python := { s.python with proj := { s.python.proj with authed := true } } } :=
  ScenarioStep.python (DeploymentStep.login s.python) rfl rfl

/-- Go 槽位上的登录步。 -/
theorem scenarioStep_login_go (tl : DeploymentTriple) (s : ScenarioState) :
    ScenarioStep tl s (.go .login)
      { s with go := { s.go with proj := { s.go.proj with authed := true } } } :=
  ScenarioStep.go (DeploymentStep.login s.go) rfl rfl

/-- Java 槽位上的转发步（给定授权与分帧前件）。 -/
theorem scenarioStep_forward_java (tl : DeploymentTriple) (s : ScenarioState)
    (raw : RawRequest)
    (ha : proxyAuthz tl.java s.java (normalize tl.java.proxyPolicy raw) = true)
    (hf : deploymentFraming tl.java raw = FramingVerdict.accept) :
    ScenarioStep tl s (.java (.forward raw))
      { s with java := { s.java with
          proj := { s.java.proj with forwarded := raw :: s.java.proj.forwarded }
          upstream := upstreamOf tl.java raw :: s.java.upstream
          landed := landedOf tl.java raw :: s.java.landed } } :=
  ScenarioStep.java (DeploymentStep.forward s.java raw ha hf) rfl rfl

/-- Python 槽位上的转发步。 -/
theorem scenarioStep_forward_python (tl : DeploymentTriple) (s : ScenarioState)
    (raw : RawRequest)
    (ha : proxyAuthz tl.python s.python (normalize tl.python.proxyPolicy raw) = true)
    (hf : deploymentFraming tl.python raw = FramingVerdict.accept) :
    ScenarioStep tl s (.python (.forward raw))
      { s with python := { s.python with
          proj := { s.python.proj with forwarded := raw :: s.python.proj.forwarded }
          upstream := upstreamOf tl.python raw :: s.python.upstream
          landed := landedOf tl.python raw :: s.python.landed } } :=
  ScenarioStep.python (DeploymentStep.forward s.python raw ha hf) rfl rfl

/-- Go 槽位上的转发步。 -/
theorem scenarioStep_forward_go (tl : DeploymentTriple) (s : ScenarioState)
    (raw : RawRequest)
    (ha : proxyAuthz tl.go s.go (normalize tl.go.proxyPolicy raw) = true)
    (hf : deploymentFraming tl.go raw = FramingVerdict.accept) :
    ScenarioStep tl s (.go (.forward raw))
      { s with go := { s.go with
          proj := { s.go.proj with forwarded := raw :: s.go.proj.forwarded }
          upstream := upstreamOf tl.go raw :: s.go.upstream
          landed := landedOf tl.go raw :: s.go.landed } } :=
  ScenarioStep.go (DeploymentStep.forward s.go raw ha hf) rfl rfl

/-- Java 槽位上的路由步。 -/
theorem scenarioStep_route_java (tl : DeploymentTriple) (s : ScenarioState) (raw : RawRequest)
    (hm : raw ∈ s.java.proj.forwarded) :
    ScenarioStep tl s (.java (.route raw))
      { s with java := { s.java with
          proj := { s.java.proj with
            routes := { raw := raw, view := normalize tl.java.backendPolicy raw }
              :: s.java.proj.routes } } } :=
  ScenarioStep.java (DeploymentStep.route s.java raw hm) rfl rfl

/-- Python 槽位上的路由步。 -/
theorem scenarioStep_route_python (tl : DeploymentTriple) (s : ScenarioState) (raw : RawRequest)
    (hm : raw ∈ s.python.proj.forwarded) :
    ScenarioStep tl s (.python (.route raw))
      { s with python := { s.python with
          proj := { s.python.proj with
            routes := { raw := raw, view := normalize tl.python.backendPolicy raw }
              :: s.python.proj.routes } } } :=
  ScenarioStep.python (DeploymentStep.route s.python raw hm) rfl rfl

/-- Java 槽位上的检查步（每次检查都记录代理视图与授权判定）。 -/
theorem scenarioStep_check_java (tl : DeploymentTriple) (s : ScenarioState) (raw : RawRequest) :
    ScenarioStep tl s (.java (.check raw))
      { s with java := { s.java with
          proj := { s.java.proj with
            checks := { raw := raw
                        view := normalize tl.java.proxyPolicy raw
                        allowed := proxyAuthz tl.java s.java
                          (normalize tl.java.proxyPolicy raw) }
              :: s.java.proj.checks } } } :=
  ScenarioStep.java (DeploymentStep.check s.java raw) rfl rfl

/-- Go 槽位上的缓存读取步（键必须等于部署的缓存键契约）。 -/
theorem scenarioStep_cacheGet_go (tl : DeploymentTriple) (s : ScenarioState)
    (key : String) (raw : RawRequest) (hk : key = deploymentCacheKey tl.go raw) :
    ScenarioStep tl s (.go (.cacheGet key raw))
      { s with go := { s.go with
          proj := { s.go.proj with cacheOps := { key := key, raw := raw } :: s.go.proj.cacheOps } } } :=
  ScenarioStep.go (DeploymentStep.cacheGet s.go key raw hk) rfl rfl

/-! ## 3. 威胁向量 -/

/-- `%61dmin`：一次解码后是 admin。 -/
def rawCaseFold : RawRequest := { target := "/ADMIN/%ef%bc%a1" }

/-- 威胁条目：id/名称/描述/来源/引用 + 攻击谓词。 -/
structure ThreatSpec where
  id : String
  name : String
  description : String
  source : String := ""
  citation : String := ""
  attack : ScenarioState → ScenarioEvent → ScenarioState → Prop

/-- 把威胁条目投影为核心 `ThreatVector`。 -/
def ThreatSpec.toVector (spec : ThreatSpec) : ThreatVector ScenarioState ScenarioEvent where
  id := spec.id
  source := spec.source
  attack := spec.attack

/-- 恶意事件形状提升为攻击步：形状成立且确实是场景迁移。 -/
def attackShape (tl : DeploymentTriple)
    (shape : ScenarioState → ScenarioEvent → ScenarioState → Prop) :
    ScenarioState → ScenarioEvent → ScenarioState → Prop :=
  fun s e s' => shape s e s' ∧ ScenarioStep tl s e s'

/-- 只关心事件的形状（不依赖前后状态）。 -/
def eventShape (shape : ScenarioEvent → Prop) :
    ScenarioState → ScenarioEvent → ScenarioState → Prop :=
  fun _ e _ => shape e

/-- `PD-TV-01` 鉴权绕过：`%61dmin` 在严格 Java 部署上的一次转发尝试。
代理视图在 nginx 侧按 `merge_slashes`/`$uri` 规范化，Tomcat 再解码段；
两者对「受保护前缀」的判定可能不一致，故以转发步作为攻击步。 -/
def specPd01 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-AUTHZ-BYPASS"
  name := "proxy-view authz bypass via percent-encoded admin segment"
  description :=
    "请求 /%61dmin/secret：代理视图未把 %61dmin 解码为 admin（未命中保护前缀），\
     Tomcat 解码后落到 /admin/secret（受保护资源）。攻击步 = 该请求在 Java 后端上的转发。"
  source := "references/open-source-version-matrix.md §13.4 servlet.path-processing"
  citation := "OWASP encoded path variants；Tomcat Servlet §3.5.2"
  attack := attackShape tl (eventShape fun e => e = .java (.forward rawPctEncodedAdmin))

/-- `PD-TV-02` 双重解码：`/%252e%252e/admin` 一次解码成 `%2e%2e`，
再解码成 `..`，穿越到 `/admin`。攻击步 = Go 后端上的转发。 -/
def specPd02 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-DOUBLE-DECODE"
  name := "double decoding traversal via %252e%252e"
  description :=
    "请求 /%252e%252e/admin：一次解码得 %2e%2e，二次解码得 ..，规范化后落到 /admin。\
     攻击步 = 该请求在 Go 后端上的转发（Go 侧一次解码 + path clean）。"
  source := "references/open-source-version-matrix.md §13.4 go.path-clean"
  citation := "OWASP double encoding；Go net/http URL.Path / EscapedPath"
  attack := attackShape tl (eventShape fun e => e = .go (.forward rawDoubleEncodedDotdot))

/-- `PD-TV-03` 路由混淆：Servlet 剥 `;jsessionid`，WSGI 保留分号；
代理 location 匹配视图与后端路由视图错配。攻击步 = Python 后端上的路由步。 -/
def specPd03 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-ROUTE-CONFUSION"
  name := "route confusion via servlet path parameters"
  description :=
    "请求 /admin;jsessionid=abc/secret：Tomcat 剥掉 ;jsessionid 后路由到 /admin，\
     而 WSGI（Django/Werkzeug）保留分号并按整段路由。代理 location 匹配与后端路由\
     视图不一致，导致路由/鉴权错配。攻击步 = Python 后端上的路由步。"
  source := "references/open-source-version-matrix.md §13.7 servlet request-uri parts"
  citation := "Jakarta Servlet 6.1 §3.5.2；PEP 3333 PATH_INFO"
  attack := attackShape tl (eventShape fun e => e = .python (.route rawJsession))

/-- `PD-TV-04` 缓存投毒：`/archive//report` 与 `/archive/report` 后端落点相同，
但原始 target 不同；缓存键取 `$request_uri` 时同一资源多键（或跨用户命中）。
攻击步 = Go 后端上的缓存读取步。 -/
def specPd04 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-CACHE-POISON"
  name := "cache poisoning via raw request-uri cache key"
  description :=
    "请求 /archive//report 与 /archive/report 在合并斜杠后是同一后端资源，但若 \
     CDN/nginx 缓存键取 $request_uri（原始 target），同一资源产生多个键，攻击者可\
     用编码变体污染/绕过缓存。攻击步 = Go 后端上对 /archive//report 的缓存读取。"
  source := "references/open-source-version-matrix.md §13.7 cache key normalization"
  citation := "nginx proxy_cache_key 默认 $scheme$proxy_host$request_uri"
  attack := attackShape tl (eventShape fun e =>
    ∃ key : String, e = .go (.cacheGet key rawCacheA))

/-- `PD-TV-05` 请求走私：CL+TE 冲突请求。代理接受并转发、后端按另一分帧语义
解析（或反之）。攻击步 = Java 后端上的转发尝试。 -/
def specPd05 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-SMUGGLING"
  name := "request smuggling via CL+TE conflict"
  description :=
    "POST /smuggle 同时带 Content-Length: 6 与 Transfer-Encoding: chunked。RFC 9112 \
     §6.3 要求中间件在转发前删除 CL 或拒绝；若代理接受而 Tomcat 拒绝（或反之），\
     两跳按不同分帧语义解析同一字节流。攻击步 = Java 后端上的转发尝试。"
  source := "references/open-source-version-matrix.md §13.7 CL+TE consistency"
  citation := "RFC 9112 §6.3；Tomcat request smuggling 加固"
  attack := attackShape tl (eventShape fun e => e = .java (.forward rawSmuggle))

/-- `PD-TV-06` 大小写/Unicode 折叠：`/ADMIN/%ef%bc%a1`（全角 ａ）。代理与后端
对大小写/Unicode 的折叠语义不同。攻击步 = Java 后端上的检查步。 -/
def specPd06 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-CASE-FOLD"
  name := "case fold / unicode normalization mismatch"
  description :=
    "请求 /ADMIN/%ef%bc%a1（全角 ａ 的 UTF-8 百分号编码）：不同实现对大小写、\
     全角/半角与 Unicode 规范化的折叠语义不同，可能绕过基于前缀的鉴权。\
     攻击步 = Java 后端上的路径检查步。"
  source := "references/open-source-version-matrix.md §13.7 case sensitivity"
  citation := "RFC 3986 §6.2.2.1；Unicode NFKC"
  attack := attackShape tl (eventShape fun e => e = .java (.check rawCaseFold))

/-- `PD-TV-07` 合并斜杠/反斜杠：`//admin/secret` 在 nginx `merge_slashes on`
后是 `/admin/secret`，而后端若不做合并则视为不同资源。攻击步 = Java 后端上的
转发尝试。 -/
def specPd07 (tl : DeploymentTriple) : ThreatSpec where
  id := "TM-PD-MERGED-SLASH"
  name := "merged slash / backslash separator mismatch"
  description :=
    "请求 //admin/secret：nginx merge_slashes on 合并为 /admin/secret，Tomcat 也\
     合并空段；若任一跳不合并（或把反斜杠当分隔符），受保护判定与落点会分离。\
     攻击步 = 该请求在 Java 后端上的转发尝试。"
  source := "references/open-source-version-matrix.md §13.7 slash semantics"
  citation := "nginx ngx_http_parse_complex_uri；Tomcat 空段合并"
  attack := attackShape tl (eventShape fun e => e = .java (.forward rawMergedAdmin))

/-- 视觉变体检查：`rawCaseFold` 的目标不是严格 JSON 字符串可比较的简单路径，
但形状上确为「一次带大小写变体的检查」。 -/
theorem rawCaseFold_target : rawCaseFold.target = "/ADMIN/%ef%bc%a1" := rfl

/-- 威胁条目清单（7 条，对应 §13 的 7 个差异面）。 -/
def specs (tl : DeploymentTriple) : List ThreatSpec :=
  [ specPd01 tl, specPd02 tl, specPd03 tl, specPd04 tl
  , specPd05 tl, specPd06 tl, specPd07 tl ]

/-- 场景威胁模型：把条目清单提升为核心向量列表。 -/
def tm (tl : DeploymentTriple) : List (ThreatVector ScenarioState ScenarioEvent) :=
  (specs tl).map ThreatSpec.toVector

/-! ## 4. 捕获证明（每条威胁都是模型内迁移） -/

theorem captured_pd01 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd01 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd02 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd02 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd03 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd03 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd04 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd04 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd05 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd05 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd06 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd06 tl)) :=
  fun _ _ _ h => h.2

theorem captured_pd07 (tl : DeploymentTriple) :
    Captured (ScenarioStep tl) (ThreatSpec.toVector (specPd07 tl)) :=
  fun _ _ _ h => h.2

/-- 威胁模型覆盖组合场景迁移（逐条 `Captured` 的直接提升）。 -/
theorem captured (tl : DeploymentTriple) :
    ThreatModelCovers (ScenarioStep tl) (tm tl) := by
  intro tv htv
  simp only [tm, specs, List.mem_map, List.mem_cons, List.not_mem_nil, or_false] at htv
  obtain ⟨spec, hspec, rfl⟩ := htv
  rcases hspec with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact captured_pd01 tl
  · exact captured_pd02 tl
  · exact captured_pd03 tl
  · exact captured_pd04 tl
  · exact captured_pd05 tl
  · exact captured_pd06 tl
  · exact captured_pd07 tl

/-- 威胁条目数量。 -/
theorem specs_length (tl : DeploymentTriple) : (specs tl).length = 7 := rfl

/-- 威胁向量数量。 -/
theorem tm_length (tl : DeploymentTriple) : (tm tl).length = 7 := rfl

/-- 威胁模型非空。 -/
theorem tm_nonempty (tl : DeploymentTriple) : (tm tl) ≠ [] := by
  simp [tm, specs]

end SecarchScenarioParserDifferential