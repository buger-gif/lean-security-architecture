/-!
# ExampleTheoremPack.Standard — 定理包标准库 v1.3

本文件是「定理包格式 v1.3」的**自包含**标准库：包清单、组件/配置/版本约束、
条目元数据与前提账本（premise ledger）的 Lean 结构体。模板不依赖
`packs/core`，`lake build` 即可单独验证。

v1.3 相对 v1.0 的增量（全部带默认值，向后兼容）：

- `PremiseKind` 增加 `primitiveAssumption`（密码学原语等基础假设，不证）；
- `Premise` 增加 `ifFalse`（前提失效后果）与 `component`（绑定组件）；
- 新增 `PremiseRef`：条目定理 binder → 前提 id 的映射；
- `Entry` 增加 `premises`、`satisfiableBy`、`discriminates`、`threatModel`、
  `requires`；
- `PackMeta` 增加 `excludes`（模型外内容，渲染进证明书「范围与排除」节）。

两种使用形态（详见 README）：

1. **独立单包**：复制整个模板目录，`ExampleTheoremPack` 改名即可，元数据结构随包携带；
2. **`packs/` 内**：不要复制本文件，改为 `abbrev` 别名指向 `SecarchCore` 的
   `Standard.lean`（单一事实源），只保留包名/命名空间差异。

设计的两个原则不变：

1. **Lean 是唯一事实来源**：定理、证明、元数据、前提账本都在 Lean 里；
2. **引用上游组件用结构体而非散文**：组件、版本约束、配置项、前提都要能核对。
-/

namespace ExampleTheoremPack.Standard

/-- 本模板实现的格式版本。包清单里也记一份，便于消费方判断兼容性。 -/
def formatVersion : String := "1.3"

/-- 包级清单。`id` 用 kebab-case，发布后不可复用。 -/
structure PackMeta where
  /-- 全局唯一的包 id，如 `example-theorem-pack`。 -/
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
  deriving Repr, DecidableEq

/-- 把包清单和条目 id 拼成稳定引用串：`<pack-id>@<version>#<entry-id>`。 -/
def PackMeta.cite (p : PackMeta) (entryId : String) : String :=
  s!"{p.id}@{p.version}#{entryId}"

/-- 一个被引用的开源组件/规范。 -/
structure Component where
  /-- 组件名，如 `Linux kernel`、`OCI Runtime Spec`、`RFC 8446 (TLS 1.3)`。 -/
  name : String
  /-- 组件实现/遵循的开放标准或规范名；自研组件写 `internal`。 -/
  spec : String
  /-- 上游仓库或规范 URL。 -/
  upstream : String
  /-- 精确版本/tag，如 `v6.6.30`；规范类组件写规范版本。 -/
  version : String
  /-- 精确 commit（可选，但对内核/运行时建议填写）。 -/
  commit : String := ""
  /-- 组件许可，SPDX 标识优先。 -/
  license : String
  deriving Repr, DecidableEq

/-- 一条配置标准：定理成立所需的配置项及其可观测性。 -/
structure ConfigItem where
  /-- 配置键，如 `CONFIG_USER_NS`、`net.ipv4.ip_forward`、`values.podSecurityContext`。 -/
  key : String
  /-- 定理成立所要求的值。 -/
  value : String
  /-- 该键来自哪个配置标准/文件（Kconfig、sysctl、Helm values、OCI config…）。 -/
  source : String
  /-- 如何在本机观测到该值（命令或 API），用于引用前核对。 -/
  check : String
  /-- 是否为定理成立的必要条件；`false` 表示仅在特定场景需要。 -/
  required : Bool := true
  deriving Repr, DecidableEq

/-- 版本约束的四种语义：`pin` 锁定单点，`range` 覆盖闭区间，`gate` 表示机制自某
版本起存在（常配 `proposed` 状态），`delta` 表示已知行为变更把一条结论拆成两条。 -/
inductive ConstraintKind where
  | pin
  | range
  | gate
  | delta
  deriving Repr, DecidableEq

/-- 条目对单个组件的版本约束。字段语义与 `ConstraintKind` 对应。 -/
structure VersionConstraint where
  /-- 被约束的组件名，须与条目 `components` 中的 `name` 一致。 -/
  component : String
  kind : ConstraintKind
  /-- `pin`/`delta` 的精确版本或 commit。 -/
  ref : String := ""
  /-- `range` 的下界、`gate` 的起点。 -/
  min : String := ""
  /-- `range` 的上界。 -/
  max : String := ""
  /-- 约束的补充说明（为何在此版本区间成立）。 -/
  note : String := ""
  deriving Repr, DecidableEq

