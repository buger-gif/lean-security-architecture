import SecarchHook
import SecarchCapability

/-!
# SecarchAdapterAgentPlugin.Snapshot — 配置快照样例

本文件是「LLM agent 插件 / 工具运行时」的配置快照层：只放配置字面量、面/钩子点
常量与少量用于把快照接到机制模型上的初等引理，不含状态迁移与证明。

公开标准定位（全部标 draft，未在本环境联网核实）：

* MCP（Model Context Protocol）2024-11-05 修订版，`tools/list` 与
  `tools/call` 语义：工具调用必须由宿主显式中转。来源：
  `github.com/modelcontextprotocol/specification`（约 `docs/specification/2024-11-05`），
  draft。
* WASI（Preview 1）/ wasmtime：插件以 WASI 能力（文件、进程、时钟）为边界，
  无网络能力。来源：`github.com/WebAssembly/WASI`、`github.com/bytecodealliance/wasmtime`，
  draft。
* Linux eBPF / seccomp user notification：运行时自省与系统调用中介能力。
  来源：`docs.kernel.org/bpf/`、`docs.kernel.org/userspace-api/seccomp_filter.html`，
  draft。

配置键形状按真实运行时配置命名习惯给出（`hook.*` / `plugin.*` / `capability.*`），
但具体键名是**本适配器的规范化视图**，不是某个上游产品的逐字配置；对应关系见
`README.md`「配置快照清单」。快照只覆盖模型需要的字段，其余字段（日志格式、
超时、重试、模型参数等）不建模。
-/

namespace SecarchAdapterAgentPlugin

/-! ## 被中介的面与钩子点

agent 插件的工具调用只经过三类面：文件系统（fs，读写工作区）、进程（proc，启动
工具子进程）、进程间消息（ipc，把工具结果回传给 agent 循环）。`net` 面在模型中
**不产生事件**：本适配器不建模网络工具，因此 `mediatedSurfaces` 刻意不含 `.net`。 -/

/-- 模型中被中介的面：fs / proc / ipc（不含 net）。 -/
def mediatedSurfaces : List SecarchHook.Surface := [.fs, .proc, .ipc]

/-- 模型中被注册的钩子点：fs / proc / ipc（不含 net）。 -/
def mediatedHookPoints : List SecarchHook.HookPoint := [.fs, .proc, .ipc]

/-- 中介面与钩子点一一对应：面 `p` 的钩子点 `ofSurface p` 在钩子点清单里。 -/
theorem ofSurface_mem_mediatedHookPoints {p : SecarchHook.Surface}
    (hp : p ∈ mediatedSurfaces) : SecarchHook.HookPoint.ofSurface p ∈ mediatedHookPoints := by
  simp [mediatedSurfaces] at hp
  rcases hp with h | h | h
  · subst h; simp [mediatedHookPoints, SecarchHook.HookPoint.ofSurface]
  · subst h; simp [mediatedHookPoints, SecarchHook.HookPoint.ofSurface]
  · subst h; simp [mediatedHookPoints, SecarchHook.HookPoint.ofSurface]

/-! ## Hook 侧配置快照 -/

/-- 严格基线 hook 配置（本包条目唯一引用的 hook 配置）。

真实配置键对应：

* `hook.surfaces = ["fs","proc","ipc"]` → `hookedSurfaces`；
* `plugin.allowlist = ["fs","proc","ipc"]` → `allowedSurfaces`；
* `hook.unknown_decision = "deny"` → `defaultAction`；
* `plugin.fail_closed = true` → `escapePolicy`。

来源：MCP 宿主的工具审批/中介语义（draft，见文件头）。 -/
def strictHookConfig : SecarchHook.Config where
  hookedSurfaces := mediatedSurfaces
  allowedSurfaces := mediatedSurfaces
  defaultAction := .deny
  escapePolicy := .failClosed

/-- 宽松但可选 hook 配置（**不**被任何 `modelChecked` 条目引用）。

真实配置键对应：

* `hook.surfaces = ["fs"]`（只挂文件面，进程/消息面漏挂）；
* `plugin.allowlist = ["fs","proc","ipc"]`；
* `hook.unknown_decision = "allow"`（默认放行）；
* `plugin.fail_closed = false`（失败开放）。

它代表一种「为了兼容性而放松」的部署选项：可以部署，但 `ConfigMatches` 不成立，
因此不能承载本包的实例化定理。反例见 `Companions.lean`
（`optionalWideHookConfig_not_matches`）。来源：同上（draft）。 -/
def optionalWideHookConfig : SecarchHook.Config where
  hookedSurfaces := [.fs]
  allowedSurfaces := mediatedSurfaces
  defaultAction := .allow
  escapePolicy := .failOpen

/-! ## Capability 侧配置快照

资源编号约定：`0` = 插件工作区（fs），`1` = 工具子进程（proc），`2` = 工具消息
通道（ipc）。权限 `Capability.read r / write r / admin r` 的强度递增；派生只能
衰减（`NoStronger`）。

真实配置键对应：

* `plugin.grant_universe` → `grantUniverse`；
* `capability.grant_policy = "explicit"` → `grantPolicy`；
* `capability.ambient_caps = []` → `ambientCaps`；
* `capability.max_caps` → `maxCaps`；
* `capability.initial_caps` → `initialCaps`。

来源：MCP / WASI 能力式授权模型（draft，见文件头；不涉及密码学）。 -/

/-- 最小权限快照的初始权限：只读工作区 + 启动一个工具子进程。 -/
def capabilityInitialCaps : List SecarchCapability.Capability :=
  [.read 0, .write 1]

/-- 最小权限快照的授权全域：工作区读、工作区写、子进程读、子进程写。

不含消息通道（资源 2）与任何 admin 权限。全域对派生关系封闭（见
`ConfigMatches.lean` 的 `capabilityConfigMatches`）。 -/
def capabilityUniverseMinimal : List SecarchCapability.Capability :=
  [.read 0, .write 0, .read 1, .write 1]

/-- 最小权限快照（**基线** capability 配置，被条目引用）。 -/
def minimalCapabilityConfig : SecarchCapability.Config where
  initialCaps := fun _ => capabilityInitialCaps
  grantUniverse := capabilityUniverseMinimal
  grantPolicy := fun _ _ c => c ∈ capabilityUniverseMinimal
  ambientCaps := fun _ => []
  maxCaps := 4

/-- 「含派生只读」快照的初始权限：先给工作区写与子进程写，只读权限由派生得到。 -/
def derivedReadOnlyInitialCaps : List SecarchCapability.Capability :=
  [.write 0, .write 1]

/-- 「含派生只读」快照的授权全域：在上表基础上加入消息通道（资源 2）读写。 -/
def capabilityUniverseDerived : List SecarchCapability.Capability :=
  [.read 0, .write 0, .read 1, .write 1, .read 2, .write 2]

/-- 「含派生只读」capability 配置：初始只给写权限，读权限经 `NoStronger` 派生。

它展示「写蕴含读」这条常见的派生策略；`ConfigMatches` 同样成立
（`derivedReadOnlyConfigMatches`）。 -/
def derivedReadOnlyConfig : SecarchCapability.Config where
  initialCaps := fun _ => derivedReadOnlyInitialCaps
  grantUniverse := capabilityUniverseDerived
  grantPolicy := fun _ _ c => c ∈ capabilityUniverseDerived
  ambientCaps := fun _ => []
  maxCaps := 4

end SecarchAdapterAgentPlugin