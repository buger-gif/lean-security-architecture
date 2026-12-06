import SecarchScenarioParserDifferential.Standard
import SecarchScenarioParserDifferential.Scenario
import SecarchScenarioParserDifferential.Assumptions

set_option maxRecDepth 10000

/-!
# SecarchScenarioParserDifferential.Pack — 场景包清单

本文件登记场景包的元数据与全部条目。每个条目：

* `theoremName` 指向本包内真实声明（P0.5 由 `check_packs.py` 逐条 `#check`）；
* `status := .modelChecked`、`confidence := .verified`、`evidenceSubject := some .model`；
* `premises` 映射到 `Assumptions.lean` 的真实前提与定理 binder；
* `satisfiableBy` / `discriminates` 指向本包内的**可满足性见证**与**反例/必要性**
  定理（`Scenario.lean` 第 6 节）；
* `requires` 只使用 `references/open-source-version-matrix.md` §13 的 **verified**
  能力 id（draft id 一律不写）。

模型外内容见 `pack.excludes`。
-/

namespace SecarchScenarioParserDifferential

open SecarchCore

/-! ## 1. 包元数据 -/

def pack : PackMeta := {
  id := "secarch-scenario-parser-differential",
  title := "Secarch Scenario — Parser Differential (nginx reverse proxy + Java / Python / Go backends)",
  version := "0.1.0",
  categories := ["scenario", "request-routing", "parser-differential", "authorization"],
  license := "MIT",
  maintainers := ["lean-security-architecture"],
  reviewedAt := "2026-12-04",
  formatVersion := "1.3",
  excludes :=
    [ "真实 nginx / Apache Tomcat / CPython / Go 源码中的具体实现缺陷与已公开 CVE 不在模型内（模型只刻画 §13 登记的语义差异面）"
    , "完整 RFC URL 产生式（HTML5/WHATWG 完整解析算法、百分号编码全部边界）不在模型内；模型使用有限字面量与段级规范化策略"
    , "TLS / HTTP/2 / HTTP/3 帧层与协议降级不在模型内（只建模 HTTP/1.1 请求目标与 CL/TE 分帧语义）"
    , "WAF / CDN 厂商实现与规则引擎不在模型内（缓存建模只覆盖缓存键计算与规范化）"
    , "配置漂移、灰度/多版本并行、运行期热重载不在模型内（模型假设 §13 版本门槛内的静态配置）"
    , "路由框架之外的业务鉴权逻辑（会话存储、RBAC 策略语言）不在模型内"
    , "日志、监控与告警链路不在模型内"
    ]
}

/-! ## 2. 配置项（严格部署） -/

def nginxStrictConfig : List ConfigItem :=
  [ { key := "merge_slashes", value := "on", source := "nginx.conf", check := "连续斜杠在代理视图合并" }
  , { key := "proxy_pass", value := "$uri", source := "nginx.conf", check := "向后端传递规范化 URI 而非原始 $request_uri" }
  , { key := "proxy_http_version", value := "1.1", source := "nginx.conf", check := "CL+TE 冲突按 RFC 9112 拒绝" }
  ]

def tomcatStrictConfig : List ConfigItem :=
  [ { key := "encodedSolidusHandling", value := "reject", source := "server.xml", check := "%2F 不当作路径分隔符" }
  , { key := "allowBackslash", value := "false", source := "server.xml", check := "反斜杠不作为分隔符" }
  , { key := "useBodyEncodingForURI", value := "false", source := "server.xml", check := "URL 解码只发生一次" }
  ]

def pythonStrictConfig : List ConfigItem :=
  [ { key := "merge_slashes", value := "true", source := "werkzeug/defaults", check := "WSGI 侧合并连续斜杠" }
  , { key := "APPEND_SLASH", value := "true", source := "django/settings", check := "尾斜杠重定向与路由一致" }
  , { key := "PATH_INFO", value := "decoded-once", source := "pep-3333", check := "PATH_INFO 只解码一次" }
  ]

def goStrictConfig : List ConfigItem :=
  [ { key := "ServeMux", value := "1.22", source := "net/http", check := "路径模式与通配语义" }
  , { key := "URL.Path", value := "decoded", source := "net/url", check := "按已解码 Path 路由" }
  , { key := "path.Clean", value := "enabled", source := "net/http", check := "点段清理与尾斜杠策略" }
  ]

/-! ## 3. 条目 -/

