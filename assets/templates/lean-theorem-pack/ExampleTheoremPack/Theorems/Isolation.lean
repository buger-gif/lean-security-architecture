/-!
# ExampleTheoremPack.Theorems.Isolation — 示例层：访问控制与隔离

这一层演示「定理包里的定理长什么样」，并演示 v1.3 的伴随定理：

* 定理陈述只依赖 Lean 核心库，不引入 Mathlib，保证 `lake build` 轻量；
* 每条定理的 `Entry`（见 `../Pack.lean`）记录状态、置信度、假设、前提映射、
  依赖组件版本与配置；
* 每条安全性质都配两类伴随定理（P2 门禁）：`..._satisfiable`（非空虚 witness，
  `∃` 形状）与 `..._fails`（放松语义后的反例，`discriminates`）；
* 命名遵循 `<包命名空间>.<层>.<性质名>`，性质名用 snake_case，
  条目 id 用 `<层>.<主题>.<slug>`。

把本文件替换成你的层（如 `Theorems/Namespace.lean`、`Theorems/Crypto.lean`），
并在 `Audit.lean` 中为每条定理补 `#print axioms`。
-/

namespace ExampleTheoremPack.Theorems.Isolation

/-- 最简策略模型：授权边（主体, 资源）的有限集合。真实包应换成你的配置/状态
语义（如 `PodSpec`、`NetworkPolicy`、`BucketPolicy`），并给出到实现的解释。 -/
abbrev Policy := List (String × String)

/-- 判定：访问被允许当且仅当策略中存在该授权边。 -/
def CanAccess (policy : Policy) (subject resource : String) : Prop :=
  (subject, resource) ∈ policy

/-- 前提示例（mechanism 类）：判定只读当前策略快照，不存在缓存或旁路路径。

这是「撤销生效」类定理的标准前提：评审卡要写清它为什么可能失效（缓存、连接
复用、策略加载延迟），并在 `Pack.lean` 的前提账本里给出 owner、证据、失效后果。
本模板把它写成可检查的命题；真实包应把缓存/旁路建成显式状态，使该前提非平凡。 -/
def JudgementReadsSnapshot (policy : Policy) : Prop :=
  ∀ subject resource, CanAccess policy subject resource → (subject, resource) ∈ policy

/-- 默认拒绝：空策略不允许任何访问。`hEmpty` 把“未配置策略”显式建成前提，
对应 `Pack.lean` 的前提账本 `A-EXAMPLE-3`。 -/
theorem default_deny (policy : Policy) (hEmpty : policy = [])
    (subject resource : String) :
    ¬ CanAccess policy subject resource := by
  rw [hEmpty]
  simp [CanAccess]

/-- 非空虚（satisfiableBy）：默认拒绝不是空虚命题——确实存在被拒绝的访问。 -/
theorem default_deny_satisfiable :
    ∃ (policy : Policy) (subject resource : String),
      ¬ CanAccess policy subject resource :=
  ⟨[], "alice", "doc", default_deny [] rfl "alice" "doc"⟩

/-- 区分力（discriminates）：把「默认拒绝」放松成「空策略 + admin 例外」后，
原结论不再成立；这个反例证明结论依赖『无隐式放行』这一语义选择。 -/
def CanAccessLax (policy : Policy) (subject resource : String) : Prop :=
  (subject, resource) ∈ policy ∨ subject = "admin"

theorem lax_default_deny_fails :
    ¬ (∀ subject resource : String, ¬ CanAccessLax [] subject resource) := by
  intro h
  exact h "admin" "doc" (Or.inr rfl)

/-- 机制反例模型：判定额外读取一份缓存。 -/
def CanAccessCached (policy cache : Policy) (subject resource : String) : Prop :=
  (subject, resource) ∈ policy ∨ (subject, resource) ∈ cache

/-- 机制必要性：只要存在缓存，删除授权边不再保证拒绝；因此 `revocation_sound`
依赖 `JudgementReadsSnapshot`。 -/
theorem mechanism_required :
    ∃ (cache : Policy) (subject resource : String),
      (subject, resource) ∉ ([] : Policy) ∧
        CanAccessCached [] cache subject resource :=
  ⟨[("alice", "doc")], "alice", "doc", by simp, Or.inr (by simp)⟩

/-- 配置反例模型：部署开关 `defaultAllow` 打开时，空策略也放行。 -/
def CanAccessWithDefaultAllow (defaultAllow : Bool) (policy : Policy)
    (subject resource : String) : Prop :=
  CanAccess policy subject resource ∨ defaultAllow = true

/-- 配置必要性：默认放行开关打开时，空策略不再默认拒绝。 -/
theorem config_required :
    ∃ (policy : Policy) (subject resource : String),
      ¬ CanAccess policy subject resource ∧
        CanAccessWithDefaultAllow true policy subject resource :=
  ⟨[], "alice", "doc", default_deny [] rfl "alice" "doc", Or.inr rfl⟩

/-- 封闭世界：允许即存在显式授权边，不存在隐式放行。 -/
theorem closed_world (policy : Policy) (subject resource : String)
    (h : CanAccess policy subject resource) :
    (subject, resource) ∈ policy := by
  simpa [CanAccess] using h

/-- 撤销完备：删除授权边后，对应访问立即被拒。`hPolicy` 是显式前提（binder 名
固定为 `hPolicy` 时可直接对应 `PremiseRef`），对应 `Pack.lean` 的前提账本
`A-EXAMPLE-2`；没有它，缓存/旁路会让结论不成立。 -/
theorem revocation_sound (policy : Policy) (subject resource : String)
    (hPolicy : JudgementReadsSnapshot policy)
    (h : (subject, resource) ∉ policy) :
    ¬ CanAccess policy subject resource := by
  exact fun hAccess => h (hPolicy subject resource hAccess)

end ExampleTheoremPack.Theorems.Isolation