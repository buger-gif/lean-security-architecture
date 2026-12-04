/-
  Pack：包元数据与条目清单（SPEC §6 / §9）。

条目分两类：

* 3 条 `config-matches` 条目：声明 nginx + Tomcat / nginx + Django / nginx + Go
  三份严格对齐快照的 `ConfigMatches` 证明（`ConfigMatches.lean`）；
* 6 条实例化条目：每条引用 `Theorems.lean` 中一条
  `canonicalization_<name>_instantiated`，`premises` 把 `hMech` / `hCfg` /
  `hCover` 映射到 `Assumptions.lean` 的前提 id。

所有条目 `status = .modelChecked`、`confidence = .verified`、
`evidenceSubject = some .model`：定理已在 `lake build` 中机器检查，证明的是**模型**
（nginx 视图 / 后端视图 / 转发 / 缓存键 / 帧判定的抽象迁移系统），不是真实 nginx /
Tomcat / CPython / Go 二进制（见 `excludes` 与 `README.md`「模型外内容」）。
-/
import SecarchAdapterHttpProxy.Standard
import SecarchAdapterHttpProxy.Theorems
import SecarchAdapterHttpProxy.Assumptions
import SecarchAdapterHttpProxy.Compat

namespace SecarchAdapterHttpProxy

/-! ## 1. 包元数据 -/

/-- 适配器包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-httpproxy"
    title := "Secarch Adapter — HTTP Reverse Proxy (nginx + Java / Python / Go Backends)"
    version := "0.1.0"
    categories := ["proxy", "runtime", "request-routing"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "真实 nginx / Tomcat / CPython / Go 的源码缺陷与解析器实现 bug 不在模型内：本包只证明抽象部署模型，不证明具体版本无 CVE"
      , "完整 RFC 3986 / RFC 9110 / RFC 9112 产生式不在模型内：URI 文法、请求行文法、消息语法只抽象为 target 字符串与视图"
      , "TLS / HTTP/2 / HTTP/3 帧与多路复用不在模型内：分帧只建模 CL/TE 冲突（RFC 9112 §6.3）"
      , "配置漂移与人工改配不在模型内：本包证明的是快照中列出的配置键与版本，线上漂移需靠配置审计（README 已给检查项）"
      , "应用层业务鉴权、会话管理、数据库授权不在模型内：只建模「受保护前缀」这一路径级鉴权边界"
      , "MechanismCorrect 的转移前提不在本包证明：机制契约由 Model.lean 的 reference 机制证明，真实部署的转移一致性是登记前提（A-MECH-http-proxy）"
      , "性能、超时、连接复用与限流不在模型内" ] }

/-! ## 2. 快照配置项（configs 字段） -/

/-- nginx 侧严格对齐配置（对应 `strictJava` / `strictPython` / `strictGo`）。 -/
def nginxStrictConfigItems : List ConfigItem :=
  [ { key := "merge_slashes"
      value := "on"
      source := "nginx docs: ngx_http_core_module merge_slashes"
      check := "nginx -T | grep -E 'merge_slashes\\s+on'; 默认 on，显式写出" }
  , { key := "location.match"
      value := "对规范化后的 URI 做前缀匹配；鉴权判定与路由共用同一视图"
      source := "nginx docs: location / $uri"
      check := "审计：鉴权 location 与 proxy_pass location 前缀一致性" }
  , { key := "proxy_pass.uri"
      value := "proxy_pass http://backend$uri;（传规范化视图，不传原始 $request_uri）"
      source := "nginx docs: proxy_pass，1.1.12 起的 URI 替换语义"
      check := "nginx -T | grep proxy_pass；确认不带变量 $request_uri" } ]

/-- Java 后端配置（Tomcat / Jakarta Servlet）。 -/
def tomcatStrictConfigItems : List ConfigItem :=
  [ { key := "encodedSolidusHandling"
      value := "reject"
      source := "Tomcat 10.1 http.html：%2F 编码斜杠默认拒绝（400）"
      check := "conf/server.xml Connector 属性；grep encodedSolidusHandling" }
  , { key := "path-processing"
      value := "Servlet §3.5.2：去 path parameters、逐段解码、删空段、消 dot-segment"
      source := "Jakarta Servlet 6.1 §3.5.2"
      check := "回归矩阵：/%61dmin、//admin、/admin/..、/admin;jsessionid" } ]

