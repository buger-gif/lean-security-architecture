import SecarchScenarioParserDifferential.Standard

set_option maxRecDepth 10000

/-!
# SecarchScenarioParserDifferential.Assumptions — 前提账本

本场景包的所有端到端结论都依赖下列前提。凡是**没有**在 Lean 里证明、但结论
必须成立的内容，都登记在此（仓库硬性规则 R3）：每条前提含 owner、证据等级、
有效期与 `ifFalse`（前提失效时受影响的条目/定理）。

| id | 类型 | 内容 |
| --- | --- | --- |
| `A-THRESHOLD` | hypothesis | 七类跨后端解析差异威胁向量的完备性阈值 |
| `A-DEPLOY-parser-differential` | config | 组合场景的部署拓扑与配置对齐前提 |
| `A-MECH-http-proxy` | mechanism | nginx/后端机制契约（`MechanismCorrect`） |
| `A-MECH-canonicalization` | mechanism | 规范化理论包六条不变量定理的机制前提 |
| `A-CFG-http-proxy` | config | 严格配置的 `ConfigMatches`（代理/后端策略一致且幂等） |
| `A-VER-nginx` | version | nginx 版本门槛（`merge_slashes` / `proxy_pass $request_uri`） |
| `A-VER-tomcat` | version | Tomcat 版本门槛（`encodedSolidusHandling` / 路径参数） |
| `A-VER-cpython` | version | CPython/WSGI/Django 版本门槛（`PATH_INFO` 解码） |
| `A-VER-go` | version | Go `net/http` 版本门槛（`ServeMux` 1.22 语义） |
| `A-TCB-http-proxy` | tcb | 可信计算基（Lean 内核 + 三个运行时实现） |

`premises_complete` / `premises_have_ifFalse` / `premise_ids_nodup` 是账本的
自检定理（`rfl` / `decide`），保证登记项字段非空、id 无重复。
-/

namespace SecarchScenarioParserDifferential

open SecarchCore

/-! ## 1. 组件与版本 -/

def nginxComponent : Component where
  name := "nginx"
  spec := "nginx 反向代理：merge_slashes / proxy_pass $request_uri / URI 规范化"
  upstream := "https://nginx.org/"
  version := "1.26.2"
  commit := ""
  license := "BSD-2-Clause"

def tomcatComponent : Component where
  name := "Apache Tomcat / Jakarta Servlet"
  spec := "Servlet 容器路径处理：解码、路径参数、encodedSolidus、URI 规范化"
  upstream := "https://tomcat.apache.org/"
  version := "10.1.x"
  commit := ""
  license := "Apache-2.0"

def cpythonComponent : Component where
  name := "CPython / WSGI / Django / Werkzeug"
  spec := "WSGI PATH_INFO 解码、Django append_slash、Werkzeug 合并与尾斜杠"
  upstream := "https://peps.python.org/pep-3333/"
  version := "3.12 / 5.0 / 3.0"
  commit := ""
  license := "PSF-2.0"

def goComponent : Component where
  name := "Go net/http"
  spec := "net/http ServeMux 1.22 路径模式与 URL.Path 解码/清理语义"
  upstream := "https://pkg.go.dev/net/http"
  version := "1.22"
  commit := ""
  license := "BSD-3-Clause"

def httpSpecComponent : Component where
  name := "HTTP 语义与分帧（RFC 9110 / RFC 9112）"
  spec := "请求目标语法、Content-Length/Transfer-Encoding 分帧、CL+TE 冲突语义"
  upstream := "https://www.rfc-editor.org/rfc/rfc9112"
  version := "2022-06"
  commit := ""
  license := "IETF-Trust"

/-! ## 2. 版本约束 -/

def versionConstraints : List VersionConstraint :=
  [ { component := nginxComponent.name
      kind := .range
      min := "1.11.12"
      note := "proxy_pass 带 URI 时的规范化传递语义自 1.11.12 起明确；merge_slashes 默认 on" }
  , { component := tomcatComponent.name
      kind := .range
      min := "10.1.0"
      note := "encodedSolidusHandling / 路径参数 / 解码顺序需与 §13 一致" }
  , { component := cpythonComponent.name
      kind := .range
      min := "3.12 / 5.0 / 1.0"
      note := "WSGI PATH_INFO 单次解码；Django/Werkzeug 合并斜杠与尾斜杠策略" }
  , { component := goComponent.name
      kind := .range
      min := "1.22.0"
      note := "ServeMux 1.22 路径模式（含方法/通配）语义；URL.Path 已解码、RawPath 保留" }
  , { component := httpSpecComponent.name
      kind := .pin
      ref := "RFC 9110 (2022-06) / RFC 9112 (2022-06)"
      note := "CL+TE 冲突必须拒绝；请求目标为 origin-form 时按 RFC 3986 解析" }
  ]

