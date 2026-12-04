# secarch-adapter-agentplugin — Agent 插件 / 工具运行时适配器

本包把 [secarch-hook](../../theory/secarch-hook/)（运行时 hook 中介理论）与
[secarch-capability](../../theory/secarch-capability/)（能力授权理论）实例化到一个
具体的「LLM agent 插件 / 工具运行时」模型上。定位：agent 循环通过插件/工具调用
访问文件系统、启动工具子进程、回传工具消息；本适配器不引入网络，也不涉及密码学。

- 包 id：`secarch-adapter-agentplugin`，版本 `0.1.0`，许可证 MIT，`reviewedAt = 2026-12-04`。
- Lean：`leanprover/lean4:v4.36.0`，无 Mathlib；依赖 `SecarchCore`、`SecarchHook`、
  `SecarchCapability`（相对路径依赖，铁律：不修改 core/theory）。
- 已验证：`lake build` 0 error；`lake env lean Audit.lean` 只出现白名单公理；
  `python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-agentplugin` PASS。

## 目录结构

```text
packs/adapters/secarch-adapter-agentplugin/
├── lakefile.toml                 # name SecarchAdapterAgentPlugin；require core/hook/capability
├── lean-toolchain                # leanprover/lean4:v4.36.0
├── SecarchAdapterAgentPlugin.lean# 入口：import 包内全部模块（Audit 除外）
├── Audit.lean                    # 全部定理 #print axioms
└── SecarchAdapterAgentPlugin/
    ├── Standard.lean             # 复用 SecarchCore 数据结构别名（不重复定义）
    ├── Snapshot.lean             # 2 份 hook 配置 + 2 份 capability 配置快照
    ├── Model.lean                # 具体 State/Event；同一 State 上构造两条 Mechanism
    ├── ConfigMatches.lean        # hookConfigMatches / capabilityConfigMatches
    ├── Assumptions.lean          # 6 条前提（premises : List Premise）
    ├── Compat.lean               # 5 条外部能力门槛 + 三态裁决示例
    ├── Theorems.lean             # 6 条理论定理实例化 + 2 条派生快照版本
    ├── Companions.lean           # P2 伴生：可满足性 / 配置必要性 / 行为见证
    └── Pack.lean                 # PackMeta + 7 条 Entry
```

## 模型概览

同一 `State` 上同时构造 `SecarchHook.Mechanism` 与 `SecarchCapability.Mechanism`，
共享 `State` / `Event`：

```lean
structure State where
  registry   : List HookPoint            -- 已注册钩子点
  journal    : List ToolOp               -- 已发生的工具调用（审计轨迹）
  held       : Principal → List Capability -- 主体显式持有的能力
  derivedLog : List (Capability × Capability) -- 派生记录（衰减见证）

inductive Event
  | toolCall (caller : Principal) (op : ToolOp)  -- 插件工具调用
  | attach   (p : HookPoint)                      -- 挂载钩子点（无效果事件）
```

`ToolOp` 共 4 种：`readWorkspace` / `writeWorkspace` / `spawnTool` /
`sendAgentMessage`，分别映射到 hook 理论的 `Effect.readFile` / `writeFile` /
`spawnProc` / `sendIpc`，所需能力为 `.read 0` / `.write 0` / `.write 1` / `.write 2`。
资源编号：`0` = 插件工作区（fs），`1` = 工具子进程（proc），`2` = 工具消息通道（ipc）。

- hook 侧：`hookMechanism`（`hooked := decide (toolHookPoint op ∈ registry)`，
  `hookDecision := if 已注册 then .allow else hookConfig.defaultAction`）；
- capability 侧：`capMechanism`（`actor := caller`，`usedCaps := [requiredCap op]`，
  `kind := .use`，`derivation := SecarchCapability.NoStronger`）。

模型内自证：`hookMechanismCorrect : SecarchHook.MechanismCorrect hookMechanism strictHookConfig`、
`capMechanismCorrect : SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig`。

