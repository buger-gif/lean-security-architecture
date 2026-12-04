/-!
# SecarchCore.Standard — 定理包标准库 v1.3

本文件是「定理包格式 v1.3」的标准库：包清单、组件/配置/版本约束、条目元数据、
前提账本（premise ledger）的 Lean 结构体。

规范要求每个定理包**原样复制本文件**（`<PackName>/Standard.lean`），不得删除字段；
`scripts/check_packs.py` 会校验各包 Standard.lean 与模板逐字节一致（允许包名注释差异）。

v1.3 相对 v1.0 的增量（全部带默认值，向后兼容）：
- `PremiseKind` 增加 `primitiveAssumption`（密码学原语等基础假设，不证）；
- `Premise` 增加 `ifFalse`、`component`（前提失效后果、绑定组件）；
- `PremiseRef`（条目定理 binder → 前提 id 的映射）；
- `Entry` 增加 `premises`、`satisfiableBy`、`discriminates`、`threatModel`、`requires`；
- `PackMeta` 增加 `excludes`（模型外内容，渲染进证明书）。
-/

namespace SecarchCore

/-- 本模板实现的格式版本。包清单里也记一份，便于消费方判断兼容性。 -/
def formatVersion : String := "1.3"

/-- 包级清单。`id` 用 kebab-case，发布后不可复用。 -/
structure PackMeta where
  /-- 全局唯一的包 id，如 `secarch-core`、`secarch-isolation`。 -/
  id : String
  /-- 人类可读标题。 -/
  title : String
  /-- 语义化版本，`MAJOR.MINOR.PATCH`。 -/
  version : String
  /-- 包涵盖的架构领域 slug（见 references/theorem-taxonomy.md）。 -/
  categories : List String
  /-- 包内容许可（SPDX 标识优先）。 -/
  license : String
  /-- 维护者标识（团队名或公开项目名）。 -/
  maintainers : List String
  /-- 最近一次全包评审日期，ISO `YYYY-MM-DD`。 -/
  reviewedAt : String
  /-- 兼容的定理包格式版本。 -/
  formatVersion : String := "1.3"
  /-- 模型外内容（实现漏洞、供应链、人的操作等），渲染进证明书「范围与排除」节。 -/
  excludes : List String := []
  deriving Repr

/-- 把包清单和条目 id 拼成稳定的引用串：`<pack-id>@<version>#<entry-id>`。 -/
def PackMeta.cite (p : PackMeta) (entryId : String) : String :=
  s!"{p.id}@{p.version}#{entryId}"

/-- 定理包依赖的组件：开源标准/规范 + 上游仓库 + 精确版本/commit + 许可。 -/
structure Component where
  /-- 组件名，如 `runc`、`kubernetes`、`envoy`。 -/
  name : String
  /-- 遵循的开放标准/规范，如 `OCI Runtime Spec 1.1`。 -/
  spec : String
  /-- 上游仓库 URL（公开项目）。 -/
  upstream : String
  /-- 精确版本或版本区间起点。 -/
  version : String
  /-- 可选 commit（用于「证据绑定到某次构建」的场景）。 -/
  commit : String := ""
  /-- 组件许可（SPDX 标识）。 -/
  license : String
  deriving Repr

/-- 配置项标准：键、值、来源、观测命令、是否必需。 -/
structure ConfigItem where
  key : String
  value : String
  /-- 配置来源标准/路径（如 `PodSecurity admission configuration`）。 -/
  source : String
  /-- 可执行的观测命令（如 `kubectl get ... -o json`、`cat /proc/...`）。 -/
  check : String
  /-- 引用该包时此配置是否必须显式匹配。 -/
  required : Bool := true
  deriving Repr

/-- 版本约束的语义。 -/
inductive ConstraintKind where
  /-- 精确版本（或 commit）。 -/
  | pin
  /-- 版本区间 `[min, max]`。 -/
  | range
  /-- 只说明机制存在，不支撑性质成立；不得单独作为证据。 -/
  | gate
  /-- 相对某个基线版本的变化量（补丁/迁移）。 -/
  | delta
  deriving Repr, DecidableEq

/-- 组件版本约束。 -/
structure VersionConstraint where
  component : String
  kind : ConstraintKind
  /-- `pin` 的精确版本 / `delta` 的基线版本。 -/
  ref : String := ""
  /-- `range` 下界（含）。 -/
  min : String := ""
  /-- `range` 上界（含）。 -/
  max : String := ""
  /-- 说明：版本语义、为何需要该版本、低于该版本的降级行为。 -/
  note : String := ""
  deriving Repr

