# 定理包格式规范 v1.3（Lean 原生）

> 一句话：每个定理包是一个独立 Lake 工程，用 Lean 结构描述「底层机制、上游版本、配置、前提、证据等级」，使读者不必读证明正文就能审计一个包的可用性。
>
> 关联文档：[theorem-pack-guide.md](theorem-pack-guide.md)（使用与维护流程）、
> [theorem-pack-correctness.md](theorem-pack-correctness.md)（正确性语义、三前提、门禁 P0–P4、失配分类）、
> [theorem-pack-catalog.md](theorem-pack-catalog.md)（标准包目录与引用串）、
> [theorem-taxonomy.md](theorem-taxonomy.md)（分类登记）、
> [../packs/SPEC.md](../packs/SPEC.md)（packs/ 工程结构与写入边界）。

本规范描述**定理包的格式**；一个包在工程上是否可信，还取决于它是否通过 P0–P4 门禁、是否把三前提写清楚。格式合规 ≠ 证明有效。

本文件同时是 v1.0 的升级版：v1.0 的「单包 + 复制模板」形态仍然有效，v1.3 增加 `packs/` 统一布局、前提账本、版本门槛、锁文件和评审卡。版本历史见 `CHANGELOG.md`。

---

## 0 v1.3 增量与兼容（新增）

### 0.1 增量清单

| 增量 | 类型 | 所在结构 | 作用 | 默认值 | v1.0 包的表现 |
|------|------|----------|------|--------|----------------|
| `PremiseKind.primitiveAssumption` | 新构造子 | `Premise.kind` | 把密码学原语等「不证明、只登记」的基础假设单独标出，避免混进参数前提 | — | 无此构造子，密码学假设只能写在 `assumptions` 字符串里 |
| `Premise.ifFalse` | 字段 | `Premise` | 前提不成立时会破的条目/不变量清单，供 P1 闭合检查与 P3 审阅 | `[]` | 只写在 `evidence`/`assumptions` 文本里，不可机检 |
| `Premise.component` | 字段 | `Premise` | 机制前提归属于哪个上游组件，便于按组件追证据与版本 | `none` | 无 |
| `PremiseRef` | 新结构 | `Entry.premises` | 把定理 binder 显式映射到前提账本 | — | 无 |
| `Entry.premises` | 字段 | `Entry` | 列出该定理依赖的前提及 binder | `[]` | 只有 `assumptions` 字符串，签名与账本无法对齐 |
| `Entry.satisfiableBy` | 字段 | `Entry` | 可满足性 witness 定理全名 | `none` | 无 |
| `Entry.discriminates` | 字段 | `Entry` | 区分力反例定理全名列表 | `[]` | 无 |
| `Entry.threatModel` | 字段 | `Entry` | 场景条目覆盖的威胁向量 id | `[]` | 无 |
| `Entry.requires` | 字段 | `Entry` | 消费该条目需要的 `Compat` 能力 id | `[]` | 无 |
| `PackMeta.excludes` | 字段 | `PackMeta` | 模型外内容清单（机器可读） | `[]` | 只写在 README |

字段定义以 [../packs/core/SecarchCore/Standard.lean](../packs/core/SecarchCore/Standard.lean) 为唯一事实源，本节只给语义。

### 0.2 兼容规则

1. **默认值保证可读**：上表新字段全部有默认值，因此 v1.0 包可以被 v1.3 工具与消费者**读取**。读取成功不代表合规——P1–P3 要求的账本、witness、区分力对新字段有非空要求。
2. **只增不删**：`PackMeta`、`Entry` 的字段只增不删、不改名、不改变已有字段语义；破坏性变更升 major（见 §12）。
3. **合规定义**：一个包「格式合规」= `formatVersion` 为 `"1.3"` + `pack-meta.lock.json` 可重新生成且与提交版本一致 + P0/P1/P2 通过。P3/P4 是人工与消费方门禁，见 [theorem-pack-correctness.md](theorem-pack-correctness.md)。
4. **扩展字段**：新增扩展字段用 `x` 前缀（如 `xOwnerHint`），不得依赖其它包理解你的扩展；标准字段禁止逐包私有化。
5. **独立单包降级**：v1.0 独立单包不需要追 `packs/` 布局；但一旦进入 `packs/`，必须升到 v1.3 并使用别名（见 §2.3）。

### 0.3 实现校准（2026-12，17 包实测）

本节记录**规范文字与仓库实际实现**的差异，以 `packs/core/SecarchCore/Standard.lean`
为唯一字段事实源、以 `packs/scripts/check_packs.py` 为唯一门禁事实源。规范正文按
下列口径阅读：

| 项目 | 规范正文/历史写法 | 实测口径 |
|------|------------------|----------|
| Lake 工程文件 | 旧版示例写 `lakefile.lean` | 实际统一 `lakefile.toml`（TOML 内容，依赖声明同 §3）；本文树已改为实际名 |
| `pack-meta.lock.json` | §0.2 合规要求每个包都有 | 目前仅 `packs/core` 与 `packs/theory/secarch-isolation` 有；检查器在 lock 存在时做 P0.5 签名比对（`#dump_sig`），无 lock 的包跳过该步；**缺 lock 是发布前 TODO，不是 P0–P2 失败项** |
| `Entry.requires` | §3.7 写「P4 校验能力在 Compat.lean 存在」 | 截至 2026-12-04，多数包留空，`secarch-adapter-httpproxy` 与 `secarch-scenario-parser-differential` 已为部分条目填 `uri.*`/`nginx.*`/`servlet.*`/`go.*` 等能力 id（指向版本矩阵 §13 verified 行）；检查器只做 `^[a-z0-9]+(?:[.-][a-z0-9]+)+$` 形状校验，不做 Lean `#check`、也不做跨包解析。能力对应关系记在 `Compat.lean`/README，由消费方 P4 人工核对 |
| `reviews/<entry-id>.md` | §8 要求每个 modelChecked 条目一份 | `packs/` 内尚无 `reviews/` 目录；属 P3 发布前门禁，检查器不强制 |
| `Entry.layer` | §9/SPEC 枚举不含 `proxy`、`core` | 实际使用 `proxy`（canonicalization/httpproxy）与 `core`；以 [theorem-taxonomy.md](theorem-taxonomy.md) §3.1 受控词表为准 |
| `PremiseKind` 使用 | §3.6 按默认示例讲 mechanism/config/hypothesis | 原 17 个已落盘包实测（2026-12-04；新增 identity/audit 包未计入本分布，排除行注释与文档注释）：mechanism 24、version 20、config 16、hypothesis 15、tcb 10、primitiveAssumption 6、binding 1；`parameter` 未使用。`version`/`tcb` 是常用前提，评审时不要漏登记 |
| 适配器/场景条目形状 | 旧文举例像理论包一样三前提齐全 | 适配器只保留 `hMech`+`hCover`，config 由已证引理消去；场景用配置常量消费，见 §4.7 |
| `configs`/`versions` 字段 | §3.6/§3.7 描述为条目必填语义 | 理论包/部分场景条目未填（保留默认空）；配置快照主要在适配器 `ConfigMatches.lean` 与 README，条目级字段按需填 |

本轮同步后已实际执行：`python3 packs/scripts/check_packs.py --all --skip-build`
→ **19/19 PASS（168 条条目 / 1054 条定理，2026-12-05 全量口径）**；
`secarch-adapter-httpproxy`（9/108）与 `secarch-scenario-parser-differential`
（25/105）同日收口并通过 `--pack` 校验，二者的评审卡与 lock 仍属发布收尾项。

---

## 1 设计原则（v1.3 修订）

v1.0 的五条原则继续有效：

1. **Lean 是唯一事实源**：条目、前提、证据等级、版本约束都在 Lean 里声明；README 与评审卡只是渲染。
2. **上游绑定是结构，不是文字**：组件、版本、配置用 `Component`/`VersionConstraint`/`ConfigItem` 表达，不用自由文本描述。
3. **审计即验证**：`Audit.lean` 对所有公开定理执行 `#print axioms`，审计脚本重跑即验证。
4. **分类可扩展**：`category`/`layer` 受控词表 + 扩展登记，见 [theorem-taxonomy.md](theorem-taxonomy.md)。
5. **可组合、可引用**：包之间通过 Lake 依赖与引用串 `<id>@<version>#<entry-id>` 组合。

v1.3 增加两条：