## 配置快照清单

四份快照都在 `Snapshot.lean`，字段注释对应真实配置键（`hook.*` / `plugin.*` /
`capability.*`）。键名是本适配器的规范化视图，不是某个上游产品的逐字配置；只覆盖
模型需要的字段（日志、超时、重试、模型参数等不建模）。

### Hook 侧

| 快照 | 配置键 → 字段 | 取值 | 用途 |
| --- | --- | --- | --- |
| `strictHookConfig`（严格基线） | `hook.surfaces` → `hookedSurfaces` | `[fs, proc, ipc]` | 被全部 hook 条目引用 |
| | `plugin.allowlist` → `allowedSurfaces` | `[fs, proc, ipc]` | |
| | `hook.unknown_decision` → `defaultAction` | `deny` | |
| | `plugin.fail_closed` → `escapePolicy` | `true`（`.failClosed`） | |
| `optionalWideHookConfig`（宽松但可选） | `hook.surfaces` → `hookedSurfaces` | `[fs]`（proc/ipc 漏挂） | **不**被任何条目引用；反例见 `Companions.lean` |
| | `plugin.allowlist` → `allowedSurfaces` | `[fs, proc, ipc]` | |
| | `hook.unknown_decision` → `defaultAction` | `allow` | |
| | `plugin.fail_closed` → `escapePolicy` | `false`（`.failOpen`） | |

`strictHookConfig` 满足 `SecarchHook.ConfigMatches`（`hookConfigMatches`）；
`optionalWideHookConfig` 不满足（`plugin_optionalWideHookConfig_not_matches`），
因此不能承载实例化定理——宽松是可选部署，但不是「可被包引用」的配置。

### Capability 侧

| 快照 | 配置键 → 字段 | 取值 | 用途 |
| --- | --- | --- | --- |
| `minimalCapabilityConfig`（最小权限，基线） | `capability.initial_caps` → `initialCaps` | 每个主体 `[read 0, write 1]` | 被 capability 条目引用 |
| | `plugin.grant_universe` → `grantUniverse` | `[read 0, write 0, read 1, write 1]` | |
| | `capability.grant_policy` → `grantPolicy` | 显式：`c ∈ grantUniverse` | |
| | `capability.ambient_caps` → `ambientCaps` | `[]` | |
| | `capability.max_caps` → `maxCaps` | `4` | |
| `derivedReadOnlyConfig`（含派生只读，可选） | `capability.initial_caps` → `initialCaps` | 每个主体 `[write 0, write 1]`，读权限由 `NoStronger` 派生 | 派生快照，同样满足 `ConfigMatches`（`derivedReadOnlyConfigMatches`） |
| | `plugin.grant_universe` → `grantUniverse` | 资源 0/1/2 的 read/write | |
| | `capability.grant_policy` → `grantPolicy` | 显式：`c ∈ grantUniverse` | |
| | `capability.ambient_caps` → `ambientCaps` | `[]` | |
| | `capability.max_caps` → `maxCaps` | `4` | |

## 条目 → 定理对照

`Pack.lean` 共 7 条 `Entry`，全部 `status = .modelChecked`、
`confidence = .verified`、`evidenceSubject = some .model`、`layer = "adapter"`。
完整审计清单见 `Audit.lean`（31 个声明 `#print axioms`）。

