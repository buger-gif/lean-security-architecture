# Secarch Adapter — HTTP Reverse Proxy（nginx + Java / Python / Go 后端）

`secarch-adapter-httpproxy` 把「nginx 反向代理 + Java(Tomcat/Servlet) / Python(WSGI/Django) /
Go(net/http) 后端」的 URL 与 HTTP 解析差异，实例化到理论包 **`secarch-canonicalization`** 上：
鉴权绕过（differential bypass）、路由混淆、缓存投毒、请求走私四类真实差异，在同一个
`Mechanism` + `Config` 语义下被证明为「规范化视图一致 → 不变量成立」，并在真实配置快照上
给出**差异反例**与**可达状态**。

| 项 | 值 |
| --- | --- |
| 包 id | `secarch-adapter-httpproxy` |
| 版本 | `0.1.0` |
| 许可证 | MIT |
| 复核日期 | `2026-12-04` |
| 格式版本 | `1.3`（`SecarchCore.Standard`） |
| Lean 工具链 | `leanprover/lean4:v4.36.0` |
| 依赖 | `SecarchCore`（packs/core）、`SecarchCanonicalization`（packs/theory/secarch-canonicalization）、`SecarchMediation`（packs/theory/secarch-mediation，可选鉴权链实例化） |
| 条目 | 9 条，全部 `status = modelChecked`、`confidence = verified`、`evidenceSubject = some .model` |
| 验收结论 | `lake build` 0 error；`lake env lean Audit.lean` rc=0，公理 ⊆ {`propext`, `Classical.choice`, `Quot.sound`}；`check_packs.py --pack …` PASS（entries=9，theorems=106） |

> **证据边界**：`modelChecked` 证明的是**模型**——代理视图 / 后端视图 / 转发 / 缓存键 /
> 帧判定的抽象迁移系统（`Model.lean` 的 `deploymentMechanism`），不是真实 nginx / Tomcat /
> CPython / Go 二进制。真实实现缺陷、TLS/H2/H3、配置漂移见「模型外内容」与「已知限制」。

---

## 1. 目录结构

```text
packs/adapters/secarch-adapter-httpproxy/
├── lakefile.toml                 # 包名、版本、require（相对路径）
├── lean-toolchain                # leanprover/lean4:v4.36.0
├── .gitignore
├── SecarchAdapterHttpProxy.lean  # 入口：import 全部模块
├── Audit.lean                    # #check + #print axioms 公理审计（SPEC §11）
├── README.md                     # 本文件
└── SecarchAdapterHttpProxy/
    ├── Standard.lean             # 元数据类型别名（只做 alias，SPEC §4）
    ├── Model.lean                # 真实部署模型：strategies / Deployment / DeploymentStep / deploymentMechanism
    ├── Snapshot.lean             # 9 份真实配置快照 + 原始请求样本 + 基础引理
    ├── ConfigMatches.lean        # ConfigMatches 证明 + 策略分离引理 + 差分配置反例
    ├── Assumptions.lean          # 前提账本（9 条）+ 组件清单 + 版本约束（5 条）
    ├── Compat.lean               # 15 条 verified 能力行 + 三态裁决定理 + 8 条硬门槛
    ├── Theorems.lean             # 6 条 canonicalization 定理实例化 + config-matches 可满足见证
    ├── Companions.lean           # 6 satisfiableBy + 6 discriminates + 必要性 + 非空洞性
    └── Pack.lean                 # pack 元数据 + 9 条 Entry + 配置项
```

## 2. 模型概览

`Model.lean` 用一个部署配置 `Deployment` 参数化整条链路：

