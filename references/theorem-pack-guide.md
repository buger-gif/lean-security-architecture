# 定理包使用与维护指南（v1.3）

> 消费方看 §1、§4、§6；创作方看 §2、§3、§7；评审方看 §5、§9；排错看 §10。
>
> 格式定义见 [theorem-pack-format.md](theorem-pack-format.md)；
> 正确性语义、三前提与门禁 P0–P4 见 [theorem-pack-correctness.md](theorem-pack-correctness.md)；
> 标准包目录见 [theorem-pack-catalog.md](theorem-pack-catalog.md)；
> 分类与已有资产见 [theorem-taxonomy.md](theorem-taxonomy.md)；
> 工程结构与写入边界见 [../packs/SPEC.md](../packs/SPEC.md)；
> 可构建骨架见 [../assets/templates/lean-theorem-pack/README.md](../assets/templates/lean-theorem-pack/README.md)。

定理包是 Lean 工程：消费就是加 Lake 依赖后 `import`，创作就是写 Lean 定理并按格式补 `entries` + 前提账本。v1.3 起标准包统一放在 `packs/`，分理论包、适配器包、场景包三类；v1.0 的独立单包仍可作为教学与单点复用形态存在。

本指南不重复格式字段定义；字段语义以 [theorem-pack-format.md](theorem-pack-format.md) 为准。

---

## 1 五分钟上手（消费方）

### 1.1 两种接入形态

**形态 A：`packs/` 家族（推荐）**。在消费方 `lakefile.lean` 中按依赖方向引用：

```lean
require secarch_core from "../core"
require secarch_isolation from "../theory/secarch-isolation"
require secarch_adapter_container from "../adapters/secarch-adapter-container"
```

**形态 B：独立单包**。把包目录复制到业务仓库的 `vendor/` 并以固定 tag 检出，或在 `lakefile.lean` 中按路径引用；独立单包不参与家族双轨发布规则，引用时注明其 `formatVersion`。

### 1.2 最小示例

```lean
import SecarchCore
import SecarchIsolation

-- 元理论与核心条目的定理可以直接调用
#check SecarchCore.reachable_step
#check SecarchCore.invariant_of_init_and_step
#check SecarchCore.pack
```

```lean
-- 引用条目：用定理证明自己的义务（前提要作为参数传入）
example (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : SecarchIsolation.MechanismCorrect M cfg)
    (hCfg : SecarchIsolation.ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (SecarchIsolation.Invariant M cfg) :=
  SecarchIsolation.Theorems.Isolation.no_cross_read M cfg tm hMech hCfg hCover
```

### 1.3 阅读顺序

1. **`Pack.lean`**：包覆盖什么领域（`PackMeta`）、有哪些条目、状态与证据等级。
2. **`Entry.premises` + 前提账本**：定理依赖哪些未证假设；`ifFalse` 是否引用了你在乎的不变量；证据是否在有效期内。
3. **`satisfiableBy` / `discriminates`**：结论是否空虚、有没有区分力。
4. **`pack-meta.lock.json`**：签名锁、威胁覆盖映射、能力门槛（机器可读，评审看 diff）。
5. **对应层证明文件**：命题与证明正文（可选，通常评审才读）。
6. **`Audit.lean`**：公理审计覆盖；**README**：版本适用性表、选型判断表、排除范围。

> 不要用 `#eval` 读元数据（包内禁止求值）；用 `#check`/`#print` 或直接读 `pack-meta.lock.json`。

### 1.4 先别做的事

- 不要把条目数量当质量；先看 `status`、`evidenceSubject`、`reviewedAt`。
- 不要跳过 `premises` 直接抄引用串；三前提不满足时引用无效。
- 不要引用 catalog 中标记「规划/draft」的条目。
- 不要把 `modelChecked` 讲成实现已验证。

### 1.5 评审时选包：问题 → 包 → 必查

从你要主张的**机制/不变量**出发定位候选包，而不是从包名出发。包 id 与条目数以 [theorem-pack-catalog.md](theorem-pack-catalog.md) §1 为准；下表只给起点，不给结论。

| 你在评审里要主张什么 | 先看哪些包 | 引用前重点核对（§6.2） |
|---|---|---|
| 跨边界访问不可达（越权、绕过、提权） | 理论包 `secarch-isolation`；容器/K8s → `secarch-adapter-container`、`secarch-adapter-k8s`；多租户 Agent 拓扑 → `secarch-scenario-multitenant-agent` | 机制前提（mechanism/tcb）有 owner 与证据、威胁在向量表内且有 `Captured` 定理、版本门槛 |
| 带效果的操作都经中介，没有旁路 | 理论包 `secarch-mediation`；网关/代理 → `secarch-adapter-gateway`、`secarch-adapter-httpproxy`；网关鉴权拓扑 → `secarch-scenario-gateway-authn` | `required` 配置实测、未覆盖路径、`gate` 只说明机制存在 |
| 权限只减不增，hook 不引入未中介效果 | 理论包 `secarch-capability`、`secarch-hook`；容器/Agent 插件 → `secarch-adapter-container`、`secarch-adapter-agentplugin` | 前提 `ifFalse` 是否闭合、hook 完备性条目状态 |
| 解析差异不造成绕过（URL 规范化、CL/TE） | 理论包 `secarch-canonicalization`；反向代理 → `secarch-adapter-httpproxy`；解析差异拓扑 → `secarch-scenario-parser-differential` | 配置快照可追溯、差异建模是否覆盖你的向量、`reviewedAt` |
| 身份/凭证绑定不可转移（sub、audience、OIDC） | 理论包 `secarch-trust-boundary`；身份组件 → `secarch-adapter-identity`；`secarch-identity-binding`（候选） | 候选状态（未达 ≥2 适配器消费）、`primitiveAssumption` 登记 |
| 审计可归因、记录不可篡改 | `secarch-audit-integrity`（候选） | 候选状态、`machineChecked` 是否有实现证据 |
| 授权内滥用、欺诈、误操作要有界 | 定理包不直接下结论：[governance-assurance.md](governance-assurance.md) + [method.md](method.md) §17 | 七环是否闭合、制度四问、有界接受 11 项 |

