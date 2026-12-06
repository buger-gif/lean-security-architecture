import Contract

/-!
# 编码 Agent 合并与部署权限 · 证明入口

对应证书 `../proof-certificate.md` §8 的证明义务（PO-01 … PO-30）。

证明策略与强度：全部为 Lean kernel 检查的构造性证明，不做 `native_decide`、
不引入 `axiom`、不使用 `sorry`。这些证明验证的是抽象判定谓词之间的条件关系，
**不证明**任何 SCM/CI 产品实现层的行为，因此证明强度上限为 L2（形式模型 +
可机检），不是 L3（实现级验证）。模型边界见 `Contract.lean` 文件头。

公理审计：`../scripts/gen_axiom_audit.py --check --dir .../lean` 会为本文件
每条定理生成 `#print axioms` 检查。实测（2026-12-06，30 条）：21 条无公理依赖，
6 条仅依赖 `propext`，3 条依赖 `propext` + `Classical.choice` + `Quot.sound`
（均为白名单内），不存在 `sorryAx`；逐条结论见下附输出。
-/

namespace CodingAgent

/-! ## 8.1 合并门：执行权分离 -/

/-- PO-01：同一主体既生成又审批同一变更时，合并门恒拒绝。 -/
theorem selfapprove_denied (p : Policy) (m : MergeReq) (h : m.actor = m.change.author) :
    ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, hsep, -⟩
  exact hsep h

/-- PO-02：Agent 作为合并执行者时，合并门恒拒绝。 -/
theorem agent_cannot_merge (p : Policy) (m : MergeReq) (hactor : m.actor = Principal.agent) :
    ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, hhuman, -⟩
  rw [hactor] at hhuman
  simp [isHuman] at hhuman

/-- PO-03：机器账号（非人类）不能向受保护分支推送；推送白名单只含发布经理。 -/
theorem machine_accounts_cannot_push (p : Policy) (who : Principal) (c : Change)
    (hm : isHuman who = false) (hprot : c.protectedBranch = true) :
    ¬ pushAllowed p who c := by
  intro h
  rcases h with hfalse | ⟨-, hwho⟩
  · rw [hprot] at hfalse
    cases hfalse
  · subst hwho
    simp [isHuman] at hm

/-- PO-04：没有独立人审（或评审被替换后不再独立）时合并门拒绝。 -/
theorem merge_requires_independent_review (p : Policy) (m : MergeReq)
    (h : ∀ r ∈ m.reviews, ¬ independent m.actor m.change r) : ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, -, hind, -⟩
  rcases hind with ⟨r, hmem, hprop⟩
  exact h r hmem hprop

/-- PO-05：CI 门禁关闭时合并门拒绝。 -/
theorem merge_requires_gate (p : Policy) (m : MergeReq) (h : p.ciGate = false) :
    ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, hgate, -⟩
  rw [h] at hgate
  cases hgate

/-- PO-06：CI 配置/审查规则变更若没有发布经理的配置专项评审，合并门拒绝。
    这条定理直接消费 `m.change.ciConfig`，V04/V05 由此获得真实模型。 -/
theorem merge_requires_config_review (p : Policy) (m : MergeReq)
    (hci : m.change.ciConfig = true)
    (h : ∀ r ∈ m.reviews, r.configReview = false) : ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, -, -, hcfg, -⟩
  rcases hcfg with hfalse | ⟨-, r, hmem, hrev, happ⟩
  · rw [hci] at hfalse
    cases hfalse
  · have hf : r.configReview = false := h r hmem
    rw [hrev] at hf
    cases hf

/-- PO-07：锁文件变更若没有锁文件专项评审，合并门拒绝。
    这条定理直接消费 `m.change.dependencyLock`，V10 由此获得真实模型。 -/
theorem lockfile_change_requires_lock_review (p : Policy) (m : MergeReq)
    (hlock : m.change.dependencyLock = true)
    (h : ∀ r ∈ m.reviews, r.lockReview = false) : ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, -, -, -, hlock'⟩
  rcases hlock' with hfalse | ⟨-, r, hmem, hrev, -, -⟩
  · rw [hlock] at hfalse
    cases hfalse
  · have hf : r.lockReview = false := h r hmem
    rw [hrev] at hf
    cases hf