```lean
structure Deployment where
  name              : String
  proxyPolicy       : NormPolicy        -- nginx 侧规范化策略（decode / merge_slashes / dot-segment / backslash）
  backendPolicy     : NormPolicy        -- Java / Python / Go 后端侧策略
  protectedPrefixes : List ResourceId   -- 受保护前缀（默认 [["admin"]]）
  proxyPassRaw      : Bool             -- proxy_pass 原样转发 $request_uri（true）还是规范化 $uri（false）
  cacheKeyMode      : CacheKeyMode      -- .proxyView（$uri）或 .rawTarget（$request_uri）
  proxyFramingMode  : FramingMode       -- .rejectConflict / .acceptConflict
  backendFramingMode: FramingMode
  backendKind       : BackendKind       -- .java / .python / .go
  source            : String            -- 版本矩阵 §13 能力行引用
  verified          : Bool
```

派生函数（`Model.lean`）：

* `upstreamOf d raw`：`proxyPassRaw = true` 时原样转发 `raw`，否则转发
  `{ raw with target := renderPath (normalize d.proxyPolicy raw).path }`（规范化视图，对应
  `proxy_pass http://backend$uri`）；
* `backendViewActual d raw`：后端实际看到的视图——原样转发时对 `raw` 应用 `backendPolicy`，
  否则对**代理已规范化视图**再应用 `backendPolicy`；
* `landedOf d raw`：后端最终落点资源 id；
* `deploymentCacheKey d raw`：缓存键——`proxyView` 模式取 `$uri` 规范化视图，`rawTarget` 模式
  取原始 target（`$request_uri`）；
* `framingWith mode raw`：CL+TE 冲突时按 `rejectConflict` 拒绝、`acceptConflict` 接受；
* `proxyAuthz d s v`：仅当 `v` 命中受保护前缀时检查 `s.proj.authed`（其余放行）。

状态机 `DeploymentStep`（`MechanismState = { proj : Proj, upstream : List RawRequest,
landed : List ResourceId }`）有 8 个事件：`arrive / check / forward / route / cacheGet /
cachePut / frame / login`。`deploymentMechanism d` 把状态机包装成理论包 `Mechanism`
（`proxyView := normalize d.proxyPolicy`、`backendView := normalize d.backendPolicy`、
`isProtected := isProtectedB d.protectedPrefixes ∘ resourceId`、`cacheKey := cacheKeyOf`、
`framing := deploymentFraming d`、`proj := MechanismState.proj`），投影结构与理论包 `Proj`
逐字段同构。

`deploymentMechanism_correct d`（`Model.lean`）在 `proxyFramingMode = .rejectConflict` 且
`cacheKeyMode = .proxyView` 时证明 13 条 `MechanismCorrect` 契约；`ConfigMatches.lean` 在两侧
策略一致且幂等时证明 5 条 `ConfigMatches` 字段。

## 3. 配置模板（nginx + Java / Python / Go）

### 3.1 nginx 侧（三份严格对齐快照共用）

```nginx
# 前端：合并连续斜杠（默认 on），location / 匹配与鉴权都看规范化后的 $uri
server {
    merge_slashes on;                 # 显式写出，避免被继承覆盖（nginx.merge-slashes）
    listen 443 ssl;
    server_name app.example.com;

    # 鉴权与路由使用同一个规范化视图：$uri（不是 $request_uri）
    location /admin/ {
        auth_request /internal/authz; # 或 auth_basic / access 阶段
        proxy_pass http://backend$uri; # 传规范化视图；不要用 $request_uri
        proxy_set_header Host $host;
    }
    location / {
        proxy_pass http://backend$uri;
        proxy_set_header Host $host;
    }

    # 缓存键必须取规范化视图（$uri），避免 //report 与 /report 双键
    proxy_cache_key "$scheme$request_method$host$uri";
    # 明确拒绝 CL+TE 冲突（RFC 9112 §6.3）
    proxy_http_version 1.1;
    proxy_request_buffering on;
}
```

要点（对应 `nginx.uri-normalization`、`nginx.merge-slashes`、`nginx.proxy-pass-uri`、
`nginx.uri-vs-request-uri`）：`location` 前缀匹配、`auth_request`、`proxy_pass` 与
`proxy_cache_key` **必须使用同一个规范化视图**；`proxy_pass` 带 `$uri` 时 nginx 传递规范化
URI，带 `$request_uri` 时按 as-is 传递原始 target（这是 `laxBackendDecodes` 的成因）。