读法：先按左列定位到候选包，再到包 README 的版本适用性表与选型判断表确认「你的版本上哪条适用」，最后按 §6.2 七核对判断「能不能引用」。候选包（`secarch-identity-binding`、`secarch-audit-integrity`、`secarch-governance`）未达 ≥2 适配器消费门槛，只能作为方向与假设来源，不能当已发布依据；引用一律写 `<pack-id>@0.1.0#<entry-id>` 并带 `reviewedAt`。

---

## 2 双轨开发规则（v1.3 新增）

v1.3 的发布单元不是单个包，而是**三条线并行**：理论包（抽象机制与不变量）、适配器包（真实机制实例 + 配置快照 + 假设账本）、场景包（具体威胁与端到端组合）。一个包单独存在不算完成。

### 2.1 一次交付三件套

| 轨道 | 交付物 | 证明内容 | 不证内容 |
|------|--------|----------|----------|
| 理论包 | `theory/<line>` | 不变量、组合定理、覆盖桥 | 具体实现是否遵守机制 |
| 适配器包 | `adapters/<line>-<upstream>` | `ConfigMatches` 实例、实例化定理、前提账本 | 实现漏洞、配置漂移 |
| 场景包 | `scenarios/<scenario>` | 具体威胁逐条 `Captured`、端到端结论、版本适用性 | 枚举完整性（人审） |

### 2.2 硬规则

1. **理论包被 ≥2 个适配器消费才允许发布**。只有一个适配器意味着理论可能被这个适配器的实现细节「带偏」；两个以上才能说明抽象层可复用。发布前在 catalog 中登记消费关系。
2. **依赖只向左**：`scenarios → adapters → theory → core`，禁止反向依赖；**适配器之间不得互相依赖**（否则假设边界共享，无法单包审阅）。
3. **接口收敛**：`Interface.lean` 暴露给适配器的操作不超过约 10 个；接口越大，适配成本与误用面越大。
4. **三前提缺一不可**：条目定理形状与证明论地位只写一处——[theorem-pack-format.md](theorem-pack-format.md) §4.1 与 [theorem-pack-correctness.md](theorem-pack-correctness.md) §1.2；适配器登记机制前提，场景证明覆盖前提。
5. **先理论、后适配器、再场景**：理论包的 `Interface.lean` 冻结后才能并发写适配器；场景必须等至少一个适配器实例化定理可用。
6. **每包独立可构建**：理论包只依赖 `core`；适配器可依赖理论包；场景可依赖适配器与理论包。每个包有独立 `Audit.lean` 与 `pack-meta.lock.json`。
7. **发布以 tag + lock 为准**：目录登记与引用串只指向已发布 tag；`draft/规划` 条目不得引用。
8. **不写内部信息**：上游版本用公开版本号，不写内部项目名、主机名、人员。

### 2.3 角色与写入边界

- 包作者：只写自己包目录；跨包修改（`core`、`SPEC`、工具、文档）走对应责任人。
- 工具线：`packs/scripts/` 与仓库 `scripts/` 下的薄包装入口（两者等价）。
- 文档线：`references/` 下的定理包系列文档、版本矩阵。
- 发布负责人：汇总 P0–P4 结果、生成 tag、更新 catalog/taxonomy/CHANGELOG。
- 写入边界的权威定义见 [../packs/SPEC.md](../packs/SPEC.md) §12；本文不复述目录归属细节。

### 2.4 波次概览

家族按「先核心与三条主线、再扩展线」推进，20 个包已于 2026-12-07 全部落盘：
1 core + 9 理论 + 6 适配器 + 4 场景（目录见 [theorem-pack-catalog.md](theorem-pack-catalog.md)）。
其中 `secarch-identity-binding`、`secarch-audit-integrity` 与 `secarch-governance` 为候选包，尚未达到 §2.2
「≥2 个适配器消费」的发布门槛。

- **波次 1**：`core`；`isolation`（容器/多租户）、`hook`（Agent/插件）；对应适配器 `container`、`k8s`、`agentplugin`；场景 `multitenant-agent`。
- **波次 2**：`mediation`、`capability`、`trust-boundary` 三条线；适配器 `gateway`、`identity`；场景 `gateway-authn`、`agent-plugin`。
- **波次 3（解析差异线）**：理论 `canonicalization`（6 条）→ 适配器 `httpproxy`（9 条）→ 场景 `parser-differential`（25 条）。顺序不可颠倒：理论包先给
  `CanonicalAgreement`/`NoSmuggling` 等不变量，适配器才能证明 `ConfigMatches` 并实例化，
  场景再逐条 `Captured` 形成端到端结论（节奏见 §3.11）。

- **波次 4（身份与审计线）**：理论 `identity-binding`（9 条）、`audit-integrity`（3 条）；
  同时 `mediation` 增加失败分支 4 条（缺策略/PDP 错误/观察模式/仅开关 fail-open）。
  两包暂无适配器消费者，按 §2.2 登记为候选，不得对外声称「已发布」。

波次划分只影响排期，不降低发布门槛：任何波次都必须满足 §2.2 的全部硬规则。

---

## 3 S0–S9 工作流

### 3.1 总览