/-- Python 后端配置（WSGI / Django / Werkzeug）。 -/
def pythonStrictConfigItems : List ConfigItem :=
  [ { key := "merge_slashes"
      value := "Werkzeug 默认 True（308 合并连续斜杠）"
      source := "Werkzeug routing: merge_slashes ≥ 1.0"
      check := "app.url_map.merge_slashes；回归 /archive//report" }
  , { key := "SCRIPT_NAME/PATH_INFO"
      value := "按 PEP 3333 原样传递，不在中间件层重复解码"
      source := "PEP 3333"
      check := "审计 WSGI environ 的 PATH_INFO 是否被二次 unquote" } ]

/-- Go 后端配置（Go 1.22 `net/http`）。 -/
def goStrictConfigItems : List ConfigItem :=
  [ { key := "ServeMux.patterns"
      value := "Go 1.22 方法/通配符模式；按段 unescape；path.Clean 语义"
      source := "Go 1.22 release notes: net/http ServeMux"
      check := "go version ≥ 1.22；回归 //admin、/%61dmin、/a/%2e%2e/admin" }
  , { key := "URL.Path"
      value := "使用 URL.Path（已解码）；路由比较不要用 EscapedPath"
      source := "Go docs: net/url URL.Path"
      check := "代码审计：ServeMux 前是否有二次 PathUnescape" } ]

/-! ## 3. 条目清单 -/

