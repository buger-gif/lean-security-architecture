# secarch-adapter-gateway — API 网关（Envoy 类）适配器

本包把 [secarch-mediation](../../theory/secarch-mediation/)（PEP/PDP 中介理论）与
[secarch-trust-boundary](../../theory/secarch-trust-boundary/)（认证/令牌/信任边界理论）
实例化到一个具体的「公开标准 API 边缘网关」模型上。定位：Envoy 类数据面网关，
对每个 HTTP 请求依次做 JWT 认证（`jwt_authn`）、外部授权（`ext_authz`）、路由与
upstream 调用；网关只做请求级决策与执行，不建模真实部署拓扑与具体业务 API。

- 包 id：`secarch-adapter-gateway`，版本 `0.1.0`，许可证 MIT，`reviewedAt = 2026-12-04`。
- Lean：`leanprover/lean4:v4.36.0`，无 Mathlib；依赖 `SecarchCore`、
  `SecarchMediation`、`SecarchTrustBoundary`（相对路径依赖，铁律：不修改 core/theory）。
- 已验证：`lake build` 0 error；`lake env lean Audit.lean` 只出现白名单公理
  （`propext` / `Classical.choice` / `Quot.sound`，或无公理）；
  `python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-gateway` PASS。
- 结论等级：`status = modelChecked`、`evidenceSubject = model`——证明的是**模型**，
  不是 Envoy 实现；实现漏洞与模型-实现差距见「已知限制」。

## 目录结构

```text
packs/adapters/secarch-adapter-gateway/
├── lakefile.toml                 # name SecarchAdapterGateway；require core/mediation/trust-boundary
├── lean-toolchain                # leanprover/lean4:v4.36.0
├── SecarchAdapterGateway.lean    # 入口：import 包内全部模块（Audit 除外）
├── Audit.lean                    # 全部定理 #print axioms
├── README.md                     # 本文件
└── SecarchAdapterGateway/
    ├── Standard.lean             # 复用 SecarchCore 数据结构别名（不重复定义）
    ├── Model.lean                # 具体 State/Event；同一 State 上构造两条 Mechanism + 配置映射
    ├── Snapshot.lean             # 3 份配置样例：strictBaseline / agileEs256 / laxNoAuthz
    ├── ConfigMatches.lean        # 2 份算法配置的 ConfigMatches 见证 + 不匹配反例
    ├── Assumptions.lean          # 7 条前提账本（premises : List Premise）
    ├── Compat.lean               # 7 条公开能力门槛 + 三态裁决示例定理
    ├── Theorems.lean             # 7 条理论定理实例化（4 mediation + 3 trust-boundary）
    ├── Companions.lean           # 算法敏捷性见证、可满足性/必要性/区分反例
    └── Pack.lean                 # PackMeta + 9 条 Entry（2 config-matches + 7 实例化）
```

## 模型概览

同一 `GatewayState` / `GatewayEvent` 上同时构造两条理论机制，共享状态与迁移：

```lean
structure GatewayState where
  gen          : Nat                         -- 审计纪元（每次非请求事件 +1）
  revoked      : List Subject                -- 已吊销主体
  pepOn        : Bool                         -- 路由上 ext_authz 是否启用
  tickets      : List (Request × Nat)        -- 已签发/未消费的授权票据
  checks       : List CheckRecord            -- PEP/PDP 决策记录（审计轨迹）
  effects      : List EffectRecord           -- 已执行的 upstream 效果
  chanBound    : Channel → Option Principal  -- 通道已认证主体（mTLS/JWT 后绑定）
  chanCred     : Channel → Option Credential -- 通道上的认证凭证
  tokenOn      : Channel → Option Token      -- 通道上生效的令牌
  seenNonce    : Nonce → Bool                -- 令牌 nonce 消费表（重放防护）
  seqNo        : Principal → Nat             -- 主体令牌序号期望（令牌撤销）
  authorizedFor : Principal → Principal → Action → Bool  -- 显式委托授权日志
  actedFor      : Principal → Principal → Action → Bool  -- 实际代表调用日志

inductive GatewayEvent
  | authenticate (channel : Channel) (cred : Credential)   -- mTLS/JWT 完成通道绑定
  | check (channel) (cred) (req : Request) (token : Option Token) -- 经 PEP 的授权检查
  | commit (channel) (cred) (req : Request)                -- 执行 upstream 效果
  | delegate (channel) (cred) (onBehalfOf) (action)        -- 代表他人调用
  | grant (channel) (cred) (onBehalfOf) (action)           -- 显式授予委托
  | reload (revokedSubject : Subject)                      -- 配置/吊销重载
  | replay (channel) (cred) (token : Token)                -- 重放事件（恒等迁移，被拒绝）
  | other                                                  -- 其它无效果事件
```

