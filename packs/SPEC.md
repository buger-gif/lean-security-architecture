# packs/SPEC — 定理包并行编制规范（v1.3）

本文件是 `lean-security-architecture/packs/` 的**工程落位与并行协作规范**：目录归属、
命名、构建命令、写入边界，以及包作者必须遵守的硬规则。并行编制的 agent 先读本文件，
再读 `packs/core/` 的实现示例；任何与规范不一致的写法都会在 `check_packs.py` 阶段被打回。

本文件不重复定义**格式语义**（字段、定理形状、lock/review/citation 的完整定义）：
那部分以 [../references/theorem-pack-format.md](../references/theorem-pack-format.md)
为唯一事实源，本文件只给包作者需要的精简 Checklist 并标注对应章节。两处措辞不一致时，
格式语义以 format 文档为准，工程落位以本文件为准。

## 1 总则

- 每个包 = 一个独立 Lake 4 工程，`lean-toolchain = leanprover/lean4:v4.36.0`。
- 禁止引入 Mathlib；只用 Lean core + `SecarchCore` + 本包依赖的其它 packs。
- 禁止 `sorry`、`admit`、自定义 `axiom`、`unsafe`、`partial`、`native_decide`、`#eval`、`IO.`、`System.`、`implemented_by`、`@extern`。
- 公理审计只允许：`propext`、`Classical.choice`、`Quot.sound`（或「不依赖任何公理」）。
- 只写自己负责的包目录；不修改 `packs/core/`，不修改根 `Makefile` / `scripts/`（工具线与文档线除外）。
- 不 git commit / push。
- 公开信息：包内容只允许公开开源项目与标准，不得出现内部代号、组织名、人员、真实配置。

## 2 目录与命名

包 id 用 kebab-case，Lean 包名/命名空间用 PascalCase：

| 包 id | Lean 包名 | 目录 |
|---|---|---|
| `secarch-core` | `SecarchCore` | `packs/core/` |
| `secarch-isolation` | `SecarchIsolation` | `packs/theory/secarch-isolation/` |
| `secarch-mediation` | `SecarchMediation` | `packs/theory/secarch-mediation/` |
| `secarch-capability` | `SecarchCapability` | `packs/theory/secarch-capability/` |
| `secarch-trust-boundary` | `SecarchTrustBoundary` | `packs/theory/secarch-trust-boundary/` |
| `secarch-hook` | `SecarchHook` | `packs/theory/secarch-hook/` |
| `secarch-governance` | `SecarchGovernance` | `packs/theory/secarch-governance/` |
| `secarch-adapter-container` | `SecarchAdapterContainer` | `packs/adapters/secarch-adapter-container/` |
| `secarch-adapter-k8s` | `SecarchAdapterK8s` | `packs/adapters/secarch-adapter-k8s/` |
| `secarch-adapter-gateway` | `SecarchAdapterGateway` | `packs/adapters/secarch-adapter-gateway/` |
| `secarch-adapter-identity` | `SecarchAdapterIdentity` | `packs/adapters/secarch-adapter-identity/` |
| `secarch-adapter-agentplugin` | `SecarchAdapterAgentPlugin` | `packs/adapters/secarch-adapter-agentplugin/` |
| `secarch-scenario-multitenant-agent` | `SecarchScenarioMultitenantAgent` | `packs/scenarios/secarch-scenario-multitenant-agent/` |
| `secarch-scenario-gateway-authn` | `SecarchScenarioGatewayAuthn` | `packs/scenarios/secarch-scenario-gateway-authn/` |
| `secarch-scenario-agent-plugin` | `SecarchScenarioAgentPlugin` | `packs/scenarios/secarch-scenario-agent-plugin/` |

## 3 Lake 工程模板

`packs/core/lakefile.toml`：

```toml
name = "SecarchCore"
version = "0.1.0"
defaultTargets = ["SecarchCore"]

[[lean_lib]]
name = "SecarchCore"
```

依赖 core 的包（理论包 + 所有适配器/场景）：

```toml
name = "SecarchIsolation"
version = "0.1.0"
defaultTargets = ["SecarchIsolation"]

[[lean_lib]]
name = "SecarchIsolation"

[[require]]
name = "SecarchCore"
path = "../../core"
```

适配器还可能 require 理论包（`path = "../../theory/secarch-isolation"`），场景 require 适配器 + 理论包。路径必须是相对路径（R4）。