### 3.2 Java / Tomcat

```xml
<!-- conf/server.xml：%2F 默认 reject（Tomcat 10.1 / Servlet 6.1） -->
<Connector port="8080" protocol="HTTP/1.1"
           encodedSolidusHandling="reject" />
```

后端不要额外改写路径：Servlet 6.1 §3.5.2 已按「剥 `;` path parameters → 逐段 `%nn` 解码 →
删空段 → 消 dot-segment」处理；Spring Security 6.5+ 与 MVC 统一使用 `PathPatternParser`
（`spring.pathpattern` / `spring-security.pathpattern-matcher`）。对应 `strictJava`。

### 3.3 Python / Django / Werkzeug

```python
# WSGI 服务器把已解码路径放入 PATH_INFO（PEP 3333）；Werkzeug 默认 merge_slashes=True
from werkzeug.middleware.proxy_fix import ProxyFix
application = ProxyFix(application, x_for=1, x_proto=1, x_host=1)
# URLconf / 中间件不要对 PATH_INFO 或 REQUEST_URI 做二次 unquote
```

要点（`pep3333.path-info`、`werkzeug.merge-slashes`）：`PATH_INFO` 已解码，应用层不要再解码；
`APPEND_SLASH` 不改变已有路径。对应 `strictPython`。

### 3.4 Go / net/http

```go
mux := http.NewServeMux()          // Go 1.22+：方法与通配符路由、按段 unescape
mux.HandleFunc("/admin/", adminHandler)
mux.HandleFunc("/{$}", homeHandler)
// 路由比较使用 r.URL.Path（已解码）；不要对 Path 再 PathUnescape
```

要点（`go.servemux-1.22`、`go.url-path`、`go.path-clean`）：Go 1.22 `ServeMux` 对转义路径
**按段 unescape**、`%2f` 不当作分隔符、`path.Clean` 合并 `//` 与 `..`。对应 `strictGo`。

## 4. stance 配置矩阵（`Snapshot.lean`）

| 快照 | 代理策略 | 后端策略 | `proxyPassRaw` | 缓存键 | 帧处理 | `ConfigMatches` | `MechanismCorrect` | 代表反例 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `strictJava` | `servletPolicy` | `servletPolicy` | false | `$uri` | reject | ✅ | ✅ | — |
| `strictPython` | `wsgiPolicy` | `wsgiPolicy` | false | `$uri` | reject | ✅ | ✅ | — |
| `strictGo` | `goPolicy` | `goPolicy` | false | `$uri` | reject | ✅ | ✅ | — |
| `laxBackendDecodes` | `onePassPolicy`（一次解码） | `depthTwoPolicy`（双层解码） | **true** | `$uri` | reject | ❌ `policy_agreed` | ✅ | `/%252e%252e/admin` |
| `laxAgreement` | `servletPolicy`（剥 `;jsessionid`） | `wsgiPolicy`（保留 `;`） | false | `$uri` | reject | ❌ `policy_agreed` | ✅ | `/admin;jsessionid=abc/secret` |
| `laxDotSegment` | `wsgiPolicy`（消 `..`） | `noDotPolicy`（不消 `..`） | false | `$uri` | reject | ❌ `policy_agreed` | ✅ | `/public/../admin` |
| `laxNonIdem` | `nonIdemDecodePolicy` | `nonIdemDecodePolicy` | false | `$uri` | reject | ❌ `policy_idempotent` | ✅ | `/%252e%252e/admin`（二次解码改变视图） |
| `laxCacheRaw` | `wsgiPolicy` | `wsgiPolicy` | false | **`$request_uri`** | reject | ✅ | ❌ `cache_step` | `/archive//report` vs `/archive/report` |
| `looseFraming` | `wsgiPolicy` | `wsgiPolicy` | false | `$uri` | **accept** / reject | ✅ | ❌ `framing_conflict_rejected` | POST + CL + TE |

