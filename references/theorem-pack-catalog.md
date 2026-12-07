# 定理包目录（v1.3）

> 本文回答四件事：`packs/` 下有哪些包；每个包覆盖什么、依赖谁；每个包有哪些可引用条目；
> 引用串怎么写、版本门槛怎么核。
>
> 格式字段见 [theorem-pack-format.md](theorem-pack-format.md)；
> 三前提与 P0–P4 门禁见 [theorem-pack-correctness.md](theorem-pack-correctness.md)；
> 使用/创作/选型流程见 [theorem-pack-guide.md](theorem-pack-guide.md)；
> 分类登记见 [theorem-taxonomy.md](theorem-taxonomy.md)；
> 工程结构与写入边界见 [../packs/SPEC.md](../packs/SPEC.md)；
> 版本门槛来源见 [open-source-version-matrix.md](open-source-version-matrix.md)。

## 0 使用说明

### 0.1 口径

- 本目录登记 `packs/` 家族的全部 20 个包：1 个 core、9 个理论包、6 个适配器包、4 个场景包。
  层归属以目录与包名为准：`packs/theory/`、`packs/adapters/`、`packs/scenarios/`。
- 全部包 `version = "0.1.0"`、`formatVersion = "1.3"`；原 17 包 `reviewedAt` 为 `2026-12-04`，本次新增/修订的 `secarch-mediation`、`secarch-identity-binding`、`secarch-audit-integrity` 为 `2026-12-05`，`secarch-governance` 为 `2026-12-07`。
- **条目数**取各包 `Pack.lean` 的 `entries` 长度。**定理数**取 `check_packs.py` 的
  公共 `theorem`/`lemma` 声明口径（排除 `private`、按全名去重；即检查器输出行
  `theorems=N`），用于规模参考，不等于可引用条目数。
- 计数以实际 `Pack.lean` 与源文件为准；本目录不复制字段定义，不替代各包 `README.md`
  与 `pack-meta.lock.json`。
- **条目表由脚本生成**：core、9 个理论包与 6 个适配器包的条目表由
  [`scripts/gen_pack_catalog.py`](../scripts/gen_pack_catalog.py) 从各包
  `pack-meta.lock.json` 生成，不要手改；4 个场景包的条目表保留人工分组，
  脚本同时校验 id 与条数。改了包或 lock 后运行
  `python3 scripts/gen_pack_catalog.py --write`。

### 0.2 状态图例

| 状态 | 含义 |
|------|------|
| 已落盘 | 目录、`Pack.lean`、`Audit.lean`、`README.md` 齐全，`check_packs.py` 的 P1/P2 与包级审计通过，可按 §7 核对引用 |
| 候选（已落盘） | 同上，但尚未满足 guide §2.2 的「≥2 个适配器消费」发布门槛；可供设计与引用评审，发布 tag 前须补消费者或记录等价覆盖理由 |

2026-12-05 起，19 个包全部已落盘；2026-12-07 新增 `secarch-governance`，现共 20 个包。
`secarch-identity-binding`、`secarch-audit-integrity` 与 `secarch-governance` 标为候选
（未达 ≥2 适配器消费门槛），其余 17 包沿用 2026-12-04 收口状态。
`check_packs.py --all --skip-build` 实测 20/20 PASS（2026-12-07 口径）。

> 注意：20 个包（包版本统一 `0.1.0`）**尚未各自打发布 tag**；引用时以本目录的包版本与 `reviewedAt` 为准，不要用 skill 仓库的版本号代替包版本。
> 引用串格式固定为 `<pack-id>@<pack-version>#<entry-id>`；在包发布 tag 之前，
> 引用串只用于仓库内登记与评审，对外证明书须等包 tag 后再落引用记录。
> 条目 `status` 分布：core 8 条为 `formalSemantics`（语义层元定理），
> 其余已落盘条目为 `modelChecked`（模型级证据，A 级上限：理论最高档，不是 S 档）。

### 0.3 引用前必读

1. 引用前按 [theorem-pack-guide.md](theorem-pack-guide.md) §6.2 做七核对（可解析、版本、配置、机制前提、威胁覆盖、证据种类、时效）。
2. 只看本目录的条目数不能判断适用性；先看条目的 `premises`、`satisfiableBy`、`discriminates` 与包 `excludes`。
3. 版本门槛以 [open-source-version-matrix.md](open-source-version-matrix.md) 的 `verified` 行为准；`draft` 行不得作为结论证据。
4. 未通过 `check_packs.py` 的包不得出现在证明书证据表。当前 20 包均已落盘、
   `--all --skip-build` 20/20 PASS；但各包尚无独立发布 tag，对外引用仍须按
   §0.2 的 tag 条件执行。

---

## 1 总览

