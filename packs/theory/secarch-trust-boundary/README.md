# secarch-trust-boundary —— 信任边界理论包

`secarch-trust-boundary` 是 `lean-security-architecture` 定理包体系中的**信任边界（trust
boundary）**理论包：用 Lean 4 形式化「认证后的身份必须绑定到具体通道/会话」「令牌只在
issuer/audience/主体/有效期语境匹配时生效」「一次性 nonce 与单调序号使重放不产生新效果」
「代表他人行事需要显式授权」这四条边界性质，并为每条性质给出可满足见证（`satisfiableBy`）
与区分力反例（`discriminates`）。

| 项 | 值 |
|---|---|
| 包 id | `secarch-trust-boundary` |
| Lean 包名 / 命名空间 | `SecarchTrustBoundary` |
| 版本 | `0.1.0` |
| 许可 | MIT |
| 格式版本 | 定理包格式 v1.3（`SecarchCore.formatVersion = "1.3"`） |
| 评审日期 | 2026-12-04 |
| 依赖 | `SecarchCore`（`packs/core`），Lean 4.36.0，**不依赖 Mathlib** |
| 入口 | `SecarchTrustBoundary.lean`；公理审计入口 `Audit.lean` |

## 1 范围（证明了什么）

四条安全性质均按 SPEC §5.2 的三前提形状给出：

```text
theorem <name> (M : Mechanism) (cfg : Config) (tm : List (ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)                   -- 机制语义契约（前提，不证）
    (hCfg  : ConfigMatches M cfg)                      -- 配置匹配（本包给出可证实例）
    (hCover : SecarchCore.ThreatModelCovers M.step tm) -- 威胁模型覆盖（前提）
    : SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
        (<不变量> M cfg)
```

| # | 条目 id | 定理（`SecarchTrustBoundary.*`） | 不变量含义 |
|---|---|---|---|
| 1 | `trust-boundary.auth-binding` | `auth_binding` | 通道上记录的凭证只能是「签发通道 = 使用通道」，且通道绑定主体 = 凭证主体：认证后的身份不能跨通道复用 |
| 2 | `trust-boundary.token-context-bound` | `token_context_bound` | 通道上生效的令牌 issuer/audience = 配置、算法 ∈ `allowedAlgs`、未超 `maxTokenAge`，且令牌主体 = 该通道当前绑定主体 |
| 3 | `trust-boundary.replay-impossible` | `replay_impossible` | 通道上生效令牌的 nonce 已被消费且序号低于该主体期望序号；任何 `replay` 事件都是恒等迁移：重放不产生新效果 |
| 4 | `trust-boundary.confused-deputy-impossible` | `confused_deputy_impossible` | 每条「代表他人行事」的记录要么代表自己，要么状态中存在显式的 `(actor, target, action)` 授权：不能借用调用方权限当 confused deputy |

所有结论都在**任意可达状态**上成立（`SecarchCore.Invariant`），并在攻击闭包
`∃ tv ∈ tm, tv.attack s e s'` 语义下归纳：证明先分别建立初始状态成立与单步保持，
再用 `SecarchCore.invariant_of_init_and_step` 得到机制自身可达状态上的不变量，最后用
`SecarchCore.attacks_preserve_invariant` 提升到 SPEC 规定的攻击闭包形状。

## 2 建模（`Interface.lean` / `Model.lean`）

* **基础类型**：`Principal` / `Channel` / `Nonce` / `Action` / `Alg` 均为不透明 `String`；
  `Credential`（主体 + 被签发通道）、`Token`（issuer、audience、subject、alg、nonce、seq、age）。
* **事件**：`EventKind` = `authenticate | call | delegateCall | replay | grant | other`；
  投影 `caller / channel / token / claimedIdentity / boundIdentity / onBehalfOf / action`
  从事件抽取凭证、通道、令牌、声明身份、绑定身份、代表对象与动作。
* **状态投影**（机制需暴露的 ghost 视图）：`chanBound`（通道→已认证主体）、`chanCred`
  （通道→凭证）、`tokenOn`（通道→当前令牌）、`seenNonce`（已消费 nonce）、
  `seqNo`（各主体期望序号）、`authorizedFor` / `actedFor`（显式授权 / 代表行事记录）、
  `checkToken : Config → Token → Bool`（语境校验的具体实现）。
* **`Config`**：`issuer`、`audience`、`allowedAlgs`、`selectedAlg`、`maxTokenAge`。
* **`MechanismCorrect M cfg`**（前提，适配器登记；本包只在参考机制上证明可满足）：
  12 条契约的合取——`InitEmpty / AuthStep / BindFrame / TokenAcceptStep / TokenFrame /
  MonotoneState / ReplayStep / DelegateStep / GrantStep / OtherStep / LogFrame / ActedFrame`。
  直观读法：认证只建立通道绑定；携带令牌的 `call` 只接受「通道已认证、令牌主体 =
  绑定主体、`checkToken` 通过、nonce 未消费、序号等于期望值」的令牌；重放是恒等迁移；
  代表调用需要显式授权或代表自己；授权只增、代表行事记录只增且只由 `delegateCall` 产生。
