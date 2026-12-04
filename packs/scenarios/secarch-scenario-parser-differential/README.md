# Secarch Scenario — Parser Differential

> nginx 反向代理 + Java(Tomcat) / Python(WSGI) / Go(net/http) 后端的 URL/HTTP
> 解析差异场景：把「代理视图判不受保护、后端视图解码后落到受保护资源」这类
> 跨后端解析差异，端到端建模为「鉴权绕过、路由混淆、缓存投毒、请求走私」四类
> 威胁，并在 Lean 中证明严格配置下不可达。

| 字段 | 值 |
| --- | --- |
| 包 id | `secarch-scenario-parser-differential` |
| Lean 包名 | `SecarchScenarioParserDifferential` |
| 版本 | `0.1.0` |
| 许可证 | MIT |
| 评审日期 | `2026-12-04` |
| 层 | `scenario` |
| 依赖 | `SecarchCore`、`SecarchCanonicalization`、`SecarchMediation`、`SecarchAdapterHttpProxy` |
| 工具链 | `leanprover/lean4:v4.36.0`（无 Mathlib） |

---

## 1. 部署拓扑

```text
                        ┌───────────────────────────────┐
                        │            攻击者              │
                        └───────────────┬───────────────┘
                                        │ 任意 target（编码/双编码/;jsessionid/CL+TE…）
                                        ▼
┌───────────────────────────────────────────────────────────────────┐
│ nginx 1.26（reverse proxy）                                        │
│  · merge_slashes on                                               │
│  · proxy_pass $uri  （严格） / $request_uri（宽松）                │
│  · 鉴权视图：normalize(proxyPolicy, raw)                           │
│  · 缓存键：cacheKeyOf(proxyView(raw))  （严格） / raw.target（宽松）│
│  · CL+TE 冲突：reject（严格） / accept（宽松）                     │
└───────────┬──────────────────┬──────────────────┬────────────────┘
            │                  │                  │
            ▼                  ▼                  ▼
┌────────────────────┐ ┌────────────────────┐ ┌────────────────────┐
│ Java / Tomcat 10.1 │ │ Python / WSGI 3.12 │ │ Go net/http 1.22   │
│ servletPolicy      │ │ wsgiPolicy         │ │ goPolicy           │
│ 解码一次 / 剥;参数  │ │ PATH_INFO 一次解码  │ │ URL.Path 已解码     │
│ encodedSolidus=    │ │ merge_slashes=true │ │ path.Clean 清理     │
│   reject           │ │ append_slash=true  │ │ 点段               │
└────────────────────┘ └────────────────────┘ └────────────────────┘
```

**组合模型**（`TM.lean`）：

* `ScenarioState` 把三个 `MechanismState` 并列；
* `ScenarioEvent = .java e | .python e | .go e`，`ScenarioStep` 允许**一个后端前进、
  另外两个后端冻结**（交错语义）；
* 同一原始请求 `RawRequest` 投影到三个后端视图：`normalize(proxyPolicy, raw)` 与
  `normalize(backendPolicy, raw)`；严格部署下二者相等，宽松部署下不同——差异即攻击面；
* 「同一请求在不同后端落到不同资源」由 `landedOf d raw = resourceId (backendViewActual d raw)`
  直接表达，且 `ScenarioStep.forward` 会把落点记入 `proj.landed`/`upstream`。

## 2. 威胁表（7 条向量，全部 Captured）

