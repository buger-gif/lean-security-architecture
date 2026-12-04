/-
  Compat：nginx + Java / Python / Go 后端的版本门槛与三态裁决。

本文件把 `references/open-source-version-matrix.md` §13 中 **verified** 的
能力行登记为 `SecarchCore.Capability`，并给出：

1. 整体裁决的适用性定理（全部探测通过 → `applicable`）；
2. 单项缺失时的降级定理（`degraded`，有公开降级路径）；
3. 硬门槛缺失时的阻断定理（`noGo`，引用 `SecarchCore.noGo_of_mem`）。

**只使用 verified 行**：draft 行（`tomcat.path-params`、`wsgi.path-decoding`、
`django.encoded-slash` 等）不出现在本文件，只在 README「待核实」一节登记。
-/
import SecarchAdapterHttpProxy.Assumptions
import SecarchCore.Compat

namespace SecarchAdapterHttpProxy

open SecarchCore

/-! ## 1. 能力行（全部引用矩阵 §13 verified 行） -/

/-- URI 通用语法（RFC 3986）：路径段与百分号编码的语义基础。 -/
def capUriRfc3986 : Capability where
  id := "uri.rfc3986"
  component := "http-spec"
  minVersion := "STD 66 / RFC 3986 (2005)"
  check := "文档审查：部署链路各跳对 path segment 与 pct-encoded 的处理符合 RFC 3986 §3.3"
  fallback := "none"
  blocked := true
  note := "verified（版本矩阵 §13）https://www.rfc-editor.org/rfc/rfc3986"

/-- HTTP 语义（RFC 9110）：URI、方法与缓存语义。 -/
def capHttpRfc9110 : Capability where
  id := "http.rfc9110"
  component := "http-spec"
  minVersion := "RFC 9110 (2022-06)"
  check := "文档审查：缓存键、目标 URI 与请求语义按 RFC 9110 建模"
  fallback := "none"
  blocked := true
  note := "verified（版本矩阵 §13）https://www.rfc-editor.org/rfc/rfc9110"

/-- HTTP/1.1 分帧（RFC 9112 §6.3）：Transfer-Encoding 与 Content-Length 冲突。 -/
def capHttpRfc9112 : Capability where
  id := "http.rfc9112"
  component := "http-spec"
  minVersion := "RFC 9112 (2022-06)"
  check := "抓包/配置审查：中间件对 CL+TE 冲突做 reject 或转发前删除 Content-Length"
  fallback := "none"
  blocked := true
  note := "verified（版本矩阵 §13）https://www.rfc-editor.org/rfc/rfc9112"

/-- nginx URI 归一化顺序：先解码 `%XX`、再解析点段、再合并斜杠。 -/
def capNginxUriNormalization : Capability where
  id := "nginx.uri-normalization"
  component := "nginx"
  minVersion := "1.26.x（相关行为 1.1.12 起稳定）"
  check := "nginx -T 中确认 location 匹配使用规范化 $uri；文档核对 nginx ngx_http_core_module"
  fallback := "若关闭归一化，需在应用侧复制同一套解码/点段/斜杠规则（不建议）"
  blocked := true
  note := "verified（版本矩阵 §13）https://nginx.org/en/docs/http/ngx_http_core_module.html"

/-- nginx `merge_slashes`：默认 on，合并相邻斜杠。 -/
def capNginxMergeSlashes : Capability where
  id := "nginx.merge-slashes"
  component := "nginx"
  minVersion := "1.26.x（默认 on）"
  check := "nginx -T | grep merge_slashes；默认 on 时为生效"
  fallback := "若显式 off，前缀/正则 location 匹配会被破坏，必须改为精确匹配或应用侧归一化"
  blocked := false
  note := "verified（版本矩阵 §13）https://nginx.org/en/docs/http/ngx_http_core_module.html#merge_slashes"

/-- nginx `proxy_pass` 的 URI 替换语义（带 URI 替换前缀；不带 URI 传递规范化 URI）。 -/
def capNginxProxyPassUri : Capability where
  id := "nginx.proxy-pass-uri"
  component := "nginx"
  minVersion := "1.26.x（语义 1.1.12 起明确）"
  check := "nginx -T 核对 proxy_pass 是否带 URI、是否使用 $request_uri/$uri 变量"
  fallback := "正则/命名 location 下必须不带 URI；使用变量时按 as-is 语义重新评估"
  blocked := true
  note := "verified（版本矩阵 §13）https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_pass"

