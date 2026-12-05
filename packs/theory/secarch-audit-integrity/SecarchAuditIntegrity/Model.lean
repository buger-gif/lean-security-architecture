/-
  SecarchAuditIntegrity.Model —— 审计日志完整性：本地一致 vs 外部锚定。

  本文件只建模两个观测点：本地日志与本地锚点是否相等；以及一份由包外可信通道
  发布的 published 序列是否能检出本地改写。它不建模哈希函数、签名、Merkle 树或
  任何密码学原语——这些属于包外 TCB，README 中明确声明。
-/

import SecarchAuditIntegrity.Standard

namespace SecarchAuditIntegrity

/-- 一条日志记录用一个编号表示；真实实现里是事件摘要。 -/
abbrev LogEntry := Nat

/-- 有限日志。 -/
abbrev Log := List LogEntry

/-- 本地存储：日志条目 + 本地锚点（例如本地保存的链头/摘要）。 -/
structure Store where
  /-- 日志条目序列。 -/
  entries : Log
  /-- 本地锚点/链头。 -/
  anchor : Log
  deriving Repr

/-- 本地一致性：日志与本地锚点逐项相等。 -/
abbrev storeOk (s : Store) : Prop := s.entries = s.anchor

/-- 攻击者改写本地日志时，可以同时改写本地锚点（本地无外部参照）。 -/
def localRewrite (_s : Store) (es : Log) : Store :=
  { entries := es, anchor := es }

/-- 外部锚定：日志与锚点都等于包外可信通道发布的 `published`。 -/
def externallyAnchored (s : Store) (published : Log) : Prop :=
  s.entries = published ∧ s.anchor = published

/-! ## 1 本地自洽 -/

/-- 任意日志与其自身的本地锚点一致。 -/
theorem local_self_consistent (es : Log) : storeOk ⟨es, es⟩ := rfl

/-- 本地改写后本地校验仍然通过：本地一致性检不出"日志+锚点一起改"。 -/
theorem local_rewrite_undetected (s : Store) (es : Log) : storeOk (localRewrite s es) := rfl

/-- 若改写确实改变了内容，则本地校验通过但内容已变。 -/
theorem local_rewrite_undetected_wrong (s : Store) (es : Log) (h : es ≠ s.entries) :
    storeOk (localRewrite s es) ∧ (localRewrite s es).entries ≠ s.entries :=
  ⟨rfl, h⟩

/-! ## 2 外部锚定 -/

/-- 外部锚定能检出“本地日志与 published 不一致”：若本地自洽且日志不同于
    published，则本地锚点也必然不同于 published。 -/
theorem external_anchor_detects_rewrite (s : Store) (published : Log) (hOk : storeOk s)
    (hDiff : s.entries ≠ published) : s.anchor ≠ published := by
  intro hAnchor
  exact hDiff (by rw [hOk]; exact hAnchor)

/-- 若攻击者把本地锚点与日志一起改写，且没有外部参照，仍然检不出。 -/
theorem co_located_anchor_rewrite_undetected (s : Store) (es : Log) :
    storeOk (localRewrite s es) := rfl

/-! ## 3 非空虚与边界 -/

/-- 本地一致是可满足的。 -/
theorem local_self_consistent_satisfiable : ∃ (s : Store), storeOk s :=
  ⟨⟨[], []⟩, rfl⟩

/-- 外部锚定是可满足的。 -/
theorem externally_anchored_satisfiable :
    ∃ (s : Store) (published : Log), storeOk s ∧ s.entries = published :=
  ⟨⟨[], []⟩, [], rfl, rfl⟩

/-- 存在本地自洽但内容被改写的实例：本地校验单独使用时不保完整性。 -/
theorem local_rewrite_discriminates :
    ∃ (s : Store) (es : Log), es ≠ s.entries ∧ storeOk (localRewrite s es) :=
  ⟨⟨[0], [0]⟩, [1], by decide, rfl⟩

/-- 存在日志不同于 published 且本地锚点也不同于 published 的实例：外部锚定可拒绝。 -/
theorem external_anchor_discriminates :
    ∃ (s : Store) (published : Log),
      storeOk s ∧ s.entries ≠ published ∧ s.anchor ≠ published :=
  ⟨⟨[0], [0]⟩, [1], rfl, by decide, by decide⟩

/-- 机制必要性：去掉外部锚定后，"锚点与 published 相同但本地日志已被改写"可发生。 -/
theorem audit_mechanism_necessity :
    ∃ (s : Store) (published : Log), s.anchor = published ∧ ¬ storeOk s :=
  ⟨⟨[0], [1]⟩, [1], rfl, by decide⟩

/-- 配置必要性：日志等于 published，但本地锚点不同，仍不满足外部锚定。 -/
theorem audit_config_necessity :
    ∃ (s : Store) (published : Log),
      s.entries = published ∧ ¬ externallyAnchored s published :=
  ⟨⟨[0], [1]⟩, [0], rfl, by intro h; exact absurd h.2 (by decide)⟩

/-- 非空虚：至少存在一个满足本地一致的状态。 -/
theorem audit_nonvacuity : ∃ (s : Store), storeOk s :=
  ⟨⟨[], []⟩, rfl⟩

end SecarchAuditIntegrity