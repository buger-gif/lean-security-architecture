# 示例 Lean 定理包（v1.3 模板）

这是一个**可以直接构建**的最小定理包，演示「定理包 = Lean 代码」的标准形态：
2 个条目、5 条定理（含非空虚 witness 与区分力反例）、1 本前提账本。
复制整个目录即可开始你自己的独立包；`packs/` 内的标准包用另一种方式接入
（见「两种用法」）。没有任何 Python、TOML 条目文件或外部校验器。

## 两种用法

### 用法 A：独立单包（复制模板）

适合不在 `packs/` 体系内、自己维护的包：

```bash
cp -r assets/templates/lean-theorem-pack my-theorem-pack
cd my-theorem-pack
# 1) 改 lakefile.toml 的 name、lean-toolchain 保持 v4.36.0
# 2) 重命名 ExampleTheoremPack/ 为你的包名（PascalCase），全局替换命名空间
lake build && lake env lean Audit.lean
```

元数据结构（`Standard.lean`）随包携带，保证与其他包同一套字段；字段的权威定义
见格式文档。升级格式时按 minor 版本合并新字段（新字段必须有默认值）。

### 用法 B：`packs/` 内（别名导入，不复制）

`packs/` 标准体系要求元数据类型**单一事实源**在 `packs/core/SecarchCore/Standard.lean`；
各包的 `Standard.lean` 只做别名，不复制结构体定义：

```lean
-- packs/theory/secarch-isolation/SecarchIsolation/Standard.lean
import SecarchCore.Standard

namespace SecarchIsolation

abbrev formatVersion := SecarchCore.formatVersion
abbrev PackMeta := SecarchCore.PackMeta
abbrev Entry := SecarchCore.Entry
abbrev Premise := SecarchCore.Premise
abbrev PremiseRef := SecarchCore.PremiseRef
-- 其余类型同理（Component / ConfigItem / VersionConstraint / Status /
-- Confidence / EvidenceSubject / PremiseKind）

end SecarchIsolation
```

这样升级 v1.3 只需改 `packs/core` 一处；各包不出现「复制了但没同步」的旧结构。
`packs/` 下路径、依赖方向与构建门禁见 `packs/SPEC.md`。

**怎么选**：需要被多个下游包 `require`、走 `packs/` 双轨评审 → 用法 B；
独立发布、不与 `packs/` 共享锁与门禁 → 用法 A。两者都要求 `Pack.lean` 的
元数据与 `Audit.lean` 对齐。

## 结构

```text
lean-theorem-pack/
├── lakefile.toml                 # Lean 包定义
├── lean-toolchain                # 固定 Lean 版本（v4.36.0，与仓库一致）
├── ExampleTheoremPack.lean       # 包入口：汇总 import
├── ExampleTheoremPack/
│   ├── Standard.lean             # 标准库：清单/前提/条目/组件/配置结构体（v1.3，自包含）
│   ├── Pack.lean                 # 包清单 pack + 前提账本 premises + 条目索引 entries
│   └── Theorems/Isolation.lean   # 一条定理层（按机制分层，可多文件）
└── Audit.lean                    # 公理审计：#print axioms 每条定理 + 伴随定理
```

## 验证（三步，全部用 Lean）

```bash
lake build                       # 1) 编译；任何 sorry 都会留下 sorryAx
lake env lean Audit.lean         # 2) 公理审计：只允许 propext / Classical.choice / Quot.sound
grep -rn "sorry\|admit" ExampleTheoremPack/   # 3) 兜底扫描，应为空
```

模板的 5 条定理都应被审计：`default_deny`、`closed_world`、`revocation_sound`、
`default_deny_satisfiable`、`lax_default_deny_fails`。示例只有 `default_deny`
依赖 `propext`，其余为零公理（`revocation_sound` 从前提 `hPolicy` 推出，不新增公理）。

注意：`lake build` 通过**不等于**可引用。还需按格式文档 §5 做 P1–P4 检查，
生成本包的 `pack-meta.lock.json` 并通过评审（`reviews/` 评审卡 8 段）。

## 改成你自己的包

1. 重命名目录、`lakefile.toml` 的 `name`、模块目录与命名空间
   （`ExampleTheoremPack` → 你的包 id 的 PascalCase）。
2. 改 `Pack.lean` 的 `pack`：id、title、version、categories、license、maintainers、
   reviewedAt、`formatVersion`（"1.3"）、`excludes`（至少写实现漏洞/供应链/人的操作/
   密码学假设等模型外内容）。
3. 把 `Theorems/Isolation.lean` 换成你的层文件，命题写精确、可证伪的陈述；
   若采用三前提形状，定理签名必须显式接收 `MechanismCorrect`、`ConfigMatches`、
   `ThreatModelCovers`（见 `packs/SPEC.md` §5）。
4. 写前提账本 `premises`：每条前提有 id、kind、statement、owner、evidence、
   validUntil、ifFalse（失效能破坏的 invariant/entry）；机制前提不证、由适配器登记；
   密码学原语用 `.primitiveAssumption`（不证、不要求实现证据）。
5. 每新增一条安全性质，配两条伴随定理（P2）：`..._satisfiable`（`∃` 形状 witness）
   与 `..._fails`（放松策略/机制后的反例），分别填 `satisfiableBy`、`discriminates`。
6. 在 `entries` 里填元数据（`theoremName` 用 Lean 常量全名，`premises` 把 binder
   映射到前提 id），并在 `Audit.lean` 补 `#print axioms`（含伴随定理）。