- **元数据类型单一事实源**：`packs/` 内所有包的标准库类型定义只有一份，位于 `packs/core/SecarchCore/Standard.lean`；各包的 `Standard.lean` 只做别名导入。不要在各自的 `Standard.lean` 里复制结构体定义，否则字段漂移会让跨包引用悄悄失配。
- **三前提必须显式**：`MechanismCorrect`、`ConfigMatches`、`ThreatModelCovers` 必须作为定理参数出现，并在 `Entry.premises` 中映射到前提账本。只写注释、只写 `assumptions` 字符串的包视为 P1 未通过（见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §1、§4）。

---

## 2 包布局

v1.3 支持两种形态：`packs/` 内统一工程（推荐、标准发布形态）与独立单包（教学、单点复用）。两者使用同一套标准库字段。

### 2.1 packs/ 统一布局（v1.3 新增）

```text
packs/
├── SPEC.md                          # 工程结构与写入边界（包格式的落地规范）
├── README.md                        # packs/ 总览与验证命令
├── scripts/
│   ├── check_packs.py               # 包检查器（P0/P1/P2 形状 + 构建 + 审计）
│   ├── gen_pack_lock.py             # 生成/校验 pack-meta.lock.json
│   └── run_negative.py              # 负例回归
├── core/
│   ├── lakefile.toml
│   ├── lean-toolchain
│   ├── .gitignore
│   ├── Audit.lean
│   ├── README.md
│   └── SecarchCore/
│       ├── Standard.lean            # 元数据类型唯一事实源
│       ├── Compat.lean              # 版本门槛与能力
│       ├── Basic.lean
│       ├── Threats.lean
│       ├── Companions.lean
│       └── Pack.lean
├── theory/<pack-id>/                # 理论包
├── adapters/<pack-id>/              # 适配器包
└── scenarios/<pack-id>/             # 场景包
```

依赖方向：

```text
scenarios → adapters → theory → core
```

规则：

- 依赖只能向左，**禁止反向依赖**；适配器之间**不得互相依赖**（否则 `ConfigMatches` 的假设边界会被共享，无法单包审阅）。
- 每个包是独立 Lake 工程，有独立 `lean-toolchain`（`v4.36.0`）与 `lakefile.toml`；禁止依赖 Mathlib。
- 每个包必须有 `Audit.lean`，覆盖包内全部公开定理（含 witness 与区分力定理）。
- `packs/scripts/check_packs.py` 的 `--all` 自动发现 `core`、`theory/*`、`adapters/*`、`scenarios/*`，缺少 `lakefile.toml` 的目录跳过。

### 2.2 独立单包（v1.0 形态，保留）

```text
theorem-pack-<name>/
├── lakefile.toml
├── lean-toolchain
├── .gitignore
├── README.md
├── Audit.lean
├── <PackName>.lean                 # 根模块，import 下面所有模块
└── <PackName>/
    ├── Standard.lean               # 从模板复制并裁剪（自包含，不依赖 core）
    ├── Model.lean
    ├── Theorems.lean               # 可以按 line 拆成 Theorems/<Line>.lean
    └── Pack.lean                   # PackMeta + entries
```

独立单包的硬性要求（v1.3 更新）：

| 要求 | 说明 |
|------|------|
| Lean 版本 | `lean-toolchain` 固定为与模板一致的版本（当前 `v4.36.0`）；不得依赖 Mathlib |
| 标准库完整 | `Standard.lean` 必须包含所需字段；可以裁剪不需要的字段，但保留的字段名、类型、语义必须与 `packs/core` 一致 |
| 审计门 | `lake build` 通过；`Audit.lean` 覆盖全部公开定理；无 `sorry`/`admit`/自定义 `axiom` |
| 公理白名单 | 只允许 `propext`、`Classical.choice`、`Quot.sound` |
| 元数据完整 | `PackMeta` + 至少一条 `Entry`；条目引用的定理真实存在 |
| 免责声明 | README 声明包为单包发布，不是 `packs/` 家族成员，不参与双轨发布规则 |

### 2.3 Standard.lean 的两种形态（v1.3 关键变化）

**旧说明（v1.0，继续对独立单包有效）**：复制模板中的 `Standard.lean`，只保留包用到的结构，字段定义必须与上游一致。这条对**独立单包**仍然成立。

**packs/ 内推荐形态（v1.3）**：`core` 是元数据类型的唯一事实源，各包 `Standard.lean` 只做别名导入：

```lean
import SecarchCore.Standard

namespace SecarchIsolation

abbrev Standard := SecarchCore.Standard
abbrev FormatVersion := SecarchCore.Standard.formatVersion
abbrev PackMeta := SecarchCore.Standard.PackMeta
abbrev Component := SecarchCore.Standard.Component
abbrev ConfigItem := SecarchCore.Standard.ConfigItem
abbrev ConstraintKind := SecarchCore.Standard.ConstraintKind
abbrev VersionConstraint := SecarchCore.Standard.VersionConstraint
abbrev Status := SecarchCore.Standard.Status
abbrev Confidence := SecarchCore.Standard.Confidence
abbrev EvidenceSubject := SecarchCore.Standard.EvidenceSubject
abbrev PremiseKind := SecarchCore.Standard.PremiseKind
abbrev Premise := SecarchCore.Standard.Premise
abbrev PremiseRef := SecarchCore.Standard.PremiseRef
abbrev Entry := SecarchCore.Standard.Entry

end SecarchIsolation
```

规则：

1. `packs/` 内不允许在包内重新定义标准结构体、标准构造子或改变默认值。
2. 修改标准字段必须改 `core/SecarchCore/Standard.lean` 并升格式版本；各包通过别名自动获得，不需要逐个改。
3. 需要包内扩展时，在包自己的命名空间定义 `x` 前缀结构，并在文档中说明；不要修改 `Entry` 的既有字段语义。
4. `core` 自身就是事实源，**不需要**别名文件。
5. 检查器会把「`Standard.lean` 出现本地 `structure`/`inductive` 定义」视为格式违规。

> 注意：`packs/core/SecarchCore/Standard.lean` 文件头保留了 v1.0 的「原样复制本文件、逐字节一致」注释。该注释只适用于**独立单包复制**场景；`packs/` 内以 [../packs/SPEC.md](../packs/SPEC.md) §4 的别名规则为准。

### 2.4 包 id、Lean 包名与命名空间

- 包 id：kebab-case，带家族前缀（`secarch-`），如 `secarch-isolation`、`secarch-adapter-container`、`secarch-scenario-gateway-authn`。
- Lean 包名：PascalCase 且能反推 id，如 `SecarchIsolation`、`SecarchAdapterContainer`、`SecarchScenarioGatewayAuthn`。
- 模块树：根模块 `<PackName>.lean` import 包内模块；模块命名空间与目录同名。
- 条目 id：`<line>.<kebab>`，如 `isolation.no-cross-read`、`adapter-container.config-matches`、`scenario.gateway-authn.end-to-end`。
- 完整包清单见 [theorem-pack-catalog.md](theorem-pack-catalog.md)。

---

## 3 标准库（Standard.lean v1.3）

以下字段定义以 [../packs/core/SecarchCore/Standard.lean](../packs/core/SecarchCore/Standard.lean) 为准。独立单包复制时，保留的字段必须与之一致。

### 3.1 PackMeta

```lean
structure PackMeta where
  id : String
  title : String
  version : String
  categories : List String := []
  license : String := ""
  maintainers : List String := []
  reviewedAt : String := ""
  formatVersion : String := formatVersion
  excludes : List String := []
```

| 字段 | 语义 |
|------|------|
| `id` | 包 id，kebab-case，与目录名一致（`packs/theory/<id>`） |
| `version` | 语义化版本；引用串中的版本必须等于已发布 tag，不接受 `latest` |
| `categories` | 受控分类，必须已在 [theorem-taxonomy.md](theorem-taxonomy.md) 登记 |
| `maintainers` | 维护者标识（团队/角色），不写个人隐私信息 |
| `reviewedAt` | 最近一次语义评审日期（ISO `YYYY-MM-DD`）；超过 12 个月引用失效，见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §8 |
| `formatVersion` | 默认 `"1.3"`；独立单包保持其复制来源的版本 |
| `excludes` | 模型外内容，渲染进证明书的「范围与排除」节；P3 要求与评审卡一致 |

`PackMeta.cite` 生成引用串的前半段：

