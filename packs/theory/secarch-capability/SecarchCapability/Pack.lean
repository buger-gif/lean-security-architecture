import SecarchCapability.Standard

/-!
# SecarchCapability.Pack —— 包清单、前提账本与条目索引

本文件是 `secarch-capability` 定理包的机器可读清单（SPEC §9）：

* `pack`：包级元数据（id / 版本 / 分类 / 许可 / 评审日期 / 模型外排除）；
* `premises`：前提账本（v1.3）——机制符合性、配置匹配、威胁模型覆盖三条前提；
* `entries`：四条安全性质条目的元数据；`theoremName` 指向真实 Lean 常量，
  `Audit.lean` 会逐条做 `#print axioms`，元数据与证明不允许脱节。

四条定理都以 SPEC §5.2 的三前提形状给出：
`hMech : MechanismCorrect M cfg`、`hCfg : ConfigMatches M cfg`、
`hCover : SecarchCore.ThreatModelCovers M.step tm`，
结论为攻击闭包 `∃ tv ∈ tm, tv.attack s e s'` 下的不变式。
-/

namespace SecarchCapability

/-- 包清单。`categories` 使用 `references/theorem-taxonomy.md` 的已登记 slug：
`access-control`（权限来源与检查）与 `least-privilege`（派生衰减、无隐式权限）。 -/
def pack : PackMeta :=
  { id := "secarch-capability"
    title := "SecarchCapability：能力（capability）的显式授予、衰减派生与无环境权限理论包"
    version := "0.1.0"
    categories := ["access-control", "least-privilege"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（令牌解析缺陷、权限检查旁路、TOCTOU、缓存竞态、内存破坏、框架/内核 CVE）不在模型内。",
        "MechanismCorrect 未证：机制符合性由假设账本 A-MECH-capability 承担，属模型外转移前提。",
        "honored（认可权限）与 derivedLog（派生记录）是机制需暴露的 ghost 投影，不建模其物理存储与审计管道实现；二者与实现的一致性属于 TCB。",
        "威胁模型覆盖（ThreatModelCovers）是前提而非结论：具体机制的威胁向量是否被抽象迁移捕获由适配器/场景包逐条登记。",
        "不建模身份认证、主体生命周期、权限委派链上的时效与撤销传播语义，也不建模细粒度对象属性（resource 只是 Nat 编号）。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id，供引用闭合校验。 -/
def premises : List Premise :=
  [ { id := "A-MECH-capability"
      kind := .mechanism
      statement :=
        "具体机制满足 MechanismCorrect：初始显式权限等于配置初始权限；认可权限 = 显式权限 ++ 环境权限；受检查动作只使用行为者被认可的权限；use/other 不改权限；grant 只把授权全域内权限追加给目标主体；revoke 只收缩目标主体权限；derive 只给行为者追加一个经派生关系来自被持有父权限的子权限，且派生记录只追加该对；派生关系衰减；初始派生记录为空。"
      owner := "architecture-review"
      evidence :=
        "E2：本包 Companions.lean 给出参考机制见证（referenceMechanismCorrect）；具体实现的符合性由适配器以工程证据登记。"
      validUntil := "2027-12-04"
      ifFalse := ["capability.access-subset-granted", "capability.no-amplification",
                  "capability.unforgeable", "capability.no-ambient-authority"] }
    , { id := "A-CFG-capability"
        kind := .config
        statement :=
          "配置快照满足 ConfigMatches：所有初始权限都在授权全域内；授权全域对派生关系封闭（派生结果不逃逸出全域）；环境权限为空（无隐式 root）；初始权限数不超过 maxCaps。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Companions.lean 给出参考配置见证（referenceConfigMatches）；配置快照由适配器逐项核对生成。"
        validUntil := "2027-12-04"
        ifFalse := ["capability.access-subset-granted", "capability.unforgeable",
                    "capability.no-ambient-authority"] }
    , { id := "A-TM-capability"
        kind := .hypothesis
        statement :=
          "威胁模型覆盖：给定威胁向量集合 tm 中的每条向量的实际攻击都被抽象迁移关系 M.step 捕获（ThreatModelCovers M.step tm）。"
        owner := "architecture-review"
        evidence :=
          "E2：威胁向量由本包 Threats.lean 给出抽象形状（未经授权使用、派生放大、伪造授予、隐式 root），适配器/场景包逐条登记 Captured 证明。"
        validUntil := "2027-12-04"
        ifFalse := ["capability.access-subset-granted", "capability.no-amplification",
                    "capability.unforgeable", "capability.no-ambient-authority"] } ]

/-- 条目索引。每条记录引用一个真实存在的 Lean 定理常量，并映射三前提 binder。 -/
def entries : List Entry :=
  [ { id := "capability.access-subset-granted"
      theoremName := "SecarchCapability.access_subset_granted"
      layer := "capability"
      category := "access-control"
      statement :=
        "在 MechanismCorrect、ConfigMatches 与威胁模型覆盖三前提下，任意攻击可达状态中任何动作使用的权限都属于行为者当前显式持有的权限集合（动作只用显式持有权限，不靠隐式/派生之外的授权）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-capability", "A-CFG-capability", "A-TM-capability"]
      tcb := ["SecarchCore 迁移系统与威胁闭包语义（Reachable / Invariant）", "honored 投影与其实现的一致性"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" },
          { premiseId := "A-CFG-capability", binder := "hCfg" },
          { premiseId := "A-TM-capability", binder := "hCover" } ]
      satisfiableBy := some "SecarchCapability.access_subset_granted_satisfiable"
      discriminates := ["SecarchCapability.access_subset_granted_discriminates"]
      source :=
        "Saltzer & Schroeder, The Protection of Information in Computer Systems (1975) 完全中介/最小权限原则；packs/theory/secarch-capability/SecarchCapability/Theorems/Capability.lean"
      reviewedAt := "2026-12-04" }
    , { id := "capability.no-amplification"
        theoremName := "SecarchCapability.no_amplification"
        layer := "capability"
        category := "least-privilege"
        statement :=
          "在同样三前提下，任意攻击可达状态中机制可审计派生记录的每一对（子权限, 父权限）都满足衰减关系：子权限与父权限作用同一资源且强度不高于父权限，即派生不能放大权限。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-capability", "A-CFG-capability", "A-TM-capability"]
        tcb := ["SecarchCore 迁移系统与威胁闭包语义（Reachable / Invariant）", "derivedLog 投影与其实现的一致性"]
        premises :=
          [ { premiseId := "A-MECH-capability", binder := "hMech" },
            { premiseId := "A-CFG-capability", binder := "hCfg" },
            { premiseId := "A-TM-capability", binder := "hCover" } ]
        satisfiableBy := some "SecarchCapability.no_amplification_satisfiable"
        discriminates := ["SecarchCapability.no_amplification_discriminates"]
        source :=
          "Linux capabilities/文件能力降权语义与「派生不放大」原则；packs/theory/secarch-capability/SecarchCapability/Theorems/Capability.lean"
        reviewedAt := "2026-12-04" }
    , { id := "capability.unforgeable"
        theoremName := "SecarchCapability.unforgeable"
        layer := "capability"
        category := "access-control"
        statement :=
          "在同样三前提下，任意攻击可达状态中任何主体显式持有的任何权限，要么来自配置的初始权限，要么落在配置的授权全域内（授权全域对派生封闭），即权限只能由授权事件产生、不能凭空出现。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-capability", "A-CFG-capability", "A-TM-capability"]
        tcb := ["SecarchCore 迁移系统与威胁闭包语义（Reachable / Invariant）", "grantUniverse 与 grantPolicy 配置快照的准确性"]
        premises :=
          [ { premiseId := "A-MECH-capability", binder := "hMech" },
            { premiseId := "A-CFG-capability", binder := "hCfg" },
            { premiseId := "A-TM-capability", binder := "hCover" } ]
        satisfiableBy := some "SecarchCapability.unforgeable_satisfiable"
        discriminates := ["SecarchCapability.unforgeable_discriminates"]
        source :=
        "capability  unforgeability / 授权全域封闭原则；packs/theory/secarch-capability/SecarchCapability/Theorems/Capability.lean"
        reviewedAt := "2026-12-04" }
    , { id := "capability.no-ambient-authority"
        theoremName := "SecarchCapability.no_ambient_authority"
        layer := "capability"
        category := "least-privilege"
        statement :=
          "在同样三前提下，任意攻击可达状态中机制实际认可（honored）的权限都属于主体显式持有的权限，即不存在未显式持有的隐式/环境权限（无 ambient authority）。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-capability", "A-CFG-capability", "A-TM-capability"]
        tcb := ["SecarchCore 迁移系统与威胁闭包语义（Reachable / Invariant）", "honored 投影与其实现的一致性"]
        premises :=
          [ { premiseId := "A-MECH-capability", binder := "hMech" },
            { premiseId := "A-CFG-capability", binder := "hCfg" },
            { premiseId := "A-TM-capability", binder := "hCover" } ]
        satisfiableBy := some "SecarchCapability.no_ambient_authority_satisfiable"
        discriminates := ["SecarchCapability.no_ambient_authority_discriminates"]
        source :=
          "Miller, Robust Composition: Towards a Unified Approach to Access Control and Concurrency Control (2006) 无 ambient authority 原则；packs/theory/secarch-capability/SecarchCapability/Theorems/Capability.lean"
        reviewedAt := "2026-12-04" } ]

/-- 按 `category` slug 过滤条目，供按架构领域检索。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun entry => entry.category == category)

/-- 包的分类索引（去重后的分类 slug 列表）。 -/
def categoryIndex : List String :=
  entries.map (·.category) |>.eraseDups

/-- 引用串示例：`secarch-capability@0.1.0#capability.unforgeable`。 -/
example : pack.cite "capability.unforgeable"
    = "secarch-capability@0.1.0#capability.unforgeable" := rfl

end SecarchCapability