import SecarchCore.Standard

/-!
# SecarchMediation.Interface — PEP/PDP 中介机制接口

本文件定义理论包 `secarch-mediation` 的机制接口（`packs/SPEC.md` §5.1）：

| 元件 | 含义 |
|------|------|
| `Mechanism` | 被建模的 PEP/PDP 中介机制：状态、事件、迁移关系、语义投影 |
| `Config` | 中介部署配置：PDP 规则表、默认拒绝开关、PEP 启用状态 |
| `MechanismCorrect` | 机制契约（不证，由适配器以 `mechanism` 前提登记）：决策与 PDP 一致、检查记账、执行受控、撤销推进 |
| `ConfigMatches` | 配置契约：默认拒绝、PEP 启用、初始状态规约 |

接口只规定语义投影与两条契约的**形状**，不规定内部表示，因此同一接口可被不同
PEP/PDP 实现（网关、代理、内核钩子）复用。

## 语义投影

- `request : Event → Option Request` —— 事件中"检查/执行类"事件携带的请求；
- `decision : State → Request → Decision` —— PEP 在当前状态对该请求的实际判定；
- `effect : Event → Option Effect` —— 事件所施加的真实访问效果（`none` 为管理事件）。

## 可信基础

`MechanismCorrect` 与 `ConfigMatches` 的差别：

- `MechanismCorrect` 描述机制实现内部保证（PEP 与 PDP 的连接是否正确），
  本包**不证明**它，要求适配器在条目 `premises` 中以 `binder := "hMech"`
  登记，`kind := .mechanism`；
- `ConfigMatches` 描述部署配置保证，在参考模型上可证（见 `Model.lean` 与
  `Companions.lean`）。

## 说明

接口保持 Type 0 单一宇宙，不引入类型类；`pdpPolicy` 允许为偏函数（无匹配
规则时返回 `none`），使"默认拒绝"策略有实际语义。
-/

namespace SecarchMediation

/-- 主体标识（以自然数编码，避免引入字符串相等性的额外假设）。 -/
abbrev Subject := Nat

/-- 动作/资源标识（抽象编码）。 -/
abbrev Action := Nat

/-- 一次访问请求：主体对某动作发起访问。 -/
structure Request where
  /-- 发起访问的主体。 -/
  subject : Subject
  /-- 被访问的动作/资源。 -/
  action : Action
  deriving DecidableEq, Repr

/-- 一次真实访问效果（effect）：对某请求的实际执行。 -/
structure Effect where
  /-- 被执行的请求。 -/
  req : Request
  deriving DecidableEq, Repr

/-- 授权判定。 -/
inductive Decision where
  /-- 允许。 -/
  | allow
  /-- 拒绝。 -/
  | deny
  deriving DecidableEq, Repr

/-- PEP 检查记录：PDP 对某请求的判定及该判定依据的策略代数。 -/
structure CheckRecord where
  /-- 被检查的请求。 -/
  req : Request
  /-- PDP 给出的判定。 -/
  dec : Decision
  /-- 做判定时的策略代数（用于撤销语义：代数变化后旧判定失效）。 -/
  gen : Nat
  deriving DecidableEq, Repr

/-- 效果执行记录：累计一条已执行的访问效果及其授权依据。 -/
structure EffectRecord where
  /-- 被执行的请求。 -/
  req : Request
  /-- PEP 在执行点实际采用的判定。 -/
  pepDec : Decision
  /-- PDP 在同一状态应给出的判定。 -/
  pdpDec : Decision
  /-- 决策所依据的策略代数。 -/
  checkGen : Nat
  /-- 执行发生时的策略代数。 -/
  useGen : Nat
  /-- 执行时 PEP 是否在位。 -/
  pepOn : Bool
  deriving DecidableEq, Repr

/-- 中介部署配置。 -/
structure Config where
  /-- PDP 规则表：请求到判定的偏函数；`none` 表示无匹配规则。 -/
  pdpPolicy : Request → Option Decision
  /-- 无匹配规则时是否默认拒绝。 -/
  defaultDeny : Bool
  /-- PEP 是否启用。 -/
  pepEnabled : Bool

/-- PDP 判定函数：撤销优先（主体被撤销则拒绝），其次规则表，最后默认拒绝兜底。 -/
def pdpDecide (cfg : Config) (revoked : List Subject) (r : Request) : Decision :=
  if r.subject ∈ revoked then .deny
  else
    match cfg.pdpPolicy r with
    | some d => d
    | none => if cfg.defaultDeny then .deny else .allow

/-- PEP/PDP 中介机制的抽象接口。 -/
structure Mechanism where
  /-- 机制状态。 -/
  State : Type
  /-- 机制可观测事件。 -/
  Event : Type
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 迁移关系：一步迁移允许非确定（每个中间状态都必须满足不变量）。 -/
  step : State → Event → State → Prop
  /-- 事件携带的访问请求（检查/执行事件为 `some`，管理事件为 `none`）。 -/
  request : Event → Option Request
  /-- PEP 在当前状态对请求的实际判定。 -/
  decision : State → Request → Decision
  /-- 事件施加的真实访问效果。 -/
  effect : Event → Option Effect
  /-- 当前策略代数（撤销/重配置时递增）。 -/
  gen : State → Nat
  /-- 当前被撤销的主体集合。 -/
  revoked : State → List Subject
  /-- PEP 当前是否在位。 -/
  pepOn : State → Bool
  /-- 当前有效凭据表（请求 × 签发代数）。 -/
  tokens : State → List (Request × Nat)
  /-- 检查历史（PDP 判定记录）。 -/
  checks : State → List CheckRecord
  /-- 已执行效果历史。 -/
  effects : State → List EffectRecord