| id | 类别 | 差异面 | 攻击样本 | 捕获定理 |
| --- | --- | --- | --- | --- |
| `TM-PD-AUTHZ-BYPASS`（PD-TV-01） | AUTHZ-BYPASS | 代理视图未命中保护前缀，Tomcat 解码后落到 `/admin` | `/%61dmin/secret` | `captured_pd01` |
| `TM-PD-DOUBLE-DECODE`（PD-TV-02） | DOUBLE-DECODE | 一次解码后成为 `%2e%2e`，后端二次规范化穿越 | `/%252e%252e/admin` | `captured_pd02` |
| `TM-PD-ROUTE-CONFUSION`（PD-TV-03） | ROUTE-CONFUSION | Servlet 剥 `;jsessionid`、WSGI 保留，路由/鉴权视图错配 | `/admin;jsessionid=abc/secret` | `captured_pd03` |
| `TM-PD-CACHE-POISON`（PD-TV-04） | CACHE-POISON | 缓存键按代理规范化视图，后端按解码路径落点，多键/跨用户 | `//archive/report` vs `/archive/report` | `captured_pd04`（变体 `rawCacheA/rawCacheB`） |
| `TM-PD-SMUGGLING`（PD-TV-05） | SMUGGLING | CL+TE 冲突被接受并转发、后端按另一语义分帧 | `POST /smuggle`（CL 6 + TE chunked） | `captured_pd05` |
| `TM-PD-CASE-FOLD`（PD-TV-06） | CASE-FOLD | 大小写/Unicode 折叠差异 | `/ADMIN/%ef%bc%a1` | `captured_pd06` |
| `TM-PD-MERGED-SLASH`（PD-TV-07） | MERGED-SLASH | nginx `merge_slashes on` 与后端合并语义不一致 | `//admin/secret` | `captured_pd07` |

每条向量的攻击谓词为 `shape ∧ ScenarioStep`：`shape` 刻画恶意事件形状（对哪个
后端、发什么事件、带哪个原始 target），`ScenarioStep` 要求它确实是本场景模型中
的一步迁移。`Captured`（`TM.lean` §4）因此是「模型覆盖该攻击步」的直接证明；
`Coverage.lean` §2 进一步给出**逐向量可达性见证**（在严格或宽松实例上构造具体
`Reachable` 链），说明捕获不是空洞的。

## 3. 覆盖论证

```text
单体定理（适配器）           分量覆盖（本包 Coverage.lean）        组合桥接
─────────────────           ─────────────────────────────         ────────
strictJavaMechanismCorrect ─┐
strictPythonMechanismCorrect┼→ component_mechanism_correct_* ─┐
strictGoMechanismCorrect ───┘                                │
strict*ConfigMatches ───────→ component_config_matches_*  ────┼→ coverage
view_agreement (理论包) ────→ component_view_agreement_*  ────┤   (tl) :
captured_pd01..07 ─────────→ coverage_pd01..07 ────────────────┘   ThreatModelCovers
                                                                    (ScenarioStep tl)
                                                                    (tm tl)
```

* `coverage (tl) : ThreatModelCovers (ScenarioStep tl) (tm tl)`——`tm` 非空、逐向量捕获；
* `attack_closure_subset_step`——攻击闭包 ⊆ 场景迁移（TASK 要求的「攻击闭包子集」）；
* `attack_closure_nonempty`——存在具体的可达攻击实例；
* `pd_tv01..07_reachable`——每类攻击都有具体 `Reachable` 见证；
* `coverage_tm_length = 7`、`coverage_tm_nonempty`——威胁模型非空。

## 4. 端到端结论

**证明结构**：端到端定理形状统一为

```lean
theorem scenario_parser_differential_<name>
    (hMechJ : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hMechP : MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory)
    (hMechG : MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory)
    (hCover : ThreatModelCovers (ScenarioStep strictTriple) (tm strictTriple)) :
    Invariant (AttackClosure strictTriple) (scenarioInit strictTriple) (组合谓词)
```

其中：

1. `hCover` 把攻击闭包每步化为 `ScenarioStep`（`attack_closure_le_scenario_step`）；
2. `reachable_mono` 把攻击闭包可达性提升为场景可达性；
3. `reachable_java/python/go` 把状态投影到三个后端机制状态（帧等式保持）；
4. 理论包六条 `canonicalization_*` 定理经「全迁移威胁模型」实例化得到组件级
   不变量 `component_*`；配置前提由适配器常量（`strictJavaConfigMatches` 等）
   直接消去——与 `gateway-authn` / `multitenant-agent` 的消费方式一致，不虚构
   `hCfg` binder。

