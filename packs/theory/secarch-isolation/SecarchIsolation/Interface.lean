import SecarchCore.Standard
import SecarchCore.Basic
import SecarchCore.Threats

/-!
# SecarchIsolation.Interface — 隔离线的机制抽象接口

本文件定义隔离（isolation）线的公共语言：

* `Principal` / `Resource` / `Tenant`：主体、资源与租户标识；
* `Mechanism`：抽象隔离机制。除状态/事件/初态/迁移外，暴露隔离语义投影
  （事件主体、读/写目标、读授权/写授权/撤销目标、状态上的访问矩阵、
  租户函数、资源域、读/写策略）；
* `Config`：配置快照（租户映射、资源归属、共享面声明、策略表、资源域上界）；
* `MechanismCorrect`：机制语义契约（**不证**，由适配器登记为 `mechanism` 前提）；
* `ConfigMatches`：配置快照与机制投影的匹配（**可证**，适配器给出证明）。

## 契约的直观含义

`MechanismCorrect M cfg` 说的是：机制单步的**状态变化只来自事件声明的效果**，
且任何授权效果都落在策略允许范围内，策略本身只允许隔离一致的访问
（同租户，或配置声明的共享面且显式放行；写访问只允许同租户的非共享资源；
访问目标落在机制的有限资源域内）。

具体地：

1. `InitEmpty`：初始状态没有任何访问授权；
2. `ReadObservation` / `WriteObservation`：读/写事件要求主体对目标已有对应授权，
   且不改变访问矩阵（观察不产生权限）；
3. `GrantReadSound` / `GrantWriteSound`：授权事件要求策略允许，
   且访问矩阵的唯一变化就是加入「事件主体 × 事件目标」这一条授权；
4. `RevokeSound`：撤销事件只删除「事件主体 × 事件目标」这一条授权；
5. `InertStable`：没有声明任何效果的事件不改变访问矩阵；
6. `PolicySound`：策略/写策略只放行隔离一致的访问，且目标落在机制的有限资源域内。

`ConfigMatches M cfg` 只做投影与配置字段的等式/等价（适配器通常 `rfl` 可证）。
-/

namespace SecarchIsolation

/-- 主体：发起访问的实体（进程、用户、服务等）。 -/
structure Principal where
  /-- 主体标识；租户映射、策略表都以主体-资源二元组为索引。 -/
  id : Nat
  deriving DecidableEq, Repr

/-- 资源：被访问对象（文件、卷、键值、namespace 等）。 -/
structure Resource where
  /-- 资源标识。 -/
  id : Nat
  deriving DecidableEq, Repr

/-- 租户标识。隔离边界 = 「租户相等 / 不等」。 -/
abbrev Tenant := Nat

/-- 访问矩阵：主体 → 资源 → 是否授权。 -/
abbrev Matrix := Principal → Resource → Bool

/-- 在访问矩阵上加入一条授权 `(p, r)`；其余条目不变。 -/
def grantEntry (m : Matrix) (p : Principal) (r : Resource) : Matrix :=
  fun p' r' => if p' = p ∧ r' = r then true else m p' r'

/-- 在访问矩阵上删除一条授权 `(p, r)`；其余条目不变。 -/
def revokeEntry (m : Matrix) (p : Principal) (r : Resource) : Matrix :=
  fun p' r' => if p' = p ∧ r' = r then false else m p' r'

/-- 授权加入：新条目为真当且仅当旧条目为真或恰为目标条目。 -/
theorem grantEntry_true_iff (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) :
    grantEntry m p r p' r' = true ↔ m p' r' = true ∨ (p' = p ∧ r' = r) := by
  by_cases h : p' = p ∧ r' = r
  · rw [grantEntry, ite_eq_left h]
    exact ⟨fun _ => Or.inr h, fun _ => rfl⟩
  · rw [grantEntry, ite_eq_right h]
    exact ⟨fun hm => Or.inl hm, fun hm => hm.elim id fun hc => absurd hc h⟩

/-- 授权加入不删除旧条目。 -/
theorem grantEntry_mono (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) (h : m p' r' = true) :
    grantEntry m p r p' r' = true :=
  (grantEntry_true_iff m p r p' r').mpr (Or.inl h)

