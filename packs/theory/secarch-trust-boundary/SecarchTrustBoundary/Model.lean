import SecarchCore
import SecarchTrustBoundary.Interface

/-!
# SecarchTrustBoundary.Model — 不变量、基础引理与参考机制

本文件是三部分：

1. **不变量**（`AuthBinding` / `TokenContextBound` / `ReplayImpossible` /
   `ConfusedDeputyImpossible`）：四条条目的安全语义，供 `Theorems/TrustBoundary.lean` 使用；
2. **基础引理**（`*_init` / `*_step`）：只用 `MechanismCorrect` / `ConfigMatches`
   子句对任意机制证明「初态成立、单步保持」；
3. **参考机制**（`refMech`）：一个具体实现上述契约的机制，并证明
   `MechanismCorrect` 成立——用来证明前提可满足（非空虚），而不是证明任何真实系统安全。
-/

namespace SecarchTrustBoundary

/-! ## 一、不变量 -/

/-- **认证绑定**：通道上的凭证只能用于它被签发绑定的那个通道；
通道绑定的主体与凭证主体一致。跨通道复用已认证凭证即违反本不变量。 -/
def AuthBinding (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ c cred, M.chanCred s c = some cred →
    cred.channel = c ∧ M.chanBound s c = some cred.subject

/-- **令牌语境绑定**：通道上生效的令牌必须语境自洽——issuer/audience 等于配置、
算法属于允许集合、未超有效期，并且令牌主体等于该通道当前绑定的主体。 -/
def TokenContextBound (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ c tok, M.tokenOn s c = some tok →
    tok.issuer = cfg.issuer ∧
    tok.audience = cfg.audience ∧
    tok.alg ∈ cfg.allowedAlgs ∧
    tok.age ≤ cfg.maxTokenAge ∧
    ∃ p, M.chanBound s c = some p ∧ tok.subject = p

/-- **重放不可能**：通道上生效的令牌，其 nonce 已被消费、序号低于该主体的当前
期望序号（一次性状态已推进）；并且任何重放事件都是恒等迁移（不产生新效果）。 -/
def ReplayImpossible (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  (∀ c tok, M.tokenOn s c = some tok →
    M.seenNonce s tok.nonce ∧ tok.seq < M.seqNo s tok.subject) ∧
  (∀ e, M.kind e = .replay → ∀ s', M.step s e s' → s' = s)

/-- **委托混淆不可能**：所有「代表他人行事」的记录，要么代表的是自己，
要么在状态中存在针对该 (actor, target, action) 的显式授权。 -/
def ConfusedDeputyImpossible (M : Mechanism) (cfg : Config) (s : M.State) : Prop :=
  ∀ a b act, M.actedFor s a b act → a = b ∨ M.authorizedFor s a b act

/-! ## 二、基础引理（初态） -/

/-- 初态无凭证，故认证绑定在初态成立。 -/
theorem auth_binding_init (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → AuthBinding M cfg s := by
  intro s hs
  obtain ⟨_hb, hcred, _ht, _hn, _hq, _ha⟩ := hMech.initEmpty s hs
  intro c cred hpos
  rw [hcred c] at hpos
  cases hpos

/-- 初态无令牌，故令牌语境绑定在初态成立。 -/
theorem token_context_bound_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → TokenContextBound M cfg s := by
  intro s hs
  obtain ⟨_hb, _hc, htok, _hn, _hq, _ha⟩ := hMech.initEmpty s hs
  intro c tok hpos
  rw [htok c] at hpos
  cases hpos

/-- 初态无令牌（第一分量），且重放迁移是恒等迁移（第二分量由契约直接给出）。 -/
theorem replay_impossible_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → ReplayImpossible M cfg s := by
  intro s hs
  obtain ⟨_hb, _hc, htok, _hn, _hq, _ha⟩ := hMech.initEmpty s hs
  refine ⟨?_, ?_⟩
  · intro c tok hpos
    rw [htok c] at hpos
    cases hpos
  · intro e hk s' hstep
    exact hMech.replayStep s e s' hstep hk

/-- 初态无代表行为记录，故委托混淆不变量在初态成立。 -/
theorem confused_deputy_impossible_init (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → ConfusedDeputyImpossible M cfg s := by
  intro s hs
  obtain ⟨_hb, _hc, _ht, _hn, _hq, hacted⟩ := hMech.initEmpty s hs
  intro a b act hpos
  exact absurd hpos (hacted a b act)

/-! ## 三、基础引理（单步保持） -/

/-- 认证绑定单步保持：认证事件只重建该通道的绑定，其它通道由 frame 子句保持；
非认证事件由 `BindFrame` 保持。 -/
theorem auth_binding_step (M : Mechanism) (cfg : Config) (hMech : MechanismCorrect M cfg) :
    ∀ s e s', AuthBinding M cfg s → M.step s e s' → AuthBinding M cfg s' := by
  intro s e s' hinv hstep c cred hpos
  by_cases hk : M.kind e = .authenticate
  · obtain ⟨c0, cred0, p, _hch, _hcaller, _hclaim, _hbid, hsubj, hcredch, hb1, hc1,
      hframe, _htok1, _htokframe, _hnonce, _hseq⟩ :=
      hMech.authStep s e s' hstep hk
    by_cases hc : c = c0
    · have hpos' : M.chanCred s' c0 = some cred := by
        rw [← hc]
        exact hpos
      rw [hc1] at hpos'
      have hcreq : cred = cred0 := (Option.some.inj hpos').symm
      rw [hcreq]
      exact ⟨by rw [hc]; exact hcredch, by rw [hc, hsubj]; exact hb1⟩
    · have hfr := hframe c hc
      have hcredEq : M.chanCred s c = some cred := by
        rw [← hfr.2]
        exact hpos
      obtain ⟨hchc, hbnd⟩ := hinv c cred hcredEq
      exact ⟨hchc, by rw [hfr.1]; exact hbnd⟩
  · have hfr := hMech.bindFrame s e s' hstep hk
    have hcredEq : M.chanCred s c = some cred := by
      rw [← hfr.2 c]
      exact hpos
    obtain ⟨hchc, hbnd⟩ := hinv c cred hcredEq
    exact ⟨hchc, by rw [hfr.1 c]; exact hbnd⟩

/-- 令牌语境绑定单步保持：令牌接受事件按配置校验四项语境并绑定到通道主体；
认证事件清空被认证通道的令牌；其余迁移由 `TokenFrame` / `BindFrame` 保持。 -/
theorem token_context_bound_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg) :
    ∀ s e s', TokenContextBound M cfg s → M.step s e s' → TokenContextBound M cfg s' := by
  intro s e s' hinv hstep c tok hpos
  by_cases hk : M.kind e = .authenticate
  · obtain ⟨c0, _cred0, _p, _hch, _hcaller, _hclaim, _hbid, _hsubj, _hcredch, _hb1, _hc1,
      hframe, htokNone, hframeTok, _hnonce, _hseq⟩ :=
      hMech.authStep s e s' hstep hk
    by_cases hc : c = c0
    · have hpos' : M.tokenOn s' c0 = some tok := by
        rw [← hc]
        exact hpos
      rw [htokNone] at hpos'
      cases hpos'
    · have ht : M.tokenOn s c = some tok := by
        rw [← hframeTok c hc]
        exact hpos
      obtain ⟨h1, h2, h3, h4, h5⟩ := hinv c tok ht
      obtain ⟨p', hb, hs⟩ := h5
      exact ⟨h1, h2, h3, h4, p', by rw [(hframe c hc).1]; exact hb, hs⟩
  · by_cases hcall : M.kind e = .call
    · by_cases htok : ∃ t : Token, M.token e = some t
      · obtain ⟨t0, htok0⟩ := htok
        obtain ⟨c0, cred0, _hch, _hcaller, hbnd, hcheck, hsubj, _hnonce, _hseq, hton,
          hframeTok, _hnonceEq, _hseqEq⟩ :=
            hMech.tokenAccept s e s' t0 hstep hcall htok0
        have hbf := hMech.bindFrame s e s' hstep hk
        by_cases hc : c = c0
        · have hton' : M.tokenOn s' c = some t0 := by
            rw [hc]
            exact hton
          have htok_eq : tok = t0 := Option.some.inj (hpos.symm.trans hton')
          have hiff := (hCfg.checkToken_iff t0).mp hcheck
          have hbnd' : M.chanBound s c = some cred0.subject := by
            rw [← hc] at hbnd
            exact hbnd
          refine ⟨?_, ?_, ?_, ?_, cred0.subject, ?_, ?_⟩
          · rw [htok_eq]; exact hiff.1
          · rw [htok_eq]; exact hiff.2.1
          · rw [htok_eq, hiff.2.2.1]; exact hCfg.selectedAlg_mem
          · rw [htok_eq]; exact hiff.2.2.2
          · rw [hbf.1 c]; exact hbnd'
          · rw [htok_eq]; exact hsubj
        · have ht : M.tokenOn s c = some tok := by
            rw [← hframeTok c hc]
            exact hpos
          obtain ⟨h1, h2, h3, h4, h5⟩ := hinv c tok ht
          obtain ⟨p', hb, hs⟩ := h5
          exact ⟨h1, h2, h3, h4, p', by rw [hbf.1 c]; exact hb, hs⟩
      · have his : ¬ IsTokenCall M e := fun hs => htok hs.2
        have hfr := hMech.tokenFrame s e s' hstep hk his
        have hbf := hMech.bindFrame s e s' hstep hk
        have ht : M.tokenOn s c = some tok := by
          rw [← hfr c]
          exact hpos
        obtain ⟨h1, h2, h3, h4, h5⟩ := hinv c tok ht
        obtain ⟨p', hb, hs⟩ := h5
        exact ⟨h1, h2, h3, h4, p', by rw [hbf.1 c]; exact hb, hs⟩
    · have his : ¬ IsTokenCall M e := fun hs => hcall hs.1
      have hfr := hMech.tokenFrame s e s' hstep hk his
      have hbf := hMech.bindFrame s e s' hstep hk
      have ht : M.tokenOn s c = some tok := by
        rw [← hfr c]
        exact hpos
      obtain ⟨h1, h2, h3, h4, h5⟩ := hinv c tok ht
      obtain ⟨p', hb, hs⟩ := h5
      exact ⟨h1, h2, h3, h4, p', by rw [hbf.1 c]; exact hb, hs⟩

/-- 重放不可能单步保持：令牌接受推进 nonce/序号单调状态，认证清空对应通道令牌；
其余迁移不动令牌。重放分量由契约直接给出。 -/
theorem replay_impossible_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s e s', ReplayImpossible M cfg s → M.step s e s' → ReplayImpossible M cfg s' := by
  intro s e s' hinv hstep
  obtain ⟨htokInv, _hrep⟩ := hinv
  have hmonoN := hMech.monotone.1 s e s' hstep
  have hmonoQ := hMech.monotone.2 s e s' hstep
  constructor
  · intro c tok hpos
    by_cases hk : M.kind e = .authenticate
    · obtain ⟨c0, _cred0, _p, _hch, _hcaller, _hclaim, _hbid, _hsubj, _hcredch, _hb1, _hc1,
        _hframe, htokNone, hframeTok, _hnonce, _hseq⟩ :=
          hMech.authStep s e s' hstep hk
      by_cases hc : c = c0
      · have hpos' : M.tokenOn s' c0 = some tok := by
          rw [← hc]
          exact hpos
        rw [htokNone] at hpos'
        cases hpos'
      · have ht : M.tokenOn s c = some tok := by
          rw [← hframeTok c hc]
          exact hpos
        obtain ⟨hn, hlt⟩ := htokInv c tok ht
        exact ⟨hmonoN tok.nonce hn, Nat.lt_of_lt_of_le hlt (hmonoQ tok.subject)⟩
    · by_cases hcall : M.kind e = .call
      · by_cases htok' : ∃ t : Token, M.token e = some t
        · obtain ⟨t0, htok0⟩ := htok'
          obtain ⟨c0, _cred0, _hch, _hcaller, _hbnd, _hcheck, _hsubj, _hnonce, hseq0, hton,
            hframeTok, hnonceEq, hseqEq⟩ :=
              hMech.tokenAccept s e s' t0 hstep hcall htok0
          by_cases hc : c = c0
          · have hton' : M.tokenOn s' c = some t0 := by
              rw [hc]
              exact hton
            have htok_eq : tok = t0 := Option.some.inj (hpos.symm.trans hton')
            subst htok_eq
            refine ⟨?_, ?_⟩
            · rw [hnonceEq tok.nonce]
              left
              rfl
            · rw [hseqEq tok.subject]
              simp
          · have ht : M.tokenOn s c = some tok := by
              rw [← hframeTok c hc]
              exact hpos
            obtain ⟨hn, hlt⟩ := htokInv c tok ht
            refine ⟨?_, ?_⟩
            · rw [hnonceEq tok.nonce]
              right
              exact hn
            · by_cases hEq : tok.subject = t0.subject
              · rw [hseqEq tok.subject]
                simp [hEq]
                have hlt' : tok.seq < M.seqNo s t0.subject := by rw [← hEq]; exact hlt
                rw [hseq0] at hlt'
                exact Nat.lt_succ_of_lt hlt'
              · rw [hseqEq tok.subject]
                simp [hEq]
                exact hlt
        · have his : ¬ IsTokenCall M e := fun hs => htok' hs.2
          have hfr := hMech.tokenFrame s e s' hstep hk his
          have ht : M.tokenOn s c = some tok := by
            rw [← hfr c]
            exact hpos
          obtain ⟨hn, hlt⟩ := htokInv c tok ht
          exact ⟨hmonoN tok.nonce hn, Nat.lt_of_lt_of_le hlt (hmonoQ tok.subject)⟩
      · have his : ¬ IsTokenCall M e := fun hs => hcall hs.1
        have hfr := hMech.tokenFrame s e s' hstep hk his
        have ht : M.tokenOn s c = some tok := by
          rw [← hfr c]
          exact hpos
        obtain ⟨hn, hlt⟩ := htokInv c tok ht
        exact ⟨hmonoN tok.nonce hn, Nat.lt_of_lt_of_le hlt (hmonoQ tok.subject)⟩
  · intro e' hk s'' hstep''
    exact hMech.replayStep s' e' s'' hstep'' hk

/-- 委托混淆不可能单步保持：代表调用只能新增「代表目标」的记录且必须有显式授权；
其它迁移由 `ActedFrame` 保持，授权由 `LogFrame` 单调保存。 -/
theorem confused_deputy_impossible_step (M : Mechanism) (cfg : Config)
    (hMech : MechanismCorrect M cfg) :
    ∀ s e s', ConfusedDeputyImpossible M cfg s → M.step s e s' →
      ConfusedDeputyImpossible M cfg s' := by
  intro s e s' hinv hstep a b act hpos
  by_cases hk : M.kind e = .delegateCall
  · obtain ⟨c0, cred0, b0, act0, _hch, _hcaller, _hbnd, _hbehalf, _hact, hperm, _hactedNew,
      hactedEq, _hbind, _htok, _hnonce, _hseq⟩ :=
        hMech.delegateStep s e s' hstep hk
    rcases (hactedEq a b act).mp hpos with ⟨ha, hb, hac⟩ | hold
    · rcases hperm with hsame | hauth
      · left
        rw [ha, hb]
        exact hsame
      · right
        rw [ha, hb, hac]
        exact hMech.logFrame.1 s e s' hstep cred0.subject b0 act0 hauth
    · rcases hinv a b act hold with hsame | hauth
      · left
        exact hsame
      · right
        exact hMech.logFrame.1 s e s' hstep a b act hauth
  · have hactedEq := hMech.actedFrame s e s' hstep hk
    have hold : M.actedFor s a b act := (hactedEq a b act).mp hpos
    rcases hinv a b act hold with hsame | hauth
    · left
      exact hsame
    · right
      exact hMech.logFrame.1 s e s' hstep a b act hauth

/-! ## 四、参考机制 `refMech` -/

/-- 参考机制的可变状态：通道绑定、当前凭证/令牌、一次性 nonce 集合、主体序号、
显式授权关系与代表行为日志。 -/
structure RefState where
  /-- 通道 → 已认证主体。 -/
  bound : Channel → Option Principal
  /-- 通道 → 认证凭证。 -/
  creds : Channel → Option Credential
  /-- 通道 → 当前有效令牌。 -/
  tokens : Channel → Option Token
  /-- 已消费 nonce 的布尔特征函数。 -/
  nonces : Nonce → Bool
  /-- 主体 → 已接受令牌的最大序号。 -/
  seqs : Principal → Nat
  /-- 显式授权关系：a 授权 b 代表自己执行 act。 -/
  authz : Principal → Principal → Action → Bool
  /-- 代表行为日志。 -/
  acted : Principal → Principal → Action → Bool

/-- 参考机制的规范初始状态：全部为空。 -/
def refEmpty : RefState where
  bound := fun _ => none
  creds := fun _ => none
  tokens := fun _ => none
  nonces := fun _ => false
  seqs := fun _ => 0
  authz := fun _ _ _ => false
  acted := fun _ _ _ => false

/-- 参考机制的初始状态谓词：空状态就是唯一初态。 -/
def refInit (s : RefState) : Prop :=
  (∀ c, s.bound c = none) ∧
  (∀ c, s.creds c = none) ∧
  (∀ c, s.tokens c = none) ∧
  (∀ n, s.nonces n = false) ∧
  (∀ p, s.seqs p = 0) ∧
  (∀ a b act, s.acted a b act = false)

/-- 认证事件的效果：绑定通道、记录凭证、清空该通道旧令牌。 -/
def refBind (s : RefState) (c : Channel) (cred : Credential) : RefState :=
  { s with
    bound := fun c' => if c' = c then some cred.subject else s.bound c'
    creds := fun c' => if c' = c then some cred else s.creds c'
    tokens := fun c' => if c' = c then none else s.tokens c' }

/-- 令牌接受事件的效果：记录令牌、消费 nonce、推进主体序号。 -/
def refAccept (s : RefState) (c : Channel) (tok : Token) : RefState :=
  { s with
    tokens := fun c' => if c' = c then some tok else s.tokens c'
    nonces := fun n => if n = tok.nonce then true else s.nonces n
    seqs := fun p => if p = tok.subject then tok.seq + 1 else s.seqs p }

/-- 代表调用事件的效果：追加代表行为日志。 -/
def refAct (s : RefState) (a b : Principal) (act : Action) : RefState :=
  { s with
    acted := fun a' b' act' => if a' = a ∧ b' = b ∧ act' = act then true else s.acted a' b' act' }

/-- 授权事件的效果：把自己授权给另一位主体代表。 -/
def refGrant (s : RefState) (a b : Principal) (act : Action) : RefState :=
  { s with
    authz := fun a' b' act' => if a' = a ∧ b' = b ∧ act' = act then true else s.authz a' b' act' }

/-- 参考机制的令牌语境校验：issuer、audience、算法、有效期四项检查。 -/
def refCheckToken (cfg : Config) (tok : Token) : Bool :=
  (tok.issuer == cfg.issuer) && (tok.audience == cfg.audience) &&
    (tok.alg == cfg.selectedAlg) && decide (tok.age ≤ cfg.maxTokenAge)

/-- 参考机制的事件：事件类别加各投影载荷。 -/
structure RefEvent where
  /-- 事件类别。 -/
  kind : EventKind
  /-- 通道（认证/调用事件使用）。 -/
  ch : Option Channel := none
  /-- 调用方凭证（认证事件使用；调用/代表事件可携带）。 -/
  cred : Option Credential := none
  /-- 令牌（携带令牌的调用事件使用）。 -/
  tok : Option Token := none
  /-- 声明的身份（认证事件使用）。 -/
  claim : Option Principal := none
  /-- 被绑定身份（认证事件使用）。 -/
  boundId : Option Principal := none
  /-- 被代表的身份（代表调用/授权事件使用）。 -/
  behalf : Option Principal := none
  /-- 被代表的行为（代表调用/授权事件使用）。 -/
  act : Option Action := none

/-- 认证事件语义：凭证必须属于该通道，声明的身份与凭证主体一致。 -/
def refAuthStep (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  ∃ c cred p,
    e.ch = some c ∧ e.cred = some cred ∧ cred.channel = c ∧ cred.subject = p ∧
    e.claim = some p ∧ e.boundId = some p ∧ s' = refBind s c cred

/-- 调用事件语义：不携带令牌，或携带通过语境校验的一次性令牌。 -/
def refCallStep (cfg : Config) (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  (e.tok = none ∧ s' = s) ∨
  ∃ c cred tok,
    e.ch = some c ∧ e.cred = some cred ∧ e.tok = some tok ∧
    s.bound c = some cred.subject ∧ refCheckToken cfg tok = true ∧
    tok.subject = cred.subject ∧ s.nonces tok.nonce = false ∧
    s.seqs tok.subject = tok.seq ∧ s' = refAccept s c tok

/-- 代表调用事件语义：调用方已认证；代表自身或持显式授权；追加日志。 -/
def refDelegateStep (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  ∃ c cred b act,
    e.ch = some c ∧ e.cred = some cred ∧ s.bound c = some cred.subject ∧
    e.behalf = some b ∧ e.act = some act ∧
    (cred.subject = b ∨ s.authz cred.subject b act = true) ∧
    s' = refAct s cred.subject b act

/-- 授权事件语义：主体只能为自己签发显式授权。 -/
def refGrantStep (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  ∃ c cred b act,
    e.ch = some c ∧ e.cred = some cred ∧ s.bound c = some cred.subject ∧
    e.behalf = some b ∧ e.act = some act ∧ cred.subject = b ∧
    s' = refGrant s cred.subject b act

/-- 一步迁移：按事件类别分派。 -/
def refStep (cfg : Config) (s : RefState) (e : RefEvent) (s' : RefState) : Prop :=
  (e.kind = .authenticate ∧ refAuthStep s e s') ∨
  (e.kind = .call ∧ refCallStep cfg s e s') ∨
  (e.kind = .delegateCall ∧ refDelegateStep s e s') ∨
  (e.kind = .replay ∧ s' = s) ∨
  (e.kind = .grant ∧ refGrantStep s e s') ∨
  (e.kind = .other ∧ s' = s)

/-- 参考机制：`Mechanism` 接口的具体实现。 -/
abbrev refMech (cfg : Config) : Mechanism where
  State := RefState
  Event := RefEvent
  init := refInit
  step := refStep cfg
  kind := fun e => e.kind
  caller := fun e => e.cred
  channel := fun e => e.ch
  token := fun e => e.tok
  claimedIdentity := fun e => e.claim
  boundIdentity := fun e => e.boundId
  onBehalfOf := fun e => e.behalf
  action := fun e => e.act
  chanBound := fun s c => s.bound c
  chanCred := fun s c => s.creds c
  tokenOn := fun s c => s.tokens c
  seenNonce := fun s n => s.nonces n = true
  seqNo := fun s p => s.seqs p
  authorizedFor := fun s a b act => s.authz a b act = true
  actedFor := fun s a b act => s.acted a b act = true
  checkToken := refCheckToken

/-! ### 参考机制的投影与更新引理 -/

@[simp] theorem refMech_kind (cfg : Config) (e : RefEvent) :
    (refMech cfg).kind e = e.kind := rfl

@[simp] theorem refMech_caller (cfg : Config) (e : RefEvent) :
    (refMech cfg).caller e = e.cred := rfl

@[simp] theorem refMech_channel (cfg : Config) (e : RefEvent) :
    (refMech cfg).channel e = e.ch := rfl

@[simp] theorem refMech_token (cfg : Config) (e : RefEvent) :
    (refMech cfg).token e = e.tok := rfl

@[simp] theorem refMech_claimedIdentity (cfg : Config) (e : RefEvent) :
    (refMech cfg).claimedIdentity e = e.claim := rfl

@[simp] theorem refMech_boundIdentity (cfg : Config) (e : RefEvent) :
    (refMech cfg).boundIdentity e = e.boundId := rfl

@[simp] theorem refMech_onBehalfOf (cfg : Config) (e : RefEvent) :
    (refMech cfg).onBehalfOf e = e.behalf := rfl

@[simp] theorem refMech_action (cfg : Config) (e : RefEvent) :
    (refMech cfg).action e = e.act := rfl

@[simp] theorem refMech_chanBound (cfg : Config) (s : RefState) (c : Channel) :
    (refMech cfg).chanBound s c = s.bound c := rfl

@[simp] theorem refMech_chanCred (cfg : Config) (s : RefState) (c : Channel) :
    (refMech cfg).chanCred s c = s.creds c := rfl

@[simp] theorem refMech_tokenOn (cfg : Config) (s : RefState) (c : Channel) :
    (refMech cfg).tokenOn s c = s.tokens c := rfl

@[simp] theorem refMech_seenNonce (cfg : Config) (s : RefState) (n : Nonce) :
    (refMech cfg).seenNonce s n ↔ (s.nonces n = true) := Iff.rfl

@[simp] theorem refMech_seqNo (cfg : Config) (s : RefState) (p : Principal) :
    (refMech cfg).seqNo s p = s.seqs p := rfl

@[simp] theorem refMech_authorizedFor (cfg : Config) (s : RefState) (a b : Principal) (act : Action) :
    (refMech cfg).authorizedFor s a b act ↔ (s.authz a b act = true) := Iff.rfl

@[simp] theorem refMech_actedFor (cfg : Config) (s : RefState) (a b : Principal) (act : Action) :
    (refMech cfg).actedFor s a b act ↔ (s.acted a b act = true) := Iff.rfl

@[simp] theorem refBind_bound (s : RefState) (c : Channel) (cred : Credential) (c' : Channel) :
    (refBind s c cred).bound c' = if c' = c then some cred.subject else s.bound c' := by
  simp [refBind]

@[simp] theorem refBind_creds (s : RefState) (c : Channel) (cred : Credential) (c' : Channel) :
    (refBind s c cred).creds c' = if c' = c then some cred else s.creds c' := by
  simp [refBind]

@[simp] theorem refBind_tokens (s : RefState) (c : Channel) (cred : Credential) (c' : Channel) :
    (refBind s c cred).tokens c' = if c' = c then none else s.tokens c' := by
  simp [refBind]

@[simp] theorem refBind_nonces (s : RefState) (c : Channel) (cred : Credential) (n : Nonce) :
    (refBind s c cred).nonces n = s.nonces n := by
  simp [refBind]

@[simp] theorem refBind_seqs (s : RefState) (c : Channel) (cred : Credential) (p : Principal) :
    (refBind s c cred).seqs p = s.seqs p := by
  simp [refBind]

@[simp] theorem refBind_authz (s : RefState) (c : Channel) (cred : Credential)
    (a b : Principal) (act : Action) :
    (refBind s c cred).authz a b act = s.authz a b act := by
  simp [refBind]

@[simp] theorem refBind_acted (s : RefState) (c : Channel) (cred : Credential)
    (a b : Principal) (act : Action) :
    (refBind s c cred).acted a b act = s.acted a b act := by
  simp [refBind]

@[simp] theorem refAccept_bound (s : RefState) (c : Channel) (tok : Token) (c' : Channel) :
    (refAccept s c tok).bound c' = s.bound c' := by
  simp [refAccept]

@[simp] theorem refAccept_creds (s : RefState) (c : Channel) (tok : Token) (c' : Channel) :
    (refAccept s c tok).creds c' = s.creds c' := by
  simp [refAccept]

@[simp] theorem refAccept_tokens (s : RefState) (c : Channel) (tok : Token) (c' : Channel) :
    (refAccept s c tok).tokens c' = if c' = c then some tok else s.tokens c' := by
  simp [refAccept]

@[simp] theorem refAccept_nonces (s : RefState) (c : Channel) (tok : Token) (n : Nonce) :
    (refAccept s c tok).nonces n = if n = tok.nonce then true else s.nonces n := by
  simp [refAccept]

@[simp] theorem refAccept_seqs (s : RefState) (c : Channel) (tok : Token) (p : Principal) :
    (refAccept s c tok).seqs p = if p = tok.subject then tok.seq + 1 else s.seqs p := by
  simp [refAccept]

@[simp] theorem refAccept_authz (s : RefState) (c : Channel) (tok : Token)
    (a b : Principal) (act : Action) :
    (refAccept s c tok).authz a b act = s.authz a b act := by
  simp [refAccept]

@[simp] theorem refAccept_acted (s : RefState) (c : Channel) (tok : Token)
    (a b : Principal) (act : Action) :
    (refAccept s c tok).acted a b act = s.acted a b act := by
  simp [refAccept]

@[simp] theorem refAct_bound (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refAct s a b act).bound c = s.bound c := by
  simp [refAct]

@[simp] theorem refAct_creds (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refAct s a b act).creds c = s.creds c := by
  simp [refAct]

@[simp] theorem refAct_tokens (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refAct s a b act).tokens c = s.tokens c := by
  simp [refAct]

@[simp] theorem refAct_nonces (s : RefState) (a b : Principal) (act : Action) (n : Nonce) :
    (refAct s a b act).nonces n = s.nonces n := by
  simp [refAct]

@[simp] theorem refAct_seqs (s : RefState) (a b : Principal) (act : Action) (p : Principal) :
    (refAct s a b act).seqs p = s.seqs p := by
  simp [refAct]

@[simp] theorem refAct_authz (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    (refAct s a b act).authz a' b' act' = s.authz a' b' act' := by
  simp [refAct]

@[simp] theorem refAct_acted (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    (refAct s a b act).acted a' b' act' =
      if a' = a ∧ b' = b ∧ act' = act then true else s.acted a' b' act' := by
  simp [refAct]

@[simp] theorem refGrant_bound (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refGrant s a b act).bound c = s.bound c := by
  simp [refGrant]

@[simp] theorem refGrant_creds (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refGrant s a b act).creds c = s.creds c := by
  simp [refGrant]

@[simp] theorem refGrant_tokens (s : RefState) (a b : Principal) (act : Action) (c : Channel) :
    (refGrant s a b act).tokens c = s.tokens c := by
  simp [refGrant]

@[simp] theorem refGrant_nonces (s : RefState) (a b : Principal) (act : Action) (n : Nonce) :
    (refGrant s a b act).nonces n = s.nonces n := by
  simp [refGrant]

@[simp] theorem refGrant_seqs (s : RefState) (a b : Principal) (act : Action) (p : Principal) :
    (refGrant s a b act).seqs p = s.seqs p := by
  simp [refGrant]

@[simp] theorem refGrant_acted (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    (refGrant s a b act).acted a' b' act' = s.acted a' b' act' := by
  simp [refGrant]

@[simp] theorem refGrant_authz (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    (refGrant s a b act).authz a' b' act' =
      if a' = a ∧ b' = b ∧ act' = act then true else s.authz a' b' act' := by
  simp [refGrant]

/-- `refAct` 对代表行为日志的精确效果。 -/
theorem refAct_acted_iff (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    ((refAct s a b act).acted a' b' act' = true) ↔
      ((a' = a ∧ b' = b ∧ act' = act) ∨ s.acted a' b' act' = true) := by
  rw [refAct_acted]
  by_cases h : a' = a ∧ b' = b ∧ act' = act
  · rw [if_pos h]; exact ⟨fun _ => Or.inl h, fun _ => rfl⟩
  · rw [if_neg h]; exact ⟨fun hx => Or.inr hx, fun hx => hx.resolve_left h⟩

/-- `refGrant` 对授权关系的精确效果。 -/
theorem refGrant_authz_iff (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) :
    ((refGrant s a b act).authz a' b' act' = true) ↔
      ((a' = a ∧ b' = b ∧ act' = act) ∨ s.authz a' b' act' = true) := by
  rw [refGrant_authz]
  by_cases h : a' = a ∧ b' = b ∧ act' = act
  · rw [if_pos h]; exact ⟨fun _ => Or.inl h, fun _ => rfl⟩
  · rw [if_neg h]; exact ⟨fun hx => Or.inr hx, fun hx => hx.resolve_left h⟩

@[simp] theorem refMech_checkToken (cfg : Config) (tok : Token) :
    (refMech cfg).checkToken cfg tok = refCheckToken cfg tok := rfl

@[simp] theorem refMech_init_iff (cfg : Config) (s : RefState) :
    (refMech cfg).init s ↔ refInit s := Iff.rfl

/-- `refAct` 对代表行为日志的单调性。 -/
theorem refAct_acted_mono (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) (h : s.acted a' b' act' = true) :
    (refAct s a b act).acted a' b' act' = true := by
  rw [refAct_acted]
  by_cases hh : a' = a ∧ b' = b ∧ act' = act
  · rw [if_pos hh]
  · rw [if_neg hh]
    exact h

/-- `refGrant` 对授权关系的单调性。 -/
theorem refGrant_authz_mono (s : RefState) (a b : Principal) (act : Action)
    (a' b' : Principal) (act' : Action) (h : s.authz a' b' act' = true) :
    (refGrant s a b act).authz a' b' act' = true := by
  rw [refGrant_authz]
  by_cases hh : a' = a ∧ b' = b ∧ act' = act
  · rw [if_pos hh]
  · rw [if_neg hh]
    exact h

/-! ### 参考机制满足十二项语义契约 -/

/-- 把 `refMech` 的投影在目标与假设中展开为具体状态/事件字段的化简宏。 -/
macro "ref_unfold" : tactic =>
  `(tactic| simp only [InitEmpty, AuthStep, BindFrame, TokenAcceptStep, TokenFrame,
      MonotoneState, ReplayStep, DelegateStep, GrantStep, OtherStep, LogFrame, ActedFrame,
      refMech_kind, refMech_caller, refMech_channel, refMech_token,
      refMech_claimedIdentity, refMech_boundIdentity, refMech_onBehalfOf, refMech_action,
      refMech_chanBound, refMech_chanCred, refMech_tokenOn, refMech_seenNonce,
      refMech_seqNo, refMech_authorizedFor, refMech_actedFor, refMech_checkToken,
      refMech_init_iff] at *)

theorem refInitEmpty (cfg : Config) : InitEmpty (refMech cfg) := by
  ref_unfold
  intro s hs
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hs
  refine ⟨h1, h2, h3, ?_, h5, ?_⟩
  · intro n hn
    rw [h4 n] at hn
    cases hn
  · intro a b act hab
    rw [h6 a b act] at hab
    cases hab

theorem refAuthStep_spec (cfg : Config) : AuthStep (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · obtain ⟨c0, cred0, p, hch, hcred, hcredch, hsubj, hclaim, hbid, hs'⟩ := h
    refine ⟨c0, cred0, p, hch, hcred, hclaim, hbid, hsubj, hcredch, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [hs']
      simp [refBind, hsubj]
    · rw [hs']
      simp [refBind]
    · intro c' hc'
      rw [hs']
      exact ⟨by simp [refBind, hc'], by simp [refBind, hc']⟩
    · rw [hs']
      simp [refBind]
    · intro c' hc'
      rw [hs']
      simp [refBind, hc']
    · intro n
      rw [hs']
      exact Iff.rfl
    · intro p'
      rw [hs']
      exact rfl
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)

theorem refBindFrame (cfg : Config) : BindFrame (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd hk1 hk
  · rcases h with ⟨_, hs'⟩ | ⟨c0, cred0, tok0, _, _, _, _, _, _, _, _, hs'⟩
    · rw [hs']
      exact ⟨fun c => rfl, fun c => rfl⟩
    · rw [hs']
      exact ⟨fun c => rfl, fun c => rfl⟩
  · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    exact ⟨fun c => rfl, fun c => rfl⟩
  · rw [h]
    exact ⟨fun c => rfl, fun c => rfl⟩
  · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    exact ⟨fun c => rfl, fun c => rfl⟩
  · rw [h]
    exact ⟨fun c => rfl, fun c => rfl⟩

theorem refTokenAccept_spec (cfg : Config) : TokenAcceptStep (refMech cfg) cfg := by
  ref_unfold
  intro s e s' tok hstep hk htok
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd (hk1.symm.trans hk) (by decide)
  · rcases h with ⟨htoknone, hs'⟩ |
      ⟨c0, cred0, t0, hch, hcred, htok0, hbnd, hcheck, hsubj, hnonce, hseq, hs'⟩
    · exfalso
      rw [htoknone] at htok
      cases htok
    · have htok_eq : tok = t0 := Option.some.inj (htok.symm.trans htok0)
      have htoksub : tok.subject = t0.subject := by rw [htok_eq]
      have htokseq : tok.seq = t0.seq := by rw [htok_eq]
      have htokn : tok.nonce = t0.nonce := by rw [htok_eq]
      refine ⟨c0, cred0, hch, hcred, hbnd, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      · simpa [htok_eq] using hcheck
      · simpa [htoksub] using hsubj
      · intro hcons
        have hbad : s.nonces t0.nonce = true := by simpa [htokn] using hcons
        rw [hnonce] at hbad
        cases hbad
      · simpa [htoksub, htokseq] using hseq
      · rw [hs']
        simp [refAccept, htok_eq]
      · rw [hs']
        intro c' hc'
        simp [refAccept, hc']
      · rw [hs']
        intro n
        by_cases h : n = t0.nonce
        · simp [refAccept, h, htokn]
        · simp [refAccept, h, htokn]
      · rw [hs']
        intro p
        by_cases h : p = t0.subject
        · simp [refAccept, h, htoksub, htokseq]
        · simp [refAccept, h, htoksub, htokseq]
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)

theorem refTokenFrame (cfg : Config) : TokenFrame (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk hcall c
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd hk1 hk
  · rcases h with ⟨_, hs'⟩ | ⟨c0, cred0, t0, _, _, htok0, _, _, _, _, _, hs'⟩
    · rw [hs']
    · exfalso
      exact hcall ⟨hk1, ⟨t0, htok0⟩⟩
  · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    rfl
  · rw [h]
  · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    rfl
  · rw [h]

theorem refMonotone (cfg : Config) : MonotoneState (refMech cfg) := by
  ref_unfold
  refine ⟨?_, ?_⟩
  · intro s e s' hstep n hn
    rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
    · obtain ⟨c0, cred0, p, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refBind] using hn
    · rcases h with ⟨_, hs'⟩ |
        ⟨c0, cred0, t0, _, _, _, _, _, _, hnonce, hseq, hs'⟩
      · rw [hs']
        exact hn
      · rw [hs']
        by_cases h : n = t0.nonce
        · simp [refAccept, h]
        · simp [refAccept, h, hn]
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refAct] using hn
    · rw [h]
      exact hn
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refGrant] using hn
    · rw [h]
      exact hn
  · intro s e s' hstep p
    rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
    · obtain ⟨c0, cred0, q, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refBind] using Nat.le_refl (s.seqs p)
    · rcases h with ⟨_, hs'⟩ |
        ⟨c0, cred0, t0, _, _, _, _, _, _, hnonce, hseq, hs'⟩
      · rw [hs']
        exact Nat.le_refl _
      · rw [hs', refAccept_seqs]
        by_cases hp : p = t0.subject
        · have hpe : s.seqs p = t0.seq := by simpa [hp] using hseq
          rw [if_pos hp, hpe]
          exact Nat.le_succ t0.seq
        · rw [if_neg hp]
          exact Nat.le_refl _
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refAct] using Nat.le_refl (s.seqs p)
    · rw [h]
      exact Nat.le_refl _
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refGrant] using Nat.le_refl (s.seqs p)
    · rw [h]
      exact Nat.le_refl _

theorem refReplayStep_spec (cfg : Config) : ReplayStep (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact h
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)

theorem refDelegateStep_spec (cfg : Config) : DelegateStep (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · obtain ⟨c0, cred0, b0, act0, hch, hcred, hbnd, hbehalf, hact, hauth, hs'⟩ := h
    refine ⟨c0, cred0, b0, act0, hch, hcred, hbnd, hbehalf, hact, hauth, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [hs']
      simp [refAct]
    · rw [hs']
      intro a b' act'
      exact refAct_acted_iff s cred0.subject b0 act0 a b' act'
    · rw [hs']
      intro c
      rfl
    · rw [hs']
      intro c
      rfl
    · rw [hs']
      intro n
      exact Iff.rfl
    · rw [hs']
      intro p
      rfl
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)

theorem refGrantStep_spec (cfg : Config) : GrantStep (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · obtain ⟨c0, cred0, b0, act0, hch, hcred, hbnd, hbehalf, hact, hsubj, hs'⟩ := h
    refine ⟨c0, cred0, b0, act0, hch, hcred, hbnd, hbehalf, hact, hsubj, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [hs']
      simp [refGrant]
    · rw [hs']
      intro a b' act' hauth
      exact refGrant_authz_mono s cred0.subject b0 act0 a b' act' hauth
    · rw [hs']
      intro c
      rfl
    · rw [hs']
      intro c
      rfl
    · rw [hs']
      intro n
      exact Iff.rfl
    · rw [hs']
      intro p
      rfl
    · rw [hs']
      intro a b' act'
      exact Iff.rfl
  · exact absurd (hk1.symm.trans hk) (by decide)

theorem refOtherStep_spec (cfg : Config) : OtherStep (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · exact absurd (hk1.symm.trans hk) (by decide)
  · rw [h]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro c
      rfl
    · intro c
      rfl
    · intro c
      rfl
    · intro n
      exact Iff.rfl
    · intro p
      rfl
    · intro a b act
      exact Iff.rfl

theorem refLogFrame (cfg : Config) : LogFrame (refMech cfg) := by
  ref_unfold
  refine ⟨?_, ?_⟩
  · intro s e s' hstep a b act hauth
    rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
    · obtain ⟨c0, cred0, p, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refBind] using hauth
    · rcases h with ⟨_, hs'⟩ |
        ⟨c0, cred0, t0, _, _, _, _, _, _, _, _, hs'⟩
      · rw [hs']
        exact hauth
      · rw [hs']
        simpa [refAccept] using hauth
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refAct] using hauth
    · rw [h]
      exact hauth
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      exact refGrant_authz_mono s cred0.subject b0 act0 a b act hauth
    · rw [h]
      exact hauth
  · intro s e s' hstep a b act hacted
    rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
    · obtain ⟨c0, cred0, p, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refBind] using hacted
    · rcases h with ⟨_, hs'⟩ |
        ⟨c0, cred0, t0, _, _, _, _, _, _, _, _, hs'⟩
      · rw [hs']
        exact hacted
      · rw [hs']
        simpa [refAccept] using hacted
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      exact refAct_acted_mono s cred0.subject b0 act0 a b act hacted
    · rw [h]
      exact hacted
    · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
      rw [hs']
      simpa [refGrant] using hacted
    · rw [h]
      exact hacted

theorem refActedFrame (cfg : Config) : ActedFrame (refMech cfg) := by
  ref_unfold
  intro s e s' hstep hk a b act
  rcases hstep with ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩ | ⟨hk1, h⟩
  · obtain ⟨c0, cred0, p, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    exact Iff.rfl
  · rcases h with ⟨_, hs'⟩ |
      ⟨c0, cred0, t0, _, _, _, _, _, _, _, _, hs'⟩
    · rw [hs']
    · rw [hs']
      exact Iff.rfl
  · exact absurd hk1 hk
  · rw [h]
  · obtain ⟨c0, cred0, b0, act0, _, _, _, _, _, _, hs'⟩ := h
    rw [hs']
    exact Iff.rfl
  · rw [h]

/-- 参考机制满足机制语义契约（全十二项）。 -/
theorem refMechCorrect (cfg : Config) : MechanismCorrect (refMech cfg) cfg where
  initEmpty := refInitEmpty cfg
  authStep := refAuthStep_spec cfg
  bindFrame := refBindFrame cfg
  tokenAccept := refTokenAccept_spec cfg
  tokenFrame := refTokenFrame cfg
  monotone := refMonotone cfg
  replayStep := refReplayStep_spec cfg
  delegateStep := refDelegateStep_spec cfg
  grantStep := refGrantStep_spec cfg
  otherStep := refOtherStep_spec cfg
  logFrame := refLogFrame cfg
  actedFrame := refActedFrame cfg

/-- 参考机制的规范初态存在。 -/
theorem refInit_empty : refInit refEmpty := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro c
    rfl
  · intro c
    rfl
  · intro c
    rfl
  · intro n
    rfl
  · intro p
    rfl
  · intro a b act
    rfl

/-- 参考机制存在初始状态。 -/
theorem refEmpty_init (cfg : Config) : (refMech cfg).init refEmpty := refInit_empty

end SecarchTrustBoundary