* **`ConfigMatches M cfg`**（本包证明的配置契约）：`selectedAlg ∈ allowedAlgs`、
  `issuer ≠ audience`、`maxTokenAge > 0`，且 `checkToken` 恰好等价于
  「issuer/audience = 配置、alg = selectedAlg、age ≤ maxTokenAge」。
* **参考机制 `refMech cfg`**（`Model.lean` 第四节）：`RefState` 记录 bound/creds/tokens/
  nonces/seqs/authz/acted，`refBind / refAccept / refAct / refGrant` 实现上述更新，
  `refStep` 按事件类别分派；随后证明 12 条契约（`refMechCorrect`），作为全部见证的证据地基。

## 3 假设（前提账本）

| 前提 id | kind | 内容 | 失效后果 |
|---|---|---|---|
| `A-MECH-trust-boundary` | mechanism | 具体机制满足 `MechanismCorrect`（12 条契约） | 四条条目全部失效 |
| `A-CFG-trust-boundary` | config | 部署配置满足 `ConfigMatches`（白名单/主体区分/生命周期/`checkToken` 实现） | 四条条目全部失效 |
| `A-CRYPTO-primitives` | primitiveAssumption | 密码学原语按基础假设不可攻破（令牌不可伪造、摘要不碰撞）；不形式化密码学、不声称算法安全 | `token_context_bound`、`replay_impossible` 失效 |
| `A-COVER-threat-model` | hypothesis | 四类攻击（`TV-AUTH-CROSS-CHANNEL` / `TV-TOKEN-CONTEXT-MISMATCH` / `TV-REPLAY-EFFECT` / `TV-DEPUTY-UNAUTHORIZED`）被 `threatVectors` 覆盖（`ThreatModelCovers`） | 四条条目全部失效 |

全部登记在 `SecarchTrustBoundary/Pack.lean` 的 `premises`，owner 为
`lean-security-architecture`；`A-MECH-trust-boundary` / `A-CFG-trust-boundary` /
`A-COVER-threat-model` 有效期 `2027-06-30`，`A-CRYPTO-primitives` 无到期（基础假设，
证据等级 E0）。

## 4 非目标（excludes）

* 实现层漏洞（认证逻辑缺陷、令牌解析/序列化缺陷、配置注入、时序侧信道、内存破坏、
  框架/内核 CVE）不在模型内。
* 密码学原语（签名/摘要/HMAC/密钥派生）按基础假设不可攻破：不形式化密码学，不声称
  任何具体算法安全。算法身份与可接受集合由 `allowedAlgs` / `selectedAlg` 承载。
* `MechanismCorrect` 未证：机制符合性由 `A-MECH-trust-boundary` 承担，属模型外迁移前提；
  本包只在 `refMech` 上证明它可满足，不证明真实实现满足它。
* `ThreatModelCovers` 是前提而非结论：具体机制的攻击是否被 `threatVectors` 捕获由
  适配器/场景包登记。
* 令牌签发方（IdP）与校验方之间的信任建立、密钥分发与撤销、传输层握手与会话恢复
  均不在模型内；令牌本身视为已在假设强度下完成认证。
* 模型不约束主体命名空间（`Principal` 为不透明 `String`），同名主体的现实唯一性由部署保证。

## 5 条目元数据（`Pack.lean`）

每条 entry 均为 `status := .modelChecked`、`confidence := .verified`、
`evidenceSubject := some .model`、`layer := "trust-boundary"`；`premises` 映射
`hMech` / `hCfg` / `hCover` 到上表前三个前提 id，`threatModel` 登记对应威胁向量 id，
并给出 `satisfiableBy` 与 `discriminates` 的真实定理名与公开来源（RFC 8446/9266、
RFC 7519/9068、RFC 8705/9449、Hardy 1988、RFC 6749 §10.3）。

## 6 伴随定理（`Companions.lean`）

