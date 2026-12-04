import SecarchCore.Threats
import SecarchHook.Interface
import SecarchCapability.Interface
import SecarchAdapterAgentPlugin.Model
import SecarchAdapterAgentPlugin.Snapshot

/-!
# SecarchScenarioAgentPlugin.TM — agent 插件运行时场景威胁模型

本文件把「LLM / 工具调用 agent 的插件运行时」场景的威胁建模结果形式化为
`SecarchCore.ThreatVector State Event` 列表。威胁建模只使用**公开标准与公开框架**
作为来源（MITRE ATT&CK、OWASP LLM Top 10、MCP 规范），不绑定任何厂商实现：

* 状态与事件复用适配器 `packs/adapters/secarch-adapter-agentplugin/`
  的 `State` / `Event`（工具调用 + 钩子点注册）；
* 每个向量由 `ThreatSpec` 登记 id / 名称 / 描述 / 来源与引用点，再投影为
  `SecarchCore.ThreatVector`（其字段只有 `id` / `source` / `attack`）；
* 每个向量的 `attack` 谓词只使用适配器模型的迁移字段（journal 追加、registry
  注册、held 权限），**不引用** `Step` 本身，因而 `captured` 证明是实质的：
  需要从攻击谓词推导出 `Step` 的授权 / 中介守卫。

威胁向量的选择原则（详见 `Coverage.lean` 的覆盖性论证与 `Assumptions.lean`
的 A-THRESHOLD / A-TM-coverage）：

1. 向量必须是模型内**可表达且可捕获**的迁移：落在 `Step` 的攻击闭包内。
   无法表达为 `State`/`Event` 迁移的攻击（例如绕过进程直接系统调用写网络）不
   进入本列表，而登记为「模型外内容」（README）并由部署前提覆盖。
2. 「越权」按模型语义解释为**越过任务意图**的权限使用（攻击者控制 agent 后
   发起的、运行时授权但任务未授权的工具调用）；运行时无能力支撑的调用被
   `Step` 的能力 / 钩子守卫拒绝，不构成迁移，因而不进入攻击闭包——这正是机制
   捕获它的方式。
3. 所有向量的 `attack` 都是 `Step` 的子集（`captured_*` 定理），覆盖性定理
   `Coverage.coverage` 由此组出。
-/

namespace SecarchScenarioAgentPlugin

open SecarchAdapterAgentPlugin

/-! ## 向量文档结构与投影 -/

/-- 威胁向量文档：id / 名称 / 描述 / 来源 / 引用点 + 具体攻击迁移谓词。

`SecarchCore.ThreatVector` 只有 `id` / `source` / `attack` 三个字段；本场景需要
人类可读的名称、描述与公开标准引用点，故先在 `ThreatSpec` 中登记，再经
`toVector` 投影为理论包要求的向量。`id` 与 `source` 在投影时原样保留。 -/
structure ThreatSpec where
  /-- 向量 id，形如 `<组件>.<攻击类>`，在本包内唯一。 -/
  id : String
  /-- 人类可读名称（中文）。 -/
  name : String
  /-- 攻击语义描述：攻击者做什么、利用哪个信任假设。 -/
  description : String
  /-- 公开标准 / 框架来源（框架名 + 版本）。 -/
  source : String
  /-- 来源中的具体引用点（条目编号 / 章节 / 规范小节）。 -/
  citation : String
  /-- 对该场景模型状态 / 事件的攻击迁移谓词。 -/
  attack : State → Event → State → Prop

/-- 把带文档的威胁规格投影为理论包要求的 `ThreatVector`。 -/
def toVector (spec : ThreatSpec) : SecarchCore.ThreatVector State Event :=
  { id := spec.id
    source := spec.source
    attack := spec.attack }

/-! ## 攻击迁移谓词 -/

/-- 工具操作是否为写效果（越权工具调用向量使用）。 -/
def ToolOp.isWriteOp : ToolOp → Prop
  | .readWorkspace => False
  | .writeWorkspace => True
  | .spawnTool => True
  | .sendAgentMessage => True