`.gitignore`（每个包）：

```text
.lake/
lake-manifest.json
*.olean
*.ilean
*.trace
```

## 4 Standard.lean（元数据类型别名）

元数据结构的唯一事实源是 `SecarchCore.Standard`（`packs/core/SecarchCore/Standard.lean`）。
每个包的 `<PackName>/Standard.lean` **只做别名**，不重复定义结构，也不允许出现本地
`structure`/`inductive`（检查器按此判违规）。完整的别名清单与代码见
[../references/theorem-pack-format.md](../references/theorem-pack-format.md) §2.3；
格式版本字段若 `abbrev` 报错，改用 `def`。

## 5 理论包结构

目录布局以 [../references/theorem-pack-format.md](../references/theorem-pack-format.md)
§5.1 为准：每个理论包是独立 Lake 工程，除 `lakefile.toml` / `lean-toolchain` /
`.gitignore` 外必须提供入口 `<PackName>.lean`、`<PackName>/` 下的 `Standard.lean`、
`Interface.lean`、`Model.lean`、`Theorems/`、`Companions.lean`、`Pack.lean`，以及
`Audit.lean`、`README.md`。以下只列包作者容易漏的硬规则。

### 5.1 机制模型（Interface.lean）

每条线自定义模型结构，但必须暴露以下四个固定符号（名字固定，适配器/场景/检查器依赖）：
`Mechanism`、`Config`、`MechanismCorrect`、`ConfigMatches`；不变量名按线自定（如
`NoCrossWrite`、`CompleteMediation`）。

- `MechanismCorrect`：机制语义契约（现实机制行为落在抽象模型内），**不证**，适配器登记为 `Premise`（kind = mechanism）。
- `ConfigMatches`：配置快照与模型前提的匹配，**可证**，适配器给出证明。
- 理论包定理只依赖这两个谓词与 `ThreatModelCovers`，不依赖具体实现。
- 四个符号的代码骨架见 [../references/theorem-pack-format.md](../references/theorem-pack-format.md) §5.1。

### 5.2 条目定理形状（强制）

每条安全性质定理必须同时接受三前提 `hMech` / `hCfg` / `hCover`（形状与示例见
[../references/theorem-pack-format.md](../references/theorem-pack-format.md) §4.1）。

- binder 名固定为 `hMech hCfg hCover`（检查器按类型识别，不按名字也行；但建议固定）。
- 三前提必须全部出现在定理参数里；`hMech`、`hCfg`、`hCover` 至少要有一个在证明中被使用。
- 结论可以用 `SecarchCore.Invariant`（推荐，威胁闭包形状）或等价的自定义 `Invariant`；如果用自定义，必须在 Pack.lean 中说明。
- 证明必须真实（无 sorry）；如果某条线某定理在给定前提下确实不成立，**改结论或加前提**，不许硬凑。

## 6 适配器包结构

目录布局见 [../references/theorem-pack-format.md](../references/theorem-pack-format.md)
§5.2（`Model.lean` / `Snapshot.lean` / `ConfigMatches.lean` / `Assumptions.lean` /
`Compat.lean` / `Theorems.lean` / `Pack.lean` + `Audit.lean` + `README.md`，README 含
「选型判断表」）。适配器条目：

- `config_matches`：`ConfigMatches model cfg` 的定理，status = `modelChecked`，evidenceSubject = model；
- 实例化定理：例如 `isolation_no_cross_write_instantiated (hMech) (tm) (hCover) : Invariant ...`；
- 假设登记：`A-MECH-<component>`、`A-CRYPTO-primitives` 等，带 owner / evidence / validUntil / ifFalse；
- `Compat.lean`：能力门槛与降级说明（见 §8）。

## 7 场景包结构

目录布局见 [../references/theorem-pack-format.md](../references/theorem-pack-format.md)
§5.3（`TM.lean` / `Coverage.lean` / `Scenario.lean` / `Assumptions.lean` / `Pack.lean`

- `Audit.lean` + `README.md` 的威胁表 / 范围 / 排除 / 版本适用性）。

## 8 Compat.lean（版本门槛）

本节给出 packs 内包作者直接抄写的 `Capability` 结构基准；字段语义、三态消费与门槛核对
规则以 [../references/theorem-pack-format.md](../references/theorem-pack-format.md) §6
与 [../references/open-source-version-matrix.md](../references/open-source-version-matrix.md)
§4 为准。