```lean
def PackMeta.cite (p : PackMeta) (entryId : String) : String :=
  s!"{p.id}@{p.version}#{entryId}"
```

### 3.2 Component

```lean
structure Component where
  name : String
  spec : String
  upstream : String
  version : String
  commit : String := ""
  license : String
```

`Component` 描述「证明依赖的上游机制」。`spec` 是规范/文档链接，`upstream` 是上游项目名，`version` 是**证明针对的版本**（不是运行版本；运行版本在引用记录里单独登记）。`commit` 可选，用于追溯快照。

### 3.3 ConfigItem

```lean
structure ConfigItem where
  key : String
  value : String
  source : String
  check : String
  required : Bool := true
```

`ConfigItem` 是「证明成立所假设的配置项」。`source` 写配置来源（发行版默认、部署清单等），`check` 是消费方可执行的核对方式（命令或检查项描述）。`required = true` 的项在 P4 引用时必须提供实际值。

### 3.4 VersionConstraint

```lean
inductive ConstraintKind where
  | pin | range | gate | delta

structure VersionConstraint where
  component : String
  kind : ConstraintKind
  ref : String := ""
  min : String := ""
  max : String := ""
  note : String := ""
```

四种 `kind` 的语义（v1.0 起沿用）：

| `kind` | 语义 | 典型写法 |
|--------|------|----------|
| `pin` | 精确匹配某版本 | 理论针对上游 v6.6 证明 |
| `range` | 版本区间 `[min, max]` | `min = "6.1"`, `max = "6.12"` |
| `gate` | 最低门槛（含），别名或特性门控写 `note` | `min = "5.8"`，`ref = "CONFIG_BPF_LSM"` |
| `delta` | 相对某版本的差异（补丁/向后移植） | `ref = "v6.1"`，`note = "backport X"` |

规则：

- `pin`/`gate` 必须能映射到公开上游版本号或特性名；不得写内部版本号。
- `gate` 的门槛必须来自公开文档，并在适配器 README 的版本表中给出 `source` 与核实状态（`draft` 行不得被 `modelChecked` 条目引用）。
- 同一条目可以有多个 `VersionConstraint`（不同组件各一条）。

### 3.5 Status、Confidence、EvidenceSubject

```lean
inductive Status where
  | machineChecked | modelChecked | formalSemantics
  | analysis | proposed | partiallyProved | noPublicProof

inductive Confidence where
  | verified | reported | inferred

structure EvidenceSubject where
  | implementation | model
```

| `status` | 含义 | `EvidenceSubject` | 声明强度上限 |
|----------|------|-------------------|--------------|
| `machineChecked` | 定理成立且直接对应**实现** | `implementation` | 最强；必须有实现与模型的对应证据 |
| `modelChecked` | 定理在模型内机器检查 | `model` | 条件性正确（模型内 + 三前提） |
| `formalSemantics` | 形式语义/元定理（如「若规则成立则不变量成立」） | 任意 | 不得当作某系统已验证 |
| `analysis` | 只做了人工分析 | 任意 | 不得写「已证明」 |
| `proposed` | 计划证但未证 | 任意 | 不得引用 |
| `partiallyProved` | 部分引理已证、主定理未证 | 任意 | 不得当作已证明 |
| `noPublicProof` | 无公开证明 | 任意 | 不得引用 |

配对规则（v1.0 起）：

- `status = modelChecked` 且 `confidence = verified` 时，`evidenceSubject` 必须为 `some .model`。
- `status = machineChecked` 时，`evidenceSubject` 必须为 `some .implementation`，且包内必须有实现证据。
- `analysis`/`proposed`/`partiallyProved` 不允许 `confidence = verified`。
- `EvidenceSubject` 不给默认值，强制显式选择——防止把「模型内成立」包装成「实现已验证」（v1.0 的教训）。

### 3.6 前提账本：PremiseKind、Premise、PremiseRef（v1.3 新增）

```lean
inductive PremiseKind where
  | parameter
  | hypothesis
  | mechanism
  | config
  | version
  | binding
  | tcb
  | primitiveAssumption

structure Premise where
  id : String
  kind : PremiseKind
  statement : String
  owner : String
  evidence : String
  validUntil : String := ""
  ifFalse : List String := []
  component : Option Component := none

structure PremiseRef where
  premiseId : String
  binder : String
```

`PremiseKind` 语义：

| `kind` | 含义 | 证据要求 | `ifFalse` 要求 |
|--------|------|----------|----------------|
| `parameter` | 由消费者提供的参数前提（如阈值、策略语义选择） | owner + 消费者提供值 | 空 |
| `hypothesis` | 数学假设（如单调性、有限状态） | 必须给 witness 或证明 | 空 |
| `mechanism` | 上游机制按规范工作的转移前提，**不证** | owner + 证据 + `component` | **非空**，引用包内条目/不变量 |
| `config` | 配置项满足假设 | 与 `Entry.configs` 对应，`required` 项可执行 `check` | 空 |
| `version` | 版本约束成立 | 与 `Entry.versions`/`Compat` 对应 | 空 |
| `binding` | 机制与模型的绑定/接口对应（如策略语义即判定函数） | owner + 证据 | **非空** |
| `tcb` | 信任基假设（完全中介、监控不可绕过等） | owner + 证据 | **非空** |
| `primitiveAssumption` | 密码学原语基础假设（不可攻破性），**不证、不要求实现证据** | `statement` + `owner` + `ifFalse` | **非空**，且必须指向「算法更换/退役」的处置说明 |

规则：

1. `id` 建议形如 `A-MECH-<component>`、`A-CRYPTO-primitives`、`A-HYP-<name>`；包内唯一。
2. `mechanism`/`binding`/`tcb` 前提必须同时有 `owner`、`evidence`、非空 `ifFalse`；`ifFalse` 中引用的条目 id 必须存在于本包（或 `core`）。
3. `primitiveAssumption` 不要求实现证据，但必须有 `statement`、`owner`、`ifFalse`；`validUntil` 可空（算法退役时由版本门槛与复审处理）。
4. `config`/`version` 前提必须与条目里的 `configs`/`versions` 对应；密码学算法套件、JWT 算法、AEAD、KDF 等算法类配置必须逐项列出，不得硬编码在定理陈述里。
5. `hypothesis` 前提必须有 witness，否则视为空虚（评审项；检查器只对安全层条目的 `satisfiableBy` 做 `#check` 与形状校验）。
6. 账本建议放在适配器包的 `Assumptions.lean`、场景包的 `Assumptions.lean`、理论包的 `Premises.lean`；放哪里不重要，**被 `Entry.premises` 引用并进审计**才重要。

### 3.7 Entry（v1.3）

```lean
structure Entry where
  id : String
  theoremName : String
  layer : String
  category : String
  statement : String
  status : Status
  confidence : Confidence
  evidenceSubject : Option EvidenceSubject := none
  assumptions : List String := []
  tcb : List String := []
  components : List Component := []
  versions : List VersionConstraint := []
  configs : List ConfigItem := []
  premises : List PremiseRef := []
  satisfiableBy : Option String := none
  discriminates : List String := []
  threatModel : List String := []
  requires : List String := []
  source : String := ""
  reviewedAt : String := ""
```

字段分组：

| 组 | 字段 | 审计问题 |
|----|------|----------|
| 身份 | `id`、`theoremName`、`layer`、`category` | 我在说哪条定理？分类是否登记？ |
| 语义 | `statement` | 它到底断言了什么？是否可证伪？ |
| 证据 | `status`、`confidence`、`evidenceSubject`、`source`、`reviewedAt` | 证据等级与声明强度是否匹配？是否过期？ |
| 绑定 | `components`、`versions`、`configs` | 针对哪套实现、哪个版本、哪些配置？ |
| 前提 | `assumptions`、`premises`、`tcb` | 依赖哪些未证假设？定理 binder 与账本是否对齐？ |
| 伴随 | `satisfiableBy`、`discriminates` | 结论是否空虚？有没有区分力？ |
| 消费 | `threatModel`、`requires` | 覆盖哪些威胁？需要哪些版本能力？ |

新字段的语义与使用：