/-- 机制契约（1/4）：PEP 的实际判定与 PDP 函数在同一状态上一致。 -/
def DecisionConsistent (M : Mechanism) (cfg : Config) : Prop :=
  ∀ (s : M.State) (r : Request), M.decision s r = pdpDecide cfg (M.revoked s) r

/-- 机制契约（2/4）：检查事件只记录判定与许可，不改动其它投影、不变更代数。 -/
def CheckStepSound (M : Mechanism) : Prop :=
  ∀ (s : M.State) (e : M.Event) (s' : M.State) (r : Request),
    M.step s e s' → M.request e = some r → M.effect e = none →
      M.checks s' = M.checks s ++ [{ req := r, dec := M.decision s r, gen := M.gen s }]
      ∧ M.tokens s' = (if M.decision s r = .allow then (r, M.gen s) :: M.tokens s else M.tokens s)
      ∧ M.gen s' = M.gen s
      ∧ M.revoked s' = M.revoked s
      ∧ M.pepOn s' = M.pepOn s
      ∧ M.effects s' = M.effects s

/-- 机制契约（3/4）：执行事件必须有同代许可、PEP 在位且判定为 allow，执行不移动代数。 -/
def EffectStepSound (M : Mechanism) (cfg : Config) : Prop :=
  ∀ (s : M.State) (e : M.Event) (s' : M.State) (ef : Effect),
    M.step s e s' → M.effect e = some ef →
      M.request e = some ef.req
      ∧ M.pepOn s = true
      ∧ (ef.req, M.gen s) ∈ M.tokens s
      ∧ M.decision s ef.req = .allow
      ∧ M.effects s' = M.effects s ++
          [{ req := ef.req
             pepDec := M.decision s ef.req
             pdpDec := pdpDecide cfg (M.revoked s) ef.req
             checkGen := M.gen s
             useGen := M.gen s
             pepOn := M.pepOn s }]
      ∧ M.gen s' = M.gen s
      ∧ M.revoked s' = M.revoked s
      ∧ M.pepOn s' = M.pepOn s
      ∧ M.checks s' = M.checks s
      ∧ M.tokens s' = M.tokens s

/-- 机制契约（4/4）：管理事件推进策略代数、清空旧凭据、只增不减地登记撤销。 -/
def AdminStepSound (M : Mechanism) : Prop :=
  ∀ (s : M.State) (e : M.Event) (s' : M.State),
    M.step s e s' → M.request e = none → M.effect e = none →
      M.gen s' = M.gen s + 1
      ∧ (∀ x : Subject, x ∈ M.revoked s → x ∈ M.revoked s')
      ∧ M.tokens s' = []
      ∧ M.checks s' = M.checks s
      ∧ M.effects s' = M.effects s
      ∧ M.pepOn s' = M.pepOn s

/-- 机制契约：PEP/PDP 中介机制正确性（适配器负责登记，本包不证）。 -/
def MechanismCorrect (M : Mechanism) (cfg : Config) : Prop :=
  DecisionConsistent M cfg ∧ CheckStepSound M ∧ EffectStepSound M cfg ∧ AdminStepSound M

/-- 配置契约：默认拒绝、PEP 启用、初始状态规约。 -/
def ConfigMatches (M : Mechanism) (cfg : Config) : Prop :=
  cfg.defaultDeny = true
  ∧ cfg.pepEnabled = true
  ∧ (∀ s : M.State, M.init s →
      M.gen s = 0
      ∧ M.revoked s = []
      ∧ M.tokens s = []
      ∧ M.checks s = []
      ∧ M.effects s = []
      ∧ M.pepOn s = cfg.pepEnabled)

/-! ### 契约分量投影（便于证明中取用） -/

theorem MechanismCorrect.decision {M : Mechanism} {cfg : Config}
    (h : MechanismCorrect M cfg) : DecisionConsistent M cfg := h.1

theorem MechanismCorrect.check {M : Mechanism} {cfg : Config}
    (h : MechanismCorrect M cfg) : CheckStepSound M := h.2.1

theorem MechanismCorrect.effect {M : Mechanism} {cfg : Config}
    (h : MechanismCorrect M cfg) : EffectStepSound M cfg := h.2.2.1

theorem MechanismCorrect.admin {M : Mechanism} {cfg : Config}
    (h : MechanismCorrect M cfg) : AdminStepSound M := h.2.2.2

theorem ConfigMatches.defaultDeny {M : Mechanism} {cfg : Config}
    (h : ConfigMatches M cfg) : cfg.defaultDeny = true := h.1

theorem ConfigMatches.pepEnabled {M : Mechanism} {cfg : Config}
    (h : ConfigMatches M cfg) : cfg.pepEnabled = true := h.2.1

theorem ConfigMatches.init {M : Mechanism} {cfg : Config}
    (h : ConfigMatches M cfg) : ∀ s : M.State, M.init s →
      M.gen s = 0
      ∧ M.revoked s = []
      ∧ M.tokens s = []
      ∧ M.checks s = []
      ∧ M.effects s = []
      ∧ M.pepOn s = cfg.pepEnabled := h.2.2

end SecarchMediation