/-! ## 3. 前提账本 -/

def premises : List Premise :=
  [ { id := "A-THRESHOLD"
      kind := .hypothesis
      statement :=
        "威胁模型完备性阈值：PD-TV-01..07 覆盖 nginx 代理视图与 Tomcat/WSGI/Go 后端视图之间已知的 URL/HTTP 解析差异类别（编码、双解码、路径参数、缓存键、分帧、大小写、合并斜杠）。新差异面出现时视为阈值失效。"
      owner := "threat-modeling"
      evidence := "E2：TM.lean 7 条 ThreatSpec 的 Captured 证明 + Coverage.lean 逐向量可达性见证（pd_tv01..07_reachable）；差异面清单来自 references/open-source-version-matrix.md §13"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-coverage", "scenario.parser-differential-no-differential-bypass", "scenario.parser-differential-smuggling-blocked"]
      component := some httpSpecComponent }
  , { id := "A-DEPLOY-parser-differential"
      kind := .config
      statement :=
        "部署拓扑前提：同一 nginx 实例把同一域名的请求路由到 Java(Tomcat)/Python(WSGI)/Go(net/http) 三类后端；三个 Deployment 实例共享 nginx 侧视图但各自持有后端规范化策略；严格实例要求 proxy_pass 传递规范化 URI（$uri）而非原始 $request_uri。"
      owner := "platform"
      evidence := "E2：Snapshot.lean strictJava/strictPython/strictGo 的 Deployment 记录；TM.lean DeploymentTriple 组合；Scenario.lean 端到端定理以 strictTriple 为实例"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-no-differential-bypass", "scenario.parser-differential-no-route-confusion", "scenario.parser-differential-strict-java"]
      component := some nginxComponent }
  , { id := "A-MECH-http-proxy"
      kind := .mechanism
      statement :=
        "机制契约前提：nginx 代理与三个后端实例满足 SecarchCanonicalization.MechanismCorrect（视图规范化一致、受保护前缀按规范化视图判定、缓存键按代理视图取键、CL+TE 冲突一律拒绝、各事件投影改写符合契约）。Lean 中保留为 hMech binder。"
      owner := "verification"
      evidence := "E2：适配器 Theorems.lean strictJavaMechanismCorrect/strictPythonMechanismCorrect/strictGoMechanismCorrect（调用 Model.lean deploymentMechanism_correct rfl rfl 已证）"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-no-differential-bypass", "scenario.parser-differential-no-cache-confusion", "scenario.parser-differential-no-smuggling", "scenario.parser-differential-strict-java", "scenario.parser-differential-strict-python", "scenario.parser-differential-strict-go"]
      component := some nginxComponent }
  , { id := "A-MECH-canonicalization"
      kind := .mechanism
      statement :=
        "规范化理论前提：SecarchCanonicalization 的六条 canonicalization_* 定理在其 Mechanism/Config 契约下成立；本包通过「全迁移威胁模型」把其攻击闭包实例化为机制步本身（universalClosure_eq），因此结论继承自理论包。"
      owner := "verification"
      evidence := "E2：理论包 Theorems/Canonicalization.lean 六条定理已证；Scenario.lean component_* 六条组件级不变量为其直接实例化"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-normalize-idempotent", "scenario.parser-differential-canonical-agreement", "scenario.parser-differential-no-route-confusion"]
      component := some httpSpecComponent }
  , { id := "A-CFG-http-proxy"
      kind := .config
      statement :=
        "配置对齐前提：严格部署实例满足 SecarchCanonicalization.ConfigMatches（代理策略 = 后端策略、策略幂等、受保护前缀非空且良构、初始投影为空）。适配器已证 strictJava/strictPython/strictGo 的 ConfigMatches 常量；本包在条目前提中登记，运行时无需额外 binder。"
      owner := "platform"
      evidence := "E2：适配器 ConfigMatches.lean strictJavaConfigMatches / strictPythonConfigMatches / strictGoConfigMatches"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-no-differential-bypass", "scenario.parser-differential-normalize-idempotent", "scenario.parser-differential-config-discriminator"]
      component := some nginxComponent }
  , { id := "A-VER-nginx"
      kind := .version
      statement :=
        "nginx 版本门槛：≥1.11.12（proxy_pass 带 URI 的规范化传递语义明确），merge_slashes 取默认 on；版本不满足时「代理视图 = 规范化视图」前提失效。"
      owner := "platform"
      evidence := "E2：references/open-source-version-matrix.md §13.6 版本探测建议；Snapshot.lean strictJava source 字段登记的语义基线"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-no-route-confusion", "scenario.parser-differential-strict-java"]
      component := some nginxComponent }
  , { id := "A-VER-tomcat"
      kind := .version
      statement :=
        "Tomcat 版本门槛：≥10.1.0；encodedSolidusHandling 默认值、路径参数（;jsessionid）剥离与 URI 解码顺序需与 §13 登记的语义一致。"
      owner := "platform"
      evidence := "E2：§13.2 系统矩阵（Tomcat 行）；Snapshot.lean strictJava 的 servletPolicy/servletSegmentCanon 建模依据"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-strict-java", "scenario.parser-differential-no-route-confusion"]
      component := some tomcatComponent }
  , { id := "A-VER-cpython"
      kind := .version
      statement :=
        "Python 版本门槛：CPython ≥3.12、Django ≥5.0、Werkzeug ≥3.0；WSGI PATH_INFO 只解码一次，Django append_slash 与 Werkzeug merge_slashes/strict_slashes 语义与 §13 登记一致。"
      owner := "platform"
      evidence := "E2：§13.3 系统矩阵（Python 行）；Snapshot.lean strictPython 的 wsgiPolicy 建模依据"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-strict-python", "scenario.parser-differential-canonical-agreement"]
      component := some cpythonComponent }
  , { id := "A-VER-go"
      kind := .version
      statement :=
        "Go 版本门槛：≥1.22.0；net/http ServeMux 1.22 路径模式与 URL.Path/RawPath 解码语义需与 §13 登记一致（URL.Path 已解码、path.Clean 清理点段）。"
      owner := "platform"
      evidence := "E2：§13.4 系统矩阵（Go 行）；Snapshot.lean strictGo 的 goPolicy 建模依据"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-strict-go", "scenario.parser-differential-no-differential-bypass"]
      component := some goComponent }
  , { id := "A-TCB-http-proxy"
      kind := .tcb
      statement :=
        "可信计算基：Lean 4.36.0 内核与标准库（无 Mathlib）+ 该场景建模所依据的三个运行时实现（nginx 1.26.x、Tomcat 10.1.x、CPython 3.12 / Go 1.22）的规范化行为。运行时实现的真实源码缺陷/CVE 不在模型内（见 Pack.excludes）。"
      owner := "architecture-review"
      evidence := "E1：lake build / Audit.lean 公理审计（仅 propext/Classical.choice/Quot.sound）；§13 的 verified 能力清单"
      validUntil := "2027-12-04"
      ifFalse :=
        ["scenario.parser-differential-no-smuggling", "scenario.parser-differential-lax-bypass-witness"]
      component := some httpSpecComponent }
  ]