| 层 | pack id | Lean 包名 | 版本 | 条目数 | 定理数 | 直接依赖 | 状态 |
|---|---|---|---:|---:|---:|---|---|
| core | `secarch-core` | `SecarchCore` | 0.1.0 | 8 | 12 | — | 已落盘 |
| theory | `secarch-isolation` | `SecarchIsolation` | 0.1.0 | 5 | 73 | Core | 已落盘 |
| theory | `secarch-mediation` | `SecarchMediation` | 0.1.0 | 10 | 72 | Core | 已落盘 |
| theory | `secarch-capability` | `SecarchCapability` | 0.1.0 | 4 | 36 | Core | 已落盘 |
| theory | `secarch-trust-boundary` | `SecarchTrustBoundary` | 0.1.0 | 4 | 59 | Core | 已落盘 |
| theory | `secarch-hook` | `SecarchHook` | 0.1.0 | 4 | 49 | Core | 已落盘 |
| theory | `secarch-canonicalization` | `SecarchCanonicalization` | 0.1.0 | 6 | 87 | Core | 已落盘 |
| theory | `secarch-identity-binding` | `SecarchIdentityBinding` | 0.1.0 | 9 | 33 | Core | 候选（已落盘） |
| theory | `secarch-audit-integrity` | `SecarchAuditIntegrity` | 0.1.0 | 3 | 18 | Core | 候选（已落盘） |
| theory | `secarch-governance` | `SecarchGovernance` | 0.1.0 | 1 | 16 | Core | 候选（已落盘） |
| adapter | `secarch-adapter-container` | `SecarchAdapterContainer` | 0.1.0 | 8 | 35 | Core、Isolation、Capability | 已落盘 |
| adapter | `secarch-adapter-k8s` | `SecarchAdapterK8s` | 0.1.0 | 7 | 63 | Core、Isolation、Mediation | 已落盘 |
| adapter | `secarch-adapter-gateway` | `SecarchAdapterGateway` | 0.1.0 | 9 | 34 | Core、Mediation、TrustBoundary | 已落盘 |
| adapter | `secarch-adapter-identity` | `SecarchAdapterIdentity` | 0.1.0 | 8 | 35 | Core、TrustBoundary | 已落盘 |
| adapter | `secarch-adapter-agentplugin` | `SecarchAdapterAgentPlugin` | 0.1.0 | 7 | 31 | Core、Hook、Capability | 已落盘 |
| adapter | `secarch-adapter-httpproxy` | `SecarchAdapterHttpProxy` | 0.1.0 | 9 | 108 | Core、Canonicalization、Mediation | 已落盘 |
| scenario | `secarch-scenario-multitenant-agent` | `SecarchScenarioMultitenantAgent` | 0.1.0 | 18 | 104 | Core、Isolation、Mediation、Capability、AdapterK8s、AdapterContainer | 已落盘 |
| scenario | `secarch-scenario-gateway-authn` | `SecarchScenarioGatewayAuthn` | 0.1.0 | 18 | 58 | Core、Mediation、TrustBoundary、AdapterGateway、AdapterIdentity | 已落盘 |
| scenario | `secarch-scenario-agent-plugin` | `SecarchScenarioAgentPlugin` | 0.1.0 | 6 | 42 | Core、Hook、Capability、AdapterAgentPlugin | 已落盘 |
| scenario | `secarch-scenario-parser-differential` | `SecarchScenarioParserDifferential` | 0.1.0 | 25 | 105 | Core、Canonicalization、Mediation、AdapterHttpProxy | 已落盘 |

**合计**：20 个已落盘包 = **169 条条目 / 1070 条定理**（`check_packs.py --all --skip-build`
实测 20/20 PASS，2026-12-07 全量口径）。其中 `secarch-identity-binding` 9 条 / 33 定理、
`secarch-audit-integrity` 3 条 / 18 定理、`secarch-governance` 1 条 / 16 定理；`secarch-mediation` 由 6 条 / 55 定理扩为 10 条 / 72 定理
（新增失败分支 4 条）。其中 `secarch-adapter-httpproxy`
9 条 / 108 定理、`secarch-scenario-parser-differential` 25 条 / 105 定理，
两包于 2026-12-04 收口并通过 `--pack` 校验。

---

## 2 依赖分层

依赖方向只能向左：**scenarios → adapters → theory → core**；适配器之间不得互相依赖
（规则见 [theorem-pack-guide.md](theorem-pack-guide.md) §2.2 与 [../packs/SPEC.md](../packs/SPEC.md) §2）。

```mermaid
graph TD
  subgraph core["core（1）"]
    CORE["secarch-core<br/>8 条"]
  end
  subgraph theory["theory（9）"]
    ISO["secarch-isolation<br/>5 条"]
    MED["secarch-mediation<br/>10 条"]
    CAP["secarch-capability<br/>4 条"]
    TB["secarch-trust-boundary<br/>4 条"]
    HOOK["secarch-hook<br/>4 条"]
    CANON["secarch-canonicalization<br/>6 条"]
    IDB["secarch-identity-binding<br/>9 条"]
    AUD["secarch-audit-integrity<br/>3 条"]
    GOV["secarch-governance<br/>1 条"]
  end
  subgraph adapters["adapters（6）"]
    CONTAINER["secarch-adapter-container<br/>8 条"]
    K8S["secarch-adapter-k8s<br/>7 条"]
    GW["secarch-adapter-gateway<br/>9 条"]
    IDP["secarch-adapter-identity<br/>8 条"]
    PLUGIN["secarch-adapter-agentplugin<br/>7 条"]
    HTTPP["secarch-adapter-httpproxy<br/>9 条"]
  end
  subgraph scenarios["scenarios（4）"]
    MT["secarch-scenario-multitenant-agent<br/>18 条"]
    GA["secarch-scenario-gateway-authn<br/>18 条"]
    AP["secarch-scenario-agent-plugin<br/>6 条"]
    PD["secarch-scenario-parser-differential<br/>25 条"]
  end

  ISO --> CORE; MED --> CORE; CAP --> CORE; TB --> CORE; HOOK --> CORE; CANON --> CORE; IDB --> CORE; AUD --> CORE; GOV --> CORE
  CONTAINER --> ISO; CONTAINER --> CAP
  K8S --> ISO; K8S --> MED
  GW --> MED; GW --> TB
  IDP --> TB
  PLUGIN --> HOOK; PLUGIN --> CAP
  HTTPP --> CANON; HTTPP --> MED
  MT --> ISO; MT --> MED; MT --> CAP; MT --> K8S; MT --> CONTAINER
  GA --> MED; GA --> TB; GA --> GW; GA --> IDP
  AP --> HOOK; AP --> CAP; AP --> PLUGIN
  PD --> CANON; PD --> MED; PD --> HTTPP
```

文字版（同一条依赖链，便于 grep）：

```text
core:        secarch-core
theory:      isolation, mediation, capability, trust-boundary, hook, canonicalization, identity-binding, audit-integrity, governance → core
adapters:    container → isolation + capability
             k8s       → isolation + mediation
             gateway   → mediation + trust-boundary
             identity  → trust-boundary
             agentplugin → hook + capability
             httpproxy → canonicalization + mediation
scenarios:   multitenant-agent → isolation + mediation + capability + k8s + container
             gateway-authn     → mediation + trust-boundary + gateway + identity
             agent-plugin      → hook + capability + agentplugin
             parser-differential → canonicalization + mediation + httpproxy
```

### 2.1 理论包消费关系

