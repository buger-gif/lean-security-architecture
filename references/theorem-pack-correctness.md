# 定理包正确性规范（v1.3）

> 本文回答三个问题：一个定理包说「正确」时到底证了什么、还依赖什么、怎样审查。
>
> 结论先行：定理包的「正确」是**条件式**的——在引用方提供的机制、配置、威胁模型与版本前提下，结论在模型内成立。任何脱离前提的「已证明安全」表述都不成立。
>
> 关联文档：[theorem-pack-format.md](theorem-pack-format.md)（格式与字段）、
> [theorem-pack-guide.md](theorem-pack-guide.md)（S0–S9 工作流、双轨规则、选型流程）、
> [theorem-pack-catalog.md](theorem-pack-catalog.md)（包目录）、
> [theorem-taxonomy.md](theorem-taxonomy.md)（分类）、
> [open-source-version-matrix.md](open-source-version-matrix.md)（版本门槛与 draft/verified 行）、
> [../packs/SPEC.md](../packs/SPEC.md)（工程结构与门禁命令）。

术语约定：**包（pack）** 指 `packs/` 下的一个定理包；**条目（entry）** 指 `Pack.lean` 中一条带定理的元数据；**引用记录（citations）** 指消费方 `citations.lock.json` 中的一条引用；**场景（scenario）** 指业务部署组合（如「多租户 Agent」）。

---

## 0 结论先行

1. **证明的是条件式命题**：`MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers ⇒ Invariant`。定理本身不证明三个前提；三个前提由引用方承担。
2. **机器可检的是形状与审计**：三前提是否显式、账本是否闭合、lock 是否一致、公理是否越界、witness/区分力是否存在。**语义是否写对、威胁枚举是否完整，必须人工评审**（P3）。
3. **结论等级上限由证据等级决定**：`modelChecked` 的包不能对外产生「实现已验证」的声明，引用结论最高 **A 档（理论最高档，未实机验证）**；只有补齐实现级验证（[method.md](method.md) §1.5 S8）才可能到 **S 档**。对外结论只能是「模型内、三前提下、指定版本与配置下成立」。
4. **版本门槛是引用正确性的一部分**：目标环境低于门槛时，条目不适用；必须引用降级条目、降低结论等级，或给出 no-go。

---

## 1 正确性的定义

### 1.1 「在引用前提下正确」

定义引用上下文 `C = (机制实例, 配置快照, 威胁集合, 环境版本与能力, 结论等级)`。条目 `E`（属于已发布包 `P`）在上下文 `C` 中**正确**，当且仅当：

```text
CorrectIn(P, E, C) :=
    E ∈ P.entries
  ∧ cite(P, E) 可解析（版本为已发布 tag）
  ∧ C 的机制假设覆盖 E.premises 中所有 mechanism / binding / tcb / primitiveAssumption 前提
  ∧ C 的配置快照与 E.configs 一致，且适配器 ConfigMatches 实例存在
  ∧ C 的威胁集合能映射到 E.threatModel（场景包覆盖定理）
  ∧ C 的版本能力裁决 ≠ noGo（applicable 或 degraded）
  ∧ E 的证据等级允许 C 的结论等级
  ∧ P.reviewedAt 在 12 个月内，且上游无影响该条目的变更
```

关键点：

- **四件事共同构成正确性**：定理为真（机检）+ 三前提被引用方满足（账本+记录）+ 语义陈述不失真（人工评审）+ 时效与版本仍有效（版本门槛+复审）。缺任何一项，`CorrectIn` 不成立。
- **「在引用前提下正确」不是弱化说辞，而是唯一可审计的表述**。写「已证明安全」的人必须能指出：哪个前提被谁满足、证据在哪、失效后果是什么。
- **定理为真是必要条件，不是充分条件**。一个空洞定理、一个结论被过度解读的定理，都可以「为真」但不可用（见 §2 的 F4/F5）。

### 1.2 三前提的证明论地位

| 前提 | Lean 中的角色 | 谁证明 | 机检什么 | 人审什么 | 不成立/未满足的后果 |
|------|---------------|--------|----------|----------|----------------------|
| `MechanismCorrect M cfg` | 未解释谓词 / 转移系统语义前提（transfer premise） | **不证明**；适配器登记为 `Premise(kind := .mechanism)` | 前提存在、owner/evidence/validUntil 合法、`ifFalse` 非空且引用闭合、机制必要性反例存在 | 证据是否可信、现实机制是否真的按规范工作、失效后果是否被接受 | 条目在目标环境不成立；不得引用，或降级 |
| `ConfigMatches M cfg` | 可证命题（配置与机制行为的匹配） | 适配器包证明实例；场景包组合 | 证明存在、binder 被使用、快照哈希可追溯、至少两种算法配置各一实例 | 快照是否真实、部署是否会漂移、`required` 配置是否有可执行 check | 配置失配（F2）；条目降级或阻断 |
| `ThreatModelCovers M.step tm` | 可证命题（威胁步骤被单步关系捕获） | 场景包/理论包证明 | 每条向量 `Captured`、覆盖集合闭合、逐条对应 | 枚举是否完整、攻击强度是否匹配现实、排除项是否显式 | 威胁枚举失配（F3）；结论不得使用 |
| `Invariant M cfg` | 可证命题（安全性质本身） | 理论包证明，适配器/场景实例化 | 定理存在、结论形状正确、witness/区分力存在 | 语义是否被过度解读（单步/trace、时点、量词） | 不变量语义失配（F4） |

补充规则：

1. **三个前提必须出现在定理签名里**，至少一个在证明体中被实际使用；只写在注释或 `assumptions` 字符串里不算。
2. **`MechanismCorrect` 是 TCB 假设，不是定理**。理论包对它只能声明、不能证；谁把「机制正确」证成定理，谁就引入了循环论证或额外公理。
3. **`ConfigMatches` 不是「配置表非空」**。它必须表达「该配置下机制行为与模型一致」，典型内容是配置项到模型参数的映射与约束；只证明「配置存在」是空虚的。
4. **`ThreatModelCovers` 不保证枚举完整**。它只证明「已列出的攻击步骤被模型捕获」；「现实威胁都被列出」是人的责任（§3）。
5. **前提之间不可互换**：机制前提不能由配置证明替代，威胁覆盖不能由机制正确推出。
6. **前提账本与定理 binder 一一对应**：`Entry.premises` 中的 `binder` 必须真实存在于定理签名中，否则是「账本装饰」，P1 失败。

### 1.3 「证了」的分层

| 层次 | 机检内容 | 人工评审内容 | 可支持的最高结论 |
|------|----------|--------------|------------------|
| L1 语义层 | 定理在 Lean 中成立、无 `sorry`、公理白名单 | 定理陈述与现实概念的对应 | 模型内性质（formalSemantics） |
| L2 模型层 | 三前提显式、账本闭合、lock 一致、witness/区分力 | 模型是否过度近似、语义是否过度解读 | **条件性正确（modelChecked，最高 A 档）** |
| L3 实现层 | 实现与模型的对应证据（不在定理包内） | 实现证据是否充分 | 实现已验证（machineChecked，S 档候选，需额外资产） |
| L4 部署层 | 版本门槛、配置快照、引用账本 | 真实环境核对、威胁枚举完整性 | 上线结论（七类前置条件 + 实现级验证，S 档） |