/-- 证据形态。`machineChecked` 要求对象是真实实现；其余等级见格式文档 §3。 -/
inductive Status where
  | machineChecked
  | modelChecked
  | formalSemantics
  | analysis
  | proposed
  | partiallyProved
  | noPublicProof
  deriving Repr, DecidableEq

/-- 证据可信度。`verified` 需非作者独立评审；`reported` 为自报；`inferred` 为推断。 -/
inductive Confidence where
  | verified
  | reported
  | inferred
  deriving Repr, DecidableEq

/-- 机器检查的对象：真实实现，还是抽象模型。`machineChecked` 必须对应
`implementation`，`modelChecked` 必须对应 `model`；这条区分防止把模型级证据
写成实现级结论。 -/
inductive EvidenceSubject where
  | implementation
  | model
  deriving Repr, DecidableEq

/-- 前提的八类来源。`mechanism`/`tcb`/`binding` 是「未证明的模型接口/信任假设」，
`primitiveAssumption` 是密码学原语等基础假设（不证、不要求实现证据）；
`config`/`version` 对应条目 `configs`/`versions`；`hypothesis` 需 witness；
`parameter` 由消费方提供。 -/
inductive PremiseKind where
  /-- 参数化前提：由消费方/适配器提供的类型或函数。 -/
  | parameter
  /-- 假设性前提：需要 witness 证明其可满足。 -/
  | hypothesis
  /-- 机制正确性前提：理论包与实现之间的转移假设（适配器登记、不证）。 -/
  | mechanism
  /-- 配置前提：具体配置值满足 `ConfigMatches`。 -/
  | config
  /-- 版本前提：组件版本在支持门槛内。 -/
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
  /-- 前提 id，如 `A-EXAMPLE-2`、`PARAM-state-type`。 -/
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

/-- 元数据的一条定理记录。`theoremName` 是 Lean 常量全名（含命名空间），
`Audit.lean` 用它做公理审计；`pack.cite` 用它生成引用串。 -/
structure Entry where
  /-- 条目 id：包内 kebab-case，全局唯一且发布后不复用，如 `isolation.no-cross-read`。 -/
  id : String
  /-- 定理的 Lean 常量全名，如 `ExampleTheoremPack.Theorems.Isolation.default_deny`。 -/
  theoremName : String
  /-- 机制层次 slug（见 references/theorem-taxonomy.md）。 -/
  layer : String
  /-- 架构分类 slug（见 references/theorem-taxonomy.md）。 -/
  category : String
  /-- 精确、可证伪的命题陈述（与定理类型一致）。 -/
  statement : String
  status : Status
  confidence : Confidence
  /-- 机器检查对象；`machineChecked`/`modelChecked` 条目应显式给出。 -/
  evidenceSubject : Option EvidenceSubject := none
  /-- 关键假设 id 列表（可读摘要，权威来源是前提账本）。 -/
  assumptions : List String := []
  /-- 可信基。 -/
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
  /-- 条目最近评审日期。 -/
  reviewedAt : String := ""
  deriving Repr

def PremiseKind.slug : PremiseKind → String
  | .parameter => "parameter"
  | .hypothesis => "hypothesis"
  | .mechanism => "mechanism"
  | .config => "config"
  | .version => "version"
  | .binding => "binding"
  | .tcb => "tcb"
  | .primitiveAssumption => "primitive-assumption"

def Status.slug : Status → String
  | .machineChecked => "machine-checked"
  | .modelChecked => "model-checked"
  | .formalSemantics => "formal-semantics"
  | .analysis => "analysis"
  | .proposed => "proposed"
  | .partiallyProved => "partial"
  | .noPublicProof => "no-public-proof"

def Confidence.slug : Confidence → String
  | .verified => "verified"
  | .reported => "reported"
  | .inferred => "inferred"

def EvidenceSubject.slug : EvidenceSubject → String
  | .implementation => "implementation"
  | .model => "model"

def ConstraintKind.slug : ConstraintKind → String
  | .pin => "pin"
  | .range => "range"
  | .gate => "gate"
  | .delta => "delta"

/-- 只允许 `machine-checked` 支撑 E3 结论；其余状态最高到 E2 或更低。 -/
def Status.allowsE3 : Status → Bool
  | .machineChecked => true
  | _ => false

end ExampleTheoremPack.Standard