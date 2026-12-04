# secarch-capability —— 能力（capability）的显式授予、衰减派生与无环境权限理论包（v1.3）

本包把「基于能力（capability）的访问控制机制是否只让主体使用显式持有的权限、
派生是否只降不升、权限是否只能由授权事件产生、是否存在隐式环境权限」抽象成
一张小迁移系统，并在 Lean 4 中证明四条安全性质：

1. **访问子集**（`access-subset-granted`）：动作使用的权限 ⊆ 主体显式持有；
2. **无放大**（`no-amplification`）：派生权限不强于父权限；
3. **不可伪造**（`unforgeable`）：权限只能来自初始权限或授权全域；
4. **无环境权限**（`no-ambient-authority`）：不存在未显式持有的隐式权限。

适用于 capability-based OS / 文件能力 / IAM 临时凭证 / 服务间 token 授权等
「显式持有 + 衰减派生 + 显式授予」结构的安全架构评审。

- 理论层：`capability`（SPEC §9 条目层枚举）
- 条目分类：`access-control`、`least-privilege`（`references/theorem-taxonomy.md` 已登记 slug）
- 包分类：`["access-control", "least-privilege"]`
- 版本：`0.1.0`；评审日期：`2026-12-04`；许可：MIT
- 目标 toolchain：`leanprover/lean4:v4.36.0`；**不依赖 Mathlib**

---

## 包结构

```text
lakefile.toml                 # lake 构建：依赖 ../../core（SecarchCore v1.3）
lean-toolchain                # leanprover/lean4:v4.36.0
SecarchCapability.lean        # 库入口（import 全部模块）
SecarchCapability/
  Standard.lean               # 别名层：复用 SecarchCore 的条目/前提元数据类型
  Interface.lean              # 接口层：Mechanism / Config / MechanismCorrect / ConfigMatches
  Model.lean                  # 参考迁移系统（grant/revoke/derive/use）+ 参考实例契约证明
  Threats.lean                # 抽象威胁向量与威胁模型覆盖
  Theorems/Capability.lean    # 条目层：四条安全性质定理（三前提形状）
  Companions.lean             # 伴随定理：可满足性 / 判别力 / 必要性 / 非空虚 / 反例机制
  Pack.lean                   # 包清单、前提账本、条目索引
Audit.lean                    # 公理审计（#print axioms 全覆盖）
README.md
```

## 快速验证

```bash
cd packs/theory/secarch-capability
export PATH="$HOME/.elan/bin:$PATH"
lake build                     # 期望 0 error
lake env lean Audit.lean       # 期望每条定理只依赖 propext / Classical.choice / Quot.sound
```

发布门禁（SPEC §11）：`Audit.lean` 必须覆盖 `Pack.entries` 的全部 `theoremName`
与全部伴随定理；出现 `sorryAx` 即证明未闭合。官方检查器：

```bash
python3 packs/scripts/check_packs.py --pack packs/theory/secarch-capability
```

## 建模

**机制（`Interface.Mechanism`）**：状态 `State`、事件 `Event`、`init`、`step`，
以及下列投影：

| 投影 | 类型 | 含义 |
| --- | --- | --- |
| `caps` | `State → Principal → List Capability` | 主体**显式持有**的权限 |
| `honored` | `State → Principal → List Capability` | 主体**被认可**的权限（显式 ++ 环境/隐式） |
| `actor` / `target` | `Event → Principal` | 事件行为者 / 授权事件接收者 |
| `kind` | `Event → EventKind` | 事件类别：`use` / `grant` / `revoke` / `derive` / `other` |
| `usedCaps` | `Event → List Capability` | 事件声明使用的权限 |
| `grantedCaps` | `Event → List Capability` | 授权事件授予的权限 |
| `derivedPair` / `derivedCap` | `Event → Option (Capability × Capability)` / `Option Capability` | 派生事件产生的（子, 父）对 |
| `derivedLog` | `State → List (Capability × Capability)` | 可审计的派生历史（ghost 投影） |
| `derivation` | `Capability → Capability → Prop` | 派生关系（参考模型中 = 衰减关系 `NoStronger`） |