def entries : List Entry :=
  [ -- 3.1 覆盖（TM 非空、向量逐条捕获）
    { id := "scenario.parser-differential-coverage"
      theoremName := "SecarchScenarioParserDifferential.coverage"
      layer := "scenario"
      category := "threat-coverage"
      statement :=
        "威胁模型覆盖：TM.lean 的 7 条解析差异威胁向量（PD-TV-01..07）逐条被组合场景迁移 `ScenarioStep` 捕获，故 `ThreatModelCovers (ScenarioStep tl) (tm tl)` 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-CACHE-POISON", "TM-PD-SMUGGLING", "TM-PD-CASE-FOLD", "TM-PD-MERGED-SLASH"]
      requires := ["uri.rfc3986", "http.rfc9110", "http.rfc9112", "nginx.uri-normalization", "servlet.path-processing", "pep3333.path-info", "go.servemux-1.22"]
      source := "SecarchScenarioParserDifferential/Coverage.lean"
      reviewedAt := "2026-12-04" }
    -- 3.2 逐向量捕获（7 条）
  , { id := "scenario.parser-differential-captured-authz-bypass"
      theoremName := "SecarchScenarioParserDifferential.captured_pd01"
      layer := "scenario"
      category := "authorization"
      statement := "PD-TV-01 AUTHZ-BYPASS 被捕获：`%61dmin` 在 Java 槽位被代理判为不受保护、Tomcat 解码后落到 `/admin`，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-AUTHZ-BYPASS"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "servlet.path-processing"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-double-decode"
      theoremName := "SecarchScenarioParserDifferential.captured_pd02"
      layer := "scenario"
      category := "canonicalization"
      statement := "PD-TV-02 DOUBLE-DECODE 被捕获：`%252e%252e` 经一次解码成为 `%2e%2e`，后端二次规范化后穿越到受保护前缀，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-runtime"]
      components := [nginxComponent, goComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-DOUBLE-DECODE"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "go.url-path", "go.path-clean"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-route-confusion"
      theoremName := "SecarchScenarioParserDifferential.captured_pd03"
      layer := "scenario"
      category := "routing"
      statement := "PD-TV-03 ROUTE-CONFUSION 被捕获：`/admin;jsessionid=abc/secret` 在 Servlet 侧剥掉路径参数、在 WSGI 侧保留，路由视图与鉴权视图错配，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython"]
      components := [nginxComponent, tomcatComponent, cpythonComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-ROUTE-CONFUSION"]
      requires := ["servlet.path-processing", "pep3333.path-info", "werkzeug.merge-slashes"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-cache-poison"
      theoremName := "SecarchScenarioParserDifferential.captured_pd04"
      layer := "scenario"
      category := "cache"
      statement := "PD-TV-04 CACHE-POISON 被捕获：`//` 变体在缓存键按代理规范化视图取值时映射到后端同一落点，同一资源多键可导致跨用户缓存，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-runtime"]
      components := [nginxComponent, goComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-CACHE-POISON"]
      requires := ["nginx.merge-slashes", "nginx.uri-normalization", "go.url-path"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-smuggling"
      theoremName := "SecarchScenarioParserDifferential.captured_pd05"
      layer := "scenario"
      category := "http-semantics"
      statement := "PD-TV-05 SMUGGLING 被捕获：CL+TE 冲突请求若被代理接受并转发、后端按另一语义分帧，即形成请求走私，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"]
      threatModel := ["TM-PD-SMUGGLING"]
      requires := ["http.rfc9110", "http.rfc9112"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-case-fold"
      theoremName := "SecarchScenarioParserDifferential.captured_pd06"
      layer := "scenario"
      category := "canonicalization"
      statement := "PD-TV-06 CASE-FOLD 被捕获：`/ADMIN/%ef%bc%a1` 依赖大小写/Unicode 折叠差异，代理鉴权视图与后端路由视图可能指向不同资源，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-CASE-FOLD"]
      requires := ["uri.rfc3986", "nginx.uri-vs-request-uri", "nginx.uri-normalization"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-captured-merged-slash"
      theoremName := "SecarchScenarioParserDifferential.captured_pd07"
      layer := "scenario"
      category := "routing"
      statement := "PD-TV-07 MERGED-SLASH 被捕获：`//admin` 在 nginx `merge_slashes on` 下合并、在关闭合并的后端上保留，代理保护判断与后端路由落点不一致，该攻击步是组合场景的一步迁移。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-THRESHOLD", binder := "tl" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-MERGED-SLASH"]
      requires := ["nginx.merge-slashes", "nginx.proxy-pass-uri", "servlet.path-processing"]
      source := "SecarchScenarioParserDifferential/TM.lean"
      reviewedAt := "2026-12-04" }
    -- 3.3 六条组合端到端定理
  , { id := "scenario.parser-differential-no-differential-bypass"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_no_differential_bypass"
      layer := "scenario"
      category := "authorization"
      statement :=
        "端到端（组合场景）：在严格三后端（nginx+Tomat/WSGI/net/http 对齐）部署上，任何可达状态下若某转发请求在后端视图受保护，则其在代理视图也受保护且资源 id 一致——跨后端解析差异不可能造成鉴权绕过。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat", "A-VER-cpython", "A-VER-go"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictJavaConfigMatches" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates :=
        [ "SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"
        , "SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness" ]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-CASE-FOLD", "TM-PD-MERGED-SLASH"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "nginx.proxy-pass-uri", "servlet.path-processing", "pep3333.path-info", "go.servemux-1.22"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-no-route-confusion"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_no_route_confusion"
      layer := "scenario"
      category := "routing"
      statement :=
        "端到端（组合场景）：严格三后端部署上，任何已记录路由的 `view` 与代理视图资源 id 一致——代理 location 匹配与后端路由不会因解码/合并差异错配。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat", "A-VER-cpython", "A-VER-go"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictGoConfigMatches" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-ROUTE-CONFUSION", "TM-PD-MERGED-SLASH"]
      requires := ["nginx.uri-vs-request-uri", "nginx.merge-slashes", "servlet.path-processing", "pep3333.path-info", "go.servemux-1.22"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-no-cache-confusion"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_no_cache_confusion"
      layer := "scenario"
      category := "cache"
      statement :=
        "端到端（组合场景）：严格三后端部署上，若两个缓存操作在后端视图落到同一资源 id，则其缓存键相同——`$request_uri` 与解码路径差异不会造成同一资源多键/跨用户缓存。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-CACHE-POISON"]
      requires := ["nginx.merge-slashes", "nginx.uri-normalization", "go.url-path"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-no-smuggling"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_no_smuggling"
      layer := "scenario"
      category := "http-semantics"
      statement :=
        "端到端（组合场景）：严格三后端部署上，任何已转发请求都不满足 `FramingConflict`（CL+TE 冲突）——代理与后端分帧语义一致，请求走私不可能。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy", "A-TCB-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"]
      threatModel := ["TM-PD-SMUGGLING"]
      requires := ["http.rfc9110", "http.rfc9112"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-normalize-idempotent"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_normalize_idempotent"
      layer := "scenario"
      category := "canonicalization"
      statement :=
        "端到端（组合场景）：严格三后端部署上，三个部署实例的代理视图对规范化都是幂等的——重复规范化不会产生第二解读。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-DOUBLE-DECODE", "TM-PD-CASE-FOLD"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "go.path-clean"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-canonical-agreement"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_canonical_agreement"
      layer := "scenario"
      category := "canonicalization"
      statement :=
        "端到端（组合场景）：严格三后端部署上，受保护代理视图与后端视图资源 id 一致——代理鉴权与后端路由看到同一规范化资源。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-ROUTE-CONFUSION", "TM-PD-MERGED-SLASH"]
      requires := ["uri.rfc3986", "nginx.uri-normalization", "servlet.path-processing", "pep3333.path-info"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
    -- 3.4 后端专属端到端定理
  , { id := "scenario.parser-differential-strict-java"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_strict_java"
      layer := "scenario"
      category := "authorization"
      statement :=
        "Java(Tomcat) 后端专属：严格部署下 Java 槽位同时满足 `NoDifferentialBypass` 与 `NoRouteConfusion`——`%61dmin`/`;jsessionid` 类差异不能造成绕过或路由错配。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictJavaConfigMatches" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_backends_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-ROUTE-CONFUSION", "TM-PD-MERGED-SLASH"]
      requires := ["servlet.path-processing", "tomcat.encoded-solidus", "nginx.uri-normalization"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-strict-python"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_strict_python"
      layer := "scenario"
      category := "routing"
      statement :=
        "Python(WSGI) 后端专属：严格部署下 Python 槽位同时满足 `CanonicalAgreement` 与 `NoRouteConfusion`——WSGI 单次解码与合并斜杠语义与代理一致。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-CFG-http-proxy", "A-VER-cpython"]
      tcb := ["lean-4.36.0-kernel", "nginx", "cpython"]
      components := [nginxComponent, cpythonComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictPythonConfigMatches" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_backends_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-MERGED-SLASH"]
      requires := ["pep3333.path-info", "werkzeug.merge-slashes", "nginx.uri-normalization"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-strict-go"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_strict_go"
      layer := "scenario"
      category := "canonicalization"
      statement :=
        "Go(net/http) 后端专属：严格部署下 Go 槽位同时满足 `NormalizeIdempotent` 与 `NoDifferentialBypass`——`%252e%252e` 类双解码差异无法穿越。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-CFG-http-proxy", "A-VER-go"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-runtime"]
      components := [nginxComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictGoConfigMatches" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_backends_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-DOUBLE-DECODE", "TM-PD-CACHE-POISON"]
      requires := ["go.servemux-1.22", "go.url-path", "go.path-clean"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
    -- 3.5 聚合与见证/反例
  , { id := "scenario.parser-differential-all-properties"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_all_properties"
      layer := "scenario"
      category := "threat-coverage"
      statement :=
        "聚合端到端结论：严格三后端部署上，六类性质（鉴权绕过/路由混淆/缓存投毒/走私/幂等/视图一致）在三个后端上同时成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-MECH-canonicalization", "A-CFG-http-proxy", "A-VER-nginx", "A-VER-tomcat", "A-VER-cpython", "A-VER-go", "A-TCB-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMechJ" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechP" }
        , { premiseId := "A-MECH-http-proxy", binder := "hMechG" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-CACHE-POISON", "TM-PD-SMUGGLING", "TM-PD-CASE-FOLD", "TM-PD-MERGED-SLASH"]
      requires := ["uri.rfc3986", "http.rfc9110", "http.rfc9112", "nginx.uri-normalization", "nginx.proxy-pass-uri", "servlet.path-processing", "pep3333.path-info", "go.servemux-1.22"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-lax-bypass-witness"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"
      layer := "scenario"
      category := "authorization"
      statement :=
        "反例（配置必要性）：`laxBackendDecodes`（nginx 原样转发 + Go 双层解码）下存在可达状态违反 `NoDifferentialBypass`——证明「严格配置」前提不可省。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-CFG-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-runtime"]
      components := [nginxComponent, goComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-CFG-http-proxy", binder := "laxBackendDecodes" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-DOUBLE-DECODE"]
      requires := ["uri.rfc3986", "nginx.proxy-pass-uri", "go.url-path"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-strict-bypass-unreachable"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_strict_bypass_unreachable"
      layer := "scenario"
      category := "authorization"
      statement :=
        "可达性反例（负结论）：严格三后端实例下，不存在可达状态违反 Java 侧 `NoDifferentialBypass`——与 `lax_bypass_witness` 对照，说明结论依赖配置对齐。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-parser-differential", "A-MECH-http-proxy", "A-CFG-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "strictJavaMechanismCorrect" }
        , { premiseId := "A-CFG-http-proxy", binder := "strictJavaConfigMatches" }
        , { premiseId := "A-THRESHOLD", binder := "coverage" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_strict_bypass_unreachable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE"]
      requires := ["nginx.uri-normalization", "servlet.path-processing", "go.path-clean"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-strict-smuggling-blocked"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_strict_smuggling_blocked"
      layer := "scenario"
      category := "http-semantics"
      statement :=
        "可达性反例（负结论）：严格三后端实例下，CL+TE 冲突请求 `rawSmuggle` 永远不会出现在 Java 槽位已转发集合中——走私被机制契约拒绝。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-TCB-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-MECH-http-proxy", binder := "strictJavaMechanismCorrect" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_strict_smuggling_blocked"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"]
      threatModel := ["TM-PD-SMUGGLING"]
      requires := ["http.rfc9110", "http.rfc9112"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-mechanism-necessity"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"
      layer := "scenario"
      category := "http-semantics"
      statement :=
        "机制必要性（P2）：`looseFraming` 机制满足 `ConfigMatches` 但不满足 `MechanismCorrect`，且存在可达状态违反 `NoSmuggling`——证明 `hMech` 前提不可由配置对齐替代。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-TCB-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm"]
      components := [nginxComponent, tomcatComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-MECH-http-proxy", binder := "looseFraming" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_mechanism_necessity"]
      threatModel := ["TM-PD-SMUGGLING"]
      requires := ["http.rfc9110", "http.rfc9112", "nginx.uri-normalization"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-config-discriminator"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"
      layer := "scenario"
      category := "canonicalization"
      statement :=
        "配置必要性（P2）：`laxBackendDecodes` 满足 `MechanismCorrect` 但不满足 `ConfigMatches`，且存在可达状态违反 `NoDifferentialBypass`——证明 `A-CFG-http-proxy` 前提不可省。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-http-proxy", "A-MECH-http-proxy"]
      tcb := ["lean-4.36.0-kernel", "nginx", "go-runtime"]
      components := [nginxComponent, goComponent]
      versions := versionConstraints
      premises := [{ premiseId := "A-CFG-http-proxy", binder := "laxBackendDecodes" }]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-DOUBLE-DECODE"]
      requires := ["uri.rfc3986", "nginx.proxy-pass-uri", "go.url-path", "go.path-clean"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-premises-satisfiable"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      layer := "scenario"
      category := "threat-coverage"
      statement :=
        "前提可满足性：存在机制/配置满足 `MechanismCorrect ∧ ConfigMatches`（适配器严格实例已证），且威胁模型覆盖组合场景迁移——排除前提空洞。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-THRESHOLD"]
      tcb := ["lean-4.36.0-kernel"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" }
        , { premiseId := "A-THRESHOLD", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_premises_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_config_discriminator"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-CACHE-POISON", "TM-PD-SMUGGLING", "TM-PD-CASE-FOLD", "TM-PD-MERGED-SLASH"]
      requires := ["uri.rfc3986", "http.rfc9110", "http.rfc9112"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.parser-differential-backends-satisfiable"
      theoremName := "SecarchScenarioParserDifferential.scenario_parser_differential_backends_satisfiable"
      layer := "scenario"
      category := "threat-coverage"
      statement :=
        "三后端可满足性：Java/Python/Go 三个严格部署实例各自存在「机制正确 + 配置匹配」见证——端到端定理的前提在三个后端上均非空洞。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-http-proxy", "A-CFG-http-proxy", "A-VER-tomcat", "A-VER-cpython", "A-VER-go"]
      tcb := ["lean-4.36.0-kernel", "nginx", "tomcat-jvm", "cpython", "go-runtime"]
      components := [nginxComponent, tomcatComponent, cpythonComponent, goComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-http-proxy", binder := "hMech" }
        , { premiseId := "A-CFG-http-proxy", binder := "hCfg" } ]
      satisfiableBy := some "SecarchScenarioParserDifferential.scenario_parser_differential_backends_satisfiable"
      discriminates := ["SecarchScenarioParserDifferential.scenario_parser_differential_lax_bypass_witness"]
      threatModel := ["TM-PD-AUTHZ-BYPASS", "TM-PD-DOUBLE-DECODE", "TM-PD-ROUTE-CONFUSION", "TM-PD-CACHE-POISON", "TM-PD-SMUGGLING", "TM-PD-CASE-FOLD", "TM-PD-MERGED-SLASH"]
      requires := ["servlet.path-processing", "pep3333.path-info", "go.servemux-1.22"]
      source := "SecarchScenarioParserDifferential/Scenario.lean"
      reviewedAt := "2026-12-04" }
  ]

/-! ## 4. 自检 -/

/-- 条目数（≥15）。 -/
theorem entries_length : entries.length = 25 := rfl

/-- 全部条目均为 `.modelChecked`。 -/
theorem entries_all_modelChecked :
    entries.all (fun e => match e.status with | .modelChecked => true | _ => false) = true := rfl

/-- 全部条目证据主体为模型级。 -/
theorem entries_all_evidence_model :
    entries.all (fun e => e.evidenceSubject == some EvidenceSubject.model) = true := rfl

/-- 全部条目登记了前提。 -/
theorem entries_all_premises_nonempty :
    entries.all (fun e => !e.premises.isEmpty) = true := rfl

/-- 全部条目登记了可满足性见证。 -/
theorem entries_all_satisfiableBy :
    entries.all (fun e => e.satisfiableBy.isSome) = true := rfl

/-- 全部条目均登记 excludes 之外的 reviewedAt。 -/
theorem entries_all_reviewedAt :
    entries.all (fun e => e.reviewedAt == "2026-12-04") = true := rfl

/-- 包 id / 版本 / 许可证。 -/
theorem pack_id : pack.id = "secarch-scenario-parser-differential" := rfl
theorem pack_version : pack.version = "0.1.0" := rfl
theorem pack_license : pack.license = "MIT" := rfl
theorem pack_reviewedAt : pack.reviewedAt = "2026-12-04" := rfl

end SecarchScenarioParserDifferential