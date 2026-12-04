# secarch-scenario-gateway-authn —— API 网关 + 统一身份认证场景

场景包 id：`secarch-scenario-gateway-authn`　Lean 包：`SecarchScenarioGatewayAuthn`
版本：0.1.0　许可证：MIT　评审日期：2026-12-04　格式版本：1.3

本包是一个**公开标准**的「API 网关 + 统一身份认证」架构场景：外网客户端请求经
API 网关（Envoy 类）做认证（JWT/OIDC，可选 mTLS）与授权（`ext_authz`，默认拒绝），
后端服务只信任网关转发的身份上下文；IdP 负责签发/校验令牌（RS256/ES256 可换）。
**不绑定厂商**：Envoy 只作为「网关类产品」的一个已验证实例；OIDC Provider 只作为
「IdP 类产品」的实例。

本包把两个已 PASS 的适配器模型组合进一个统一 `ScenarioState`，在场景威胁模型下
给出端到端定理：

- 网关模型：`secarch-adapter-gateway`（mediation + trust-boundary 两个机制实例）；
- IdP 模型：`secarch-adapter-identity`（trust-boundary 机制实例）；
- 理论依赖：`secarch-mediation`、`secarch-trust-boundary`、`secarch-core`。

---

## 1. 部署拓扑

```text
                          ┌──────────────────────────── 内网边界 ────────────────────────────┐
                          │                                                                  │
  ┌──────────┐   (1)      │   ┌──────────────────────────┐   (4)    ┌───────────────────┐  │
  │ 外网客户端 │ ─HTTPS──▶ │   │  API 网关（Envoy 类）      │ ───────▶ │ 后端服务           │  │
  │ (浏览器/  │            │   │  ① TLS 终止（可选 mTLS）  │          │  只信任网关转发的   │  │
  │  脚本)    │ ◀──(8)──── │   │  ② jwt_authn 认证          │ ◀──(7)── │  身份上下文(X-User)│  │
  └──────────┘            │   │  ③ ext_authz 授权（PEP）   │          └───────────────────┘  │
                          │   │  ④ 默认拒绝 / 路由         │                                 │
                          │   └───────┬──────────▲───────┘                                 │
                          │       (2) │          │ (3)(6)                                   │
                          │           ▼          │                                          │
                          │   ┌──────────────────┴───────────┐                              │
                          │   │  PDP（ext_authz 授权服务）     │                              │
                          │   └──────────────────────────────┘                              │
                          │                                                                  │
                          │   ┌──────────────────────────┐                                   │
                          │   │  IdP（OIDC Provider）      │  (5) 签发 JWT（RS256/ES256）      │
                          │   │  discovery / JWKS / token │      JWKS 公钥由网关拉取          │
                          │   └──────────────────────────┘                                   │
                          └──────────────────────────────────────────────────────────────────┘
```

编号数据流：

| # | 流向 | 说明 | 模型中的对应 |
|---|------|------|--------------|
| 1 | 客户端 → 网关 | HTTPS 请求携带 `Authorization: Bearer <JWT>`（可选 mTLS 客户端证书） | `GatewayEvent.authenticate` / `check` |
| 2 | 网关(ext_authz) → PDP | 把请求语境（主体/动作/资源）送 PDP 判定 | `SecarchMediation.Request` |
| 3 | PDP → 网关 | `allow` / `deny`，未命中策略默认拒绝 | `Decision`、`defaultDeny` |
| 4 | 网关 → 后端 | 仅当 PEP 允许后转发，并注入身份上下文 | `GatewayEvent.commit` |
| 5 | IdP 签发 | `/token` 签发 JWT（iss/aud/sub/exp/jti/alg） | `IdentityEvent.issue`、`Token` |
| 6 | 网关 → IdP/JWKS | 拉取公钥与 discovery 元数据（离线校验） | `IdentityConfig` 的 issuer/audience/allowedAlgs |
| 7 | 后端 → 网关 | 响应回传；后端不自行解析令牌 | 帧保持（`s'.idp = s.idp` 等） |
| 8 | 网关 → 客户端 | 响应（含 401/403 默认拒绝） | `EffectRecord` |

