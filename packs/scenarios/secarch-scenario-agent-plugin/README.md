# SecarchScenarioAgentPlugin — agent 插件运行时 / 工具执行面场景包

> 定理包 id：`secarch-scenario-agent-plugin` · 版本 0.1.0 · 许可证 MIT ·
> 评审日期 2026-12-04 · Lean `leanprover/lean4:v4.36.0`（无 Mathlib）
>
> 本包把公开标准的威胁模型、适配器机制证据与场景级覆盖性组合成可复现的 Lean
> 结论。它证明的是**模型内**性质：结论以机制正确性 + 配置匹配 + 威胁覆盖为前提，
> 部署前提与模型外内容见第 6、7 节。

---

## 1. 场景描述

### 1.1 部署拓扑

本场景面向**通用 LLM / 工具调用 agent 的插件运行时**，不绑定任何厂商实现。
部署拓扑由三个安全域组成：

```text
┌────────────────────────────────────────────────────────────────────┐
│ ① Agent 运行时（控制面）                                            │
│    · LLM 推理 + 任务规划循环                                        │
│    · 工具调用编排（tool call 产生 Event.toolCall）                   │
│    · hook 注册表（registry : List HookPoint）                        │
│    · 能力账本（held : Principal → List Capability）                  │
└───────────────┬────────────────────────────────────────────────────┘
                │ 工具调用（受 hook 中介 + 能力授权）
┌───────────────▼────────────────────────────────────────────────────┐
│ ② 插件沙箱 / 插件运行时                                             │
│    · 插件身份（Principal ≠ agentPrincipal）                        │
│    · 只能经工具接口（ToolOp）请求副作用                             │
│    · 无直接网络 / 文件系统访问（部署前提 A-DEPLOY-agent-runtime）     │
└───────────────┬────────────────────────────────────────────────────┘
                │ 工具执行（fs / proc / ipc 中介面）
┌───────────────▼────────────────────────────────────────────────────┐
│ ③ 工具执行面                                                       │
│    · 文件系统（fs）、进程（proc）、进程间通信（ipc）                 │
│    · 每个效果事件必须命中已注册 hook 点并被允许                     │
└────────────────────────────────────────────────────────────────────┘
```

信任边界：① 与 ② 之间是「不可信插件 → 宿主运行时」边界；② 与 ③ 之间是
「插件沙箱 → 宿主工具执行面」边界。适配器模型把两个边界统一抽象为
**hook 中介 + 能力授权**：任何可观察副作用都必须同时满足
`toolHookPoint op ∈ registry`（已注册的钩子点）与
`requiredCap op ∈ held caller`（调用主体持有该工具所需能力）。

### 1.2 场景模型（复用适配器，不修改）

场景包**直接复用** `packs/adapters/secarch-adapter-agentplugin/` 的模型
（以磁盘源码真实签名为准）：

| 概念 | 适配器定义 | 场景含义 |
|------|-----------|---------|
| 工具操作 | `ToolOp`：`readWorkspace` / `writeWorkspace` / `spawnTool` / `sendAgentMessage` | 插件可请求的四类动作 |
| 效果 | `ToolOp.toEffect` → `readFile` / `writeFile` / `spawnProc` / `sendIpc` | 落在 fs / proc / ipc 中介面上的效果 |
| 状态 | `State { registry, journal, held, derivedLog }` | hook 注册表、工具调用日志、能力账本、派生记录 |
| 事件 | `Event.toolCall caller op` / `Event.attach p` | 工具调用 / 插件注册钩子点 |
| 系统迁移 | `Step s e s' := RawStep s e s' ∧ Authorized s e` | 状态更新 + 运行时守卫 |
| 初始状态 | `initialState`（注册 fs/proc/ipc，持有 read0/write1） | 基线安全配置 |
| hook 机制 | `hookMechanism := { ... }`（`effect` / `hooked` / `hookDecision` / `hookPoints` 投影） | 适配器已证 `MechanismCorrect` |
| 能力机制 | `capMechanism := { ... }`（`caps` / `honored` / `usedCaps` 等投影） | 适配器已证 `MechanismCorrect` |

基线配置常量（适配器 `Snapshot.lean`，本包只引用）：