- mediation 侧：`gatewayMediationMech cfg`（`request := gatewayRequest`、
  `decision := gatewayDecision cfg`、`effect := gatewayEffect`、`tokens := tickets`……），
  `gatewayStep` 的 `check`/`commit`/`reload` 分支分别满足 `CheckStepSound` /
  `EffectStepSound` / `AdminStepSound`；
- trust-boundary 侧：`gatewayTrustMech cfg`（`kind`/`caller`/`channel`/`token`/
  `claimedIdentity`/`boundIdentity`/`onBehalfOf`/`action` 投影 + `chanBound`/
  `chanCred`/`tokenOn`/`seenNonce`/`seqNo`/`authorizedFor`/`actedFor` + `checkToken :=
  gatewayCheckToken`），`authenticate`/`check` /`delegate`/`grant`/`replay` 分支分别对应
  `AuthStep` / `TokenAcceptStep` / `DelegateStep` / `GrantStep` / `ReplayStep` 契约。

`checkToken` 与算法无关，只比较令牌语境四项：

```lean
def gatewayCheckToken (cfg : SecarchTrustBoundary.Config) (tok : Token) : Bool :=
  (tok.issuer == cfg.issuer) && (tok.audience == cfg.audience) &&
  (tok.alg == cfg.selectedAlg) && decide (tok.age ≤ cfg.maxTokenAge)
```

配置映射 record：

| 侧 | 配置记录 | 映射 |
| --- | --- | --- |
| mediation | `mediationConfigOf cfg : SecarchMediation.Config` | `pdpPolicy` / `defaultDeny` / `pepEnabled` |
| trust-boundary | `trustConfigOf cfg : SecarchTrustBoundary.Config` | `issuer` / `audience` / `allowedAlgs` / `selectedAlg` / `maxTokenAge` |

## 配置样例说明（`Snapshot.lean`）

三份样例全部只用公开文档可查的字段，**不写任何真实部署**：

| 样例 | `ext_authz` | 默认拒绝 | JWT 必验 | 算法 | 时龄 | 用途 |
| --- | --- | --- | --- | --- | --- | --- |
| `strictBaseline` | 路由级启用（`pepEnabled := true`） | 是（`defaultDeny := true`） | 是 | 仅 `RS256` | 300s | 推荐基线；条目定理的实例化配置 |
| `agileEs256` | 同左 | 是 | 是 | 仅 `ES256` | 300s | 算法敏捷性样本：同策略换算法 |
| `laxNoAuthz` | **未启用**（`pepEnabled := false`） | **否** | 否 | `RS256` | 未设置（0） | **反例**：不匹配 `ConfigMatches` |

真实字段对照（公开文档）：

- `ext_authz`：HTTP 过滤器 `envoy.filters.http.ext_authz`，路由级启用后每个请求先做
  外部授权；`pepEnabled` 投影「路由上是否启用 ext_authz」，`defaultDeny` 投影
  「PDP 未命中策略时是否拒绝」。
  <https://www.envoyproxy.io/docs/envoy/latest/configuration/http/http_filters/ext_authz_filter>