- `premises`：该定理的每个显式前提参数（`hMech`/`hCfg`/`hCover` 及包内自定义前提）都要有一条 `PremiseRef`；`binder` 必须与定理签名中的 binder 名一致。一个 `premiseId` 可以对应多个 binder。
- `satisfiableBy`：可满足性 witness 定理的**全限定名**（`<PackNamespace>.<theorem>`）。P2 要求该定理被 `Audit.lean` 覆盖且证明中给出具体实例，不能是 `Nonempty` 之类的空壳。
- `discriminates`：区分力反例定理全名列表。典型形式是「放松某条前提/换错配置/去掉机制假设后结论不成立」。每条安全性质至少一个。
- `threatModel`：场景条目覆盖的威胁向量 id（与场景 `TM.lean` 中的 `ThreatVector.id` 一致）；理论/适配器条目默认为空，表示不直接消耗威胁枚举。
- `requires`：消费该条目需要的 `Compat` 能力 id（如 `landlock`）。**当前检查器的实际语义**（2026-12 校准）：只校验 id 形状（正则 `^[a-z0-9]+(?:[.-][a-z0-9]+)+$`，如 `linux.landlock`），不做 Lean `#check`、也不跨包解析；能力是否存在、是否满足门槛由消费方在 P4 人工核对（§6.4）。截至 2026-12-04，多数包 `requires` 留空（`secarch-adapter-httpproxy` 的部分条目已填 `uri.*`/`nginx.*`/`servlet.*` 能力 id）。留空不是错误，但引用前必须按 §6.4/§9.4 用 `Compat.lean` 与版本矩阵补齐核对记录。

条目其余规则（P1 检查）：`id` 唯一；`theoremName` 真实存在；`status = modelChecked` 时 `premises` 至少包含机制与配置前提；`components`/`versions` 与前提账本不矛盾；不允许只有 `assumptions` 文本而没有 `premises` 映射。

### 3.8 扩展字段

需要额外信息时用 `x` 前缀字段（如 `xOwnerHint`）。规则：

- 扩展字段不得改变标准字段语义，不得成为跨包接口。
- 消费者忽略未知 `x` 字段；检查器不校验其语义。
- 如果某个扩展被多个包重复需要，说明它应该进标准（升 minor），而不是各自复制。

---

## 4 条目定理的写法（三前提与签名锁）

### 4.1 强制形状

所有安全性质条目定理必须具有如下形状（binder 名建议 `hMech`/`hCfg`/`hCover`，顺序可调整）：

```lean
theorem <entry_name> (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (Invariant M cfg) := by
  ...
```

说明：

- `SecarchCore` 是 `packs/core` 的命名空间；独立单包可从模板的 `Standard`/本地元理论复制等价定义。
- 三前提 `hMech`/`hCfg`/`hCover` **必须全部出现**；至少一个在证明体中被实际使用是 P3 评审项（检查器不分析参数使用，装饰性前提由评审退回）。
- 结论是 `SecarchCore.Invariant`（或理论包 `Interface.lean` 暴露的等价不变量），不是自由命题。
- 适配器/场景包通过实例化理论包的定理来证明自己的条目，不得绕过三前提直接证结论。

### 4.2 binder 与前提映射

| 定理 binder | 对应前提 | 说明 |
|-------------|----------|------|
| `hMech` | `Premise(kind := .mechanism)` | 机制转移前提；适配器登记，理论包不证 |
| `hCfg` | `Premise(kind := .config)` 或适配器 `ConfigMatches` 实例 | 配置/绑定前提 |
| `hCover` | 场景包 `Coverage.lean` 中的覆盖定理 | 威胁集合覆盖 |
| 包内自定义前提（如 `hPolicy`） | 对应的 `Premise`/`PremiseRef` | 任何非平凡前提都必须入账本 |

规则：

- 所有 `explicit`/`strictImplicit` 参数都必须在 `Entry.premises` 中有映射；隐式类型参数（`State`/`Event`）除外。
- 定理中自动生成的 implicit binder 若实际承载未证假设，视为隐藏前提，P1 失败。
- 同一前提在不同条目可复用；`PremiseRef` 的 `binder` 按定理签名写实。

### 4.3 定理陈述要求

1. 结论必须可证伪：有明确的「什么状态下会违反」的语义，不得是 `True`、`Nonempty α`、恒真式或重言式。
2. 优先用 `Invariant`/`ThreatModelCovers` 等元理论封装，避免每次手写长命题。
3. 不得在定理陈述里出现具体密码算法名、厂商版本号、内部配置名；这些属于 `ConfigItem`/`VersionConstraint` 或适配器参数。
4. 不得用 `#eval`/`native_decide`/`decide` 对不可判定或实现相关的语义取证；公理白名单外无豁免。
5. 证明中不得出现 `sorry`/`admit`/自定义 `axiom`/`unsafe`/`partial`。
6. 理论陈述必须是「对所有满足前提的机制/配置成立」，不能偷偷固化某个实现实例；实例化放适配器/场景包。
7. 定理名与 `Entry.id` 不必同名，但 `theoremName` 必须真实可定位；条目文案不得夸大定理（`statement` 是定理的通俗复述，不得加「已证明安全」）。

### 4.4 witness 与区分力

- **可满足性**：`satisfiableBy` 指向的定理应证明 `∃ 实例, 前提 ∧ 结论`（或至少有具体实例 + 结论）。证明中必须出现具体值（空策略、具体配置、具体状态），不能只写 `⟨_, rfl⟩` 之类的空洞证明。
- **区分力**：`discriminates` 指向的定理应证明「放松某前提/换错配置/去掉机制假设后，结论不成立」。这是证明包不是同义反复的直接证据。
- 每条 `modelChecked` 安全性质至少 1 个 `discriminates`；理论包整体至少 1 个机制必要性 + 1 个配置必要性 + 1 个非空虚 witness（P2）。

### 4.5 审计

每个包必须有 `Audit.lean`：

```lean
import SecarchIsolation
#print axioms SecarchIsolation.Theorems.Isolation.no_cross_read
#print axioms SecarchIsolation.Companions.witness_no_cross_read
#print axioms SecarchIsolation.Companions.lax_no_cross_read_fails
```

规则：

- `Audit.lean` 覆盖每个 `Entry.theoremName` 与每个 `satisfiableBy`/`discriminates` 定理。
- `#print axioms` 输出只允许 `propext`、`Classical.choice`、`Quot.sound`。
- 检查器会核对 `Audit.lean` 的覆盖集合与 `Pack.lean` 的条目集合一致（漏审计即 P0 失败）。

### 4.6 状态与证据上限

| 条目状态 | 允许的证据主题 | 可对外表述 |
|----------|----------------|------------|
| `machineChecked` + implementation | 实现 + 模型 + 对应证明 | 最高（S 档候选）；仍须写三前提与范围 |
| `modelChecked` + model | 模型 | 「模型内、三前提下机器检查通过」（A 档上限，理论最高档） |
| `formalSemantics` | 元理论 | 「元定理/语义层结论」，不指向具体系统 |
| `analysis` | 人工 | 「已分析」，不得写「已证明」 |
| `proposed`/`partiallyProved`/`noPublicProof` | — | 不得引用，不得写「已证明」 |

结论等级与证据的对应见 [method.md](method.md) §1.3、§1.5，以及 [theorem-pack-guide.md](theorem-pack-guide.md) §2 的双轨规则；S 档需补齐实现级验证（[method.md](method.md) §1.3、§1.5 S8）。

### 4.7 适配器/场景包条目形状（v1.3 实测口径）

理论包三前提齐全；**适配器与场景包不是逐字照抄三条 binder**，而是按各自能自行
证明的前提消去，条目形状分三种：

**A. 理论包条目**：三前提齐全并写入定理签名，例如
`(hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) (hCover : ThreatModelCovers M.step tm) ⇒ Invariant …`；
`Entry.premises` 映射三条。

**B. 适配器实例化条目**：只保留 `hMech` 与 `hCover`，**`ConfigMatches` 由包内
`ConfigMatches.lean` 的具体引理在证明体内直接消去**；`Entry.premises` 仍登记三条，
其中 config 前提的 `binder` 指向已证的配置匹配引理名（不是定理参数）。最小例：

```lean
theorem container_no_cross_read_instantiated
    (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init (SecarchIsolation.NoCrossRead isoMechanism strictBaseline.iso.toTheory) :=
  SecarchIsolation.no_cross_read isoMechanism strictBaseline.iso.toTheory tm
    hMech strictIsoConfigMatches hCover
```