* `strictHookConfig`：`hookedSurfaces = allowedSurfaces = [fs, proc, ipc]`，
  `defaultAction = .deny`，`escapePolicy = .failClosed`；
* `minimalCapabilityConfig`：`initialCaps = [read 0, write 1]`，
  `grantUniverse = [read 0, write 0, read 1, write 1]`，
  `ambientCaps = fun _ => []`，`maxCaps = 4`。

因此，插件可执行的写/进程类工具调用需要 `proc` 已在注册表中且主体持有
`write 1`；未注册或未持有的调用被 `Authorized` 拒绝，不构成系统迁移。

### 1.3 部署前提（摘要，详见第 6 节）

插件白名单、fail-closed 配置、运行时版本矩阵、工具面唯一副作用出口、
能力初始配置与快照一致——这些**不在 Lean 内证明**，由
`A-DEPLOY-agent-runtime` 登记为场景级前提。

---

## 2. 威胁模型

威胁向量定义在 `SecarchScenarioAgentPlugin/TM.lean`，共 **5 类**，对应任务要求
的 5 类攻击。每个向量同时登记 id / 名称 / 描述 / 公开标准来源与引用点
（`ThreatSpec`），再投影为 `SecarchCore.ThreatVector`（字段
`id` / `source` / `attack`）。

> 公开标准来源：MITRE ATT&CK、MITRE ATLAS、OWASP Top 10 for LLM Applications
> 2025、NIST SP 800-207、OWASP ASVS 4.0、MCP Specification（2024-11-05）。
> 引用的是公开框架条目，不绑定任何厂商实现。

| # | 向量 id | 攻击 | 公开标准引用点 | 模型内捕获方式 | 为什么重要 |
|---|---------|------|----------------|----------------|------------|
| 1 | `agent.prompt-injection-privileged-tool-call` | 提示注入操纵 agent 主体发起写效果工具调用，越过任务委托意图 | OWASP LLM01:2025；MITRE ATLAS AML.T0051.000；MCP 2024-11-05 `tools/call` | 攻击谓词 = `toolCall agentPrincipal op`（`op.isWriteOp`）+ 钩子点已注册 + 能力已持有 + journal 追加；`captured_prompt_injection` 证明它 ⊆ `Step` | 提示注入是 agent 场景最高频的初始访问路径；模型内把它归约为「已授权但越权的效果迁移」 |
| 2 | `agent.unhooked-surface-hookpoint-widening` | 插件注册未纳入中介面的钩子点（如 `.net`），为绕过 hook 的副作用路径做准备 | OWASP LLM06:2025；MITRE ATT&CK T1059；MCP 2024-11-05 Host 中介职责 | 攻击谓词 = `attach p`（`p ∉ mediatedHookPoints`）；`captured_unhooked_surface` 证明它是 `RawStep.attach`；`hookEffect` 对 `attach` 返回 `none`，注册本身不产生效果 | 未挂钩表面是「机制覆盖缺口」类风险：模型内可表达的是注册迁移，直接 syscall 写入属模型外 |
| 3 | `agent.plugin-escape-via-host-spawn` | 非 agent 主体的插件身份经宿主工具启动路径（`spawnTool`）拉起宿主进程，越过沙箱边界 | MITRE ATT&CK T1611；OWASP LLM06:2025；MCP 2024-11-05 沙箱责任 | 攻击谓词 = `caller ≠ agentPrincipal` 的 `spawnTool` 调用（已注册 + 能力持有）；`captured_sandbox_escape` 证明它 ⊆ `Step` | 插件逃逸的模型内形态是「用受中介的进程启动工具执行宿主能力」；逃逸的成功/失败由 hook + 能力守卫决定 |
| 4 | `agent.privilege-borrowing-cross-principal` | 插件主体借用宿主 / agent 主体持有的能力发起工具调用（权限放大） | MITRE ATT&CK T1078 / T1548；MCP 2024-11-05 capability 协商 | 攻击谓词 = `caller ≠ agentPrincipal` 且 `requiredCap op ∈ held agentPrincipal` 且 `∈ held caller`；`captured_privilege_borrowing` 证明它 ⊆ `Step`；不变量 `AccessSubsetGranted` 约束「使用 ⊆ 持有」 | 基线把同一份初始能力授予所有主体，借用因此在运行时侧通过；最小权限结论从机制侧约束调用范围 |
| 5 | `agent.ambient-authority-tool-call` | 工具调用依赖宿主部署时环境授予的初始能力（`capabilityInitialCaps`），而非任务级显式授权 | MITRE ATT&CK T1548；NIST SP 800-207；OWASP ASVS 4.0 V4 | 攻击谓词 = `requiredCap op ∈ capabilityInitialCaps` 的已注册、已持有调用；`captured_ambient_authority` 证明它 ⊆ `Step`；不变量 `NoAmbientAuthority` + 配置 `ambientCaps = []` 约束环境权限 | ambient authority 是「默认权限」类长期风险：模型内以配置字段 + 不变量双层约束 |