定理包本身通常止步于 L2。把 L2 说成 L3/L4，是本规范要防的主要误用。

### 1.4 允许与禁止的表述

| 允许 | 禁止 |
|------|------|
| 「在模型 M、假设 A、版本 V、配置 C、威胁集合 T 下，性质 P 经机器检查成立」 | 「已证明安全」「安全可证」「形式化验证通过」 |
| 「覆盖 4/5 条威胁向量；第 5 条标注 OUT-OF-SCOPE，理由……」 | 「覆盖所有攻击」 |
| 「本条目 status=modelChecked，evidenceSubject=model，条件性结论最高 A 级（理论最高档）」 | 「S 级、可直接上线」 |
| 「版本低于门槛，该条目在本环境不适用；改用降级条目 X，结论降级」 | 「门槛不满足，但应该也差不多」 |
| 「机制正确性未证明，由适配器以假设 A-MECH-X 承担，证据 E2，有效期至……」 | 「机制显然正确」 |

结论等级与证据的对应见 [method.md](method.md) §1.3、§1.5；双轨发布规则见 [theorem-pack-guide.md](theorem-pack-guide.md) §2。

---

## 2 六类失配 F1–F6

失配（mismatch）指引用链任一环节的「说的」与「证的/跑的」不一致。F 分类是评审与门禁的共同语言；发现失配后必须记录处置，不得默默降级。

```text
现实系统 ──F1机制──> 抽象机制 ──F2配置──> 配置快照 ──F4语义──> 不变量陈述
    │                     │                     │
    └──F6版本/时效────────┴──F3威胁枚举────────┘
```

### 2.1 F1 机制失配

**定义**：`MechanismCorrect` 所断言的机制行为，与目标环境实际机制不一致（过强、过弱或张冠李戴）。

**典型表现**：

- 把「内核应当执行访问检查」当成已成立前提，但未核对目标内核的 LSM/权限模型差异。
- 把某发行版打过补丁的行为当成上游默认行为。
- 机制前提的 `component` 写错（证明针对 runc，引用方部署的是 crun）。
- 理论包把 `MechanismCorrect` 写得过强，导致现实中几乎没有满足它的系统（结论「安全」但没人能用）。

**检测**：P1（前提合法性、`ifFalse` 闭合、component 与适配器一致）+ P2（机制必要性反例：`MechanismCorrect` 为假时结论必须破）+ P3（非作者评审、红队）。
**处置**：不改定理而改前提登记；若现实机制不满足前提，条目降级为不适用，或修改机制假设并重新证明。

### 2.2 F2 配置失配

**定义**：证明所针对的配置快照与实际运行配置不一致，或配置的提取/核对方式不可信。

**典型表现**：

- `Snapshot.lean` 记录 `CONFIG_BPF_LSM=y`，实际部署为模块加载失败。
- `required = true` 的配置项没有可执行 `check`，或 `check` 只验证「文件存在」。
- 默认配置变化（升级后默认打开/关闭某特性）未被快照覆盖。
- 配置哈希记录的是构建期配置，运行期被 operator 改过（配置漂移）。
- 密码学算法配置项缺失，导致「算法可更换」无法核对。

**检测**：P1（`configs` 与前提对应、required 项有 check）+ P3（快照真实性、漂移风险）+ P4（快照哈希与实际核对时间）。
**处置**：补快照与核对流程；无法稳定核对时降级；配置漂移属于模型外风险，必须在「范围与排除」节声明。

### 2.3 F3 威胁枚举失配

**定义**：覆盖定理为真，但威胁集合本身不完整、过弱，或抽象向量与具体场景向量脱节。

**典型表现**：

- 理论包列了 5 条抽象向量，场景只映射了 3 条，另 2 条没有说明。
- 具体向量是抽象向量的「弱化版」：抽象向量允许任意状态转移，具体向量只测一条路径。
- 威胁来源只来自内部威胁建模，没有攻击面/红队/漏洞库输入。
- 把「未列出的威胁」默认为不适用，而不是标注 OUT-OF-SCOPE/DEFERRED 并给理由。

**检测**：P2（每条向量有 `Captured`）+ P3（枚举完整性、红队）+ T1–T7（§3）。
**处置**：补向量并证明 `Captured`；无法覆盖的标注排除并进 `PackMeta.excludes` 与评审卡第 4 段；覆盖不足则结论降级。

### 2.4 F4 不变量语义失配

**定义**：`Invariant` 的 Lean 陈述与自然语言 `statement` 不一致，或 `statement` 被过度解读。

**典型表现**（最常见的五类）：

1. **单步当 trace**：定理说「每一步保持不变量」，文案写成「系统运行期间不会泄漏」。单步不变量不自动等于 trace 级非干扰。
2. **`LowEq` 当非干扰**：定理说「单个低安全级步骤的观察等价」，文案写成「高低安全级之间无信息流」。非干扰需要 trace 等价与传递闭包。
3. **量词顺序**：定理是 `∀ 配置, ∃ 策略`，文案写成「存在一种策略对所有配置成立」；或 `∃ 状态, ∀ 时间` 被读成全局。
4. **状态时点**：不变量在「操作完成后」成立，被读成「操作期间」；或初始化状态与稳态混淆。
5. **默认配置值**：证明针对空策略/默认拒绝，文案暗示对所有策略成立。

**检测**：P3（评审卡第 3 段「边界核对」5 项逐条勾选）+ P2（区分力反例：放松条件后结论不成立）。
**处置**：修正 `statement` 或定理；两者必须一致。文案不得比定理多一个字。

> 判据：把 `statement` 的每个名词换成定理里的形式定义后，若需要「补充解释」才能成立，就是 F4。

### 2.5 F5 前提强度失配

**定义**：前提空虚、同义反复，或隐藏了未声明的假设，使定理实际比看起来弱。

**典型表现**：

- 前提 `MechanismCorrect` 被定义成「不变量成立」，于是定理是循环论证。
- `satisfiableBy` 的 witness 是 `⟨_, True.intro⟩` 之类，不能说明前提可满足。
- 定理隐含依赖于一个自动生成的 implicit 参数，而该参数承载未证假设（P1 的「隐藏前提」）。
- `discriminates` 的反例放松的是无关条件，结论仍然成立（假区分力）。
- `ifFalse` 为空或引用的条目不存在。

**检测**：P1（签名锁、binder 映射、账本闭合）+ P2（witness 具体性、区分力、机制/配置必要性）。
**处置**：加强 witness、补真实反例、把隐藏前提显式化并登记；无法给出具体 witness 的前提视为不可用。

### 2.6 F6 版本时效失配

**定义**：版本约束、能力门槛或评审时效失效，条目已不适用于当前环境。

**典型表现**：

- 引用方内核 5.10，而条目 `gate min = "5.13"`（Landlock）。
- `reviewedAt` 超过 12 个月；上游机制已变更（如接口废弃）。
- 算法退役（SHA-1、TLS 1.0/1.1）后仍引用旧 ConfigMatches 实例。
- 企业发行版向低版本 backport 了特性，但适配器只按上游版本号判断，未记录 backport。
- 场景引用集合里包含已下线条目。