/-- 撤销只删除目标条目。 -/
theorem revokeEntry_true_iff (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) :
    revokeEntry m p r p' r' = true ↔ m p' r' = true ∧ ¬ (p' = p ∧ r' = r) := by
  by_cases h : p' = p ∧ r' = r
  · rw [revokeEntry, ite_eq_left h]
    exact ⟨fun hf => absurd hf (by simp), fun hm => absurd h hm.2⟩
  · rw [revokeEntry, ite_eq_right h]
    exact ⟨fun hm => ⟨hm, h⟩, fun hm => hm.1⟩

/-- 撤销保留的条目：撤销后的授权都来自撤销前的授权。 -/
theorem revokeEntry_sound (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) (h : revokeEntry m p r p' r' = true) :
    m p' r' = true :=
  (revokeEntry_true_iff m p r p' r').mp h |>.1

/-- 撤销不涉及其他主体时矩阵不变。 -/
theorem revokeEntry_of_ne (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) (h : p' ≠ p) :
    revokeEntry m p r p' r' = m p' r' := by
  rw [revokeEntry, ite_eq_right]
  intro hc
  exact h hc.1

/-- 授权加入不涉及其他主体时矩阵不变。 -/
theorem grantEntry_of_ne (m : Matrix) (p : Principal) (r : Resource)
    (p' : Principal) (r' : Resource) (h : p' ≠ p) :
    grantEntry m p r p' r' = m p' r' := by
  rw [grantEntry, ite_eq_right]
  intro hc
  exact h hc.1

/-- 抽象隔离机制。`State`/`Event` 由具体适配器实例化；
其余字段是隔离语义投影，定理只通过它们讨论机制行为。 -/
structure Mechanism where
  /-- 抽象状态。 -/
  State : Type
  /-- 抽象事件。 -/
  Event : Type
  /-- 初始状态谓词。 -/
  init : State → Prop
  /-- 单步迁移关系。 -/
  step : State → Event → State → Prop
  /-- 事件主体（隔离语义投影）。 -/
  actor : Event → Principal
  /-- 事件的读目标（`none` 表示该事件不是读事件）。 -/
  readTarget : Event → Option Resource
  /-- 事件的写目标（`none` 表示该事件不是写事件）。 -/
  writeTarget : Event → Option Resource
  /-- 事件的读授权目标（`none` 表示该事件不授权读）。 -/
  grantReadTarget : Event → Option Resource
  /-- 事件的写授权目标（`none` 表示该事件不授权写）。 -/
  grantWriteTarget : Event → Option Resource
  /-- 事件的撤销目标（`none` 表示该事件不撤销）。 -/
  revokeTarget : Event → Option Resource
  /-- 状态上的读访问矩阵。 -/
  readAccess : State → Matrix
  /-- 状态上的写访问矩阵。 -/
  writeAccess : State → Matrix
  /-- 主体 → 租户（机制的租户映射投影）。 -/
  principalTenant : Principal → Tenant
  /-- 资源 → 租户（机制的资源归属投影）。 -/
  resourceTenant : Resource → Tenant
  /-- 主体的有限资源域上界（白名单）；资源上界定理以它为准。 -/
  domain : Principal → List Resource
  /-- 读策略：机制认为哪些 (主体, 资源) 允许读。 -/
  policy : Principal → Resource → Bool
  /-- 写策略：机制认为哪些 (主体, 资源) 允许写。 -/
  writePolicy : Principal → Resource → Bool

/-- 配置快照：隔离边界的静态配置事实。 -/
structure Config where
  /-- 主体 → 租户。 -/
  tenantOf : Principal → Tenant
  /-- 资源 → 归属租户。 -/
  ownerOf : Resource → Tenant
  /-- 共享面声明：哪些资源允许跨租户只读。 -/
  shared : Resource → Bool
  /-- 共享面显式放行：跨租户读共享资源仍需逐条授权。 -/
  shareAllow : Principal → Resource → Bool
  /-- 读策略表（配置快照）。 -/
  allowRead : Principal → Resource → Bool
  /-- 写策略表（配置快照）。 -/
  allowWrite : Principal → Resource → Bool
  /-- 每个主体允许触达的有限资源域（资源上界）。 -/
  domain : Principal → List Resource

/-- 机制契约（**不证**）：机制行为落在抽象模型内。
适配器把它登记为 `PremiseKind.mechanism` 前提。 -/
def MechanismCorrect (M : Mechanism) (cfg : Config) : Prop :=
  -- 1) 初始状态没有任何访问授权
  (∀ s, M.init s → ∀ p r, M.readAccess s p r = false ∧ M.writeAccess s p r = false) ∧
  -- 2) 读事件：主体必须已有该资源的读授权，且事件不改变访问矩阵
  (∀ s e s' r, M.step s e s' → M.readTarget e = some r →
    M.readAccess s (M.actor e) r = true ∧
    (∀ p r', M.readAccess s' p r' = M.readAccess s p r') ∧
    (∀ p r', M.writeAccess s' p r' = M.writeAccess s p r')) ∧
  -- 3) 写事件：主体必须已有该资源的写授权，且事件不改变访问矩阵
  (∀ s e s' r, M.step s e s' → M.writeTarget e = some r →
    M.writeAccess s (M.actor e) r = true ∧
    (∀ p r', M.readAccess s' p r' = M.readAccess s p r') ∧
    (∀ p r', M.writeAccess s' p r' = M.writeAccess s p r')) ∧
  -- 4) 读授权事件：策略必须允许，且唯一变化是加入 (actor, r) 的读授权
  (∀ s e s' r, M.step s e s' → M.grantReadTarget e = some r →
    M.policy (M.actor e) r = true ∧
    (∀ p r', M.readAccess s' p r' = grantEntry (M.readAccess s) (M.actor e) r p r') ∧
    (∀ p r', M.writeAccess s' p r' = M.writeAccess s p r')) ∧
  -- 5) 写授权事件：策略必须允许，且唯一变化是加入 (actor, r) 的写授权
  (∀ s e s' r, M.step s e s' → M.grantWriteTarget e = some r →
    M.writePolicy (M.actor e) r = true ∧
    (∀ p r', M.writeAccess s' p r' = grantEntry (M.writeAccess s) (M.actor e) r p r') ∧
    (∀ p r', M.readAccess s' p r' = M.readAccess s p r')) ∧
  -- 6) 撤销事件：唯一变化是删除 (actor, r) 的读/写授权
  (∀ s e s' r, M.step s e s' → M.revokeTarget e = some r →
    (∀ p r', M.readAccess s' p r' = revokeEntry (M.readAccess s) (M.actor e) r p r') ∧
    (∀ p r', M.writeAccess s' p r' = revokeEntry (M.writeAccess s) (M.actor e) r p r')) ∧
  -- 7) 静默事件：没有声明任何效果的事件不改变访问矩阵
  (∀ s e s', M.step s e s' → M.readTarget e = none → M.writeTarget e = none →
    M.grantReadTarget e = none → M.grantWriteTarget e = none → M.revokeTarget e = none →
    (∀ p r, M.readAccess s' p r = M.readAccess s p r) ∧
    (∀ p r, M.writeAccess s' p r = M.writeAccess s p r)) ∧
  -- 8) 策略语义：策略只放行隔离一致的访问，且目标落在机制的有限资源域内
  (∀ p r, M.policy p r = true →
    (M.principalTenant p = M.resourceTenant r ∨
      (cfg.shared r = true ∧ cfg.shareAllow p r = true)) ∧
    r ∈ M.domain p) ∧
  (∀ p r, M.writePolicy p r = true →
    M.principalTenant p = M.resourceTenant r ∧ cfg.shared r = false ∧ r ∈ M.domain p)

/-- 配置匹配（**可证**）：配置快照与机制投影一致。适配器通常以 `rfl` 证明。 -/
def ConfigMatches (M : Mechanism) (cfg : Config) : Prop :=
  (∀ p, M.principalTenant p = cfg.tenantOf p) ∧
  (∀ r, M.resourceTenant r = cfg.ownerOf r) ∧
  (∀ p r, M.policy p r = cfg.allowRead p r) ∧
  (∀ p r, M.writePolicy p r = cfg.allowWrite p r) ∧
  (∀ p r, r ∈ M.domain p ↔ r ∈ cfg.domain p)

end SecarchIsolation