| 步骤 | 名称 | 主要产出 | 通过门禁 |
|------|------|----------|----------|
| S0 | 选线与锚定 | 线卡（机制、两个以上锚定适配器、威胁来源） | 立项评审 |
| S1 | 威胁表 | 理论抽象向量 + 场景具体向量（带来源） | 评审（T1/T2） |
| S2 | 抽象模型 | `Model.lean`：`RawStep` 过近似 + `Authorized` guard + bridge（或状态机 + `Violation`） | P0 |
| S3 | 三前提 Lean 化 | `Interface.lean`：`Mechanism`/`Config`/`MechanismCorrect`/`ConfigMatches`/不变量 | P1 |
| S4 | 不变量与条目定理 | `Theorems/<Line>.lean`：三前提形状、可证伪陈述 | P1 |
| S5 | 伴随定理 | `Companions.lean`：witness、区分力、机制/配置必要性、progress | P2 |
| S6 | 适配器 | `Snapshot`/`ConfigMatches`/`Assumptions`/`Compat`/实例化定理 | P1、P2、P4（门槛） |
| S7 | 场景 | `TM`/`Coverage`/`Scenario`：逐条 `Captured`、端到端、排除项 | P1、P2、P4 |
| S8 | 锁与评审 | `pack-meta.lock.json`、`reviews/<entry-id>.md` | P1、P3 |
| S9 | 发布 | tag、catalog/taxonomy 登记、CHANGELOG、版本矩阵 | 发布评审 |

### 3.2 S0：选线与锚定

- 选择一条机制线（如隔离、完全中介、钩子完整性、能力放大）。
- **锚定规则**：至少找到 2 个真实适配器（上游组件 + 部署形态）才立项；找不到第二消费者说明抽象可能只服务单一实现，先不发布理论包。
- 产出线卡：机制、典型失败模式、锚定适配器、威胁来源、预期不变量。
- 门禁：线卡评审通过才进入 S1。

### 3.3 S1：威胁表

- 理论包列**抽象向量**（机制可能被攻击的类别），场景包列**具体向量**（该部署的攻击路径，带来源）。
- 每条向量写 `id`、来源、攻击谓词意图；未覆盖项当场标注 OUT-OF-SCOPE/DEFERRED 及理由。
- 威胁来源只写公开内容（攻击面分类、公开威胁建模方法、CVE 等），不写内部情报。
- 门禁：T1/T2 初评；威胁表进 README 与评审卡第 4 段。

### 3.4 S2：抽象模型

- `RawStep` 是过近似（攻击者可发任意事件）；`Authorized` 是独立谓词；二者不得混在一个构造子里（见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §5）。
- 若用状态机建模，显式定义 `Violation` 与可观察投影；若用转移系统，定义 `step` 与初始化。
- 产出 `Model.lean`；本步骤只要求 P0（能构建、无 `sorry`/额外公理），不要求定理已成立。

### 3.5 S3：三前提 Lean 化

- `Interface.lean` 暴露固定符号：`Mechanism`、`Config`、`MechanismCorrect`、`ConfigMatches`、不变量；名称与类型稳定，供适配器实例化。
- `MechanismCorrect` 只声明不证；`ConfigMatches` 可证（适配器给实例）。
- 条目定理按三前提形状写（格式文档 §4.1）。
- 门禁：P1（签名、前提映射、账本合法性）。

### 3.6 S4：不变量与条目定理

- 每条不变量对应一个 `Entry`；定理陈述必须可证伪，文案与形式陈述逐词对齐。
- 优先证明结构性性质（默认拒绝、完全中介、撤销完备、无能力放大），再证业务性质。
- 门禁：P1；同时开始准备 S5 的 witness 与反例。

### 3.7 S5：伴随定理

- `satisfiableBy`：具体实例证明前提可满足（不是空洞存在）。
- `discriminates`：放松前提/换错配置/去掉机制假设后结论不成立的反例。
- 机制必要性、配置必要性、progress（理论包各至少一条）。
- 门禁：P2；每条 `modelChecked` 安全性质至少 1 个区分力反例。

### 3.8 S6：适配器

- 建立机制实例：上游组件、配置项、`Snapshot`（可哈希的配置快照）。
- `ConfigMatches`：至少两种算法配置各一个实例；密码学算法必须作为配置项列出，不得硬编码进定理陈述。
- `Assumptions.lean`：机制前提（`kind := .mechanism`）与密码学原语假设（`kind := .primitiveAssumption`），带 owner/evidence/validUntil/ifFalse。
- `Compat.lean`：能力 id、组件、最低版本、check、fallback、blocked；README 版本表给 source 与 verified/draft。
- 门禁：P1、P2；P4 的版本门槛部分在这一步准备。

### 3.9 S7：场景

- `TM.lean`：具体威胁向量（来源 + 攻击谓词）。
- `Coverage.lean`：逐条证明 `Captured`；覆盖集合闭合；排除项标注理由。
- `Scenario.lean`：组合适配器实例化定理与理论覆盖定理，得到端到端结论；不得发明不受理论包约束的不变量。
- README：威胁表、适用/排除范围、版本适用性（门槛/实测/裁决/降级）。
- 门禁：P1、P2、P4。

### 3.10 S8–S9：锁、评审与发布

- S8：生成 `pack-meta.lock.json`（不手写）；按评审卡 8 段完成 P3；非作者签署；每理论包至少 1 次红队评审。
- S9：打 tag；更新 catalog（版本/条目数/消费关系）、taxonomy 索引、CHANGELOG；发布记录写明 P0–P4 结果与已知限制。
- 发布不是终点：`reviewedAt` 超过 12 个月或上游变更时回到 S3/S6 复审。

### 3.11 新增一条机制线的实际节奏（以 canonicalization 为例）

新增一条理论线不是「写一个包」，而是 S0–S9 的三段推进；解析差异线（`canonicalization`
→ `httpproxy` → `parser-differential`）的已验证节奏如下：

