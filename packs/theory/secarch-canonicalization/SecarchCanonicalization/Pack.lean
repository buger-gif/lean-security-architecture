import SecarchCanonicalization.Standard

/-!
# SecarchCanonicalization.Pack —— 包清单、前提账本与条目索引

本文件是 `secarch-canonicalization` 定理包的机器可读清单（SPEC §9）：

* `pack`：包级元数据（id / 版本 / 分类 / 许可 / 评审日期 / 模型外排除）；
* `premises`：前提账本（v1.3）——机制符合性、配置匹配、威胁模型覆盖、
  HTTP 标准依据四条前提；
* `entries`：六条规范化一致性安全性质条目的元数据；`theoremName` 指向真实
  Lean 常量，`Audit.lean` 会逐条做 `#print axioms`，元数据与证明不允许脱节。

六条定理都以 SPEC §5.2 的三前提形状给出：
`hMech : MechanismCorrect M cfg`、`hCfg : ConfigMatches M cfg`、
`hCover : SecarchCore.ThreatModelCovers M.step tm`，
结论为攻击闭包 `∃ tv ∈ tm, tv.attack s e s'` 下的不变式。

本包面向的公开问题域是：反向代理（如 nginx）与 Java/Python/Go 后端运行时
对同一 HTTP 请求的 URL 解析、路径规范化与消息定界不一致，导致鉴权绕过、
缓存投毒与请求走私；定理只讨论“规范化视图一致性 + 迁移语义契约”层面的
充分条件，不断言任何具体产品的实现缺陷。
-/

namespace SecarchCanonicalization

