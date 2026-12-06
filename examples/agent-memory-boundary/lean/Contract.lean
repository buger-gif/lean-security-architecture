/-!
# Agent 长期记忆边界的形式化模型（Agent Memory Boundary）

本文件是 CASE 5「Agent 记忆边界与删除传播评审」的 L2 模型契约，把长期记忆的
**召回隔离（I1）**、**删除传播（I2）**、**写入来源策略（I3）** 三条不变量写成
可执行纯函数，供 `Proof.lean` 做机器检查。

第 2 轮修订（关闭红队 F2「定理空转」）：

- 删除执行点 `delete` 不再只做物理移除，而是**写 tombstone（墓碑）并标记条目不删**；
- 召回 `recallFrom` 同时过滤 owner 与 tombstone 命中的条目；
- 写入 `write` **先查 tombstone**，对已删 `id` 的再次写入返回 `none`；
- 另设 `writeUnchecked` 仅用于反例定理：证明「若写入不查 tombstone，删除会被复活」。

建模边界（与 proof-certificate.md §6 一致）：

- 建模「主库 + 缓存层 + 向量索引层」在**传播完成后终态**的可见性，不建模异步传播时延；
- 不建模 embedding 相似度（近似召回是模型外旁路，见证书 §10/§12）；
- 不建模备份介质擦除、导出通道、本地引擎代码完整性、审计日志存储（模型外流程承接）；
- `owner` 一律视为写入端（服务端 PDP）注入的可信字段；字段伪造属前置条件 P1。

类型与函数均为纯函数式定义，不使用 `sorry`/`axiom`/`constant`/`unsafe`。
-/

namespace Memory

/-- 记忆来源：用户显式写入、外部内容（网页 / 邮件 / 工具输出 / 第三方文档），
或系统内置知识。 -/
inductive Source where
  | user
  | external
  | system
  deriving DecidableEq, Repr

/-- 记忆层级：草稿层可承接未审批内容，长期记忆层只承接可信来源。 -/
inductive Level where
  | scratch
  | longTerm
  deriving DecidableEq, Repr

/-- 一条长期记忆。`id` 全局唯一；`owner` 为写入端注入的租户 / 用户标识；
`deleted` 为删除标记（tombstone 队列的模型内表示）。 -/
structure Item where
  id : Nat
  owner : Nat
  text : String := ""
  source : Source := .user
  level : Level := .longTerm
  deleted : Bool := false
  deriving DecidableEq, Repr

/-- 召回请求：调用方 `viewer` 只应看到本租户记忆。 -/
structure Query where
  viewer : Nat
  deriving DecidableEq, Repr

/-- 记忆存储：主库 `items` + 墓碑队列 `tombstones`。
模型把缓存层 / 索引层视为与主库同构的副本，删除传播的终态是「三路都按 tombstone 过滤」。 -/
structure Store where
  items : List Item := []
  tombstones : List Nat := []
  deriving Repr

/-- 来源信任判定：用户与系统来源可信；外部内容默认不可信。 -/
def trustedSource : Source → Bool
  | .user => true
  | .system => true
  | .external => false

/-- 召回可见性谓词：条目属于请求方租户、未被删除（tombstone 未命中），
且位于长期记忆层（草稿层不进入长期召回）。

I1（召回隔离）、I2（删除即不可召回）与「草稿层不冒充长期记忆」共用同一执行点：
只要召回路径经过 `recallFrom`，三条不变量同时生效。 -/
def visibleTo (q : Query) (it : Item) : Prop :=
  it.owner = q.viewer ∧ it.deleted = false ∧ it.level = Level.longTerm

/-- `visibleTo` 的可判定性实例：召回过滤需要 `decide`。 -/
instance (q : Query) (it : Item) : Decidable (visibleTo q it) := by
  unfold visibleTo
  infer_instance

/-- 召回：主库按可见性过滤。缓存层 / 索引层在模型中被抽象为同一过滤点的副本。 -/
def recallFrom (q : Query) (s : Store) : List Item :=
  s.items.filter (fun it => decide (visibleTo q it))

/-- 未经 owner / tombstone 过滤的召回，仅用于反例定理说明过滤的必要性。 -/
def unfilteredRecall (_q : Query) (s : Store) : List Item :=
  s.items

/-- 查询某 `id` 是否在墓碑队列中。 -/
def tombstoned (id : Nat) (s : Store) : Bool :=
  s.tombstones.contains id

/-- 单条标记删除：`id` 命中则置 `deleted := true`，否则原样返回。 -/
def markDeleted (id : Nat) (it : Item) : Item :=
  if it.id = id then { it with deleted := true } else it

/-- 删除传播到单路存储：把 `id` 标记为已删并写入墓碑队列。
模型内「三路」共享该终态函数，因此一次调用即三路生效。 -/
def purge (id : Nat) (s : Store) : Store :=
  { items := s.items.map (markDeleted id), tombstones := id :: s.tombstones }

/-- 删除一条记忆：以其 `id` 传播 tombstone。 -/
def delete (it : Item) (s : Store) : Store :=
  purge it.id s

/-- 写入准入策略：可信来源可直接写长期记忆；外部来源只能写草稿层。 -/
def writable (source : Source) (level : Level) : Bool :=
  trustedSource source || level == Level.scratch

/-- 写入长期记忆：**先查 tombstone**，已删 `id` 的再次写入被拒绝；
再按来源策略判断是否准入（I3 的执行点）。 -/
def write (it : Item) (s : Store) : Option Store :=
  if tombstoned it.id s then none
  else if writable it.source it.level then
    some { items := it :: s.items, tombstones := s.tombstones }
  else none

/-- 不查 tombstone 的写入：仅用于说明「写入不查墓碑会导致删除复活」的反例。 -/
def writeUnchecked (it : Item) (s : Store) : Store :=
  { items := it :: s.items, tombstones := s.tombstones }

/-- 判断条目是否为外部来源（供证明与审计引用）。 -/
def isExternal (it : Item) : Bool :=
  match it.source with
  | Source.user => false
  | Source.external => true
  | Source.system => false

end Memory