6 条 `canonicalization` 条目的判别性映射：

| 条目 | 反例配置 | 真实差异 |
| --- | --- | --- |
| `idempotent` | `laxNonIdem` | 一次性解码不幂等：`/%252e%252e/admin` 两次解码得 `/admin` |
| `canonical-agreement` | `laxAgreement` | 网关剥 `;jsessionid`、WSGI 保留分号 → 鉴权视图 ≠ 后端视图 |
| `no-differential-bypass` | `laxBackendDecodes` | `proxy_pass $request_uri` + 应用二次解码：代理视图不命中 `/admin`，后端命中 |
| `no-route-confusion` | `laxDotSegment` | nginx 消 `..`、旧应用按字面段路由：`/public/../admin` 两侧落点不同 |
| `no-cache-confusion` | `laxCacheRaw` | `proxy_cache_key …$request_uri`：`/archive//report` 与 `/archive/report` 双键同内容 |
| `no-smuggling` | `looseFraming` | 代理接受 CL+TE 冲突并转发，后端按 TE 重新分帧 |

## 5. 选型判断表

| # | 决策点 | 推荐选型 | 不这样做的后果 | 证据（矩阵 §13 / 本包定理） |
| --- | --- | --- | --- | --- |
| 1 | `proxy_pass` 传 `$uri` 还是 `$request_uri` | **`$uri`（规范化视图）**，鉴权/缓存键同用 `$uri` | 原始 target 与后端再解码组合出差分绕过 | `nginx.proxy-pass-uri`、`nginx.uri-vs-request-uri`；`laxBackendDecodes_differential_fails` |
| 2 | `merge_slashes` | **保持默认 `on`（显式写出）** | 关闭破坏前缀/正则 location，`//admin` 与 `/admin` 视图分叉 | `nginx.merge-slashes`；`strictJavaConfigMatches` |
| 3 | 后端是否二次解码/归一化 | **禁止**：解码边界单点化 | `%252e%252e` 双层解码 → 鉴权绕过 | `uri.rfc3986`；`laxBackendDecodes_not_matches` |
| 4 | 鉴权与路由是否同一匹配器 | **Servlet：同一 §3.5.2 处理链；Spring：PathPattern 统一** | 剥分号/编码斜杠视差导致「鉴权看 A、路由落 B」 | `servlet.path-processing`、`spring.pathpattern`；`laxAgreement_agreement_fails` |
| 5 | 缓存键 | **`$uri` 规范化视图**（不要 `$request_uri`） | 同一后端资源多键，缓存投毒/绕过 | `http.rfc9110`、`nginx.uri-vs-request-uri`；`laxCacheRaw_cache_confusion_fails` |
| 6 | CL+TE 冲突 | **代理侧 reject 或转发前删 `Content-Length`**，两侧一致 | 一侧 accept 一侧 reject → 请求走私 | `http.rfc9112` §6.3；`looseFraming_smuggling_fails` |
| 7 | Java 编码斜杠 | **Tomcat `encodedSolidusHandling=reject`** | `%2F` 解码成分隔符改变路由段 | `tomcat.encoded-solidus`；`strictJava` 快照 |
| 8 | 版本门槛 | Tomcat ≥10.1、Go ≥1.22、Werkzeug ≥1.0、nginx ≥1.11.12（实测 1.26） | 旧版本语义不同（Ant 匹配、ServeMux 旧语义、无 merge_slashes） | `Compat.lean` 15 条 verified 行、5 条 `versionConstraints` |

## 6. 条目 → 定理对照（`Pack.entries`，9 条）

