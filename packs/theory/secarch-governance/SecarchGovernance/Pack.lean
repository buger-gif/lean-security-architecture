/-
  SecarchGovernance.Pack —— 包元数据、前提账本与条目表（格式 v1.3）。

  本包只有一条条目：治理型损失有界与可撤销。它对应失败类 F2（授权内滥用）与
  F4（非预期行为）的损失控制建模，不证明「滥用不会发生」；治理有效性
  （规则执行、追偿、申诉、保险）在模型外，见 README §4。
-/

import SecarchGovernance.Companions

namespace SecarchGovernance

/-- 包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-governance",
    title := "治理型损失有界与可撤销",
    version := "0.1.0",
    categories := ["resilience-recovery"],
    license := "MIT",
    maintainers := ["lean-security-architecture"],
    reviewedAt := "2026-12-07",
    formatVersion := "1.3",
    excludes :=
      ["治理有效性的组织面：规则执行、审核排班、封禁申诉、保险与赔付",
       "损失计量与观测的正确性（成本口径、台账字段、计费系统）",
       "已发生的不可逆外部副作用（已发出的通知、资金、对外提交）：undo 只回退模型状态",
       "机制正确性本身（A-MECH-governance 由适配器/实现证据承担）",
       "欺诈与钓鱼的欺骗性授权（F3）：密码学与限额都不证明用户意图真实"] }

/-- 前提账本（v1.3：每条条目至少一个前提）。 -/
def premises : List Premise :=
  [ { id := "A-MECH-governance",
      kind := .mechanism,
      statement := "现实治理机制的行为落在抽象机制内：每个受控迁移可撤销、单次损失不超限、累计损失不超限、状态按损失登记表推进。",
      owner := "lean-security-architecture",
      evidence := "Interface.lean：MechanismCorrect 三字段；refMechanismCorrect 给出参考见证",
      validUntil := "2027-12-07",
      ifFalse := ["governance.bounded-reversible"] },
    { id := "A-CFG-governance",
      kind := .config,
      statement := "配置快照满足 cap_le_total：单次动作上限不超过累计损失上限；限额数值来自策略配置而非模型内常量。",
      owner := "lean-security-architecture",
      evidence := "Interface.lean：ConfigMatches；refConfigMatches 给出 10 ≤ 100 的参考见证",
      validUntil := "2027-12-07",
      ifFalse := ["governance.bounded-reversible"] },
    { id := "A-TM-governance",
      kind := .hypothesis,
      statement := "攻击者能在治理机制允许的动作内反复动作（授权内滥用、误操作），但不能让机制接受超限或不可撤销的动作；威胁向量 TV-GOVERNANCE-OVER-CAP / TV-GOVERNANCE-IRREVERSIBLE 被参考机制捕获。",
      owner := "lean-security-architecture",
      evidence := "Threats.lean：governanceVectors_captured",
      validUntil := "2027-12-07",
      ifFalse := ["governance.bounded-reversible"] } ]

/-- 条目表。 -/
def entries : List Entry :=
  [ { id := "governance.bounded-reversible",
      theoremName := "SecarchGovernance.bounded_reversible",
      layer := "governance",
      category := "resilience-recovery",
      statement := "在机制正确、配置匹配、威胁模型覆盖三前提下，攻击闭包内所有可达状态的累计损失不超过累计上限，且可经有限次撤销回到初始零状态。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-governance", "A-CFG-governance", "A-TM-governance"],
      tcb := ["Lean 4 内核与观测模型"],
      premises := [{ premiseId := "A-MECH-governance", binder := "hMech" },
                   { premiseId := "A-CFG-governance", binder := "hCfg" },
                   { premiseId := "A-TM-governance", binder := "hCover" }],
      satisfiableBy := some "SecarchGovernance.bounded_reversible_satisfiable",
      discriminates := ["SecarchGovernance.bounded_discriminates",
                        "SecarchGovernance.restorable_discriminates"],
      threatModel := ["TV-GOVERNANCE-OVER-CAP", "TV-GOVERNANCE-IRREVERSIBLE"],
      source := "NIST SP 800-53 Rev.5 AC-6（最小权限）、CP-10（恢复与重建）、SI-4（系统监视）；ISO/IEC 27001:2022 A.8.16（监视活动）；OWASP Top 10 A01（授权内滥用）；packs/theory/secarch-governance/SecarchGovernance/Model.lean",
      reviewedAt := "2026-12-07" } ]

/-- 按类别取条目。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun e => e.category == category)

/-- 包引用串示例：`secarch-governance@0.1.0#governance.bounded-reversible`。 -/
example : pack.cite "governance.bounded-reversible"
    = "secarch-governance@0.1.0#governance.bounded-reversible" := rfl

/-- 条目数。 -/
example : entries.length = 1 := rfl

end SecarchGovernance