**信任边界**（R12 要求的 PEP/PDP 标注）：

- 边界 B1：外网 ↔ 网关（TLS/mTLS 终止）。越过它的数据不可信；`mTLS` 可选但启用时
  通道绑定必须生效（`AuthBinding`）。
- 边界 B2：网关 ↔ PDP（`ext_authz`）。PEP 只在 PDP 允许且许可未过期时产生效果
  （`CompleteMediation`、`PepPdpConsistent`）。
- 边界 B3：网关 ↔ 后端。后端**只**信任网关转发的身份上下文；任何绕过网关的直连
  都必须被网络策略阻断（`NoBypass` + `A-DEPLOY-gateway-authn`）。
- 边界 B4：网关/IdP ↔ 令牌。令牌是跨边界的身份断言，必须满足语境约束
  （`TokenContextBound`）且不可重放（`ReplayImpossible`）。

**图元素 → 模型 → 定理/PO → 证据**：

| 图元素 | 模型元素 | 定理 / 证明义务 | 证据 |
|--------|----------|-----------------|------|
| 客户端→网关(1) | `GatewayEvent.check` / `authenticate` | `AuthBinding` | `scenario_gateway_authn_auth_binding` |
| PEP(3) | `GatewayConfig.pepEnabled`、`CheckRecord` | `CompleteMediation`、`NoBypass` | `..._complete_mediation`、`..._no_bypass` |
| PDP(3) | `GatewayConfig.pdpPolicy`、`Decision` | `DefaultDeny`、`PepPdpConsistent` | `..._default_deny`、`..._pep_pdp_consistent` |
| JWT(1)(6) | `Token`、`gatewayCheckToken` | `TokenContextBound`、`ReplayImpossible` | `..._token_context_bound`、`..._replay_impossible` |
| IdP(5) | `IdentityEvent.issue`、`identityCheckToken` | `AuthBinding`（RS256/ES256） | `..._auth_binding_rs256`、`..._auth_binding_es256` |
| 代表调用/多租户 | `GatewayEvent.delegate/grant` | `ConfusedDeputyImpossible` | `..._confused_deputy_impossible` |
| 算法选择 | `allowedAlgs` / `selectedAlg` | ConfigMatches（两算法各一） | `..._gateway_algorithm_agility`、`..._idp_algorithm_agility` |

---

## 2. 威胁模型表（SGA-TV-01…09）

威胁向量定义在 `SecarchScenarioGatewayAuthn/TM.lean`。每条向量的语义是
**「事件形状 ∧ 场景迁移系统的一步」**（沿用理论包 `Threats.lean` 的写法）：
它描述攻击者可尝试的迁移，证明义务是这条迁移被场景系统捕获
（`SecarchCore.Captured`），从而 `SecarchCore.ThreatModelCovers` 成立。