| 类别 | 定理（`SecarchTrustBoundary.*`） | 内容 |
|---|---|---|
| 可满足性 ×4 | `auth_binding_satisfiable`、`token_context_bound_satisfiable`、`replay_impossible_satisfiable`、`confused_deputy_impossible_satisfiable` | 各条目存在满足 `MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers` 且结论成立的实例（`refMech refCfg` + `refCfg` + `threatVectors`） |
| 区分力 ×4 | `auth_binding_discriminates`、`token_context_bound_discriminates`、`replay_impossible_discriminates`、`confused_deputy_impossible_discriminates` | 放松机制（`badAuthMech` / `badReplayMech` / `badDeputyMech`）或让配置不匹配（`badTokenMech`）后，对应不变量在可达状态（攻击闭包下）被具体反例破坏 |
| 机制必要性 | `mechanism_necessary` | 存在机制使 `MechanismCorrect` 为假且认证绑定不变量被破坏（`badAuthMech`：凭证通道与使用通道不一致、初始状态已带绑定） |
| 配置必要性 | `config_necessary` | 存在配置使 `ConfigMatches` 为假且令牌语境不变量被破坏（`refMech refCfg` + `badTokenMech`：`checkToken` 恒真接受语境不符令牌） |
| 非空虚 | `nonvacuity`、`refInit_nonempty` | `refInit` 有满足实例（空参考状态），且 `SecarchCore.Nonvacuous` 成立 |
| 算法敏捷性 | `algorithm_agility` | 同一机制在 `refCfg`（ES256）与 `refCfgRsa`（RS256）两种 `selectedAlg` 下都满足 `ConfigMatches`：换算法只改配置，不改定理 |
| 参考见证 | `refCfgMatches`、`refCfgRsaMatches`、`refMechCorrect`、`refInit_empty`、`refEmpty_init` | 可满足性与配置必要性的证据地基 |
| 迁移闭包 | `anyStepThreats`、`anyStepThreats_covers`、`anyStepThreats_sub`、`reachable_le`、`reachable_anyStepThreats` | 把「机制自身一步迁移」编码成单元素威胁模型，使区分反例写成与条目定理完全相同的攻击闭包形状 |

`Threats.lean` 提供四条威胁向量 `tvAuthCrossChannel` / `tvTokenContextMismatch` /
`tvReplayEffect` / `tvDeputyUnauthorized`、汇总列表 `threatVectors` 与覆盖引理
`threatModelCovers`（对任意机制成立，攻击定义均附带机制 `step` 合取以保证可证）。
所有伴随定理均列入 `Audit.lean` 的 `#print axioms` 审计。

## 7 密码学假设与算法敏捷性

* **密码学按基础假设处理**（`A-CRYPTO-primitives`，`kind := .primitiveAssumption`）：
  本包不形式化签名、MAC、摘要、密钥派生，也不把「某算法安全」写成定理。令牌被视为
  「在假设强度下无法被伪造/篡改」，任何密码分析的进展都会直接推翻该假设，而不是推翻
  Lean 证明。证据等级 E0。
* **算法选择是配置项**：`Config.allowedAlgs` 是白名单、`selectedAlg` 是当前算法；
  `ConfigMatches` 要求 `selectedAlg ∈ allowedAlgs`，`checkToken` 按 `selectedAlg` 判定。
  因此替换算法（例：ES256 → RS256）只需改配置快照并重新登记 `A-CFG-trust-boundary`，
  四条安全定理的陈述与证明不变。`algorithm_agility` 给出两种算法下的 `ConfigMatches`
  同时成立的机器检查证据。
* 本包不主张「算法强度由 Lean 保证」；算法强度、密钥管理与部署侧 TCB 由适配器/场景包
  的假设账本登记。

## 8 引用方式与构建

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd packs/theory/secarch-trust-boundary
lake build                 # 0 error
lake env lean Audit.lean   # 公理审计，输出仅白名单公理或「不依赖任何公理」
```

* 机器可读清单：`SecarchTrustBoundary/Pack.lean` 的 `pack : PackMeta`、`premises`、
  `entries`；稳定引用串由 `pack.cite entryId` 生成，例如
  `secarch-trust-boundary@0.1.0#trust-boundary.auth-binding`。
* 消费方 Lake 依赖：

```toml
[[require]]
name = "SecarchCore"
path = "../../packs/core"
```

* 证明入口：`SecarchTrustBoundary.lean`（import 全部模块）；
  条目定理在 `SecarchTrustBoundary/Theorems/TrustBoundary.lean`。

## 9 已知限制与复审条件

* `MechanismCorrect` 与 `ThreatModelCovers` 是**未证前提**：适配器必须按 `A-MECH-*` /
  `A-COVER-*` 登记 owner、证据与有效期，否则四条条目不成立。
* 参考机制 `refMech` 是抽象状态机（单进程、无并发）：不建模并发竞态、持久化与
  会话恢复；真实实现的并发正确性属于 TCB。
* 模型不建模传输层握手、IdP 信任链与密钥轮换；`A-CRYPTO-primitives` 之外的密码学
  部署细节全部在模型外。
* 不变量是「安全性质的必要条件」：例如 `confused_deputy_impossible` 只要求「有记录
  必须有授权或代表自己」，不建模授权的管理策略是否合理（授权错误仍可导致越权）。
* 复审条件：`Config` 字段变化、`EventKind` 增加事件类别、`MechanismCorrect` 契约变化、
  或 `A-CRYPTO-primitives` 假设被削弱时，必须重跑 `lake build` 与 `Audit.lean` 并更新
  `reviewedAt`。
