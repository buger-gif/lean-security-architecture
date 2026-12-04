import SecarchAdapterAgentPlugin.Snapshot

/-!
# SecarchAdapterAgentPlugin.Model — agent 插件 / 工具运行时具体模型

本文件把「LLM agent 的插件 / 工具调用运行时」建成一个具体迁移系统，并在**同一个**
`State` / `Event` 类型上构造两个理论包的机制投影：

* `hookMechanism : SecarchHook.Mechanism`：插件运行时在工具调用前后执行 hook
  中介（fs / proc / ipc 三个面），未注册钩子点的效果事件被拒绝；
* `capMechanism : SecarchCapability.Mechanism`：同一运行时以能力（capability）
  约束工具调用，工具声明的权限必须由调用主体显式持有。

两个机制共享状态和事件，但各自的语义投影不同，这正是适配器要证明的「一套实现，
两种安全抽象」：hook 视角证明效果必经中介，capability 视角证明使用不超出持有。

建模边界（不建模的内容见 README「已知限制」）：

* 工具操作只有 4 种：读工作区、写工作区、启动工具子进程、回传工具消息；
  **没有网络操作**（`ToolOp` 无网络构造子，`mediatedSurfaces` 不含 `.net`）；
* 状态只保留 `registry`（已注册钩子点）、`journal`（已审计操作日志）、
  `held`（各主体显式持有的能力）、`derivedLog`（派生记录 ghost 视图）；
* `rawStep` 只描述原始状态迁移，**不含**中介 / 授权判断；`Step := rawStep ∧
  Authorized`，于是 `MechanismCorrect` 的中介契约不是靠构造子直接成立，而是需要证明；
* 不建模参数注入、解析器 / 序列化漏洞、插件供应链、并发竞态（见 README）。
-/

namespace SecarchAdapterAgentPlugin

/-! ## 工具操作与能力需求 -/

/-- agent 插件运行时建模的工具操作。刻意不含网络操作。 -/
inductive ToolOp where
  | readWorkspace
  | writeWorkspace
  | spawnTool
  | sendAgentMessage
  deriving DecidableEq, Repr

/-- 工具操作投影到 hook 理论包的抽象效果。 -/
def ToolOp.toEffect : ToolOp → SecarchHook.Effect
  | .readWorkspace => .readFile
  | .writeWorkspace => .writeFile
  | .spawnTool => .spawnProc
  | .sendAgentMessage => .sendIpc

/-- 所有工具操作的效果面都落在 `mediatedSurfaces`（fs / proc / ipc）内。 -/
theorem effectSurface_toEffect_mem_mediatedSurfaces (op : ToolOp) :
    SecarchHook.effectSurface (ToolOp.toEffect op) ∈ mediatedSurfaces := by
  cases op <;> simp [ToolOp.toEffect, mediatedSurfaces, SecarchHook.effectSurface]

/-- 工具操作需要的 capability：资源 `0` 工作区、`1` 子进程、`2` 消息通道。 -/
def ToolOp.requiredCap : ToolOp → SecarchCapability.Capability
  | .readWorkspace => .read 0
  | .writeWorkspace => .write 0
  | .spawnTool => .write 1
  | .sendAgentMessage => .write 2

/-! ## 状态与事件 -/

/-- 插件运行时状态。`held` 是按主体（principal）显式持有的能力。 -/
structure State where
  /-- 已注册的钩子点（真实实现中对应 hook 表 / 策略挂载点）。 -/
  registry : List SecarchHook.HookPoint
  /-- 已执行的工具操作日志（审计视图）。 -/
  journal : List ToolOp
  /-- 各主体显式持有的能力。 -/
  held : SecarchCapability.Principal → List SecarchCapability.Capability
  /-- 派生记录（ghost 视图，见 capability 理论包契约）。 -/
  derivedLog : List (SecarchCapability.Capability × SecarchCapability.Capability)

/-- 插件运行时事件：工具调用（带调用主体与操作）或注册一个钩子点。 -/
inductive Event where
  | toolCall (caller : SecarchCapability.Principal) (op : ToolOp)
  | attach (p : SecarchHook.HookPoint)
  deriving Repr

/-- 本模型的 agent 主体编号（真实实现中是 agent 会话对应的 principal）。 -/
def agentPrincipal : SecarchCapability.Principal := 0

/-- 初始状态：全部钩子点已注册、日志空、持有基线能力快照的初始能力、派生记录空。 -/
def initialState : State where
  registry := mediatedHookPoints
  journal := []
  held := minimalCapabilityConfig.initialCaps
  derivedLog := []

