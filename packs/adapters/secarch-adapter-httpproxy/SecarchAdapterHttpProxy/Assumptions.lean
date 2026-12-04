/-
  前提账本（Assumptions）：nginx 反向代理 + Java / Python / Go 后端的
  部署模型之外、但结论所依赖的每一件事实都在这里登记。

  `.mechanism` / `.config` / `.hypothesis` 三类前提由 Lean 定理证明或作为
  定理入参出现；`.version` 前提引用 `references/open-source-version-matrix.md`
  §13 的 **verified** 能力行；`.tcb` 与 `.primitiveAssumption` 记录信任基与
  模型化假设。每条前提都有 owner、证据、有效期与「失效后果」（ifFalse）。
-/
import SecarchAdapterHttpProxy.Model

namespace SecarchAdapterHttpProxy

open SecarchCore

set_option maxRecDepth 10000

/-! ## 1. 组件清单 -/

/-- nginx：代理侧归一化与转发语义。 -/
def nginxComponent : Component where
  name := "nginx"
  spec := "nginx 1.26 stable；ngx_http_rewrite/openresty 系不涉及；location 匹配与 proxy_pass URI 语义"
  upstream := "https://nginx.org/en/docs/http/ngx_http_core_module.html"
  version := "1.26.2"
  commit := ""
  license := "BSD-2-Clause"

/-- Java 后端：Tomcat + Jakarta Servlet 路径处理。 -/
def tomcatComponent : Component where
  name := "Apache Tomcat / Jakarta Servlet"
  spec := "Jakarta Servlet 6.1 §3.5.2 路径处理；Tomcat 10.1 encodedSolidusHandling=reject"
  upstream := "https://jakarta.ee/specifications/servlet/6.1/"
  version := "10.1.x"
  commit := ""
  license := "Apache-2.0"

/-- Python 后端：CPython + WSGI + Django / Werkzeug。 -/
def cpythonComponent : Component where
  name := "CPython / WSGI / Django / Werkzeug"
  spec := "PEP 3333（SCRIPT_NAME / PATH_INFO）；Django 5.0 URLconf；Werkzeug 3.0 merge_slashes"
  upstream := "https://peps.python.org/pep-3333/"
  version := "3.12 / 5.0 / 3.0"
  commit := ""
  license := "PSF-2.0 / BSD-3-Clause"

/-- Go 后端：Go 1.22 `net/http` / `ServeMux`。 -/
def goComponent : Component where
  name := "Go net/http"
  spec := "Go 1.22 ServeMux 方法与通配符路由；按段 unescape；path.Clean 语义"
  upstream := "https://go.dev/doc/go1.22"
  version := "1.22"
  commit := ""
  license := "BSD-3-Clause"

/-- HTTP 规范：RFC 9110 / 9112 的分帧与 URI 语义。 -/
def httpSpecComponent : Component where
  name := "HTTP 语义与分帧（RFC 9110 / RFC 9112）"
  spec := "RFC 9110 §4 URI 语义；RFC 9112 §6.3 Transfer-Encoding 与 Content-Length 冲突"
  upstream := "https://www.rfc-editor.org/rfc/rfc9112"
  version := "2022-06"
  commit := ""
  license := "IETF Trust"

/-! ## 2. 前提账本 -/