**权限（`Capability`）**：`read` / `write` / `admin` 三种强度 × `Nat` 资源编号；
强度 `read < write < admin`。衰减关系 `NoStronger c parent` 要求同一资源且强度
不高于父权限；`derives` 是它的机制侧同义写法。

**配置（`Interface.Config`）**：`initialCaps`（初始显式权限）、`grantUniverse`
（授权全域：机制能够授予/派生出的权限集合）、`grantPolicy`（授权策略）、
`ambientCaps`（环境/隐式权限，不变量要求为空）、`maxCaps`（初始权限数量上限）。

**机制正确性（`MechanismCorrect M cfg`，对应 `hMech`）**：

1. `init_caps` / `init_honored`：初始显式权限来自配置；认可是显式 ++ 环境；
2. `honored_step`：每次迁移后认可见 = 显式 ++ 环境；
3. `use_held`：受检查动作使用的权限必须被行为者认可；
4. `caps_stable`：`use` / `other` 事件不改变显式权限；
5. `grant_sound`：`grant` 只把授权全域内权限追加给目标主体，其余主体不变；
6. `revoke_sound`：`revoke` 只收缩目标主体权限，其余主体不变；
7. `derive_sound`：`derive` 只给行为者追加一个派生权限，该权限经派生关系来自被持有
   的父权限；派生记录只追加这一对；
8. `derivedCap_witness`：派生事件报告的子权限必来自某个已记录的（子, 父）对；
9. `derivation_attenuates`：派生关系不放大权限（`NoStronger`）；
10. `derived_log_init` / `derived_log_stable`：派生记录初始为空、只由派生事件追加。

**配置匹配（`ConfigMatches M cfg`，对应 `hCfg`）**：

1. `initial_in_universe`：初始权限都在授权全域内；
2. `universe_derivation_closed`：授权全域对派生关系封闭（派生结果不逃逸出全域）；
3. `no_ambient`：环境权限为空；
4. `maxCaps_bounds_initial`：初始权限数量不超过 `maxCaps`。

**四条不变量（`Theorems/Capability.lean`）**：

| 不变量 | 含义 |
| --- | --- |
| `AccessSubsetGranted M s` | 任意 `M.step s e s'` 与 `c ∈ usedCaps e`，有 `c ∈ caps s (actor e)` |
| `NoAmplification M s` | 任意 `pr ∈ derivedLog s`，有 `NoStronger pr.1 pr.2` |
| `Unforgeable M cfg s` | 任意 `c ∈ caps s p`，有 `c ∈ initialCaps p ∨ c ∈ grantUniverse` |
| `NoAmbientAuthority M s` | 任意 `c ∈ honored s p`，有 `c ∈ caps s p` |

四条定理都采用 SPEC §5.2 的三前提形状：`hMech : MechanismCorrect M cfg`、
`hCfg : ConfigMatches M cfg`、`hCover : SecarchCore.ThreatModelCovers M.step tm`；
结论为攻击闭包 `∃ tv, tv ∈ tm ∧ tv.attack s e s'` 下的不变式。证明复用
`SecarchCore.attacks_preserve_invariant`：不变量在 `M.step` 上保持，威胁模型的
`Captured` 保证攻击闭包不会超出 `M.step`，故在攻击闭包下仍保持。

**前提的实际使用**：`hMech` 在四条定理中均被使用；`hCfg` 被 `access_subset_granted`
（`no_ambient`）、`unforgeable`（`initial_in_universe` + `universe_derivation_closed`）、
`no_ambient_authority`（`no_ambient`）使用；`no_amplification` 的证明只需 `hMech`
（`hCfg` 按 SPEC §5.2 形状保留）。保留未使用前提是为了统一条目模板与前提账本，
配置侧契约对「派生不放大」本身并非必要——这由本包配置必要性反例只打在
`unforgeable` 与 `no_ambient_authority` 上体现。