| 条目 id | theoremName（真实 `#check` 名） | category | 前提绑定 |
| --- | --- | --- | --- |
| `adapter.plugin-config-matches` | `hookConfigMatches` | policy-enforcement | `A-CFG-agentplugin` → `hookConfigMatches` |
| `adapter.plugin-hook-completeness` | `plugin_hook_completeness_instantiated` | runtime-hooks | `hMech`→`A-MECH-hook`，`hCfg`→`A-CFG-agentplugin`，`hCover`→`A-TM-agentplugin` |
| `adapter.plugin-no-unmediated-effect` | `plugin_no_unmediated_effect_instantiated` | runtime-hooks | 同上 |
| `adapter.plugin-escape-impossible` | `plugin_escape_impossible_instantiated` | runtime-hooks | 同上 |
| `adapter.plugin-effect-bounded` | `plugin_effect_bounded_instantiated` | runtime-hooks | 同上 |
| `adapter.plugin-access-subset-granted` | `plugin_access_subset_granted_instantiated` | access-control | `hMech`→`A-MECH-capability`，`hCfg`→`A-CFG-agentplugin`，`hCover`→`A-TM-agentplugin` |
| `adapter.plugin-no-ambient-authority` | `plugin_no_ambient_authority_instantiated` | access-control | 同上 |

（表内 theoremName 均在命名空间 `SecarchAdapterAgentPlugin` 下；`#check` 全名见 `Audit.lean`。）

6 条实例化定理的结论形状统一为 SPEC §5.2 要求的攻击闭包不变量：

```lean
SecarchCore.Invariant
  (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
  initialState
  (<理论不变量> hookMechanism strictHookConfig)   -- 或 capMechanism minimalCapabilityConfig
```

`hCfg` 分别用常量定理 `hookConfigMatches` / `capabilityConfigMatches` 消去，
`hMech` / `hCover` 作为参数保留（证明义务转移到运行时前提与威胁模型前提）。
`Theorems.lean` 另给出派生快照 `derivedReadOnlyConfig` 的 2 条实例化
（`plugin_access_subset_granted_derived_instantiated`、
`plugin_no_ambient_authority_derived_instantiated`），不占用 Pack 条目。

### 伴生定理（P2）

- 可满足性：`plugin_initialState_nonempty`（初始状态可达）、
  `plugin_hook_premises_satisfiable` / `plugin_capability_premises_satisfiable`
  （`∃ 前提组合, ThreatModelCovers Step []`）——说明条目不是空真；
- 配置必要性：`plugin_optionalWideHookConfig_not_matches`、
  `plugin_ambientCapabilityConfig_not_matches`——放松 `plugin.fail_closed`
  / `capability.ambient_caps` 后 `ConfigMatches` 失败，实例化前提不再成立；
- 行为见证：`plugin_ungranted_write_denied`（未授权写被拒）、
  `plugin_granted_read_allowed`（已授权读被允许）；
- 威胁模型空表覆盖：`plugin_emptyThreatModelCovers`。

## 选型判断表 / 版本适用性表（Compat.lean）

`Compat.lean` 用 `SecarchCore.Capability` 登记 5 条外部能力，全部为 **draft**
（最低版本按公开上游文档整理，未在本环境联网逐条核实；`check` 命令均可在目标机直接执行）。
三态裁决示例：`baselineVerdict`（全通过 ⇒ `applicable`，`rfl`）、
`degradedVerdict`（eBPF 探测失败、可降级 ⇒ `degraded`）、
`blockedVerdict`（wasm 失败且 blocked ⇒ `noGo`）、`plugin_noGo_of_blocked`
（任一 blocked 能力失败即整体 `noGo`）。

