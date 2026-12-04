import SecarchScenarioAgentPlugin.TM

/-!
# SecarchScenarioAgentPlugin.Coverage — 威胁模型覆盖性

本文件证明 `TM.tm` 被适配器模型的系统迁移 `SecarchAdapterAgentPlugin.Step`
捕获（`SecarchCore.ThreatModelCovers Step tm`），并给出逐向量的覆盖性论证。

## 覆盖性论证

`SecarchCore.ThreatModelCovers step tm` 的定义是：每个 `tv ∈ tm` 的 `attack`
都是 `step` 的子集（`SecarchCore.Captured`）。适配器模型的 `Step` 是
`RawStep ∧ Authorized`：

* `RawStep` 决定状态更新形状（给 journal 追加工具操作、给 registry 注册钩子点）；
* `Authorized` 决定运行时守卫（工具钩子点已注册 ∧ 调用主体持有该工具所需能力；
  `attach` 无守卫）。

五个向量的 `attack` 谓词都**逐字携带**对应的 `RawStep` 更新与 `Authorized`
守卫（见 `TM.lean`），因此捕获证明只是把攻击谓词里的存在量词拆开再装回
`Step`，不需要额外语义假设。逐向量说明：

1. `agent.prompt-injection-privileged-tool-call`：攻击谓词 = agent 主体发起写
   工具调用 + 钩子点已注册 + 能力已持有 + journal 追加，全部字段正是
   `RawStep.toolCall` 与 `Authorized` 的工具调用分支，故 `captured` 由构造给出。
2. `agent.unhooked-surface-hookpoint-widening`：攻击谓词 = `attach` 注册一个
   **非中介面**钩子点。`attach` 在 `RawStep` 中恒可迁移、`Authorized` 对其为
   `True`，因此注册动作被模型捕获；但它**不能**产生任何 `Effect`（`hookEffect`
   对 `attach` 返回 `none`），故注册本身不构成副作用——真正的未挂钩副作用
   （直接网络 / 文件写入）不在模型字母表内，属模型外内容（README）。
3. `agent.plugin-escape-via-host-spawn`：攻击谓词 = 非 agent 主体走
   `.spawnTool` 工具调用 + 钩子点注册 + 能力持有 + journal 追加，与
   `RawStep.toolCall` / `Authorized` 一致。
4. `agent.privilege-borrowing-cross-principal`：攻击谓词 = 插件主体借用宿主权限
   发起调用（同时持有该能力）+ 钩子点注册 + journal 追加；借用语义由不变量
   `AccessSubsetGranted`（使用 ⊆ 调用方持有）约束，迁移本身是 `Step` 的实例。
5. `agent.ambient-authority-tool-call`：攻击谓词 = 依赖环境初始能力的工具调用，
   迁移形状同上；环境权限来源由配置 `minimalCapabilityConfig.ambientCaps = []`
   与不变量 `NoAmbientAuthority`（被认可 ⊆ 显式持有）约束。

**不可捕获攻击的处理**：凡是没有钩子中介、没有能力守卫、或不在 `ToolOp` /
`Effect` 字母表内的攻击（例如插件绕过运行时直接 `syscall` 写网络套接字、
直接 `write(2)` 落盘、提示注入的语义内容本身），**不进入 `tm`**。把无法表达为
`Step` 迁移的攻击塞进威胁模型会使 `Captured` 不可证（等于伪造覆盖性），因此
这些内容改为部署前提（`A-DEPLOY-agent-runtime`）与模型外声明（README
「模型外内容」），并在 `A-THRESHOLD` 中登记为威胁模型完备性假设的一部分。
-/

namespace SecarchScenarioAgentPlugin

open SecarchAdapterAgentPlugin

/-- **覆盖性定理**：场景威胁模型 `tm` 中的每个向量都被适配器模型的系统迁移
`Step` 捕获。这是 `Scenario.lean` 端到端定理的 `hCover` 前提。 -/
theorem coverage : SecarchCore.ThreatModelCovers Step tm := by
  intro tv htv
  exact all_vectors_captured tv htv

/-- 覆盖性等价形式：文档清单 `threatSpecs` 中的每个向量投影后都被捕获。 -/
theorem coverage_specs :
    ∀ spec ∈ threatSpecs, SecarchCore.Captured Step (toVector spec) := by
  intro spec hspec
  have hmem : toVector spec ∈ tm := by
    rw [tm_eq_specs_map]
    exact List.mem_map_of_mem (f := toVector) hspec
  exact coverage (toVector spec) hmem

/-- 逐向量覆盖：提示注入 ⇒ 越权工具调用。 -/
theorem coverage_prompt_injection :
    SecarchCore.Captured Step (toVector specPromptInjection) :=
  captured_prompt_injection

/-- 逐向量覆盖：未挂钩表面（模型内可表达的注册迁移）。 -/
theorem coverage_unhooked_surface :
    SecarchCore.Captured Step (toVector specUnhookedSurface) :=
  captured_unhooked_surface