| 理论包 | 直接消费者 | 场景旁证 |
|--------|------------|----------|
| `secarch-isolation` | container、k8s | multitenant-agent |
| `secarch-mediation` | k8s、gateway | multitenant-agent、gateway-authn |
| `secarch-capability` | container、agentplugin | multitenant-agent、agent-plugin |
| `secarch-trust-boundary` | gateway、identity | gateway-authn |
| `secarch-hook` | agentplugin | agent-plugin |
| `secarch-canonicalization` | httpproxy | parser-differential |
| `secarch-identity-binding` | 暂无适配器消费者（候选） | 暂无 |
| `secarch-audit-integrity` | 暂无适配器消费者（候选） | 暂无 |
| `secarch-governance` | 暂无适配器消费者（候选） | 暂无 |

`secarch-identity-binding`、`secarch-audit-integrity` 与 `secarch-governance` 目前没有适配器消费者，按 guide §2.2
只登记为候选，不进入「已发布」；`secarch-canonicalization` 目前有 2 个消费者：适配器 `httpproxy` 与场景
`parser-differential`。按 guide §2.2「理论包被 ≥2 个适配器消费才允许发布」的硬规则，
以场景作为第二消费者属于规则目的的等价覆盖（避免单适配器自证），**发布评审记录中
须写明该替代不降低双轨规则的目的**；若后续出现第二个真实适配器消费者，可回归标准形态。

---

## 3 core

`packs/core`（`SecarchCore`）是唯一无依赖的语义包：转移系统、不变量、威胁模型、
三前提的抽象接口、`Compat.lean` 三态裁决、`Standard.lean` 字段单一事实源。

<!-- gen:entries:secarch-core -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `core.reachable-init` | `SecarchCore.reachable_init` | `access-control` |
| `core.reachable-step` | `SecarchCore.reachable_step` | `access-control` |
| `core.invariant-rule` | `SecarchCore.invariant_of_init_and_step` | `access-control` |
| `core.invariant-elim` | `SecarchCore.invariant_elim` | `access-control` |
| `core.nonvacuous` | `SecarchCore.nonvacuous_of_init` | `access-control` |
| `core.attacks-preserve-invariant` | `SecarchCore.attacks_preserve_invariant` | `access-control` |
| `core.compat-applicable-and` | `SecarchCore.applicable_and` | `access-control` |
| `core.compat-nogo-monotone` | `SecarchCore.noGo_of_mem` | `access-control` |
<!-- /gen:entries:secarch-core -->

core 条目是元定理（`status = .formalSemantics`、`evidenceSubject` 留空，表示不指向
具体实现），不指向具体系统；引用它们支撑的是「推导结构」而不是「系统安全」。core 不配置
`Compat.lean`，也不受 P1「前提至少一条」的约束（格式文档 §10 的 core 豁免）。

---

## 4 理论包（9）

理论包只依赖 core，暴露四个固定符号（`Mechanism`/`Config`/`MechanismCorrect`/`ConfigMatches`，
见 [../packs/SPEC.md](../packs/SPEC.md) §5.1）。`MechanismCorrect` 只声明不证，
由适配器以前提账本登记；理论包证明的是不变量、组合定理与覆盖桥。

### 4.1 `secarch-canonicalization`（6 条，新）

代理与后端 URL/HTTP 解析规范化一致性的不可绕过、无路由混淆、无缓存混淆、无请求走私
理论包。layer 保留值 `proxy`，categories：`canonicalization`、`request-routing`、`http-semantics`。

<!-- gen:entries:secarch-canonicalization -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `canonicalization.idempotent` | `SecarchCanonicalization.canonicalization_idempotent` | `canonicalization` |
| `canonicalization.canonical-agreement` | `SecarchCanonicalization.canonicalization_canonical_agreement` | `canonicalization` |
| `canonicalization.no-differential-bypass` | `SecarchCanonicalization.canonicalization_no_differential_bypass` | `request-routing` |
| `canonicalization.no-route-confusion` | `SecarchCanonicalization.canonicalization_no_route_confusion` | `request-routing` |
| `canonicalization.no-cache-confusion` | `SecarchCanonicalization.canonicalization_no_cache_confusion` | `http-semantics` |
| `canonicalization.no-smuggling` | `SecarchCanonicalization.canonicalization_no_smuggling` | `http-semantics` |
<!-- /gen:entries:secarch-canonicalization -->

前提账本 4 条：`A-MECH-canonicalization`（机制）、`A-CFG-canonicalization`（配置）、
`A-TM-canonicalization`（威胁模型）、`A-STD-http`（HTTP 规范原语假设）。
规范依据见 [open-source-version-matrix.md](open-source-version-matrix.md) §13.1，
部署检查清单见 §13.7。

### 4.2 `secarch-isolation`（5 条）

租户隔离不变量：跨租户读写、单步非干扰、共享面、资源上界。

<!-- gen:entries:secarch-isolation -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `isolation.no-cross-read` | `SecarchIsolation.no_cross_read` | `isolation` |
| `isolation.no-cross-write` | `SecarchIsolation.no_cross_write` | `isolation` |
| `isolation.noninterference-trace` | `SecarchIsolation.noninterference_trace` | `isolation` |
| `isolation.shared-surface-controlled` | `SecarchIsolation.shared_surface_controlled` | `isolation` |
| `isolation.resource-bounded` | `SecarchIsolation.resource_bounded` | `isolation` |
<!-- /gen:entries:secarch-isolation -->

对应「模型不覆盖读语义/错误码/时序侧信道」的边界见该包 `README.md` 与
[theorem-pack-correctness.md](theorem-pack-correctness.md) §8.1。

### 4.3 `secarch-mediation`（10 条）

PEP/PDP 的完全中介、默认拒绝、执行一致、不可绕过、撤销生效、TOCTOU 无关；
失败分支另含缺策略、PDP 错误、观察模式与仅开关触发的 fail-open。