```lean
-- Pack.lean 片段：三条前提仍登记，config 的 binder 是已证引理名
premises :=
  [ ⟨"A-MECH-isolation", "hMech"⟩
  , ⟨"A-CFG-container",  "strictIsoConfigMatches"⟩
  , ⟨"A-TM-container",   "hCover"⟩ ]
```

**C. 场景端到端条目**：组合多个适配器/理论结论，配置以**配置常量/类型参数**消费
（如 `(idpCfg : IdentityConfig)`），不虚构 `hCfg : ConfigMatches` binder；
`Entry.premises` 登记 `hMech`/`hCover` 或场景自有的部署前提（`A-DEPLOY-*`），
覆盖性由 `Coverage.lean` 的定理提供。最小例：

```lean
theorem scenario_gateway_authn_auth_binding
    (idpCfg : IdentityConfig)
    (hMech : SecarchTrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => SecarchTrustBoundary.AuthBinding gatewayTrustMech gatewayTrustCfg s.gateway) := …
```

形状判定：定理签名中出现 `ConfigMatches` 参数 = A 或未消去；出现具体配置常量与
`hMech`+`hCover` = B/C；`Entry.premises` 的 `binder` 必须能在定理签名或包内已证
引理里找到同名对象（P1 核对）。适配器/场景包不得为了凑三前提而添加未被使用的
`hCfg` 参数（检查器不检查参数使用；P3 评审会按「装饰性前提」退回）。

---

## 5 三类包的目录结构

### 5.1 理论包（theory）

```text
packs/theory/secarch-isolation/
├── lakefile.toml
├── lean-toolchain
├── .gitignore
├── SecarchIsolation.lean
└── SecarchIsolation/
    ├── Standard.lean        # 别名导入（§2.3）
    ├── Interface.lean       # Mechanism / Config / MechanismCorrect / ConfigMatches / 不变量
    ├── Model.lean           # 抽象模型（RawStep + Authorized 分离）
    ├── Threats.lean         # 抽象威胁向量
    ├── Theorems/
    │   └── Isolation.lean   # 条目定理
    ├── Companions.lean      # witness / 区分力 / 必要性
    └── Pack.lean            # PackMeta + entries
└── Audit.lean
└── README.md
```

`Interface.lean` 必须暴露四个固定符号（名称固定，供适配器实例化）：

```lean
structure Mechanism where
  State : Type
  Event : Type
  init : State
  step : State → Event → State → Prop
  -- 线的语义投影（如 authorized / observed / accessible）

structure Config where
  -- 线的配置投影

def MechanismCorrect (M : Mechanism) (cfg : Config) : Prop
def ConfigMatches (M : Mechanism) (cfg : Config) : Prop
-- 加不变量 Invariant : Mechanism → Config → State → Prop
```

`MechanismCorrect` **只声明、不证明**（由适配器登记为前提）；`ConfigMatches` 可证（适配器给实例）。理论包的定理必须只依赖这两个谓词与 `ThreatModelCovers`，不得依赖具体实现。

### 5.2 适配器包（adapters）

```text
packs/adapters/secarch-adapter-container/
├── lakefile.toml
├── lean-toolchain
├── .gitignore
├── SecarchAdapterContainer.lean
└── SecarchAdapterContainer/
    ├── Standard.lean        # 别名导入
    ├── Model.lean           # 该适配器的机制实例（容器 + 配置项）
    ├── Snapshot.lean        # 需要证明的配置快照（哈希可追溯）
    ├── ConfigMatches.lean   # 至少两种算法配置各一个实例
    ├── Assumptions.lean     # premises : List Premise（机制/版本/密码学假设）
    ├── Compat.lean          # 能力与版本门槛
    ├── Theorems.lean        # 实例化理论包条目
    └── Pack.lean
└── Audit.lean
└── README.md                # 选型判断表、版本矩阵、配置快照说明
```

要求：

- `Snapshot.lean` 记录「证明所针对的配置」，并提供哈希/来源，供消费方做运行时核对；快照与实际部署漂移属于 F2 失配。
- `ConfigMatches.lean` 至少两种算法配置各一个实例（密码学算法敏捷性），如 TLS 两种套件、AEAD 两种算法；每种实例必须有对应 `ConfigItem` 与 `VersionConstraint`。
- `Assumptions.lean` 的 `premises : List Premise` 至少包含 `mechanism` 前提与必要的 `primitiveAssumption`；密码学原语不证。
- `Compat.lean` 定义该适配器依赖的能力与最低版本（见 §6）。
- README 的版本表每行必须有 `source`（公开链接）与 `verified`/`draft` 状态；`draft` 行不得被 `modelChecked` 条目引用。

### 5.3 场景包（scenarios）

```text
packs/scenarios/secarch-scenario-multitenant-agent/
├── lakefile.toml
├── lean-toolchain
├── .gitignore
├── SecarchScenarioMultitenantAgent.lean
└── SecarchScenarioMultitenantAgent/
    ├── Standard.lean        # 别名导入
    ├── TM.lean              # 具体威胁向量（ThreatVector）
    ├── Coverage.lean        # 逐条 Captured 定理 + 覆盖集合闭合
    ├── Scenario.lean        # 端到端结论，引用适配器实例化定理
    ├── Assumptions.lean     # 场景级前提
    └── Pack.lean
└── Audit.lean
└── README.md                # 威胁表、适用/排除范围、版本适用性
```

要求：

- `TM.lean` 的每条 `ThreatVector` 有 `id`、来源（威胁建模/攻击面）、`attack` 谓词；必须与理论包的抽象向量逐条对应（T2）。
- `Coverage.lean` 对每条向量证明 `Captured`（攻击步骤被模型的单步关系捕获）；对未覆盖条目标注 `OUT-OF-SCOPE`/`DEFERRED` 及理由（T4/T6）。
- `Scenario.lean` 只做组合与实例化：引用适配器包条目与理论包覆盖定理，得到端到端结论；不得自己发明不受理论包约束的不变量。
- README 必须有威胁表（向量/来源/建模位置/覆盖状态/理由）与版本适用性（门槛、实测版本、降级方案、阻断结论）。

场景包是**发布与引用单元**：不单独被业务方直接引用，而是引用「场景覆盖定理 + 无版本违规结论」。见 [theorem-pack-guide.md](theorem-pack-guide.md) §4。

### 5.4 core 包

`packs/core` 不属于三类业务包，但遵循相同格式：`Standard.lean` 是唯一事实源，`Compat.lean` 提供版本门槛类型，`Pack.lean` 登记元理论条目（`formalSemantics` 状态）。core 的条目可在其它包中作为元定理引用，但 core 不针对具体系统做安全声明。

---

## 6 Compat.lean 与版本门槛（v1.3 新增）

### 6.1 数据结构

`packs/core/SecarchCore/Compat.lean`：

```lean
structure Capability where
  id : String
  component : String
  minVersion : String
  check : String
  fallback : String := "none"
  blocked : Bool := false
  note : String := ""

inductive Verdict where
  | applicable
  | degraded
  | noGo

def Capability.verdict (c : Capability) (ok : Bool) : Verdict :=
  if ok then .applicable
  else if c.blocked then .noGo
  else .degraded

def Verdict.and : Verdict → Verdict → Verdict
def overall (caps : List Capability) (ok : String → Bool) : Verdict
```

关键限制：**Lean 不做版本字符串比较**。`minVersion` 是给人/工具读的门槛声明；运行时是否满足由消费方的探测结果 `ok : String → Bool` 决定。`Capability.verdict` 只是把探测结果与「阻断/降级」策略组合成三态裁决。

### 6.2 三态语义

| `Verdict` | 含义 | 对引用的影响 |
|-----------|------|--------------|
| `applicable` | 能力满足门槛 | 条目可引用；仍须 P4 其它检查 |
| `degraded` | 能力不满足但有降级路径 | 只能引用**降级条目**，或降低结论等级；引用记录必须写 `degraded` 与降级路径 |
| `noGo` | 能力不满足且无降级（或 `blocked = true`） | 条目在该环境**不适用**；不得引用，最终结论应为 no-go |

`Verdict.and` 的合成语义：任一 `noGo` 则 `noGo`；否则任一 `degraded` 则 `degraded`；否则 `applicable`。门禁 P4 用 `overall` 汇总一个场景的所有能力。

### 6.3 门槛来源与核实