| id | 威胁 | 引用标准 | 捕获方式（Lean） | 为什么重要 |
|----|------|----------|------------------|------------|
| SGA-TV-01 | 令牌伪造 / 签名绕过（含 `alg=none`） | RFC 8725（JWT BCP）§3.1/§4.1；RFC 7519 §5.2；OWASP ASVS 4.0 V3.5；OWASP API Top10 2023 API2；MITRE ATT&CK T1550.001 | `specSga01`：任意「携带令牌的 `check`」事件；由 `TokenContextBound`（iss/aud/alg/exp 强制）与 `ConfusedDeputyImpossible` 共同排除 | 伪造令牌可直接冒充任意主体；`alg=none` 与密钥混淆是最常见的 JWT 实现级绕过 |
| SGA-TV-02 | 跨受众（aud）/跨签发方（iss）重放 | RFC 7519 §4.1.1/§4.1.3；RFC 8725 §3.9；OIDC Core 1.0 §3.1.3.7 | `specSga02`：`check` 事件中 `tok.audience ≠ 配置 audience` 或 `tok.issuer ≠ 配置 issuer` | 同一 IdP 为其他服务签发的令牌被拿到本 API 使用（audience confusion） |
| SGA-TV-03 | 过期令牌复用 | RFC 7519 §4.1.4；RFC 8725 §3.8；ASVS V3.5.2；NIST SP 800-207 §3.1 | `specSga03`：`check` 事件中 `tok.age > maxTokenAge` | 短有效期是令牌泄露后的核心止损手段；时钟偏移与缓存会放大风险 |
| SGA-TV-04 | confused deputy（低权限用户借网关权限访问高权限接口） | OWASP API Top10 API5；NIST SP 800-207 §3.2；MITRE ATT&CK T1078 | `specSga04`：`delegate` 事件中代表他人且无显式授权 | 网关/PDP 往往持有更高权限，代表调用（on-behalf-of）是典型混淆代理点 |
| SGA-TV-05 | 授权旁路（未走 `ext_authz` 的路径 / 默认放行） | ASVS V4.1/V11.1；API Top10 API5；NIST SP 800-207 §3.1 | `specSga05`：`commit` 事件中 `pepOn = false` | 一条未挂 `ext_authz` 的路由即可绕过全部认证授权（配置漂移/新路由） |
| SGA-TV-06 | 算法降级 / 算法混淆（换弱算法或 `alg=none`） | RFC 8725 §3.1/§3.2；RFC 7515 §4.1.1；ASVS V3.5；ATT&CK T1550 | `specSga06`：`check` 事件中 `alg = "none"` 或 `alg ∉ allowedAlgs` | 算法白名单是防降级攻击的唯一结构性手段（HS256/RS256 混淆等） |
| SGA-TV-07 | IdP 越权签发（错误 aud/iss） | OIDC Core 1.0 §3.1.3.7；RFC 7519 §4.1.3；RFC 8725 §3.9 | `specSga07`（跨模型，IdP 侧）：`issue` 事件中 aud/iss 与配置不符 | IdP 是信任根；签发错误配置会系统性污染所有下游验证 |
| SGA-TV-08 | 凭据跨通道使用（channel binding 破坏） | RFC 8705 §3（mTLS 绑定令牌）；RFC 8446；ASVS V3.2；ATT&CK T1557 | `specSga08`（IdP 侧）：`call` 事件的 `tok.subject ≠ cred.subject` | 令牌被盗后若能换通道使用，则 TLS 通道绑定形同虚设 |
| SGA-TV-09 | 令牌跨通道重放（跨模型） | RFC 8705 §3；ASVS V3.5.3/V3.2；ATT&CK T1550/T1557；NIST SP 800-207 §3.2 | `specSga09`（跨模型）：网关 `check` 携带的令牌恰是另一通道已签发的令牌 | 需要**同时**看网关与 IdP 两个模型的状态才能表达，是本包组合建模的关键向量 |

覆盖性论证见 §3；每条向量都有一条 `Captured` 证明（`TM.lean`）与一条覆盖定理
（`Coverage.lean` 的 `coverage_sga_tv_01…09`）。

---

## 3. 覆盖性论证

目标（SPEC §5.2 形状）：`SecarchCore.ThreatModelCovers (scenarioStep idpCfg) (tm idpCfg)`。

结构：

1. `tm` 由三段拼接（左结合）：
   `gatewayThreats.map liftGatewayThreat ++ (identityThreats idpCfg).map liftIdentityThreat ++ crossModelThreats idpCfg`。
   - `gatewayThreats`：6 条网关侧向量，定义在 `GatewayState/GatewayEvent`；
   - `identityThreats`：2 条 IdP 侧向量，定义在 `IdentityState/IdentityEvent`；
   - `crossModelThreats`：1 条跨模型向量，直接定义在 `ScenarioState/ScenarioEvent`；
   - `liftGatewayThreat` / `liftIdentityThreat` 把单侧向量提升到组合态，攻击谓词
     精确追加帧等式（`s'.idp = s.idp` / `s'.gateway = s.gateway`），与
     `scenarioStep` 的两分支一一对应。