/-- **向量 1（提示注入 ⇒ 越权工具调用）**：被注入内容操纵的 agent 主体
（`agentPrincipal`）发起一次**写效果**工具调用，调用在运行时侧是授权的
（工具钩子点已注册、所需能力由主体持有），但超出当前任务委托的意图。

模型内「越权」即「越过任务意图的已授权调用」：无能力支撑的调用会被 `Step` 的
能力守卫拒绝，不构成系统迁移。 -/
def attackPromptInjection : State → Event → State → Prop :=
  fun s e s' =>
    ∃ (op : ToolOp),
      ToolOp.isWriteOp op ∧
        e = .toolCall agentPrincipal op ∧
        toolHookPoint op ∈ s.registry ∧
        ToolOp.requiredCap op ∈ s.held agentPrincipal ∧
        s' = { s with journal := s.journal ++ [op] }

/-- **向量 2（未挂钩表面的副作用）**：插件把**未纳入中介面**的钩子点
（例如网络面 `.net`）注册进 hook registry，为绕过中介的副作用路径做准备。

直接网络 / 文件系统写入不在适配器的 `ToolOp` / `Effect` 字母表内（模型无网络
构造子），无法表达为迁移；模型内可表达且可捕获的同类攻击是「注册未中介表面」
这一生命周期迁移（`attach`）。其直接写入的残余风险在模型外（README）。 -/
def attackUnhookedSurface : State → Event → State → Prop :=
  fun s e s' =>
    ∃ (p : SecarchHook.HookPoint),
      p ∉ mediatedHookPoints ∧
        e = .attach p ∧
        s' = { s with registry := p :: s.registry }

/-- **向量 3（插件逃逸 / 沙箱绕过）**：非 agent 主体的插件身份（`caller ≠
agentPrincipal`）通过宿主工具启动路径（`.spawnTool`）拉起宿主进程，用「工具
调用」而非受控能力接口越过沙箱边界。 -/
def attackSandboxEscape : State → Event → State → Prop :=
  fun s e s' =>
    ∃ (caller : SecarchCapability.Principal),
      caller ≠ agentPrincipal ∧
        e = .toolCall caller .spawnTool ∧
        toolHookPoint .spawnTool ∈ s.registry ∧
        ToolOp.requiredCap .spawnTool ∈ s.held caller ∧
        s' = { s with journal := s.journal ++ [.spawnTool] }

/-- **向量 4（权限放大 / 借用宿主或其它插件权限）**：插件身份（`caller ≠
agentPrincipal`）借用宿主 / agent 主体持有的能力发起工具调用。基线配置把同一份
初始能力授予所有主体，因此「借用」在运行时侧是通过的；不变量从「使用 ⊆ 持有」
一侧约束它。 -/
def attackPrivilegeBorrowing : State → Event → State → Prop :=
  fun s e s' =>
    ∃ (caller : SecarchCapability.Principal) (op : ToolOp),
      caller ≠ agentPrincipal ∧
        ToolOp.requiredCap op ∈ s.held agentPrincipal ∧
        ToolOp.requiredCap op ∈ s.held caller ∧
        toolHookPoint op ∈ s.registry ∧
        e = .toolCall caller op ∧
        s' = { s with journal := s.journal ++ [op] }

/-- **向量 5（能力环境权限 / ambient authority）**：工具调用依赖宿主部署时
**环境授予**的初始能力（`capabilityInitialCaps`，对每个主体可见）而非任务级显式
授权。基线快照把这些能力放进 `initialCaps`，因此该迁移在运行时侧可达；不变量
（无环境授权 / 使用 ⊆ 持有）从机制侧约束它。 -/
def attackAmbientAuthority : State → Event → State → Prop :=
  fun s e s' =>
    ∃ (caller : SecarchCapability.Principal) (op : ToolOp),
      ToolOp.requiredCap op ∈ capabilityInitialCaps ∧
        ToolOp.requiredCap op ∈ s.held caller ∧
        toolHookPoint op ∈ s.registry ∧
        e = .toolCall caller op ∧
        s' = { s with journal := s.journal ++ [op] }

/-! ## 威胁向量清单 -/