- 门槛必须来自公开上游文档（内核文档、Kubernetes 文档、Envoy 文档、MCP 规范等），README 版本表给出 `source` URL 与核实状态。
- `draft` 行只能用于规划，不得被 `modelChecked` 条目的引用记录作为依据；发布前必须升级为 `verified` 并写明核实日期/核实人（角色）。
- 企业发行版水位（RHEL/Ubuntu/Debian 等）单独列表，属于「实测版本」而非上游门槛；用于判断场景在客户环境是否 `applicable`/`degraded`/`noGo`。

### 6.4 引用时如何消费

1. 场景 README 的版本适用性表列出每个能力：`能力 id | 组件 | 门槛 | 实测版本 | 裁决 | 降级方案`。
2. 证明书/设计文档引用条目时，在 `citations.lock.json` 的 `versions` 与 `features` 中记录裁决依据（见 §9.3）。
3. 裁决为 `degraded` 时，结论必须降级并写明降级路径；裁决为 `noGo` 时，**不得**引用该条目作为支撑，最终结论只能是 no-go 或改用其它机制。
4. 若 `Entry.requires` 声明的能力在适配器 `Compat.lean` 中不存在（引用悬空），消费方 P4 核对判失败；注意该核对是人工步骤，`check_packs.py` 只校验 id 形状（§0.3）。

### 6.5 低于门槛的三种结果

| 情况 | 处理 |
|------|------|
| 条目声明的最低门槛高于目标环境 | 条目不适用：不得引用；如场景仍有降级路径，改引降级条目并降级结论 |
| 能力可用但处于降级模式（如无 BTF、无 LSM） | 引用降级条目；结论等级下调；引用记录写明 `degraded` |
| 能力完全不可用且无降级 | `noGo`：不得引用；结论为 no-go，或改架构方案 |

语义细节与评审要求见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §7。

---

## 7 pack-meta.lock.json（v1.3 新增）

### 7.1 定位

`pack-meta.lock.json` 是**包元数据的机器可读快照**：把 `Pack.lean` 里的条目、前提、签名、审计与版本信息固化下来，供检查器、评审卡渲染和消费方引用核对。它不是第二事实源——事实源仍是 Lean；lock 只是可 diff 的投影。

### 7.2 内容

```json
{
  "toolchain": "leanprover/lean4:v4.36.0",
  "pack": {
    "id": "secarch-isolation",
    "version": "0.1.0",
    "formatVersion": "1.3"
  },
  "entries": [
    {
      "id": "isolation.no-cross-read",
      "theoremName": "SecarchIsolation.Theorems.Isolation.no_cross_read",
      "status": "modelChecked",
      "evidenceSubject": "model",
      "statementHash": "sha256:...",
      "premises": [
        { "premiseId": "A-MECH-isolation", "binder": "hMech" },
        { "premiseId": "A-CFG-isolation", "binder": "hCfg" }
      ],
      "threatModel": [],
      "requires": []
    }
  ],
  "signatures": [
    {
      "theorem": "...",
      "binders": ["M", "cfg", "tm", "hMech", "hCfg", "hCover"],
      "conclusion": "SecarchCore.Invariant ...",
      "axioms": ["propext", "Classical.choice", "Quot.sound"]
    }
  ],
  "threats": [
    { "id": "isolation.cross-read", "capturedBy": "SecarchIsolation.Threats.captured_cross_read" }
  ],
  "compat": [
    {
      "id": "landlock",
      "component": "Linux",
      "minVersion": "5.13",
      "check": "landlock_abi",
      "fallback": "seccomp-only"
    }
  ]
}
```

### 7.3 生成与校验

在仓库根目录执行：

```bash
python3 packs/scripts/gen_pack_lock.py packs/theory/secarch-isolation
python3 packs/scripts/gen_pack_lock.py packs/theory/secarch-isolation --check
```

规则：

- lock 由脚本从 Lean 数据生成，**不手写**；手写内容会被 `--check` 检出漂移。
- 提交前 lock 必须与包内容一致；CI / `python3 packs/scripts/check_packs.py --all` 会重跑 `--check`。
- `toolchain` 与包内 `lean-toolchain` 一致；`formatVersion` 为 `"1.3"`。
- `statementHash` 是 `Entry.statement` 的哈希，用于发现「文案漂移」；结论/签名变化由 `signatures` 段体现。

### 7.4 签名锁与陈述漂移

签名锁的作用（P1）：记录每条定理的 binder 列表、结论文本与公理集合。若有人悄悄增加一个隐式前提、改变结论里的量词顺序、或引入额外公理，lock 会变化，评审能看到 diff。

- 签名变化必须伴随 `formatVersion`/`version` 的说明与评审；不允许「改定理但 lock 不动」。
- 公理集合只允许白名单；出现 `sorryAx` 或自定义公理立即 P0 失败。

### 7.5 提交要求

lock 文件进版本库（作为发布产物），与 `Pack.lean`、`Audit.lean` 同一次提交；不把 `.lake/` 构建产物提交。包发布 tag 必须与 lock 中 `pack.version` 一致。

**当前覆盖（2026-12）**：`packs/` 内只有 `packs/core` 与 `packs/theory/secarch-isolation` 提交了
`pack-meta.lock.json`；其余包为发布前 TODO。检查器在 lock 存在时跑 P0.5 签名比对
（`#check` + `#dump_sig` 对比定理类型与公理依赖），无 lock 的包跳过该步但仍跑 P0/P1/P2。
发布 tag / 对外引用前，每个包都必须补齐 lock 并通过 `gen_pack_lock.py --check`。

---

## 8 reviews 评审卡（v1.3 新增）

每个 `status = modelChecked` 的条目必须有 `reviews/<entry-id>.md`，固定 8 段。评审卡由 lock 渲染骨架，**形式陈述不得手写**（以 lock/Lean 为准），其余段落由评审人补全。

| 段 | 标题 | 内容 | 责任 |
|----|------|------|------|
| 1 | 意图与形式陈述 | 该条目想保障什么；形式陈述从 lock 渲染 | 作者 + 评审 |
| 2 | 三前提映射表 | 前提 id → binder → 类别 → 现实含义 → 证据/命令 → 失效后果 | 作者 |
| 3 | 边界核对 | 5 项：`∀/∃` 顺序、单步/可达、状态时点、严格/非严格、默认配置值 | 评审 |
| 4 | 威胁向量表 | 向量 → 来源 → 建模位置 → 覆盖/OUT-OF-SCOPE/DEFERRED → 理由 | 作者 + 评审 |
| 5 | 前提必要性 | 机制违约反例、配置违约反例、未覆盖向量的处置 | 评审 |
| 6 | 版本适用性 | 门槛、实测版本、裁决（applicable/degraded/noGo）、降级方案 | 评审 |
| 7 | 反例尝试记录 | 试过哪些反例、为什么失败/成功；不得只写「未发现反例」 | 评审（红队） |
| 8 | 非作者评审签署 | 声明 `MechanismCorrect` 未证、实现漏洞不在模型内；密码学条目另签原语基础假设与算法可更换性 | 非作者评审 |

规则：

- 评审人不得是条目作者；每个理论包至少 1 次红队评审。
- 第 2 段的前提必须与 `Entry.premises` 一一对应；缺行或多项即 P3 不通过。
- 第 3 段的 5 项逐项勾选，不允许合并成一句话。
- 第 7 段必须记录具体反例尝试（输入、预期、结果），这是 R10 在包层面的落地。
- 第 8 段必须写明「模型内 + 三前提」的限制，不得出现「已证明安全」字样。
- 评审卡与 `reviewedAt` 联动：超过 12 个月未复审，引用失效。

评审卡模板见 [../assets/templates/lean-theorem-pack/](../assets/templates/lean-theorem-pack/) 的同级资产（评审卡模板位于 skill 的 case 模板目录，按条目复制使用）。

> 实现状态（2026-12）：`packs/` 内**尚无** `reviews/` 目录；P3 是发布前人工门禁，
> `check_packs.py` 不检查评审卡存在性。任何对外引用仍必须补齐评审卡（本节的规则
> 不因检查器未强制而豁免）。

---

## 9 引用与消费（v1.3 修订）

### 9.1 Lake 依赖写法

```lean
-- 消费方 lakefile.toml
require secarch_core from "../../core"
require secarch_isolation from "../theory/secarch-isolation"
require secarch_adapter_container from "../adapters/secarch-adapter-container"
```