| 定理 | 结论 | 后端 |
| --- | --- | --- |
| `scenario_parser_differential_no_differential_bypass` | 授权绕过不可能（`NoDifferentialBypass`） | Java+Python+Go |
| `scenario_parser_differential_no_route_confusion` | 路由混淆不可能（`NoRouteConfusion`） | Java+Python+Go |
| `scenario_parser_differential_no_cache_confusion` | 缓存投毒不可能（`NoCacheConfusion`） | Java+Python+Go |
| `scenario_parser_differential_no_smuggling` | 请求走私不可能（`NoSmuggling`） | Java+Python+Go |
| `scenario_parser_differential_normalize_idempotent` | 规范化幂等（`NormalizeIdempotent`） | Java+Python+Go |
| `scenario_parser_differential_canonical_agreement` | 视图一致（`CanonicalAgreement`） | Java+Python+Go |
| `scenario_parser_differential_strict_java` | 绕过 + 路由混淆不可能 | Java |
| `scenario_parser_differential_strict_python` | 视图一致 + 路由混淆不可能 | Python |
| `scenario_parser_differential_strict_go` | 幂等 + 绕过不可能 | Go |
| `scenario_parser_differential_all_properties` | 六类性质聚合 | 三后端 |

**见证与反例**（算法/版本无关）：

| 定理 | 作用 |
| --- | --- |
| `scenario_parser_differential_lax_bypass_witness` | `laxBackendDecodes` 下可达状态违反 `NoDifferentialBypass`（攻击可达） |
| `scenario_parser_differential_strict_bypass_unreachable` | 严格实例下不存在可达绕过（不可达） |
| `scenario_parser_differential_strict_smuggling_blocked` | 严格实例下 `rawSmuggle` 永不进入已转发集合 |
| `scenario_parser_differential_mechanism_necessity` | P2 机制必要性：`looseFraming` 满足配置但违反 `MechanismCorrect`，且走私可达 |
| `scenario_parser_differential_config_discriminator` | P2 配置必要性：`laxBackendDecodes` 满足机制契约但配置不匹配，且绕过可达 |
| `scenario_parser_differential_premises_satisfiable` | 前提非空洞（机制正确 + 配置匹配可满足，威胁模型覆盖） |
| `scenario_parser_differential_backends_satisfiable` | 三个后端前提均可满足 |

## 5. 前提账本（`Assumptions.lean`，10 条）

| id | 类型 | owner | 有效期 | 作用 |
| --- | --- | --- | --- | --- |
| `A-THRESHOLD` | hypothesis | threat-modeling | 2027-12-04 | 威胁向量完备性阈值（PD-TV-01..07） |
| `A-DEPLOY-parser-differential` | config | platform | 2027-12-04 | 部署拓扑：同一 nginx 路由到三后端、严格实例传递 `$uri` |
| `A-MECH-http-proxy` | mechanism | verification | 2027-12-04 | `MechanismCorrect` 机制契约（对应 `hMech` binder） |
| `A-MECH-canonicalization` | mechanism | verification | 2027-12-04 | 理论包六条不变量定理的机制前提 |
| `A-CFG-http-proxy` | config | platform | 2027-12-04 | 严格配置 `ConfigMatches`（适配器已证） |
| `A-VER-nginx` | version | platform | 2027-12-04 | nginx ≥1.11.12 / `merge_slashes on` / `proxy_pass $uri` |
| `A-VER-tomcat` | version | platform | 2027-12-04 | Tomcat ≥10.1.0（encodedSolidus / 路径参数） |
| `A-VER-cpython` | version | platform | 2027-12-04 | CPython ≥3.12 / Django ≥5.0 / Werkzeug ≥3.0 |
| `A-VER-go` | version | platform | 2027-12-04 | Go ≥1.22.0（ServeMux / URL.Path / path.Clean） |
| `A-TCB-http-proxy` | tcb | architecture-review | 2027-12-04 | Lean 内核 + 运行时实现可信计算基 |

自检：`premises_length = 10`、`premises_complete`（owner/evidence/validUntil 非空）、
`premises_have_ifFalse`（每条登记失效影响）、`premise_ids_nodup`、
`premises_have_component`。

## 6. 版本门槛

`versionConstraints`（5 条）登记在 `Assumptions.lean`：nginx ≥1.11.12、Tomcat
≥10.1.0、CPython 3.12 / Django 5.0 / Werkzeug 3.0、Go ≥1.22.0、HTTP RFC 9110/
RFC 9112（2022-06 pin）。Pack 条目的 `requires` 只引用
`references/open-source-version-matrix.md` §13 的 **verified** 能力 id（如
`nginx.uri-normalization`、`nginx.proxy-pass-uri`、`servlet.path-processing`、
`pep3333.path-info`、`go.servemux-1.22`、`go.path-clean`），不使用 draft id。