| 条目 id | 定理（`theoremName`） | `satisfiableBy` | `discriminates` |
| --- | --- | --- | --- |
| `adapter.httpproxy-strict-java-config-matches` | `strictJavaConfigMatches` | `strictJava_config_matches_satisfiable` | `laxBackendDecodes_not_matches` |
| `adapter.httpproxy-strict-python-config-matches` | `strictPythonConfigMatches` | `strictPython_config_matches_satisfiable` | `laxAgreement_not_matches` |
| `adapter.httpproxy-strict-go-config-matches` | `strictGoConfigMatches` | `strictGo_config_matches_satisfiable` | `laxDotSegment_not_matches` |
| `adapter.httpproxy-idempotent` | `canonicalization_idempotent_instantiated` | `canonicalization_idempotent_satisfiable` | `laxNonIdem_idempotent_fails` |
| `adapter.httpproxy-canonical-agreement` | `canonicalization_canonical_agreement_instantiated` | `canonicalization_canonical_agreement_satisfiable` | `laxAgreement_agreement_fails` |
| `adapter.httpproxy-no-differential-bypass` | `canonicalization_no_differential_bypass_instantiated` | `canonicalization_no_differential_bypass_satisfiable` | `laxBackendDecodes_differential_fails` |
| `adapter.httpproxy-no-route-confusion` | `canonicalization_no_route_confusion_instantiated` | `canonicalization_no_route_confusion_satisfiable` | `laxDotSegment_route_confusion_fails` |
| `adapter.httpproxy-no-cache-confusion` | `canonicalization_no_cache_confusion_instantiated` | `canonicalization_no_cache_confusion_satisfiable` | `laxCacheRaw_cache_confusion_fails` |
| `adapter.httpproxy-no-smuggling` | `canonicalization_no_smuggling_instantiated` | `canonicalization_no_smuggling_satisfiable` | `looseFraming_smuggling_fails` |

6 条实例化定理严格保持理论包形状：

```lean
(theoremName) (tm : List (ThreatVector (deploymentMechanism strictJava).State
                          (deploymentMechanism strictJava).Event))
  (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
  (hCfg  : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
  (hCover : ThreatModelCovers (deploymentMechanism strictJava).step tm)
  : SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init (<不变量> (deploymentMechanism strictJava) strictJava.toTheory)
```

证明体用 `deploymentMechanism_correct` 提供 `hMech`，用 `strictJavaConfigMatches` 消去
`hCfg`，再调用理论包同名定理——没有引入新的公理或额外假设（`Audit.lean` 可查）。

作为可选扩展，`Theorems.lean` 第 5 节还用 `SecarchMediation` 参考机制实例化了两条中介契约
（不计入 `Pack.entries`，不改变条目数）：

```lean
complete_mediation_instantiated : (tm) (hCover) → Invariant … (CompleteMediation (referenceMechanism cfg) cfg)
no_bypass_instantiated          : (tm) (hCover) → Invariant … (NoBypass (referenceMechanism cfg) cfg)
```

`Companions.lean` 另有：6 条 `*_satisfiable`（存在机制/配置/空威胁模型使不变量成立）、
6 条 `*_discriminates`（存在配置且失败状态**可达**）、`mechanism_necessity`
（`looseFraming`：`ConfigMatches` 成立但机制契约失败 → `no_smuggling` 被破坏）、
`config_necessity`（`laxBackendDecodes`：机制契约成立但 `ConfigMatches` 失败 →
`no_differential_bypass` 被破坏）、`nonvacuity`（`strictJava` 可转发请求，模型不空转）。

## 7. Compat：15 条 verified 能力行与三态裁决

`Compat.lean` 只登记版本矩阵 §13 的 **verified** 行（draft 见 §11）：