<!-- gen:entries:secarch-mediation -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `mediation.complete-mediation` | `SecarchMediation.complete_mediation` | `policy-enforcement` |
| `mediation.default-deny` | `SecarchMediation.default_deny` | `policy-enforcement` |
| `mediation.pep-pdp-consistent` | `SecarchMediation.pep_pdp_consistent` | `policy-enforcement` |
| `mediation.no-bypass` | `SecarchMediation.no_bypass` | `policy-enforcement` |
| `mediation.revocation-effective` | `SecarchMediation.revocation_effective` | `policy-enforcement` |
| `mediation.toctou-free` | `SecarchMediation.toctou_free` | `policy-enforcement` |
| `mediation.fail-policy-missing-denies` | `SecarchMediation.fail_policy_missing_denies` | `policy-enforcement` |
| `mediation.fail-pdp-error-denies` | `SecarchMediation.fail_pdp_error_denies` | `policy-enforcement` |
| `mediation.fail-observe-mode-admits` | `SecarchMediation.fail_observe_mode_admits` | `policy-enforcement` |
| `mediation.fail-open-only-by-switch` | `SecarchMediation.fail_open_only_by_switch` | `policy-enforcement` |
<!-- /gen:entries:secarch-mediation -->

### 4.4 `secarch-capability`（4 条）

能力的显式授予、衰减派生与无环境权限。

<!-- gen:entries:secarch-capability -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `capability.access-subset-granted` | `SecarchCapability.access_subset_granted` | `access-control` |
| `capability.no-amplification` | `SecarchCapability.no_amplification` | `least-privilege` |
| `capability.unforgeable` | `SecarchCapability.unforgeable` | `access-control` |
| `capability.no-ambient-authority` | `SecarchCapability.no_ambient_authority` | `least-privilege` |
<!-- /gen:entries:secarch-capability -->

### 4.5 `secarch-trust-boundary`（4 条）

channel binding、token 上下文、重放、confused deputy。

<!-- gen:entries:secarch-trust-boundary -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `trust-boundary.auth-binding` | `SecarchTrustBoundary.auth_binding` | `identity-auth` |
| `trust-boundary.token-context-bound` | `SecarchTrustBoundary.token_context_bound` | `identity-auth` |
| `trust-boundary.replay-impossible` | `SecarchTrustBoundary.replay_impossible` | `identity-auth` |
| `trust-boundary.confused-deputy-impossible` | `SecarchTrustBoundary.confused_deputy_impossible` | `access-control` |
<!-- /gen:entries:secarch-trust-boundary -->

### 4.6 `secarch-hook`（4 条）

hook 机制的完备中介与效果面封闭。

<!-- gen:entries:secarch-hook -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `hook.hook-completeness` | `SecarchHook.hook_completeness` | `runtime-hooks` |
| `hook.no-unmediated-effect` | `SecarchHook.no_unmediated_effect` | `runtime-hooks` |
| `hook.escape-impossible` | `SecarchHook.escape_impossible` | `runtime-hooks` |
| `hook.effect-bounded` | `SecarchHook.effect_bounded` | `runtime-hooks` |
<!-- /gen:entries:secarch-hook -->

### 4.7 `secarch-identity-binding`（9 条，候选）

认证与授权之间的身份/意图缺口：静态因子、设备、attestation、意图/通道、连接级、
TTL 窗口重放与单调性、一次一密的重放与中继。layer `identity-binding`，
category `identity-auth`。条目是"gap 存在"型；伴随时证明加控制后 gap 关闭。

<!-- gen:entries:secarch-identity-binding -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `identity.static-factor-not-identity` | `SecarchIdentityBinding.static_admits_impostor` | `identity-auth` |
| `identity.device-not-identity` | `SecarchIdentityBinding.device_admits_impostor` | `identity-auth` |
| `identity.attestation-not-intent` | `SecarchIdentityBinding.attestation_admits_any_intent` | `identity-auth` |
| `identity.intent-channel-separates` | `SecarchIdentityBinding.intent_mismatch_rejected` | `identity-auth` |
| `identity.connection-level-not-per-request` | `SecarchIdentityBinding.connection_level_admits_distinct` | `identity-auth` |
| `identity.ttl-window-replay` | `SecarchIdentityBinding.ttl_window_replay` | `identity-auth` |
| `identity.ttl-monotone` | `SecarchIdentityBinding.ttl_shorter_admits_subset` | `identity-auth` |
| `identity.otp-single-use-rejects-replay` | `SecarchIdentityBinding.otp_replay_rejected` | `identity-auth` |
| `identity.otp-relay-open` | `SecarchIdentityBinding.otp_relay_admits` | `identity-auth` |
<!-- /gen:entries:secarch-identity-binding -->

### 4.8 `secarch-audit-integrity`（3 条，候选）

本地日志自洽、局部改写不可检出、外部锚定可检出改写。layer `audit-integrity`，
category `monitoring-audit`。碰撞抗性作为包外 TCB 假设，不在包内证明。

<!-- gen:entries:secarch-audit-integrity -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `audit.local-self-consistent` | `SecarchAuditIntegrity.local_self_consistent` | `monitoring-audit` |
| `audit.local-rewrite-undetected` | `SecarchAuditIntegrity.local_rewrite_undetected_wrong` | `monitoring-audit` |
| `audit.external-anchor-detects-rewrite` | `SecarchAuditIntegrity.external_anchor_detects_rewrite` | `monitoring-audit` |
<!-- /gen:entries:secarch-audit-integrity -->

### 4.9 `secarch-governance`（1 条，候选）

治理型损失有界与可撤销。layer `governance`（v1.3 新增机制线，不属于 P2 安全层），
category `resilience-recovery`。证明：机制正确 + 配置匹配 + 威胁模型覆盖 ⇒ 攻击闭包内
累计损失有界且可撤销回零；**不证明**「滥用不会发生」。组织治理、认证机制、计量与
追偿不在模型内（见包 README §4 排除项）。

<!-- gen:entries:secarch-governance -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `governance.bounded-reversible` | `SecarchGovernance.bounded_reversible` | `resilience-recovery` |
<!-- /gen:entries:secarch-governance -->

---

## 5 适配器包（6）

