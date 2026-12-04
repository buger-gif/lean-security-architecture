import SecarchAdapterHttpProxy.Model

/-!
# SecarchAdapterHttpProxy.Snapshot — 真实部署配置快照

本文件登记 8 份可对照真实 nginx + 后端配置的部署快照：

| 快照 | nginx 侧 | 后端侧 | 是否 `ConfigMatches` |
| --- | --- | --- | --- |
| `strictJava` | `merge_slashes on`、`proxy_pass …$uri` | Tomcat/Servlet 规范化 | 是 |
| `strictPython` | 同上 | Django/WSGI（Werkzeug `merge_slashes`） | 是 |
| `strictGo` | 同上 | Go 1.22 `ServeMux` | 是 |
| `laxBackendDecodes` | `proxy_pass $request_uri`（原样转发） | 双层解码（应用再解一次） | 否 |
| `laxAgreement` | 网关剥离 `;jsessionid` | Django/Werkzeug 保留 `;` | 否 |
| `laxDotSegment` | `$uri` 解析 `..` | 旧应用按原始段字符串路由 | 否 |
| `laxNonIdem` | 一次解码 | 一次解码 | 否（策略非幂等） |
| `laxCacheRaw` | 缓存键 `$request_uri` | 策略对齐 | 是（但缓存键契约失败） |
| `looseFraming` | 不拒绝 CL+TE 冲突 | Tomcat 拒绝 | 是（但帧契约失败） |

`verified := true` 的配置只引用 `references/open-source-version-matrix.md` §13 的
verified 能力行；draft 行清单见 `README.md`「待核实」小节，不进入任何
`modelChecked` 条目或 `requires`。
-/

namespace SecarchAdapterHttpProxy

open SecarchCanonicalization

/-! ## 1. 原始请求样本（真实攻击/差异路径） -/

/-- `/%61dmin/secret`：`%61` = `a`，一次解码后的 admin 路径。 -/
def rawPctEncodedAdmin : RawRequest := { target := "/%61dmin/secret" }

/-- `//admin/secret`：连续斜杠，`merge_slashes on` 后是 `/admin/secret`。 -/
def rawMergedAdmin : RawRequest := { target := "//admin/secret" }

/-- `/%252e%252e/admin`：双重编码的 `..`；一次解码得 `%2e%2e`，两次解码得 `..`。 -/
def rawDoubleEncodedDotdot : RawRequest := { target := "/%252e%252e/admin" }

/-- `/admin;jsessionid=abc/secret`：Servlet 路径参数，剥离后是 `/admin/secret`。 -/
def rawJsession : RawRequest := { target := "/admin;jsessionid=abc/secret" }

/-- `/public/../admin`：点段路径，解析后是 `/admin`。 -/
def rawDotSegment : RawRequest := { target := "/public/../admin" }

/-- `/archive//report` 与 `/archive/report`：后端落点相同、原始 target 不同。 -/
def rawCacheA : RawRequest := { target := "/archive//report" }
def rawCacheB : RawRequest := { target := "/archive/report" }

/-- 非保护静态资源：用于构造「转发过」的可达状态。 -/
def rawStatic : RawRequest := { target := "/static/app.js" }

/-- CL+TE 冲突请求（`http.rfc9112` §6.3 要求中间件在转发前删除 CL 或拒绝）。 -/
def rawSmuggle : RawRequest where
  method := "POST"
  target := "/smuggle"
  headers := [("Content-Length", "6"), ("Transfer-Encoding", "chunked")]
  contentLength := some 6
  transferEncodings := ["chunked"]

/-! ## 2. 对齐配置（nginx + 三种后端） -/

/-- nginx 1.26 + Tomcat 10.1（Jakarta Servlet 6.1）。

nginx：`merge_slashes on`（默认）、`proxy_pass http://tomcat$uri`（转发规范化
后的 `$uri` 而不是 `$request_uri`）；Tomcat：Jakarta Servlet 6.1 §3.5.2 的路径
处理顺序（剥 `;` 路径参数 → 逐段 `%nn` 解码 → 删空段 → 点段解析），
`encodedSolidusHandling=reject`（`http.rfc9112`/Tomcat 10.1 默认，`%2F` 不解码成
分隔符）。能力行：`nginx.uri-normalization`、`nginx.merge-slashes`、
`nginx.proxy-pass-uri`、`servlet.path-processing`、`tomcat.encoded-solidus`
（均 verified）。 -/
def strictJava : Deployment where
  name := "nginx-1.26 + tomcat-10.1 (strictAligned-Java)"
  proxyPolicy := servletPolicy
  backendPolicy := servletPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .java
  source := "references/open-source-version-matrix.md §13: nginx.merge-slashes, nginx.proxy-pass-uri, servlet.path-processing, tomcat.encoded-solidus (verified)"
  verified := true