## 7. 模型外（`Pack.excludes`）

1. 真实 nginx / Tomcat / CPython / Go 源码缺陷与已公开 CVE（模型只刻画 §13 语义差异面）；
2. 完整 RFC URL 产生式（HTML5/WHATWG 全解析算法、百分号编码全部边界）——模型用有限字面量与段级规范化策略；
3. TLS / HTTP/2 / HTTP/3 帧层与协议降级（只建模 HTTP/1.1 请求目标与 CL/TE 分帧）；
4. WAF / CDN 厂商实现与规则引擎（缓存建模只覆盖缓存键计算与规范化）；
5. 配置漂移、灰度/多版本并行、运行期热重载；
6. 业务鉴权逻辑（会话存储、RBAC 策略语言）与日志/监控/告警链路。

## 8. 已知限制

* **威胁模型是枚举式**（7 条向量），不是「所有可能解析差异」的完备刻画；新的
  运行时/框架版本可能引入新差异面（`A-THRESHOLD` 因此设定 2027-12-04 复审）。
* **严格部署**要求 nginx `proxy_pass $uri`（传递规范化 URI）；现实中最常见的
  `proxy_pass $request_uri` 属于宽松实例——本包证明的是宽松实例**不安全**
  （`lax_bypass_witness`）与严格实例**安全**，部署参数选择是前提而非结论。
* **大小写/Unicode 折叠**只建模到「check 步形状」层，未刻画完整 Unicode
  规范化算法；PD-TV-06 的完备性依赖 `A-THRESHOLD`。
* 缓存投毒建模聚焦「缓存键 vs 后端落点」的键一致性（`NoCacheConfusion`），
  不覆盖缓存生命周期/TTL/私有头。
* 三个后端的建模是**语义级**（部署策略 + 视图 + 分帧），不是源码级；真实实现
  的 bug 不在模型内（见 §7）。
* `hMech` 前提在条目前提中登记且由适配器实例证明；若生产部署偏离
  `strictJava/strictPython/strictGo` 快照，需要重新实例化并重跑审计。

## 9. 复现命令

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd lean-security-architecture/packs/scenarios/secarch-scenario-parser-differential

# 1) 构建（0 error）
lake build

# 2) 公理审计（rc=0；公理 ⊆ {propext, Classical.choice, Quot.sound}）
lake env lean Audit.lean

# 3) 场景包规范检查（PASS）
cd ../../..            # → lean-security-architecture
python3 packs/scripts/check_packs.py --pack packs/scenarios/secarch-scenario-parser-differential
```

验收输出见仓库 CI/报告；`Audit.lean` 共 142 条 `#print axioms` 结果：39 条不依赖
任何公理，100 条依赖 `[propext, Classical.choice, Quot.sound]`，1 条
`[propext, Quot.sound]`，2 条 `[propext]`——全部 ⊆ 允许集合。

## 10. 文件清单

| 文件 | 行数 | 内容 |
| --- | --- | --- |
| `lakefile.toml` | 22 | Lake 工程与四个相对路径依赖 |
| `lean-toolchain` | 1 | `leanprover/lean4:v4.36.0` |
| `.gitignore` | 5 | `.lake/`、manifest、olean/ilean/trace |
| `SecarchScenarioParserDifferential.lean` | 24 | 入口（六模块 import） |
| `SecarchScenarioParserDifferential/Standard.lean` | 26 | `SecarchCore.Standard` 别名 |
| `SecarchScenarioParserDifferential/TM.lean` | 412 | 组合场景模型 + 7 条威胁向量 + Captured |
| `SecarchScenarioParserDifferential/Coverage.lean` | 331 | 分量覆盖/桥接/逐向量可达见证/coverage |
| `SecarchScenarioParserDifferential/Scenario.lean` | 516 | 端到端定理/三后端专属/聚合/见证反例 |
| `SecarchScenarioParserDifferential/Assumptions.lean` | 243 | 前提账本（10 条）+ 版本约束 + 自检 |
| `SecarchScenarioParserDifferential/Pack.lean` | 662 | 包元数据 + 25 条 Entry + 自检 |
| `Audit.lean` | 176 | 142 条 `#print axioms`（覆盖 25 条目 + 105 模块定理） |