- `jwt_authn`：HTTP 过滤器 `envoy.filters.http.jwt_authn`；provider 的 `issuer` /
  `audiences` 投影 `issuer` / `audience`；`max_token_age` 类时龄约束投影
  `maxTokenAge`；算法白名单投影 `allowedAlgs` / `selectedAlg`。
  <https://github.com/envoyproxy/envoy/blob/v1.7.0/api/envoy/config/filter/http/jwt_authn/v2alpha/config.proto>
- `ext_proc`：`envoy.filters.http.ext_proc`（可编程请求/响应改写），本模型不建模
  改写细节，只在 `Compat.lean` 登记能力门槛。
- mTLS：`require_client_certificate: true`（下游客户端证书校验）。
  <https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/security/ssl>

来源状态：`envoy.ext-authz` / `envoy.jwt-authn` / `envoy.ext-proc` / `envoy.mtls`
的能力门槛来自版本矩阵 **verified** 行；配置字段级细节中 `allowed_algorithms` /
`max_token_age` 的公开字段名标 **draft**（待核实，见下方「待核实」），只用于
配置样例与文档，不作为任何 `modelChecked` 条目的能力门槛。

## 算法敏捷性：如何换算法

两份配置共用同一状态机、同一 `GatewayConfig` 结构、同一份证明代码，只有
`allowedAlgs` / `selectedAlg` 两个字段不同：

1. `strictBaseline_trust_matches` 证明 `strictBaseline` 满足
   `SecarchTrustBoundary.ConfigMatches`（RS256）；
2. `agileEs256_trust_matches` 证明 `agileEs256` 满足同一 `ConfigMatches`（ES256）；
3. `gateway_algorithm_agility` 断言**两份配置同时匹配**，并给出
   `selectedAlg = "RS256"` / `selectedAlg = "ES256"` 两条等式；
4. `gateway_agileEs256_auth_binding_instantiated` / `gateway_agileEs256_no_bypass_instantiated`
   在 ES256 配置上复证同一安全定理——**换算法不需要改机制、状态机或定理**。

生产换算法步骤：改 `jwt_authn` provider 的算法白名单与选定算法（模型里的
`allowedAlgs` / `selectedAlg`）→ 重跑 `lake build` 与本包 `Audit.lean` →
部署侧用 `envoy --mode validate -c <config>` 复验配置。算法原语强度由
`A-CRYPTO-gateway` 基础假设承载，本包不声称任何具体算法安全。

## 选型判断表（`Compat.lean`）

能力 id、`minVersion`、`check`、`fallback` 全部来自公开上游文档与官方 tag 证据；
**只列版本矩阵 verified 行**（`references/open-source-version-matrix.md` §2.4/§2.7，
核实日期 2026-12-04）。`blocked = true` 表示能力缺失时不应上线。