/-- nginx `$uri` 与 `$request_uri` 的区别：规范化视图 vs 原始字节串。 -/
def capNginxUriVsRequestUri : Capability where
  id := "nginx.uri-vs-request-uri"
  component := "nginx"
  minVersion := "1.26.x"
  check := "配置审查：鉴权/缓存键使用 $uri 还是 $request_uri，二者是否混用"
  fallback := "混用时以最保守视图（规范化 $uri）统一鉴权与缓存键"
  blocked := false
  note := "verified（版本矩阵 §13）https://nginx.org/en/docs/http/ngx_http_core_module.html#var_uri"

/-- Servlet 6.1 §3.5.2 路径处理：剥 path parameters、逐段解码、删空段、点段。 -/
def capServletPathProcessing : Capability where
  id := "servlet.path-processing"
  component := "tomcat"
  minVersion := "10.1.x（Jakarta Servlet 6.1）"
  check := "文档/版本核对：Servlet 6.1 §3.5.2 路径处理与 §3.5.3 示例"
  fallback := "若容器实现偏离规范，需在应用侧做同样的路径归一化"
  blocked := true
  note := "verified（版本矩阵 §13）https://jakarta.ee/specifications/servlet/6.1/"

/-- Tomcat `encodedSolidusHandling=reject`：`%2F` 默认拒绝（400）。 -/
def capTomcatEncodedSolidus : Capability where
  id := "tomcat.encoded-solidus"
  component := "tomcat"
  minVersion := "10.1.x（默认 reject）"
  check := "server.xml Connector 属性 encodedSolidusHandling；默认 reject"
  fallback := "decode / passthrough 模式会改变 `%2F` 落点，必须与代理侧对齐后重新评估"
  blocked := false
  note := "verified（版本矩阵 §13）https://tomcat.apache.org/tomcat-10.1-doc/config/http.html"

/-- Spring `PathPatternParser`：5.0 引入的按段路径匹配。 -/
def capSpringPathPattern : Capability where
  id := "spring.pathpattern"
  component := "spring"
  minVersion := "5.0（Spring Boot 2.6 起 MVC 默认）"
  check := "版本核对：Spring Framework ≥5.0 / Boot ≥2.6；安全过滤器是否也使用 PathPattern"
  fallback := "旧 AntPathMatcher 与 PathPattern 语义不同，需确认鉴权与路由使用同一匹配器"
  blocked := false
  note := "verified（版本矩阵 §13）https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-servlet/handlermapping-path.html"

/-- PEP 3333 `PATH_INFO` / `SCRIPT_NAME`：WSGI 服务器传入的已解码路径。 -/
def capPep3333PathInfo : Capability where
  id := "pep3333.path-info"
  component := "cpython"
  minVersion := "PEP 3333 (2010)"
  check := "中间件/Werkzeug 版本核对：PATH_INFO 为服务器已解码路径，raw 形式走 REQUEST_URI"
  fallback := "应用若自行解码 PATH_INFO 或使用 REQUEST_URI，会与代理视图分叉"
  blocked := true
  note := "verified（版本矩阵 §13）https://peps.python.org/pep-3333/"

/-- Werkzeug `merge_slashes=True`：连续斜杠 308 合并（≥1.0 默认）。 -/
def capWerkzeugMergeSlashes : Capability where
  id := "werkzeug.merge-slashes"
  component := "werkzeug"
  minVersion := "1.0（默认 True）"
  check := "werkzeug 版本核对：merge_slashes 配置；默认 True"
  fallback := "显式关闭时，后端视图与 nginx 合并斜杠后的视图可能不一致"
  blocked := false
  note := "verified（版本矩阵 §13）https://werkzeug.palletsprojects.com/en/stable/routing/"

/-- Go 1.22 `ServeMux`：方法/通配符路由、按段 unescape、`%2f` 不作分隔符。 -/
def capGoServeMux122 : Capability where
  id := "go.servemux-1.22"
  component := "go"
  minVersion := "1.22"
  check := "go version；确认未设置 GODEBUG=httpmuxgo121=1"
  fallback := "旧 ServeMux 的路径清理/转义语义不同，需要重新评估路由混淆"
  blocked := true
  note := "verified（版本矩阵 §13）https://go.dev/doc/go1.22#net_http"

/-- Go `net/url`：`URL.Path` 已解码，`%2f` 与分隔符的区别由 EscapedPath 保留。 -/
def capGoUrlPath : Capability where
  id := "go.url-path"
  component := "go"
  minVersion := "1.22"
  check := "代码审查：路由/鉴权基于 URL.Path；不要对 Path 再次 Unescape，需要原始形式时用 EscapedPath/RawPath"
  fallback := "二次解码会引入 %252e%252e 类差分，需改为单次解码 + EscapedPath"
  blocked := false
  note := "verified（版本矩阵 §13）https://pkg.go.dev/net/url#URL"