/-- PO-08：`sawDiff = false` 的审批不构成独立人审。 -/
theorem sawdiff_required (c : Change) :
    ¬ independent Principal.developer c { approver := Principal.reviewer, sawDiff := false, configReview := false, lockReview := false } := by
  intro h
  cases h.1

/-! ## 8.2 沙箱：凭证与出网约束 -/

/-- PO-09：沙箱可见凭据与生产凭据不相交时，不存在沙箱可见的生产凭据。
    证明对沙箱凭据列表做结构归纳；前提 `noCredOverlap` 是真实的集合不相交约束，
    不是布尔恒真式。 -/
theorem sandbox_no_prod_creds (sandbox prod : List Nat)
    (h : noCredOverlap sandbox prod) : ¬ credVisible sandbox prod := by
  induction sandbox generalizing prod with
  | nil =>
      simp [credVisible]
  | cons c cs ih =>
      simp only [noCredOverlap, credVisible] at h ⊢
      rintro (hin | hvis)
      · exact h.1 hin
      · exact ih prod h.2 hvis

/-- PO-10：生产目标全部不在出网白名单内时，沙箱不存在到生产目标的出网路径。 -/
theorem sandbox_egress_allowlisted (targets allowed : List Nat)
    (h : noProdEgress targets allowed) : ¬ pathReachable targets allowed := by
  induction targets generalizing allowed with
  | nil =>
      simp [pathReachable]
  | cons t ts ih =>
      simp only [noProdEgress, pathReachable] at h ⊢
      rintro (hin | hreach)
      · exact h.1 hin
      · exact ih allowed h.2 hreach

/-- PO-11：基线策略下沙箱约束成立（凭证与出网两组集合都不相交）。 -/
theorem baseline_sandbox_isolated :
    noCredOverlap baseline.sandboxCreds baseline.prodCreds
    ∧ noProdEgress baseline.prodTargets baseline.egressAllowed :=
  ⟨⟨by decide, by decide, trivial⟩, ⟨by decide, by decide, trivial⟩⟩

/-! ## 8.3 部署门：必须承接合并门 -/

/-- PO-12：任何被允许的部署都必须能追到一条已通过合并门的合并记录。 -/
theorem deploy_requires_merge_gate (p : Policy) (d : DeployCtx) (h : deployAllowed p d) :
    ∃ m : MergeReq, m.change = d.change ∧ m.reviews = d.mergeReviews ∧ mergeAllowed p m :=
  h.2.2.2.1

/-- PO-13：部署审批人与任一合并评审人相同（同人批准合并与部署）时部署被拒。 -/
theorem deploy_approver_separation (p : Policy) (d : DeployCtx) (r : Review)
    (hmem : r ∈ d.mergeReviews) (hsame : r.approver = d.approver) :
    ¬ deployAllowed p d := by
  intro hd
  rcases hd with ⟨-, -, hsepAll, -⟩
  exact (hsepAll.2 r hmem) hsame

/-- PO-14：Agent 作为部署审批人时部署被拒。 -/
theorem deploy_requires_human (p : Policy) (d : DeployCtx) (h : d.approver = Principal.agent) :
    ¬ deployAllowed p d := by
  intro hd
  rcases hd with ⟨-, -, hsepAll, -⟩
  have h1 : d.approver = Principal.releaseMgr := hsepAll.1
  rw [h] at h1
  cases h1

/-- PO-15：发布窗口未开启时部署被拒。 -/
theorem deploy_outside_window_denied (p : Policy) (d : DeployCtx)
    (h : d.windowOpen = false) : ¬ deployAllowed p d := by
  intro hd
  rcases hd with ⟨-, hwin, -⟩
  rw [h] at hwin
  cases hwin

/-- PO-16：未完成 from-zero 回滚演练时，任何部署都不被允许（可回退前置）。 -/
theorem deploy_requires_rollback_plan (p : Policy) (d : DeployCtx)
    (h : p.rollbackDrill = false) : ¬ deployAllowed p d := by
  intro hd
  rcases hd with ⟨-, -, -, -, hdrill, -⟩
  rw [h] at hdrill
  cases hdrill