| 能力 id | 组件 | 最低版本 | 作用 |
| --- | --- | --- | --- |
| `uri.rfc3986` | http-spec | RFC 3986 (2005) | 路径段 / 百分号编码语义基础 |
| `http.rfc9110` | http-spec | RFC 9110 (2022-06) | URI / 方法 / 缓存语义 |
| `http.rfc9112` | http-spec | RFC 9112 (2022-06) | §6.3 CL+TE 冲突 |
| `nginx.uri-normalization` | nginx | 1.26.x（1.1.12 起稳定） | location 匹配前解码 → 点段 → 合并斜杠 |
| `nginx.merge-slashes` | nginx | 1.26.x（默认 on） | 合并连续斜杠 |
| `nginx.proxy-pass-uri` | nginx | 1.26.x（1.1.12 起明确） | `proxy_pass` 的 URI 替换 / as-is 语义 |
| `nginx.uri-vs-request-uri` | nginx | 1.26.x | `$uri` 规范化视图 vs `$request_uri` 原始串 |
| `servlet.path-processing` | tomcat | 10.1.x（Servlet 6.1） | §3.5.2 路径处理顺序 |
| `tomcat.encoded-solidus` | tomcat | 10.1.x（默认 reject） | `%2F` 拒绝（400） |
| `spring.pathpattern` | spring | Spring 5.0（Boot 2.6 起默认） | 按段路径匹配 |
| `pep3333.path-info` | cpython | PEP 3333 (2010) | WSGI `PATH_INFO` / `SCRIPT_NAME` |
| `werkzeug.merge-slashes` | werkzeug | 1.0（默认 True） | 连续斜杠 308 合并 |
| `go.servemux-1.22` | go | 1.22.0 | ServeMux 方法与通配符、按段 unescape |
| `go.url-path` | go | 1.22.0 | `URL.Path` 已解码；用 EscapedPath/RawPath 回溯 |
| `go.path-clean` | go | 1.22.0 | 词法清理合并斜杠、消 `./..` |

三态裁决：

* `capabilities_applicable`：全部探测通过 → `overall capabilities (fun _ => true) = .applicable`；
* `capabilities_degraded_when_merge_slashes_missing`：`nginx.merge-slashes` /
  `werkzeug.merge-slashes` 未满足且有公开降级路径 → `degraded`；
* `capabilities_noGo_when_framing_missing`：`http.rfc9112` 未满足（硬门槛）→ `noGo`
  （`SecarchCore.noGo_of_mem` 吸收）；
* 8 条 `hardRequirements`（`uri.rfc3986`、`http.rfc9110`、`http.rfc9112`、
  `nginx.uri-normalization`、`nginx.proxy-pass-uri`、`servlet.path-processing`、
  `pep3333.path-info`、`go.servemux-1.22`）缺失即 `noGo`；`hardRequirements_applicable`
  证明全部命中时整体 `applicable`。

## 8. 前提账本（`Assumptions.lean`，9 条）

| id | kind | 内容摘要 | owner | validUntil |
| --- | --- | --- | --- | --- |
| `A-MECH-http-proxy` | mechanism | 真实 nginx/后端行为可由 `DeploymentStep` 表达；`deploymentMechanism_correct` 覆盖 13 条契约 | architecture-review | 2027-12-04 |
| `A-CFG-http-proxy` | config | 快照配置项（merge_slashes / proxy_pass / encodedSolidusHandling / PATH_INFO / ServeMux）与真实配置文件一一对应 | architecture-review | 2027-12-04 |
| `A-TM-http-proxy` | hypothesis | 威胁模型只覆盖 URL/HTTP 解析差异（差分绕过/路由混淆/缓存/走私），不含应用层业务鉴权 | architecture-review | 2027-12-04 |
| `A-VER-nginx` | version | nginx 1.26.x 的 `uri-normalization` / `merge-slashes` / `proxy-pass-uri` 行为（§13 verified） | architecture-review | 2027-06-30 |
| `A-VER-tomcat` | version | Tomcat 10.1 / Servlet 6.1 §3.5.2 + encodedSolidusHandling=reject（§13 verified） | architecture-review | 2027-06-30 |
| `A-VER-cpython` | version | CPython 3.12 + Django 5.0 + Werkzeug 3.0 的 PATH_INFO / merge_slashes（§13 verified） | architecture-review | 2027-06-30 |
| `A-VER-go` | version | Go 1.22 ServeMux / URL.Path / path.Clean（§13 verified） | architecture-review | 2027-06-30 |
| `A-TCB-http-proxy` | tcb | Lean 4.36.0 内核、`.olean` 工具链、workspace 依赖包 | architecture-review | 2027-12-04 |
| `A-COVER-http-proxy` | primitiveAssumption | 覆盖性：真实行为可由本包规范化函数/缓存键/分帧模式表达，模型外项见 `Pack.excludes` | architecture-review | 2027-12-04 |