/-- 本包全部前提。`A-MECH` / `A-CFG` / `A-TM` 对应三条定理入参，
`A-VER-*` 是版本前提，`A-TCB` 是信任基，`A-COVER` 是覆盖性假设。 -/
def premises : List Premise :=
  [
    { id := "A-MECH-http-proxy"
      kind := .mechanism
      statement :=
        "deploymentMechanism 的 13 条机制契约由 Model.lean 证明：代理/后端视图、" ++
        "受保护判定、缓存键、鉴权、帧判定与 7 个投影步都按理论包定义实现"
      owner := "architecture-review"
      evidence := "E2：SecarchAdapterHttpProxy.deploymentMechanism_correct（Lean 已证，无未证占位符）"
      validUntil := "2027-12-04"
      ifFalse :=
        ["机制契约不成立时，Theorems.lean 的六条实例化定理不再有前提，需重新证明或用 lax 配置作为反例",
         "如果代理/后端投影不再与理论包 Proj 同构，no_differential_bypass 等不变量的语义需要重新定义"]
      component := some nginxComponent },
    { id := "A-CFG-http-proxy"
      kind := .config
      statement :=
        "三份严格对齐快照（strictJava / strictPython / strictGo）满足 ConfigMatches：" ++
        "两侧同策略、策略幂等、保护前缀非空且良构、初始投影为空"
      owner := "architecture-review"
      evidence := "E2：ConfigMatches.strictJavaConfigMatches / strictPythonConfigMatches / strictGoConfigMatches（Lean 已证）"
      validUntil := "2027-12-04"
      ifFalse :=
        ["ConfigMatches 失败时（如 laxBackendDecodes），六条实例化定理的前提被抽掉，结论退化为未证明",
         "差分配置必须走 Companions.lean 的反例路径，不能标记为 modelChecked 条目"]
      component := some nginxComponent },
    { id := "A-TM-http-proxy"
      kind := .hypothesis
      statement :=
        "威胁模型只包含 URL/HTTP 解析差异类攻击（%XX 解码、merge_slashes、点段、分号、双重编码、" ++
        "CL+TE 冲突）；模型不覆盖认证后越权、业务逻辑漏洞、TLS/H2/H3 帧层攻击"
      owner := "threat-modeling"
      evidence := "E1：references/open-source-version-matrix.md §13.7 检查清单与本章威胁模型"
      validUntil := "2027-12-04"
      ifFalse :=
        ["若威胁模型新增 TLS/H2/H3 帧类向量，本包的分帧模型（CL+TE）不足以覆盖，需扩展 FramingConflict 与部署模型",
         "若攻击不经过代理（直连后端），模型不适用"]
      component := some httpSpecComponent },
    { id := "A-VER-nginx"
      kind := .version
      statement :=
        "nginx 1.26：location 匹配前先做 URI 归一化（%XX 解码、合并斜杠、解析点段）；" ++
        "proxy_pass 带 URI 时替换 location 前缀、不带 URI 时按规范化 $uri 或原始 $request_uri 传递（1.1.12 起语义明确）；" ++
        "merge_slashes 默认 on"
      owner := "platform"
      evidence := "E2：版本矩阵 §13 行 nginx.uri-normalization / nginx.merge-slashes / nginx.proxy-pass-uri / nginx.uri-vs-request-uri（verified）"
      validUntil := "2027-12-04（nginx 主版本升级或 merge_slashes 默认值变化时提前失效）"
      ifFalse :=
        ["若 nginx 行为变化（例如 merge_slashes 默认关闭），strict 快照的 ConfigMatches 前提不成立",
         "若使用 OpenResty/其他代理，需重新核对归一化顺序"]
      component := some nginxComponent },
    { id := "A-VER-tomcat"
      kind := .version
      statement :=
        "Tomcat 10.1 / Servlet 6.1：§3.5.2 先剥离 path parameters（;jsessionid）、逐段 %nn 解码、删除空段、解析点段；" ++
        "encodedSolidusHandling 默认 reject（%2F 返回 400）；§3.5.3 给出 /foo%2Fbar→400 等例子"
      owner := "platform"
      evidence := "E2：版本矩阵 §13 行 servlet.path-processing / tomcat.encoded-solidus（verified）"
      validUntil := "2027-12-04（升级到 Servlet 7 / Tomcat 11 前复核）"
      ifFalse :=
        ["若 encodedSolidusHandling 配置为 passthrough，Servlet 侧对 %2F 的落点改变，strictJava 前提需要重证",
         "若中间件提前解码，servlet 视图与代理视图可能分叉"]
      component := some tomcatComponent },
    { id := "A-VER-cpython"
      kind := .version
      statement :=
        "CPython 3.12 + Django 5.0 + Werkzeug 3.0：WSGI 服务器把已解码路径放进 PATH_INFO；" ++
        "Werkzeug ≥1.0 默认 merge_slashes=True（连续斜杠 308 合并）；Django 5.0 URLconf 不含分号语义"
      owner := "platform"
      evidence := "E2：版本矩阵 §13 行 pep3333.path-info / werkzeug.merge-slashes（verified）"
      validUntil := "2027-12-04（框架主版本升级或 merge_slashes 默认值变化时提前失效）"
      ifFalse :=
        ["若应用直接使用 REQUEST_URI 或自行 urllib.parse.unquote，WSGI 视图会与代理视图分叉",
         "若 Werkzeug 升级改变 merge_slashes 默认值，strictPython 前提需重证"]
      component := some cpythonComponent },
    { id := "A-VER-go"
      kind := .version
      statement :=
        "Go 1.22 net/http：ServeMux 按段匹配（/admin/ 与 /admin/{$} 区分）；请求路径先 path.Clean 再逐段 unescape，" ++
        "%2f 不当作分隔符；URL.Path 已解码"
      owner := "platform"
      evidence := "E2：版本矩阵 §13 行 go.servemux-1.22 / go.url-path / go.path-clean（verified）"
      validUntil := "2027-12-04（Go 1.23+ 若调整 ServeMux 语义需复核）"
      ifFalse :=
        ["若设置 GODEBUG=httpmuxgo121=1 回到旧 ServeMux，Go 1.22 的路径清理与转义语义不适用",
         "若应用自行拼接 URL.Path 与 RawPath，可能出现视图不一致"]
      component := some goComponent },
    { id := "A-TCB-http-proxy"
      kind := .tcb
      statement :=
        "信任基：Lean 4.36.0 内核 + 标准库 + SecarchCore/SecarchCanonicalization/SecarchMediation 三个本地包；" ++
        "公理审计只允许 propext / Classical.choice / Quot.sound；不信任任何 native 决策过程或外部求解器输出"
      owner := "verification"
      evidence := "E1：Audit.lean 的 #print axioms 输出与 check_packs.py 静态扫描（已实际执行）"
      validUntil := "2027-12-04"
      ifFalse :=
        ["若证明引入额外公理，结论降级为 B 级",
         "若理论包版本升级导致定义变化，需要重新审计本包"]
      component := some httpSpecComponent },
    { id := "A-COVER-http-proxy"
      kind := .primitiveAssumption
      statement :=
        "覆盖性假设：真实 nginx/Tomcat/CPython/Go 的行为可以用本包 Model.lean 的规范化函数、缓存键模式与分帧模式表达；" ++
        "解析器实现 bug、TLS/H2/H3 帧、配置漂移不在模型内（见 Pack.excludes 与 README「模型外内容」）"
      owner := "architecture-review"
      evidence := "E1：Model.lean 的 9 份快照与真实配置模板逐条对应（README 选型判断表）"
      validUntil := "2027-12-04"
      ifFalse :=
        ["若真实部署依赖模型未表达的组件（如 CDN 边缘规整化），结论不能直接外推",
         "若配置发生漂移（例如关闭 merge_slashes），对应快照的结论失效"]
      component := some nginxComponent }
  ]