规则：依赖只向左（`scenarios → adapters → theory → core`）；引用方必须在自己的 `Pack.lean`/README 写清引用的条目串。禁止把 `packs/` 目录当外部 vendored 代码复制进业务仓库而不记录版本。

### 9.2 引用串（cite）

格式：

```text
<pack-id>@<version>#<entry-id>
```

示例：

```text
secarch-core@0.1.0#core.invariant-rule
secarch-isolation@0.1.0#isolation.no-cross-read
secarch-adapter-container@0.1.0#adapter-container.config-matches
```

规则：

- `pack-id` 是 `PackMeta.id`；`version` 必须等于已发布 tag（不接受 `latest`、分支名、commit 简写）。
- `entry-id` 是 `Entry.id`，本身包含点号（`<line>.<kebab>`），解析时以**最后一个 `#`** 为分隔。
- 引用串只指向已发布版本；目录里标记「规划」的条目不可被引用（catalog gate 见 [theorem-pack-catalog.md](theorem-pack-catalog.md) §6）。
- 引用方必须把引用串落到 `citations.lock.json`（§9.3）；证明书正文写引用串只是展示，账本才是审计对象。
- 独立单包的引用串与 `packs/` 包同格式；但其版本不与家族发布联动。

### 9.3 citations.lock.json（引用记录）

消费方（设计/证明书/场景）维护的引用账本：

```json
{
  "consumer": "cases/example/lean/Proof.lean",
  "citations": [
    {
      "cite": "secarch-isolation@0.1.0#isolation.no-cross-read",
      "mechanism": {
        "assumptionId": "A-MECH-isolation",
        "component": "Linux 6.6",
        "evidence": "E2: 上游文档 + 适配器快照",
        "validUntil": "2027-12-04",
        "ifFalse": ["isolation.no-cross-read"]
      },
      "config": {
        "adapterEntry": "secarch-adapter-container@0.1.0#adapter-container.config-matches",
        "snapshotSha256": "sha256:...",
        "checkedAt": "2026-12-04",
        "cryptoAgility": {
          "suites": ["TLS_AES_128_GCM_SHA256", "TLS_CHACHA20_POLY1305_SHA256"],
          "instances": ["config_matches_tls_aes", "config_matches_tls_chacha"]
        }
      },
      "versions": { "kernel": "6.6.30", "k8s": "1.30" },
      "features": { "landlock": "applicable", "userns": "degraded" },
      "threatModel": {
        "scenario": "secarch-scenario-multitenant-agent@0.1.0",
        "vectors": ["isolation.cross-read"],
        "coverageTheorem": "SecarchScenarioMultitenantAgent.Coverage.covers_..."
      },
      "maxConclusionLevel": "B"
    }
  ]
}
```

规则：

- `cite` 必须可解析到已发布包的 `Entry`；解析失败或条目 `status` 不在 `{machineChecked, modelChecked, formalSemantics}` 时 P4 失败。
- `mechanism` 分量必须写出假设 id、组件、证据、有效期与 `ifFalse`；缺失即无法说明「在引用前提下正确」。
- `config` 分量必须给出适配器 `ConfigMatches` 条目、配置快照哈希、核对时间；密码学算法必须列套件与实例。
- `versions`/`features` 记录实际环境版本与能力裁决（applicable/degraded/noGo）；低于门槛必须体现在这里。
- `threatModel` 分量必须给出场景包、向量列表与覆盖定理；向量没有 `Captured` 定理即失败。
- `maxConclusionLevel` 不得高于条目证据等级允许的上限（见 §4.6 与 R5）。
- `reviewedAt` 超过 12 个月的条目引用失效；需复审后重新登记。

### 9.4 引用前核对

引用一个包之前，消费方逐项核对（缺一项即不得引用）：

1. **读 `Pack.lean` 而非 README**：确认 `status`、`confidence`、`evidenceSubject`、`reviewedAt`。
2. **读前提账本**：`Entry.premises` 是否完整；机制前提的 owner/evidence/validUntil 是否可接受；`ifFalse` 是否引用了你关心的不变量。
3. **核对配置与版本**：`components`/`versions`/`configs` 是否覆盖你的部署；`ConfigMatches` 是否有对应实例；密码学算法是否在列。
4. **核对威胁覆盖**：你的威胁是否在场景 `TM.lean` 的向量表内；不在表内则模型不覆盖（引用无意义）。
5. **核对版本门槛**：取条目 `requires` 声明的能力 id（若为空，按 README/`Compat.lean` 的版本适用性表），在目标环境裁决是否 `applicable`/`degraded`；低于门槛按 §6.5 处理。
6. **核对证据等级**：结论等级是否超过条目允许上限；是否会在报告里写成「已证明安全」（禁止）。
7. **核对时效**：`reviewedAt` 是否在 12 个月内；上游是否有影响该条目的变更。

---

## 10 校验：P0–P4 门禁（v1.3 新增，详见 correctness 文档）

### 10.1 门禁总览

| 门禁 | 名称 | 性质 | 主要对象 |
|------|------|------|----------|
| P0 | 构建与审计 | 机器强制 | 所有包 |
| P1 | 三前提显式与签名锁 | 机器强制 | 条目、定理签名、lock |
| P2 | 非空虚、区分力、机制/配置必要性 | 机器检查形状 + 人工确认语义 | 伴随定理 |
| P3 | 语义人工评审 | 人工签核 | 评审卡 8 段、威胁表、排除项 |
| P4 | 引用闭合与版本门槛 | 机器 + 消费方记录 | citations.lock.json |

详细判据与责任分工见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §4。

### 10.2 命令

在仓库根目录（`lean-security-architecture/`）执行：

```bash
# 单包检查（构建 + 审计 + P0/P1/P2 形状 + lock 一致性）
python3 packs/scripts/check_packs.py --pack packs/theory/secarch-isolation

# 全量检查
python3 packs/scripts/check_packs.py --all

# 跳过 lake build（已有构建产物时；仍跑 Audit.lean 与 #check 事实核查）
python3 packs/scripts/check_packs.py --all --skip-build

# 纯静态检查（无需 lake / 构建产物；toolchain、禁用构造扫描、P1/P2 结构）
python3 packs/scripts/check_packs.py --all --static-only

# 机器可读输出
python3 packs/scripts/check_packs.py --all --json
```

在工作区根目录（`架构设计/`）也可以用根 Makefile 的包装目标：

```bash
make pack-check PACK=packs/core
python3 packs/scripts/check_packs.py --all
```

`packs/scripts/check_packs.py` 的退出码：`0` 全 PASS；`1` 有 FAIL；`2` 环境/用法错误。`--json` 输出 `{ok, packs:[{pack, package, ok, failures:[{stage, message}]}], skipped, counts}`。

**门禁与开关语义（与 §10.1 对应）**：

- **P0**：`lake build` 0 error + 禁用构造静态扫描（`sorry`/`admit`/`axiom`/`unsafe`/`partial`/
  `native_decide`/`#eval`/`IO.`/`System.`/`@[implemented_by]`/`@[extern]`）+ `lake env lean Audit.lean`
  的公理白名单（`propext`、`Classical.choice`、`Quot.sound`；或「不依赖任何公理」）+
  `Audit.lean` 覆盖集合与 `Pack.lean` 条目集合一致。P0 依赖构建产物。
- **P0.5（事实核查）**：文本解析 `Pack.lean` 的 `def entries` 字面量，生成临时
  `_PackCheck.lean` 对每个 `theoremName`/`satisfiableBy`/`discriminates` 逐个 `#check`；
  若包有 `pack-meta.lock.json`，再用 `#dump_sig` 比对定理类型与公理依赖，检测 N3 类型漂移。
- **P1**：条目结构（`id` 唯一、`status` 合法、`modelChecked ⇒ evidenceSubject = model`、
  `premises` ≥ 1 且 `premiseId`/`binder` 非空、`theoremName` 可定位、`requires` 形状合法、
  `source`/`reviewedAt` 非空；core 的 `category=access-control`/`layer=core` 条目豁免前提）。
- **P2**：检查器 `SAFETY_LAYERS = isolation/mediation/capability/trust-boundary/hook/identity-binding/audit-integrity`；
  这些层且 `status=modelChecked` 的条目必须有 `satisfiableBy` + `discriminates` 且被 `#check` 到；
  包内至少各一条机制必要性与配置必要性伴随定理（按定理名含 `mechanism`/`config` 判断）；
  core 语义包豁免。`proxy`（canonicalization/httpproxy）与 `adapter`/`scenario` 当前不在
  该枚举内，其伴随义务由 §4.7 形状与 P3 评审覆盖；检查器只验形状，语义仍靠 P3。
