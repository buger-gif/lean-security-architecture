# secarch-canonicalization：代理与后端 URL/HTTP 解析规范化一致性理论包

`secarch-canonicalization` 是一个面向**解析器差异 / 规范化不一致**风险的可复用 Lean 4 定理包。
它把「反向代理（如 nginx）与 Java/Python/Go 后端运行时对同一个 HTTP 请求做出不同的 URL 规范化与
消息定界解释」抽象成两个解析视图（`proxyView` / `backendView`），证明：当两侧使用同一份满足幂等律的
规范化策略、且机制的迁移语义契约成立时，**不存在解析差分绕过、路由混淆、缓存键混淆与 CL/TE 消息走私**。

* 包 id：`secarch-canonicalization`，版本 `0.1.0`，格式版本 `1.3`，许可 MIT；
* 依赖：`SecarchCore`（`packs/core`），不依赖 Mathlib；
* Lean：`leanprover/lean4:v4.36.0`；
* 公理：`Audit.lean` 显示全部定理只依赖 `propext`、`Classical.choice`、`Quot.sound`（Lean 4 标准三公理），
  无 `sorry` / `admit` / 自定义公理 / `unsafe` / `partial` / `native_decide`。

## 1. 目录结构

```text
packs/theory/secarch-canonicalization/
├── lakefile.toml                     # 包名 SecarchCanonicalization，require SecarchCore path ../../core
├── lean-toolchain                    # leanprover/lean4:v4.36.0
├── .gitignore
├── SecarchCanonicalization.lean      # 入口，按序 import 全部模块
├── SecarchCanonicalization/
│   ├── Standard.lean                 # SecarchCore 元数据/类型别名
│   ├── Interface.lean                # 公开接口：RawRequest / RequestView / NormPolicy / Config /
│   │                                 #   Mechanism / MechanismCorrect / ConfigMatches / 安全不变量
│   ├── Model.lean                    # 参考小状态机：referenceConfig / referenceMechanism 及契约证明
│   ├── Threats.lean                  # 威胁向量表与捕获证明（8 条）
│   ├── Theorems/Canonicalization.lean# 六条三前提主定理 + 通用框架引理
│   ├── Companions.lean               # satisfiableBy / discriminates / 机制必要性 / 配置必要性 / 非空虚
│   └── Pack.lean                     # pack 元数据、前提账本、六条 entry 元数据
├── Audit.lean                        # 全包 #check + 逐定理 #print axioms
└── README.md
```

## 2. 范围（Scope）

**在范围内**：

* 同一原始 HTTP 请求经代理侧与后端侧两种解析/规范化产生的**视图差异**；
* 由视图差异导致的四类后果：鉴权判定与实际落点不一致（绕过）、代理路由与后端路由不一致、
  缓存键与实际后端资源不一致（缓存投毒/混淆）、CL/TE 消息定界冲突（请求走私）；
* 把规范化策略（百分号解码、点段消除、`//` 合并、反斜杠、大小写/Unicode 折叠、参数分号等）
  建模为**可配置开关与算法钩子**，并给出「两侧策略一致 + 幂等」这一可审计的充分条件。

**不在范围内**（与 `Pack.lean` 的 `excludes` 一致）：

* 不建模具体 nginx / Tomcat / CPython / Go `net/http` 的源码缺陷或 CVE——本包刻画抽象风险面，
  具体实现缺陷需由适配器与场景包举证；
* 不形式化完整 RFC 3986 URI 产生式，只保留与上述性质相关的组件；
* 不覆盖 TLS / HTTP/2 / HTTP/3 帧语义，消息定界只抽象到「Content-Length 与 Transfer-Encoding
  冲突即拒绝」；
* `MechanismCorrect`（A-MECH-canonicalization）与威胁模型覆盖（A-TM-canonicalization）是
  **未证迁移前提**，由适配器以工程证据登记；
* RFC 3986 / 9110 / 9112 只作为规范依据引用（A-STD-http），不声称证明标准本身的正确性。

## 3. 建模

### 3.1 原始请求与解析视图

```lean
structure RawRequest where      -- 原始请求（代理与后端共享同一条）
  method : String
  target : String               -- 原始 request-target，如 "/public/%2e%2e/admin"
  headers : List (String × String)
  contentLength : Option Nat
  transferEncodings : List String

structure RequestView where     -- 解析视图（两个视图来自同一 RawRequest）
  path : List String            -- 路径段列表（解码/点段/反斜杠策略作用之后）
  query : String
```

