# SecarchAdapterIdentity — OIDC / JWT 身份认证适配器定理包

把 `SecarchTrustBoundary`（信任边界线）的转换期不变量实例化到一组**公开标准**描述的
身份认证方案上：OpenID Connect Core 1.0、RFC 7519（JWT）、RFC 7517/7518（JWK/JWA）、
RFC 8446（TLS 1.3）。方案定位是「OIDC Relying Party / JWT 资源服务器」这类通用身份
校验器，**不绑定任何 IdP 厂商**（Dex / Keycloak / 云 IdP 都只是部署形态）。

- 包 id：`secarch-adapter-identity`；版本 `0.1.0`；许可证 MIT；`reviewedAt = 2026-12-04`
- Lean 工具链：`leanprover/lean4:v4.36.0`（无 Mathlib）
- 依赖：`SecarchCore`（路径 `../../core`）、`SecarchTrustBoundary`（路径
  `../../theory/secarch-trust-boundary`）
- 已验证：`lake build` 0 error；`lake env lean Audit.lean` 全部定理公理落在白名单
  `propext` / `Classical.choice` / `Quot.sound`（或「不依赖公理」）；根目录
  `python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-identity`
  **PASS**（entries=8, theorems=35 checked）

## 目录结构

```text
secarch-adapter-identity/
├── lakefile.toml                      # 包定义与 require（core + trust-boundary）
├── lean-toolchain                     # leanprover/lean4:v4.36.0
├── .gitignore
├── SecarchAdapterIdentity.lean        # 入口：import 全部模块
├── Audit.lean                         # 公理审计（Pack 条目 + 全部定理 #print axioms）
├── README.md
└── SecarchAdapterIdentity/
    ├── Standard.lean                  # SecarchCore.Standard 类型别名
    ├── Model.lean                     # OIDC/JWT 身份模型 + Mechanism 全投影 + 语义
    ├── Snapshot.lean                  # RS256 / ES256 基线 + laxNoAudience 反例
    ├── ConfigMatches.lean             # 两份基线的 ConfigMatches 独立证明
    ├── Assumptions.lean               # 前提账本（7 条假设 + 前提映射）
    ├── Compat.lean                    # 6 条能力门槛 + 三态裁决示例定理
    ├── Theorems.lean                  # 6 条实例化定理（RS256 四条 + ES256 两条）
    ├── Companions.lean                # 算法敏捷性 / 配置必要性 / 区分反例 / 可满足性
    └── Pack.lean                      # PackMeta + 8 条 Entry
```

## 模型概览

`Model.lean` 用公开标准语义建模一个身份校验器（namespace `SecarchAdapterIdentity`）：

- **State**：`sessions : Channel → Option Principal`（通道→绑定主体）、
  `creds`（通道→凭据）、`tokens`（通道→生效令牌）、`jtiSeen`（jti/nonce 是否已消费）、
  `seqs`（主体→序列号）、`authz`（主体对主体的动作授权）、`acted`（已发生的代表动作）、
  `issued`（模型内签发记录）。初始状态为全空。
- **Event**：`authenticate`（主体认证/通道绑定）、`issue`（令牌签发，模型内记账）、
  `call`（带令牌调用资源）、`delegateCall`（代表/委派调用）、`replay`（重放尝试）、
  `grant`（显式授权）、`other`（其它事件）——覆盖任务要求的身份方案要素。
- 实现了 `SecarchTrustBoundary.Mechanism` 的**全部投影**：`kind` / `caller` / `channel` /
  `token` / `claimedIdentity` / `boundIdentity` / `onBehalfOf` / `action` / `chanBound` /
  `chanCred` / `tokenOn` / `seenNonce` / `seqNo` / `authorizedFor` / `actedFor` /
  `checkToken`。
- 配置映射：`Config` 的 `issuer` ↔ JWT `iss` / OIDC Discovery `issuer`；`audience` ↔
  `aud`；`selectedAlg` ↔ JWT header `alg`（⊆ Discovery
  `id_token_signing_alg_values_supported` 即 `allowedAlgs`）；`maxTokenAge` ↔
  `exp - iat` 上限。`checkToken` 精确校验这四项（与 `ConfigMatches` 的
  `checkToken_iff` 同构）。
- 四条不变量（由信任边界线定义，本包实例化）：
  - `AuthBinding`：通道生效凭据的主体 = 通道绑定主体（凭据不能跨通道冒用）；
  - `TokenContextBound`：通道令牌的 iss/aud/alg/有效期符合配置，且令牌主体 = 通道主体；
  - `ReplayImpossible`：已消费 jti 不再被接受、序列号对齐、重放事件不改状态；
  - `ConfusedDeputyImpossible`：代表动作要么自代表，要么已在授权集内（授权集只增）。

## 两份算法配置说明（算法敏捷性）