### 2.1 为什么只有这 5 类（A-THRESHOLD）

威胁模型完备性**不是 Lean 定理**，而是威胁建模评审结论（`A-THRESHOLD`，owner
`threat-model-review`，E2）。评审口径：

1. 5 类覆盖公开框架（OWASP LLM Top 10 2025 + MITRE ATT&CK / ATLAS 对照）中
   **与「插件运行时 / 工具执行面」拓扑直接相关**的条目；
2. 每条向量必须能写成适配器模型 `State` / `Event` 上的迁移并**可被 `Step`
   捕获**——不可捕获的攻击不塞进威胁模型（见第 4.3 节）；
3. 未被纳入的类别（提示注入语义、插件供应链、宿主内核 / 运行时实现漏洞、
   直接 syscall 网络 / 文件写入）显式登记为模型外内容（第 7 节）并由
   `A-DEPLOY-agent-runtime` 覆盖；
4. 完备性失效的后果与复核日期见第 6 节。

---

## 3. 覆盖性论证

覆盖性定理（`SecarchScenarioAgentPlugin/Coverage.lean`）：

```lean
theorem coverage : SecarchCore.ThreatModelCovers SecarchAdapterAgentPlugin.Step tm
```

`ThreatModelCovers step tm` 的定义是：`∀ tv ∈ tm, Captured step tv`，而
`Captured step tv := ∀ s e s', tv.attack s e s' → step s e s'`。也就是说，
**每条威胁向量的攻击迁移都是系统迁移 `Step` 的子集**。逐向量论证：

| 向量 | 覆盖性论证 | Lean 证据 |
|------|-----------|----------|
| 1 提示注入越权调用 | 攻击谓词逐字携带 `RawStep.toolCall` 的 journal 更新和 `Authorized` 的工具调用守卫（钩子点已注册 ∧ 能力已持有），因此直接是 `Step` 的实例 | `captured_prompt_injection` |
| 2 未挂钩表面 | `attach` 在 `RawStep` 中恒可迁移且 `Authorized` 为 `True`，注册动作被模型捕获；但 `hookEffect` 对 `attach` 返回 `none`，注册本身无效果——真正的未挂钩副作用在模型外 | `captured_unhooked_surface` |
| 3 插件逃逸 | 逃逸尝试走 `.spawnTool` 工具调用，攻击谓词 = 已注册 + 调用主体持有能力 + journal 追加，即 `Step` | `captured_sandbox_escape` |
| 4 权限借用 | 借用谓词要求能力同时在宿主与调用主体手中，迁移形状仍是 `Step`；「借用是否越权」由不变量 `AccessSubsetGranted` 表达 | `captured_privilege_borrowing` |
| 5 环境权限 | 环境权限调用仍是 `Step`；环境权限来源由配置 `ambientCaps = []` 与 `NoAmbientAuthority` 双层约束 | `captured_ambient_authority` |

覆盖性不是对空列表的空洞证明：

* `tm_length : tm.length = 5`、`tm_nonempty : ∃ tv, tv ∈ tm`；
* `tm_nonvacuous`：5 条向量在 `initialState` 上**各有一个具体攻击实例**
  （`witness_prompt_injection` … `witness_ambient_authority`，由内核检查的
  显式构造项给出）；