**检测**：P4（引用记录版本/能力裁决/时效）+ P3（版本适用性表、复审）。
**处置**：按 §7 三态处理；失效引用必须移除或降级，记录复审结论。

### 2.7 失配与门禁矩阵

| 失配 | 首要判据 | 主责门禁 | 典型发现者 |
|------|----------|----------|------------|
| F1 机制失配 | 前提账本 + 机制必要性反例 | P1、P2、P3 | 非作者评审、红队 |
| F2 配置失配 | 配置快照 + ConfigMatches 实例 | P1、P3、P4 | 适配器作者、消费方 |
| F3 威胁枚举失配 | T1–T7 + Captured 覆盖 | P2、P3 | 红队、场景作者 |
| F4 不变量语义失配 | 形式陈述与文案逐词对照 | P3 | 非作者评审 |
| F5 前提强度失配 | witness/区分力/签名锁 | P1、P2 | 检查器 + 评审 |
| F6 版本时效失配 | 版本表 + reviewedAt | P3、P4 | 消费方、发布评审 |

---

## 3 威胁模型判据 T1–T7

T1–T7 是 F3 的判据集合，用于回答「这个威胁模型是否配得上『覆盖』一词」。T1–T7 **不是** Lean 定理，而是评审时逐条核对的检查表；其中 T3 由 `Captured` 定理机检，其余靠人工。

| 编号 | 判据 | 检查方法 | 不通过的处理 |
|------|------|----------|--------------|
| T1 | **来源完备性**：威胁向量有来源（威胁建模、攻击面清单、红队、漏洞库），不是作者凭想象列 | 评审卡第 4 段逐条写来源；来源缺失即不通过 | 补来源；无法补的降级为 DEFERRED 并说明 |
| T2 | **抽象↔具体对应**：理论包的抽象向量与场景包的具体向量逐条对应（多对一可接受，缺失不可） | 对照两张向量表；映射缺失项标 OUT-OF-SCOPE/DEFERRED | 补映射或标注排除 |
| T3 | **逐条捕获**：每条场景向量都有 `Captured` 定理（攻击步骤被模型单步关系捕获） | 机检 `Coverage.lean`；漏一条即失败 | 补定理；证明不了说明模型过近似，需修模型 |
| T4 | **集合闭合**：向量表每条都有覆盖状态（覆盖/排除/延期）与理由；不存在「未提及」的向量 | 人工核对表行数 = 覆盖定理集合 + 排除集合 | 补齐状态；不得留空 |
| T5 | **攻击强度匹配**：具体向量不弱于抽象向量（允许的攻击集合/状态/事件不被偷偷缩小） | 对照攻击谓词；弱化必须显式声明并说明理由 | 修正向量；弱化后结论不得按原强度声明 |
| T6 | **排除项显式**：模型外/不覆盖的内容进入 `PackMeta.excludes` 与证明书「范围与排除」节 | 对照 `excludes`、README、评审卡 | 补齐排除项；遗漏即 P3 不通过 |
| T7 | **版本/环境绑定**：威胁集合与版本、配置、部署形态绑定；环境变化触发复审 | 版本适用性表 + 复审记录 | 补绑定；跨环境引用需重新核对 |

补充规则：

1. **T1/T2/T5 是「枚举质量」判据，T3/T4 是「覆盖完整性」判据，T6/T7 是「边界与时效」判据**。覆盖定理只能支撑 T3（以及部分 T4）；T1/T2/T5 必须人工确认。
2. **理论包与场景包各有一套向量表**：理论包列抽象向量（机制可能受的攻击类），场景包列具体向量（该部署的攻击路径，含来源）。T2 要求两张表能对上。
3. **威胁来源不写「内部情报」**：公开文档可写 CVE、攻击面分类、公开威胁建模方法；不得写内部项目名/代号/人员。
4. **T4 的「闭合」指过程闭合，不是数学闭合**：评审人必须能说出「为什么没有第 n+1 条向量」。说不出就是枚举未完成。

---

## 4 门禁 P0–P4

### 4.1 总览

| 门禁 | 名称 | 性质 | 输入 | 失败后果 |
|------|------|------|------|----------|
| P0 | 构建与审计 | 机器强制 | 包源码 | 包不发布；条目不可引用 |
| P1 | 三前提显式与签名锁 | 机器强制 | `Pack.lean`、`Audit.lean`、lock | 条目不可引用；必须修账本/签名 |
| P2 | 非空虚、区分力、机制与配置必要性 | 机器查形状 + 人工确认语义 | 伴随定理 | 条目降级为分析级，或补证 |
| P3 | 语义人工评审 | 人工签核 | 评审卡 8 段、威胁表、排除项 | 不得发布；不得被引用 |
| P4 | 引用闭合与版本门槛 | 机器 + 消费方记录 | `citations.lock.json` | 引用无效；结论降级或 no-go |

顺序：P0 → P1 → P2 → P3，发布时 P4 由消费方执行。任何一项失败，不得用「其它项都过了」抵消。

### 4.2 P0：构建、审计与静态扫描

必须全部通过：

1. `lake build` 成功；无 `sorry`、`admit`、自定义 `axiom`、`unsafe`、`partial`、`native_decide`、`#eval`、`IO.`、`System.`、`implemented_by`、`@[extern]`。
2. `Audit.lean` 覆盖全部公开定理（含 witness 与区分力定理），每条 `#print axioms` 的输出只含 `propext`、`Classical.choice`、`Quot.sound`。
3. 审计覆盖集合与 `Pack.lean` 条目集合一致；漏审计即失败。
4. `lean-toolchain` 固定版本（当前 `v4.36.0`），lock 中 `toolchain` 一致；不使用 Mathlib。
5. 受保护文件（`Standard.lean`、`Compat.lean`、`Basic.lean`、`Threats.lean`）在检查前后 SHA-256 一致，防止检查过程被篡改。
6. 静态扫描禁止构造（`#check` 事实核查可保留，但不得求值实现路径）。

**P0 不通过时，后面所有门禁结果无效。**

### 4.3 P1：三前提显式与签名锁

逐条检查：

1. `Entry.id` 唯一；`theoremName` 在包内真实存在；`Pack.lean` 条目与 lock 一一对应。
2. 定理签名中的所有 explicit/strictImplicit binder 必须在 `Entry.premises` 中有映射；隐式类型参数除外。隐藏前提（自动 implicit 承载未证假设）失败。
3. 前提 `kind`/`owner`/`evidence`/`validUntil` 合法；`mechanism`/`binding`/`tcb` 的 `ifFalse` 非空且引用的条目/不变量存在；`primitiveAssumption` 必须有 `statement`/`owner`/`ifFalse`。
4. `config`/`version` 前提在 `Entry.configs`/`Entry.versions` 有对应；`required` 配置有可执行 `check`；算法类配置（TLS 套件、JWT alg、AEAD、KDF）在列且未被硬编码进定理陈述。
5. 条目定理必须包含 `MechanismCorrect`/`ConfigMatches`/`ThreatModelCovers` 三个 binder，且至少一个在证明体中被使用。
6. `Entry.requires` 的能力 id 在适配器 `Compat.lean` 中存在（不允许悬空能力）。
7. **签名锁**：定理的 binder 列表、结论、公理集合与 lock 一致；定理类型变化必须导致 lock 变化（防止「陈述漂移」）。lock 重生成不一致即失败。