适配器包依赖 core + 理论包，交付机制实例、配置快照、`ConfigMatches` 实例、
前提账本与 `Compat.lean` 能力表；**不证实现漏洞与配置漂移**（见 correctness §8.1）。
适配器条目多为「实例化定理」：签名只收 `hMech` 与 `hCover`，`ConfigMatches` 由
`ConfigMatches.lean` 的具体证明在定理体内消去；`Entry.premises` 仍登记三条前提，
其中 config 前提的 `binder` 指向已证的配置匹配引理名。

### 5.1 `secarch-adapter-container`（8 条）

OCI / runc / Linux namespaces 的容器运行时机制实例。

<!-- gen:entries:secarch-adapter-container -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.container-config-matches` | `SecarchAdapterContainer.container_strict_config_matches` | `isolation` |
| `adapter.container-no-cross-read` | `SecarchAdapterContainer.container_no_cross_read_instantiated` | `isolation` |
| `adapter.container-no-cross-write` | `SecarchAdapterContainer.container_no_cross_write_instantiated` | `isolation` |
| `adapter.container-noninterference-trace` | `SecarchAdapterContainer.container_noninterference_trace_instantiated` | `isolation` |
| `adapter.container-shared-surface-controlled` | `SecarchAdapterContainer.container_shared_surface_controlled_instantiated` | `isolation` |
| `adapter.container-resource-bounded` | `SecarchAdapterContainer.container_resource_bounded_instantiated` | `isolation` |
| `adapter.container-access-subset-granted` | `SecarchAdapterContainer.container_access_subset_granted_instantiated` | `capability` |
| `adapter.container-no-ambient-authority` | `SecarchAdapterContainer.container_no_ambient_authority_instantiated` | `capability` |
<!-- /gen:entries:secarch-adapter-container -->

`Compat.lean` 能力 7 条：`linux.ebpf`、`linux.bpf-lsm`、`linux.seccomp-filter`、
`linux.seccomp-notify`、`linux.landlock`、`linux.userns`、`runtime.runc-rootless`。

### 5.2 `secarch-adapter-k8s`（7 条）

Kubernetes 隔离与准入中介的适配器实例化；基线为 PSA restricted + NetworkPolicy
default-deny + RBAC 最小权限 + admission 拒绝 privileged/hostPath/hostNetwork，
组件版本门槛 `v1.27`（PSA ≥1.25、`seccompDefault` ≥1.27、user namespaces 加固需 ≥1.36）。

<!-- gen:entries:secarch-adapter-k8s -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.config-matches` | `SecarchAdapterK8s.k8s_config_matches` | `isolation` |
| `adapter.no-cross-read` | `SecarchAdapterK8s.k8s_no_cross_read_instantiated` | `isolation` |
| `adapter.no-cross-write` | `SecarchAdapterK8s.k8s_no_cross_write_instantiated` | `isolation` |
| `adapter.shared-surface-controlled` | `SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated` | `isolation` |
| `adapter.complete-mediation` | `SecarchAdapterK8s.k8s_complete_mediation_instantiated` | `policy-enforcement` |
| `adapter.default-deny` | `SecarchAdapterK8s.k8s_default_deny_instantiated` | `policy-enforcement` |
| `adapter.no-bypass` | `SecarchAdapterK8s.k8s_no_bypass_instantiated` | `policy-enforcement` |
<!-- /gen:entries:secarch-adapter-k8s -->

`Compat.lean` 能力 8 条：`k8s.networkpolicy`、`k8s.rbac`、`k8s.audit`、`k8s.psa`、
`k8s.psp-removed`、`k8s.seccomp-default`、`k8s.userns`、`linux.seccomp-notify`。

### 5.3 `secarch-adapter-gateway`（9 条）

Envoy 类 API 网关（ext_authz / JWT filter）的实例化；双算法配置实例（RS256 / ES256）。

<!-- gen:entries:secarch-adapter-gateway -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.gateway-trust-config-rs256` | `SecarchAdapterGateway.strictBaseline_trust_matches` | `trust-boundary` |
| `adapter.gateway-trust-config-es256` | `SecarchAdapterGateway.agileEs256_trust_matches` | `cryptography` |
| `adapter.gateway-complete-mediation` | `SecarchAdapterGateway.gateway_complete_mediation_instantiated` | `policy-enforcement` |
| `adapter.gateway-default-deny` | `SecarchAdapterGateway.gateway_default_deny_instantiated` | `policy-enforcement` |
| `adapter.gateway-pep-pdp-consistent` | `SecarchAdapterGateway.gateway_pep_pdp_consistent_instantiated` | `policy-enforcement` |
| `adapter.gateway-no-bypass` | `SecarchAdapterGateway.gateway_no_bypass_instantiated` | `policy-enforcement` |
| `adapter.gateway-auth-binding` | `SecarchAdapterGateway.gateway_auth_binding_instantiated` | `trust-boundary` |
| `adapter.gateway-token-context-bound` | `SecarchAdapterGateway.gateway_token_context_bound_instantiated` | `trust-boundary` |
| `adapter.gateway-replay-impossible` | `SecarchAdapterGateway.gateway_replay_impossible_instantiated` | `trust-boundary` |
<!-- /gen:entries:secarch-adapter-gateway -->

`Compat.lean` 能力 7 条：`istio.version`、`envoy.ext-authz`、`envoy.jwt-authn`、
`envoy.ext-proc`、`envoy.mtls`、`tls13.rfc8446`、`tls13.aead`。

### 5.4 `secarch-adapter-identity`（8 条）

OIDC / JWT 身份适配器；双算法（RS256 / ES256）各两条配置匹配实例与实例化条目。

<!-- gen:entries:secarch-adapter-identity -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.identity-rs256-config-matches` | `SecarchAdapterIdentity.oidcRsaBaseline_configMatches` | `identity-auth` |
| `adapter.identity-es256-config-matches` | `SecarchAdapterIdentity.oidcEs256Baseline_configMatches` | `identity-auth` |
| `adapter.identity-auth-binding-rs256` | `SecarchAdapterIdentity.identity_auth_binding_instantiated_rs256` | `identity-auth` |
| `adapter.identity-token-context-rs256` | `SecarchAdapterIdentity.identity_token_context_bound_instantiated_rs256` | `identity-auth` |
| `adapter.identity-replay-impossible-rs256` | `SecarchAdapterIdentity.identity_replay_impossible_instantiated_rs256` | `identity-auth` |
| `adapter.identity-confused-deputy-rs256` | `SecarchAdapterIdentity.identity_confused_deputy_impossible_instantiated_rs256` | `identity-auth` |
| `adapter.identity-auth-binding-es256` | `SecarchAdapterIdentity.identity_auth_binding_instantiated_es256` | `identity-auth` |
| `adapter.identity-token-context-es256` | `SecarchAdapterIdentity.identity_token_context_bound_instantiated_es256` | `identity-auth` |
<!-- /gen:entries:secarch-adapter-identity -->