资源身份 `ResourceId := List String`，`resourceId v := v.path`。鉴权、受保护判定、路由、缓存键都以
**规范化后的资源 id** 为输入，而不是原始 target 字符串。

### 3.2 规范化：配置化而不是硬编码

`NormPolicy` 把归一化行为拆成开关与算法钩子，满足「算法可更换」原则：

```lean
structure NormPolicy where
  segmentCanon : String → String        -- 单段归一化算法钩子（解码/大小写/Unicode/尾点空格…）
  splitBackslash : String → List String -- 反斜杠切分算法钩子（是否把 '\' 当分隔符）
  mergeSlashes : Bool := true           -- 是否合并 "//"（nginx merge_slashes 语义）
  dropDotSegments : Bool := true        -- 是否消除 "." / ".."（RFC 3986 §5.2.4）
```

`normalize p raw := { path := normSegs p (segmentsOf raw), query := queryOf raw }`；
`normalizeView p v` 对已有视图再规范化。参考配置 `referenceConfig` 使用两侧一致的 `strictPolicy`；
`Config` 由 `proxyPolicy`、`backendPolicy` 与受保护前缀列表 `protectedPrefixes` 组成。

### 3.3 机制与迁移语义契约

`Mechanism` 承载状态机（`State/Event/init/step`）与语义投影：`proxyView`、`backendView`、
`isProtected`、`authz`、`cacheKey`、`framing` 以及可观测投影 `proj`（到达记录、检查记录、转发记录、
路由记录、缓存操作、帧判定记录、认证状态）。事件类型：
`arrive`（到达）、`check`（鉴权决策）、`forward`（转发）、`route`（后端路由）、
`cacheGet`/`cachePut`（缓存存取）、`frame`（帧判定）、`login`（认证）。

`MechanismCorrect M cfg` 是 13 条合取契约，核心条款：

* `proxyView_canonical` / `backendView_canonical`：两视图分别由 `cfg.proxyPolicy` / `cfg.backendPolicy` 归一化得到；
* `protected_canonical` / `cacheKey_canonical` / `authz_canonical`：受保护判定、缓存键、鉴权都只读资源 id；
* `framing_conflict_rejected`：CL/TE 冲突的请求帧判定不能为 `accept`；
* `forward_step`：只有鉴权通过（`authz s (proxyView raw) = true`）且帧判定为 `accept` 的请求才能进入转发历史；
* `route_step`：只能路由已转发的原始请求，并记录**后端视图**；
* `cache_step`：缓存键等于 `cacheKey (proxyView raw)`；
* `arrive/check/frame/login_step`：各自只按契约改写对应投影。

`ConfigMatches M cfg`：两侧归一化策略相同（`proxyPolicy = backendPolicy`）、受保护前缀列表非空且每项非空、
策略满足幂等律 `IdempotentPolicy`、机制初态投影为空。

### 3.4 三前提形状

六条主定理都采用 SPEC §5.2 的强制形状：

```lean
theorem canonicalization.no_differential_bypass …
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg  : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (…M cfg)
```

三条前提都在证明中被实际使用（不是装饰）：`hMech` 提供视图/键/帧契约与迁移改写律，`hCfg` 提供
策略一致、幂等与初态为空，`hCover` 把攻击闭包纳入迁移系统（通过
`Canonicalization.invariant_of_strong` 与 `SecarchCore.attacks_preserve_invariant`）。

## 4. 条目表