| 能力 id | 组件 | 最低版本 | 检查命令（真实可执行） | fallback（放宽时） | blocked | 来源与核实状态 |
| --- | --- | --- | --- | --- | --- | --- |
| `linux.ebpf` | linux 内核 | 5.8 | `uname -r && bpftool feature probe kernel 2>/dev/null \| head -n 1` | degraded：退回用户态 seccomp 中介，hook 覆盖面收窄到 fs/proc | 否 | <https://docs.kernel.org/bpf/>（draft，未联网核实） |
| `linux.seccomp-notify` | linux 内核 | 5.0 | `uname -r && grep -E '^CONFIG_SECCOMP' /boot/config-$(uname -r)` | degraded：退回 ptrace 监督，性能与覆盖下降 | 否 | <https://docs.kernel.org/userspace-api/seccomp_filter.html>（draft） |
| `wasm.wasi` | wasmtime | 20.0.0 | `wasmtime --version` | no-go：禁用 wasm 插件（无等价降级） | **是** | <https://github.com/bytecodealliance/wasmtime/releases>（draft） |
| `mcp.tools-list` | mcp-host | 2024-11-05 | `grep -R '"tools/list"' "$MCP_HOST_HOME"/protocol/*.json` | degraded：仅允许内置工具，外部工具不枚举 | 否 | <https://modelcontextprotocol.io/specification/2024-11-05/>（draft） |
| `agent.plugin-allowlist` | agentplugin-runtime | 0.1.0 | `agentplugin --version` | no-go：无 allowlist 能力的运行时不得装载第三方插件 | **是** | 本包 `Compat.lean`（无公开版本矩阵，draft） |

门槛值说明：eBPF 自 Linux 3.18、seccomp user notification 自 5.0、CO-RE/libbpf
稳定需 5.4+，取 5.8 为保守门槛；WASI Preview 1 以 wasmtime 20+ 为稳定基线；
MCP 工具列表语义取 2024-11-05 规范修订。**draft 能力行不被任何 `modelChecked`
条目引用**（SPEC §8），版本前提只存在于假设账本 `A-VER-linux-ebpf`（同样标 draft）。

## 前提账本摘要

`Assumptions.lean` 的 `premises : List Premise`，6 条。核对清单见
`Assumptions.lean` 文件头（配置审查 + 单元测试 + 运行时观测记录）。

| id | kind | owner | 证据（等级） | 有效期 | 失效后果（ifFalse 摘要） |
| --- | --- | --- | --- | --- | --- |
| `A-MECH-hook` | mechanism | platform-security | E2 工程证据：插件运行时在 hook 点执行策略；见 README 核对清单 | 2027-12-04 | 4 条 hook 条目失效 |
| `A-MECH-capability` | mechanism | platform-security | E2 工程证据：插件运行时在授权点执行能力检查 | 2027-12-04 | 2 条 capability 条目失效 |
| `A-CFG-agentplugin` | config | platform-security | E2：生产配置导出脚本与 `Snapshot.lean` 基线逐字段比对 | 2027-12-04 | 全部 7 条条目失效 |
| `A-VER-linux-ebpf` | version | platform-security | E2 **draft**：按公开内核文档版本记录整理，未在目标机核实 | 2027-06-04 | 4 条 hook 条目失效；component linux ≥ 5.8 |
| `A-TCB-runtime` | tcb | lean-core | E3 工具链证据：Lean 4.36.0 内核为小可信基；build/Audit 日志 | 2027-12-04 | 全部条目失效 |
| `A-TM-agentplugin` | hypothesis | threat-model-review | E2：威胁建模评审记录（STRIDE + 攻击树） | 2027-06-04 | 6 条实例化条目失效 |

`MechanismCorrect` / `ConfigMatches` 是**模型断言**：Lean 内已在模型上证明
（`hookMechanismCorrect` / `capMechanismCorrect` / 两份 `ConfigMatches`），
但「运行时代码与模型一致」仍属 `A-MECH-*` 前提，不在证明范围内。

## 威胁模型覆盖

威胁模型由调用方以
`tm : List (SecarchCore.ThreatVector State Event)` 传入；本包证明「威胁模型中的
攻击向量都被 `Step` 捕获」时，不变量在 `Step` 攻击闭包上保持。模型内可表达的
攻击向量：越权工具调用（无能力却调用）、未中介效果（工具调用绕过 hook）、
逃逸（效果面未被配置覆盖）、权限放大（派生强于父权限 / 环境权限）。
条目通过 `hCover` 前提把具体威胁清单留给调用方，`Companions.lean` 用空表与
见证证明该形状非空真。

## 模型外内容

