import SecarchCore.Standard

/-!
# SecarchHook.Interface —— hook 机制的抽象接口

本文件用 Lean 定义「hook 机制」的抽象模型，不绑定任何具体实现。

## 抽象层次

* `Surface`：**效果面**（文件系统 / 网络 / 进程 / IPC）。效果只能落在效果面上。
* `Effect`：具体效果，`effectSurface` 给出它所属的效果面。
* `HookPoint`：**hook 点**。每个效果面在抽象上对应一个 hook 点，`HookPoint.ofSurface`
  给出这种对应关系（本包取恒等映射）。
* `Decision`：hook 决策（放行 / 拒绝 / 审计放行）。
* `Mechanism`：机制抽象，暴露状态、事件、初始状态、迁移关系以及投影
  `effect`（事件是否携带效果）、`hooked`（事件是否被 hook 覆盖）、
  `hookDecision`（当前状态对该事件的决策）、`hookPoints`（当前注册的 hook 点集合）。
* `Config`：配置抽象（被 hook 的效果面集合、允许的效果面集合、无 hook 点时的默认动作、
  逃逸策略）。
* `MechanismCorrect`：机制正确性前提（SPEC §5.2 的 `hMech`）。
* `ConfigMatches`：配置匹配前提（SPEC §5.2 的 `hCfg`）。

## 设计选择

1. **效果面与 hook 点分离**：效果面是策略维度，hook 点是机制维度。`Config` 只声明
   「哪些效果面应当被 hook」，`Mechanism` 声明「哪些 hook 点已注册」；二者通过
   `MechanismCorrect` / `ConfigMatches` 连接。
2. **决策与 hook 分离**：`hooked` 表示事件已被 hook 覆盖，`hookDecision` 表示覆盖后的
   决策；只有二者同时满足（被覆盖且决策为 `allow`）才允许效果发生。
3. **逃逸策略**：`EscapePolicy` 区分 fail-closed 与 fail-open；配置正确的系统要求
   fail-closed（无法中介时拒绝效果），这是 `escape_impossible` 的配置前提的一部分。
4. **`MechanismCorrect` 不内建覆盖性**：效果面覆盖由 `hCfg`（`ConfigMatches`）给出，
   机制只负责「已注册的 hook 点单调增长」「初始化注册所有应 hook 点」「带效果的事件
   在被 hook 且决策为 allow 时才改变状态」等机制层事实。
5. 模型刻意保持小规模（效果面与效果均为有限 `inductive`），以换取可证伪性：
   `Companions.lean` 为每条定理给出可满足实例与反例判别定理。

## 前提映射

| 前提 | 类型 | 含义 |
|------|------|------|
| `hMech` | `MechanismCorrect M cfg` | 机制实现了「先 hook 后放行」的完整中介 |
| `hCfg` | `ConfigMatches M cfg` | 配置声明的效果面完整、合法且 fail-closed |
| `hCover` | `ThreatModelCovers M.step tm` | 威胁模型中的攻击都被迁移关系捕获 |
-/

namespace SecarchHook

/-! ## 效果面与效果 -/

/-- 效果面：架构上需要被中介的抽象资源面。 -/
inductive Surface where
  | fs
  | net
  | proc
  | ipc

deriving Repr, DecidableEq

/-- 具体效果：事件可能携带的效果。 -/
inductive Effect where
  | readFile
  | writeFile
  | connect
  | spawnProc
  | sendIpc

deriving Repr, DecidableEq

/-- 效果所属的效果面。 -/
def effectSurface : Effect → Surface
  | .readFile => .fs
  | .writeFile => .fs
  | .connect => .net
  | .spawnProc => .proc
  | .sendIpc => .ipc

/-! ## hook 点与决策 -/

/-- hook 点：机制中实际注册的中介点。 -/
inductive HookPoint where
  | fs
  | net
  | proc
  | ipc

deriving Repr, DecidableEq

/-- 效果面对应的 hook 点（本包取恒等对应）。 -/
def HookPoint.ofSurface : Surface → HookPoint
  | .fs => .fs
  | .net => .net
  | .proc => .proc
  | .ipc => .ipc

/-- hook 决策。`audit` 表示放行但记录审计，仍视为放行。 -/
inductive Decision where
  | allow
  | deny
  | audit

deriving Repr, DecidableEq

/-- 无法被中介时的逃逸策略。 -/
inductive EscapePolicy where
  | failClosed
  | failOpen

deriving Repr, DecidableEq

/-! ## 机制抽象 -/

/-- hook 机制抽象。