| id | 定理（`SecarchCanonicalization.` 前缀） | 不变量 | 三前提的使用方式 | 伴随定理 |
| --- | --- | --- | --- | --- |
| `canonicalization.idempotent` | `canonicalization_idempotent` | `NormalizeIdempotent` | `hCfg.policy_idempotent` 与 `hCfg.policy_agreed` 让代理视图等于幂等 `normalize`；`hMech.proxyView_canonical` 给出视图定义；`hCover` 用于攻击闭包 | `…_idempotent_satisfiable` / `…_idempotent_discriminates` |
| `canonicalization.canonical-agreement` | `canonicalization_canonical_agreement` | `CanonicalAgreement` | `hCfg.policy_agreed` + 两侧 `*_canonical` 契约得到 `proxyView = backendView`；`hCover` 覆盖攻击闭包 | `…_canonical_agreement_satisfiable` / `…_canonical_agreement_discriminates` |
| `canonicalization.no-differential-bypass` | `canonicalization_no_differential_bypass` | `NoDifferentialBypass` | `hMech.forward_step` 给出仅鉴权通过+帧接受才转发；`hMech.protected_canonical` / `authz_canonical` 让受保护判定只读资源 id；`hCfg` 保证两视图同源同策略；`hCover` 建模攻击 | `…_no_differential_bypass_satisfiable` / `…_no_differential_bypass_discriminates` |
| `canonicalization.no-route-confusion` | `canonicalization_no_route_confusion` | `NoRouteConfusion` | `hMech.route_step` 记录后端视图且只路由已转发请求；两侧视图一致由 `hCfg`+`hMech` 得；`hCover` 保证历史由真实迁移产生 | `…_no_route_confusion_satisfiable` / `…_no_route_confusion_discriminates` |
| `canonicalization.no-cache-confusion` | `canonicalization_no_cache_confusion` | `NoCacheConfusion`（归纳加强为 `NoCacheConfusion ∧ CacheKeyCanonical`） | `hMech.cache_step` 让键由代理视图决定；`hMech.cacheKey_canonical` 做「后端资源相同 ⇒ 代理资源相同」的桥接；`hCfg` 保证两视图一致；`hCover` 的缓存变体攻击 | `…_no_cache_confusion_satisfiable` / `…_no_cache_confusion_discriminates` |
| `canonicalization.no-smuggling` | `canonicalization_no_smuggling` | `NoSmuggling` | `hMech.forward_step` 要求 `framing raw = .accept`；`hMech.framing_conflict_rejected` 说明冲突请求不可能被接受，二者合取即矛盾 | `…_no_smuggling_satisfiable` / `…_no_smuggling_discriminates` |

六条 entry 元数据见 `SecarchCanonicalization/Pack.lean`：`layer := "proxy"`（数据面代理/网关层），
`status := .modelChecked`，`confidence := .verified`，`evidenceSubject := some .model`，
`theoremName` 指向真实常量，`satisfiableBy` / `discriminates` 指向 `Companions.lean` 中的伴随定理。

## 5. 威胁向量与捕获证明（Threats.lean）

威胁向量建模为「一次真实迁移 + 具体攻击载荷」：`attack := rawAttack target kind` 表示存在一条
`ReferenceStep referenceConfig` 迁移，其事件的描述种类为 `kind` 且请求 target 等于给定载荷。
`threatModel_covers` 证明参考机制捕获全部 8 条向量（每条都是一次真实可执行迁移，不是空真）。

| 向量 id | 攻击载荷（示意） | 现实差异动机 | 捕获证明 |
| --- | --- | --- | --- |
| `pct-dot-dot-traversal` | `/public/%2e%2e/admin` | 代理不解码、后端解码 `%2e%2e` 后消除点段 | `threatModel_covers`（forward 迁移） |
| `pct-encoded-slash` | `/admin%2fsecret` | Tomcat `allowEncodedSlash`、WSGI `PATH_INFO` 解码差异 | `threatModel_covers` |
| `backslash-separator` | `/admin\secret` | Windows/IIS 把 `\` 当分隔符，POSIX 不 | `threatModel_covers` |
| `double-encoding` | `/%252e%252e/admin` | 一次解码 vs 两次解码差异 | `threatModel_covers` |
| `dot-segment-normalization` | `/./admin/../admin` | `path.Clean` / `remove_dot_segments` 时机不同 | `threatModel_covers`；`threat_dotSegment_not_forwarded_empty`（一致性配置下该请求不会被转发） |
| `case-unicode-fold` | `/ADMIN/%ef%bc%a1` | 大小写/Unicode 折叠（NFKC）差异 | `threatModel_covers` |
| `cache-key-encoding-variant` | `/a//b` vs `/a/b` | 缓存键取原始 target，同一后端资源产生不同键 | `threatModel_covers`；`threat_cache_variant_same_key`、`threat_cacheVariant_enabled` |
| `cl-te-framing-smuggling` | `Content-Length` + `Transfer-Encoding: chunked` | RFC 9112 CL/TE 定界冲突（CL.TE / TE.CL） | `threatModel_covers`；`threat_smuggling_forward_rejected`（一致性配置下冲突请求无法被转发） |