/-- 原始迁移关系（不含中介 / 授权检查）。 -/
inductive RawStep : State → Event → State → Prop where
  | toolCall (s : State) (caller : SecarchCapability.Principal) (op : ToolOp) :
      RawStep s (.toolCall caller op) { s with journal := s.journal ++ [op] }
  | attach (s : State) (p : SecarchHook.HookPoint) :
      RawStep s (.attach p) { s with registry := p :: s.registry }

/-- 钩子点投影：工具操作对应哪个钩子点。 -/
def toolHookPoint (op : ToolOp) : SecarchHook.HookPoint :=
  SecarchHook.HookPoint.ofSurface (SecarchHook.effectSurface (ToolOp.toEffect op))

/-- 授权 / 中介判断：工具调用要求对应钩子点已注册且所需能力被显式持有。 -/
def Authorized (s : State) : Event → Prop
  | .toolCall caller op => toolHookPoint op ∈ s.registry ∧ ToolOp.requiredCap op ∈ s.held caller
  | .attach _ => True

/-- 完整迁移：原始迁移 + 授权 / 中介判断。 -/
def Step (s : State) (e : Event) (s' : State) : Prop := RawStep s e s' ∧ Authorized s e

/-- 初始状态谓词：本模型取「与 `initialState` 相等」。 -/
def init (s : State) : Prop := s = initialState

/-! ## hook 侧投影 -/

/-- 事件的效果投影：只有工具调用产生效果。 -/
def hookEffect : Event → Option SecarchHook.Effect
  | .toolCall _ op => some (ToolOp.toEffect op)
  | .attach _ => none

/-- 事件是否被 hook 中介（只有产生效果的工具调用可能被中介）。 -/
def hookHooked (s : State) : Event → Bool
  | .toolCall _ op => decide (toolHookPoint op ∈ s.registry)
  | .attach _ => false

/-- hook 判定：钩子点已注册则放行，否则按默认动作处理（投影为 `deny`）。 -/
def hookDecision (s : State) : Event → SecarchHook.Decision
  | .toolCall _ op => if toolHookPoint op ∈ s.registry then .allow else .deny
  | .attach _ => .allow

/-- agent 插件运行时的 hook 机制投影。 -/
abbrev hookMechanism : SecarchHook.Mechanism where
  State := State
  Event := Event
  init := init
  step := Step
  effect := hookEffect
  hooked := hookHooked
  hookDecision := hookDecision
  hookPoints := fun s => s.registry

/-! ## capability 侧投影 -/

/-- 事件的主体投影：工具调用取调用主体，注册钩子点取 agent 主体。 -/
def capActor : Event → SecarchCapability.Principal
  | .toolCall caller _ => caller
  | .attach _ => agentPrincipal

/-- 事件类别投影：工具调用是「使用权限」，注册钩子点是「其它」。 -/
def capKind : Event → SecarchCapability.EventKind
  | .toolCall _ _ => .use
  | .attach _ => .other

/-- 事件声明的权限使用集合。 -/
def capUsed : Event → List SecarchCapability.Capability
  | .toolCall _ op => [ToolOp.requiredCap op]
  | .attach _ => []

/-- 事件不授予、不吊销、不派生任何权限。 -/
def capGranted : Event → List SecarchCapability.Capability := fun _ => []

/-- 事件不产生派生关系。 -/
def capDerivedPair : Event → Option (SecarchCapability.Capability × SecarchCapability.Capability) :=
  fun _ => none

/-- 本模型的派生关系：派生只能衰减（`NoStronger`）。 -/
def capDerivation (c parent : SecarchCapability.Capability) : Prop :=
  SecarchCapability.NoStronger c parent

/-- agent 插件运行时的 capability 机制投影（与 hook 投影共享 `State` / `Event`）。 -/
abbrev capMechanism : SecarchCapability.Mechanism where
  State := State
  Event := Event
  init := init
  step := Step
  caps := fun s p => s.held p
  honored := fun s p => s.held p
  actor := capActor
  target := fun _ => 0
  kind := capKind
  usedCaps := capUsed
  grantedCaps := capGranted
  derivedPair := capDerivedPair
  derivedLog := fun s => s.derivedLog
  derivation := capDerivation

/-! ## hook 机制契约证明 -/

/-- hook 投影满足 `SecarchHook.MechanismCorrect`（对严格基线配置）。 -/
theorem hookMechanismCorrect :
    SecarchHook.MechanismCorrect hookMechanism strictHookConfig where
  registry_mono := by
    intro s e s' hstep p hp
    rcases hstep with ⟨hraw, _⟩
    cases e with
    | toolCall caller op =>
        cases hraw
        simpa [hookMechanism] using hp
    | attach q =>
        cases hraw
        simpa [hookMechanism] using List.mem_cons_of_mem q hp
  init_registers := by
    intro s hs p hp
    rw [hs]
    exact ofSurface_mem_mediatedHookPoints (by simpa [strictHookConfig] using hp)
  step_mediated := by
    intro s e s' eff hstep heff
    rcases hstep with ⟨_, hauth⟩
    cases e with
    | toolCall caller op =>
        have hEff : ToolOp.toEffect op = eff := by
          simpa [hookMechanism, hookEffect] using heff
        subst hEff
        constructor
        · show decide (toolHookPoint op ∈ s.registry) = true
          exact decide_eq_true hauth.1
        · show (if toolHookPoint op ∈ s.registry then SecarchHook.Decision.allow
                else SecarchHook.Decision.deny) = SecarchHook.Decision.allow
          exact if_pos hauth.1
    | attach q =>
        simp [hookEffect] at heff
  hook_reflects_registry := by
    intro s e eff heff
    cases e with
    | toolCall caller op =>
        have hEff : ToolOp.toEffect op = eff := by
          simpa [hookMechanism, hookEffect] using heff
        subst hEff
        show (decide (toolHookPoint op ∈ s.registry) = true ↔
          SecarchHook.HookPoint.ofSurface (SecarchHook.effectSurface (ToolOp.toEffect op))
            ∈ s.registry)
        constructor
        · intro h
          exact of_decide_eq_true h
        · intro h
          exact decide_eq_true h
    | attach q =>
        simp [hookEffect] at heff
  default_applies := by
    intro s e eff heff hnot
    cases e with
    | toolCall caller op =>
        have hEff : ToolOp.toEffect op = eff := by
          simpa [hookMechanism, hookEffect] using heff
        subst hEff
        have hdec : ¬ (toolHookPoint op ∈ s.registry) := hnot
        show (if toolHookPoint op ∈ s.registry then SecarchHook.Decision.allow
              else SecarchHook.Decision.deny) = strictHookConfig.defaultAction
        rw [if_neg hdec]
        rfl
    | attach q =>
        simp [hookEffect] at heff

/-! ## capability 机制契约证明 -/

/-- capability 投影满足 `SecarchCapability.MechanismCorrect`（对最小权限基线配置）。 -/
theorem capMechanismCorrect :
    SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig where
  init_caps := by
    intro s hs p
    rw [hs]
    rfl
  init_honored := by
    intro s hs p
    rw [hs]
    simp [capMechanism, minimalCapabilityConfig]
  honored_step := by
    intro s e s' hstep p
    simp [capMechanism, minimalCapabilityConfig]
  use_held := by
    intro s e s' hstep c hc
    rcases hstep with ⟨_, hauth⟩
    cases e with
    | toolCall caller op =>
        have hc' : c = ToolOp.requiredCap op := by
          simpa [capMechanism, capUsed] using hc
        subst hc'
        exact hauth.2
    | attach q =>
        cases hc
  caps_stable := by
    intro s e s' hstep hkind p
    rcases hstep with ⟨hraw, _⟩
    cases e with
    | toolCall caller op =>
        cases hraw
        rfl
    | attach q =>
        cases hraw
        rfl
  grant_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨_, _⟩
    cases e with
    | toolCall caller op => cases hkind
    | attach q => cases hkind
  revoke_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨_, _⟩
    cases e with
    | toolCall caller op => cases hkind
    | attach q => cases hkind
  derive_sound := by
    intro s e s' hstep hkind
    rcases hstep with ⟨_, _⟩
    cases e with
    | toolCall caller op => cases hkind
    | attach q => cases hkind
  derivedCap_witness := by
    intro e c h
    cases e with
    | toolCall caller op =>
        simp [SecarchCapability.Mechanism.derivedCap, capMechanism, capDerivedPair] at h
    | attach q =>
        simp [SecarchCapability.Mechanism.derivedCap, capMechanism, capDerivedPair] at h
  derivation_attenuates := by
    intro c parent h
    exact h
  derived_log_init := by
    intro s hs
    rw [hs]
    rfl
  derived_log_stable := by
    intro s e s' hstep hkind
    rcases hstep with ⟨hraw, _⟩
    cases e with
    | toolCall caller op =>
        cases hraw
        rfl
    | attach q =>
        cases hraw
        rfl

end SecarchAdapterAgentPlugin