/-- 包清单。`categories` 为本包在定理分类学中使用的类别标签：
`canonicalization`（规范化）、`request-routing`（请求路由）、
`http-semantics`（HTTP 语义）。 -/
def pack : PackMeta :=
  { id := "secarch-canonicalization"
    title := "SecarchCanonicalization：代理与后端 URL/HTTP 解析规范化一致性的不可绕过、无路由混淆、无缓存混淆、无请求走私理论包"
    version := "0.1.0"
    categories := ["canonicalization", "request-routing", "http-semantics"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "不建模具体 nginx / Tomcat / CPython / Go net/http 源码缺陷或 CVE：本包只刻画“规范化视图不一致”这一抽象风险面，具体实现缺陷需由适配器与场景包举证。",
        "不形式化 URL 语法的完整 RFC 规则：模型只保留与本包性质相关的组件（路径段、查询串、百分号解码、点段、反斜杠、大小写/Unicode 折叠、参数分号），不做 URI 产生式级的形式化。",
        "不覆盖 TLS / HTTP/2 / HTTP/3 的全部帧语义：帧层只抽象到“Content-Length 与 Transfer-Encoding 冲突即拒绝”这一消息定界性质，不建模 H2 头部压缩、流优先级、H3 QUIC 语义。",
        "MechanismCorrect 为未证迁移前提（A-MECH-canonicalization）：具体网关/后端两侧解析器与抽象模型的符合性由适配器以工程证据登记，不在本包内证明。",
        "威胁模型覆盖（ThreatModelCovers）是假设而非结论（A-TM-canonicalization）：具体机制的威胁向量是否被抽象迁移捕获由适配器/场景包逐条登记。",
        "RFC 3986 / RFC 9110 / RFC 9112 只作为规范依据引用（A-STD-http），本包不声称证明这些标准本身的正确性，也不把标准中的可选行为固化为唯一正确实现。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id，供引用闭合校验。 -/
def premises : List Premise :=
  [ { id := "A-MECH-canonicalization"
      kind := .mechanism
      statement :=
        "具体机制满足 MechanismCorrect：(1) proxyView / backendView 分别由配置中的代理侧 / 后端侧规范化策略计算，两侧同源于同一原始请求；(2) 受保护判定、鉴权判定、缓存键都只读规范化资源 id（路径段列表）；(3) CL/TE 冲突的请求不被接受；(4) 各事件迁移只按契约改写对应投影——到达只追加到达记录、检查记录代理视图与判定、转发要求鉴权通过且帧判定接受、路由只路由已转发的原始请求并记录后端视图、缓存键由代理规范化视图决定、帧判定只追加判定记录、登录只置认证状态。"
      owner := "architecture-review"
      evidence :=
        "E2：本包 Model.lean 给出参考机制见证（referenceMechanism_correct）；具体网关/后端解析器的符合性由适配器以工程证据登记。"
      validUntil := "2027-12-04"
      ifFalse := ["canonicalization.idempotent", "canonicalization.canonical-agreement",
                  "canonicalization.no-differential-bypass", "canonicalization.no-route-confusion",
                  "canonicalization.no-cache-confusion", "canonicalization.no-smuggling"] }
    , { id := "A-CFG-canonicalization"
        kind := .config
        statement :=
          "配置快照满足 ConfigMatches：(1) 代理侧与后端侧使用同一份规范化策略（解码、点段消除、斜杠合并、反斜杠处理、大小写/Unicode 折叠、参数分号等开关一致）；(2) 受保护前缀列表非空且每个前缀都是非空段列表；(3) 规范化策略满足幂等律（段归一化函数是幂等的，且其固定点上的反斜杠切分是恒等）；(4) 机制初始状态的投影为空历史。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Companions.lean 给出参考配置见证（referenceConfig_matches）；配置快照由适配器逐项核对生成，两侧策略一致性需部署评审确认。"
        validUntil := "2027-12-04"
        ifFalse := ["canonicalization.idempotent", "canonicalization.canonical-agreement",
                    "canonicalization.no-differential-bypass", "canonicalization.no-route-confusion",
                    "canonicalization.no-cache-confusion", "canonicalization.no-smuggling"] }
    , { id := "A-TM-canonicalization"
        kind := .hypothesis
        statement :=
          "威胁模型覆盖：条目使用的威胁向量列表被抽象迁移捕获——路径穿越 %2e%2e、编码斜杠 %2f、反斜杠分隔、双重编码、点段/尾点空格、大小写与 Unicode 折叠差异、缓存键编码变体、CL/TE 消息定界走私，都由机制 step 产生；具体机制的威胁向量集合需由适配器逐条证明 Captured（本包 threatModel_covers 给出参考机制的覆盖见证）。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Threats.lean 给出 threatModel_covers 见证；具体机制向量的登记与覆盖由适配器/场景包举证。"
        validUntil := "2027-12-04"
        ifFalse := ["canonicalization.idempotent", "canonicalization.canonical-agreement",
                    "canonicalization.no-differential-bypass", "canonicalization.no-route-confusion",
                    "canonicalization.no-cache-confusion", "canonicalization.no-smuggling"] }
    , { id := "A-STD-http"
        kind := .primitiveAssumption
        statement :=
          "规范依据：本包把 RFC 3986（URI 通用语法与 §5.2.4 点段消除、§6 规范化）、RFC 9110（HTTP 语义）、RFC 9112（HTTP/1.1 消息语法与 §6.3 CL/TE 定界）作为公开标准参照，用于界定归一化开关的候选集合与消息定界语义；不声称证明这些标准正确，也不把标准允许的可选行为（如是否解码 %2f、是否合并斜杠、是否折叠大小写）固化为唯一正确实现。"
        owner := "architecture-review"
        evidence :=
          "E1：公开标准原文（RFC 3986 / RFC 9110 / RFC 9112）；标准语义与模型开关的对应关系见 README.md 条目表与威胁向量表。"
        validUntil := "2027-12-04"
        ifFalse := ["canonicalization.idempotent", "canonicalization.canonical-agreement",
                    "canonicalization.no-differential-bypass", "canonicalization.no-route-confusion",
                    "canonicalization.no-cache-confusion", "canonicalization.no-smuggling"] } ]

/-- 条目元数据。`theoremName` 指向 Theorems/Canonicalization.lean 中的三前提定理；
`satisfiableBy` / `discriminates` 指向 Companions.lean 中的伴随定理。 -/
def entries : List Entry :=
  [ { id := "canonicalization.idempotent",
      theoremName := "SecarchCanonicalization.canonicalization_idempotent",
      layer := "proxy",
      category := "canonicalization",
      statement := "规范化幂等：在配置策略满足幂等律且代理视图由该策略计算的前提下，任意可达状态下代理视图都已是规范形式——再次规范化不会改变资源 id（路径段列表），因此“编码一次/编码两次”不会在代理侧产生新的视图。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "两侧解析器（代理与后端）与抽象 normalize 的符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_idempotent_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_idempotent_discriminates"],
      threatModel := ["dot-segment-normalization", "backslash-separator"],
      source := "RFC 3986 §5.2.4 / §6（点段消除与规范化）；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" },
    { id := "canonicalization.canonical-agreement",
      theoremName := "SecarchCanonicalization.canonicalization_canonical_agreement",
      layer := "proxy",
      category := "canonicalization",
      statement := "规范化一致：配置两侧策略一致且幂等时，对任意原始请求，只要代理视图判定为受保护资源，代理与后端就把该请求归一到同一个资源 id（路径段列表）——“代理看到的是受保护面、后端落到别处”的语义分歧不存在。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "两侧解析器与抽象 normalize 的符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_canonical_agreement_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_canonical_agreement_discriminates"],
      threatModel := ["case-unicode-fold", "dot-segment-normalization"],
      source := "RFC 3986 §6（规范化等价）；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" },
    { id := "canonicalization.no-differential-bypass",
      theoremName := "SecarchCanonicalization.canonicalization_no_differential_bypass",
      layer := "proxy",
      category := "request-routing",
      statement := "无解析差分绕过：在任意可达状态下，凡被代理放行并转发给后端的原始请求，若后端视图判定其落点受保护，则代理视图同样判定为受保护，且两侧资源 id 相同——“代理放行、后端越权落点”的鉴权绕过不出现。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "鉴权判定只读规范化资源 id 的机制符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_no_differential_bypass_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_no_differential_bypass_discriminates"],
      threatModel := ["pct-dot-dot-traversal", "double-encoding", "pct-encoded-slash",
                      "backslash-separator"],
      source := "OWASP WSTG-CONF-07（路径穿越/访问控制绕过）；nginx merge_slashes 与 %2f 解码策略、Tomcat allowEncodedSlash、WSGI PATH_INFO 语义；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" },
    { id := "canonicalization.no-route-confusion",
      theoremName := "SecarchCanonicalization.canonicalization_no_route_confusion",
      layer := "proxy",
      category := "request-routing",
      statement := "无路由混淆：在任意可达状态下，后端路由历史中每条记录的落点资源 id 都等于代理对同一原始请求规范化后的资源 id——路由判定与鉴权判定使用同一规范化视图时，代理以为的路由目标与后端实际落点一致。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "代理 route 记录后端视图的机制符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_no_route_confusion_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_no_route_confusion_discriminates"],
      threatModel := ["dot-segment-normalization", "pct-encoded-slash", "backslash-separator"],
      source := "RFC 3986 §5.2.4（remove_dot_segments）；Go path.Clean、Tomcat 路径参数 `;`、Python WSGI PATH_INFO 语义差异；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" },
    { id := "canonicalization.no-cache-confusion",
      theoremName := "SecarchCanonicalization.canonicalization_no_cache_confusion",
      layer := "proxy",
      category := "http-semantics",
      statement := "无缓存混淆：在任意可达状态下，缓存历史中任意两条记录若后端视图给出的落点资源 id 相同，则它们的缓存键相同——同一后端资源的编码变体不会因代理侧视图差异产生不同缓存键，缓存投毒与缓存键混淆不出现。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "缓存键只由规范化资源 id 决定的机制符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_no_cache_confusion_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_no_cache_confusion_discriminates"],
      threatModel := ["cache-key-encoding-variant", "double-encoding"],
      source := "RFC 9110 §3.2 / §4（缓存键与目标 URI 规范化）；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" },
    { id := "canonicalization.no-smuggling",
      theoremName := "SecarchCanonicalization.canonicalization_no_smuggling",
      layer := "proxy",
      category := "http-semantics",
      statement := "无消息走私：在任意可达状态下，被转发的原始请求都不存在 Content-Length 与 Transfer-Encoding 的定界冲突（冲突请求在帧判定即被拒绝，无法进入转发历史）——代理与后端对消息边界的解释一致，CL.TE / TE.CL 走私不出现。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-canonicalization", "A-CFG-canonicalization",
                      "A-TM-canonicalization", "A-STD-http"],
      tcb := ["Lean 4 内核与 SecarchCore.Invariant / Reachable 语义",
              "帧判定“冲突即拒绝”的机制符合性（适配器举证）"],
      premises := [{ premiseId := "A-MECH-canonicalization", binder := "hMech" },
                   { premiseId := "A-CFG-canonicalization", binder := "hCfg" },
                   { premiseId := "A-TM-canonicalization", binder := "hCover" }],
      satisfiableBy := some "SecarchCanonicalization.canonicalization_no_smuggling_satisfiable",
      discriminates := ["SecarchCanonicalization.canonicalization_no_smuggling_discriminates"],
      threatModel := ["cl-te-framing-smuggling"],
      source := "RFC 9112 §6.3（CL/TE 定界与请求走私）；packs/theory/secarch-canonicalization/SecarchCanonicalization/Theorems/Canonicalization.lean",
      reviewedAt := "2026-12-04" } ]

/-- 按类别过滤条目。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun e => e.category == category)

/-- 条目类别索引。 -/
def categoryIndex : List String :=
  entries.map (fun e => e.category) |>.eraseDups

/-- 引用串示例：`pack.cite` 生成稳定的包内引用。 -/
example : pack.cite "canonicalization.no-differential-bypass" =
    "secarch-canonicalization@0.1.0#canonicalization.no-differential-bypass" := rfl

end SecarchCanonicalization