2. 逐向量 `Captured`（`TM.lean`）：
   - `gatewaySpecs_captured`、`identitySpecs_captured`、`crossModelSpecs_captured`
     —— 对 spec 列表逐项 `rcases`；
   - `gatewayThreats_captured` / `identityThreats_captured` —— `List.mem_map` 拆解；
   - `captured_lift_gateway` / `captured_lift_identity` —— 取单侧 `h.2`、补帧等式；
   - `crossModelThreats_captured` —— 直接取跨模型 attack 的 `scenarioStep` 分量。
3. 覆盖定理（`Coverage.lean`）：
   - `coverage_sga_tv_01 … coverage_sga_tv_09`：逐向量，`spec` 形态；
   - `coverage_gateway_part` / `coverage_identity_part` / `coverage_cross_part`：
     三段各自的 `ThreatModelCovers`；
   - `coverage (idpCfg) : ThreatModelCovers (scenarioStep idpCfg) (tm idpCfg)`：
     `intro tv htv; simp only [tm, List.mem_append] at htv; rcases …`;
   - `attack_closure_subset_step (idpCfg)`：攻击闭包中的一步必是场景迁移的一步
     （`Scenario` 与 `Coverage` 共用的桥）；
   - `tm_length = 9`、`tm_nonempty`、`gatewaySpecs_length = 6`、
     `identitySpecs_length = 2`、`crossModelSpecs_length = 1`。
4. 非空洞性：`tm` 非空（9 条），且初始状态上存在攻击闭包步骤
   （`scenario_gateway_authn_attack_closure_nonempty`），说明覆盖不是「空威胁模型
   平凡覆盖」；`A-THRESHOLD` 登记 `tm` 只是真实威胁模型的**下界**。

---

## 4. 端到端结论

全部端到端定理命名前缀 `scenario_gateway_authn_`，证明形状保留攻击闭包：

```text
SecarchCore.Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
  (fun s => <适配器/理论不变式> <mechanism> <config> s.<side>)
```

即「在场景威胁模型下的每一步可迁移状态都满足目标性质」。`hMech`（适配器登记的
`MechanismCorrect` 迁移前提）保留为显式参数；`hCfg` 由适配器已证的
`strictBaseline_*_matches` / `oidc*Baseline_configMatches` 常量消去；`hCover`
由本包 `coverage` 消去。

### 4.1 网关 mediation（PEP/PDP）

| 定理 | 结论 | 关键前提 |
|------|------|----------|
| `scenario_gateway_authn_complete_mediation` | `CompleteMediation`：每个已提交效果都有同请求、允许、同代数的检查记录 | `hMech`（`A-MECH-mediation`） |
| `scenario_gateway_authn_default_deny` | `DefaultDeny`：PDP 未命中策略一律拒绝 | 同上 |
| `scenario_gateway_authn_pep_pdp_consistent` | `PepPdpConsistent`：PEP 判定 = PDP 判定 | 同上 |
| `scenario_gateway_authn_no_bypass` | `NoBypass`：所有效果都经 PEP | 同上 + `A-DEPLOY` |

### 4.2 网关 trust-boundary（令牌/通道/重放/代理）

| 定理 | 结论 | 关键前提 |
|------|------|----------|
| `scenario_gateway_authn_auth_binding` | `AuthBinding`：凭据只能用在其认证通道且绑定主体 | `hMech`（`A-MECH-trust-boundary`） |
| `scenario_gateway_authn_token_context_bound` | `TokenContextBound`：iss/aud/alg/exp/通道主体全部匹配 | 同上 |
| `scenario_gateway_authn_replay_impossible` | `ReplayImpossible`：nonce 已消费、序号推进、重放无迁移 | 同上 |
| `scenario_gateway_authn_confused_deputy_impossible` | `ConfusedDeputyImpossible`：代表调用需显式授权 | 同上（直接调理论定理） |

### 4.3 IdP 侧（RS256 / ES256 算法敏捷性）