`Snapshot.lean` 定义三份配置快照（注释逐项对应真实 claim / 配置键）：

| 快照 | issuer (`iss`) | audience (`aud`) | allowedAlgs | selectedAlg (`alg`) | maxTokenAge (`exp-iat`) |
|---|---|---|---|---|---|
| `oidcRsaBaseline` | `https://issuer.example` | `api.example` | `["RS256"]` | `RS256` | 300s |
| `oidcEs256Baseline` | `https://issuer.example` | `api.example` | `["ES256"]` | `ES256` | 300s |
| `laxNoAudience`（反例） | `https://issuer.example` | `""` | `[]` | `RS256` | 3600s |

- `ConfigMatches.lean` 给出**两条独立的等式证明**：`oidcRsaBaseline_configMatches` 与
  `oidcEs256Baseline_configMatches`，均按 `ConfigMatchesSpec` 四字段展开
  （`selectedAlg_mem` / `distinct_parties` / `positive_lifetime` 用 `decide`，
  `checkToken_iff` 用 `simp only [identityMech_checkToken, identityCheckToken,
  Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq, and_assoc]`），不共享任何
  「算法无关」引理——因此**算法是可换的配置项，不是硬编码**。
- `identity_algorithm_agility` 把两份证明合成一条合取定理，并证明两份基线的
  `selectedAlg` 不同；`Theorems.lean` 把同一机制语义分别实例化到 RS256（四条）与
  ES256（两条），进一步验证「换算法不改机制约束」。
- `laxNoAudience` 是**反例配置**（关闭 `aud` 校验 + 选中算法不在白名单）：
  `laxNoAudience_not_config_matches` 证明它不满足 `ConfigMatches`；
  `lax_no_audience_breaks_token_context_bound` 在 **2 步可达状态**构造令牌语境破坏，
  说明 `ConfigMatches` 是必要性条件。

## 条目 → 定理对照

`Pack.lean` 共 8 条 `modelChecked` 条目（`layer = "adapter"`）：

| 条目 id | theoremName | 前提映射 |
|---|---|---|
| `adapter.identity-rs256-config-matches` | `oidcRsaBaseline_configMatches` | `A-CFG-identity`→hCfg, `A-VER-oidc`→hVer |
| `adapter.identity-es256-config-matches` | `oidcEs256Baseline_configMatches` | `A-CFG-identity`→hCfg, `A-VER-oidc`→hVer |
| `adapter.identity-auth-binding-rs256` | `identity_auth_binding_instantiated_rs256` | hMech/hCfg/hCover → `A-MECH-trust-boundary`/`A-CFG-identity`/`A-COVER-identity` |
| `adapter.identity-token-context-rs256` | `identity_token_context_bound_instantiated_rs256` | hMech/hCfg/hCover（同上） |
| `adapter.identity-replay-impossible-rs256` | `identity_replay_impossible_instantiated_rs256` | hMech/hCfg/hCover（同上） |
| `adapter.identity-confused-deputy-rs256` | `identity_confused_deputy_impossible_instantiated_rs256` | hMech/hCfg/hCover（同上） |
| `adapter.identity-auth-binding-es256` | `identity_auth_binding_instantiated_es256` | hMech/hCfg/hCover（同上） |
| `adapter.identity-token-context-es256` | `identity_token_context_bound_instantiated_es256` | hMech/hCfg/hCover（同上） |

实例化保留攻击闭包形状：
`SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (Inv M cfg)`，
`hMech`/`hCover` 保留为参数、`hCfg` 由两份 `ConfigMatches` 证明消去（`Theorems.lean`）。

## 选型判断表（外部组件门槛）

以下 6 条能力均取自 `references/open-source-version-matrix.md` §2.5/§2.6 的
**verified** 行（核实日期 2026-12-04）。`check` 命令中的 `<host>` / `<idp>` 等是部署
环境占位符，需在目标环境执行。`blocked = true` 表示门槛不满足时无安全降级路径。