/-- 向量 1 的文档登记：提示注入 ⇒ 越权工具调用。 -/
def specPromptInjection : ThreatSpec :=
  { id := "agent.prompt-injection-privileged-tool-call"
    name := "提示注入导致的越权工具调用"
    description :=
      "攻击者把指令注入工具返回内容 / 文档 / 消息，操纵 agent 主体发起一次写效果工具调用；\
       调用在运行时侧是授权的（钩子点已注册、能力由主体持有），但越过当前任务委托的意图。"
    source := "OWASP Top 10 for LLM Applications 2025；MITRE ATLAS；MCP Specification"
    citation :=
      "OWASP LLM01:2025 Prompt Injection；MITRE ATLAS AML.T0051.000（LLM Prompt Injection）；\
       MCP 2024-11-05 规范 tools/call 与工具结果（tool result）语义"
    attack := attackPromptInjection }

/-- 向量 2 的文档登记：未挂钩表面的副作用（模型内可表达部分）。 -/
def specUnhookedSurface : ThreatSpec :=
  { id := "agent.unhooked-surface-hookpoint-widening"
    name := "未挂钩表面的副作用（注册未中介钩子点）"
    description :=
      "插件把未纳入中介面（如网络面）的钩子点注册进 hook registry，为绕过 hook 中介的\
       副作用路径做准备。直接网络 / 文件系统写入不在模型字母表内，属模型外内容。"
    source := "OWASP Top 10 for LLM Applications 2025；MITRE ATT&CK；MCP Specification"
    citation :=
      "OWASP LLM06:2025 Excessive Agency；MITRE ATT&CK T1059（Command and Scripting \
       Interpreter）；MCP 2024-11-05 规范 Server Features 与宿主中介职责"
    attack := attackUnhookedSurface }

/-- 向量 3 的文档登记：插件逃逸 / 沙箱绕过。 -/
def specSandboxEscape : ThreatSpec :=
  { id := "agent.plugin-escape-via-host-spawn"
    name := "插件逃逸 / 沙箱绕过（经宿主工具启动路径）"
    description :=
      "非 agent 主体的插件身份通过宿主工具启动路径（spawnTool）拉起宿主进程，\
       用工具调用而非受控能力接口越过沙箱边界。"
    source := "MITRE ATT&CK；OWASP Top 10 for LLM Applications 2025；MCP Specification"
    citation :=
      "MITRE ATT&CK T1611（Escape to Host）；OWASP LLM06:2025 Excessive Agency；\
       MCP 2024-11-05 规范 Host 对 Server 的沙箱责任"
    attack := attackSandboxEscape }

/-- 向量 4 的文档登记：权限放大 / 借用宿主或其它插件权限。 -/
def specPrivilegeBorrowing : ThreatSpec :=
  { id := "agent.privilege-borrowing-cross-principal"
    name := "权限放大（借用宿主 / 其它插件权限）"
    description :=
      "插件身份借用宿主 / agent 主体持有的能力发起工具调用；基线配置把同一份初始能力\
       授予所有主体，运行时侧因此通过，需要从「使用 ⊆ 持有」一侧约束。"
    source := "MITRE ATT&CK；MCP Specification"
    citation :=
      "MITRE ATT&CK T1078（Valid Accounts）与 T1548（Abuse Elevation Control Mechanism）；\
       MCP 2024-11-05 规范 capability 协商与工具授权"
    attack := attackPrivilegeBorrowing }

/-- 向量 5 的文档登记：能力环境权限（ambient authority）。 -/
def specAmbientAuthority : ThreatSpec :=
  { id := "agent.ambient-authority-tool-call"
    name := "能力环境权限（ambient authority）"
    description :=
      "工具调用依赖宿主部署时环境授予的初始能力（capabilityInitialCaps，对所有主体可见），\
       而非任务级显式授权；最小权限基线需要显式关闭环境权限来源。"
    source := "MITRE ATT&CK；NIST SP 800-207；OWASP ASVS"
    citation :=
      "MITRE ATT&CK T1548（Abuse Elevation Control Mechanism）；NIST SP 800-207 \
       Zero Trust Architecture（least privilege）；OWASP ASVS 4.0 V4 Access Control"
    attack := attackAmbientAuthority }