| 定理 | 结论 | 配置 |
|------|------|------|
| `scenario_gateway_authn_auth_binding_rs256` | IdP `AuthBinding` | `oidcRsaBaseline`（RS256） |
| `scenario_gateway_authn_token_context_bound_rs256` | IdP `TokenContextBound` | RS256 |
| `scenario_gateway_authn_replay_impossible_rs256` | IdP `ReplayImpossible` | RS256 |
| `scenario_gateway_authn_confused_deputy_impossible_rs256` | IdP `ConfusedDeputyImpossible` | RS256 |
| `scenario_gateway_authn_auth_binding_es256` | IdP `AuthBinding` | `oidcEs256Baseline`（ES256） |
| `scenario_gateway_authn_token_context_bound_es256` | IdP `TokenContextBound` | ES256 |

### 4.4 聚合与见证

| 定理 | 结论 |
|------|------|
| `scenario_gateway_authn_all_properties` | 聚合：场景态同时满足 12 项性质（网关 4 中介 + 4 信任边界 + IdP RS256 4 条） |
| `scenario_gateway_authn_gateway_algorithm_agility` | 网关两算法各有 `ConfigMatches` 且选定算法不同 |
| `scenario_gateway_authn_idp_algorithm_agility` | IdP 两算法各有 `ConfigMatches` 且选定算法不同 |
| `scenario_gateway_authn_mechanism_premises_satisfiable` | 非空洞：两机制前提各有理论参考机制见证 |
| `scenario_gateway_authn_config_matches` | 两配置匹配常量（`strictBaseline_mediation_matches` / `strictBaseline_trust_matches`） |
| `scenario_gateway_authn_lax_config_discriminator` | 配置反例：`laxNoAuthz` 不满足 ConfigMatches（配置前提必要性） |
| `scenario_gateway_authn_attack_closure_nonempty` | 初始状态存在攻击闭包步骤（非空真） |
| `scenario_gateway_authn_initialState_nonempty` | 初始状态非空 |

### 4.5 引用示例

```lean
import SecarchScenarioGatewayAuthn

open SecarchScenarioGatewayAuthn
open SecarchCore

-- 引用本包条目（Pack 元数据）：pack.cite 生成 `id@version#entryId`
#check pack.cite "scenario.gateway-authn-token-context-bound"
-- = "secarch-scenario-gateway-authn@0.1.0#scenario.gateway-authn-token-context-bound"

-- 端到端结论：在适配器机制前提成立时，场景威胁模型下令牌语境约束恒成立
example
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    SecarchCore.Invariant (attackClosure idpRsaCfg) (scenarioInit idpRsaCfg)
      (fun s => SecarchTrustBoundary.TokenContextBound gatewayTrustMech gatewayTrustCfg s.gateway) :=
  scenario_gateway_authn_token_context_bound idpRsaCfg hMech
```

---

## 5. 前提账本摘要（8 条）

完整账本见 `SecarchScenarioGatewayAuthn/Assumptions.lean`（owner/evidence/validUntil/ifFalse 齐全）。

| id | 类别 | 摘要 | 证据等级 | 有效期 |
|----|------|------|----------|--------|
| A-THRESHOLD | hypothesis | `tm` 是真实威胁模型的下界（9 条向量覆盖公开标准映射） | E2（威胁建模评审 + 标准映射） | 2027-06-04 |
| A-DEPLOY-gateway-authn | config | 全部入口经网关、`ext_authz` 强制 + 默认拒绝、JWT 必验 iss/aud/exp/alg 白名单、短有效期、后端不直接暴露、mTLS 可选 | E2（配置基线 + 审计 + 渗透测试） | 2027-06-04 |
| A-MECH-mediation | mechanism | 引用 `secarch-adapter-gateway#A-MECH-mediation`（真实网关 → `SecarchMediation.Mechanism` 的迁移 attestation） | E2（适配器登记，未证迁移） | 2027-06-04 |
| A-MECH-trust-boundary | mechanism | 引用 `secarch-adapter-gateway#A-MECH-trust-boundary` 与 `secarch-adapter-identity#A-MECH-trust-boundary` | E2（适配器登记，未证迁移） | 2027-06-04 |
| A-CRYPTO-gateway-authn | primitiveAssumption | RS256/ES256 原语不可攻破；不提供算法安全证明，换算法只换配置 | 无（基础假设） | 2027-06-04 |
| A-VER-envoy | version | Envoy 基线 ≥1.7.0（ext_authz ≥1.6.0、jwt_authn ≥1.7.0、ext_proc ≥1.17.0、mTLS ≥1.0.0），版本矩阵 §2.4 verified 行 | E2 | 2027-06-04 |
| A-VER-oidc | version | OIDC Core 1.0 / RFC 7519 / RFC 7518 / RFC 8705 / RFC 7636，版本矩阵 §2.5 verified 行 | E2 | 2027-06-04 |
| A-TCB-gateway-idp | tcb | 网关二进制、JWT 库、IdP 实现、密钥管理、控制面、主机运行时受信 | E2（SBOM/校验/渗透测试） | 2027-06-04 |