/-- 包条目清单：3 条 config-matches + 6 条理论定理实例化。 -/
def entries : List Entry :=
  [ { id := "adapter.httpproxy-strict-java-config-matches"
      theoremName := "SecarchAdapterHttpProxy.strictJavaConfigMatches"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "nginx + Tomcat 严格对齐快照匹配：merge_slashes on、location 与鉴权共用规范化视图、\
         proxy_pass 传规范化视图，后端 Servlet §3.5.2 走同一策略；strictJavaConfigMatches \
         证明 deploymentMechanism strictJava 与 strictJava.toTheory 满足 \
         SecarchCanonicalization.ConfigMatches（policy_agreed / policy_idempotent / \
         protectedPrefixes 非空且良构 / 初始投影为空）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent, httpSpecComponent]
      configs := nginxStrictConfigItems
      premises :=
        [ { premiseId := "A-CFG-http-proxy", binder := "strictJavaConfigMatches" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.strictJava_config_matches_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxBackendDecodes_not_matches"]
      source := "SecarchAdapterHttpProxy/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-strict-python-config-matches"
      theoremName := "SecarchAdapterHttpProxy.strictPythonConfigMatches"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "nginx + Django/Werkzeug 严格对齐快照匹配：merge_slashes on、proxy_pass 传规范化视图，\
         后端 WSGI/Werkzeug 走同一路径规范化；strictPythonConfigMatches 证明 \
         deploymentMechanism strictPython 与 strictPython.toTheory 满足 ConfigMatches。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-http-proxy", "A-VER-nginx", "A-VER-cpython"]
      tcb := ["lean-4.36.0-kernel", "nginx", "cpython-wsgi"]
      components := [nginxComponent, cpythonComponent, httpSpecComponent]
      configs := pythonStrictConfigItems
      premises :=
        [ { premiseId := "A-CFG-http-proxy", binder := "strictPythonConfigMatches" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.strictPython_config_matches_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxAgreement_not_matches"]
      source := "SecarchAdapterHttpProxy/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-strict-go-config-matches"
      theoremName := "SecarchAdapterHttpProxy.strictGoConfigMatches"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "nginx + Go 1.22 严格对齐快照匹配：merge_slashes on、proxy_pass 传规范化视图，\
         后端 ServeMux 按段 unescape；strictGoConfigMatches 证明 \
         deploymentMechanism strictGo 与 strictGo.toTheory 满足 ConfigMatches。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-http-proxy", "A-VER-nginx", "A-VER-go"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-net-http"]
      components := [nginxComponent, goComponent, httpSpecComponent]
      configs := goStrictConfigItems
      premises :=
        [ { premiseId := "A-CFG-http-proxy", binder := "strictGoConfigMatches" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.strictGo_config_matches_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxDotSegment_not_matches"]
      source := "SecarchAdapterHttpProxy/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-idempotent"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_idempotent_instantiated"
      layer := "adapter"
      category := "canonicalization"
      statement :=
        "规范化幂等实例化：在 hMech（A-MECH-http-proxy）与 hCover（A-TM-http-proxy）下，\
         strictJava 部署对威胁模型内全部攻击向量，任何可达状态都满足 \
         SecarchCanonicalization.NormalizeIdempotent——代理视图再次规范化不变。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.canonicalization_idempotent_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxNonIdem_idempotent_fails"]
      threatModel := ["http.double-decode-nonidempotent"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "nginx.merge-slashes"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-canonical-agreement"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_canonical_agreement_instantiated"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "视图一致实例化：在 hMech 与 hCover 下，strictJava 部署中受保护代理视图的资源 id \
         与后端视图一致——SecarchCanonicalization.CanonicalAgreement 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx",
        "A-VER-tomcat"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy :=
        some "SecarchAdapterHttpProxy.canonicalization_canonical_agreement_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxAgreement_agreement_fails"]
      threatModel := ["http.path-parameter-semicolon"]
      requires := ["uri.rfc3986", "servlet.path-processing", "nginx.uri-normalization"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-no-differential-bypass"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_no_differential_bypass_instantiated"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "无差分包绕过实例化：在 hMech 与 hCover 下，strictJava 部署中被转发的原始请求若在后端\
         视图上受保护，则其代理视图也受保护且资源 id 一致——\
         SecarchCanonicalization.NoDifferentialBypass 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx",
        "A-VER-tomcat"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy :=
        some "SecarchAdapterHttpProxy.canonicalization_no_differential_bypass_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxBackendDecodes_differential_fails"]
      threatModel := ["http.encoded-dotdot-decoding", "http.encoded-percent-double-decode"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "nginx.proxy-pass-uri",
        "servlet.path-processing"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-no-route-confusion"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_no_route_confusion_instantiated"
      layer := "adapter"
      category := "request-routing"
      statement :=
        "无路由混淆实例化：在 hMech 与 hCover 下，strictJava 部署中任何已路由记录的后端视图\
         资源 id 都等于代理视图资源 id——SecarchCanonicalization.NoRouteConfusion 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx",
        "A-VER-tomcat"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.canonicalization_no_route_confusion_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxDotSegment_route_confusion_fails"]
      threatModel := ["http.dot-segment-route-confusion"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "nginx.merge-slashes",
        "servlet.path-processing"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-no-cache-confusion"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_no_cache_confusion_instantiated"
      layer := "adapter"
      category := "cache"
      statement :=
        "无缓存投毒实例化：在 hMech 与 hCover 下，strictJava 部署中两个缓存键对应的后端视图\
         不同时，缓存键必不同——等价地，同一后端资源的缓存键唯一，\
         SecarchCanonicalization.NoCacheConfusion 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx",
        "A-VER-cpython"]
      tcb := ["lean-4.36.0-kernel", "nginx", "cpython-wsgi"]
      components := [nginxComponent, cpythonComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.canonicalization_no_cache_confusion_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.laxCacheRaw_cache_confusion_fails"]
      threatModel := ["http.cache-key-differential"]
      requires := ["http.rfc9110", "nginx.merge-slashes", "nginx.uri-vs-request-uri",
        "werkzeug.merge-slashes"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.httpproxy-no-smuggling"
      theoremName := "SecarchAdapterHttpProxy.canonicalization_no_smuggling_instantiated"
      layer := "adapter"
      category := "http-semantics"
      statement :=
        "无请求走私实例化：在 hMech 与 hCover 下，strictJava 部署中任何被转发的请求都不满足 \
         FramingConflict（Content-Length 与 Transfer-Encoding 不同时出现），\
         SecarchCanonicalization.NoSmuggling 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-TM-http-proxy", "A-VER-nginx"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, httpSpecComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-TM-http-proxy", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterHttpProxy.canonicalization_no_smuggling_satisfiable"
      discriminates := ["SecarchAdapterHttpProxy.looseFraming_smuggling_fails"]
      threatModel := ["http.cl-te-conflict"]
      requires := ["http.rfc9112", "nginx.uri-normalization"]
      source := "SecarchAdapterHttpProxy/Theorems.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按层过滤条目。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

/-- 条目数自检：9 条 = 3 条 config-matches + 6 条实例化。 -/
theorem entries_count : entries.length = 9 := rfl

end SecarchAdapterHttpProxy