另有 `threat_pctDotDot_forward_enabled` 作为「正常编码变体在一致性配置下可被放行」的正向对照，
说明覆盖不是靠禁止一切请求来实现的。

## 6. 判别案例（discriminates）与真实差异的对应

每条 entry 的 `discriminates` 构造「配置错配或机制退化 + 真实可达状态」，使对应不变量失败；
这正是现实中 nginx 与 Java/Python/Go 后端产生差异的抽象形式（定理不把具体实现漏洞算进结论）：

1. **解析差分绕过（no-differential-bypass）**：`badDifferentialConfig` 代理侧 `strictPolicy`（不解码
   `%61`）、后端侧 `laxPolicy`（`%61dmin` 解码为 `admin`）。请求 `/%61dmin` 被代理视图判为不受保护而放行，
   后端视图落到受保护的 `admin` → `stDifferentialForward` 状态违反 `NoDifferentialBypass`。
   现实对应：nginx 不做百分号解码直接转发，而 Tomcat / 部分框架在路由前解码 `%61`。
2. **路由混淆（no-route-confusion）**：同一错配配置下，`route` 记录的后端视图是 `admin`，而代理对同一
   原始请求的视图是 `%61dmin`，二者资源 id 不同 → `stDifferentialRouted` 违反 `NoRouteConfusion`。
   现实对应：代理按未解码路径匹配 `location`，后端按 `path.Clean` 后路径匹配 servlet/路由。
3. **缓存键混淆（no-cache-confusion）**：`/%61dmin` 与 `/admin` 在后端是同一资源，但代理侧缓存键来自
   不同视图 → `stCacheBoth` 违反 `NoCacheConfusion`。现实对应：CDN/nginx 缓存键取原始 URI，而
   Java 容器把 `%61` 解码后路由到同一 handler。
4. **规范化一致失败（canonical-agreement）**：`badAgreementConfig` 后端在受保护面上把 `admin` 重映射为
   `admin2`（大小写/别名/尾点风格差异），代理视图判为受保护但两侧资源 id 不同 → `CanonicalAgreement` 失败。
   现实对应：大小写折叠、尾点/尾空格、Unicode 归一化（NFKC）在两侧处理不一致。
5. **规范化幂等失败（idempotent）**：`nonIdemConfig` 使用非幂等归一化（`admin ↔ x` 反复翻转），
   再次规范化会改变资源 id → `NormalizeIdempotent` 失败。现实对应：重复解码/重复点段消除导致的
   「二次规范化改变判定」。
6. **消息走私（no-smuggling）**：`looseMechanism` 的帧判定接受 CL/TE 冲突请求，并允许其被转发 →
   `stSmuggled` 违反 `NoSmuggling`。现实对应：代理与后端对 `Transfer-Encoding` 优先级/忽略规则的差异。

同时 `mechanism_necessity` 证明「配置匹配但机制契约退化」会破坏不变量，`config_necessity` 证明
「机制契约成立但两侧配置不一致」会破坏不变量——两者说明机制必要性与配置必要性都不是空真；
`nonvacuity` 与 `reference_effect_reachable` 给出参考机制上的非空虚可达见证。

## 7. 为什么能对应 nginx vs Java/Python/Go 的真实差异

模型保留的是各实现真正会分歧的**规范化决策点**，并把这些决策点变成 `NormPolicy` 的可配置钩子：

* **nginx**：`merge_slashes on`（默认合并 `//`）、`proxy_pass` 默认不解码 `%2f`/`%2e`，`location`
  匹配基于未解码 URI；`merge_slashes off` 时 `//` 保留。模型里对应 `mergeSlashes` 开关与
  `segmentCanon` 的「不解码」实现。
* **Java（Tomcat 等）**：容器层做 URI 规范化（解码 `%2e`、点段消除），`allowEncodedSlash` 决定
  `%2f` 是否放行，路径参数 `;jsessionid=` 在匹配 servlet 前被剥离——这正是「后端视图与代理视图不同源」
  的现实版本，对应 `splitBackslash`/`segmentCanon` 钩子与「参数分号」策略。
* **Go `net/http`**：`URL.Path` 解码、`path.Clean` 与 `ServeMux` 的重定向/清理行为，使代理看到的
  `//a/../b` 与后端实际处理的路径不同，对应 `dropDotSegments` 与 `mergeSlashes` 的组合差异。