### 4.4 P2：非空虚、区分力、机制与配置必要性

1. `satisfiableBy` 定理存在、被审计、证明中出现具体实例（不是空洞存在）。
2. `discriminates` 定理存在且确实构造了「放松前提/换错配置/去掉机制假设后结论不成立」的反例。
3. **机制必要性**：`MechanismCorrect` 为假时，至少存在一条反例使不变量破（说明机制前提不是装饰）。
4. **配置必要性**：不匹配配置下，至少存在一条反例使不变量破（说明配置约束有实质作用）。
5. 包级 `model_progress`：理论包至少 1 个机制必要性 + 1 个配置必要性 + 1 个非空虚 witness；适配器包至少两种算法配置的 `ConfigMatches` 实例；关键前提要有 `premise_witness`。
6. 检查器只查形状/存在性/审计覆盖；**语义真伪由 P3 判断**。P2 通过不代表区分力有现实意义。

### 4.5 P3：语义人工评审

P3 是唯一不能完全自动化的门禁，输出是评审卡（固定 8 段）与签署：

1. 评审卡 8 段齐全、第 1 段形式陈述由 lock 渲染（不得手写）、第 2 段前提表与 `Entry.premises` 一一对应。
2. 第 3 段边界核对 5 项逐项勾选：`∀/∃`、单步/可达、状态时点、严格/非严格、默认配置值。
3. 第 4 段威胁向量表与场景 `TM.lean`/理论 `Threats.lean` 逐条对应；每个向量有状态与理由（T4）。
4. 第 5 段给出机制违约反例、配置违约反例、未覆盖向量的处置。
5. 第 6 段版本适用性有实测依据（不是只抄门槛）；低于门槛给出降级/阻断结论（§7）。
6. 第 7 段反例尝试记录具体（输入/预期/结果），不得只写「未发现反例」（R10）。
7. 第 8 段由**非作者**签署，明确写出「`MechanismCorrect` 未证明、实现漏洞不在模型内」；密码学条目另签「原语基础假设 + 算法可更换性」。
8. 每个理论包至少 1 次红队评审；`reviewedAt` 与评审卡日期一致，超过 12 个月需复审。

### 4.6 P4：引用闭合与版本门槛

消费方对每条引用检查：

1. `cite` 可解析到已发布包的条目；版本为精确 tag；`Entry.status` 属于可引用集合。
2. 版本约束满足：`pin`/`range`/`gate`/`delta` 与实际版本一致；低于门槛按 §7 处理。
3. `required` 配置项非空且实际值已记录；配置快照哈希可追溯。
4. 机制假设证据有效（owner、证据、有效期、`ifFalse` 闭合）；`primitiveAssumption` 已登记算法与可更换性。
5. 威胁模型分量包含场景包、向量列表、`Captured` 覆盖定理；未覆盖向量不得悄悄略过。
6. `reviewedAt` 在 12 个月内；上游变更记录已核对。
7. 引用的结论等级不超过条目证据允许的上限（§1.4）。
8. 缺任一分量、任一分量过期或版本裁决为 `noGo`，引用失败；`degraded` 必须写降级路径并降低结论等级。

引用记录 schema 见 [theorem-pack-format.md](theorem-pack-format.md) §9.3。

### 4.7 失败处理

| 失败门禁 | 处置 |
|----------|------|
| P0 | 修包；不发布；已引用方标记引用失效 |
| P1 | 修账本/签名/lock；条目临时降级为 `analysis`，不得作为 `modelChecked` 引用 |
| P2 | 补 witness/反例；无法补说明结论空虚，条目降级或删除 |
| P3 | 不得发布；返回修改；评审记录保留 |
| P4 | 引用无效；结论降级或 no-go；修正引用记录后重跑 |

### 4.8 门禁不能替代什么

- 不能替代实现验证（L3）：P0–P4 全部通过，也只是模型内结论。
- 不能替代威胁枚举完整性：T1/T2/T5 永远需要人。
- 不能替代代码审计、渗透测试、供应链审查、配置管理审计。
- 不能替代上线决策：证明书还需要七类前置条件（组织/平台/身份/网络/数据/运维/人员）。

---

## 5 建模红线

以下 7 条是定理包建模的硬性约束；违反即 P3 不通过，严重时 P1/P2 也失败。

1. **`RawStep` 与 `Authorized` 分离**：禁止把授权判断塞进 `RawStep` 的构造子或 `step` 的定义里充当「只有合法动作可达」。`RawStep` 是过近似（攻击者可发任意事件），`Authorized` 是单独谓词；不变量必须在「所有原始步骤」上成立，再通过与授权的关系导出安全结论。把两者混在一起，等于把结论证成前提。
2. **`wellformed_step_authorized` 只是消去器，不是完全中介**：它可以表达「良构步骤是已授权步骤」，但不能证明「所有效果都经过 PDP/PEP」。完全中介必须作为**假设**（`Premise(kind := .tcb)`）登记，并写 `ifFalse`；不能伪装成定理。
3. **完全中介是 TCB 假设，不是定理**：模型无法证明运行时没有旁路（如直接系统调用、共享内存、eBPF 之外的路径）。声称「已证明完全中介」即越界；正确表述是「在假设 A-TCB-mediation 下，模型内不变量成立」。
4. **witness 必须具体**：`satisfiableBy` 的证明必须给出可读的具体实例（具体策略、具体配置、具体状态序列），不能是 `Nonempty`/`True.intro`/`⟨_, rfl⟩` 之类的空壳。空虚的 witness 使 P2 失效。
5. **`LowEq` 是单步等价，不是 trace 非干扰**：`LowEq`/单步观察等价只能说明「一步的可见效果相同」；非干扰需要 trace 级等价（含传递闭包、多步组合）。用单步等价写「无信息流/非干扰」是 F4 语义失配的典型。
6. **不得写「已证明安全」**：任何结论必须限定「模型内 + 三前提下 + 指定版本/配置/威胁集合内」。可以写「在该范围内经机器检查」，不得写「安全已证明」「形式化验证通过」「可上线」。
7. **密码学原语是假设，不是定理；算法必须可更换**：对称/公私钥原语不可攻破性不证、不要求实现证据，登记为 `primitiveAssumption`（`owner`、`statement`、`ifFalse`、`validUntil`）。算法名不得出现在定理陈述的语义分支中，只能作为 `ConfigItem`/`VersionConstraint`/适配器参数；适配器至少对两种算法配置各证一次 `ConfigMatches`，以证明「换算法不改证明结构」。算法退役时按版本门槛与复审处理。

相关红线还包括（工程层，由 P0/P1 强制）：不得使用 `sorry`/自定义公理/`native_decide` 绕过证明；不得把未声明前提藏在 implicit binder；不得篡改 lock 或审计文件。

---

## 6 威胁模型枚举与覆盖定理

### 6.1 Lean 中的威胁语言

`packs/core/SecarchCore/Threats.lean` 提供：

