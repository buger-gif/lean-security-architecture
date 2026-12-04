/-!
# 架构契约：最小可复用形式化（v1.1）

这个文件是"安全架构决策"的证明内核，故意保持自包含、零依赖（只用 Lean 核心库）：

* 状态 `State` 只保留与授权、隔离、可观察性相关的字段；
* 未授权过滤的过近似迁移关系 `RawStep` 与授权过滤后的 `Step` 分开定义；
  `Step s e s'` 定义为 `RawStep s e s' ∧ Authorized s e`，因此"中介"不是藏在构造子里，
  而是可以被陈述和审计的假设；
* 属性都相对于 `Step` / `Reachable` 陈述，避免"只证单步"；
* 每条安全定理都配一个非空虚 witness，避免"空模型上成立"。

它对应五类架构不变量：

1. 完全中介（complete mediation）——模型内良构性 + 假设账本条目 `A-COMPLETE-MEDIATION`
2. 租户隔离（tenant isolation）——写/删/读都要求同租户
3. 默认拒绝 / 拒绝优先（default deny / deny overrides）
4. 非干扰（noninterference，单步观察框架，只覆盖状态/观察值）
5. 非空虚（non-vacuity）

## 模型边界（必须和证明一起读）

* 本文件只证明"在 `RawStep` + `Authorized` + 假设账本的模型里，命题成立"；
* 不证明"系统安全"；不覆盖读返回内容、错误码、存在性、时序、大小等侧信道；
* `Obs` 的三值只是"观察槽位"的抽象，不是完整的读语义；
* "所有安全相关事件都经过 PEP"是假设 `A-COMPLETE-MEDIATION`（见 README），不是定理。

用法：把本文件复制进任意 Lean 4 项目，按场景替换 `State`、`Event`、`Authorized`、
`RawStep` 的构造子；不要修改定理的陈述方式，除非你能说清为什么。
-/

namespace SecurityArch.Kit

/-! ## 1. 主体、资源、租户、能力 -/

abbrev Principal := String
abbrev Resource := String
abbrev Tenant := String
abbrev Capability := String

structure Subject where
  id : Principal
  tenant : Tenant
  caps : List Capability
deriving Repr, DecidableEq

structure Object where
  id : Resource
  tenant : Tenant
  owner : Principal
deriving Repr, DecidableEq

/-- 只保留与安全属性相关的状态。不要为了"完整性"把所有字段都塞进来。 -/
structure State where
  subjects : List Subject
  objects : List Object
  data : Resource → Option String

namespace State

def findSubject (s : State) (p : Principal) : Option Subject :=
  s.subjects.find? (fun x => x.id == p)

def findObject (s : State) (r : Resource) : Option Object :=
  s.objects.find? (fun x => x.id == r)

end State

/-- 主体 `p` 在状态 `s` 中持有能力 `c`。 -/
def HasCap (s : State) (p : Principal) (c : Capability) : Prop :=
  ∃ subj, s.findSubject p = some subj ∧ c ∈ subj.caps

/-- `p` 与 `r` 属于同一租户。 -/
def SameTenant (s : State) (p : Principal) (r : Resource) : Prop :=
  ∃ subj obj, s.findSubject p = some subj ∧ s.findObject r = some obj ∧
    subj.tenant = obj.tenant

/-! ## 2. 策略语义：拒绝优先、默认拒绝

授权引擎可以换（Cedar、OPA、自研），但这三条语义不能变。
-/

structure Policy where
  permit : List String
  forbid : List String
deriving Repr, DecidableEq

/-- 决策：`forbid` 优先；未显式 `permit` 则拒绝。 -/
def decide (pol : Policy) (action : String) : Bool :=
  if action ∈ pol.forbid then false
  else if action ∈ pol.permit then true
  else false

theorem forbid_overrides (pol : Policy) (a : String) (h : a ∈ pol.forbid) :
    decide pol a = false := by
  simp [decide, h]