| 阶段 | 产出 | 依赖顺序与判据 |
|------|------|----------------|
| ① 理论线（S0–S5） | `secarch-canonicalization`：`Interface.lean`（`Mechanism`/`Config`/`CanonicalAgreement`/`NoCacheConfusion`/`NoSmuggling` 等）、`Theorems/`（6 条：idempotent、canonical-agreement、no-differential-bypass、no-route-confusion、no-cache-confusion、no-smuggling）、`Companions.lean`（witness + 区分力 + 机制/配置必要性） | 先定不变量与威胁向量；`MechanismCorrect` 只声明不证；P1/P2 过。此时**没有任何适配器可引用**。 |
| ② 适配器（S6） | `secarch-adapter-httpproxy`：`Model`/`Snapshot`/`ConfigMatches`（Java、Python、Go 三套严格配置）/`Assumptions`（机制前提 + `A-STD-*` 规范前提）/`Compat`（15 能力）/实例化定理（9 条） | 必须等①的 Interface 与条目稳定；`ConfigMatches` 至少两种后端配置（本例三套）并逐一给出配置快照；`Compat` 只引版本矩阵 §13 的 `verified` 行。此阶段可发布适配器条目，但**尚不能对外声称端到端覆盖**。 |
| ③ 场景（S7） | `secarch-scenario-parser-differential`（25 条，已落盘）：`TM`/`Coverage`/`Scenario`，把编码斜杠、点段、尾斜杠、路由混淆、缓存键、CL/TE 走私帧逐条 `Captured`，形成「代理 → 框架 → 应用」四层端到端定理 | 依赖②的适配器结论 + 理论包覆盖定理；`TM-PD-*` 七条向量全部有 `captured-*` 条目，三后端严格实例（`strict-java`/`strict-python`/`strict-go`）各给聚合结论；未覆盖项标 OUT-OF-SCOPE/DEFERRED。 |
| ④ 发布（S8–S9） | 每包 lock、评审卡、tag；catalog/taxonomy/CHANGELOG 更新 | 三包分别过 P0–P3；`canonicalization` 发布前需 ≥2 个消费者（httpproxy + parser-differential）满足 §2.2 硬规则。 |

节奏要点：

- **不要三线并行开工**：理论包的条目 id/不变量改名会让适配器与场景返工；先冻结
  `Interface.lean` 与 `Pack.lean` 条目，再开下游。
- 适配器阶段发现的语义问题（如某后端对 `%2f` 的行为与规范不一致）**回写理论包**
  的假设或威胁向量，不要在适配器里私自加不变量。
- 场景阶段只组合与 `Captured`，不新造不变量；发现端到端不可证时，回到②改配置
  或回到①改模型，并记录原因（R10 反例优先）。

---

## 4 适配器选型流程（v1.3 新增）

选型的目标不是「选一个包」，而是回答：**在公司的实际基建版本上，哪个条目适用、适用到什么程度、缺什么、结论能写多高**。

### 4.1 输入

- 目标环境清单：内核版本、容器运行时、Kubernetes 版本、网关/身份组件版本、Agent/插件运行时版本。
- 公司发行版水位：发行版默认内核（RHEL/Ubuntu/Debian 等）与 backport 情况。
- 部署形态：单机/多租户、是否多集群、是否共享内核、网络模型、身份协议。
- 业务威胁清单：来自威胁建模的向量（用于对齐场景 `TM.lean`）。

### 4.2 五步流程

```text
① 版本盘点 → ② 能力探测 → ③ 条目匹配 → ④ 降级/阻断判定 → ⑤ 记录与结论
```

1. **版本盘点**：把目标环境的实际版本写进选型表（不是「大概 5.x」）；对每个版本标注发行版与 backport。
2. **能力探测**：对适配器 `Compat.lean` 中每个能力执行 `check`（或等价探测），得到 `Bool` 结果；再按 `Capability.verdict` 得到 `applicable`/`degraded`/`noGo`。
3. **条目匹配**：用 `Entry.requires` 与 `Entry.versions` 过滤候选条目；`noGo` 能力对应的条目不进入候选。
4. **降级/阻断判定**：`degraded` 能力查适配器 README 的降级路径；有降级条目则改引降级条目并降低结论等级；无路径则 no-go。
5. **记录与结论**：把版本、能力裁决、引用串、降级路径、结论等级写入 `citations.lock.json` 与证明书证据表；缺分量视为未完成选型。

### 4.3 选型判断表模板

| 能力 id | 组件 | 门槛 | 实测版本 | 裁决 | 降级路径 | 受影响的条目 | 结论 |
|---------|------|------|----------|------|----------|--------------|------|
| `landlock` | Linux | 5.13 | 5.15（Ubuntu 22.04） | applicable | — | `isolation.*` | 可引用 |
| `seccomp-user-notify` | Linux | 5.0 | 4.18（RHEL 8） | degraded | seccomp 基础过滤 | `hook.*` | 引用降级条目，结论降级 |
| `k8s.psa` | Kubernetes | 1.25 | 1.24 | noGo | — | `mediation.*` | 不引用，方案改配或升级 |

### 4.3.1 解析差异线：nginx + 后端组合怎么选

这是 20 包口径下最常被问的选型：**代理与后端各有一套解析器**，必须选「规范化 +
适配器」而不是只选后端框架包。先按部署组合定位，再按矩阵 §13 的 `verified` 行
核对门槛（`minVersion` 以矩阵行为准；下表只给选择关系，不抄版本号）：