* **Python WSGI**：`PATH_INFO` 是否已解码取决于前置服务器（gunicorn/waitress/等）与框架，
  同一部署中代理与后端可能各解码一次或零次，对应 `segmentCanon` 的「解码层数」钩子与 `IdempotentPolicy`
  要求的幂等律。

本包**不对任何具体实现下结论**：它证明的是「当适配器把两视图与迁移契约如实映射到上述模型、且配置
满足 `ConfigMatches` 时，四类解析差异风险不会出现」；某实现是否满足前提，由适配器逐条登记
（A-MECH-canonicalization / A-TM-canonicalization），不属于本包结论。

## 8. 引用用法

作为定理包引用（版本化、条目级引用）：

```text
secarch-canonicalization@0.1.0#canonicalization.no-differential-bypass
secarch-canonicalization@0.1.0#canonicalization.no-route-confusion
secarch-canonicalization@0.1.0#canonicalization.no-cache-confusion
secarch-canonicalization@0.1.0#canonicalization.no-smuggling
secarch-canonicalization@0.1.0#canonicalization.canonical-agreement
secarch-canonicalization@0.1.0#canonicalization.idempotent
```

在 Lean 项目中引用：

```lean
import SecarchCanonicalization
open SecarchCanonicalization

-- 引入某条条目定理及其三前提
#check @SecarchCanonicalization.canonicalization_no_differential_bypass
#check @SecarchCanonicalization.canonicalization_no_differential_bypass_satisfiable
#check SecarchCanonicalization.threatModel_covers
```

`Pack.lean` 中提供 `pack.cite "canonicalization.no-differential-bypass"` 与 `entriesIn`、
`categoryIndex` 便于工具链按类别索引。

## 9. 验证

```bash
cd packs/theory/secarch-canonicalization
export PATH="$HOME/.elan/bin:$PATH"
lake build                      # 25 jobs，0 warning、0 error
lake env lean Audit.lean        # 全包 #check + 逐定理 #print axioms，通过

cd ../../../  # 回到 skill 根
python3 packs/scripts/check_packs.py --pack packs/theory/secarch-canonicalization
```

审计结论：`Audit.lean` 覆盖 7 个模块的 187 条公开声明与 87 条定理的 `#print axioms`，全部定理只依赖
`propext` / `Classical.choice` / `Quot.sound`，或「不依赖任何公理」；无 `sorry` / `admit` / 自定义公理。

## 10. 前提与已知限制

| 前提 | 内容 | 失效影响 |
| --- | --- | --- |
| `A-MECH-canonicalization` | 具体机制满足 `MechanismCorrect`（两侧视图由同一原始请求各自规范化、判定/键只读规范化资源 id、CL/TE 冲突拒绝、各事件按契约迁移） | 六条主定理全部失去依据（迁移语义不再约束历史） |
| `A-CFG-canonicalization` | 配置满足 `ConfigMatches`（两侧策略一致、前缀列表良构、策略幂等、初态投影为空） | 六条主定理全部失去依据（两视图可能不同源） |
| `A-TM-canonicalization` | 威胁模型覆盖（8 条向量都被机制 step 捕获） | 主定理攻击闭包缩小，覆盖性结论失效（证明仍成立但意义减弱） |
| `A-STD-http` | RFC 3986/9110/9112 作为规范依据 | 归一化开关集合与消息定界语义失去公开参照，需重新论证模型选择 |

已知限制：

1. 不建模具体实现缺陷/CVE；模型与实现的符合性由适配器以工程证据登记（未证迁移前提）。
2. 不形式化完整 RFC URL 语法；`RawRequest` 只保留与本包性质相关的字段。
3. 消息定界只抽象到「CL/TE 冲突即拒绝」，不覆盖整条 HTTP/1.1 解析器状态机，也不覆盖 H2/H3。
4. 缓存只建模键的规范化来源，不建模 `Vary`、缓存指令、TTL、共享缓存分区等行为。
5. 不变量是安全性的**充分条件**而非必要条件：即使不满足 `ConfigMatches`，具体实现也可能通过其它
   防御（如双重校验）避免绕过；判别案例展示的是「离开充分条件即可构造反例」。
6. 参考机制是小状态机（`Proj` 投影），不是生产实现；`satisfiableBy`/`discriminates` 证明的是
   不变量的非空虚性与必要性，不是对任何产品的安全认证。

## 11. 许可

MIT。