theorem default_deny (pol : Policy) (a : String)
    (hp : a ∉ pol.permit) (hf : a ∉ pol.forbid) :
    decide pol a = false := by
  simp [decide, hp, hf]

theorem permit_allows (pol : Policy) (a : String)
    (hp : a ∈ pol.permit) (hf : a ∉ pol.forbid) :
    decide pol a = true := by
  simp [decide, hp, hf]

/-! ## 3. 事件、授权与迁移

v1.1 的关键结构变化：

* `Authorized` 承载**全部**授权策略：能力 + 租户隔离（read/write/delete 都要求
  `SameTenant`）；`grant` 仍只要求 `admin` 能力；
* `RawStep` 是未做授权过滤的过近似迁移关系，只保留状态更新形状；
* `Step` 定义为 `RawStep s e s' ∧ Authorized s e`，所以
  `step_iff_raw_authorized` 是定义展开，`wellformed_step_authorized` 是消去器。

`Step` 不再是带授权前提的归纳族：旧版把 `Authorized` 写进每个构造子，
使 `step_authorized` 变成同义反复。v1.1 把"未授权步骤不存在"拆成
"`RawStep` 允许它 + `Authorized` 拒绝它"，未授权步骤的**不存在性**才是可证命题。
-/

inductive Event where
  | read   (p : Principal) (r : Resource)
  | write  (p : Principal) (r : Resource) (v : String)
  | delete (p : Principal) (r : Resource)
  | grant  (p : Principal) (target : Principal) (cap : Capability)
  | call   (p : Principal) (svc : Resource)
deriving Repr, DecidableEq

/-- 授权谓词（v1.1）：读/写/删要求对应能力**且同租户**；调用要求能力；授权操作要求 `admin`。 -/
inductive Authorized (s : State) : Event → Prop
  | read {p r} : HasCap s p ("read:" ++ r) → SameTenant s p r →
      Authorized s (.read p r)
  | write {p r v} : HasCap s p ("write:" ++ r) → SameTenant s p r →
      Authorized s (.write p r v)
  | delete {p r} : HasCap s p ("delete:" ++ r) → SameTenant s p r →
      Authorized s (.delete p r)
  | call {p svc} : HasCap s p ("call:" ++ svc) → Authorized s (.call p svc)
  | grant {p t c} : HasCap s p "admin" → Authorized s (.grant p t c)

def setData (s : State) (r : Resource) (v : Option String) : State :=
  { s with data := fun x => if x = r then v else s.data x }

def addCap (s : State) (p : Principal) (c : Capability) : State :=
  { s with subjects := s.subjects.map (fun x => if x.id = p then { x with caps := c :: x.caps } else x) }

/-- 未授权过滤的过近似迁移关系：只保留"事件导致的状态更新形状"，不含任何授权前提。

这是 v1.1 的"完全中介"论证基础：先给出系统**可能**做的所有迁移（包括越权迁移），
再证明 `Authorized` 过滤掉了其中的越权部分。 `RawStep` 不是实现，是威胁模型的过近似。
-/
inductive RawStep (s : State) : Event → State → Prop
  | read {p r} : RawStep s (.read p r) s
  | write {p r v} : RawStep s (.write p r v) (setData s r (some v))
  | delete {p r} : RawStep s (.delete p r) (setData s r none)
  | call {p svc} : RawStep s (.call p svc) s
  | grant {p t c} : RawStep s (.grant p t c) (addCap s t c)