| 部署组合 | 首选理论包 | 首选适配器 | 必查矩阵 §13 行（必须 verified） | 何时不适用/降级 |
|---|---|---|---|---|
| nginx 反代 + Tomcat（Servlet） | `secarch-canonicalization` | `secarch-adapter-httpproxy`（条目 `adapter.httpproxy-strict-java-config-matches`） | `uri.rfc3986`、`http.rfc9110`、`http.rfc9112`、`nginx.uri-normalization`、`nginx.merge-slashes`、`nginx.proxy-pass-uri`、`servlet.path-processing`、`tomcat.encoded-solidus` | Tomcat 的 `encodedSolidusHandling`/`allowEncodedSlash` 组合与理论假设不一致时，先改配置再引用；`tomcat.path-params` 仍为 draft，不得作为证据 |
| nginx 反代 + Spring Boot | 同上 | 同上 | 追加 `spring.pathpattern`、`spring-security.cve-2023-34034`（修复线 6.1.2/6.0.5/5.8.5/5.7.10/5.6.12） | Spring Security 低于修复版本时该行不可引用（先升级）；`PathPattern` 与 `AntPathMatcher` 混用需单独确认 |
| nginx 反代 + Django/Flask（Python） | 同上 | 同上（条目 `adapter.httpproxy-strict-python-config-matches`） | `pep3333.path-info`、`django.append-slash`、`django.path-normalization`、`werkzeug.merge-slashes`、`werkzeug.strict-slashes`、`flask.canonical-slash` | `django.encoded-slash`、`wsgi.path-decoding`、`flask.merge-slashes` 为 draft；若必须依赖，登记为假设并降低结论等级 |
| nginx 反代 + Go（1.22+） | 同上 | 同上（条目 `adapter.httpproxy-strict-go-config-matches`） | `go.servemux-1.22`、`go.url-path`、`go.path-clean`、`nginx.uri-vs-request-uri` | Go < 1.22 无 `ServeMux` 新语义时，`go.servemux-1.22` noGo；改用降级条目或升级 |
| 无代理单体（框架直接对外） | 理论包仍可作模型参考 | 无（不引 httpproxy） | 只引框架相关的 `verified` 行 | 没有「两跳解析」时 `CanonicalAgreement` 退化为单跳自洽；不要为凑数引适配器 |
| 其它代理（HAProxy/Apache httpd） | `secarch-canonicalization` | `secarch-adapter-httpproxy`（当前只覆盖 nginx 配置，其它代理仅复用理论条目） | `haproxy.normalize-uri`、`httpd.merge-slashes`；`httpd.location-decode` 为 draft | 适配器无该代理的实例化条目时，只能引理论条目 + 自行补配置论证（升级为新的适配器任务） |

选型结论必须落到 `citations.lock.json`：包/条目、矩阵行 id、裁决、降级路径；只写
「用了 nginx 所以安全」不属于选型（见 correctness §9.5）。

### 4.4 输出与记录

- `citations.lock.json` 的 `versions`/`features` 分量是选型的正式记录；评审看账本，不看口头说明。
- 证明书「范围与排除」节写清：适用版本、降级路径、no-go 项、残余风险。
- 选型结论随上游升级/发行版变更重新核对；不得沿用旧结论。

### 4.5 常见错误

| 错误 | 后果 | 正确做法 |
|------|------|----------|
| 只看上游版本号，忽略发行版 backport | 误判 `noGo` 或误判 `applicable` | 版本表登记发行版与补丁来源 |
| 用 `gate` 证明性质 | 把「机制存在」当「性质成立」 | `gate` 只说明版本能力；性质看条目 |
| `degraded` 仍按原等级写结论 | 结论等级虚高 | 降低结论等级并写降级路径 |
| 不核对 `required` 配置项 | 机制实际未启用 | 逐项执行 `check` 并记录快照 |
| 能力 id 悬空（`Entry.requires` 在 Compat 不存在） | P4 失败 | 补 `Compat.lean` 或修正条目 |

---

## 5 密码学与算法敏捷性（v1.3 两条规则）

密码学原语不建定理线、不证安全性；定理包对密码学的处理只有两条规则。

### 5.1 规则一：原语基础假设登记为 `primitiveAssumption`

- 对称加密、公私钥签名、AEAD、KDF、哈希的抗性属于**基础假设**，不证、不要求实现证据。
- 在适配器 `Assumptions.lean` 中登记 `Premise(kind := .primitiveAssumption)`：写清 `statement`（假设存在抗 X 的原语）、`owner`、`ifFalse`（算法退役/更换的处置说明）、`validUntil`（可空）。
- 定理陈述中不得出现具体算法名或「AES-GCM 安全」这类断言；只能出现「假设原语满足某性质」的谓词或配置参数。
- 引用记录必须写明假设 id 与算法配置，评审卡第 8 段另签「原语基础假设 + 算法可更换性」。

### 5.2 规则二：双算法 `ConfigMatches` 证明算法可更换

- 适配器至少对两种算法配置各证一次 `ConfigMatches` 实例（如 TLS 两种套件、两种 AEAD、两种签名算法）。
- 算法名、套件名、KDF 参数只能作为 `ConfigItem`/`VersionConstraint`/适配器参数出现；证明结构不得因算法变化而重写。
- 两种实例都要进 `Audit.lean` 与 `pack-meta.lock.json`；只证一种算法说明证明与算法绑定，算法退役时整个包失效。
- 配置项中必须列全算法类配置（TLS 套件、JWT alg、AEAD、KDF），不得依赖默认值。

### 5.3 算法退役与复审

- 算法退役（SHA-1、TLS 1.0/1.1、弱 DH 组等）触发对应 `ConfigMatches` 实例失效；引用记录与版本矩阵给出替代算法。
- 新增算法：补一个 `ConfigMatches` 实例 + 配置项 + README 版本表，不需要改定理结构（这正是双算法规则的目的）。
- `validUntil` 到期或上游默认算法变化：复审并更新实例，不得静默沿用。

---

## 6 在证明书与结论报告中引用

### 6.1 引用格式

`<pack-id>@<pack-version>#<entry-id>`，例如：