- **`--skip-build`**：跳过 `lake build`（要求 `.lake` 中**已有**构建产物；无产物会因缺 olean
  直接失败），但仍执行 P0.5 的 `#check`/`#dump_sig`、P1、P2 与静态扫描。适合本地已构建、
  只改文档/元数据后的快速复核；发布前必须跑一次不带 `--skip-build` 的全量构建。
- **`--static-only`**：完全不调 Lean（跳过构建、Audit、`#check`），只跑 toolchain、禁用构造
  扫描、P1/P2 结构、lock 格式。用于无 Lean 环境的 CI 预检，不能替代 P0。
- **`--pack` / `--all`**：单包/全量发现；`packs/scripts/check_packs.py --all` 自动发现
  `core`、`theory/*`、`adapters/*`、`scenarios/*`，缺 `lakefile.toml` 的目录跳过。

`pack-meta.lock.json` 由 `packs/scripts/gen_pack_lock.py` 生成与校验（§7.3）；负例回归由 `packs/scripts/run_negative.py` 执行。

### 10.3 分级与「draft」

当前检查器 CLI 没有 `--draft`/`--full` 档位。语义评审（P3）不是命令行开关，而是发布前的人工签核阶段：

- 本地开发可只跑 P0/P1/P2 形状检查（`--pack`）快速迭代。
- 发布 tag、目录登记、被外部引用前必须完成 P3 评审卡。
- 目录里标记「draft/规划」的条目不得被引用；`--all` 通过 ≠ 可以对外发布。
- `--skip-build` 只跳过构建，**不**跳过 P0.5/P1/P2；`--static-only` 才完全跳过 Lean 步骤。
  两者都不能替代发布前的完整 P0 构建；`--all` 退出码 0 只说明机器门禁通过，不说明证据等级。

### 10.4 负例

`packs/scripts/run_negative.py` 用 `tests/negative/packs/` 下的夹具做 N1–N5 回归：缺三前提
（n1）、缺 `satisfiableBy` witness（n2）、`theoremName` 不存在或类型漂移（n3a/n3b）、缺
`discriminates`（n4）、定理含 `sorry`（n5）。每个夹具的 `expected.json` 声明期望失败档位
与消息关键词，工具断言「退出码非零 + 命中期望 + 临时文件已清理」。负例必须持续失败，否则
说明检查器退化；缺公理/篡改 lock/过期引用/缺 Captured/低于门槛引用改由 lock 与 review
卡校验覆盖。

---

## 11 分类登记

`category` 与 `layer` 的受控词表、扩展登记规则见 [theorem-taxonomy.md](theorem-taxonomy.md)。本规范不重复列表；新增分类必须先在 taxonomy 登记，再在包 `PackMeta.categories` 与 `Entry.category` 使用。未登记分类在 P3 语义评审时退回补登记；`check_packs.py` 实现分类校验后以 taxonomy 为准（以评审为兜底，不依赖检查器版本）。

`packs/` 家族另有**包级 `layer` 保留值**（`core`、`adapter`、`scenario`、机制线同名值与
`proxy`），见 taxonomy §3.1；这类值与机制层次表并存，不是 `category`，也不写入
`PackMeta.categories`。2026-12 实测存在少量历史偏差（如 `proxy`/`runtime`/`capability`
混入分类字段），处理规则见 taxonomy §4。

---

## 12 格式版本与兼容（v1.0 → v1.3）

### 12.1 兼容矩阵

| 包 formatVersion | v1.3 工具读取 | v1.3 门禁 P0–P2 | 可被 v1.3 引用 | 说明 |
|------------------|----------------|-------------------|----------------|------|
| `"1.0"` | 可以 | 不完整（缺 premises/satisfiableBy/requires） | 仅限已发布且人工确认的包；新引用应优先 v1.3 | 独立单包可保留 |
| `"1.3"` | 可以 | 是 | 是 | `packs/` 内发布的唯一允许版本 |

### 12.2 从 1.0 迁移到 1.3

1. `PackMeta.formatVersion` 改为 `"1.3"`；补 `excludes`（模型外内容，至少写清实现漏洞/供应链/配置漂移不在模型内）。
2. `Standard.lean`：在 `packs/` 内改为别名导入；独立单包则把 `Standard.lean` 更新到 v1.3 结构（可有默认值）。
3. `Entry`：为每个 `modelChecked` 条目补 `premises`（至少 `hMech`/`hCfg` 映射）；补 `satisfiableBy`；为每条安全性质补 `discriminates`；补 `requires`（若依赖版本能力）。
4. 把原先写在 `assumptions` 字符串里的机制/密码学假设拆成 `Premise` 账本：机制假设标 `kind := .mechanism`，密码学原语标 `kind := .primitiveAssumption`。
5. 生成 `pack-meta.lock.json`；补 `reviews/<entry-id>.md` 评审卡；跑 P0–P2。
6. 更新 README 的版本适用性与引用示例；跑 `packs/scripts/check_packs.py --pack <dir>`。

### 12.3 版本政策

- 新增字段/构造子（有默认值）→ minor（1.2 → 1.3）。
- 删除/改名/改变已有字段语义 → major（2.0），旧包必须迁移或显式固定在 1.x。
- 同一次提交里必须同步：`packs/core/SecarchCore/Standard.lean`、本规范、模板、`theorem-taxonomy.md`（若分类变化）、`CHANGELOG.md`。
- 包自身版本（`PackMeta.version`）与格式版本独立：格式 1.3 的包可以是 `0.1.0`；引用串中的版本是包版本，不是格式版本。

---

## 13 从 TOML 参考实现迁移

v1.0 的 TOML 参考实现（`os-sec-theorem-pack` 等）不是 Lean 原生包，不能作为 v1.3 引用对象。对应关系：

| TOML 字段 | v1.3 字段 |
|-----------|-----------|
| `id` | `Entry.id` |
| `title` | `Entry.statement` 的简短形式 / README 标题 |
| `status` | `Entry.status`（`partial` → `partiallyProved`） |
| `evidence_level` | `Entry.confidence` + `Entry.evidenceSubject` |
| `assumptions` | `Entry.assumptions` 字符串，或 `Premise.statement`（机制类必须拆成账本） |
| `tcb` | `Entry.tcb` 或 `Premise(kind := .tcb)` |
| `components` | `Entry.components`（`Component`） |
| `versions` | `Entry.versions`（`VersionConstraint`） |
| `configs` | `Entry.configs`（`ConfigItem`） |
| `source`/`reviewed_at` | 同名字段 |

已知问题（与 v1.0 相同）：

1. TOML 的 `evidence_level` 单字段无法表达 v1.3 的 `confidence` × `evidenceSubject` 组合。
2. `assumptions` 是字符串列表，无法区分机制假设与密码学原语假设；迁移时必须人工拆分。
3. 参考实现没有签名锁与引用记录，无法做 P4 级核对。
4. `partial` 状态与 `partiallyProved` 语义不完全一致，迁移需逐条确认。

---

## 14 与其它文档

| 文档 | 用途 |
|------|------|
| [../packs/SPEC.md](../packs/SPEC.md) | `packs/` 工程结构、模块清单、写入边界、构建与门禁命令 |
| [theorem-pack-guide.md](theorem-pack-guide.md) | 消费/创作/维护流程（S0–S9）、双轨发布规则、适配器选型、密码学两规则 |
| [theorem-pack-correctness.md](theorem-pack-correctness.md) | 三前提的证明论地位、失配 F1–F6、门禁 P0–P4、建模红线、威胁覆盖、版本门槛语义、诚实边界 |
| [theorem-pack-catalog.md](theorem-pack-catalog.md) | 19 包总览、条目/定理数、依赖图、引用串示例 |
| [theorem-taxonomy.md](theorem-taxonomy.md) | category/layer 登记与扩展规则（含包级 layer 保留值） |
| [open-source-version-matrix.md](open-source-version-matrix.md) | 能力门槛来源与 §13 解析差异线（`Compat.lean` 数据来源） |
| [../assets/templates/lean-theorem-pack/](../assets/templates/lean-theorem-pack/) | 最小可构建模板（独立单包形态） |