/-- 条目证明状态。 -/
inductive Status where
  /-- 机器检查 + 实现级证据（需 E3）。 -/
  | machineChecked
  /-- 机器检查，但证据是模型级（当前定理包默认状态）。 -/
  | modelChecked
  /-- 形式语义/元定理（迁移系统层面的结构性质，不直接主张系统安全）。 -/
  | formalSemantics
  /-- 形式化分析结果（非定理）。 -/
  | analysis
  /-- 提议中的条目。 -/
  | proposed
  /-- 部分证明（仅已证子集可引用）。 -/
  | partiallyProved
  /-- 无公开证明。 -/
  | noPublicProof
  deriving Repr, DecidableEq

/-- 只有 machineChecked 可以成为实现级 E3 证据候选。 -/
def Status.allowsE3 : Status → Bool
  | .machineChecked => true
  | _ => false

/-- 证据置信度。 -/
inductive Confidence where
  | verified
  | reported
  | inferred
  deriving Repr, DecidableEq

/-- 证据主体：实现级还是模型级。 -/
inductive EvidenceSubject where
  | implementation
  | model
  deriving Repr, DecidableEq

/-- 前提类别。 -/
inductive PremiseKind where
  /-- 模型参数：状态类型、事件类型、观察函数等，由消费者提供。 -/
  | parameter
  /-- 假设：不需要现实证据，但必须有 witness 证明可满足。 -/
  | hypothesis
  /-- 机制正确性：现实机制的行为落在抽象模型内（未证，适配器绑定）。 -/
  | mechanism
  /-- 配置匹配：配置快照满足模型前提。 -/
  | config
  /-- 版本适用：组件版本满足能力门槛。 -/
  | version
  /-- 代码/实现绑定：模型元素 ↔ 真实实现的对应关系。 -/
  | binding
  /-- 可信计算基（TCB）假设。 -/
  | tcb
  /-- 基础层假设（密码学原语不可攻破等）：不证、不要求实现证据。 -/
  | primitiveAssumption
  deriving Repr, DecidableEq

/-- 前提账本中的一条前提。 -/
structure Premise where
  /-- 前提 id，如 `A-IMPL-container-runtime`、`PARAM-state-type`。 -/
  id : String
  kind : PremiseKind
  /-- 前提的精确陈述（可证伪、可核对）。 -/
  statement : String
  /-- 负责人/团队（公开项目用团队名）。 -/
  owner : String
  /-- 证据等级 E0–E3 或说明；`primitiveAssumption` 可填「基础假设，不证」。 -/
  evidence : String
  /-- 有效期，ISO `YYYY-MM-DD`；空串表示长期有效（仍受复审周期约束）。 -/
  validUntil : String := ""
  /-- 前提失效会破坏的 invariant / entry id（引用闭合校验）。 -/
  ifFalse : List String := []
  /-- 前提绑定的组件（mechanism/binding/version 类通常需要）。 -/
  component : Option Component := none
  deriving Repr

/-- 条目定理 binder → 前提 id 的映射。 -/
structure PremiseRef where
  premiseId : String
  /-- 条目定理中的 binder 名（显式或 strict implicit）。 -/
  binder : String
  deriving Repr, DecidableEq

/-- 条目：一个定理的完整元数据。 -/
structure Entry where
  /-- 全局唯一条目 id（包内 kebab-case），如 `isolation.no-cross-write`。 -/
  id : String
  /-- Lean 常量全名，如 `SecarchIsolation.no_cross_write`。 -/
  theoremName : String
  /-- 层 slug（见 references/theorem-taxonomy.md）。 -/
  layer : String
  /-- 类别 slug。 -/
  category : String
  /-- 人类可读但精确的陈述（与定理类型一致，不允许模糊表述）。 -/
  statement : String
  status : Status
  confidence : Confidence
  /-- 证据主体；`machineChecked ⇒ implementation`，`modelChecked ⇒ model`。 -/
  evidenceSubject : Option EvidenceSubject := none
  /-- 关键假设 id 列表（可读摘要，权威来源是前提账本）。 -/
  assumptions : List String := []
  /-- TCB 边界说明。 -/
  tcb : List String := []
  components : List Component := []
  versions : List VersionConstraint := []
  configs : List ConfigItem := []
  /-- 前提映射：每个 assumption-like binder 都要登记。 -/
  premises : List PremiseRef := []
  /-- 非空虚 witness 的定理名（`∃` 形状，必须被审计）。 -/
  satisfiableBy : Option String := none
  /-- 区分力/反例定理名：放松策略或机制后结论不成立。 -/
  discriminates : List String := []
  /-- 威胁模型向量 id（场景包内对应 `Captured` 定理）。 -/
  threatModel : List String := []
  /-- 能力 id：对应适配器 `Compat` 表中的版本门槛。 -/
  requires : List String := []
  /-- 来源标准/规范 URL 或编号（公开信息）。 -/
  source : String := ""
  reviewedAt : String := ""
  deriving Repr

end SecarchCore