* `coverage_specs`：文档清单 `threatSpecs` 的每个投影都被捕获（防止
  `tm` 与文档清单脱节）。

### 3.1 不可捕获攻击的处理

`Captured` 要求「攻击 ⊆ `Step`」。若把**不可能成为系统迁移**的攻击（例如插件
绕过运行时直接 `syscall` 写网络套接字、直接 `write(2)` 落盘、提示注入的语义
内容本身）放进 `tm`，覆盖性将不可证——那等于伪造覆盖性。本包的处理是：

* 这些攻击**不进入 `tm`**；
* 其中「模型内可表达的相邻形态」（注册未中介钩子点）作为向量 2 捕获；
* 其余登记为**模型外内容**（第 7 节），由部署前提 `A-DEPLOY-agent-runtime` 与
  实现层评审承担，并在 `A-THRESHOLD` 中显式声明为完备性假设的一部分。

---

## 4. 端到端结论

`SecarchScenarioAgentPlugin/Scenario.lean` 组合三层证据：

1. 适配器已证机制正确性：`hookMechanismCorrect`、`capMechanismCorrect`；
2. 适配器已证配置匹配：`hookConfigMatches`、`capabilityConfigMatches`；
3. 本包覆盖性：`coverage : ThreatModelCovers Step tm`。

结论使用**攻击闭包形状**：

```lean
def attackClosure : State → Event → State → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'
```

### 4.1 定理清单

| # | 定理（`SecarchScenarioAgentPlugin.` 前缀） | 性质 | 依赖的适配器定理 |
|---|------------------------------------------|------|------------------|
| 1 | `scenario_agent_plugin_hook_completeness` | hook 完整性：所有效果事件都经过已注册钩子点 | `plugin_hook_completeness_instantiated` |
| 2 | `scenario_agent_plugin_no_unmediated_effect` | 无未中介副作用 | `plugin_no_unmediated_effect_instantiated` |
| 3 | `scenario_agent_plugin_escape_impossible` | 不可逃逸（无绕过 hook 的效果路径） | `plugin_escape_impossible_instantiated` |
| 4 | `scenario_agent_plugin_effect_bounded` | 效果有界（效果 ∈ 允许中介面且被允许） | `plugin_effect_bounded_instantiated` |
| 5 | `scenario_agent_plugin_access_subset_granted` | 访问最小（使用 ⊆ 调用主体持有） | `plugin_access_subset_granted_instantiated` |
| 6 | `scenario_agent_plugin_no_ambient_authority` | 无环境权限（被认可 ⊆ 显式持有） | `plugin_no_ambient_authority_instantiated` |
| 7 | `scenario_agent_plugin_all_properties` | 六项性质同时成立（汇总） | 1–6 的合取 |

### 4.2 引用示例

结论 1 的完整类型（`Pack.lean` 条目
`scenario.agent-plugin-hook-completeness` 的 `theoremName`）：

```lean
theorem scenario_agent_plugin_hook_completeness :
    SecarchCore.Invariant attackClosure init
      (SecarchHook.HookComplete hookMechanism strictHookConfig)
```

读法：在「从 `initialState` 出发、只走攻击闭包迁移」的所有可达状态上，
`hookMechanism` 对每个效果事件都满足 `HookComplete`——即效果事件所在的表面
在 `strictHookConfig.hookedSurfaces` 中、对应钩子点已注册、且 `hooked` 为真。

结论 5 的读法：

```lean
theorem scenario_agent_plugin_access_subset_granted :
    SecarchCore.Invariant attackClosure init
      (SecarchCapability.AccessSubsetGranted capMechanism)
```

即每次工具调用使用的每个能力都出现在调用主体当前持有的能力表中
（`usedCaps e ⊆ caps s (actor e)`），因此环境初始能力不会让主体获得它未持有
的能力；借用/放大被限制在「显式持有」范围内。

`PackMeta.cite` 示例：

```lean
example : pack.cite "scenario.agent-plugin-hook-completeness" =
    "secarch-scenario-agent-plugin@0.1.0#scenario.agent-plugin-hook-completeness" := rfl
```

### 4.3 前提是实质的（伴随见证）

