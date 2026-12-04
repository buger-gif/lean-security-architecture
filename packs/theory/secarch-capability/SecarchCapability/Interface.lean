import SecarchCore.Basic
import SecarchCore.Standard

/-!
# SecarchCapability.Interface — capability 机制抽象接口

本文件定义「能力（capability / 权限）」机制的抽象接口：机制状态、事件、投影，
以及把机制与配置绑定到安全定理所需的两个契约：

* `MechanismCorrect M cfg`：机制侧的契约（前提 `hMech`）。它约束的是**任何**
  满足 `step` 的状态转移与**任意**配置 `cfg` 都必然成立的结构性事实：
  初始显式权限来自配置、认可权限 = 显式权限 ++ 环境权限、受检查动作只使用
  被认可的权限、每次 `grant` / `revoke` / `derive` 只做它语义规定的事、
  派生关系是衰减的（`NoStronger`）、派生记录只由派生事件追加。
* `ConfigMatches M cfg`：配置侧的契约（前提 `hCfg`）。它约束配置与机制的一致性：
  初始权限在授权全域内、授权全域对派生关系封闭、环境权限为空、初始权限数
  不超过 `maxCaps`。

这里刻意**不**把授权检查塞进 `step`：`step` 只是机制的原始迁移关系，
`MechanismCorrect.use_held` 才是「受检查动作只使用被认可权限」的中介契约。
若把检查并入 `step`，安全定理就成了同义反复（见 `references/lean-patterns.md`）。

建模边界（详见 README「假设与限制」）：
* 权限是 `Principal` 维度上的一等对象，`Capability` 只有 `read/write/admin`
  三种强度与一个 `Nat` 资源维度；不建模细粒度对象属性。
* 「派生记录」`derivedLog` 是机制可插桩的 ghost 视图，用来证明派生历史不放大权限；
  它不是机制必须持久化的物理状态，而是契约要求机制可暴露的审计投影。
* `usedCaps` 是事件声明自己使用的权限集合，不是运行时实际触碰的资源；
  它把「动作执行时的权限检查」抽象成一个需要机制证明的契约点。
-/

namespace SecarchCapability

/-! ## 主体与权限 -/

/-- 主体（principal）在模型中用自然数表示，不建模身份认证与主体生命周期。 -/
abbrev Principal := Nat

/-- 权限（capability）：资源上的读 / 写 / 管理权限。 -/
inductive Capability where
  | read (resource : Nat)
  | write (resource : Nat)
  | admin (resource : Nat)
  deriving DecidableEq, Repr

namespace Capability

/-- 权限作用的资源编号。 -/
def resource : Capability → Nat
  | .read r => r
  | .write r => r
  | .admin r => r

/-- 权限强度：读 < 写 < 管理。 -/
def strength : Capability → Nat
  | .read _ => 1
  | .write _ => 2
  | .admin _ => 3

end Capability

/-- `NoStronger c parent`：`c` 不严格强于 `parent`（同一资源且强度不超过）。
这是「派生只能衰减、不能放大」的权限序。 -/
def NoStronger (c parent : Capability) : Prop :=
  c.resource = parent.resource ∧ c.strength ≤ parent.strength

theorem no_stronger_refl (c : Capability) : NoStronger c c :=
  ⟨rfl, Nat.le_refl c.strength⟩

theorem no_stronger_trans {a b c : Capability}
    (hab : NoStronger a b) (hbc : NoStronger b c) : NoStronger a c :=
  ⟨hab.1.trans hbc.1, Nat.le_trans hab.2 hbc.2⟩

/-- 事件类别。安全定理只关心「动作使用权限」「授权」「吊销」「派生」四类事件，
其余事件归为 `other`。 -/
inductive EventKind where
  | use
  | grant
  | revoke
  | derive
  | other
  deriving DecidableEq, Repr

/-! ## 机制接口 -/