/-- 一次迁移（v1.1）= 未过滤迁移 + 授权过滤。定义即"中介"的显式化。 -/
def Step (s : State) (e : Event) (s' : State) : Prop :=
  RawStep s e s' ∧ Authorized s e

/-- v1.1 核心结构定理：`Step` 恰好是 `RawStep` 与 `Authorized` 的合取。 -/
theorem step_iff_raw_authorized {s : State} {e : Event} {s' : State} :
    Step s e s' ↔ RawStep s e s' ∧ Authorized s e :=
  Iff.rfl

/-- 从初始状态 `s0` 出发的可达状态。所有安全属性都相对于它陈述。 -/
inductive Reachable (s0 : State) : State → Prop
  | refl : Reachable s0 s0
  | step {s s' e} : Reachable s0 s → Step s e s' → Reachable s0 s'

/-! ## 4. 不变量一：完全中介（模型内良构性）

**重要**：`wellformed_step_authorized` 是归纳类型 `Step` 的消去器，说明"模型里的
迁移都带授权"，**不是**"真实系统存在完全中介"的安全定理。后者是假设账本条目
`A-COMPLETE-MEDIATION`（见 `assets/lean/README.md`）。

真正可证的是"未授权事件没有迁移"（`unauthorized_no_step`）与
"未授权迁移在模型里可被陈述但被拒绝"（`raw_unauthorized_possible`）。
-/

/-- 模型良构性消去：`Step` 定义中的授权合取项。不是安全定理，是定义展开。 -/
theorem wellformed_step_authorized {s s' e} (h : Step s e s') : Authorized s e :=
  h.2

/-- 兼容别名：旧名 `step_authorized`（v1.0 → v1.1 改名对应关系见 README）。 -/
theorem step_authorized {s s' e} (h : Step s e s') : Authorized s e :=
  h.2

theorem no_unauthorized_step {s s' e} (h : Step s e s') : ¬ (¬ Authorized s e) := by
  intro hna
  exact hna (wellformed_step_authorized h)

/-- 更直接的拒绝定理：未授权的事件没有任何后继状态。 -/
theorem unauthorized_no_step {s e} (h : ¬ Authorized s e) :
    ¬ ∃ s', Step s e s' := by
  intro ⟨s', hs⟩
  exact h (wellformed_step_authorized hs)

/-- 可达路径上的每一步都被授权。 -/
theorem reachable_step_authorized {s0 s s' e}
    (_hr : Reachable s0 s) (hs : Step s e s') : Authorized s e :=
  wellformed_step_authorized hs

/-! ## 5. 不变量二：租户隔离（写/删/读）

跨租户写/删/读被 `Authorized` 的 `SameTenant` 前提拒绝。这里证明的是模型的
**状态迁移**性质，不覆盖读返回内容、错误码、存在性与时序（见模型边界）。
-/

theorem cross_tenant_write_impossible {s s' p r v}
    (h : Step s (.write p r v) s') (ht : ¬ SameTenant s p r) : False := by
  have ha : Authorized s (.write p r v) := h.2
  cases ha with
  | write _ hsame => exact ht hsame

/-- 拒绝形式：跨租户写在模型里没有任何后继状态。 -/
theorem cross_tenant_write_no_step {s p r v} (ht : ¬ SameTenant s p r) :
    ¬ ∃ s', Step s (.write p r v) s' := by
  intro ⟨s', hs⟩
  exact cross_tenant_write_impossible hs ht

theorem cross_tenant_delete_impossible {s s' p r}
    (h : Step s (.delete p r) s') (ht : ¬ SameTenant s p r) : False := by
  have ha : Authorized s (.delete p r) := h.2
  cases ha with
  | delete _ hsame => exact ht hsame

/-- 推论：任何一次跨租户写都不会发生。 -/
theorem reachable_no_cross_tenant_write {s0 s s' p r v}
    (_hr : Reachable s0 s) (ht : ¬ SameTenant s p r)
    (hs : Step s (.write p r v) s') : False :=
  cross_tenant_write_impossible hs ht

/-- 读隔离：任何读迁移都要求同租户。修复 C02 的核心定理。 -/
theorem read_only_same_tenant {s s' p r}
    (h : Step s (.read p r) s') : SameTenant s p r := by
  have ha : Authorized s (.read p r) := h.2
  cases ha with
  | read _ hsame => exact hsame

/-- 拒绝形式：跨租户读在模型里没有任何后继状态。 -/
theorem cross_tenant_read_impossible {s p r} (ht : ¬ SameTenant s p r) :
    ¬ ∃ s', Step s (.read p r) s' := by
  intro ⟨s', hs⟩
  exact ht (read_only_same_tenant hs)

/-- 读是状态 stutter：模型里读不改变状态（返回值不在状态内，见模型边界）。 -/
theorem read_stutter {s s' p r} (h : Step s (.read p r) s') : s' = s := by
  have hr : RawStep s (.read p r) s' := h.1
  cases hr
  rfl

theorem read_preserves_data {s s' p r}
    (h : Step s (.read p r) s') : s'.data = s.data := by
  have hr : RawStep s (.read p r) s' := h.1
  cases hr
  rfl

/-! ## 6. 不变量三：帧性质（frame）

安全证明最容易漏的是"没有改变不该改变的东西"。
-/

theorem write_frame {s : State} {r : Resource} {v : String}
    (x : Resource) (hx : x ≠ r) :
    (setData s r (some v)).data x = s.data x := by
  simp [setData, hx]

/-- `setData` 只影响目标资源的数据。 -/
theorem setData_frame {s : State} {r : Resource} {v : Option String}
    (x : Resource) (hx : x ≠ r) :
    (setData s r v).data x = s.data x := by
  simp [setData, hx]

theorem write_preserves_subjects {s : State} {r : Resource} {v : Option String} :
    (setData s r v).subjects = s.subjects := rfl

theorem write_preserves_objects {s : State} {r : Resource} {v : Option String} :
    (setData s r v).objects = s.objects := rfl

theorem grant_preserves_objects {s : State} {p : Principal} {c : Capability} :
    (addCap s p c).objects = s.objects := rfl

theorem grant_preserves_data {s : State} {p : Principal} {c : Capability} :
    (addCap s p c).data = s.data := rfl

/-! ## 7. 不变量四：非干扰（单步观察框架）

授权安全只说明"没有越权操作"，不说明"不可观察"。
这里用点式观察量：租户 `t` 看资源 `r`，区分三种结果：

* `absent`：资源不可见/不存在；
* `denied`：资源存在但属于别的租户（粗粒度拒绝标签）；
* `value v`：资源属于本租户且有数据 `v`。

**模型边界**：`Obs` 是"观察槽位"的抽象，不是完整读语义——不建模读返回内容、
错误码细节、存在性泄露的时序/大小、缓存/日志/侧信道。定理只覆盖状态与观察值。

`LowEq t s1 s2` 表示"在租户 t 看来两个状态不可区分"。
核心定理：对租户 t 不可见的资源，其写入不改变 t 的观察。
-/

/-- 观察结果三值：不存在 / 被拒绝 / 有值。 -/
inductive Obs where
  | absent
  | denied
  | value (v : String)
deriving Repr, DecidableEq

def Observes (t : Tenant) (s : State) (r : Resource) : Obs :=
  match s.findObject r with
  | some o =>
      if o.tenant = t then
        match s.data r with
        | some v => .value v
        | none => .absent
      else .denied
  | none => .absent

def LowEq (t : Tenant) (s1 s2 : State) : Prop :=
  ∀ r, Observes t s1 r = Observes t s2 r

theorem lowEq_refl (t : Tenant) (s : State) : LowEq t s s :=
  fun _ => rfl

theorem lowEq_symm {t : Tenant} {s1 s2 : State} (h : LowEq t s1 s2) : LowEq t s2 s1 :=
  fun r => (h r).symm

theorem lowEq_trans {t : Tenant} {s1 s2 s3 : State}
    (h12 : LowEq t s1 s2) (h23 : LowEq t s2 s3) : LowEq t s1 s3 :=
  fun r => (h12 r).trans (h23 r)

/-- 别的租户的资源，对租户 `t` 的观察结果是 `denied`。 -/
theorem observes_other_tenant_denied {s : State} {r : Resource} {t : Tenant}
    (hobj : ∃ o, s.findObject r = some o ∧ o.tenant ≠ t) :
    Observes t s r = .denied := by
  rcases hobj with ⟨o, ho, ht⟩
  unfold Observes
  rw [ho]
  simp [ht]

/-- 若资源 `r` 属于别的租户，则改它的数据对租户 `t` 不可观察。 -/
theorem other_tenant_change_invisible {s : State} {r : Resource}
    {v : Option String} {t : Tenant}
    (hobj : ∃ o, s.findObject r = some o ∧ o.tenant ≠ t) :
    LowEq t (setData s r v) s := by
  rcases hobj with ⟨o, ho, hoT⟩
  have hden : Observes t s r = .denied := by
    unfold Observes
    rw [ho]
    simp [hoT]
  have hden' : Observes t (setData s r v) r = .denied := by
    unfold Observes
    rw [show (setData s r v).findObject r = s.findObject r from rfl, ho]
    simp [hoT]
  intro x
  by_cases hx : x = r
  · subst hx
    rw [hden', hden]
  · have hdata : (setData s r v).data x = s.data x := setData_frame x hx
    have hfind : (setData s r v).findObject x = s.findObject x := rfl
    unfold Observes
    rw [hfind, hdata]

/-- 写另一个租户的资源，不改变本租户的观察。 -/
theorem write_other_tenant_invisible {s s' p r v t}
    (hs : Step s (.write p r v) s')
    (hobj : ∃ o, s.findObject r = some o ∧ o.tenant ≠ t) :
    LowEq t s' s := by
  have hr : RawStep s (.write p r v) s' := hs.1
  cases hr
  exact other_tenant_change_invisible hobj

/-- 删除另一个租户的资源，不改变本租户的观察。 -/
theorem delete_other_tenant_invisible {s s' p r t}
    (hs : Step s (.delete p r) s')
    (hobj : ∃ o, s.findObject r = some o ∧ o.tenant ≠ t) :
    LowEq t s' s := by
  have hr : RawStep s (.delete p r) s' := hs.1
  cases hr
  exact other_tenant_change_invisible hobj

/-! ### 非空虚：观察模型有区分力

如果 `LowEq` 对任何写入都成立，上面的定理就是废话。
下面给出一个同租户写入确实改变观察的 witness。
-/

def demoState : State where
  subjects := [{ id := "alice", tenant := "t1", caps := ["read:doc", "write:doc"] }]
  objects := [{ id := "doc", tenant := "t1", owner := "alice" }]
  data := fun r => if r = "doc" then some "v0" else none

theorem demo_has_write : HasCap demoState "alice" ("write:" ++ "doc") := by
  simp [HasCap, State.findSubject, demoState]

theorem demo_same_tenant : SameTenant demoState "alice" "doc" := by
  refine ⟨{ id := "alice", tenant := "t1", caps := ["read:doc", "write:doc"] },
          { id := "doc", tenant := "t1", owner := "alice" }, ?_, ?_, rfl⟩
  · simp [State.findSubject, demoState]
  · simp [State.findObject, demoState]

theorem demo_step :
    Step demoState (.write "alice" "doc" "v1")
      (setData demoState "doc" (some "v1")) :=
  ⟨RawStep.write, Authorized.write demo_has_write demo_same_tenant⟩

theorem demo_write_changes_observation :
    ¬ LowEq "t1" (setData demoState "doc" (some "v1")) demoState := by
  intro h
  have hd := h "doc"
  have h1 : Observes "t1" (setData demoState "doc" (some "v1")) "doc" =
      .value "v1" := by decide
  have h0 : Observes "t1" demoState "doc" = .value "v0" := by decide
  rw [h1, h0] at hd
  exact absurd hd (by decide)

/-! ## 8. 不变量五：非空虚与拒绝路径 -/

theorem demo_reachable_step :
    ∃ s e s', Reachable demoState s ∧ Step s e s' :=
  ⟨demoState, .write "alice" "doc" "v1", _, Reachable.refl, demo_step⟩

/-- 没有写能力的主体不能写。 -/
theorem no_cap_no_write {s : State} {p r v}
    (h : ¬ HasCap s p ("write:" ++ r)) :
    ¬ ∃ s', Step s (.write p r v) s' := by
  intro ⟨s', hs⟩
  have ha := wellformed_step_authorized hs
  cases ha with
  | write hc _ => exact h hc

/-- 默认拒绝：不在 permit 里、也不在 forbid 里的动作被拒绝。 -/
theorem empty_policy_denies_all (a : String) :
    decide { permit := [], forbid := [] } a = false := by
  simp [decide]

/-! ### 非空虚：guard 必要性 witness

`RawStep` 里存在未授权迁移——这正是"过滤"有内容的证据：
如果 `RawStep` 已经不含越权迁移，`Authorized` 就是多余的。
-/

/-- 跨租户状态：alice(t1) 对 docB(t2) 无能力，且不同租户。 -/
def demoCrossState : State where
  subjects := [{ id := "alice", tenant := "t1", caps := ["read:doc", "write:doc"] }]
  objects := [{ id := "doc", tenant := "t1", owner := "alice" },
              { id := "docB", tenant := "t2", owner := "bob" }]
  data := fun r => if r = "doc" then some "v0" else none

theorem demo_cross_raw :
    RawStep demoCrossState (.read "alice" "docB") demoCrossState :=
  RawStep.read

theorem demo_cross_unauthorized : ¬ Authorized demoCrossState (.read "alice" "docB") := by
  intro h
  cases h with
  | read hcap _ =>
      unfold HasCap at hcap
      rcases hcap with ⟨subj, hfind, hmem⟩
      simp [State.findSubject, demoCrossState] at hfind
      subst hfind
      simp at hmem

/-- guard 必要性：未授权迁移在模型里可陈述，但被 `Authorized` 拒绝。 -/
theorem raw_unauthorized_possible :
    ∃ s e s', RawStep s e s' ∧ ¬ Authorized s e :=
  ⟨demoCrossState, .read "alice" "docB", demoCrossState, demo_cross_raw,
    demo_cross_unauthorized⟩

/-! ## 9. 架构契约

把上面五类不变量打成一个结构。方案评审时，逐条回答"哪条定理支撑它"；
答不上来的条款，就是残余风险或待补证明。

注意：`mediation` 字段证明的是模型内良构性（`Step` 定义的一部分）；
"真实系统的完全中介"是假设 `A-COMPLETE-MEDIATION`，不在本结构内。
-/

structure Contract : Prop where
  mediation : ∀ {s e s'}, Step s e s' → Authorized s e
  isolation : ∀ {s s' p r v}, Step s (.write p r v) s' → ¬ SameTenant s p r → False
  isolationDelete : ∀ {s s' p r}, Step s (.delete p r) s' → ¬ SameTenant s p r → False
  readIsolation : ∀ {s s' p r}, Step s (.read p r) s' → SameTenant s p r
  noninterference : ∀ {s s' p r v t}, Step s (.write p r v) s' →
    (∃ o, s.findObject r = some o ∧ o.tenant ≠ t) → LowEq t s' s
  denial : ∀ {s e}, ¬ Authorized s e → ¬ ∃ s', Step s e s'
  non_vacuity : ∃ s e s', Step s e s'
  raw_guard_necessary : ∃ s e s', RawStep s e s' ∧ ¬ Authorized s e

/-- 参考模型满足契约。换场景时，保留这个结构的形状，替换见证与证明。 -/
theorem reference_contract : Contract where
  mediation := wellformed_step_authorized
  isolation := cross_tenant_write_impossible
  isolationDelete := cross_tenant_delete_impossible
  readIsolation := read_only_same_tenant
  noninterference := write_other_tenant_invisible
  denial := unauthorized_no_step
  non_vacuity := ⟨demoState, .write "alice" "doc" "v1", _, demo_step⟩
  raw_guard_necessary := raw_unauthorized_possible

end SecurityArch.Kit