## 条目表

| entry id | Lean 定理 | 结论（一句话） | 三前提 | 可满足性见证 | 判别力反例 |
| --- | --- | --- | --- | --- | --- |
| `capability.access-subset-granted` | `SecarchCapability.access_subset_granted` | 动作使用的权限 ⊆ 行为者显式持有 | `hMech` / `hCfg` / `hCover` | `access_subset_granted_satisfiable` | `access_subset_granted_discriminates` |
| `capability.no-amplification` | `SecarchCapability.no_amplification` | 派生权限不强于父权限 | `hMech` / `hCfg` / `hCover` | `no_amplification_satisfiable` | `no_amplification_discriminates` |
| `capability.unforgeable` | `SecarchCapability.unforgeable` | 权限只来自初始权限或授权全域 | `hMech` / `hCfg` / `hCover` | `unforgeable_satisfiable` | `unforgeable_discriminates` |
| `capability.no-ambient-authority` | `SecarchCapability.no_ambient_authority` | 认可权限 ⊆ 显式持有权限 | `hMech` / `hCfg` / `hCover` | `no_ambient_authority_satisfiable` | `no_ambient_authority_discriminates` |

**引用方式**：`secarch-capability@0.1.0#capability.unforgeable`
（`Pack.pack.cite "capability.unforgeable"` 可机器生成）。

**前提映射**（`Pack.lean` 的 `premises` 字段）：

| premise id | 类型 | 对应 binder | 说明 |
| --- | --- | --- | --- |
| `A-MECH-capability` | `mechanism` | `hMech` | 具体机制满足 `MechanismCorrect`；参考机制见证 `referenceMechanismCorrect`；实现符合性为模型外 E2 证据 |
| `A-CFG-capability` | `config` | `hCfg` | 配置快照满足 `ConfigMatches`；参考配置见证 `referenceConfigMatches` |
| `A-TM-capability` | `hypothesis` | `hCover` | 威胁向量被抽象迁移关系捕获（`ThreatModelCovers`） |

## 威胁向量（`Threats.lean`）

| 威胁向量 | 攻击迁移 | 对应条目 |
| --- | --- | --- |
| `TV-CAP-UNAUTHORIZED-USE` | 任意 `use` 步骤 | `capability.access-subset-granted` |
| `TV-CAP-DERIVE-AMPLIFICATION` | 任意 `derive` 步骤 | `capability.no-amplification` |
| `TV-CAP-FORGED-GRANT` | 任意 `grant` 步骤 | `capability.unforgeable` |
| `TV-CAP-AMBIENT-AUTHORITY` | 任意 `other` 步骤 | `capability.no-ambient-authority` |

`capabilityThreats_captured` 证明四个向量都被 `M.step` 捕获，因此安全定理的
结论通过攻击闭包覆盖威胁模型。

## 伴随定理（`Companions.lean`）

每条 entry 都配了 SPEC §10 P2 的伴随定理，全部在 `Audit.lean` 中审计：

- **可满足性**（`*_satisfiable`）：`∃ M cfg tm, MechanismCorrect M cfg ∧
  ConfigMatches M cfg ∧ Invariant (攻击闭包) M.init (不变量)`——用参考机制
  `refMechanism` + 参考配置 `refConfig` + 威胁向量 `capabilityThreats` 构造。
- **判别力**（`*_discriminates`）：放宽一个前提后不变量确实破，且破缺状态**可达**：
  - 机制必要性（2 条）：
    - `access_subset_granted_discriminates`：`bypassUseMechanism` 的 `use` 动作
      声明使用 `read 0` 但无认可权限，违反 `use_held`；初态可达且不变量破。
    - `no_amplification_discriminates`：`amplifiedLogMechanism` 初始派生记录含
      `(admin 0, read 0)`，违反 `derived_log_init`；初态可达且不变量破。
  - 配置必要性（2 条）：
    - `unforgeable_discriminates`：`unclosedDeriveMechanism` 满足 `MechanismCorrect`，
      但 `unclosedConfig` 的授权全域对 `read 0 ≤ write 0` 不封闭（违反
      `universe_derivation_closed`）；`derive` 后的可达状态持有全域外权限。
    - `no_ambient_authority_discriminates`：`ambientRootMechanism` 满足
      `MechanismCorrect`，但 `ambientRootConfig.ambientCaps = [admin 0]`（违反
      `no_ambient`）；初态即可达且隐式 root 权限不被排除。
