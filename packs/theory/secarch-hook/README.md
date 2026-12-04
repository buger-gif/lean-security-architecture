# secarch-hook —— hook 机制的完备中介与效果面封闭理论包（v1.3）

本包把"运行时 hook 机制是否真的中介了所有带效果的事件"抽象成一张小迁移系统，
并在 Lean 4 中证明四条安全性质：**hook 完备性**、**无未中介效果**、
**逃逸不可能**、**效果面有界**。适用于 OCI 运行时 hook、Envoy filter chain、
seccomp 沙箱、MCP 工具调用钩子等"执行点 + 决策点"结构的安全架构评审。

- 理论层：`hook`（SPEC §9 条目层枚举）
- 条目分类：`runtime-hooks`（v1.3 扩展分类，理由见下文「分类说明」）
- 包分类：`["runtime-hooks", "policy-enforcement"]`
- 版本：`0.1.0`；评审日期：`2026-12-04`；许可：MIT
- 目标 toolchain：`leanprover/lean4:v4.36.0`；**不依赖 Mathlib**

---

## 包结构

```text
lakefile.toml                 # lake 构建：依赖 ../../core（SecarchCore v1.3）
lean-toolchain                # leanprover/lean4:v4.36.0
SecarchHook.lean              # 库入口（import 全部模块）
SecarchHook/
  Standard.lean               # 别名层：复用 SecarchCore 的条目/前提元数据类型
  Interface.lean              # 接口层：Mechanism / Config / MechanismCorrect / ConfigMatches
  Model.lean                  # 参考迁移系统 + 四条不变量定义与引理
  Threats.lean                # 抽象威胁向量与威胁模型覆盖
  Theorems/Hook.lean          # 条目层：四条安全性质定理
  Companions.lean             # 伴随定理：可满足性 / 判别力 / 必要性 / 非空虚
  Pack.lean                   # 包清单、前提账本、条目索引
Audit.lean                    # 公理审计（#print axioms 全覆盖）
README.md
```

## 快速验证

```bash
cd packs/theory/secarch-hook
export PATH="$HOME/.elan/bin:$PATH"
lake build                     # 期望 0 error、0 warning
lake env lean Audit.lean       # 期望每条定理只依赖 propext / Classical.choice / Quot.sound
```

发布门禁（SPEC §11）：`Audit.lean` 必须覆盖 `Pack.entries` 的全部 `theoremName`
与全部伴随定理；出现 `sorryAx` 即证明未闭合。

## 建模

**机制（`Interface.Mechanism`）**：状态 `State`、事件 `Event`、`init`、`step`，
以及四个投影：

- `effect : Event → Option Effect`：事件携带的效果（`none` 表示纯内部事件）；
- `hooked : State → Event → Bool`：该事件在当前状态下是否由 hook 中介；
- `hookDecision : State → Event → Decision`：hook 的决策（`allow` / `deny` / `audit`）；
- `hookPoints : State → List HookPoint`：当前已注册的 hook 点。

**效果面（`Effect` / `Surface` / `HookPoint`）**：`Effect` 为 `readFile`、`writeFile`、
`connect`、`spawnProc`、`sendIpc`；`effectSurface` 把每个效果映射到效果面
（`fs` / `net` / `proc` / `ipc`）；`HookPoint.ofSurface` 把效果面映射到 hook 点。

**配置（`Interface.Config`）**：`hookedSurfaces`（受 hook 面）、`allowedSurfaces`
（允许的效果面）、`defaultAction`（默认动作）、`escapePolicy`（`failClosed` / `failOpen`）。

**机制正确性（`MechanismCorrect M cfg`）**：

1. `registry_mono`：迁移不删除已注册的 hook 点；
2. `init_registers`：初始状态注册了所有受 hook 面；
3. `step_mediated`：任何带效果的状态迁移都满足 `hooked = true` 且决策为 `allow`；
4. `hook_reflects_registry`：`hooked` 与 hook 点注册表一致；
5. `default_applies`：未注册 hook 点的事件按 `cfg.defaultAction` 决策。

**配置匹配（`ConfigMatches M cfg`）**：