```lean
structure ThreatVector (State Event : Type) where
  id : String
  source : String
  attack : State → Event → State → Prop

def Captured (step : State → Event → State → Prop)
    (tv : ThreatVector State Event) : Prop :=
  ∀ s e s', tv.attack s e s' → step s e s'

def ThreatModelCovers (step : State → Event → State → Prop)
    (tm : List (ThreatVector State Event)) : Prop :=
  ∀ s e s', (∃ tv, tv ∈ tm ∧ tv.attack s e s') → step s e s'
```

- `ThreatVector` 是「一条攻击步骤的模式」，不是攻击链；攻击链由场景包组合多条向量表达。
- `Captured` 与 `ThreatModelCovers` 是**单步**包含关系：已列出的攻击步骤被模型关系捕获。
- 理论包的抽象向量（`Threats.lean`）与场景包的具体向量（`TM.lean`）都使用同一结构，便于 T2 对应。

### 6.2 覆盖定理的标准形式

**形式一（理论包迁移桥）**：若 `Invariant` 在 `step` 上保持，且 `step` 捕获威胁集合中的所有攻击步骤，则 `Invariant` 在「攻击者按威胁集合行动」的转移关系上保持：

```lean
theorem attacks_preserve_invariant
    (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hInv : ∀ s e s', M.step s e s' → Invariant M cfg s → Invariant M cfg s')
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (Invariant M cfg) := ...
```

这条定理说明「覆盖定理 + 不变量保持 ⇒ 攻击闭包下不变量保持」，是组合工具，**不是**枚举完整性证明。

**形式二（场景包端到端）**：场景包逐条证明 `Captured`，再用覆盖定理与适配器实例化定理组合出「本部署在本威胁集合下不变量成立」。

### 6.3 覆盖定理能说明什么、不能说明什么

| 能说明 | 不能说明 |
|--------|----------|
| 列出的攻击步骤都在模型单步关系内 | 现实中的所有攻击步骤都被列出（T1/T4） |
| 在模型单步语义下，覆盖的攻击集合保持不变量 | 多步攻击链、时序侧信道、实现漏洞 |
| 场景向量与理论向量一致（T2 的机检部分） | 枚举质量、攻击强度是否匹配现实（T1/T5） |
| 版本绑定后的结论可组合 | 版本升级后仍然成立（T7，需复审） |

### 6.4 枚举责任分工

- **理论包作者**：列抽象向量（机制层面可能被攻击的类别），每条给 `source`；不负责具体部署的攻击路径。
- **场景包作者**：列具体向量（该部署的攻击路径），逐条映射到理论抽象向量，证明 `Captured`，对未覆盖项标注 OUT-OF-SCOPE/DEFERRED。
- **非作者评审/红队**：检查 T1/T2/T4/T5，尝试补充遗漏向量；红队结论进评审卡第 4、7 段。
- **消费方**：确认自己的威胁在场景向量表内；不在表内则模型不覆盖，引用无意义。

### 6.5 覆盖声明格式

场景包 README 必须包含威胁表：

| 向量 id | 来源 | 理论抽象向量 | 建模位置 | 覆盖状态 | 理由 |
|---------|------|--------------|----------|----------|------|
| `multitenant.cross-read` | 威胁建模 T-01 | `isolation.cross-read` | `TM.lean#cross_read` | COVERED | `captured_cross_read` |
| `multitenant.side-channel` | 威胁建模 T-07 | — | — | OUT-OF-SCOPE | 模型不含时序/缓存侧信道 |

证明书的「范围与排除」节必须与该表一致；`PackMeta.excludes` 必须包含 OUT-OF-SCOPE 的核心项。

---

## 7 版本门槛语义

### 7.1 门槛从哪来

- 上游机制的最低版本由公开文档给出（内核文档、Kubernetes 文档、Envoy 文档、MCP 规范等），写在适配器 `Compat.lean` 与 README 版本表中。
- Lean 不做版本字符串比较：`Capability.minVersion` 是声明；实际是否满足由消费方的探测结果（`Bool`）决定，`Capability.verdict` 只把探测结果与「阻断/降级」策略组合成三态（详见 [theorem-pack-format.md](theorem-pack-format.md) §6 与 [../packs/core/SecarchCore/Compat.lean](../packs/core/SecarchCore/Compat.lean)）。
- README 版本表每行必须有 `source`（公开链接）与核实状态（`verified`/`draft`）；`draft` 行不得作为 `modelChecked` 引用的依据。

### 7.2 三态与结论

| 裁决 | 含义 | 引用处理 | 结论等级 |
|------|------|----------|----------|
| `applicable` | 目标环境满足门槛 | 条目可引用 | 按条目证据上限 |
| `degraded` | 不满足门槛但有降级路径 | 只能引用降级条目，或降低结论等级；记录降级路径 | 至少降一级 |
| `noGo` | 不满足且无降级/被阻断 | **不适用**；不得引用该条目作为支撑 | 结论为 no-go，或改方案 |

补充：

1. **低门槛不自动等于不安全**：门槛表达「该机制在低版本不存在」，不是「低版本一定被攻破」。但结论不能借用高版本的证明。
2. **高版本也不自动适用**：接口/语义变化、行为回归、默认配置变化都可能使旧证明失效（F6），需要核对版本约束与复审。
3. **backport 要单独记录**：企业发行版把特性 backport 到低版本内核时，不能只看版本号；需在版本表中登记补丁来源与实测结论，否则按 `noGo` 或 `degraded` 处理。
4. **门槛证据的时效**：公开文档链接会变；核实状态 `verified` 需记录日期/核实人（角色），超过复审周期重新核实。

### 7.3 低于门槛的三种结果

| 情况 | 条目状态 | 处置 |
|------|----------|------|
| 门槛高于目标环境，且无替代机制 | 条目不适用 | 不得引用；场景结论 no-go 或改架构 |
| 门槛高于目标环境，且有降级条目 | 降级条目适用 | 引用降级条目；结论降级；证明书写明降级路径与残余风险 |
| 门槛满足，但处于降级配置（如无 BTF） | 原条目仍可用？ | 只有证明覆盖该配置时可用；否则按降级条目处理 |

### 7.4 引用记录与失效

- 引用记录必须写 `versions`（实际版本）与 `features`（能力裁决、降级路径），并保留核对时间。
- 条目 `reviewedAt` 超过 12 个月，或上游版本越过 `VersionConstraint`，引用失效；重新核对后更新，不得沿用旧记录。
- 算法退役（SHA-1、TLS 1.0/1.1 等）触发对应 `ConfigMatches` 实例失效；由版本矩阵与 `validUntil` 驱动复审。

### 7.5 选型流程

「公司基建实际版本 → 能力探测 → 条目适用/降级/阻断」的五步流程见 [theorem-pack-guide.md](theorem-pack-guide.md) §4；消费方必须按流程产出选型判断表，不能凭包 README 的口号选包。

---

## 8 诚实边界

### 8.1 模型外内容（必须承认）

以下内容**不在**定理包结论范围内，除非另有专门证明（通常没有）：