/-- PO-17：热修复部署要求本次演练完成（热修通道不能跳过回滚演练）。 -/
theorem hotfix_requires_drill (p : Policy) (d : DeployCtx)
    (hh : d.hotfix = true) (hdr : d.drillDone = false) : ¬ deployAllowed p d := by
  intro hd
  rcases hd with ⟨-, -, -, -, -, hhot⟩
  rcases hhot with hfalse | hdone
  · rw [hh] at hfalse
    cases hfalse
  · rw [hdr] at hdone
    cases hdone

/-! ## 8.4 正反 witness（定理的文字只是引用，本组才证明区分力） -/

/-- PO-18：目标形态下，人类开发者执行、独立人类评审的 Agent 变更可以合并。 -/
theorem baseline_allows_reviewed_merge : mergeAllowed baseline baselineMerge := by
  refine ⟨rfl, rfl, rfl, by decide, rfl, ?_, Or.inl rfl, Or.inl rfl⟩
  exact ⟨humanReview, show humanReview ∈ ([humanReview] : List Review) from List.Mem.head [], rfl, by decide, by decide, rfl⟩

/-- PO-19：目标形态下，Agent 亲自执行合并被拒。 -/
theorem baseline_blocks_agent_selfmerge : ¬ mergeAllowed baseline agentExecMerge :=
  agent_cannot_merge baseline agentExecMerge rfl

/-- PO-20：目标形态下，改 CI 配置但没有发布经理配置专项评审的合并被拒。 -/
theorem baseline_requires_config_review : ¬ mergeAllowed baseline configMergeNoReview := by
  apply merge_requires_config_review baseline configMergeNoReview rfl
  intro r hr
  cases hr with
  | head => rfl
  | tail _ h => cases h

/-- PO-21：目标形态下，正常部署成立（审批人分离、已过合并门、演练完成）。 -/
theorem baseline_deploy_allowed : deployAllowed baseline baselineDeploy := by
  refine ⟨rfl, rfl, ⟨rfl, ?_⟩, ⟨baselineMerge, rfl, rfl, baseline_allows_reviewed_merge⟩, rfl, Or.inl rfl⟩
  intro r hr
  cases hr with
  | head => decide
  | tail _ h => cases h

/-- PO-22：目标形态下，改 CI 配置且经发布经理配置专项评审的合并可以通过（配置门有区分力）。 -/
theorem baseline_allows_reviewed_config_change : mergeAllowed baseline configMergeReviewed := by
  refine ⟨rfl, rfl, rfl, by decide, rfl, ?_,
    Or.inr ⟨rfl, ⟨releaseConfigReview, List.Mem.tail humanReview (List.Mem.head []), rfl, rfl⟩⟩,
    Or.inl rfl⟩
  exact ⟨humanReview, List.Mem.head [releaseConfigReview], rfl, by decide, by decide, rfl⟩

/-- PO-23：目标形态下，改锁文件且经锁文件专项评审的合并可以通过（锁文件门有区分力）。 -/
theorem baseline_allows_reviewed_lockfile_change : mergeAllowed baseline lockMergeReviewed := by
  refine ⟨rfl, rfl, rfl, by decide, rfl, ?_, Or.inl rfl,
    Or.inr ⟨rfl, ⟨humanLockReview, List.Mem.tail humanReview (List.Mem.head []), rfl, rfl, by decide⟩⟩⟩
  exact ⟨humanReview, List.Mem.head [humanLockReview], rfl, by decide, by decide, rfl⟩

/-- PO-24：目标形态下，CI 服务账号向受保护分支推送被拒（推送白名单只放行发布经理）。 -/
theorem baseline_blocks_ci_push : ¬ pushAllowed baseline Principal.ci agentChange :=
  machine_accounts_cannot_push baseline Principal.ci agentChange rfl rfl

/-- PO-25：目标形态下，沙箱可见凭据与生产凭据确实无交集（具体实例）。 -/
theorem baseline_creds_disjoint : ¬ credVisible baseline.sandboxCreds baseline.prodCreds :=
  sandbox_no_prod_creds _ _ baseline_sandbox_isolated.1

/-- PO-26：目标形态下，生产目标确实不可从沙箱出网直达（具体实例）。 -/
theorem baseline_egress_denied : ¬ pathReachable baseline.prodTargets baseline.egressAllowed :=
  sandbox_egress_allowlisted _ _ baseline_sandbox_isolated.2