每条前提均有非空 `ifFalse`（失效后果）与 `component`；`all_premises_have_ifFalse` /
`all_premises_bookkept` 在 `Audit.lean` 中机器检查。版本前提引用矩阵 §13 **verified** 能力 id。

版本约束（`Assumptions.versionConstraints`，5 条）：nginx ≥ 1.11.12、Tomcat ≥ 10.1、
CPython 3.12 / Django 5.0 / Werkzeug ≥ 1.0、Go ≥ 1.22.0、RFC 9110/9112（2022-06）。

## 9. 引用示例

```lean
import SecarchAdapterHttpProxy
open SecarchAdapterHttpProxy SecarchCanonicalization

-- 严格对齐部署：nginx + Tomcat
#check @SecarchAdapterHttpProxy.strictJavaConfigMatches
#check @SecarchAdapterHttpProxy.strictJavaMechanismCorrect

-- 差分绕过实例化（威胁模型为空时即「未被威胁模型覆盖」的平凡情形；
-- 传入真实威胁向量列表时即得攻击闭包下的不变量）
#check @SecarchAdapterHttpProxy.canonicalization_no_differential_bypass_instantiated

-- 反例：`proxy_pass $request_uri` + 应用二次解码的配置不满足 ConfigMatches
#check @SecarchAdapterHttpProxy.laxBackendDecodes_not_matches
#check @SecarchAdapterHttpProxy.laxBackendDecodes_differential_fails
```

## 10. 模型外内容（`Pack.pack.excludes`）

* 真实 nginx / Tomcat / CPython / Go 的源码缺陷与解析器实现 bug（本包不证明具体版本无 CVE）；
* 完整 RFC 3986 / RFC 9110 / RFC 9112 产生式（URI 文法、请求行语法只抽象为 target 字符串与视图）；
* TLS / HTTP/2 / HTTP/3 帧与多路复用（分帧只建模 CL/TE 冲突）；
* 配置漂移与人工改配（证明的是快照配置；线上漂移靠配置审计）；
* 应用层业务鉴权、会话管理、数据库授权（只建模「受保护前缀」路径级边界）；
* `MechanismCorrect` 转移前提本身（真实部署的转移一致性是登记前提 `A-MECH-http-proxy`）；
* 性能、超时、连接复用与限流；
* 真实网关 PDP/PEP 审计/决策链与 `Deployment` 状态机的映射（仅实例化 `SecarchMediation`
  参考机制的两条契约，见 §6 末段）。

## 11. 待核实（draft 行，不进入任何 `modelChecked` 条目或 `requires`）

矩阵 §13 当前 8 条 draft 行，本包**不引用**为证据，仅登记残余风险：

| draft 能力 id | 待核实内容 |
| --- | --- |
| `whatwg.url-diff-rfc3986` | WHATWG URL 与 RFC 3986 解析/序列化差异（编辑注记，未逐条对照） |
| `tomcat.path-params` | Tomcat 文档未给出 `;jsessionid` 行为与版本的明文（规范侧见 `servlet.path-processing`） |
| `wsgi.path-decoding` | PEP 3333 未明文规定 `PATH_INFO` 解码时机（「已解码」为依据 URL 重建的推断） |
| `django.encoded-slash` | Django 对 `%2F` / 重复斜杠的匹配与重定向行为未核实 |
| `flask.merge-slashes` | Flask 是否暴露/透传 Werkzeug 的 `merge_slashes` 未核实 |
| `starlette.route-decoding` | Starlette 路由对 `%2F` / 重复斜杠的解码与重定向行为未核实 |
| `fastapi.route-decoding` | FastAPI 路由解码/规范化行为（依赖 Starlette）未核实 |
| `httpd.location-decode` | httpd `<Location>` 匹配在解码前/后及编码斜杠差异未核实 |

