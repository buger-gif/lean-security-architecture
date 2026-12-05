/-
  SecarchAuditIntegrity.Pack —— 包元数据、前提账本与条目表（格式 v1.3）。

  三条条目都是"本地自洽"与"外部锚定"之间的可检查差别。不建模哈希/签名/Merkle：
  碰撞抗性与锚点发布通道属于包外 TCB（README §3）。
-/

import SecarchAuditIntegrity.Companions

namespace SecarchAuditIntegrity

/-- 包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-audit-integrity",
    title := "审计日志完整性：本地自洽与外部锚定",
    version := "0.1.0",
    categories := ["monitoring-audit"],
    license := "MIT",
    maintainers := ["lean-security-architecture"],
    reviewedAt := "2026-12-05",
    formatVersion := "1.3",
    excludes :=
      ["哈希/签名/Merkle 树等密码学原语的强度与实现",
       "日志存储介质、写入原子性、并发与崩溃恢复",
       "锚点发布通道的可信度、可用性与时钟同步",
       "日志内容语义、保留周期与合规要求"] }

/-- 前提账本（v1.3：每条条目至少一个前提）。 -/
def premises : List Premise :=
  [ { id := "A-LOG-model",
      kind := .hypothesis,
      statement := "Store 只包含有限日志序列与本地锚点；本地校验只比较两者；攻击者可同时改写日志与本地锚点。",
      owner := "lean-security-architecture",
      evidence := "Model.lean：Store/storeOk/localRewrite/externallyAnchored",
      validUntil := "2027-12-05",
      ifFalse :=
        ["audit.local-self-consistent", "audit.local-rewrite-undetected",
         "audit.external-anchor-detects-rewrite"] },
    { id := "A-LOG-cfg",
      kind := .config,
      statement := "published 由包外可信通道发布；验证者读取的 published 未被本地攻击者改写；外部锚定检查同时比较 entries 与 anchor。",
      owner := "lean-security-architecture",
      evidence := "Model.lean：externallyAnchored",
      validUntil := "2027-12-05",
      ifFalse :=
        ["audit.local-self-consistent", "audit.local-rewrite-undetected",
         "audit.external-anchor-detects-rewrite"] },
    { id := "A-LOG-tm",
      kind := .hypothesis,
      statement := "攻击者可重写本地日志与本地锚点，但不能重写已发布的 published 序列；不建模哈希碰撞与签名伪造。",
      owner := "lean-security-architecture",
      evidence := "Model.lean：localRewrite/external_anchor_detects_rewrite",
      validUntil := "2027-12-05",
      ifFalse :=
        ["audit.local-self-consistent", "audit.local-rewrite-undetected",
         "audit.external-anchor-detects-rewrite"] } ]

/-- 条目表。 -/
def entries : List Entry :=
  [ { id := "audit.local-self-consistent",
      theoremName := "SecarchAuditIntegrity.local_self_consistent",
      layer := "audit-integrity",
      category := "monitoring-audit",
      statement := "任意日志与其自身锚点满足本地一致性；本地校验对“日志+锚点一起改写”没有区分力。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-LOG-model", "A-LOG-cfg", "A-LOG-tm"],
      tcb := ["Lean 4 内核与观测模型"],
      premises := [{ premiseId := "A-LOG-model", binder := "es" },
                   { premiseId := "A-LOG-cfg", binder := "published" },
                   { premiseId := "A-LOG-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchAuditIntegrity.audit_local_satisfiable",
      discriminates := ["SecarchAuditIntegrity.audit_local_rewrite_discriminates"],
      threatModel := ["TV-LOG-LOCAL"],
      source := "RFC 6962 (2013) §2.1, Merkle Tree 与日志完整性；NIST SP 800-92 (2006) §4, 日志完整性与防篡改；ISO/IEC 27001:2022 A.8.15, 日志保护；packs/theory/secarch-audit-integrity/SecarchAuditIntegrity/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "audit.local-rewrite-undetected",
      theoremName := "SecarchAuditIntegrity.local_rewrite_undetected_wrong",
      layer := "audit-integrity",
      category := "monitoring-audit",
      statement := "若攻击者改写本地日志并同步改写本地锚点，本地校验仍通过而日志内容已改变；本地一致性单独使用时不保完整性。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-LOG-model", "A-LOG-cfg", "A-LOG-tm"],
      tcb := ["Lean 4 内核与观测模型"],
      premises := [{ premiseId := "A-LOG-model", binder := "s" },
                   { premiseId := "A-LOG-cfg", binder := "published" },
                   { premiseId := "A-LOG-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchAuditIntegrity.audit_local_rewrite_discriminates",
      discriminates := ["SecarchAuditIntegrity.external_anchor_detects_rewrite"],
      threatModel := ["TV-LOG-LOCAL"],
      source := "NIST SP 800-92 (2006) §4.2, 本地日志可被具有写权限者篡改；OWASP Logging Cheat Sheet (2021), 日志完整性；packs/theory/secarch-audit-integrity/SecarchAuditIntegrity/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "audit.external-anchor-detects-rewrite",
      theoremName := "SecarchAuditIntegrity.external_anchor_detects_rewrite",
      layer := "audit-integrity",
      category := "monitoring-audit",
      statement := "若本地一致成立且日志不同于外部发布的 published，则本地锚点也必然不同于 published；外部锚定可检出此类改写。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-LOG-model", "A-LOG-cfg", "A-LOG-tm"],
      tcb := ["Lean 4 内核与观测模型",
              "published 的发布通道与读取路径（包外）"],
      premises := [{ premiseId := "A-LOG-model", binder := "s" },
                   { premiseId := "A-LOG-cfg", binder := "published" },
                   { premiseId := "A-LOG-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchAuditIntegrity.audit_external_anchor_satisfiable",
      discriminates := ["SecarchAuditIntegrity.co_located_anchor_rewrite_undetected"],
      threatModel := ["TV-LOG-EXTERNAL"],
      source := "RFC 6962 (2013) §3, 外部可验证日志；NIST SP 800-92 (2006) §4.3, 外部日志服务器；ISO/IEC 27001:2022 A.8.15；packs/theory/secarch-audit-integrity/SecarchAuditIntegrity/Model.lean",
      reviewedAt := "2026-12-05" } ]

/-- 按类别取条目。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun e => e.category == category)

/-- 包引用串示例：`secarch-audit-integrity@0.1.0#audit.external-anchor-detects-rewrite`。 -/
example : pack.cite "audit.external-anchor-detects-rewrite"
    = "secarch-audit-integrity@0.1.0#audit.external-anchor-detects-rewrite" := rfl

/-- 三类条目齐全。 -/
example : entries.length = 3 := rfl

end SecarchAuditIntegrity