`Compat.lean` 能力 6 条：`oidc.discovery`、`jwt.rfc7519`、`oauth.pkce`、
`spiffe.standard`、`tls13.rfc8446`、`tls13.aead`。

### 5.5 `secarch-adapter-agentplugin`（7 条）

Agent 插件 / 工具运行时（hook 机制实例 + 能力声明）。

<!-- gen:entries:secarch-adapter-agentplugin -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.plugin-config-matches` | `SecarchAdapterAgentPlugin.hookConfigMatches` | `policy-enforcement` |
| `adapter.plugin-hook-completeness` | `SecarchAdapterAgentPlugin.plugin_hook_completeness_instantiated` | `runtime-hooks` |
| `adapter.plugin-no-unmediated-effect` | `SecarchAdapterAgentPlugin.plugin_no_unmediated_effect_instantiated` | `runtime-hooks` |
| `adapter.plugin-escape-impossible` | `SecarchAdapterAgentPlugin.plugin_escape_impossible_instantiated` | `runtime-hooks` |
| `adapter.plugin-effect-bounded` | `SecarchAdapterAgentPlugin.plugin_effect_bounded_instantiated` | `runtime-hooks` |
| `adapter.plugin-access-subset-granted` | `SecarchAdapterAgentPlugin.plugin_access_subset_granted_instantiated` | `access-control` |
| `adapter.plugin-no-ambient-authority` | `SecarchAdapterAgentPlugin.plugin_no_ambient_authority_instantiated` | `access-control` |
<!-- /gen:entries:secarch-adapter-agentplugin -->

`Compat.lean` 能力 5 条：`linux.ebpf`、`linux.seccomp-notify`、`wasm.wasi`、
`mcp.tools-list`、`agent.plugin-allowlist`。

### 5.6 `secarch-adapter-httpproxy`（9 条，已落盘）

HTTP 反向代理（nginx）+ Java / Python / Go 后端的解析差异适配器，消费
`secarch-canonicalization` 与 `secarch-mediation`。2026-12-04 补齐 `Pack.lean`、
`Companions.lean`、`Audit.lean` 与 `README.md` 并收口，
`check_packs.py --pack packs/adapters/secarch-adapter-httpproxy` 通过（9 条 / 108 定理），
状态为「已落盘」；评审卡（`reviews/`）与 README 版本表仍属 §10 的发布收尾项，
包尚无独立发布 tag（见 §0.2）。

<!-- gen:entries:secarch-adapter-httpproxy -->
| 条目 id | 定理名 | 类别 |
|---|---|---|
| `adapter.httpproxy-strict-java-config-matches` | `SecarchAdapterHttpProxy.strictJavaConfigMatches` | `request-routing` |
| `adapter.httpproxy-strict-python-config-matches` | `SecarchAdapterHttpProxy.strictPythonConfigMatches` | `request-routing` |
| `adapter.httpproxy-strict-go-config-matches` | `SecarchAdapterHttpProxy.strictGoConfigMatches` | `request-routing` |
| `adapter.httpproxy-idempotent` | `SecarchAdapterHttpProxy.canonicalization_idempotent_instantiated` | `canonicalization` |
| `adapter.httpproxy-canonical-agreement` | `SecarchAdapterHttpProxy.canonicalization_canonical_agreement_instantiated` | `request-routing` |
| `adapter.httpproxy-no-differential-bypass` | `SecarchAdapterHttpProxy.canonicalization_no_differential_bypass_instantiated` | `request-routing` |
| `adapter.httpproxy-no-route-confusion` | `SecarchAdapterHttpProxy.canonicalization_no_route_confusion_instantiated` | `request-routing` |
| `adapter.httpproxy-no-cache-confusion` | `SecarchAdapterHttpProxy.canonicalization_no_cache_confusion_instantiated` | `cache` |
| `adapter.httpproxy-no-smuggling` | `SecarchAdapterHttpProxy.canonicalization_no_smuggling_instantiated` | `http-semantics` |
<!-- /gen:entries:secarch-adapter-httpproxy -->

`Compat.lean` 已登记 15 条能力（规范基线、nginx、Servlet/Tomcat/Spring、PEP 3333、
Werkzeug、Go），门槛来源见 [open-source-version-matrix.md](open-source-version-matrix.md) §13；
其中规范基线与全部已核实行为门槛应为 `verified` 行，草案行不得进入 `Compat` 引用链。

---

## 6 场景包（4）

场景包是**发布与引用单元**：具体威胁向量 + 逐条 `Captured` + 端到端结论 +
版本适用性。场景只组合适配器实例化定理与理论覆盖定理，不发明不受理论包约束的不变量。

### 6.1 `secarch-scenario-multitenant-agent`（18 条）

多租户 Agent 平台（Kubernetes + 容器隔离），消费 k8s 与 container 两个适配器。

| 分组 | 条目 id |
|---|---|
| K8s 侧性质 | `scenario.multitenant-k8s-cross-tenant-read`、`scenario.multitenant-k8s-cross-tenant-write`、`scenario.multitenant-k8s-shared-surface-controlled`、`scenario.multitenant-k8s-admission-default-deny`、`scenario.multitenant-k8s-no-admission-bypass`、`scenario.multitenant-k8s-complete-mediation` |
| 容器侧性质 | `scenario.multitenant-container-cross-tenant-read`、`scenario.multitenant-container-cross-tenant-write`、`scenario.multitenant-container-shared-surface-controlled` |
| 能力性质 | `scenario.multitenant-access-subset-granted`、`scenario.multitenant-no-ambient-authority` |
| 实例化 | `scenario.multitenant-k8s-no-cross-read-instantiated`、`scenario.multitenant-k8s-no-cross-write-instantiated`、`scenario.multitenant-k8s-shared-surface-instantiated`、`scenario.multitenant-k8s-complete-mediation-instantiated`、`scenario.multitenant-k8s-default-deny-instantiated`、`scenario.multitenant-k8s-no-bypass-instantiated` |
| 汇总 | `scenario.multitenant-all-properties` |

### 6.2 `secarch-scenario-gateway-authn`（18 条）

API 网关 + 统一身份认证场景，消费 gateway 与 identity 两个适配器；含 RS256/ES256
双算法实例与算法敏捷性结论。

| 分组 | 条目 id |
|---|---|
| 中介性质 | `scenario.gateway-authn-complete-mediation`、`scenario.gateway-authn-default-deny`、`scenario.gateway-authn-pep-pdp-consistent`、`scenario.gateway-authn-no-bypass` |
| 信任边界（RS256 基线） | `scenario.gateway-authn-auth-binding`、`scenario.gateway-authn-token-context-bound`、`scenario.gateway-authn-replay-impossible`、`scenario.gateway-authn-confused-deputy-impossible` |
| RS256 显式变体 | `scenario.gateway-authn-auth-binding-rs256`、`scenario.gateway-authn-token-context-bound-rs256`、`scenario.gateway-authn-replay-impossible-rs256`、`scenario.gateway-authn-confused-deputy-impossible-rs256` |
| ES256 显式变体 | `scenario.gateway-authn-auth-binding-es256`、`scenario.gateway-authn-token-context-bound-es256` |
| 汇总与前提 | `scenario.gateway-authn-all-properties`、`scenario.gateway-authn-gateway-algorithm-agility`、`scenario.gateway-authn-idp-algorithm-agility`、`scenario.gateway-authn-mechanism-premises-satisfiable` |

### 6.3 `secarch-scenario-agent-plugin`（6 条）

Agent 插件运行时 / 工具执行面场景，消费 agentplugin 适配器。

`scenario.agent-plugin-hook-completeness`、`scenario.agent-plugin-no-unmediated-effect`、
`scenario.agent-plugin-escape-impossible`、`scenario.agent-plugin-effect-bounded`、
`scenario.agent-plugin-access-subset-granted`、`scenario.agent-plugin-no-ambient-authority`。

### 6.4 `secarch-scenario-parser-differential`（25 条，已落盘）

nginx 反向代理 + Java / Python / Go 三类后端的解析差异端到端场景，Lake 依赖
`SecarchCore`、`SecarchCanonicalization`、`SecarchMediation`、`SecarchAdapterHttpProxy`。
组合三槽位 `DeploymentTriple{java, python, go}`（strictJava / strictPython / strictGo
三份严格配置），把 7 条威胁向量逐条 `Captured`，再给出规范化性质、三后端实例化、
聚合结论与见证/反例。

| 分组 | 条目 id（前缀 `scenario.parser-differential-`） |
|---|---|
| 覆盖性 | `coverage` |
| 威胁向量捕获（7） | `captured-authz-bypass`、`captured-double-decode`、`captured-route-confusion`、`captured-cache-poison`、`captured-smuggling`、`captured-case-fold`、`captured-merged-slash` |
| 规范化性质（6） | `no-differential-bypass`、`no-route-confusion`、`no-cache-confusion`、`no-smuggling`、`normalize-idempotent`、`canonical-agreement` |
| 后端严格实例（3） | `strict-java`、`strict-python`、`strict-go` |
| 聚合结论 | `all-properties` |
| 见证、反例与前提（7） | `lax-bypass-witness`、`strict-bypass-unreachable`、`strict-smuggling-blocked`、`mechanism-necessity`、`config-discriminator`、`premises-satisfiable`、`backends-satisfiable` |

7 条威胁向量：`TM-PD-AUTHZ-BYPASS`、`TM-PD-DOUBLE-DECODE`、`TM-PD-ROUTE-CONFUSION`、
`TM-PD-CACHE-POISON`、`TM-PD-SMUGGLING`、`TM-PD-CASE-FOLD`、`TM-PD-MERGED-SLASH`。
10 条前提账本：威胁模型完备性阈值（`A-THRESHOLD`）、部署形态
（`A-DEPLOY-parser-differential`）、机制迁移与 canonicalization 继承
（`A-MECH-http-proxy`、`A-MECH-canonicalization`）、配置匹配（`A-CFG-http-proxy`）、
nginx / Tomcat / CPython / Go 版本门槛（`A-VER-*`）与 TCB（`A-TCB-http-proxy`）。
`requires` 只用矩阵 §13 `verified` 行（`uri.rfc3986`、`http.rfc9110`、`http.rfc9112`、
`nginx.*`、`servlet.path-processing`、`tomcat.encoded-solidus`、`pep3333.path-info`、
`werkzeug.merge-slashes`、`go.servemux-1.22`、`go.url-path`、`go.path-clean`），
draft 行不进入引用链。`check_packs.py --pack` 通过（25 条 / 105 定理，Audit 覆盖 142 条声明）。

---

## 7 引用串示例

格式 `<pack-id>@<pack-version>#<entry-id>`；当前包版本统一 `0.1.0`：