```lean
namespace SecarchAdapterContainer

structure Capability where
  id : String
  component : String
  minVersion : String
  check : String
  fallback : String
  blocked : Bool

def capabilities : List Capability :=
  [ { id := "linux.ebpf"
      component := "linux"
      minVersion := "3.18"
      check := "uname -r && bpftool feature probe"
      fallback := "auditd"
      blocked := false } ]
```

理论包/场景包通过 `Entry.requires` 引用能力 id。**门槛值必须来自公开上游文档**，每条
能力在 README 的版本适用性表里给出 source URL 与核实状态（`verified` / `draft`）。
draft 行不得被 `modelChecked` 条目引用。

## 9 条目元数据规则

完整字段语义见 [../references/theorem-pack-format.md](../references/theorem-pack-format.md)
§3.7 与 §4.6；下面是包作者的填写清单。每个 entry：

- `id`：`<line>.<kebab>`，如 `isolation.no-cross-write`；
- `theoremName`：真实存在的 Lean 常量全名（`#check` 能过）；
- `layer`：`isolation` / `mediation` / `capability` / `trust-boundary` / `hook` / `identity-binding` / `audit-integrity` / `adapter` / `scenario`；
- `category`：见 `references/theorem-taxonomy.md`；
- `statement`：一句精确、可证伪的陈述（与定理类型一致）；
- `status := .modelChecked`；`confidence := .verified`；`evidenceSubject := some .model`；
- `assumptions`：前提 id 列表；
- `premises`：至少包含 `{premiseId := "A-MECH-...", binder := "hMech"}`；
- `satisfiableBy := some "<PackNamespace>.<witness_theorem>"`；
- `discriminates := ["<PackNamespace>.<discrimination_theorem>"]`；
- `source`：公开标准/文档 URL 或仓库路径；
- `reviewedAt := "2026-12-04"`。

## 10 伴随定理（P2）

P2 判据与负例见 [../references/theorem-pack-correctness.md](../references/theorem-pack-correctness.md)；
每个安全性质条目至少需要：

1. **satisfiableBy**：`∃` 形状的 witness，证明前提与结论存在满足实例（非空虚）；
2. **discriminates**：放松策略/机制前提后结论不成立的反例（区分力）；
3. 每个包至少 **1 条机制必要性**（`MechanismCorrect` 为假 ⇒ 不变量破）与 **1 条配置必要性**（配置不匹配 ⇒ 不变量破）；
4. 每个包至少 **1 条 nonvacuity**（初始状态存在 + 可达状态存在）。

伴随定理集中放 `Companions.lean`，全部进 `Audit.lean`。

## 11 构建与验收

完整门禁（P0–P4）与 `check_packs.py` 用法见
[../references/theorem-pack-format.md](../references/theorem-pack-format.md) §10；
单包自检命令：

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd packs/<...>/<pack>
lake build
lake env lean Audit.lean
```

自检要求：

- `lake build` 0 error；
- `Audit.lean` 输出只含白名单公理或「不依赖任何公理」；
- `grep -rn "sorry\|admit" <PackName>/` 为空；
- `Audit.lean` 覆盖 `Pack.lean` 中每个 `theoremName` + 每个伴随定理。

## 12 并行分工与写入边界

| 角色 | 写入范围 |
|---|---|
| 核心线（lead） | `packs/core/`、`packs/SPEC.md`、最终集成 |
| 理论线 agent | 自己那一个 `packs/theory/<id>/` |
| 适配器线 agent | 自己那一个 `packs/adapters/<id>/` |
| 场景线 agent | 自己那一个 `packs/scenarios/<id>/` |
| 工具线 agent | `packs/scripts/`、根 `Makefile`、`scripts/check_packs.py`、`tests/negative/packs/` |
| 文档线 agent | `references/theorem-pack-guide.md` 等定理包文档、`references/open-source-version-matrix.md` |

任何 agent 不得修改别人目录；发现需要跨包改动，写进报告由 lead 处理。

## 13 参考实现

`packs/core/` 是可编译的完整示例（Standard / Basic / Threats / Companions / Pack / Audit）。
理论线的接口可参考 `SecarchCore` 的迁移系统语言；具体机制模型由各线自行定义。