```text
secarch-core@0.1.0#core.invariant-rule
secarch-isolation@0.1.0#isolation.no-cross-read
```

同时写清：条目 `statement` 摘要、`components`/`versions`/`configs` 核对结果、由 `status`+`evidenceSubject` 映射出的证据等级、引用记录 `citations.lock.json` 的位置。

### 6.2 引用前七核对（缺一不可）

| 核对 | 问题 | 失败后果 |
|------|------|----------|
| 可解析 | 引用串能定位到已发布 tag 的 `Entry` 吗？ | 引用无效 |
| 版本 | `pin`/`range`/`gate`/`delta` 与目标环境一致吗？低于门槛有降级结论吗？ | 条目不适用，结论作废 |
| 配置 | `required` 配置项都实测满足吗？快照哈希可追溯吗？ | 机制未启用，结论不成立 |
| 机制前提 | `premises` 中 mechanism/binding/tcb/primitiveAssumption 有 owner、证据、有效期、`ifFalse` 闭合吗？ | 假设账本缺项，结论等级不可声明 |
| 威胁覆盖 | 你的威胁在场景向量表内且有 `Captured` 定理吗？ | 模型不覆盖，引用无意义 |
| 证据种类 | `modelChecked` 配 `model` 吗？`machineChecked` 有实现证据吗？ | 证据等级被虚抬 |
| 时效 | `reviewedAt` 在 12 个月内吗？上游有影响该条目的变更吗？ | 需复审后引用 |

### 6.3 状态消费规则

| `status` | 能支撑的最高用途 | 绝不能写成 |
|----------|------------------|------------|
| `machineChecked` | 实现级证据候选（版本/配置/TCB/证据种类全对上才可作 S 档绑定） | 「本系统已证明安全」 |
| `modelChecked` | 模型级证据（A 级上限：理论最高档，条件性正确） | 「实现已证明」 |
| `formalSemantics` | 建模保真论证、元定理 | 具体系统性质成立 |
| `partiallyProved` | 只引已证子集 | 「部分证明 = 全部证明」 |
| `analysis` | E0/E1 线索 | E3 形式化绑定 |
| `proposed` | 证明义务（PO）种子 | 任何「已证明」 |
| `noPublicProof` | 缺口说明 | 证据 |

`gate` 类约束最容易误用：它只说明「机制自某版本起存在」，不说明性质成立。引用时必须在证据表写「机制存在，性质未证」。

### 6.4 常见误用与反例（v1.3 增补）

| 误用 | 反例 | 应在哪里暴露 |
|------|------|--------------|
| 把 gate 当已证 | 引用「user namespace 自 3.8 存在」证明隔离成立 | 证据表 + 评审清单 |
| 把模型证明当实现检查 | 抽象模型上的定理标成 `machineChecked`，写成「容器已证明隔离」 | `evidenceSubject` + R5 表述 |
| 缺前提映射 | 定理有 `hMech` 但 `premises` 为空，仍被引用成结论 | P1 + review card 第 2 段 |
| 越过版本门槛 | 能力 `degraded`/`noGo` 仍按原结论引用 | 选型表 + `citations.lock.json` |
| 忽略威胁枚举 | 威胁不在场景向量表内，仍声称被覆盖 | T4 + 「范围与排除」节 |
| 假 witness | `satisfiableBy` 是 `True.intro` 式空壳 | P2 + 非作者评审 |
| 算法绑定 | 只证一种算法配置，却声称算法可更换 | 双算法规则 §5.2 |
| 过期引用 | 评审停在一年前，上游已改实现 | `reviewedAt` + 上游 diff |

### 6.5 与假设账本、七类前置条件联动

证明书证据表里的每条引用，都要能对到：

- **假设账本**：机制前提/密码学假设的 owner、证据、有效期、`ifFalse`；
- **七类前置条件**（组织/平台/身份/网络/数据/运维/人员）：证明包不管的内容，逐条写 owner、验证方式、缺失后果、补齐动作；
- **结论等级**：按 §6.3 与 R5 映射，不得越级。

### 6.6 最小可引用集建议（20 包口径）

「最小可引用集」= 为了给一个部署结论提供**闭环证据链**，至少要引哪些包。原则：
优先引场景包（端到端 + 逐条 `Captured`）；没有场景时才引适配器；理论包单独不能
支撑部署结论；任何集合都必须向上闭环到 `secarch-core` 的元理论。

| 目标部署 | 最小可引用集 | 为什么不能再少 |
|----------|--------------|----------------|
| 多租户 Agent 平台（K8s + 容器） | `secarch-core` + `secarch-isolation` + `secarch-mediation` + `secarch-capability` + `secarch-adapter-k8s` + `secarch-adapter-container` + `secarch-scenario-multitenant-agent`（7 包） | 场景端到端定理依赖两个适配器的实例化定理；隔离/中介/能力三条理论线分别给不变量；core 给 `Invariant`/`ThreatModelCovers` 元理论 |
| 网关 + 身份鉴权 | `secarch-core` + `secarch-mediation` + `secarch-trust-boundary` + `secarch-adapter-gateway` + `secarch-adapter-identity` + `secarch-scenario-gateway-authn`（6 包） | 双算法（RS256/ES256）结论需要 identity 适配器两条 `ConfigMatches`；网关适配器给 `complete-mediation`；场景给 `Captured` 与端到端 |
| Agent 插件 / 工具调用 | `secarch-core` + `secarch-hook` + `secarch-capability` + `secarch-adapter-agentplugin` + `secarch-scenario-agent-plugin`（5 包） | 钩子完备性来自 hook 理论；能力子集来自 capability；插件适配器登记机制前提并实例化；场景给端到端 |
| 反向代理 + 多语言后端（解析差异） | `secarch-core` + `secarch-canonicalization` + `secarch-mediation` + `secarch-adapter-httpproxy` + `secarch-scenario-parser-differential`（5 包） | 规范化与走私帧判定在 canonicalization；鉴权与 PEP/PDP 在 mediation；httpproxy 给三套后端 `ConfigMatches`；parser-differential 给 `TM-PD-*` 七条 `captured-*`、六条性质与三后端严格实例的端到端聚合 |
| 单一机制（如只用 seccomp） | `secarch-core` + 对应理论包 + 对应适配器（视需要） | 无适配器时只能做模型内结论；有适配器时必须引其 `ConfigMatches` 与 `Compat` 裁决 |