/-- 机制（mechanism）抽象：一个带能力状态与授权事件的迁移系统，外加安全定理
所需的投影。所有投影都是**契约点**，由具体机制在 `MechanismCorrect` 中承诺其行为。 -/
structure Mechanism where
  /-- 机制状态类型。 -/
  State : Type
  /-- 机制事件类型。 -/
  Event : Type
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 原始迁移关系（不含「授权检查」；检查由 `MechanismCorrect.use_held` 约束）。 -/
  step : State → Event → State → Prop
  /-- `caps s p`：`p` 在状态 `s` 中**显式持有**的权限。 -/
  caps : State → Principal → List Capability
  /-- `honored s p`：机制在状态 `s` 中对主体 `p` 实际认可的权限集合
  （= 显式持有 ++ 环境/隐式授予）。 -/
  honored : State → Principal → List Capability
  /-- 事件的行为者（使用权限 / 派生权限的主体）。 -/
  actor : Event → Principal
  /-- 授权事件的目标主体（`grant` / `revoke` 的接收者）。 -/
  target : Event → Principal
  /-- 事件类别。 -/
  kind : Event → EventKind
  /-- 事件执行时声明使用的权限。 -/
  usedCaps : Event → List Capability
  /-- 授权事件授予的权限。 -/
  grantedCaps : Event → List Capability
  /-- 派生事件产生的（子权限, 父权限）对；非派生事件为 `none`。 -/
  derivedPair : Event → Option (Capability × Capability)
  /-- 派生记录的 ghost 视图：状态中可审计的派生历史。 -/
  derivedLog : State → List (Capability × Capability)
  /-- 派生关系：子权限可由父权限（在衰减前提下）派生。 -/
  derivation : Capability → Capability → Prop

namespace Mechanism

/-- 派生事件产生的新权限（若有）。 -/
def derivedCap (M : Mechanism) (e : M.Event) : Option Capability :=
  (M.derivedPair e).map (fun pr => pr.1)

end Mechanism

/-! ## 配置接口 -/

/-- 能力系统配置。 -/
structure Config where
  /-- 各主体的初始显式权限。 -/
  initialCaps : Principal → List Capability
  /-- 授权全域：机制**能够**授予 / 派生出的权限集合。 -/
  grantUniverse : List Capability
  /-- 授权策略：`grantPolicy by to c` 表示 `by` 允许把 `c` 授予 `to`。 -/
  grantPolicy : Principal → Principal → Capability → Prop
  /-- 环境（隐式 / 隐式 root）权限；不变量要求它为空。 -/
  ambientCaps : Principal → List Capability
  /-- 单个主体显式持有权限的数量上限。 -/
  maxCaps : Nat

/-! ## 契约 -/

/-- `MechanismCorrect M cfg`：机制侧契约（三前提中的 `hMech`）。

字段与条目定理的对应：
* `init_caps` / `init_honored` / `honored_step` —— 权限来源与认可权限的演化；
* `use_held` —— 受检查动作只使用被认可权限；
* `grant_sound` / `revoke_sound` / `derive_sound` —— 状态变化只由授权事件引起、
  且授权 / 吊销 / 派生只做语义规定的事；
* `derivation_attenuates` —— 派生关系不放大权限；
* `derived_log_init` / `derived_log_stable` —— 派生记录只由派生事件追加。