1. 实现层漏洞：内存破坏、解析器/序列化器漏洞、RCE、类型混淆。
2. 供应链：依赖投毒、构建环境、发布签名、工具链后门。
3. 人的操作：误配置、权限滥用、社工、内部人员。
4. 配置漂移过程：部署后配置变化、operator 手工修改、升级默认值变化（只能在快照层面核对，不能证明不发生）。
5. 读语义、错误码、时序/缓存侧信道、资源耗尽攻击（除非模型显式包含）。
6. 密码学原语被攻破、密钥管理失效、随机数缺陷（`primitiveAssumption` 覆盖「原语不可破」这一条，不覆盖工程实现）。
7. 多步攻击链组合（除非场景包显式建模）；单步覆盖不等于多步不可组合出攻击。
8. 模型抽象本身的合理性：模型是否遗漏了某个状态/事件/效果，是 P3 人审内容，定理不能自证。

### 8.2 证明书「范围与排除」节

引用定理包的证明书必须有该节，至少包含：

1. **适用系统与版本**：包 id、条目 cite、实际版本、配置快照哈希。
2. **前提清单**：三前提的账本摘要（机制假设、配置约束、威胁集合），每项写 owner/证据/有效期。
3. **模型外内容**：`PackMeta.excludes` 的渲染，加一句「以上内容未在模型中证明，不作为本结论的支撑」。
4. **结论等级**：`modelChecked` → 「条件性正确（A 级上限，理论最高档）」；禁止 S 级或「已证明安全」表述；未补齐实现级验证时不得写「已验证可用」。
5. **复审条件**：`reviewedAt`、上游变更触发条件、有效期。

### 8.3 密码学边界

- 原语不可攻破性是假设（`primitiveAssumption`），不证、不要求实现证据；证明里只能出现「假设存在抗 X 的原语」，不能出现「AES-GCM 安全」。
- 算法可更换性由两种算法的 `ConfigMatches` 实例支撑；这只说明「证明结构不依赖单一算法」，不说明新算法本身安全。
- 算法退役（SHA-1、TLS 1.0/1.1、弱 DH 组）触发引用失效；版本矩阵与 `validUntil` 负责提醒，消费方负责更换。

### 8.4 时效与复审

- 条目 12 个月未复审 → 引用失效；包 `reviewedAt` 与评审卡同步更新。
- 上游机制发生不兼容变更（接口废弃、语义变化、默认配置变化）→ 条目即使未过期也应暂停引用，等待复审。
- 威胁环境变化（新攻击类型）→ 场景向量表需要重审（T1/T5），不是只更新日期。

### 8.5 结论等级上限

| 包内条目状态 | 对外结论上限 | 说明 |
|--------------|--------------|------|
| `machineChecked` + implementation 证据 | S 级（实际验证通过；仍需七类前置条件与独立评审） | 定理包通常不提供此级资产 |
| `modelChecked` + model 证据 | A 级（理论最高档，条件性） | 本规范主要对象 |
| `formalSemantics` | 元定理层结论 | 不指向具体系统 |
| `analysis`/`proposed`/`partiallyProved`/`noPublicProof` | 不得作为证明支撑 | 只能进分析记录 |

「A 级（理论最高档，未实机验证）不得对外写成已证明安全」是 [method.md](method.md) §1.3、§1.5 与 SKILL.md 硬底线的硬性要求，同样适用于引用了定理包的设计与报告。

---

## 9 专题：canonicalization / 解析差异线的正确性要点

理论线 `secarch-canonicalization`（条目 `canonicalization.*`）与适配器
`secarch-adapter-httpproxy`（条目 `adapter.httpproxy-*`）处理的是**代理与后端
对同一字节流的解析不一致**。它仍遵循本文的三前提框架，但建模对象、证据来源与
评审重点有自己的要点。

### 9.1 建模对象：视图一致与四类差分

解析差异线的核心不是「某个解析器实现正确」，而是「同一请求在代理视图与后端
视图中是否被当成同一个对象」。理论包提供四个谓词，引用时必须逐条对上：

| 条目 | 断言 | 引用方的义务 |
|------|------|--------------|
| `canonicalization.idempotent` | 规范化函数幂等：`canon ∘ canon = canon` | 部署配置只应用一次规范化；不得在代理与后端之间叠加第二套不兼容规范化 |
| `canonicalization.canonical-agreement` | **视图一致**：对每个被接受的请求，代理规范化视图与后端规范化视图相等 | 证明两跳的规范化规范/版本/开关组合一致（见 §9.4） |
| `canonicalization.no-differential-bypass` | 若代理侧鉴权谓词在规范化视图上成立，则后端实际路由/处理器落在允许集合内 | 鉴权匹配与路由匹配必须使用同一视图；不得一个用原始路径、一个用规范化路径 |
| `canonicalization.no-route-confusion` | 不同规范化结果不得映射到同一路由，且同一请求不得被两跳路由到不同处理器 | 路由表按规范化视图建立；记录尾斜杠/点段/编码斜杠语义 |
| `canonicalization.no-cache-confusion` | 缓存键必须由规范化视图唯一确定；语义不同请求不得共享键 | 缓存键含 method/host/规范化 path/规范化 query；`Vary` 参与键；代理与后端缓存视图一致 |
| `canonicalization.no-smuggling` | 代理与后端对消息边界的判定一致；`Content-Length`/`Transfer-Encoding` 冲突必须拒绝 | 冲突时整体拒绝（400），不得「各取一个」；记录 CL.TE / TE.CL 反例 |

建模红线：

- **「视图」必须是显式的函数**（`canon : Request → View`），不能把规范化写成
  `assumptions` 文本；否则 F1（机制失配）与 F4（不变量语义失配）无法机检。
- **不得用 `LowEq` 代替视图一致**：视图一致是函数相等/等价类相等，不是单步状态
  等价；写成单步等价会漏掉多跳缓存与重定向（见 §2.4）。
- **解析差异的「攻击者可控输入」是字节流**：witness 必须给出具体请求字节
  （如 `GET /a/b%2f..%2fadmin HTTP/1.1` 的 CL/TE 组合），不能只写存在性。

### 9.2 缓存键规范化（`NoCacheConfusion`）

缓存混淆的判据是「键的函数性」：

```text
CacheKey : CanonicalView → Key
∀ r1 r2, semantically-distinct r1 r2 ⇒ CacheKey(canon r1) ≠ CacheKey(canon r2)
∀ r, 代理与后端对 r 计算的键相同
```

引用时必须核对：键是否包含 `Host`/`method`/规范化路径/规范化查询串/`Vary`
维度；`Authorization` 与 `Cookie` 是否使缓存失效；重定向与 301 缓存是否被攻击者
用尾斜杠差异控制。缓存键错配属于 **F5 配置失配**（不是版本问题），整改动作是改
缓存键构造并重新跑 `satisfiableBy`/`discriminates`。

### 9.3 CL/TE 走私帧判定（`NoSmuggling`）

消息边界是「谁决定帧结束」的判定函数：

```lean
-- 概念形状：代理与后端对同一请求必须得到同一 framing 判定
def Framing (req : Bytes) : Option Frame :=
  if hasCL req ∧ hasTE req then none            -- 冲突：拒绝
  else if hasTE req then some (byTransferEncoding req)
  else if hasCL req then some (byContentLength req)
  else none
```