> 证据等级口径：E1 公开标准/文档；E2 工程证据（配置、测试、审计、评审）；E3 独立形式化或独立评审结论。本包结论最高可达 **A 级**（理论最高档；机制迁移前提 A-MECH-* 未形式化、密码学仅基础假设），**不得对外表述为「已证明安全」**（[method.md](../../../references/method.md) §1.3）。

### 5.1 机制/配置前提在定理中的位置

- `hMech`：端到端定理的显式参数（`secarch-gateway` 与 `identity` 两个适配器的
  `MechanismCorrect` 迁移前提）。本包不重复证明，只把适配器 attestation 作为
  前提传入；
- `hCfg`：由适配器已证常量 `strictBaseline_mediation_matches`、
  `strictBaseline_trust_matches`、`oidcRsaBaseline_configMatches`、
  `oidcEs256Baseline_configMatches` 消去；
- `hCover`：由本包 `coverage (idpCfg)` 消去。

---

## 6. 算法敏捷性（RS256 / ES256）

- 算法身份在模型中**只是配置值**：`SecarchTrustBoundary.Config.selectedAlg`、
  `allowedAlgs`；语境校验 `checkToken` 要求 `tok.alg = selectedAlg ∧ alg ∈ allowedAlgs`。
- 网关：`strictBaseline`（RS256）与 `agileEs256`（ES256）各有一份
  `SecarchTrustBoundary.ConfigMatches` 证明（`strictBaseline_trust_matches`、
  `agileEs256_trust_matches`），且两者 `selectedAlg` 不同
  （`scenario_gateway_authn_gateway_algorithm_agility`）。
- IdP：`oidcRsaBaseline` 与 `oidcEs256Baseline` 各有一份
  `ConfigMatches` 证明（`oidcRsaBaseline_configMatches`、
  `oidcEs256Baseline_configMatches`），`identity_algorithm_agility` 直接引用；
  IdP 侧端到端结论在两种算法下各至少一条。
- 换算法（RSA → ECDSA）**不需要改任何安全定理**，只需要：换配置、换密钥、
  重新确认 `A-CRYPTO-gateway-authn` 与 `A-TCB-gateway-idp`。这正是「算法敏捷性」
  的形式化含义：机制与证明不依赖具体算法。

---

## 7. 模型外内容（excludes）

与 `Pack.lean` 的 `excludes` 一致：

1. **实现漏洞**：HTTP 解析差异、请求走私（RFC 9112 §3.3 边界）、JWT/JWS 库解析
   缺陷、IdP 实现漏洞。这些属于 TCB（`A-TCB-gateway-idp`），不由本包定理覆盖。
2. **密码学**：本包不形式化 RS256/ES256，不提供算法安全性证明；仅基础假设
   （`A-CRYPTO-gateway-authn`）。
3. **机制迁移**：真实网关/IdP 的抽象机与适配器模型的一致性未在本包证明
   （`A-MECH-mediation` / `A-MECH-trust-boundary` 转移前提）。
4. **威胁完备性**：`tm` 是真实威胁模型的下界（`A-THRESHOLD`），未列向量不在结论内。

## 8. 已知限制

