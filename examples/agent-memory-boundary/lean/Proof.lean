/-
# Agent 长期记忆边界 · 证明义务（Proof Obligations）

对应 `proof-certificate.md` §8 的证明义务表：

- PO-01 召回隔离：`no_cross_owner`（不变量 I1），辅以 `witness_own_recall`
  证明非空虚、`owner_filter_necessary` 证明 owner 过滤不可省；
- PO-02 删除传播：`deleted_not_recalled`（不变量 I2），辅以
  `write_rejected_after_delete`/`tombstone_monotone` 说明墓碑的写入侧约束，
  `tombstone_necessity` 为反例——不查墓碑则删除被复活；
- PO-03 写入来源：`untrusted_not_promoted`（不变量 I3），
  `user_item_promoted` 证明准入不是恒拒绝；
- PO-04 其他条目存活：`others_survive_delete` 证明删除不会误伤同库其他 `id`。

模型与代码未绑定（L2 上限）：本文件只证明 `Contract.lean` 中的模型，
模型到实现的绑定证据见证书 §8 与 §11。
-/

import Contract

namespace Memory

/-! ## PO-01 召回隔离 -/

/-- 召回结果中的条目必然满足 `visibleTo`（owner 匹配且未删除）。
这是 I1 与 I2 共享的执行点：过滤器是可召回性的必要条件。 -/
theorem recall_mem_visible (q : Query) (s : Store) (it : Item)
    (h : it ∈ recallFrom q s) : visibleTo q it := by
  have h1 : decide (visibleTo q it) = true := (List.mem_filter.mp h).2
  exact of_decide_eq_true h1

/-- PO-01（I1 召回隔离）：召回结果中的每条记忆都属于请求方租户。

反过来说：共享向量库里即使混入了其他租户的条目，只要召回经过
`recallFrom` 的 owner 过滤，跨租户条目不会出现在候选列表中。 -/
theorem no_cross_owner (q : Query) (s : Store) (it : Item)
    (h : it ∈ recallFrom q s) : it.owner = q.viewer :=
  (recall_mem_visible q s it h).1

/-- PO-01 非空虚：同一租户、未删除的条目确实能被召回。

若没有这条定理，`no_cross_owner` 可能因召回恒为空而空转。 -/
theorem witness_own_recall :
    let q : Query := { viewer := 1 }
    let it : Item := { id := 7, owner := 1 }
    it ∈ recallFrom q { items := [it] } := by
  simp [recallFrom, visibleTo]

/-- PO-01 反例：去掉 owner 过滤（`unfilteredRecall`）就会召回其他租户条目。

因此 owner 过滤不是冗余条件，而是 I1 的必要执行点。 -/
theorem owner_filter_necessary :
    ∃ (q : Query) (s : Store) (it : Item),
      it ∈ unfilteredRecall q s ∧ it.owner ≠ q.viewer := by
  refine ⟨{ viewer := 1 }, { items := [{ id := 1, owner := 2 }] },
    { id := 1, owner := 2 }, ?_, ?_⟩
  · simp [unfilteredRecall]
  · decide

/-! ## PO-02 删除即不可召回 -/

/-- PO-02 辅助引理：`purge` 之后，被删 `id` 的条目一律不可召回到召回结果里
（`markDeleted` 把 `deleted` 置真，`visibleTo` 随即为假）。 -/
theorem deleted_not_recalled (q : Query) (s : Store) (id : Nat) :
    ∀ it ∈ recallFrom q (purge id s), it.id ≠ id := by
  intro it h
  have hv : visibleTo q it := recall_mem_visible q (purge id s) it h
  have hmem : it ∈ (s.items.map (markDeleted id)) := (List.mem_filter.mp h).1
  have hdel : it.deleted = false := hv.2.1
  rcases List.mem_map.mp hmem with ⟨orig, _horig, rfl⟩
  intro hid
  by_cases hcase : orig.id = id
  · have htrue : (markDeleted id orig).deleted = true := by simp [markDeleted, hcase]
    rw [htrue] at hdel
    exact Bool.noConfusion hdel
  · exact absurd (by simpa [markDeleted, hcase] using hid) hcase