注意 `MechanismCorrect` **不对**状态迁移的授权检查（`Authorized`）作要求：
它只要求 `step` 若发生，`usedCaps` 必须在认可权限内。检查是否真的执行、
是否存在绕过路径，属于具体机制实现，需要单独证明（见 README known limits）。
-/
structure MechanismCorrect (M : Mechanism) (cfg : Config) : Prop where
  /-- 初始显式权限等于配置的初始权限。 -/
  init_caps : ∀ s, M.init s → ∀ p, M.caps s p = cfg.initialCaps p
  /-- 初始认可权限 = 初始显式权限 ++ 环境权限。 -/
  init_honored : ∀ s, M.init s → ∀ p,
      M.honored s p = M.caps s p ++ cfg.ambientCaps p
  /-- 每次迁移后，认可权限 = 显式权限 ++ 环境权限。 -/
  honored_step : ∀ s e s', M.step s e s' → ∀ p,
      M.honored s' p = M.caps s' p ++ cfg.ambientCaps p
  /-- 受检查动作使用的权限必须被行为者认可。 -/
  use_held : ∀ s e s', M.step s e s' →
      ∀ c, c ∈ M.usedCaps e → c ∈ M.honored s (M.actor e)
  /-- `use` / `other` 事件不改变任何主体的显式权限。 -/
  caps_stable : ∀ s e s', M.step s e s' → (M.kind e = .use ∨ M.kind e = .other) →
      ∀ p, M.caps s p = M.caps s' p
  /-- `grant` 只把授权全域内的权限追加到目标主体，其余主体不变。 -/
  grant_sound : ∀ s e s', M.step s e s' → M.kind e = .grant →
      (∀ p, p ≠ M.target e → M.caps s p = M.caps s' p) ∧
      (∀ c, c ∈ M.grantedCaps e → c ∈ cfg.grantUniverse) ∧
      (∀ c, c ∈ M.caps s' (M.target e) →
          c ∈ M.caps s (M.target e) ∨ c ∈ M.grantedCaps e)
  /-- `revoke` 只从目标主体移除权限，其余主体不变。 -/
  revoke_sound : ∀ s e s', M.step s e s' → M.kind e = .revoke →
      (∀ p, p ≠ M.target e → M.caps s p = M.caps s' p) ∧
      (∀ c, c ∈ M.caps s' (M.target e) → c ∈ M.caps s (M.target e))
  /-- `derive` 只给行为者追加一个派生权限，该权限经派生关系来自一个被持有的父权限；
  派生记录只追加这一对。 -/
  derive_sound : ∀ s e s', M.step s e s' → M.kind e = .derive →
      (∀ p, p ≠ M.actor e → M.caps s p = M.caps s' p) ∧
      (∀ c, c ∈ M.caps s' (M.actor e) →
          c ∈ M.caps s (M.actor e) ∨ M.derivedCap e = some c) ∧
      (∀ c parent, M.derivedPair e = some (c, parent) →
          M.derivation c parent ∧ parent ∈ M.caps s (M.actor e)) ∧
      (∀ pr, pr ∈ M.derivedLog s' →
          pr ∈ M.derivedLog s ∨ M.derivedPair e = some pr)
  /-- 派生事件报告的子权限必来自某个已记录的（子权限, 父权限）对：
  派生不是「凭空出现」的权限。 -/
  derivedCap_witness : ∀ (e : M.Event) (c : Capability), M.derivedCap e = some c →
      ∃ parent, M.derivedPair e = some (c, parent)
  /-- 派生关系不放大权限。 -/
  derivation_attenuates : ∀ c parent, M.derivation c parent → NoStronger c parent
  /-- 初始派生记录为空。 -/
  derived_log_init : ∀ s, M.init s → M.derivedLog s = []
  /-- 非派生事件不改变派生记录。 -/
  derived_log_stable : ∀ s e s', M.step s e s' → M.kind e ≠ .derive →
      M.derivedLog s' = M.derivedLog s

/-- `ConfigMatches M cfg`：配置侧契约（三前提中的 `hCfg`）。 -/
structure ConfigMatches (M : Mechanism) (cfg : Config) : Prop where
  /-- 初始权限都在授权全域内。 -/
  initial_in_universe : ∀ p c, c ∈ cfg.initialCaps p → c ∈ cfg.grantUniverse
  /-- 授权全域对派生关系封闭（派生结果不逃逸出全域）。 -/
  universe_derivation_closed : ∀ c parent, M.derivation c parent →
      parent ∈ cfg.grantUniverse → c ∈ cfg.grantUniverse
  /-- 不存在环境（隐式）权限。 -/
  no_ambient : ∀ p, cfg.ambientCaps p = []
  /-- 初始权限数量不超过 `maxCaps`。 -/
  maxCaps_bounds_initial : ∀ p, (cfg.initialCaps p).length ≤ cfg.maxCaps

end SecarchCapability