1. `surfaces_covered`：所有可携带效果的效果面都属于 `cfg.hookedSurfaces`；
2. `hooked_within_allowed`：受 hook 面包含于允许面集合；
3. `default_deny`：`defaultAction = .deny`；
4. `fail_closed`：`escapePolicy = .failClosed`。

**四条不变量（`Model.lean`）**：

| 不变量 | 含义 |
| --- | --- |
| `HookComplete M cfg s` | 每个带效果的事件：效果面 ∈ 受 hook 面 ∧ hook 点已注册 ∧ `hooked = true` |
| `NoUnmediatedEffect M cfg s` | 每次带效果的迁移都经过 hook 且决策为 `allow`（无未中介效果） |
| `NoEscape M cfg s` | 每次带效果的迁移，其效果面 ∈ 受 hook 面且 hook 点已注册（无逃逸） |
| `EffectBounded M cfg s` | 每次带效果的迁移，效果面 ∈ 允许面集合且决策为 `allow`（效果有界） |

四条定理都采用 SPEC §5.2 的三前提形状：`hMech : MechanismCorrect M cfg`、
`hCfg : ConfigMatches M cfg`、`hCover : SecarchCore.ThreatModelCovers M.step tm`；
结论为攻击闭包 `∃ tv, tv ∈ tm ∧ tv.attack s e s'` 下的不变式。证明复用
`SecarchCore.attacks_preserve_invariant`：不变量在 `M.step` 上保持，威胁模型的
`Captured` 保证攻击闭包不会超出 `M.step`，故在攻击闭包下仍保持。

## 条目表

| entry id | Lean 定理 | 结论（一句话） | 三前提 | 可满足性见证 | 判别力反例 |
| --- | --- | --- | --- | --- | --- |
| `hook.hook-completeness` | `SecarchHook.hook_completeness` | 所有带效果事件的 hook 点都存在且被调用 | `hMech` / `hCfg` / `hCover` | `hook_completeness_satisfiable` | `hook_completeness_discriminates` |
| `hook.no-unmediated-effect` | `SecarchHook.no_unmediated_effect` | 不存在不经 hook 的 effect | `hMech` / `hCfg` / `hCover` | `no_unmediated_effect_satisfiable` | `no_unmediated_effect_discriminates` |
| `hook.escape-impossible` | `SecarchHook.escape_impossible` | 沙箱/效果面逃逸不可能 | `hMech` / `hCfg` / `hCover` | `escape_impossible_satisfiable` | `escape_impossible_discriminates` |
| `hook.effect-bounded` | `SecarchHook.effect_bounded` | effect 限定在允许的效果面集合内 | `hMech` / `hCfg` / `hCover` | `effect_bounded_satisfiable` | `effect_bounded_discriminates` |

**前提映射**（`Pack.lean` 的 `premises` 字段）：

| premise id | 类型 | 对应 binder | 说明 |
| --- | --- | --- | --- |
| `A-MECH-hook` | `mechanism` | `hMech` | 具体机制满足 `MechanismCorrect`；参考机制见证 `refMechanismCorrect`；实现符合性为模型外 E2 证据 |
| `A-CFG-hook` | `config` | `hCfg` | 配置快照满足 `ConfigMatches`；参考配置见证 `refConfigMatches` |
| `A-TM-hook` | `hypothesis` | `hCover` | 威胁向量被抽象迁移关系捕获（`ThreatModelCovers`） |

## 伴随定理（`Companions.lean`）

每条 entry 都配了 SPEC §10 P2 的伴随定理，全部在 `Audit.lean` 中审计：

- **可满足性**（`*_satisfiable`）：`∃ M cfg tm, MechanismCorrect M cfg ∧ ConfigMatches M cfg ∧
  ThreatModelCovers M.step tm ∧ Invariant (攻击闭包) M.init (不变量)`——用参考机制
  `refMechanism` + 参考配置 `refConfig` + 威胁向量 `hookVectors` 构造。
- **判别力**（`*_discriminates`）：对每条 entry 给出"放宽一个 hook 点 / 允许未 hook 的
  effect"的反例机制，证明不变量破——即定理不是永真。四条反例分别用
  `incompleteMechanism`（hook 点缺失）、`bypassMechanism`（step 绕过 hook）、
  `missingHookedConfig`（效果面未登记受 hook）、`narrowConfig`（允许面过窄）。