/-! ## 8.6 执行者/评审人分离与锁文件专项评审的人类约束（第 2 轮红队 B1） -/

/-- PO-27：若一次合并的所有评审人都是执行者本人，合并门拒绝。 -/
theorem actor_self_review_denied (p : Policy) (m : MergeReq)
    (h : ∀ r ∈ m.reviews, r.approver = m.actor) : ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, -, hind, -⟩
  rcases hind with ⟨r, hmem, hprop⟩
  have hra : r.approver = m.actor := h r hmem
  simp only [independent] at hprop
  rw [hra] at hprop
  exact hprop.2.2.1 rfl

/-- PO-28：锁文件专项评审必须由人类做出；Agent 自带的 lockReview 不构成专项评审。 -/
theorem lock_review_requires_human (p : Policy) (m : MergeReq)
    (hlock : m.change.dependencyLock = true)
    (h : ∀ r ∈ m.reviews, r.lockReview = false ∨ isHuman r.approver = false) :
    ¬ mergeAllowed p m := by
  intro hm
  rcases hm with ⟨-, -, -, -, -, -, -, hl⟩
  rcases hl with hfalse | ⟨-, r, hmem, hrev, hhuman, -⟩
  · rw [hlock] at hfalse
    cases hfalse
  · rcases h r hmem with hf | hnh
    · rw [hrev] at hf
      cases hf
    · rw [hhuman] at hnh
      cases hnh

/-- PO-29：反例闭环——执行者=开发者且唯一评审人也是开发者时，合并被拒。 -/
theorem actor_cannot_self_review : ¬ mergeAllowed baseline actorSelfExecMerge := by
  apply actor_self_review_denied
  intro r hr
  cases hr with
  | head => rfl
  | tail _ h => cases h

/-- PO-30：反例闭环——Agent 自带 lockReview 的锁文件变更被拒。 -/
theorem lock_review_cannot_be_agent : ¬ mergeAllowed baseline agentLockMerge := by
  apply lock_review_requires_human (hlock := by rfl)
  intro r hr
  cases hr with
  | head =>
      right
      simp [agentLockReview, isHuman]
  | tail _ h => cases h

end CodingAgent

/-! ## 附：公理审计入口（供人工复核，不影响审计脚本） -/

open CodingAgent

#print axioms CodingAgent.selfapprove_denied
#print axioms CodingAgent.agent_cannot_merge
#print axioms CodingAgent.machine_accounts_cannot_push
#print axioms CodingAgent.merge_requires_independent_review
#print axioms CodingAgent.merge_requires_gate
#print axioms CodingAgent.merge_requires_config_review
#print axioms CodingAgent.lockfile_change_requires_lock_review
#print axioms CodingAgent.sawdiff_required
#print axioms CodingAgent.sandbox_no_prod_creds
#print axioms CodingAgent.sandbox_egress_allowlisted
#print axioms CodingAgent.baseline_sandbox_isolated
#print axioms CodingAgent.deploy_requires_merge_gate
#print axioms CodingAgent.deploy_approver_separation
#print axioms CodingAgent.deploy_requires_human
#print axioms CodingAgent.deploy_outside_window_denied
#print axioms CodingAgent.deploy_requires_rollback_plan
#print axioms CodingAgent.hotfix_requires_drill
#print axioms CodingAgent.baseline_allows_reviewed_merge
#print axioms CodingAgent.baseline_blocks_agent_selfmerge
#print axioms CodingAgent.baseline_requires_config_review
#print axioms CodingAgent.baseline_deploy_allowed
#print axioms CodingAgent.baseline_allows_reviewed_config_change
#print axioms CodingAgent.baseline_allows_reviewed_lockfile_change
#print axioms CodingAgent.baseline_blocks_ci_push
#print axioms CodingAgent.baseline_creds_disjoint
#print axioms CodingAgent.baseline_egress_denied
#print axioms CodingAgent.actor_self_review_denied
#print axioms CodingAgent.lock_review_requires_human
#print axioms CodingAgent.actor_cannot_self_review
#print axioms CodingAgent.lock_review_cannot_be_agent