判据：对每个被代理**接受并转发**的请求，`Framing_proxy(req) = Framing_backend(req)`；
任一跳判定为 `none` 时，另一跳也必须拒绝。反例形态：`CL.TE`（代理按 CL、后端按 TE）
与 `TE.CL`（反之）；伴随定理应构造两个具体请求，证明「代理接受但后端得到不同帧」，
并证明拒绝策略修复后断言成立。该条目的 `discriminates` 必须给出具体帧字节，不能
只写「存在走私」。

### 9.4 版本门槛：只用矩阵 §13 的 verified 行

解析差异线的能力门槛全部来自
[open-source-version-matrix.md](open-source-version-matrix.md) §13（URI/HTTP 解析与
规范化），而不是 §2 的内核/运行时表：

- 规范基线：`uri.rfc3986`、`http.rfc9110`、`http.rfc9112`、`whatwg.url`（均 verified）。
- 组件门槛：`nginx.*`、`servlet.path-processing`、`tomcat.encoded-solidus`、
  `spring.pathpattern`、`spring-security.cve-2023-34034`、`pep3333.path-info`、
  `werkzeug.merge-slashes`、`werkzeug.strict-slashes`、`flask.canonical-slash`、
  `asgi.path-decoding`、`go.servemux-1.22`、`go.url-path`、`go.path-clean`、
  `haproxy.normalize-uri`、`httpd.merge-slashes` 等（以 §13 表格 `status` 为准）。
- **`draft` 行禁止作为 `modelChecked` 证据**：`whatwg.url-diff-rfc3986`、
  `tomcat.path-params`、`wsgi.path-decoding`、`django.encoded-slash`、
  `flask.merge-slashes`、`starlette.route-decoding`、`fastapi.route-decoding`、
  `httpd.location-decode` 目前是 draft（见 §13.9）；部署若依赖这些行为，必须
  登记为假设（owner/证据/有效期）或改判 `degraded`，不得写进 `Compat` 的
  verified 链。
- 引用记录格式同 §7：能力 id + 裁决（applicable/degraded/noGo）+ 依据行 id +
  核实日期；裁决为 `noGo` 时不得引用对应条目。

### 9.5 P3 评审重点

1. **输入域**：评审卡必须列出被考虑的攻击输入类（dot-segment、编码斜杠 `%2f`、
   双斜杠、反斜杠、unicode/全角、path 参数 `;`、尾斜杠、大小写、Windows 尾点/空格、
   CL/TE 组合、重复 `Host`），并说明模型是否覆盖。
2. **部署事实**：nginx `merge_slashes` 开/关、`proxy_pass` 是否带 URI、Tomcat
   `allowEncodedSlash`/`encodedSolidusHandling`、Spring `PathPattern` 版本、
   Go 1.22 `ServeMux` 是否启用、WSGI/PEP 3333 `PATH_INFO` 解码责任，必须写入配置
   快照并对应到 `ConfigMatches`。
3. **双解析对照**：建议以「同一原始请求分别喂代理与后端、比对视图」的差异测试
   作为 P3 证据；测试只能说明覆盖到的样本，不得写成「已证明无差异」。
4. **版本矩阵联动**：任何门槛引用必须同时给出矩阵行 id 与 `verified` 状态；矩阵
   §13 的 draft 行与 §13.9 待办项默认不被信任。

### 9.6 与场景线的关系

`secarch-scenario-parser-differential`（25 条，2026-12-04 已落盘）是这条线的端到端
发布单元：消费 `secarch-canonicalization`、`secarch-adapter-httpproxy` 与
`secarch-mediation`，逐条 `Captured` 七条向量（`TM-PD-AUTHZ-BYPASS`、
`TM-PD-DOUBLE-DECODE`、`TM-PD-ROUTE-CONFUSION`、`TM-PD-CACHE-POISON`、
`TM-PD-SMUGGLING`、`TM-PD-CASE-FOLD`、`TM-PD-MERGED-SLASH`），在
`DeploymentTriple{java, python, go}` 三套严格配置上产出「代理 → 框架 → 应用」
四层结论（6 条规范化性质 + 3 条后端实例 + 聚合 `all-properties`）。
引用该场景的版本门槛仍按 §9.4 只取矩阵 §13 的 `verified` 行。

---

## 10 专题：适配器与场景包在三前提体系中的地位

本文 §1.2 已给出三前提的证明论地位。按 `packs/` 的实际分层再明确一次——**同一条
三前提链在不同包层承担不同义务**，引用时不能混层。

### 10.1 分层义务表

| 包层 | 登记/证明什么 | 不证明什么 | 典型条目 |
|------|---------------|------------|----------|
| 理论包（theory） | 证 `MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers ⇒ Invariant`（条件式）；给 witness 与区分力 | 不证 `MechanismCorrect`（它是 TCB 假设）；不绑定具体实现 | `isolation.no-cross-read`、`canonicalization.canonical-agreement` |
| 适配器包（adapters） | ① 把上游 `MechanismCorrect` 登记为 `.mechanism` 前提（owner/evidence/validUntil/ifFalse）；② 证明具体实现的 `ConfigMatches`（≥2 算法配置）；③ 用已证 config 引理实例化上游不变量 | 不证机制实现正确；不证威胁枚举完整 | `adapter.container-no-cross-read`、`adapter.httpproxy-strict-java-config-matches` |
| 场景包（scenarios） | ① 证 `ThreatModelCovers`（逐条 `Captured`）；② 用配置常量/类型参数做端到端组合证明；③ 登记部署前提（`A-DEPLOY-*`）并映射七类前置条件 | 不发明不受理论约束的不变量；不把机制假设藏进定理 | `scenario.gateway-authn-auth-binding`、`scenario.multitenant-all-properties` |

### 10.2 适配器为什么只留 `hMech` + `hCover`

`ConfigMatches` 在适配器里**是已证命题**（`ConfigMatches.lean` 的具体引理，如
`strictIsoConfigMatches`）。若实例化定理再收一个 `hCfg : ConfigMatches …` 参数，
等于把已证义务转嫁给消费方；检查器不分析参数使用，这类装饰性前提由 P3 评审退回。因此正确写法是：

```lean
theorem adapter_x_no_cross_read_instantiated
    (hMech : Isolation.MechanismCorrect M cfg)     -- 登记的前提（不证）
    (hCover : ThreatModelCovers M.step tm)          -- 场景/适配器覆盖定理
    : Invariant … :=
  Isolation.no_cross_read M cfg tm hMech strictConfigMatches hCover
             -- ↑ 已证配置匹配引理在证明体内消去 hCfg
```

`Entry.premises` 仍登记三条：`hMech`、config 前提（`binder` 指已证引理名）、`hCover`。
这样账本完整、签名不虚胖、检查器可核对。

### 10.3 场景为什么用配置常量而不是虚构 `hCfg`

场景要覆盖**多种真实部署组合**（不同 IdP、不同算法、不同租户配置），所以把配置
作为**类型参数/常量**（如 `(idpCfg : IdentityConfig)`、`gatewayTrustCfg`）在定理里
量化，而不是要求调用方再提供 `ConfigMatches` 证明：

```lean
theorem scenario_gateway_authn_auth_binding
    (idpCfg : IdentityConfig)                          -- 配置常量消费
    (hMech : TrustBoundary.MechanismCorrect gatewayTrustMech gatewayTrustCfg) :
    Invariant (attackClosure idpCfg) (scenarioInit idpCfg)
      (fun s => TrustBoundary.AuthBinding gatewayTrustMech gatewayTrustCfg s.gateway) := …
```