- **非空虚性**：`reference_nonvacuous` 证明参考机制的初始状态可达。

名字含 `Mechanism` / `Config` 的机制与配置必要性伴随定理由上述反例提供
（`unclosedDeriveMechanismCorrect`、`unclosedConfig_not_matches`、
`ambientRootMechanismCorrect`、`ambientRootConfig_not_matches`），满足 P2 门禁。

## 假设与限制

**模型内已证**（在下列前提成立且威胁模型覆盖下）：四条不变量在全部攻击可达状态成立。

**模型外前提（需登记证据，见 `Pack.lean` 的 `premises`）**：

- `A-MECH-capability`：具体机制的 `step` / 投影满足 `MechanismCorrect`。本包用参考
  机制 `refMechanism` 给出可满足性见证，但**不证明某个真实实现**满足该契约。
- `A-CFG-capability`：配置快照满足 `ConfigMatches`（尤其 `ambientCaps` 为空、
  授权全域对派生封闭）。这依赖配置生成/审计流程的准确性。
- `A-TM-capability`：威胁模型覆盖。场景/适配器包必须为每条威胁向量登记
  `Captured` 证明。

**非目标 / known limits**：

1. **实现漏洞不在模型内**：令牌解析缺陷、权限检查旁路、TOCTOU、缓存竞态、
   内存破坏、框架/内核 CVE 等实现层问题不建模、不证明。
2. **`MechanismCorrect` 未证**：它是转移前提（transfer premise），不是本包的定理；
   真实机制符合性属于模型外 E2 证据与 TCB。
3. **ghost 投影**：`honored` 与 `derivedLog` 是机制必须暴露的审计/抽象投影，
   不建模其物理存储与审计管道实现；投影与实现的一致性属于 TCB。
4. **威胁模型覆盖是前提**：`ThreatModelCovers` 不在此包证明；攻击闭包只覆盖
   被抽象迁移捕获的攻击。
5. **`maxCaps` 只约束初始权限数**：`grant` 在参考模型里不检查运行时权限数量上限，
   容量/DoS 属性未建模，也不影响四条不变量。
6. **不建模身份认证与委派语义**：`Principal` 只是 `Nat`；不建模主体生命周期、
   授权时效、撤销传播延迟、委派链。
7. **权限粒度粗**：`Capability` 只有 read/write/admin × resource(Nat)，不建模
   对象属性、条件策略、动态策略语言。
8. **`no_amplification` 只约束派生记录**：它约束机制可审计的 `derivedLog` 中每对权限
   的衰减关系，不直接约束主体持有集合的强度（后者由 `derivedCap_witness` +
   `derive_sound` 的成长子句与 `derivation_attenuates` 联合刻画）。
9. **证据等级**：本条目不构成「已证明安全」的对外结论；对外引用必须同时绑定
   三前提在具体场景中的证据等级（E2 及以上）与独立评审，且不得省略假设账本。

## 关联

- 概念来源：Saltzer & Schroeder (1975) 完全中介/最小权限；Miller (2006)
  capability 与无 ambient authority。
- 上位语义：`SecarchCore`（迁移系统、可达性、不变量、威胁闭包、伴随定理模板）。
- 条目与前提规范：`packs/SPEC.md` §5.2 / §9 / §10 / §11；
  `references/theorem-taxonomy.md`（category / layer slug）；
  `references/lean-patterns.md`（建模红线：不把授权检查塞进 `RawStep`）。