/-- PO-02 写入侧约束：删除后再写同一 `id`，`write` 返回 `none`。

这是「删除不会因后续写入而复活」的执行点；与 `deleted_not_recalled`
共同构成 I2 的模型内结论。 -/
theorem write_rejected_after_delete (s : Store) (it : Item) :
    write it (delete it s) = none := by
  simp [write, delete, purge, tombstoned]

/-- PO-02 墓碑单调性：删除只向墓碑队列追加 `id`，不会移除已有墓碑。 -/
theorem tombstone_monotone (s : Store) (id x : Nat)
    (h : x ∈ s.tombstones) : x ∈ (purge id s).tombstones := by
  simp [purge, h]

/-- PO-02 反例：若不查墓碑（`writeUnchecked`），删除后写入同 `id` 会复活。

「复活」指重新写入的条目（`deleted = false`）能再次被召回，从而
`deleted_not_recalled` 不再成立——因此 `write` 的墓碑检查不可省。 -/
theorem tombstone_necessity (q : Query) (s : Store) (it : Item)
    (howner : it.owner = q.viewer) (halive : it.deleted = false)
    (hlvl : it.level = Level.longTerm) :
    it ∈ recallFrom q (writeUnchecked it (delete it s)) := by
  simp [recallFrom, writeUnchecked, visibleTo, howner, halive, hlvl]

/-- PO-04 其他条目存活：删除 `id` 不会误伤同库中 `id` 不同的条目。 -/
theorem others_survive_delete (s : Store) (id : Nat) (it : Item)
    (hmem : it ∈ s.items) (hid : it.id ≠ id) : it ∈ (purge id s).items := by
  unfold purge
  exact List.mem_map.mpr ⟨it, hmem, by simp [markDeleted, hid]⟩

/-- PO-01 模型边界（N6）：草稿层条目不会被长期召回，即使 owner 正确。
这一条把「外部内容以草稿层写入后仍可被召回」的缺口关进同一过滤器，
而不是留成未声明假设。 -/
theorem scratch_not_recalled (q : Query) (s : Store) (it : Item)
    (hlvl : it.level = Level.scratch) : it ∉ recallFrom q s := by
  intro hmem
  have hv : visibleTo q it := recall_mem_visible q s it hmem
  simp [visibleTo, hlvl] at hv

/-! ## PO-03 写入来源策略 -/

/-- PO-03（I3 写入来源策略）：外部来源的条目写入长期记忆层时，`write`
直接拒绝（返回 `none`）。

即：网页 / 邮件 / 工具输出中的指令即使被摘要成记忆文本，也不能凭
「自动摘要」进入长期记忆；只能进草稿层或走显式审批。 -/
theorem untrusted_not_promoted (s : Store) (it : Item)
    (hsrc : it.source = Source.external) (hlvl : it.level = Level.longTerm) :
    write it s = none := by
  simp [write, writable, trustedSource, hsrc, hlvl]

/-- PO-03 非空虚：用户来源写长期记忆层可以通过，准入不是恒拒绝。 -/
theorem user_item_promoted (s : Store) (it : Item)
    (hsrc : it.source = Source.user) (hid : it.id ∉ s.tombstones) :
    write it s = some { items := it :: s.items, tombstones := s.tombstones } := by
  simp [write, writable, trustedSource, tombstoned, hsrc, hid]

-- 公理审计：以下输出必须全部是「不依赖任何公理」，或只允许
-- propext / Classical.choice / Quot.sound 三类标准公理。
#print axioms recall_mem_visible
#print axioms no_cross_owner
#print axioms witness_own_recall
#print axioms owner_filter_necessary
#print axioms deleted_not_recalled
#print axioms write_rejected_after_delete
#print axioms tombstone_monotone
#print axioms tombstone_necessity
#print axioms others_survive_delete
#print axioms scratch_not_recalled
#print axioms untrusted_not_promoted
#print axioms user_item_promoted

end Memory