/-- Go `path.Clean`：合并斜杠、消解 `.` / `..`（词法层面）。 -/
def capGoPathClean : Capability where
  id := "go.path-clean"
  component := "go"
  minVersion := "1.22"
  check := "代码审查：进入 ServeMux 前的路径清理路径与代理侧一致"
  fallback := "自行实现清理逻辑时必须与 path.Clean 语义对齐，否则出现路由混淆"
  blocked := false
  note := "verified（版本矩阵 §13）https://pkg.go.dev/path#Clean"

/-- 本包登记的全部能力行（15 条，全部来自矩阵 §13 verified 行）。 -/
def capabilities : List Capability :=
  [capUriRfc3986, capHttpRfc9110, capHttpRfc9112, capNginxUriNormalization,
   capNginxMergeSlashes, capNginxProxyPassUri, capNginxUriVsRequestUri,
   capServletPathProcessing, capTomcatEncodedSolidus, capSpringPathPattern,
   capPep3333PathInfo, capWerkzeugMergeSlashes, capGoServeMux122, capGoUrlPath,
   capGoPathClean]

/-- 能力行数量自检：15 条。 -/
theorem capabilities_count : capabilities.length = 15 := rfl

/-- 能力 id 列表（供 Pack 条目 `requires` 引用）。 -/
def capabilityIds : List String := capabilities.map (fun c => c.id)

/-- 能力 id 数量自检。 -/
theorem capabilityIds_count : capabilityIds.length = 15 := rfl

/-! ## 2. 三态裁决定理 -/

/-- 全部探测通过时，十五项能力整体裁决为 `applicable`（严格对齐部署的前置条件）。 -/
theorem capabilities_applicable :
    SecarchCore.overall capabilities (fun _ => true) = SecarchCore.Verdict.applicable := by
  decide

/-- 非阻断能力缺失时整体裁决为 `degraded`：此处以 nginx `merge_slashes` 与
Werkzeug `merge_slashes` 两条非阻断行为例。 -/
theorem capabilities_degraded_when_merge_slashes_missing :
    SecarchCore.overall [capNginxMergeSlashes, capWerkzeugMergeSlashes]
        (fun _ => false) = SecarchCore.Verdict.degraded := by
  decide

/-- 硬门槛缺失时整体裁决为 `noGo`：分帧规范（RFC 9112）缺失必须阻断。 -/
theorem capabilities_noGo_when_framing_missing :
    SecarchCore.overall [capHttpRfc9112, capNginxMergeSlashes]
        (fun _ => false) = SecarchCore.Verdict.noGo := by
  apply SecarchCore.noGo_of_mem (c := capHttpRfc9112)
  · simp
  · decide

/-- `applicable` 是 `Verdict.and` 的左单位（复用 core 引理）。 -/
theorem applicable_and (v : SecarchCore.Verdict) :
    SecarchCore.Verdict.and SecarchCore.Verdict.applicable v = v :=
  SecarchCore.applicable_and v

/-! ## 3. 硬门槛清单 -/

/-- 严格对齐部署必须满足的硬门槛：URI 语法、HTTP 语义与分帧、nginx 归一化与
`proxy_pass`、Servlet 路径处理、PEP 3333、Go 1.22 ServeMux。 -/
def hardRequirements : List Capability :=
  [capUriRfc3986, capHttpRfc9110, capHttpRfc9112, capNginxUriNormalization,
   capNginxProxyPassUri, capServletPathProcessing, capPep3333PathInfo, capGoServeMux122]

/-- 硬门槛清单数量：8 条。 -/
theorem hardRequirements_count : hardRequirements.length = 8 := rfl

/-- 硬门槛全部探测通过时整体为 `applicable`。 -/
theorem hardRequirements_applicable :
    SecarchCore.overall hardRequirements (fun _ => true) = SecarchCore.Verdict.applicable := by
  decide

/-- 任一硬门槛缺失即整体 `noGo`（经由 `SecarchCore.noGo_of_mem`）。 -/
theorem hardRequirement_missing_noGo (c : Capability) (hmem : c ∈ hardRequirements)
    (hblocked : c.blocked = true) :
    SecarchCore.overall hardRequirements (fun id => !(id == c.id)) = SecarchCore.Verdict.noGo := by
  apply SecarchCore.noGo_of_mem (c := c) hmem
  simp [Capability.verdict, hblocked]

end SecarchAdapterHttpProxy