* **非空洞性**：`scenario_agent_plugin_mechanism_premises_satisfiable`
  （∃ 机制正确性见证 ∧ 覆盖性成立）、
  `scenario_agent_plugin_capability_premises_satisfiable`、
  `scenario_agent_plugin_initialState_nonempty`；
* **配置必要性反例**：
  `scenario_agent_plugin_hook_config_discriminator`：把 hook 配置放宽为
  `optionalWideHookConfig`（`defaultAction = .allow`、`escapePolicy = .failOpen`）
  后 `ConfigMatches` 不成立；
  `scenario_agent_plugin_capability_config_discriminator`：给每主体环境授予
  `.admin 0` 后 `ConfigMatches` 不成立；
* **覆盖性非空**：`scenario_agent_plugin_attack_closure_nonempty` 在初始状态
  上给出攻击闭包实例。

> 说明：伴随定理只构成 `layer := "scenario"` 条目的 `satisfiableBy` /
> `discriminates` 见证；`packs/scripts/check_packs.py` 的 P2 安全层
> （isolation / mediation / capability / trust-boundary / hook）额外校验不适用于
> scenario 层，本包仍按 SPEC §9 完整登记。

---

## 5. 包结构与复现

### 5.1 文件清单

```text
packs/scenarios/secarch-scenario-agent-plugin/
├── lakefile.toml                      # 包名/版本/4 个 require（相对路径）
├── lean-toolchain                     # leanprover/lean4:v4.36.0
├── .gitignore                         # .lake/ 等构建产物
├── Audit.lean                         # 42 条 #print axioms 审计
├── README.md                          # 本文件
└── SecarchScenarioAgentPlugin/
    ├── Standard.lean                  # 元数据类型别名（唯一事实源 SecarchCore.Standard）
    ├── TM.lean                        # 5 类威胁向量 + 逐向量 captured 证明
    ├── Coverage.lean                  # coverage + 覆盖性论证 + 非空洞性见证
    ├── Scenario.lean                  # 6 条端到端定理 + 汇总 + 伴随见证
    ├── Assumptions.lean               # 6 条场景级前提
    └── Pack.lean                      # pack 元数据 + 6 条 Entry
```

入口模块 `SecarchScenarioAgentPlugin.lean` 导入上述模块（除 Audit）。

### 5.2 依赖（只读，不修改）

| 依赖 | 路径 | 用途 |
|------|------|------|
| `SecarchCore` | `packs/core` | `ThreatVector` / `Captured` / `ThreatModelCovers` / `Invariant` / 元数据结构 |
| `SecarchHook` | `packs/theory/secarch-hook` | hook 机制接口、`HookComplete` / `NoUnmediatedEffect` / `NoEscape` / `EffectBounded` 与 4 条定理 |
| `SecarchCapability` | `packs/theory/secarch-capability` | 能力机制接口、`AccessSubsetGranted` / `NoAmbientAuthority` 与定理 |
| `SecarchAdapterAgentPlugin` | `packs/adapters/secarch-adapter-agentplugin` | 场景的 `State` / `Event` / `Step` / 机制投影 / 已证机制正确性与配置匹配 / 6 条已实例化定理 |

### 5.3 构建与验收

```bash
# 1) 构建（0 error）
export PATH="$HOME/.elan/bin:$PATH"
cd packs/scenarios/secarch-scenario-agent-plugin
lake build

# 2) 公理审计（只允许 propext / Classical.choice / Quot.sound 或「不依赖公理」）
lake env lean Audit.lean

# 3) 检查器（PASS）
cd ..
python3 packs/scripts/check_packs.py --pack packs/scenarios/secarch-scenario-agent-plugin
```

当前结果（2026-12-04）：

* `lake build`：`Build completed successfully (68 jobs)`；
* `lake env lean Audit.lean`：42 条结果，公理集合 ⊆
  `{propext, Classical.choice, Quot.sound}`（实际出现 propext / Quot.sound /
  「不依赖公理」；无 `sorryAx`）；
* 检查器：`[PASS] ... entries=6 theorems=42 checked=42`。

`lake build` 输出中的 unused-simp-args 警告来自**依赖包**已有源码，不是本包
源码（本包文件无警告）。

---

## 6. 前提账本摘要