/-- nginx 1.26 + CPython 3.12 + Django 5.0 / Werkzeug 3.0。

nginx 侧同上；Python 侧由服务器把已解码的路径放进 WSGI `PATH_INFO`
（PEP 3333），Werkzeug 默认 `merge_slashes=True`（连续斜杠 308 合并），
Django `APPEND_SLASH` 不改变已有路径。能力行：`pep3333.path-info`、
`werkzeug.merge-slashes`、`nginx.uri-normalization`、`nginx.merge-slashes`、
`nginx.proxy-pass-uri`（均 verified）。 -/
def strictPython : Deployment where
  name := "nginx-1.26 + cpython-3.12-django-5.0-werkzeug-3.0 (strictAligned-Python)"
  proxyPolicy := wsgiPolicy
  backendPolicy := wsgiPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .python
  source := "references/open-source-version-matrix.md §13: pep3333.path-info, werkzeug.merge-slashes, nginx.uri-normalization (verified)"
  verified := true

/-- nginx 1.26 + Go 1.22 `net/http`。

nginx 侧同上；Go 1.22 `ServeMux` 按段注册（`/admin/` 与 `/admin/{$}` 语义）、
对转义路径逐段 unescape、`%2f` 不被当作分隔符，`path.Clean` 合并 `//` 与
`..`。能力行：`go.servemux-1.22`、`go.url-path`、`go.path-clean`、
`nginx.uri-normalization`、`nginx.merge-slashes`（均 verified）。 -/
def strictGo : Deployment where
  name := "nginx-1.26 + go-1.22-net-http (strictAligned-Go)"
  proxyPolicy := goPolicy
  backendPolicy := goPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .go
  source := "references/open-source-version-matrix.md §13: go.servemux-1.22, go.url-path, go.path-clean, nginx.merge-slashes (verified)"
  verified := true

/-! ## 3. 差分配置（`ConfigMatches` 失败） -/

/-- nginx `proxy_pass $request_uri`（原样转发）+ 后端在路由前再解码一次。

真实对应：nginx 1.26 的 `proxy_pass http://upstream$request_uri` 把原始 target
（含 `%25`）原样交给上游；Go/Python 应用层或 WAF 归一化中间件再做一次
`url.PathUnescape`。于是 `/%252e%252e/admin` 在代理视图里是
`/%2e%2e/admin`（未命中 `/admin` 保护前缀），在后端视图里是 `/admin`
（命中）。能力行：`nginx.uri-vs-request-uri`、`go.url-path`（verified）——
但该配置**违反** §13.7 检查清单「解码边界单一化」。 -/
def laxBackendDecodes : Deployment where
  name := "nginx-1.26-proxy-pass-request-uri + go-1.22-app-double-decode (laxBackendDecodes)"
  proxyPolicy := onePassPolicy
  backendPolicy := depthTwoPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := true
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .go
  source := "references/open-source-version-matrix.md §13: nginx.proxy-pass-uri, nginx.uri-vs-request-uri, go.url-path (verified); §13.7 检查清单（反例）"
  verified := true

/-- 网关先剥离 `;jsessionid`、后端 Django/Werkzeug 保留分号段。

真实对应：部分 WAF/网关把 `;` 路径参数当噪音剥掉后再做前缀鉴权
（`/admin;jsessionid=…` → `/admin`），而 PEP 3333 的 `PATH_INFO` 原样
包含分号（Django/Werkzeug 不解释 `;`），于是「鉴权看 `/admin`、后端落点
`/admin;jsessionid=…`」。能力行：`servlet.path-processing`、
`pep3333.path-info`（verified，二者对 `;` 的语义不同正是差异来源）。 -/
def laxAgreement : Deployment where
  name := "gateway-strip-jsessionid + django-5.0-keep-semicolon (laxAgreement)"
  proxyPolicy := servletPolicy
  backendPolicy := wsgiPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .python
  source := "references/open-source-version-matrix.md §13: servlet.path-processing, pep3333.path-info (verified)"
  verified := true

/-- nginx 在 `$uri` 里解析 `..`，旧 WSGI 应用按未解析的原始段路由。

真实对应：nginx `location /admin/` 用规范化 `$uri` 做前缀鉴权；后端是只做
字符串前缀匹配、不做点段解析的旧应用（例如手写 `PATH_INFO.startswith`），
`/public/../admin` 在代理侧是 `/admin`（受保护），在后端侧仍是
`/public/../admin`（不落 admin）。能力行：`nginx.uri-normalization`、
`uri.rfc3986`（verified）。 -/
def laxDotSegment : Deployment where
  name := "nginx-uri-dot-segment + legacy-wsgi-no-dot-resolution (laxDotSegment)"
  proxyPolicy := wsgiPolicy
  backendPolicy := noDotPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .python
  source := "references/open-source-version-matrix.md §13: nginx.uri-normalization, uri.rfc3986 (verified)"
  verified := true