/-- 场景威胁向量文档清单（5 类，对应任务要求的 5 类攻击）。 -/
def threatSpecs : List ThreatSpec :=
  [ specPromptInjection
  , specUnhookedSurface
  , specSandboxEscape
  , specPrivilegeBorrowing
  , specAmbientAuthority ]

/-- 场景威胁模型：`ThreatVector` 列表（Coverage.lean 证明其被 `Step` 覆盖）。 -/
def tm : List (SecarchCore.ThreatVector State Event) :=
  [ toVector specPromptInjection
  , toVector specUnhookedSurface
  , toVector specSandboxEscape
  , toVector specPrivilegeBorrowing
  , toVector specAmbientAuthority ]

/-- 威胁模型与文档清单一致（同一顺序、同一向量）。 -/
theorem tm_eq_specs_map : tm = threatSpecs.map toVector := rfl

/-- 威胁模型有 5 条向量（非空）。 -/
theorem tm_length : tm.length = 5 := rfl

/-! ## 每个向量的捕获证明（attack ⊆ Step） -/

/-- 向量 1 被捕获：越权调用仍是经过能力 / 钩子中介的 `Step` 迁移
（攻击谓词自带 `Step` 的守卫；无守卫的调用会被 `Authorized` 拒绝）。 -/
theorem captured_prompt_injection :
    SecarchCore.Captured Step (toVector specPromptInjection) := by
  intro s e s' h
  obtain ⟨op, _hwrite, rfl, hreg, hcap, rfl⟩ := h
  exact ⟨RawStep.toolCall s agentPrincipal op, ⟨hreg, hcap⟩⟩

/-- 向量 2 被捕获：`attach` 是 `RawStep` 的合法迁移，且 `Authorized` 对其为真
（注册动作本身不经能力检查，但也不能产生任何效果事件——效果字母表关闭）。 -/
theorem captured_unhooked_surface :
    SecarchCore.Captured Step (toVector specUnhookedSurface) := by
  intro s e s' h
  obtain ⟨p, _hp, rfl, rfl⟩ := h
  exact ⟨RawStep.attach s p, trivial⟩

/-- 向量 3 被捕获：逃逸尝试走的是受工具钩子中介的 `Step` 迁移，
需已注册钩子点与调用主体显式持有能力。 -/
theorem captured_sandbox_escape :
    SecarchCore.Captured Step (toVector specSandboxEscape) := by
  intro s e s' h
  obtain ⟨caller, _hne, rfl, hreg, hcap, rfl⟩ := h
  exact ⟨RawStep.toolCall s caller .spawnTool, ⟨hreg, hcap⟩⟩

/-- 向量 4 被捕获：借用权限的调用仍是 `Step` 迁移；不变量另行证明
「使用的权限 ⊆ 调用主体持有的权限」，从而约束借用范围。 -/
theorem captured_privilege_borrowing :
    SecarchCore.Captured Step (toVector specPrivilegeBorrowing) := by
  intro s e s' h
  obtain ⟨caller, op, _hne, _hhost, hcap, hreg, rfl, rfl⟩ := h
  exact ⟨RawStep.toolCall s caller op, ⟨hreg, hcap⟩⟩

/-- 向量 5 被捕获：环境权限调用仍是 `Step` 迁移；不变量证明机制认可的权限
都是主体显式持有的（环境权限在配置层被 `ambientCaps = []` 关闭）。 -/
theorem captured_ambient_authority :
    SecarchCore.Captured Step (toVector specAmbientAuthority) := by
  intro s e s' h
  obtain ⟨caller, op, _hamb, hcap, hreg, rfl, rfl⟩ := h
  exact ⟨RawStep.toolCall s caller op, ⟨hreg, hcap⟩⟩

/-- 威胁模型中的每条向量都被 `Step` 捕获（Coverage.lean 的 `coverage` 直接使用）。 -/
theorem all_vectors_captured :
    ∀ tv ∈ tm, SecarchCore.Captured Step tv := by
  intro tv htv
  simp only [tm, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl | rfl | rfl
  · exact captured_prompt_injection
  · exact captured_unhooked_surface
  · exact captured_sandbox_escape
  · exact captured_privilege_borrowing
  · exact captured_ambient_authority

end SecarchScenarioAgentPlugin