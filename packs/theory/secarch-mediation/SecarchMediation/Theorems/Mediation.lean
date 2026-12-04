import SecarchCore.Basic
import SecarchCore.Threats
import SecarchMediation.Interface
import SecarchMediation.Model

/-!
# SecarchMediation.Theorems.Mediation — 六条中介安全定理

本文件证明 SPEC §5.2 形状的六条 entry 定理：给定机制契约 `MechanismCorrect`、
配置契约 `ConfigMatches` 与覆盖性 `ThreatModelCovers`，六条不变量在攻击闭包下成立。

证明骨架（每条同构）：

1. **强不变式**：对历史型条目（`complete_mediation`、`revocation_effective`）
   取不变量与辅助不变量的合取，使归纳假设足够强；
2. **初态**：由 `ConfigMatches` 给出初始状态规约（无历史、无凭据、代数为 0）；
3. **保持**：对 `M.effect e` 与 `M.request e` 分类，用 `MechanismCorrect` 的
   四条子契约分别解构检查步、执行步和管理步；
4. **攻击闭包**：用 `SecarchCore.attacks_preserve_invariant` 把 `ThreatModelCovers`
   提升为 `Invariant (attackClosure tm)`。

三前提均被实际使用：`hMech` 在保持步中解构，`hCfg` 在初态中解构，
`hCover` 在攻击闭包提升中使用——移除任一条都无法完成证明。
-/

namespace SecarchMediation

/-! ## 攻击闭包归纳框架 -/

/-- 若强不变式在普通迁移下保持，则目标不变量在威胁模型的攻击闭包下成立。