| 能力 id | 组件 | 最低规范版本 | 检查命令 | 降级 / 阻断 | 来源与状态 |
|---|---|---|---|---|---|
| `oidc.discovery` | idp-discovery | OIDC Core 1.0（2014-11 Final）+ Discovery 1.0 | `curl -sf https://<idp>/.well-known/openid-configuration \| jq -e '.issuer, .jwks_uri'`，再取 `jwks_uri` 校验 JWKS 非空（RFC 7517 §4.5） | 静态配置 issuer/JWKS 并登记轮换风险；核心联邦场景 blocked | [OpenID Connect Core 1.0](https://openid.net/specs/openid-connect-core-1_0.html) / [RFC 7517](https://www.rfc-editor.org/rfc/rfc7517)；verified |
| `jwt.rfc7519` | jwt-validator | RFC 7519（2015-05） | 解码 `header.payload.signature`；校验 header `alg` ∈ 白名单、`exp`/`iat` 存在且 `exp-iat ≤ 300`、`aud` 匹配 | 不透明令牌 + RFC 7662 内省端点，登记性能/可用性差异 | [RFC 7519](https://www.rfc-editor.org/rfc/rfc7519)、[RFC 7518](https://www.rfc-editor.org/rfc/rfc7518)；verified |
| `oauth.pkce` | oidc-client | RFC 7636（2015-09） | 授权请求含 `code_challenge_method=S256` 与 43 字符 `code_challenge`；令牌请求含 `code_verifier` | 禁用公共客户端授权码流（仅机密客户端）或改设备码流 | [RFC 7636](https://www.rfc-editor.org/rfc/rfc7636)；verified |
| `spiffe.standard` | spiffe | SPIFFE 规范 Stable（官方无数字版本号） | `spire-agent api fetch x509 -socketPath /run/spire/sockets/agent.sock`，校验 SVID 的 `spiffe://<td>/...` | 回退 mTLS 静态证书并降等级，登记身份生命周期差异 | [SPIFFE 规范](https://spiffe.io/docs/latest/spiffe-specs/)；verified |
| `tls13.rfc8446` | tls | RFC 8446（2018-08） | `openssl s_client -connect <host>:443 -servername <host> -tls1_3 </dev/null 2>&1 \| grep -E 'Protocol\|Cipher'` + `openssl version` | 仅 TLS 1.2 + 强套件降级并登记；核心链路不可用 blocked | [RFC 8446](https://www.rfc-editor.org/rfc/rfc8446)；verified |
| `tls13.aead` | tls | RFC 8446 §9.1（强制 AEAD）+ RFC 5116 | 抓握手套件，`grep -Ev 'AES-128-GCM\|AES-256-GCM\|CHACHA20-POLY1305'` 应为空；非 AEAD 套件负例须被拒 | **blocked = true**（无安全降级路径） | [RFC 8446 §9.1](https://www.rfc-editor.org/rfc/rfc8446#section-9.1)、[RFC 5116](https://www.rfc-editor.org/rfc/rfc5116)；verified |

三态裁决（`Compat.lean`）：`identityGate ok = overall capabilities ok`；示例定理
`identity_applicable`（全通过 → applicable）、`identity_degraded`（Discovery 失败可静态
降级 → degraded）、`identity_noGo`（AEAD 门槛失败 → noGo）、`identity_noGo_of_blocked`
（任一 `blocked` 能力失败 ⇒ 整体 noGo，复用 `SecarchCore.noGo_of_mem`）。
**注意**：Compat 是运行环境门槛裁决，不被 `modelChecked` 条目引用为证明前提。

## 前提账本摘要

完整内容见 `SecarchAdapterIdentity/Assumptions.lean`（`premises` / `triplePremises`）。

| 前提 id | kind | 内容摘要 | owner | validUntil |
|---|---|---|---|---|
| `A-MECH-trust-boundary` | mechanism | 运行时代码执行与 `identityMech` 一致的转移契约（登记前提，非形式证明） | platform-security | 2027-12-04 |
| `A-CFG-identity` | config | 生产配置与 RS256/ES256 基线逐字段一致，未采用 lax 误配置 | platform-security | 2027-12-04 |
| `A-CRYPTO-identity` | primitiveAssumption | RSASSA-PKCS1-v1_5-SHA256 / ECDSA-P256-SHA256 / HMAC-SHA256 / SHA-256 不可攻破；不形式化密码学 | crypto-team | 2027-06-04 |
| `A-VER-oidc` | version | OIDC Core 1.0 / RFC 7519 / RFC 7517 / RFC 7518 / RFC 7636 规范版本语义 | platform-security | 2027-06-04 |
| `A-VER-tls` | version | TLS 1.3（RFC 8446）+ 强制 AEAD 套件 | platform-security | 2027-06-04 |
| `A-TCB-idp` | tcb | IdP、JWKS 密钥分发/轮换、撤销状态最终一致属于信任基 | platform-security | 2027-06-04 |
| `A-COVER-identity` | hypothesis | 场景威胁模型 `tm` 覆盖模型内四类身份攻击向量（实例化 `hCover`） | security-architecture | 2027-06-04 |

## 模型外内容（不建模）

以下内容**不在**本包模型与证明范围内（同时见 `Pack.lean` 的 `excludes`）：

1. **IdP 实现漏洞**：IdP 软件缺陷、错误签名/错误 claim、JWKS 端点被攻破；
2. **密钥轮换时序**：`kid` 切换窗口、旧密钥失效延迟、密钥泄露应急；
3. **会话管理**：浏览器会话、cookie 绑定、登出与刷新令牌生命周期；
4. **密码学强度**：原语安全性与实现正确性（仅作 `A-CRYPTO-identity` 基础假设）；
5. **token 撤销传播延迟**：撤销列表/内省结果的传播时延与最终一致性；
6. **传输层与网络实现**：TLS 实现漏洞、中间人、DNS 投毒；
7. **OIDC 校验器实现缺陷**：解析器/序列化漏洞、依赖供应链、并发竞态/TOCTOU。

## 引用示例

场景包（scenario）提供自己的威胁模型 `tm` 与两个前提，即可复用本包实例化定理：

```lean
import SecarchAdapterIdentity

open SecarchAdapterIdentity

-- 场景侧：tm 覆盖模型内攻击向量（hCover），运行时代码登记为 identityMech（hMech）
example
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchTrustBoundary.MechanismCorrect (identityMech oidcRsaBaseline) oidcRsaBaseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcRsaBaseline).step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcRsaBaseline).init
      (SecarchTrustBoundary.AuthBinding (identityMech oidcRsaBaseline) oidcRsaBaseline) :=
  identity_auth_binding_instantiated_rs256 tm hMech hCover
```

换 ES256 只需换配置快照与对应定理
（`identity_auth_binding_instantiated_es256`），机制与前提不变。

## 已知限制

1. **证明的是模型，不是实现**：`MechanismCorrect` 是适配器登记的转移前提
   （`A-MECH-trust-boundary`），运行时代码与 `identityMech` 的等价性未形式化；
   `A-CFG-identity` 依赖配置导出脚本核对，不在 Lean 内。
2. **密码学未形式化**：签名/HMAC/摘要只作不可攻破假设；不证明原语实现正确。
3. **IdP/密钥/撤销/会话不在范围**（见「模型外内容」）；`A-TCB-idp` 的撤销传播
   延迟无形式保证。
4. **只覆盖两条算法基线**（RS256、ES256）；其它 JWA 算法、`PS*`、`EdDSA` 未实例化。
5. **威胁模型覆盖是场景前提**：`hCover` 由场景包证明，本包只登记 `A-COVER-identity`。
6. **Compat 与证明未连通**：版本门槛是运行环境检查，不进入模型证明前提；
   `check` 命令是部署环境可执行模板，本仓库未实际联网执行。
7. **OIDC/JWT 规范无数字版本号**：`minVersion` 用规范版本字符串（2014-11 Final、
   RFC 年份），具体 errata 版本见「待核实」。
8. **无 Mathlib / 无自定义公理**：公理审计仅白名单三项；`by decide` 用于有限 Bool/
   String 判定，不替代一般推理。

## 待核实（draft）

以下条目**未**进入 `Compat.lean` 的 `capabilities`（只进本 README，按 SPEC：draft 不得
作为 `modelChecked` 条目的 requires 依据）：

- RFC 7517（JWK）独立门槛：版本矩阵没有独立 verified 行，本包把 JWKS 端点检查并入
  `oidc.discovery` 的 `jwks_uri` 校验；独立「RFC 7517 最低版本」待核实；
- OpenID Connect Discovery 1.0 的 errata 具体版本号（规范无数字版本）；
- SPIFFE 规范的数字版本号（官方标 Stable，无数字版本）；
- SPIFFE JWT-SVID / 联邦（federation）门槛：矩阵未给独立 verified 行，待核实；
- 版本矩阵中与本包无关的 draft 行（`linux.ebpf-stable`、`linux.cgroup-v2`）未使用。

## 参考来源

- OpenID Connect Core 1.0（2014-11 Final）：<https://openid.net/specs/openid-connect-core-1_0.html>
- RFC 7519 JWT（2015-05）：<https://www.rfc-editor.org/rfc/rfc7519>
- RFC 7517 JWK（2015-05）：<https://www.rfc-editor.org/rfc/rfc7517>
- RFC 7518 JWA（2015-05）：<https://www.rfc-editor.org/rfc/rfc7518>
- RFC 7636 PKCE（2015-09）：<https://www.rfc-editor.org/rfc/rfc7636>
- RFC 7662 Token Introspection（2015-10）：<https://www.rfc-editor.org/rfc/rfc7662>
- RFC 8446 TLS 1.3（2018-08）：<https://www.rfc-editor.org/rfc/rfc8446>
- RFC 5116 AEAD 接口（2008-01）：<https://www.rfc-editor.org/rfc/rfc5116>
- SPIFFE 规范：<https://spiffe.io/docs/latest/spiffe-specs/>
- 版本矩阵：`references/open-source-version-matrix.md`（§2.5/§2.6，verified 行）

## 本包不修改的内容

本包只写 `packs/adapters/secarch-adapter-identity/` 目录；`packs/core/` 与
`packs/theory/secarch-trust-boundary/` 只读引用，不做任何修改；提交前不执行
`git commit`（由集成方统一提交）。