- **机制必要性**：`mechanism_necessity`——`bypassMechanism` 违反 `MechanismCorrect`
  且不满足 `NoUnmediatedEffect`。
- **配置必要性**：`config_necessity`——`fullHookMechanism` + `narrowConfig` 满足
  `MechanismCorrect` 但违反 `ConfigMatches` 且不满足 `EffectBounded`。
- **非空虚性**：`ref_nonvacuous`（初始状态存在）、`ref_reachable_after_effect`
  （执行一次带效果的迁移后仍可达）。

## 假设与已知限制

1. **`MechanismCorrect` / `ConfigMatches` 未证**：它们是具体实现与配置快照要满足的
   契约，本包只证"若成立则四条安全性质成立"。实现层符合性由假设账本
   `A-MECH-hook` / `A-CFG-hook` 承担（E2 级工程证据），不在 Lean 内验证。
2. **效果枚举是抽象的五类**（`readFile` / `writeFile` / `connect` / `spawnProc` /
   `sendIpc`），每个效果对应唯一效果面与 hook 点；不建模效果参数、路径、目标地址。
3. **不建模并发与时序**：`step` 是原子迁移，无 TOCTOU、无决策缓存竞态、无
   hook 注册表热更新窗口。
4. **默认动作建模为单个 `Decision`**：`defaultAction = .deny` 是 `ConfigMatches`
   的字段等式要求，`failClosed` 同理；不建模 `audit` 作为放行例外。
5. **威胁向量是抽象形状**（`Threats.lean` 的三条参数化向量：未 hook 的效果、
   逃逸的效果面、未被允许的决策），场景包需要逐条登记 `Captured` 证明才能实例化。
6. **实现漏洞不在模型内**：hook 注册表实现缺陷、决策缓存竞态、TOCTOU、内核沙箱
   逃逸等实际漏洞不在本包覆盖范围（`Pack.excludes` 已声明）。
7. 参考实例 `refMechanism` 仅用于证明可满足性与判别力，**不是**任何生产实现的
   形式化规格。

## 非目标

- 不证明某个真实运行时（OCI runtime、Envoy、容器沙箱）的实现正确性；
- 不建模策略语言语义与策略引擎求值正确性（属 TCB）；
- 不覆盖权限模型、身份认证、数据加密等其它安全性质（见其它理论包）；
- 不做性能、可用性或 side-channel 分析。

## 分类说明（taxonomy 扩展）

本包使用 v1.3 扩展分类 `runtime-hooks`（运行时钩子与扩展点：钩子完备性、
无未中介副作用、逃逸不可能、钩子失败安全）。理由：四条性质刻画的是"hook 机制
是否把所有带效果的事件都纳入中介、失败时是否 fail-closed"，而不是隔离、能力
或策略语义本身，无法归入既有 `isolation` / `mediation` / `policy-enforcement`
中的单一分类。包同时保留 `policy-enforcement` 作为第二分类，便于按
PEP/PDP 一致性检索。相关场景包可直接引用 `hook.hook-completeness` 与
`hook.no-unmediated-effect` 作为"执行点完备"的前置结论。

## 引用方式

```lean
import SecarchHook
-- 或更窄：import SecarchHook.Theorems.Hook

-- 例：把本包的 hook 完备性套到具体机制 M 与配置 cfg 上
example {M : SecarchHook.Mechanism} {cfg : SecarchHook.Config}
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : SecarchHook.MechanismCorrect M cfg)
    (hCfg : SecarchHook.ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (SecarchHook.HookComplete M cfg) :=
  SecarchHook.hook_completeness M cfg tm hMech hCfg hCover
```

引用串格式：`secarch-hook@0.1.0#hook.hook-completeness`
（`Pack.lean` 中 `pack.cite` 示例已验证）。

## 不要做的事

- 不要删除或弱化 `hMech` / `hCfg` / `hCover` 前提来"简化"定理——那会改变定理
  语义并可能使判别力反例失效；
- 不要用 `sorry` / `admit` 修补证明；`Audit.lean` 会以 `sorryAx` 暴露；
- 不要在 `Standard.lean` 里重新定义元数据类型，别名层必须指向 `SecarchCore`；
- 不要把 `refMechanism` / `refConfig` 当作生产实现规格引用。