/-- 两侧都只做一次字节级 `%XX` 解码（没有把解码结果再规范化的闭包）。

真实对应：nginx `$uri` 只解码一次（`%252e%252e` → `%2e%2e`），后端框架
也只解码一次；对 `%252e%252e` 连用两次解码会得到不同的视图，因此该实现
**不是幂等规范化**。理论包要求策略幂等（`IdempotentPolicy`），此配置证明
「即使两侧策略一致，非幂等解码仍会造成双重解码差异」。能力行：
`uri.rfc3986`（percent-decoding 语义）、`nginx.uri-normalization`（verified）。 -/
def laxNonIdem : Deployment where
  name := "nginx-one-pass-decode + app-one-pass-decode (laxNonIdem)"
  proxyPolicy := nonIdemDecodePolicy
  backendPolicy := nonIdemDecodePolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .python
  source := "references/open-source-version-matrix.md §13: uri.rfc3986, nginx.uri-normalization (verified)"
  verified := true

/-! ## 4. 契约单侧失败配置（`ConfigMatches` 成立但机制契约失败） -/

/-- nginx `proxy_cache_key …$request_uri`（原始 target）+ 规范化内容。

真实对应：`proxy_cache_key "$scheme$request_method$host$request_uri";` 让
`/archive//report` 与 `/archive/report` 产生两个缓存键，但 `proxy_cache`
存取的是规范化后的 `$uri` 内容，于是同一后端资源被缓存两次。能力行：
`nginx.uri-vs-request-uri`、`nginx.uri-normalization`（verified）。 -/
def laxCacheRaw : Deployment where
  name := "nginx-cache-key-request-uri + wsgi-normalized-content (laxCacheRaw)"
  proxyPolicy := wsgiPolicy
  backendPolicy := wsgiPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .rawTarget
  proxyFramingMode := .rejectConflict
  backendFramingMode := .rejectConflict
  backendKind := .python
  source := "references/open-source-version-matrix.md §13: nginx.uri-vs-request-uri, nginx.uri-normalization (verified)"
  verified := true

/-- 代理接受 CL+TE 冲突并原样转发，后端 Tomcat 按 TE 解析。

真实对应：RFC 9112 §6.3 要求中间件在转发前删除 `Content-Length` 或拒绝
冲突请求；老配置（`proxy_request_buffering off` + 未做冲突校验）可能把
两侧都带的请求转发给上游，上游按 `Transfer-Encoding` 重新分帧，形成
请求走私的差异。能力行：`http.rfc9112`（§6.3）、`http.rfc9110`（verified）。 -/
def looseFraming : Deployment where
  name := "nginx-accept-cl-te + tomcat-reject-cl-te (looseFraming)"
  proxyPolicy := wsgiPolicy
  backendPolicy := wsgiPolicy
  protectedPrefixes := [["admin"]]
  proxyPassRaw := false
  cacheKeyMode := .proxyView
  proxyFramingMode := .acceptConflict
  backendFramingMode := .rejectConflict
  backendKind := .java
  source := "references/open-source-version-matrix.md §13: http.rfc9112 §6.3, http.rfc9110 (verified)"
  verified := true

/-! ## 5. 快照基础引理 -/

theorem strictJava_framing : strictJava.proxyFramingMode = .rejectConflict := rfl
theorem strictJava_cache : strictJava.cacheKeyMode = .proxyView := rfl
theorem strictPython_framing : strictPython.proxyFramingMode = .rejectConflict := rfl
theorem strictPython_cache : strictPython.cacheKeyMode = .proxyView := rfl
theorem strictGo_framing : strictGo.proxyFramingMode = .rejectConflict := rfl
theorem strictGo_cache : strictGo.cacheKeyMode = .proxyView := rfl
theorem laxBackendDecodes_raw : laxBackendDecodes.proxyPassRaw = true := rfl
theorem laxCacheRaw_mode : laxCacheRaw.cacheKeyMode = .rawTarget := rfl

/-- 走私快照的代理侧对 CL+TE 冲突给出 `accept`（后端侧为 `reject`）。 -/
theorem looseFraming_accepts_conflict :
    deploymentFraming looseFraming rawSmuggle = FramingVerdict.accept := by
  decide

/-- 走私快照的后端侧对同一请求给出 `reject`，即「一侧接受、一侧拒绝」。 -/
theorem looseFraming_backend_rejects :
    backendFraming looseFraming rawSmuggle = FramingVerdict.reject := by
  decide

/-- 对齐快照的代理侧对 CL+TE 冲突给出 `reject`。 -/
theorem strictJava_rejects_conflict :
    deploymentFraming strictJava rawSmuggle = FramingVerdict.reject := by
  decide

end SecarchAdapterHttpProxy