```text
secarch-core@0.1.0#core.invariant-rule
secarch-isolation@0.1.0#isolation.no-cross-read
secarch-mediation@0.1.0#mediation.complete-mediation
secarch-capability@0.1.0#capability.no-amplification
secarch-trust-boundary@0.1.0#trust-boundary.auth-binding
secarch-hook@0.1.0#hook.hook-completeness
secarch-canonicalization@0.1.0#canonicalization.canonical-agreement
secarch-identity-binding@0.1.0#identity.ttl-window-replay
secarch-audit-integrity@0.1.0#audit.external-anchor-detects-rewrite
secarch-governance@0.1.0#governance.bounded-reversible
secarch-adapter-container@0.1.0#adapter.container-no-cross-read
secarch-adapter-k8s@0.1.0#adapter.complete-mediation
secarch-adapter-gateway@0.1.0#adapter.gateway-trust-config-es256
secarch-adapter-identity@0.1.0#adapter.identity-auth-binding-es256
secarch-adapter-agentplugin@0.1.0#adapter.plugin-hook-completeness
secarch-adapter-httpproxy@0.1.0#adapter.httpproxy-no-differential-bypass
secarch-scenario-multitenant-agent@0.1.0#scenario.multitenant-all-properties
secarch-scenario-gateway-authn@0.1.0#scenario.gateway-authn-all-properties
secarch-scenario-agent-plugin@0.1.0#scenario.agent-plugin-no-unmediated-effect
secarch-scenario-parser-differential@0.1.0#scenario.parser-differential-no-differential-bypass
```