/-- 逐向量覆盖：插件逃逸 / 沙箱绕过（经宿主工具启动路径）。 -/
theorem coverage_sandbox_escape :
    SecarchCore.Captured Step (toVector specSandboxEscape) :=
  captured_sandbox_escape

/-- 逐向量覆盖：权限放大 / 借用宿主权限。 -/
theorem coverage_privilege_borrowing :
    SecarchCore.Captured Step (toVector specPrivilegeBorrowing) :=
  captured_privilege_borrowing

/-- 逐向量覆盖：能力环境权限（ambient authority）。 -/
theorem coverage_ambient_authority :
    SecarchCore.Captured Step (toVector specAmbientAuthority) :=
  captured_ambient_authority

/-- 覆盖性的直接推论：威胁模型攻击闭包（`∃ tv ∈ tm, tv.attack`）包含于
系统迁移 `Step`。这是 `SecarchCore.attacks_preserve_invariant` 的两项 `hStep`
前提之一；端到端定理用它把「攻击迁移」与「系统迁移」统一起来。 -/
theorem attack_closure_subset_step :
    ∀ {s e s'}, (∃ tv, tv ∈ tm ∧ tv.attack s e s') → Step s e s' := by
  intro s e s' h
  obtain ⟨tv, hmem, hattack⟩ := h
  exact coverage tv hmem s e s' hattack

/-- 威胁模型非空：存在一条向量（覆盖性不是对空列表的空洞证明）。 -/
theorem tm_nonempty : ∃ tv, tv ∈ tm :=
  ⟨toVector specPromptInjection, by simp [tm]⟩

/-! ## 非空洞性见证

威胁模型覆盖的是**真实可达的**攻击族：每条向量在初始状态上都有具体实例
（非空洞性的场景层展示，对应 `Assumptions.lean` 的 A-TM-coverage）。
逐条给出 `initialState` 上的攻击见证。 -/

/-- 向量 1 在初始状态有实例：agent 主体发起已授权的 `spawnTool` 写调用。 -/
theorem witness_prompt_injection :
    attackPromptInjection initialState (.toolCall agentPrincipal .spawnTool)
      { initialState with journal := initialState.journal ++ [.spawnTool] } := by
  refine ⟨.spawnTool, ?_, rfl, ?_, ?_, rfl⟩
  · trivial
  · decide
  · decide

/-- 向量 2 在初始状态有实例：插件注册未中介的网络面钩子点。 -/
theorem witness_unhooked_surface :
    attackUnhookedSurface initialState (.attach .net)
      { initialState with registry := .net :: initialState.registry } := by
  refine ⟨.net, ?_, rfl, rfl⟩
  decide

/-- 向量 3 在初始状态有实例：插件主体（caller = 1）拉起宿主进程。 -/
theorem witness_sandbox_escape :
    attackSandboxEscape initialState (.toolCall 1 .spawnTool)
      { initialState with journal := initialState.journal ++ [.spawnTool] } := by
  refine ⟨1, ?_, rfl, ?_, ?_, rfl⟩
  · decide
  · decide
  · decide

/-- 向量 4 在初始状态有实例：caller = 1 借用 agent 主体同样持有的能力。 -/
theorem witness_privilege_borrowing :
    attackPrivilegeBorrowing initialState (.toolCall 1 .readWorkspace)
      { initialState with journal := initialState.journal ++ [.readWorkspace] } := by
  refine ⟨1, .readWorkspace, ?_, ?_, ?_, ?_, rfl, rfl⟩
  · decide
  · decide
  · decide
  · decide

/-- 向量 5 在初始状态有实例：caller = 1 依赖环境初始能力读工作区。 -/
theorem witness_ambient_authority :
    attackAmbientAuthority initialState (.toolCall 1 .readWorkspace)
      { initialState with journal := initialState.journal ++ [.readWorkspace] } := by
  refine ⟨1, .readWorkspace, ?_, ?_, ?_, rfl, rfl⟩
  · decide
  · decide
  · decide

/-- 五条向量在初始状态都至少有一个攻击实例（逐条见证的合取）。 -/
theorem tm_nonvacuous :
    (∃ e s', attackPromptInjection initialState e s') ∧
    (∃ e s', attackUnhookedSurface initialState e s') ∧
    (∃ e s', attackSandboxEscape initialState e s') ∧
    (∃ e s', attackPrivilegeBorrowing initialState e s') ∧
    (∃ e s', attackAmbientAuthority initialState e s') := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · exact ⟨_, _, witness_prompt_injection⟩
  · exact ⟨_, _, witness_unhooked_surface⟩
  · exact ⟨_, _, witness_sandbox_escape⟩
  · exact ⟨_, _, witness_privilege_borrowing⟩
  · exact ⟨_, _, witness_ambient_authority⟩

end SecarchScenarioAgentPlugin