/-! ## 4. 账本投影与自检 -/

def premiseIds : List String := premises.map (fun p => p.id)

/-- 账本非空且条数符合预期。 -/
theorem premises_length : premises.length = 10 := rfl

/-- 完备性自检：每条前提都有 owner / evidence / validUntil。 -/
theorem premises_complete :
    premises.all (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty)
      = true := rfl

/-- 每条前提都登记了 `ifFalse`（失效影响）。 -/
theorem premises_have_ifFalse :
    premises.all (fun p => !p.ifFalse.isEmpty) = true := rfl

/-- 每条前提都登记了 component。 -/
theorem premises_have_component :
    premises.all (fun p => p.component.isSome) = true := rfl

/-- 前提 id 无重复。 -/
theorem premise_ids_nodup : premiseIds.Nodup := by decide

/-- 前提 id 列表（供 Pack/审计引用）。 -/
theorem premiseIds_eq :
    premiseIds =
      ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy",
       "A-MECH-canonicalization", "A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat",
       "A-VER-cpython", "A-VER-go", "A-TCB-http-proxy"] := rfl

/-- 版本约束条数。 -/
theorem versionConstraints_length : versionConstraints.length = 5 := rfl

/-- 前提中引用的所有 id 均出现在 `premiseIds` 中（弱形式：前缀检查）。 -/
theorem premises_cover_required_ids :
    ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy",
     "A-MECH-canonicalization", "A-CFG-http-proxy", "A-TCB-http-proxy"].all
      (fun id => id ∈ premiseIds) = true := by decide

end SecarchScenarioParserDifferential