规则：

- 「最小」指**证据闭环**，不是「少量引用」；缺任一环（机制前提、配置匹配、覆盖
  定理、版本裁决）都视为未完成选型。
- 不得引用未通过 `check_packs.py` 的包；当前 20 包均已落盘并通过
  `--all --skip-build`（2026-12-07 实测 20/20），其中 `secarch-adapter-httpproxy`
  与 `secarch-scenario-parser-differential` 的评审卡、README 版本表与包 tag 属
  发布收尾项（见 catalog §10），对外引用前确认包 tag 与评审签署。
- 最小集是起点：部署偏离场景假设时，按 §4 增补/降级/阻断，不要硬套。

---

## 7 创作与维护

### 7.1 条目生命周期

`proposed`（缺口/PO）→ 证明落地后改 `modelChecked`/`machineChecked` → 上游行为变化时新增条目并用 `supersedes` 关系（在 `Entry.id` 与 README 注明，旧条目保留可追溯）→ 过期条目在 catalog/taxonomy 索引标注「已过期，勿引用」。

条目语义变更不得复用旧 id；更正走新 id 并注明取代关系。

### 7.2 版本发布规则

- 新增条目/定理：`MINOR`；修正证明或元数据：`PATCH`；删除/改语义：`MAJOR`。
- tag 必须指向通过 P0–P3 全部检查的 commit；消费方固定 tag，不跟主干。
- 发布必须包含：`pack-meta.lock.json`、`Audit.lean` 覆盖、评审卡、README 更新。
- `PackMeta.reviewedAt` 与 CHANGELOG、catalog、taxonomy 索引同步更新。

### 7.3 评审节奏

- 每次发版前全量评审；每条目每 12 个月至少复审一次（`reviewedAt`）。
- 上游组件大版本变更（内核 6.x→7.x、Kubernetes 大版本、TLS 规范更新、MCP 规范版本变化）后，相关条目先复审再引用。
- 复审记录写进包的 `README.md`「评审记录」小节（日期 + 结论 + 变更）。
- 每个理论包至少 1 次红队评审；密码学条目另签原语假设与算法可更换性。

### 7.4 从 TOML 参考实现迁移

迁移映射见 [theorem-pack-format.md](theorem-pack-format.md) §13。迁移时顺手修三类已知问题：模型级证据错标 `machineChecked`、`entries` 与文档计数不一致、上游组件的版本/配置只写在散文里。TOML 参考实现不是 v1.3 引用对象。

---

## 8 校验（门禁命令）

命令、开关语义与负例回归的唯一维护处是
[theorem-pack-format.md](theorem-pack-format.md) §10.2–§10.4；本节保留消费方最常用的子集。

### 8.1 包检查命令

在仓库根目录（`lean-security-architecture/`）执行：

```bash
# 单包检查（构建 + 审计 + P0/P1/P2 形状 + lock 一致性）
python3 packs/scripts/check_packs.py --pack packs/theory/secarch-isolation

# 全量检查
python3 packs/scripts/check_packs.py --all

# 跳过 lake build（已有构建产物；仍跑 Audit.lean 与 #check 事实核查）
python3 packs/scripts/check_packs.py --all --skip-build

# 纯静态检查（无需 lake / 构建产物；toolchain、禁用构造扫描、P1/P2 结构）
python3 packs/scripts/check_packs.py --all --static-only

# 机器可读输出
python3 packs/scripts/check_packs.py --all --json
```

退出码：`0` 全 PASS；`1` 有 FAIL；`2` 环境/用法错误。

### 8.2 期望与失败处理

期望：

- `lake build` 成功；`Audit.lean` 覆盖 `entries`（含 witness/区分力定理）；无 `sorry`/`admit`/自定义公理；
- `#print axioms` 只含 `propext`、`Classical.choice`、`Quot.sound`（或 `does not depend on any axioms`）；
- `pack-meta.lock.json` 与 `Pack.lean` 一致（`gen_pack_lock.py --check` 通过）；2026-12-06 起全部
  20 包均有 lock；新包发布前必须补齐，缺 lock 不判 P0–P2 失败（见格式文档 §0.3）；
- P1/P2 形状检查通过；P3 评审卡齐全（发布前人工）。

出现 `sorryAx` 或白名单外公理必须修掉或显式登记假设，不得带病发布。

### 8.3 负例回归

`packs/scripts/run_negative.py` 覆盖典型反例（缺三前提、假前提、`sorry`、额外公理、隐蔽隐式前提、lock 篡改、过期引用、缺 `Captured`、低于门槛引用）。负例必须持续失败，否则检查器退化。

### 8.4 P3/P4 不能自动化

检查器只做 P0/P1/P2 形状与 P4 的引用记录校验；语义评审（P3）与威胁枚举完整性仍需人工。`--all` 通过 ≠ 可发布；发布以 S9 评审结论为准。

---

## 9 评审清单

### 9.1 新包