`effect`、`hooked`、`hookDecision`、`hookPoints` 是机制向理论暴露的投影：
效果事件必须携带 `Option Effect`，hook 覆盖是 `Bool`，决策是 `Decision`，
已注册 hook 点集合是 `List HookPoint`（足够表达覆盖性，避免引入 Finset 依赖）。
-/
structure Mechanism where
  /-- 机制状态。 -/
  State : Type
  /-- 机制事件。 -/
  Event : Type
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 迁移关系。 -/
  step : State → Event → State → Prop
  /-- 事件携带的效果（无效果的事件为 `none`）。 -/
  effect : Event → Option Effect
  /-- 事件是否被 hook 覆盖。 -/
  hooked : State → Event → Bool
  /-- 当前状态对该事件的 hook 决策。 -/
  hookDecision : State → Event → Decision
  /-- 当前状态下已注册的 hook 点。 -/
  hookPoints : State → List HookPoint

/-- 机制配置抽象。 -/
structure Config where
  /-- 应当被 hook 的效果面集合。 -/
  hookedSurfaces : List Surface
  /-- 允许发生效果的效果面集合。 -/
  allowedSurfaces : List Surface
  /-- 不存在 hook 点时的默认决策。 -/
  defaultAction : Decision
  /-- 无法中介时的逃逸策略。 -/
  escapePolicy : EscapePolicy

/-! ## 安全前提（SPEC §5.2 的 hMech / hCfg） -/

/-- 机制正确性前提。

* `registry_mono`：已注册 hook 点单调增长（迁移不会注销 hook 点）。
* `init_registers`：初始状态注册了所有应 hook 效果面的 hook 点。
* `step_mediated`：带效果的事件只有在被 hook 且决策为 `allow` 时才可能改变状态。
* `hook_reflects_registry`：对被 hook 的事件，`hooked = true` 当且仅当对应
  hook 点已注册（防止「假 hook」：报告已 hook 但 hook 点不在注册表中）。
* `default_applies`：若事件对应的 hook 点未注册，则决策退回配置的默认动作。

该结构整体是 `Prop`，即「机制满足这些性质」本身是一个命题，不是数据。
-/
structure MechanismCorrect (M : Mechanism) (cfg : Config) : Prop where
  /-- hook 点注册表只增不减。 -/
  registry_mono :
    ∀ (s : M.State) (e : M.Event) (s' : M.State),
      M.step s e s' → ∀ p ∈ M.hookPoints s, p ∈ M.hookPoints s'
  /-- 初始状态注册了配置要求的全部 hook 点。 -/
  init_registers :
    ∀ s : M.State, M.init s →
      ∀ p ∈ cfg.hookedSurfaces, HookPoint.ofSurface p ∈ M.hookPoints s
  /-- 带效果的事件必须被 hook 且被 `allow` 才可能发生。 -/
  step_mediated :
    ∀ (s : M.State) (e : M.Event) (s' : M.State) (eff : Effect),
      M.step s e s' → M.effect e = some eff →
        M.hooked s e = true ∧ M.hookDecision s e = .allow
  /-- `hooked` 必须如实反映 hook 点注册表。 -/
  hook_reflects_registry :
    ∀ (s : M.State) (e : M.Event) (eff : Effect),
      M.effect e = some eff →
        (M.hooked s e = true ↔ HookPoint.ofSurface (effectSurface eff) ∈ M.hookPoints s)
  /-- hook 点缺失时退回配置的默认决策。 -/
  default_applies :
    ∀ (s : M.State) (e : M.Event) (eff : Effect),
      M.effect e = some eff →
        HookPoint.ofSurface (effectSurface eff) ∉ M.hookPoints s →
          M.hookDecision s e = cfg.defaultAction

/-- 配置匹配前提。

* `surfaces_covered`：所有可能携带的效果，其效果面都在 `hookedSurfaces` 内。
* `hooked_within_allowed`：被 hook 的效果面集合是允许效果面集合的子集。
* `default_deny`：无 hook 点时的默认决策是拒绝。
* `fail_closed`：逃逸策略是 fail-closed（无法中介则拒绝）。
-/
structure ConfigMatches (M : Mechanism) (cfg : Config) : Prop where
  /-- 每个效果事件的效果面都被配置覆盖。 -/
  surfaces_covered :
    ∀ (e : M.Event) (eff : Effect), M.effect e = some eff →
      effectSurface eff ∈ cfg.hookedSurfaces
  /-- 被 hook 的效果面都在允许集合内。 -/
  hooked_within_allowed :
    ∀ p ∈ cfg.hookedSurfaces, p ∈ cfg.allowedSurfaces
  /-- 默认决策为拒绝。 -/
  default_deny : cfg.defaultAction = .deny
  /-- 逃逸策略为 fail-closed。 -/
  fail_closed : cfg.escapePolicy = .failClosed

end SecarchHook