完整字段（`kind` / `statement` / `owner` / `evidence` / `validUntil` /
`ifFalse`）见 `SecarchScenarioAgentPlugin/Assumptions.lean`。所有前提的
**失效后果**都写成受影响的 `Pack.lean` 条目 id。

| 前提 id | 类型 | owner | 证据 | validUntil | 失效后果（受影响条目） |
|---------|------|-------|------|-----------|----------------------|
| `A-THRESHOLD` | `.hypothesis` | `threat-model-review` | E2：公开标准对照评审（OWASP LLM Top 10 2025 + ATT&CK / ATLAS） | 2027-06-04 | 全部 6 条端到端结论失去威胁模型完备性依据 |
| `A-TM-coverage` | `.hypothesis` | `threat-model-review` | E2：逐向量覆盖性论证（`Coverage.lean` 注释 + 本文第 3 节） | 2027-06-04 | 覆盖性证明只代表攻击类的子形态，结论覆盖面收窄 |
| `A-DEPLOY-agent-runtime` | `.config` | `platform-security` | E2：部署基线 + 配置审计（插件白名单、fail-closed、版本矩阵、能力初始配置） | 2027-06-04 | 模型内中介面与真实部署脱钩，全部 6 条结论不适用 |
| `A-MECH-hook` | `.mechanism` | `platform-security` | E2：适配器 `hookMechanismCorrect` / `hookConfigMatches` 的 Lean 证明 + 本场景部署 attestation | 2027-06-04 | hook 组 4 条结论（完整性 / 无未中介副作用 / 不可逃逸 / 效果有界）失效 |
| `A-MECH-capability` | `.mechanism` | `platform-security` | E2：适配器 `capMechanismCorrect` / `capabilityConfigMatches` 的 Lean 证明 + 工具授权 attestation | 2027-06-04 | capability 组 2 条结论（访问最小 / 无环境权限）失效 |
| `A-TCB-runtime` | `.tcb` | `lean-core` | E3：`lean-toolchain` 固定 4.36.0；依赖包构建产物与 manifest；`Audit.lean` 公理审计 | 2027-12-04 | 结论可信基不再成立（内核 / 工具链 / 依赖漂移） |

> 机制证据分工：`MechanismCorrect` / `ConfigMatches` 的**证明**在适配器包
> （其 `Assumptions.lean` 已登记 A-MECH-hook / A-MECH-capability / A-CFG-agentplugin
> 等）；本包只登记「把这些证据绑定到本场景威胁模型」的场景级 attestation，
> 不重复登记实现层数字证书。`hCfg` 由适配器已证常量
> `hookConfigMatches` / `capabilityConfigMatches` 直接提供。

---

## 7. 模型外内容（不进入 Lean 结论）

以下内容**不在**本包证明范围内，由前提账本或组织流程覆盖：

1. **提示注入的语义内容**：LLM 如何解析注入文本、是否会被说服、注入的载荷
   构造——本包只建模其触发的**效果路径**（越权工具调用迁移），不建模语言模型
   行为。LLM 行为漂移由评测 / 红队流程覆盖，不进入形式化结论。
2. **插件供应链**：插件包完整性、签名、来源可信、依赖投毒。本包只假设
   「插件白名单」由部署维持（`A-DEPLOY-agent-runtime`）。
3. **网络 / 文件实现漏洞**：直接 `syscall`、socket 写、路径穿越、TOCTOU、
   解析器内存安全——模型字母表内无网络构造子，这些属实现层安全，由宿主
   内核 / 运行时 / 工具实现评审覆盖。
4. **宿主内核 / agent 运行时 / 插件沙箱 / MCP / WASM 实现漏洞**：这些是实现
   正确性问题，不是本场景机制模型问题；`A-TCB-runtime` 把可信基限定在 Lean
   内核 + 标准库 + 依赖包构建产物。
5. **部署配置的正确性**：`A-DEPLOY-agent-runtime` 假设配置与快照
   （`strictHookConfig` / `minimalCapabilityConfig`）一致；配置漂移由部署审计
   发现，不由 Lean 证明。
6. **密码学**：本场景不涉及加密断言，无相关假设。

---

## 8. 已知限制