| 能力 id | 组件 | minVersion | 真实 check 命令 | fallback | blocked | 来源 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `envoy.ext-authz` | envoy | 1.6.0 | `envoy --version`；`envoy --mode validate -c <config>`（配置含 `envoy.filters.http.ext_authz`） | 应用层授权 + 登记旁路风险；核心 PEP 场景阻断 | true | [ext_authz_filter](https://www.envoyproxy.io/docs/envoy/latest/configuration/http/http_filters/ext_authz_filter) / [v1.6.0 源码](https://github.com/envoyproxy/envoy/blob/v1.6.0/source/common/http/filter/ext_authz.cc) | verified |
| `envoy.jwt-authn` | envoy | 1.7.0 | `envoy --version`；`envoy --mode validate -c <config>`（配置含 `envoy.filters.http.jwt_authn`） | 在 ext_authz/应用层校验 JWT 并登记缺口 | false | [v1.7.0 proto](https://github.com/envoyproxy/envoy/blob/v1.7.0/api/envoy/config/filter/http/jwt_authn/v2alpha/config.proto) | verified |
| `envoy.ext-proc` | envoy | 1.17.0 | `envoy --version`；`envoy --mode validate -c <config>`（配置含 `envoy.filters.http.ext_proc`） | ext_authz/Lua 降级并登记「改写能力缺失」 | false | [v1.17.0 proto](https://github.com/envoyproxy/envoy/blob/v1.17.0/api/envoy/extensions/filters/http/ext_proc/v3alpha/ext_proc.proto) | verified |
| `envoy.mtls` | envoy | 1.0.0 | `envoy --version`；`envoy --mode validate -c <config>`（`require_client_certificate: true`）；`openssl s_client -connect <host>:<port>` | 单向 TLS 降级并登记身份伪造风险；不可用则 blocked | false | [ssl 概览](https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/security/ssl) | verified |
| `istio.version` | istio | 1.32（当前） | `istioctl version`；`istioctl x precheck`；对照官网支持矩阵 | 未受支持版本 blocked；落后一条版本线限时升级 | true | [supported-releases](https://istio.io/latest/docs/releases/supported-releases/) | verified |
| `tls13.rfc8446` | openssl | RFC 8446 (2018-08) | `openssl s_client -connect <host>:443 -tls1_3`；`openssl version` | 仅 TLS1.2+强套件降级并登记；核心链路不可用则 blocked | false | [RFC 8446](https://www.rfc-editor.org/rfc/rfc8446) | verified |
| `tls13.aead` | openssl | RFC 8446 §9.1；AEAD 框架 RFC 5116 | 抓握手 `openssl s_client -tls1_3` 输出套件；禁用非 AEAD 套件做负例 | 不可上线 | true | [RFC 8446 §9.1](https://www.rfc-editor.org/rfc/rfc8446#section-9.1) / [RFC 5116](https://www.rfc-editor.org/rfc/rfc5116) | verified |

三态裁决（`SecarchCore.overall`）由探测结果布尔函数驱动，示例定理：

```lean
theorem gateway_compat_applicable :
    SecarchCore.overall capabilities allCapabilitiesOk = .applicable := by decide

theorem gateway_compat_degraded :
    SecarchCore.overall capabilities jwtFilterMissing = .degraded := by decide

theorem gateway_compat_noGo :
    SecarchCore.overall capabilities istioUnsupported = .noGo := by decide
```

### 待核实（draft，不进 modelChecked 条目）

- `envoy.jwt-authn` 的 `allowed_algorithms` / `max_token_age` 字段名随版本演进，
  当前文档口径待联网核实；本包只把它们用作配置样例字段，不作为能力门槛。
- `envoy.ext-proc` 的 v3 配置路径（1.20 起）与 1.17.0 的 v3alpha 路径差异待复核。

## 前提账本摘要（`Assumptions.lean`）

| id | kind | 内容 | 证据 | 有效期 |
| --- | --- | --- | --- | --- |
| `A-MECH-mediation` | mechanism | 网关请求/决策/效果迁移满足 `SecarchMediation.MechanismCorrect` | 未证；理论包在 `referenceMechanism` 上可满足（E2） | 2027-06-30 |
| `A-MECH-trust-boundary` | mechanism | 网关认证/令牌迁移满足 `SecarchTrustBoundary.MechanismCorrect` | 未证；理论包在 `refMech` 上可满足（E2） | 2027-06-30 |
| `A-CFG-gateway` | config | 部署配置快照满足两侧 `ConfigMatches` | 模型级可证：`strictBaseline` / `agileEs256` 见证 | 2027-06-30 |
| `A-CRYPTO-gateway` | primitiveAssumption | 签名/消息认证明文原语按不可攻破基础假设；**不提供算法安全性证明** | 基础假设，不证（E0） | — |
| `A-VER-envoy-1.7.0` | version | Envoy ≥ 1.7.0（ext_authz≥1.6.0 / jwt_authn≥1.7.0 / ext_proc≥1.17.0 / mTLS≥1.0.0） | 版本矩阵 verified 行 | 2027-06-30 |
| `A-TCB-gateway` | tcb | 部署/二进制/解析器/控制面/证书密钥 | 部署审计 | 2027-06-30 |
| `A-COVER-gateway` | hypothesis | 威胁模型覆盖真实攻击 | 模型级可证（理论包 `ThreatModelCovers`） | 2027-06-30 |

每条前提均含 `owner` / `evidence` / `validUntil` / `ifFalse`（失效时受影响的条目 id）；
`ifFalse` 为空的前提在失效时包内结论不可再主张。

## 条目 → 定理对照

| Entry id | theoremName | 层 | 前提 |
| --- | --- | --- | --- |
| `adapter.gateway-trust-config-rs256` | `strictBaseline_trust_matches` | adapter | hCfg（消去） |
| `adapter.gateway-trust-config-es256` | `agileEs256_trust_matches` | adapter | hCfg（消去） |
| `adapter.gateway-complete-mediation` | `gateway_complete_mediation_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-default-deny` | `gateway_default_deny_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-pep-pdp-consistent` | `gateway_pep_pdp_consistent_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-no-bypass` | `gateway_no_bypass_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-auth-binding` | `gateway_auth_binding_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-token-context-bound` | `gateway_token_context_bound_instantiated` | adapter | hMech/hCover |
| `adapter.gateway-replay-impossible` | `gateway_replay_impossible_instantiated` | adapter | hMech/hCover |

全部 7 条实例化定理保留 SPEC §5.2 的攻击闭包形状：
`SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (Inv M cfg)`，
其中 `hCfg` 已由 `ConfigMatches` 见证定理消去，`hMech` / `hCover` 保留为显式前提。

## 引用示例

```lean
import SecarchAdapterGateway

open SecarchAdapterGateway

-- 1. 严格基线配置满足信任边界配置契约（RS256）
#check strictBaseline_trust_matches
-- SecarchAdapterGateway.strictBaseline_trust_matches :
--   SecarchTrustBoundary.ConfigMatches (gatewayTrustMech strictBaseline)
--     (trustConfigOf strictBaseline)

-- 2. 算法敏捷性：换算法不改代码
#check gateway_algorithm_agility

-- 3. 实例化使用（攻击闭包形状，保留 hMech / hCover）
example
    (hMech : SecarchTrustBoundary.MechanismCorrect
      (gatewayTrustMech strictBaseline) (trustConfigOf strictBaseline))
    (tm : List (SecarchCore.ThreatVector GatewayState GatewayEvent))
    (hCover : SecarchCore.ThreatModelCovers (gatewayStep strictBaseline) tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (gatewayTrustMech strictBaseline).init
      (SecarchTrustBoundary.AuthBinding (gatewayTrustMech strictBaseline)
        (trustConfigOf strictBaseline)) :=
  gateway_auth_binding_instantiated hMech tm hCover
```

## 模型外内容与已知限制

**不建模**（`pack.excludes` 全量登记）：

1. **HTTP 解析漏洞**：HTTP/1.1、HTTP/2、头字段解析、请求走私、过滤器并发竞态均不在模型内；
2. **JWT 库实现缺陷**：签名验证绕过、JSON 解析差异、`alg` 混淆等实现层缺陷不建模；
3. **动态配置**：xDS 热更新、配置下发时序与部分生效不在模型内；
4. **TLS 握手细节**：握手、会话恢复、证书链验证不在模型内，只假设 mTLS 通道身份由
   数据面认证后作为 `chanBound` 输入；
5. **ext_authz 不可用时的 fail-open 竞态**：PDP 超时/不可达时 Envoy 的行为由部署
   策略决定，模型只投影 `defaultDeny` / `pepEnabled` 两个布尔，不建模超时竞态；
6. `MechanismCorrect`（真实网关行为落在抽象契约内）是未证的迁移前提，由适配器登记；
   本包不证明真实 Envoy 二进制与该模型等价；
7. `ConfigMatches` 只在模型配置取值上可证，部署侧配置快照仍需人工复核；
8. 密码学原语只作基础假设：不形式化密码学，不提供 RS256/ES256 任何具体算法的安全性证明；
9. 威胁模型只覆盖模型内可表达的网关攻击向量；控制面（Istio/PDP）实现漏洞不在范围。

## 复现命令

```bash
cd packs/adapters/secarch-adapter-gateway
export PATH="$HOME/.elan/bin:$PATH"
lake build
lake env lean Audit.lean

cd ../../..
python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-gateway
```