- 实现层漏洞：参数注入、路径穿越、解析器 / 序列化漏洞、插件供应链投毒、
  并发竞态 / TOCTOU；
- 宿主内核、运行时、WASM/MCP 宿主的实现漏洞；
- 密码学原语与密钥管理（本适配器不碰密码学，无 `A-CRYPTO-primitives` 前提）；
- 配置之外的运维事实（部署、权限收敛、日志留存、网络策略等）；
- 模型-实现的等价性证明（见 `A-MECH-*`、`A-TCB-runtime`）。

## 引用示例

```text
secarch-adapter-agentplugin@0.1.0#adapter.plugin-hook-completeness
```

由 `Pack.lean` 的 `PackMeta.cite` 生成（`<pack>@<version>#<entry>`），并有
`example` 项在构建时检查格式。条目清单：`entries` / `entriesIn "adapter"` /
`categoryIndex`。

## 已知限制

1. **不建模网络**：`mediatedSurfaces` / `mediatedHookPoints` 刻意不含 `.net`；
   网络工具视为不受支持（需求变化时须先扩展模型再引用定理）。
2. **配置键是规范化视图**：`hook.surfaces`、`plugin.allowlist`、
   `capability.grant_policy` 等是模型字段的对外命名，不是某个上游产品的逐字配置；
   与真实部署的映射由 `A-CFG-agentplugin` 的比对脚本保证。
3. **只实例化 6 条核心定理**：capability 理论的 `no_amplification` /
   `unforgeable` 未在 Pack 条目中实例化（模型内派生关系为 `NoStronger`，
   放大不可能；仍可在 `Theorems.lean` 按需扩展）。
4. **Companions 为局部反例**：`optionalWideHookConfig` / `ambientCapabilityConfig`
   的不匹配反例是配置层面的，不构成对理论包定理的反例。
5. **来源均为 draft**：版本门槛未联网核实，发布前须按 README 核对清单逐条核实并
   升级为 verified（SPEC §8）。
6. **结论等级**：`modelChecked` 只保证「模型内定理成立」，不等于「实现已证明安全」；
   结论上限为理论最高档 A 级（S 级须实现级验证）；对外结论须结合前提账本、
   威胁模型证据与独立评审（S 级还要求非作者评审 I≥I2）。

## 与理论包签名的对照（无偏差）

本包严格按 `packs/theory/secarch-hook/` 与 `packs/theory/secarch-capability/`
源码的真实签名实例化，未修改理论包。要点：

- hook 四定理签名：`hook_completeness` / `no_unmediated_effect` /
  `escape_impossible` / `effect_bounded`，参数为
  `(M) (cfg) (tm) (hMech) (hCfg) (hCover)`（`no_unmediated_effect` 的 `hCfg`
  在理论包中未使用，实例化时仍按位置传入并由常量定理消去）；
- capability 两定理：`access_subset_granted` / `no_ambient_authority`，参数同上；
- `SecarchHook.MechanismCorrect.step_mediated` 的实际 binder 顺序为
  `∀ s e s' eff, step → effect = some eff → ...`（早期任务描述里的 5-binder
  版本与源码不符，已按源码实现）；
- 结论中的攻击闭包形状与 SPEC §5.2 一致：
  `(fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')`。

## 复现与验收

```bash
cd packs/adapters/secarch-adapter-agentplugin
export PATH="$HOME/.elan/bin:$PATH"
lake build                      # 0 error
lake env lean Audit.lean        # 只允许 propext / Classical.choice / Quot.sound 或不依赖公理

cd ../../..
python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-agentplugin
# [PASS] ... entries=7 theorems=31 checked=31
```

`Audit.lean` 覆盖：Pack 的 7 个 `theoremName`、Snapshot/Model/ConfigMatches 的
模型自证定理、Compat 的 4 条裁决定理、Theorems 的 8 条实例化、Companions 的 8 条
伴生定理，共 31 个声明。