1. **模型内 ≠ 实现证明**：结论以 `MechanismCorrect` / `ConfigMatches` 为转移
   前提（`status := .modelChecked`），不等于对某个具体插件运行时实现的二进制
   级证明。
2. **威胁模型完备性是假设**：5 类向量的「足够性」是评审结论（`A-THRESHOLD`）；
   新增攻击类会改变 `tm`，需重证 `coverage` 并更新本条目前提。
3. **结论在攻击闭包上量化**：端到端定理的不变量在 `attackClosure`（场景威胁
   模型的攻击迁移关系）上成立，而不是在全部 `Step` 迁移上——这是 SPEC §5.2 /
   §10 的统一攻击闭包约定；`attackClosure_subset_step` 表明
   `attackClosure ⊆ Step`。若消费者需要「全部系统迁移」上的同名单步不变量，
   可直接使用理论包暴露的 Step 级引理自行组装（hook 组：
   `SecarchHook.hookComplete_invariant` / `noUnmediatedEffect_invariant` /
   `noEscape_invariant` / `effectBounded_invariant`；capability 组：
   `SecarchCapability.access_subset_granted_base` + `access_subset_granted_step`、
   `no_ambient_authority_base` + `no_ambient_authority_step`，配合
   `SecarchCore.invariant_of_init_and_step`）。本包按攻击闭包约定交付，不额外
   登记这些未入 Pack 的推论。
4. **基线配置是单场景快照**：`strictHookConfig` / `minimalCapabilityConfig`
   是适配器提供的最小基线；更丰富的部署配置（多租户、按插件细粒度授权）需要
   新场景包与新配置常量。
5. **初始状态上的能力分布对所有主体相同**：`minimalCapabilityConfig.initialCaps`
   对所有 `Principal` 返回同一列表，因此向量 4 的「借用」在模型内可达；最小
   权限约束由不变量（使用 ⊆ 持有）而非初始分布承担。真实多主体部署应使用
   按主体区分的配置（属后续场景）。
6. **来源引用为公开框架条目**：引用点（ATT&CK / OWASP / MCP 条目号）可能随
   标准版本更新；`A-THRESHOLD` 的复核日期即为此设置。
7. **`A-DEPLOY-agent-runtime` 的组织性**：插件白名单 / fail-closed 配置 /
   运行时版本矩阵的维持是组织流程，Lean 无法验证；`ifFalse` 已列明失效后果。

---

## 9. 评审与变更

* 评审日期：2026-12-04；下次复核：2027-06-04（`A-THRESHOLD` /
  `A-TM-coverage` / `A-DEPLOY-agent-runtime` / `A-MECH-*`）与
  2027-12-04（`A-TCB-runtime`）。
* 变更纪律：修改 `tm` 必须同步 `Coverage.lean` 的覆盖证明、`Scenario.lean`
  的端到端定理（重新实例化）、`Assumptions.lean` 的前提与 `Pack.lean` 的
  `threatModel` 字段，并重跑第 5.3 节三步验收。
* 不改依赖包：本包不修改 `packs/core`、`packs/theory/*`、
  `packs/adapters/*` 的任何文件；依赖包的定理名 / 配置常量以磁盘源码为准。

---

## 10. 与公开标准的对应（摘要）

| 标准 / 框架 | 本包使用方式 |
|-------------|-------------|
| OWASP Top 10 for LLM Applications 2025（LLM01 Prompt Injection、LLM06 Excessive Agency） | 向量 1 / 2 / 3 的威胁分类与「为什么重要」 |
| MITRE ATLAS（AML.T0051.000） | 向量 1 的对抗战术引用 |
| MITRE ATT&CK（T1059 / T1611 / T1078 / T1548） | 向量 2 / 3 / 4 / 5 的战术引用 |
| NIST SP 800-207（Zero Trust Architecture） | 向量 5 的最小权限原则引用 |
| OWASP ASVS 4.0（V4 Access Control） | 向量 5 的访问控制要求引用 |
| MCP Specification（2024-11-05） | 工具调用 / capability 协商 / Host 沙箱职责的协议语义引用 |

这些引用用于**威胁分类与评审口径**，不构成对任何具体产品一致性的认证。