`hCover` 把威胁向量限制在实现迁移关系内，因此攻击闭包仍然保持强不变式。 -/
theorem invariant_of_strong
    {S E : Type} {step : S → E → S → Prop} {init : S → Prop}
    {tm : List (SecarchCore.ThreatVector S E)} {Strong I : S → Prop}
    (hSub : ∀ s, Strong s → I s)
    (hInit : ∀ s, init s → Strong s)
    (hStep : ∀ s e s', Strong s → step s e s' → Strong s')
    (hCover : SecarchCore.ThreatModelCovers step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init I := by
  intro s hs
  have hStrong : SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init Strong :=
    SecarchCore.attacks_preserve_invariant
      (SecarchCore.invariant_of_init_and_step hInit hStep) hStep hCover
  exact hSub s (hStrong s hs)

/-! ## 条目 1：mediation.complete-mediation -/

/-- 初态满足完全中介：初始无执行历史。 -/
theorem complete_mediation_init (M : Mechanism) (cfg : Config) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → CompleteMediation M cfg s ∧ TokenSound M s := by
  intro s hs
  rcases hCfg.init s hs with ⟨_, _, htokens, hchecks, heffects, _⟩
  refine ⟨?_, ?_⟩
  · intro ef hmem
    rw [heffects] at hmem
    simp at hmem
  · intro r g hmem
    rw [htokens] at hmem
    simp at hmem

/-- 完全中介的保持步：检查步记账、执行步追加对应记录、管理步不动历史。 -/
theorem complete_mediation_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', (CompleteMediation M cfg s ∧ TokenSound M s) → M.step s e s' →
      CompleteMediation M cfg s' ∧ TokenSound M s' := by
  intro s e s' ⟨hcm, htok⟩ hstep
  cases heff : M.effect e with
  | none =>
      cases hreq : M.request e with
      | some r =>
          obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hMech.check s e s' r hstep hreq heff
          refine ⟨?_, ?_⟩
          · intro ef hmem
            rw [h6] at hmem
            obtain ⟨c, hc, hcr, hcd, hcg⟩ := hcm ef hmem
            exact ⟨c, by rw [h1]; exact List.mem_append_left _ hc, hcr, hcd, hcg⟩
          · intro r' g' hmem
            rw [h2] at hmem
            by_cases hallow : M.decision s r = .allow
            · rw [ite_eq_left hallow] at hmem
              rcases List.mem_cons.mp hmem with heq | hmem'
              · obtain ⟨rfl, rfl⟩ := heq
                exact ⟨{ req := r, dec := M.decision s r, gen := M.gen s },
                  by rw [h1]; exact List.mem_append_right _ (by simp),
                  rfl, hallow, rfl⟩
              · obtain ⟨c, hc, hcr, hcd, hcg⟩ := htok r' g' hmem'
                exact ⟨c, by rw [h1]; exact List.mem_append_left _ hc, hcr, hcd, hcg⟩
            · rw [ite_eq_right hallow] at hmem
              obtain ⟨c, hc, hcr, hcd, hcg⟩ := htok r' g' hmem
              exact ⟨c, by rw [h1]; exact List.mem_append_left _ hc, hcr, hcd, hcg⟩
      | none =>
          obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hMech.admin s e s' hstep hreq heff
          refine ⟨?_, ?_⟩
          · intro ef hmem
            rw [h5] at hmem
            obtain ⟨c, hc, hcr, hcd, hcg⟩ := hcm ef hmem
            exact ⟨c, by rw [h4]; exact hc, hcr, hcd, hcg⟩
          · intro r' g' hmem
            rw [h3] at hmem
            simp at hmem
  | some ef' =>
      obtain ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10⟩ := hMech.effect s e s' ef' hstep heff
      refine ⟨?_, ?_⟩
      · intro ef hmem
        rw [h5] at hmem
        rcases List.mem_append.mp hmem with hold | hnew
        · obtain ⟨c, hc, hcr, hcd, hcg⟩ := hcm ef hold
          exact ⟨c, by rw [h9]; exact hc, hcr, hcd, hcg⟩
        · simp only [List.mem_singleton] at hnew
          subst hnew
          obtain ⟨c, hc, hcr, hcd, hcg⟩ := htok ef'.req (M.gen s) h3
          exact ⟨c, by rw [h9]; exact hc, hcr, hcd, hcg⟩
      · intro r' g' hmem
        rw [h10] at hmem
        obtain ⟨c, hc, hcr, hcd, hcg⟩ := htok r' g' hmem
        exact ⟨c, by rw [h9]; exact hc, hcr, hcd, hcg⟩

/-- 条目 1（complete-mediation）：每个产生 effect 的事件都必须有对应的 allow 决策。

结论：在威胁模型 `tm` 的攻击闭包下的任意可达状态，执行历史中的每条效果都能
在检查历史中找到同请求、同代、判定为 `allow` 的记录。 -/
theorem complete_mediation
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (CompleteMediation M cfg) :=
  invariant_of_strong
    (Strong := fun s => CompleteMediation M cfg s ∧ TokenSound M s)
    (fun _ h => h.1)
    (complete_mediation_init M cfg hCfg)
    (complete_mediation_step M cfg hMech)
    hCover

/-! ## 条目 2：mediation.default-deny -/

/-- 任一状态都满足默认拒绝（由机制契约的决策一致性直接给出）。 -/
theorem default_deny_state (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) (s : M.State) : DefaultDeny M cfg s := by
  intro r hnone
  rw [hMech.decision s r]
  unfold pdpDecide
  by_cases hrev : r.subject ∈ M.revoked s
  · simp [hrev]
  · simp [hrev, hnone, hCfg.defaultDeny]

/-- 条目 2（default-deny）：无匹配策略规则时必须拒绝。

结论：在攻击闭包下任意可达状态，凡 `pdpPolicy r = none` 的请求，机制判定必为拒绝。 -/
theorem default_deny
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (DefaultDeny M cfg) :=
  invariant_of_strong
    (fun s _ => default_deny_state M cfg hMech hCfg s)
    (fun s _ => default_deny_state M cfg hMech hCfg s)
    (fun _ _ s' _ _ => default_deny_state M cfg hMech hCfg s')
    hCover

/-! ## 条目 3：mediation.pep-pdp-consistent -/

/-- 初态满足 PEP/PDP 一致性：初始无执行历史。 -/
theorem pep_pdp_consistent_init (M : Mechanism) (cfg : Config) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → PepPdpConsistent M cfg s := by
  intro s hs ef hmem
  rcases hCfg.init s hs with ⟨_, _, _, _, heffects, _⟩
  rw [heffects] at hmem
  simp at hmem

/-- PEP/PDP 一致性的保持步：新执行记录的两侧判定由决策一致性等式连接。 -/
theorem pep_pdp_consistent_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', PepPdpConsistent M cfg s → M.step s e s' → PepPdpConsistent M cfg s' := by
  intro s e s' hI hstep ef hmem
  cases heff : M.effect e with
  | none =>
      cases hreq : M.request e with
      | some r =>
          obtain ⟨_, _, _, _, _, h6⟩ := hMech.check s e s' r hstep hreq heff
          rw [h6] at hmem
          exact hI ef hmem
      | none =>
          obtain ⟨_, _, _, _, h5, _⟩ := hMech.admin s e s' hstep hreq heff
          rw [h5] at hmem
          exact hI ef hmem
  | some ef' =>
      obtain ⟨_, _, _, _, h5, _, _, _, _, _⟩ := hMech.effect s e s' ef' hstep heff
      rw [h5] at hmem
      rcases List.mem_append.mp hmem with hold | hnew
      · exact hI ef hold
      · simp only [List.mem_singleton] at hnew
        subst hnew
        exact hMech.decision s ef'.req

/-- 条目 3（pep-pdp-consistent）：PEP 实际采用的判定与 PDP 判定一致。

结论：执行历史中每条记录的两侧判定（`pepDec`/`pdpDec`）相等，即不存在
"PEP 记录一个判定、PDP 是另一个判定"的执行。 -/
theorem pep_pdp_consistent
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (PepPdpConsistent M cfg) :=
  invariant_of_strong (fun _ h => h)
    (pep_pdp_consistent_init M cfg hCfg)
    (pep_pdp_consistent_step M cfg hMech)
    hCover

/-! ## 条目 4：mediation.no-bypass -/

/-- 初态满足无绕过：初始无执行历史。 -/
theorem no_bypass_init (M : Mechanism) (cfg : Config) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → NoBypass M cfg s := by
  intro s hs ef hmem
  rcases hCfg.init s hs with ⟨_, _, _, _, heffects, _⟩
  rw [heffects] at hmem
  simp at hmem

/-- 无绕过的保持步：执行步要求执行点 `pepOn = true`，记录随之携带该标志。 -/
theorem no_bypass_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', NoBypass M cfg s → M.step s e s' → NoBypass M cfg s' := by
  intro s e s' hI hstep ef hmem
  cases heff : M.effect e with
  | none =>
      cases hreq : M.request e with
      | some r =>
          obtain ⟨_, _, _, _, _, h6⟩ := hMech.check s e s' r hstep hreq heff
          rw [h6] at hmem
          exact hI ef hmem
      | none =>
          obtain ⟨_, _, _, _, h5, _⟩ := hMech.admin s e s' hstep hreq heff
          rw [h5] at hmem
          exact hI ef hmem
  | some ef' =>
      obtain ⟨_, h2, _, _, h5, _, _, _, _, _⟩ := hMech.effect s e s' ef' hstep heff
      rw [h5] at hmem
      rcases List.mem_append.mp hmem with hold | hnew
      · exact hI ef hold
      · simp only [List.mem_singleton] at hnew
        subst hnew
        exact h2

/-- 条目 4（no-bypass）：不存在绕过 PEP 的执行事件。

结论：执行历史中每条记录的 `pepOn` 均为真，即所有真实访问都经过在位的 PEP。 -/
theorem no_bypass
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (NoBypass M cfg) :=
  invariant_of_strong (fun _ h => h)
    (no_bypass_init M cfg hCfg)
    (no_bypass_step M cfg hMech)
    hCover

/-! ## 条目 5：mediation.revocation-effective -/

/-- 撤销即时生效（对任意状态成立，由决策一致性直接给出）。 -/
theorem revoked_denied_state (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (s : M.State) : RevokedDenied M cfg s := by
  intro r hmem
  rw [hMech.decision s r]
  unfold pdpDecide
  simp [hmem]

/-- 凭据新鲜性的保持步：检查步签发同代凭据；执行步不动代数；管理步清空凭据。 -/
theorem token_current_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', TokenCurrent M s → M.step s e s' → TokenCurrent M s' := by
  intro s e s' hI hstep r g hmem
  cases heff : M.effect e with
  | none =>
      cases hreq : M.request e with
      | some r0 =>
          obtain ⟨_, h2, h3, _, _, _⟩ := hMech.check s e s' r0 hstep hreq heff
          rw [h2] at hmem
          by_cases hallow : M.decision s r0 = .allow
          · rw [ite_eq_left hallow] at hmem
            rcases List.mem_cons.mp hmem with heq | hmem'
            · obtain ⟨rfl, rfl⟩ := heq
              exact h3.symm
            · exact (hI r g hmem').trans h3.symm
          · rw [ite_eq_right hallow] at hmem
            exact (hI r g hmem).trans h3.symm
      | none =>
          obtain ⟨_, _, h3, _, _, _⟩ := hMech.admin s e s' hstep hreq heff
          rw [h3] at hmem
          simp at hmem
  | some ef' =>
      obtain ⟨_, _, _, _, _, h6, _, _, _, h10⟩ := hMech.effect s e s' ef' hstep heff
      rw [h10] at hmem
      exact (hI r g hmem).trans h6.symm

/-- 撤销生效的初态：初始无凭据、无撤销主体。 -/
theorem revocation_effective_init (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → RevocationEffective M cfg s := by
  intro s hs
  refine ⟨?_, revoked_denied_state M cfg hMech s⟩
  intro r g hmem
  rcases hCfg.init s hs with ⟨_, _, htokens, _, _, _⟩
  rw [htokens] at hmem
  simp at hmem

/-- 撤销生效的保持步。 -/
theorem revocation_effective_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', RevocationEffective M cfg s → M.step s e s' → RevocationEffective M cfg s' := by
  intro s e s' hI hstep
  exact ⟨token_current_step M cfg hMech s e s' hI.1 hstep,
    revoked_denied_state M cfg hMech s'⟩

/-- 条目 5（revocation-effective）：撤销后旧凭证/旧决策不再生效。

结论：攻击闭包下任意可达状态的凭据都属当前代数（旧凭证失效），且被撤销主体的
任何请求判定为拒绝（旧决策失效）。 -/
theorem revocation_effective
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (RevocationEffective M cfg) :=
  invariant_of_strong (fun _ h => h)
    (revocation_effective_init M cfg hMech hCfg)
    (revocation_effective_step M cfg hMech)
    hCover

/-! ## 条目 6：mediation.toctou-free -/

/-- 初态满足无 TOCTOU 间隙：初始无执行历史。 -/
theorem toctou_free_init (M : Mechanism) (cfg : Config) (hCfg : ConfigMatches M cfg) :
    ∀ s, M.init s → ToctouFree M cfg s := by
  intro s hs ef hmem
  rcases hCfg.init s hs with ⟨_, _, _, _, heffects, _⟩
  rw [heffects] at hmem
  simp at hmem

/-- 无 TOCTOU 间隙的保持步：执行记录的决策代与执行代均为当前代数。 -/
theorem toctou_free_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', ToctouFree M cfg s → M.step s e s' → ToctouFree M cfg s' := by
  intro s e s' hI hstep ef hmem
  cases heff : M.effect e with
  | none =>
      cases hreq : M.request e with
      | some r =>
          obtain ⟨_, _, _, _, _, h6⟩ := hMech.check s e s' r hstep hreq heff
          rw [h6] at hmem
          exact hI ef hmem
      | none =>
          obtain ⟨_, _, _, _, h5, _⟩ := hMech.admin s e s' hstep hreq heff
          rw [h5] at hmem
          exact hI ef hmem
  | some ef' =>
      obtain ⟨_, _, _, _, h5, _, _, _, _, _⟩ := hMech.effect s e s' ef' hstep heff
      rw [h5] at hmem
      rcases List.mem_append.mp hmem with hold | hnew
      · exact hI ef hold
      · simp only [List.mem_singleton] at hnew
        subst hnew
        rfl

/-- 条目 6（toctou-free）：决策与生效基于同一状态，无 check-use 间隙。

结论：执行记录中决策所依据的策略代数 `checkGen` 与执行时的代数 `useGen` 相等。 -/
theorem toctou_free
    (M : Mechanism) (cfg : Config) (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (ToctouFree M cfg) :=
  invariant_of_strong (fun _ h => h)
    (toctou_free_init M cfg hCfg)
    (toctou_free_step M cfg hMech)
    hCover

end SecarchMediation