- [ ] `lake build` 成功；`Audit.lean` 覆盖全部条目（含伴随定理）；无 `sorry`/`admit`。
- [ ] `Pack.lean` 的 id/version/license/categories/reviewedAt/formatVersion 正确；README 写清覆盖范围、排除项、版本适用性。
- [ ] 每条 `statement` 可证伪，不含无条件安全断言；前提带 `A-` 前缀并进账本。
- [ ] `modelChecked` 条目 `evidenceSubject = model`；`machineChecked` 才配 implementation 证据。
- [ ] `premises` 与定理 binder 一一对应；`satisfiableBy` 具体；`discriminates` 非空。
- [ ] `pack-meta.lock.json` 可重现且 `--check` 通过。
- [ ] catalog/taxonomy 索引已登记，分类 slug 已登记或扩展。

### 9.2 新条目

- [ ] id 唯一、点分小写、语义稳定；未删除/复用旧 id。
- [ ] `status`/`confidence`/`evidenceSubject` 配对合规；`theoremName` 真实存在且已审计。
- [ ] 三前提 binder 齐全且至少一个被证明使用；`requires` 能力在 Compat 存在。
- [ ] 与既有条目无重复或矛盾；矛盾时用新条目 + 取代关系处理。
- [ ] `gate` 条目明确写「机制存在，性质未证」。

### 9.3 适配器包

- [ ] `Snapshot` 有哈希/来源；`required` 配置项有可执行 `check`。
- [ ] 至少两种算法配置各一个 `ConfigMatches` 实例，且都进审计。
- [ ] `Assumptions` 中机制前提有 owner/evidence/validUntil/`ifFalse`；密码学假设用 `primitiveAssumption`。
- [ ] `Compat.lean` 能力完整；README 版本表有 source 与 verified/draft 状态。
- [ ] README 有选型判断表。

### 9.4 场景包

- [ ] `TM.lean` 每条向量有来源；与理论抽象向量逐条对应（T2）。
- [ ] `Coverage.lean` 逐条 `Captured`；未覆盖项标注 OUT-OF-SCOPE/DEFERRED 及理由（T4/T6）。
- [ ] `Scenario.lean` 只做实例化组合，不发明不受理论包约束的不变量。
- [ ] README 有威胁表、范围/排除、版本适用性表。

### 9.5 引用前

- [ ] 七核对通过（§6.2）；引用串含版本与条目 id，并落到 `citations.lock.json`。
- [ ] `status` 用途合规（§6.3）；未把模型级写成实现级。
- [ ] 未过期；`gate`/`partiallyProved`/`analysis` 的限定语已写入证据表。
- [ ] 结论等级与证据匹配（R5）；「范围与排除」节完整。

---

## 10 故障排查

| 症状 | 含义 | 修法 |
|------|------|------|
| `lake build` 报 `unknown module` | import 名与目录/包名不一致 | 检查 `lakefile.toml` 的 `name`、入口模块 import 顺序 |
| `declaration uses 'sorry'` / `sorryAx` | 证明未闭合 | 补证明；未完成改 `proposed` 并删 `sorry` |
| 审计出现自定义 `axiom` | 假设被提升为公理 | 改成显式前提账本，或删除 |
| `#print axioms` 找不到定理 | `theoremName` 写错或未 import | 用 Lean 常量全名（含命名空间）并让 `Audit.lean` import 入口模块 |
| `check_packs.py` 报「Standard.lean 含本地定义」 | 在包内复制了标准库 | 改为别名导入（格式文档 §2.3） |
| 检查报「premise missing」 | binder 未映射到账本 | 补 `Entry.premises` 或把前提显式化 |
| 检查报「lock mismatch」 | 手写/未重新生成 lock | 用 `pack-meta.lock.json` 生成脚本重生成并审查 diff |
| 检查报「requires 含非法能力 id」 | 能力 id 形状不符合 `<component>.<capability>` | 按矩阵 §5.1 修正 id；能力是否存在与门槛由消费方 P4 人工核对（检查器不跨包解析） |
| 消费方核对发现能力缺失/低于门槛 | `requires` 指向的 id 在 `Compat.lean` 不存在或 `degraded`/`noGo` | 补 `Compat.lean`；按选型流程降级/阻断并记录 |
| 引用串解析失败 | 版本不是已发布 tag，或条目 id 写错 | 用 `<id>@<version>#<entry-id>`，版本固定 tag |
| 消费方 `import` 后找不到定理 | `rev` 没固定到含该条目的 tag | 换 tag；或核对 `entries` 的 id/版本 |
| `lake` 拉取依赖慢/失败 | 网络或工具链版本不匹配 | 固定 `lean-toolchain` 与 `rev`；配置 mirror |

---

## 11 与其它文档的关系

| 文档 | 作用 |
|------|------|
| [theorem-pack-format.md](theorem-pack-format.md) | 格式权威定义（字段、布局、lock、引用串、引用记录 schema） |
| [theorem-pack-correctness.md](theorem-pack-correctness.md) | 正确性语义、三前提、F1–F6/T1–T7、P0–P4、红线、诚实边界 |
| [theorem-pack-catalog.md](theorem-pack-catalog.md) | 20 包总览、条目/定理数、依赖图、引用示例 |
| [theorem-taxonomy.md](theorem-taxonomy.md) | 分类登记、已有资产索引 |
| [open-source-version-matrix.md](open-source-version-matrix.md) | 能力门槛矩阵（§0 统计、§5.1 能力 id、§13 解析差异线）与选型证据 |
| [../packs/SPEC.md](../packs/SPEC.md) | 工程结构、Interface 固定符号、构建命令、写入边界 |
| [../assets/templates/lean-theorem-pack/README.md](../assets/templates/lean-theorem-pack/README.md) | 最小可构建模板（独立单包形态） |
| 证明书模板 | 引用条目时证据表的落位（R4/R5 表述规则） |
| 方法论文档 | 假设账本、七类前置条件、证据等级 E0–E3 |
| 评审清单 | 「引用是否带条件」的通用核对项 |