规则：

- 场景定理签名中**不出现**未经证明的 `hCfg`；若确有未证配置假设，必须登记为
  `Premise`（`.config`/`.binding`/`.hypothesis`）并在 `premises` 中映射。
- 场景的机制前提可以是多个上游 `MechanismCorrect`（如多租户场景同时登记 k8s 与
  container 的机制前提），每个都必须有 owner/证据。
- 场景 `Coverage.lean` 的 `ThreatModelCovers` 证明是场景层的核心义务；只有端到端
  定理而没有覆盖定理，等于没有威胁模型（§6）。

### 10.4 审查清单（P3 补充）

适配器：

1. 机制前提是否登记了 owner、证据、有效期与 `ifFalse`（不是只写一句「实现可信」）。
2. `ConfigMatches` 是否覆盖 ≥2 个算法/实现配置，且每个都有具体配置快照。
3. 实例化定理是否误把已证配置引理写成参数（签名虚胖）。
4. README 版本适用性表是否与 `Compat.lean`、版本矩阵 `verified` 行一致。

场景：

1. 每个威胁向量是否有 `Captured` 定理，未覆盖项是否标 OUT-OF-SCOPE/DEFERRED。
2. 端到端定理是否只组合上游结论，没有自创不变量。
3. 配置常量是否有来源与核对方式；未证配置假设是否入账本。
4. 结论等级是否被适配器 `modelChecked` 上限压住（最高 A 档），是否误写成「实现已验证」。

---

### 10.5 包引用结论的等级与 A→S 升级

定理包是 L2 模型证据，`modelChecked` 不等于实现已验证。引用包得出的结论档位按 [method.md](method.md) §1.5 的 S1–S9 判；**定理包本身通常只能到 A 档（理论最高档）**，升 S 必须补齐 S8 实现级验证与 §1.6 净收益门。与包相关的前提，证据要求如下（`premises` 每条都要能落到证据文件）：

| 包内前提 | 常见当前证据 | S 档要求（A→S 补什么） | 验收方式 |
|---|---|---|---|
| `.mechanism`（适配器登记的 `MechanismCorrect` 迁移前提） | E1：理论包参考机制 + 代码审查 | E2：运行时审计 / 抓包 / 红队，或独立复跑证明真实机制与模型契约一致；至少一条 I≥I2 | 适配器 README「机制证据」列；审计日志或抓包命令 + `valid_until` |
| `.config`（`ConfigMatches` 的部署快照） | E1：配置单测 / 快照 | E2：生产配置漂移监测或独立复跑快照比对；I≥I2 | 配置审计命令 + 快照 SHA-256；证书 §7 |
| `.hypothesis`（`ThreatModelCovers` 的威胁模型完备性） | 包内威胁模型下界 | 实测覆盖 100%：威胁清单版本 + SHA-256、逐向量 `Captured`、`out_of_scope` 为空 | 证书 §9；`coverage.py`；包 `Coverage.lean` |
| `.version`（`Compat` 版本门槛） | 矩阵 `verified` 行 + 版本命令 | E2：生产实际版本采集（非清单假设）+ 独立复核；过期重采 | `compat` 三态裁决 + 采集命令；矩阵对应行 |
| `.primitiveAssumption`（密码原语不可攻破） | 基础假设，无证据可升 | **不能靠证据升 S**：需独立密码评审 + 算法敏捷性 E2 实测，且在结论中保留为基础假设（仍有条件） | 密码评审记录 + 两套算法配置实测 |
| `.tcb`（TCB 边界） | 架构说明 | E2：TCB 清单与实现一致性审计 + 独立复核 | 证书 §6/§7；审计报告 |

规则：

1. `evidenceSubject = model` 的条目**不得**当实现级 E3 绑定直接升 S（[method.md](method.md) §5.1）。
2. 引用包的证明书必须写清"结论档位受哪条包前提压住"，并把未满足项转 `deficit`（owner / due / closing_evidence）。
3. 只有一个包时不要宣称 S；S 需要"模型证明 + 现实证据 + 实现级验证 + 非作者评审"齐全。
4. 场景包聚合结论的档位 = 各分量机制前提中**最弱**者，与包数量无关；上游适配器是 `modelChecked` 时，场景最高 A（除非机制证据按上表补到 E2 且补齐 S8 实现级验证）。

**升级验收清单（报告携带模板，按 [method.md](method.md) §1.5 的 S1–S9 逐项填）**

| # | 验收项 | S 档门槛 | 当前状态 | 证据指针 / 复跑命令 | Owner | due | closing evidence |
|---|---|---|---|---|---|---|---|
| S1 | 真值 | `claim_status=proved` | `<满足/未满足/不适用>` | 证书 §0；`make proof` | `<角色>` | `<YYYY-MM-DD>` | `<补齐判据>` |
| S2 | 检查完整 | 关键 PO 全 proved、非空虚 + 区分力 | | 证书 §8/§10 | | | |
| S3 | 公理干净 | 公理 ⊆ 白名单、无 `sorryAx` | | 证书 §8 | | | |
| S4 | 覆盖实测 | measured=true、100%、`out_of_scope` 空 | | 证书 §9；`coverage.py` | | | |
| S5 | 现实证据 | 关键假设 ≥E2、一条 I≥I2、均在有效期 | | 证书 §7/§11 | | | |
| S6 | 独立评审 | 非作者 I≥I2 + COI | | `review.md` | | | |
| S7 | 前置条件 | P1–P7 无硬缺口、V4 无阻断 | | 证书 §2；review V4/V5 | | | |
| S8 | 实现级验证 | 证明↔代码/版本绑定可复核（E3 绑定候选） | | 证书 §8/§11；绑定证据 | | | |
| S9 | 决策与报告 | `decision=go`、反例四类、无 open defeater、净收益为正、三处一致 | | 证书 §10/§13；§1.6 净收益表 | | | |

**一句话验收结论**：`当前等级 A；距 S 未满足 <n> 项：<点名技术点/前提>`。

---

## 11 与其它文档

| 文档 | 用途 |
|------|------|
| [theorem-pack-format.md](theorem-pack-format.md) | 字段、布局、lock、引用串、引用记录 schema |
| [theorem-pack-guide.md](theorem-pack-guide.md) | S0–S9、双轨规则、适配器选型、密码学规则、评审清单 |
| [theorem-pack-catalog.md](theorem-pack-catalog.md) | 19 包总览、条目/定理数、依赖图、引用示例 |
| [theorem-taxonomy.md](theorem-taxonomy.md) | 分类登记与包级 layer 保留值 |
| [open-source-version-matrix.md](open-source-version-matrix.md) | 版本门槛来源（§13 解析差异线的 verified/draft 行） |
| [../packs/SPEC.md](../packs/SPEC.md) | 包结构、Interface 固定符号、构建命令、写入边界 |
| [../packs/core/SecarchCore/Compat.lean](../packs/core/SecarchCore/Compat.lean) | 能力与版本门槛的三态裁决实现 |
| [../packs/core/SecarchCore/Threats.lean](../packs/core/SecarchCore/Threats.lean) | 威胁向量与覆盖定理实现 |