引用时必须同时记录：`components`/`versions`/`configs` 核对结果、`status` +
`evidenceSubject` 映射的证据等级、`reviewedAt` 时效、以及
[theorem-pack-guide.md](theorem-pack-guide.md) §6.2 的七核对结论。
20 个包均可按上述格式引用；各包尚无独立发布 tag，对外证明书须等包 tag 后
再落引用记录（见 §0.2）。

### 7.1 版本门槛核对顺序

1. 从条目 `requires` 取能力 id（适配器与解析差异场景条目）；多数包条目 `requires` 留空，
   `secarch-adapter-httpproxy` 与 `secarch-scenario-parser-differential` 已为部分条目填
   `uri.*`/`nginx.*`/`servlet.*`/`go.*` id。能力门槛以适配器 `Compat.lean`/README
   与矩阵行为准，`requires` 留空不代表无门槛。
2. 到 [open-source-version-matrix.md](open-source-version-matrix.md) 找到行，确认 `status = verified`。
3. 按矩阵 §4.2 流程做 `check` 探测与三态裁决（`applicable`/`degraded`/`noGo`）。
4. `degraded` 查适配器 README 的降级路径；`noGo` 不引用。
5. 记录到 `citations.lock.json` 与证明书证据表。

---

## 8 与其它文档的关系

| 文档 | 用途 |
|------|------|
| [theorem-pack-format.md](theorem-pack-format.md) | 字段、布局、lock、引用串、检查器语义 |
| [theorem-pack-correctness.md](theorem-pack-correctness.md) | 正确性语义、三前提、P0–P4、建模红线 |
| [theorem-pack-guide.md](theorem-pack-guide.md) | S0–S9、双轨规则、适配器选型、最小引用集 |
| [theorem-taxonomy.md](theorem-taxonomy.md) | category / layer 登记与已有包索引 |
| [open-source-version-matrix.md](open-source-version-matrix.md) | 能力门槛与选型证据（含 §13 解析器线） |
| [../packs/SPEC.md](../packs/SPEC.md) | 工程结构、Interface 固定符号、写入边界 |
| 各包 `README.md` | 包内覆盖范围、排除项、选型判断表、版本适用性 |

---

## 9 维护规则

1. **计数以代码为准**：新增/删除条目后，重新统计 `Pack.lean` 的 `entries` 与源文件定理数，更新 §1 与对应小节；不得沿用旧数字。
2. **条目表不手写**：core、理论包与适配器包的条目表由
   `python3 scripts/gen_pack_catalog.py --write` 从 `pack-meta.lock.json` 生成；
   场景包的人工分组表由同一脚本校验 id 与条数。`./scripts/check.sh` 发现不一致即失败。
3. **新包登记**：落盘并通过 P1/P2 与包级审计后，再在本目录 §1 与对应层小节登记
   计数与入口条目；同时在 [theorem-taxonomy.md](theorem-taxonomy.md) §6 追加一行、
   在 `CHANGELOG.md` 记变更。评审卡、README 版本表、lock 与包 tag 等发布项在 §10 跟踪。
4. **依赖变化**：适配器/场景新增 Lake 依赖时，同步 §2 图与 §2.1 消费关系表；理论包被新适配器消费时更新消费关系。
5. **发布 tag**：包打 tag 后，引用串才可写入对外证明书；本目录需同步登记 tag 与发布日期。
6. **失效处理**：条目过期或上游不兼容变更时，标「已过期，勿引用」并保留历史（不删除条目 id）。

---

## 10 收尾与发布项

20 个包的条目与计数以 `check_packs.py --all --skip-build` 输出为准；下表为
**不阻塞文档引用、但阻塞对外发布**的收尾项。

| 范围 | 收尾项 | 完成标准 | 本目录需要同步的字段 |
|---|---|---|---|
| `secarch-adapter-httpproxy`、`secarch-scenario-parser-differential` | 评审卡（`reviews/`，每 modelChecked 条目一份）；README 版本表与选型判断表复核 | `check_packs.py --pack <dir>` 保持退出码 0，评审签署齐备 | 状态已为「已落盘」；计数变化时更新 §1 / §5.6 / §6.4 |
| 全部 20 包 | `pack-meta.lock.json` 已全部落盘（2026-12-06 用 `gen_pack_lock.py` 生成并通过 `--check`）；`reviews/` 目录尚未建立；包尚无独立发布 tag | 评审签署；发布前为每包打独立 tag 且与 lock 中 `pack.version` 一致；`reviews/` 补齐（P3） | §7 引用串对外可用；§0.2 的 tag 条件解除 |

> 20 包全部落盘后层计数为 core 1 / theory 9 / adapters 6 / scenarios 4
> （169 条条目 / 1070 条定理），依赖方向未破坏 guide §2.2 的双轨规则；
> `secarch-identity-binding`、`secarch-audit-integrity` 与 `secarch-governance` 为候选包，发布评审记录须
> 写明未达 ≥2 适配器消费门槛的处置（补消费者或维持候选）。
> `secarch-canonicalization` 现由适配器 `httpproxy` 与场景
> `parser-differential` 两个消费者覆盖，发布评审需记录场景作为第二消费者的替代理由。
