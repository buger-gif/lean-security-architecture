import Contract

/-!
  MCP 委托授权边界模型的安全断言（L2）。

  PO → 定理映射见 ../proof-certificate.md §8；覆盖关系见 §9。
  本文件只做机器检查；模型是 L2，未与真实 MCP Hub 实现做 refinement，
  不声称系统安全。公理审计由 scripts/gen_axiom_audit.py 生成的 Audit.lean
  单独执行（不是 lake build 直接执行）。
-/

namespace Mcp

/-! ## 门①：用户绑定（confused deputy 门） -/

/-- PO-01：token 的 sub 与 grant 归属不一致时一律 Deny。 -/
theorem subject_binding (p : Policy) (r : Request) (h : r.subject ≠ r.grantOwner) :
    check p r = .deny := by
  unfold check
  simp [h]

/-- PO-02：Allow 蕴含 sub 与 grant 归属一致。 -/
theorem grant_owner_bound (p : Policy) (r : Request) (h : check p r = .allow) :
    r.subject = r.grantOwner := by
  by_cases hs : r.subject = r.grantOwner
  · exact hs
  · have hdeny : check p r = .deny := by simp [check, hs]
    rw [hdeny] at h
    exact absurd h (by decide)

/-! ## 门②：audience 绑定（委托链门） -/

/-- PO-03：token 的 aud 与实际接收方不一致时一律 Deny。 -/
theorem audience_binding (p : Policy) (r : Request) (h : r.audience ≠ r.receiver) :
    check p r = .deny := by
  unfold check
  simp [h]

/-- PO-04：Allow 蕴含 audience 与实际接收方一致。 -/
theorem audience_bound (p : Policy) (r : Request) (h : check p r = .allow) :
    r.audience = r.receiver := by
  by_cases hs : r.audience = r.receiver
  · exact hs
  · have hdeny : check p r = .deny := by simp [check, hs]
    rw [hdeny] at h
    exact absurd h (by decide)

/-! ## 门③：拒绝 token passthrough -/

/-- PO-05：delegated = true（上游 Server 转发 token）一律 Deny。 -/
theorem passthrough_denied (p : Policy) (r : Request) (h : r.delegated = true) :
    check p r = .deny := by
  unfold check
  simp [h]

/-- PO-06：Allow 蕴含请求不是转发（delegated = false）。 -/
theorem not_delegated_of_allow (p : Policy) (r : Request) (h : check p r = .allow) :
    r.delegated = false := by
  by_cases hd : r.delegated = true
  · have hdeny : check p r = .deny := by simp [check, hd]
    rw [hdeny] at h
    exact absurd h (by decide)
  · simpa using hd

/-! ## 门④：委托深度与能力边界 -/

/-- PO-09：委托链长度超过策略上限时一律 Deny。 -/
theorem delegation_depth (p : Policy) (r : Request) (h : p.maxDepth < r.depth) :
    check p r = .deny := by
  unfold check
  have hle : ¬ r.depth ≤ p.maxDepth := Nat.not_le.mpr h
  simp [hle]

/-- PO-07：grant 未覆盖的副作用能力一律 Deny（无环境权威）。 -/
theorem no_ambient (p : Policy) (r : Request)
    (h : permitted (p.grantOf r.subject) r.effect = false) : check p r = .deny := by
  unfold check
  simp [h]

/-- PO-08：Allow 蕴含副作用能力在 grant 内（效果有界）。 -/
theorem effect_bounded (p : Policy) (r : Request) (h : check p r = .allow) :
    permitted (p.grantOf r.subject) r.effect = true := by
  cases hb : permitted (p.grantOf r.subject) r.effect with
  | true => rfl
  | false =>
      have hdeny : check p r = .deny := by simp [check, hb]
      rw [hdeny] at h
      exact absurd h (by decide)

/-- PO-10：四道门全部通过时判定为 Allow（完备性方向）。 -/
theorem allow_of_all (p : Policy) (r : Request)
    (h1 : r.subject = r.grantOwner) (h2 : r.audience = r.receiver)
    (h3 : r.delegated = false) (h4 : r.depth ≤ p.maxDepth)
    (h5 : permitted (p.grantOf r.subject) r.effect = true) : check p r = .allow := by
  have h5' : permitted (p.grantOf r.grantOwner) r.effect = true := by simpa [h1] using h5
  unfold check
  simp [h1, h2, h3, h4, h5']

/-! ## 回归用例 R1–R5（by decide）：读权限不能放大成写/管理 -/

/-- R1（回归）：只读 grant + 写请求 → Deny。 -/
theorem read_only_denies_write : check readOnlyPolicy writeRequest = .deny := by
  decide

/-- R2（回归）：只读 grant + 读请求 → Allow。 -/
theorem read_only_allows_read : check readOnlyPolicy readRequest = .allow := by
  decide

/-- R3（回归）：空 grant 一律 Deny。 -/
theorem empty_policy_denies : check emptyPolicy readRequest = .deny := by
  decide

/-- R4（回归）：ops grant 不含 adminTool，管理请求仍 Deny。 -/
theorem ops_denies_admin :
    check opsPolicy { readRequest with effect := .adminTool } = .deny := by
  decide

/-- R5（回归）：读请求被转发（delegated = true）→ Deny。 -/
theorem delegated_read_denied :
    check opsPolicy { readRequest with delegated := true } = .deny := by
  decide

/-! ## 公理审计（每个定理后一行；audit 工具另有独立 Audit.lean） -/

#print axioms subject_binding
#print axioms grant_owner_bound
#print axioms audience_binding
#print axioms audience_bound
#print axioms passthrough_denied
#print axioms not_delegated_of_allow
#print axioms delegation_depth
#print axioms no_ambient
#print axioms effect_bounded
#print axioms allow_of_all
#print axioms read_only_denies_write
#print axioms read_only_allows_read
#print axioms empty_policy_denies
#print axioms ops_denies_admin
#print axioms delegated_read_denied

end Mcp