7. 把 `README.md` 换成你的包说明：覆盖范围、引用方式、假设与已知限制、版本适用性。

真实包的安全性质条目应使用 `.modelChecked`（模型级）或 `.machineChecked`
（实现级，须 `evidenceSubject := .implementation`）；模板保持 `.analysis` 只用于
演示字段，不构成任何安全结论。

## v1.3 字段速查

| 字段 | 位置 | 语义 |
|---|---|---|
| `formatVersion := "1.3"` | `PackMeta` | 显式声明格式版本（消费方据此选兼容的检查器） |
| `excludes : List String` | `PackMeta` | 模型外内容，渲染进证明书「范围与排除」节 |
| `premises : List Premise` | `Pack.lean` | 前提账本：id/kind/statement/owner/evidence/validUntil/ifFalse/component |
| `PremiseKind.primitiveAssumption` | `PremiseKind` | 密码学原语等基础假设：不证、不要求实现证据 |
| `premises : List PremiseRef` | `Entry` | 定理 binder（如 `hMech`/`hCfg`/`hCover`/`hPolicy`）→ 前提 id |
| `satisfiableBy : Option String` | `Entry` | 非空虚 witness 定理名（`∃`） |
| `discriminates : List String` | `Entry` | 区分力/反例定理名（放松后不成立） |
| `threatModel : List String` | `Entry` | 威胁向量 id（场景包对应 `Captured` 定理） |
| `requires : List String` | `Entry` | 能力 id（适配器 `Compat` 版本门槛）；检查器只校验 id 形状（`<component>.<capability>`），对应关系由消费方在适配器 `Compat.lean`/README 核对 |
| `PackMeta.cite` | `Standard` | 生成 `<pack-id>@<version>#<entry-id>` 引用串 |

字段的证明规则（哪些前提必须写、`ifFalse` 必须引用什么）见
[格式规范 §3–§5](../../../references/theorem-pack-format.md) 与
[正确性判据](../../../references/theorem-pack-correctness.md)。

## 适配器包形态（与模板的差异）

本模板是**理论包**形态（`Interface` + `Theorems` + `Companions` + 前提账本），
因此不带 `Compat.lean`；真实适配器包（见 `packs/adapters/`）在其上多四类文件：

```text
<Pkg>/Compat.lean        -- Capability{id, component, minVersion, check, fallback, blocked}
<Pkg>/ConfigMatches.lean -- 至少两种算法/部署配置的 ConfigMatches 具体证明
<Pkg>/Snapshot.lean      -- 配置快照（key/value/source/check/required）
<Pkg>/Assumptions.lean   -- .mechanism 迁移前提 + .primitiveAssumption + .version/.tcb
```

适配器条目**不再收 `hCfg` 参数**：`ConfigMatches` 已由 `ConfigMatches.lean` 的
具体引理证出，实例化定理在体内直接使用该引理，只保留 `hMech` 与 `hCover`；而
`Entry.premises` 仍登记三条（`binder` 可指向已证配置匹配引理名）。场景包则用
**配置常量/类型参数**（如 `idpCfg`）消费部署配置，同样不虚构 `hCfg` 参数。两种
形状的完整片段见 [格式规范 §4.7](../../../references/theorem-pack-format.md) 与
[正确性判据 §10](../../../references/theorem-pack-correctness.md)。

## 扩展与兼容

- 新增带安全语义的字段：升格式 minor（1.x），新字段必须有默认值，旧包不改也能编译。
- 破坏性改动（改已有字段含义、删字段、改枚举语义）：升格式 major（2.0）。
- 自定义元数据用 `x` 前缀（如 `xOwner`），可自由增删但**不得承载安全结论**。
- 新 `category` / `layer`：在 [定理包分类索引](../../../references/theorem-taxonomy.md)
  登记后才算可检索标准值；v1.3 已登记 `cryptography`、`runtime-hooks` 两个扩展
  category，以及 `agent`、`plugin`、`language-runtime`、`proxy`、`crypto-protocol`
  五个扩展 layer；2026-12 又登记 `canonicalization`、`request-routing`、
  `http-semantics`、`agent-security` 四个 category 与包级 layer 保留值（见
  taxonomy §2.1/§3.1）。

## 不要做的事

- 不要用 `sorry` / `admit` 占位；不要引入 `axiom`（标准库结构体本身不需要公理）。
- 不要把条目元数据写在 Lean 之外（TOML/JSON/YAML）；它会与定理漂移。
- 不要只写「机制存在」就声称性质成立；`status` / `confidence` / `evidenceSubject`
  必须与实际证据一致，`analysis` 不得支撑 E3 结论。
- 不要把 `MechanismCorrect` 当作可证命题或模型外事实；它是未解释谓词/转移前提，
  需要 owner、证据、有效期与失效后果，由适配器登记。
- 不要删除 `Audit.lean`；它是消费方判断「能不能信」的最短路径。

## 相关文档

- [定理包格式 v1.3](../../../references/theorem-pack-format.md)
- [定理包使用指南](../../../references/theorem-pack-guide.md)
- [定理包正确性判据](../../../references/theorem-pack-correctness.md)
- [分类与索引](../../../references/theorem-taxonomy.md)
- `packs/SPEC.md`：`packs/` 标准体系（目录、依赖、接口、条目规则、构建门禁）