/-! ## 3. 版本约束（引用版本矩阵 §13 verified 行） -/

/-- 本包快照的版本门槛；全部来自 `references/open-source-version-matrix.md` §13 的
**verified** 能力行（draft 行不进入本表，见 README「待核实」）。 -/
def versionConstraints : List VersionConstraint :=
  [ { component := "nginx"
      kind := .range
      min := "1.11.12"
      note := "proxy_pass 带 URI 的规范化传递语义自 1.1.12 起明确；merge_slashes 默认 on" }
  , { component := "Apache Tomcat / Jakarta Servlet"
      kind := .range
      min := "10.1.0"
      note := "Jakarta Servlet 6.1 §3.5.2 路径处理；encodedSolidusHandling 默认 reject" }
  , { component := "CPython / WSGI / Django / Werkzeug"
      kind := .range
      min := "3.12 / 5.0 / 1.0"
      note := "PEP 3333 PATH_INFO；Django 5.0 URLconf；Werkzeug ≥ 1.0 merge_slashes" }
  , { component := "Go net/http"
      kind := .range
      min := "1.22.0"
      note := "ServeMux 方法与通配符路由；按段 unescape；path.Clean" }
  , { component := "HTTP 语义与分帧（RFC 9110 / RFC 9112）"
      kind := .pin
      ref := "RFC 9110 (2022-06) / RFC 9112 (2022-06)"
      note := "CL+TE 冲突按 RFC 9112 §6.3 视为错误" } ]

/-- 前提 id 清单（供 `Audit.lean` 与 Pack 条目引用）。 -/
def premiseIds : List String := premises.map (fun p => p.id)

/-! ## 3. 账本自检 -/

/-- 版本约束共 5 条。 -/
theorem versionConstraints_count : versionConstraints.length = 5 := rfl

/-- 前提账本共 9 条。 -/
theorem premises_registered : premises.length = 9 := rfl

/-- 每条前提都登记了失效后果（`ifFalse` 非空）。 -/
theorem all_premises_have_ifFalse : premises.all (fun p => !p.ifFalse.isEmpty) = true := rfl

/-- 每条前提都有非空 owner / evidence / validUntil。 -/
theorem all_premises_bookkept :
    premises.all (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty) = true :=
  rfl

/-- 前提 id 清单共 9 条（与 `premises` 一一对应）。 -/
theorem premiseIds_count : premiseIds.length = 9 := rfl

end SecarchAdapterHttpProxy