- **两模型共享的只是组合框架**：`ScenarioState` 用帧等式把网关与 IdP 状态并置，
  但两条迁移路径（网关事件 / 身份事件）**互斥发生**；真实系统中网关会向 IdP
  发请求/拉 JWKS，这些交互被抽象为配置（issuer/audience/alg）而非显式事件。
- **威胁向量语义是「违反目标的迁移」**：`attack` 谓词 = 事件形状 ∧ 系统一步。
  因此覆盖证明说明「该攻击面已被模型表达」，而不是「攻击者一定成功/一定失败」；
  安全结论来自不变式（`TokenContextBound` 等），二者配合使用。
- **网关侧没有 `confused_deputy` 的适配器实例化定理**：本包直接调用理论定理
  `SecarchTrustBoundary.confused_deputy_impossible` 并用适配器已证
  `strictBaseline_trust_matches` 消去配置前提；这是组合层面的补充，不是适配器
  已登记的结论。
- **`tm` 非空洞性只证到存在性**（9 条向量 + 初始状态上的攻击闭包步骤），不代表
  每条向量都能在真实部署中触发；触发条件以 §2 的引用标准为准。
- **时钟与撤销**：模型用 `age`/`revoked` 抽象过期与撤销；时钟偏移、撤销传播延迟
  不在模型内（由 `A-DEPLOY-gateway-authn` 的短有效期约束缓解）。
- **mTLS 可选**：启用 mTLS 时通道绑定（`AuthBinding`）成立；未启用时身份绑定只
  依赖令牌语境（`TokenContextBound`），此时令牌被盗即为高风险。
- **版本矩阵核实日期为 2026-12-04**：`A-VER-envoy` / `A-VER-oidc` 到期需复审；
  规范/产品版本漂移时本包结论需重新评估。

---

## 9. 文件与验收

```text
secarch-scenario-gateway-authn/
├── lakefile.toml
├── lean-toolchain                     # leanprover/lean4:v4.36.0
├── .gitignore
├── SecarchScenarioGatewayAuthn.lean   # 入口（import 六模块）
├── SecarchScenarioGatewayAuthn/
│   ├── Standard.lean                  # SecarchCore.Standard 类型别名
│   ├── TM.lean                        # 场景状态/迁移 + 9 条威胁向量 + Captured
│   ├── Coverage.lean                  # ThreatModelCovers + 逐向量覆盖定理
│   ├── Scenario.lean                  # lift/可达性投影 + 22 条端到端/见证定理（Pack 登记 18 条）
│   ├── Assumptions.lean               # 8 条前提账本
│   └── Pack.lean                      # pack 元数据 + 18 条条目
├── Audit.lean                         # 76 条 #print axioms 公理审计
└── README.md
```

验收命令（在包目录）：

```bash
export PATH="$HOME/.elan/bin:$PATH"
lake build                      # 0 error
lake env lean Audit.lean        # 只允许 propext / Classical.choice / Quot.sound
```

在 skill 根目录（`lean-security-architecture/`）：

```bash
python3 packs/scripts/check_packs.py --pack packs/scenarios/secarch-scenario-gateway-authn
```

本包：`lake build` 通过、`Audit.lean` 全部定理公理白名单、`check_packs.py` PASS。
无 `sorry` / `admit`；未修改任何依赖包。

## 10. 结论等级与前置条件

- 结论等级：**A**（理论最高档：模型级验证 + 机制迁移前提未证 + 密码学基础假设；
  未做实现级验证）；不得写成「已证明安全」「可上线」或「已通过验证」。
- 七类前置条件与 owner：组织（安全架构评审，`threat-model-review`）、平台
  （网关/IdP 版本与配置基线，`platform-security`）、身份（IdP 颁发与撤销流程，
  `platform-security`）、网络（全部入口经网关、后端无公网直连，`platform-security`）、
  数据（令牌不含敏感 PII、JWKS 缓存策略，`crypto-review`）、运维（配置审计与
  证书/密钥轮换，`platform-security`）、人员（JWT/OIDC 安全培训，`threat-model-review`）。
  各条缺失后果与补齐动作见 `Assumptions.lean` 的 `ifFalse` 与本节。