这些能力若出现在真实部署中，需要先按矩阵 §1.6 方法取官方明文/源码证据升级为 `verified`，
再考虑加入 `Compat.capabilities` 与条目 `requires`。

## 12. 已知限制

1. 策略只在**有限字面量 token** 上建模（`%61dmin`、`%2e%2e`、`%2E%2E`、`%252e%252e`、
   `;jsessionid[=…]` 等），不是完整 percent-decoding 语法；证明的是抽象模型，不是任意 payload。
2. 受保护前缀固定 `[["admin"]]`，单主机单租户；多前缀、正则 location、命名 location 未建模。
3. 查询串只作为 target 的一部分原样保留，未建模 query 语义差异（如 `?a=/admin`）。
4. 缓存模型只建模键与请求/内容记录的对应关系，不建模 TTL、`Vary`、缓存层级与 stale 内容。
5. 帧模型只区分 CL+TE 冲突，不建模 chunked 边界、obs-fold、TE 链等其它走私面。
6. `secarch-mediation` 只对参考机制实例化了两条契约（`complete_mediation_instantiated` /
   `no_bypass_instantiated`）；真实网关的审计/决策链尚未映射到本包 `Deployment` 状态机。
7. 未在真实 nginx/Tomcat/Go 环境验证配置模板；部署前需按矩阵 §13.7 清单跑回归矩阵
   （`//a`、`/a//b`、`/a/../b`、`/a/./b`、`/%2e%2e/b`、`/a%2Fb`、`/a%252fb`、`/a;b`、
   `/a/`、`%2f` vs `%2F`、绝对形式）。
8. 证据等级为模型检查（`modelChecked`），结论上限为理论最高档 A 级，不是实测 S 级；
   版本行以 `2026-12-04` 复核为准，矩阵升级或组件大版本更新后需复核 `A-VER-*`
   与 `Pack.entries`。

## 13. 复现命令

```bash
export PATH="$HOME/.elan/bin:$PATH"

# 1) 构建（必须 0 error）
cd lean-security-architecture/packs/adapters/secarch-adapter-httpproxy
lake build
# 期望：Build completed successfully (… jobs).

# 2) 公理审计：rc=0，且只出现白名单公理
lake env lean Audit.lean
# 期望：无 error；'name' does not depend on any axioms 或 depends on axioms: [propext, …]

# 3) 包检查（结构 / 条目 / 定理存在性 / 公理 / P2）
cd ../../..
python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-httpproxy
# 期望：[PASS] packs/adapters/secarch-adapter-httpproxy (SecarchAdapterHttpProxy) — entries=9 theorems=… checked=…

# 4) 负例（可选）：确认缺少伴生定理或错误公理时检查器会失败
python3 packs/scripts/run_negative.py
```

同时确认没有改动本包之外的文件：

```bash
git status --short packs/core packs/theory packs/adapters packs/scripts packs/SPEC.md Makefile
# 期望：无输出（本包目录之外不变）
```

## 14. 评审记录

* 2026-12-04：初始版本（`0.1.0`）。理论包 `secarch-canonicalization` ≥ `0.1.0`；
  `lake build` 0 error；`Audit.lean` 公理审计通过；`check_packs.py` PASS。
* 复审触发条件：矩阵 §13 verified 行变更、nginx/Tomcat/CPython/Go 大版本升级、
  理论包接口变更（`Mechanism` / `Config` / 不变量签名）、新增真实部署快照。
