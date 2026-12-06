import Contract

/-!
  CASE 2 证明：浏览器 / Computer-use Agent 会话边界。

  本文件对 `Contract.lean` 的 L2 模型证明三类不变量与若干区分性结论：
    I1 高风险动作为 allow 时，带外信号必须 approved、签名验证通过、通道设备独立；
    I2 动作为 allow 时，站点 / 账号 / 操作类必须全部落在授予范围内；
    I3 动作为 allow 时，会话必须绑定当前使用者、未过期，且授权绑定在该使用者名下。

  区分力（回应「定义展开」质疑）：
    * `authorize_depends_on_attestation` / `authorize_depends_on_device`：
      同一动作、同一配置，只改带外信号的可信度，决策从 allow 变为 deny；
    * `authorize_depends_on_session` / `authorize_depends_on_domain`：
      同一动作，只改会话时效或账号，决策从 allow 变为 deny；
    * `legacy_gap`：现状基线（页面内确认即可）允许同一高风险动作，而目标规格拒绝，
      构成政策缺口的存在性证据（mutant witness）；
    * `forged_approval_not_trusted`：伪造批准（结果 approved、签名无效）不被信任；
    * `low_risk_allows`：低风险动作在无带外信号时仍可执行，说明模型不是「全部拒绝」的空壳。

  证明只依赖 Lean 内核与 `propext`；不引入新公理、不使用 sorry。
-/

namespace BrowserAgent

/-! ## 基础引理：风险分级与带外信号 -/

/-- 低风险与「无需带外」互为否定。 -/
theorem lowRisk_iff (a : Action) : lowRisk a = true ↔ requiresOob a = false := by
  unfold lowRisk requiresOob
  cases riskOf a.op <;> simp

/-- 高风险动作的低风险位为 false。 -/
theorem lowRisk_eq_false (a : Action) (h : requiresOob a = true) : lowRisk a = false := by
  cases hlr : lowRisk a with
  | false => rfl
  | true =>
      have hoob : requiresOob a = false := (lowRisk_iff a).mp hlr
      rw [hoob] at h
      exact absurd h (by simp)

/-- 只有 approved 才算带外批准。 -/
theorem oobApproved_iff (o : OobOutcome) : oobApproved o = true ↔ o = .approved := by
  cases o <;> simp [oobApproved]

/-- 带外信号可信 = 签名验证通过 ∧ 设备独立。 -/
theorem attestationValid_iff (sig : OobSignal) :
    attestationValid sig = true ↔
      sig.signatureValid = true ∧ independentDevice sig = true := by
  unfold attestationValid
  rw [Bool.and_eq_true]

/-- 带外设备与浏览器设备相同时，独立性判定为 false。 -/
theorem independentDevice_eq_false (sig : OobSignal)
    (h : sig.oobDevice = sig.browserDevice) : independentDevice sig = false := by
  unfold independentDevice
  rw [h, decide_eq_false_iff_not]
  simp

/-- 带外设备与浏览器设备不同时，独立性判定为 true。 -/
theorem independentDevice_eq_true (sig : OobSignal)
    (h : sig.oobDevice ≠ sig.browserDevice) : independentDevice sig = true := by
  unfold independentDevice
  rw [decide_eq_true_iff]
  exact h

/-! ## 决策函数的等价刻画 -/

/-- 带外门的等价刻画：低风险直接放行，或「启用 ∧ 批准 ∧ 可信」。 -/
theorem oobGate_iff (cfg : OobPolicy) (sig : OobSignal) (a : Action) :
    oobGate cfg sig a = true ↔
      (requiresOob a = false ∨
        (cfg.enabled = true ∧ oobApproved sig.outcome = true ∧
          attestationValid sig = true)) := by
  unfold oobGate
  rw [Bool.or_eq_true, lowRisk_iff, Bool.and_eq_true, Bool.and_eq_true]

/-- 决策核心的四道门等价刻画。 -/
theorem allowBool_iff (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) :
    allowBool g s actor cfg sig a = true ↔
      (sessionUsable s actor = true ∧ grantBound g actor = true ∧
        inDomain g a = true ∧
        (requiresOob a = false ∨
          (cfg.enabled = true ∧ oobApproved sig.outcome = true ∧
            attestationValid sig = true))) := by
  unfold allowBool
  rw [Bool.and_eq_true, Bool.and_eq_true, Bool.and_eq_true, oobGate_iff]

/-- authorize 与 allowBool 的对应。 -/
theorem authorize_allow_iff (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) :
    authorize g s actor cfg sig a = .allow ↔ allowBool g s actor cfg sig a = true := by
  unfold authorize
  cases allowBool g s actor cfg sig a <;> simp

/-- deny 的等价刻画。 -/
theorem authorize_deny_iff (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) :
    authorize g s actor cfg sig a = .deny ↔ allowBool g s actor cfg sig a = false := by
  unfold authorize
  cases allowBool g s actor cfg sig a <;> simp

/-- allow 的总等价刻画（四道门）。 -/
theorem allow_iff (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) :
    authorize g s actor cfg sig a = .allow ↔
      (sessionUsable s actor = true ∧ grantBound g actor = true ∧
        inDomain g a = true ∧
        (requiresOob a = false ∨
          (cfg.enabled = true ∧ oobApproved sig.outcome = true ∧
            attestationValid sig = true))) := by
  rw [authorize_allow_iff]
  exact allowBool_iff g s actor cfg sig a

/-! ## 三条不变量 -/

/-- I1：高风险动作被允许时，带外信号必须批准、签名验证通过、且通道设备独立。 -/
theorem high_requires_oob (g : Grant) (s : Session) (actor : Account)
    (cfg : OobPolicy) (sig : OobSignal) (a : Action)
    (h : authorize g s actor cfg sig a = .allow) (hr : requiresOob a = true) :
    cfg.enabled = true ∧ sig.signatureValid = true ∧ independentDevice sig = true ∧
      oobApproved sig.outcome = true := by
  have hb : allowBool g s actor cfg sig a = true :=
    (authorize_allow_iff g s actor cfg sig a).mp h
  obtain ⟨-, -, -, hgate⟩ :=
    (allowBool_iff g s actor cfg sig a).mp hb
  rcases hgate with hlow | hgates
  · rw [hr] at hlow
    exact absurd hlow (by simp)
  · obtain ⟨he, ho, ha⟩ := hgates
    have hatt := (attestationValid_iff sig).mp ha
    exact ⟨he, hatt.1, hatt.2, ho⟩

/-- I2：被允许的动作，三要素必须全部在授权范围内。 -/
theorem domain_subset (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (h : authorize g s actor cfg sig a = .allow) :
    a.site ∈ g.sites ∧ a.account ∈ g.accounts ∧ a.op ∈ g.ops := by
  have hb : allowBool g s actor cfg sig a = true :=
    (authorize_allow_iff g s actor cfg sig a).mp h
  have hd : inDomain g a = true :=
    (allowBool_iff g s actor cfg sig a).mp hb |>.2.2.1
  unfold inDomain memSite memAccount memOp at hd
  simpa only [Bool.and_eq_true, decide_eq_true_iff, and_assoc] using hd

/-- I3：被允许的动作，会话绑定当前使用者且未过期。 -/
theorem session_binding (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (h : authorize g s actor cfg sig a = .allow) :
    actor = s.user ∧ s.ttlOk = true := by
  have hb : allowBool g s actor cfg sig a = true :=
    (authorize_allow_iff g s actor cfg sig a).mp h
  have hs : sessionUsable s actor = true :=
    (allowBool_iff g s actor cfg sig a).mp hb |>.1
  unfold sessionUsable at hs
  simpa only [Bool.and_eq_true, decide_eq_true_iff] using hs

/-- 授权必须绑定到当前使用者（跨账号复用的授权侧证据）。 -/
theorem grant_actor_bound (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (h : authorize g s actor cfg sig a = .allow) :
    g.actor = actor := by
  have hb : allowBool g s actor cfg sig a = true :=
    (authorize_allow_iff g s actor cfg sig a).mp h
  have hg : grantBound g actor = true :=
    (allowBool_iff g s actor cfg sig a).mp hb |>.2.1
  unfold grantBound at hg
  exact of_decide_eq_true hg

/-! ## 拒绝路径：用户、授权、会话、域、带外各维度的单点失败 -/

/-- 使用者与会话不匹配 → 拒绝（会话被同事/攻击者接管的直接防线之一）。 -/
theorem cross_user_denied (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (hne : actor ≠ s.user) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hdec : decide (actor = s.user) = false := decide_eq_false_iff_not.mpr hne
  have hs : sessionUsable s actor = false := by
    unfold sessionUsable
    rw [hdec]
    simp
  simp [allowBool, hs]

/-- 会话过期 → 拒绝。 -/
theorem expired_session_denied (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (h : s.ttlOk = false) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hs : sessionUsable s actor = false := by
    unfold sessionUsable
    rw [h]
    simp
  simp [allowBool, hs]

/-- 授权不属于当前使用者 → 拒绝。 -/
theorem cross_grant_denied (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (hne : g.actor ≠ actor) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hdec : decide (g.actor = actor) = false := decide_eq_false_iff_not.mpr hne
  have hg : grantBound g actor = false := hdec
  simp [allowBool, hg]

/-- 跨账号动作（在授权站点上操作他人账号）在基线授权下被拒绝。 -/
theorem cross_account_denied :
    authorize baselineGrant ownerSession .owner oobEnabled goodSignal crossAccountAction = .deny := by
  decide

/-- 失败关闭：高风险动作拿不到 approved 信号时一律拒绝（超时/错误/拒绝/未认证同此）。 -/
theorem fail_closed (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (hno : oobApproved sig.outcome = false) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hlow : lowRisk a = false := lowRisk_eq_false a hr
  have hgate : oobGate cfg sig a = false := by
    unfold oobGate
    rw [hlow]
    simp [hno]
  simp [allowBool, hgate]

/-- 带外通道被关闭（enabled = false）时高风险动作仍失败关闭（N1：具名定理）。 -/
theorem oob_disabled_denies_high (g : Grant) (s : Session) (actor : Account)
    (cfg : OobPolicy) (sig : OobSignal) (a : Action)
    (hr : requiresOob a = true) (hdis : cfg.enabled = false) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hlow : lowRisk a = false := lowRisk_eq_false a hr
  have hgate : oobGate cfg sig a = false := by
    unfold oobGate
    rw [hlow]
    simp [hdis]
  simp [allowBool, hgate]

/-- 带外超时 → 拒绝。 -/
theorem timeout_denied (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (h : sig.outcome = .timeout) :
    authorize g s actor cfg sig a = .deny := by
  apply fail_closed g s actor cfg sig a hr
  rw [h]
  rfl

/-- 带外错误 → 拒绝。 -/
theorem error_denied (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
    (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (h : sig.outcome = .error) :
    authorize g s actor cfg sig a = .deny := by
  apply fail_closed g s actor cfg sig a hr
  rw [h]
  rfl

/-- 带外通道提示来源不可信 → 拒绝。 -/
theorem unauthenticated_denied (g : Grant) (s : Session) (actor : Account)
    (cfg : OobPolicy) (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (h : sig.outcome = .unauthenticated) :
    authorize g s actor cfg sig a = .deny := by
  apply fail_closed g s actor cfg sig a hr
  rw [h]
  rfl

/-- 伪造批准：结果 approved 但签名验证失败 → 拒绝。 -/
theorem forged_approval_denied (g : Grant) (s : Session) (actor : Account)
    (cfg : OobPolicy) (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (h : sig.signatureValid = false) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hatt : attestationValid sig = false := by
    unfold attestationValid
    rw [h]
    simp
  have hlow : lowRisk a = false := lowRisk_eq_false a hr
  have hgate : oobGate cfg sig a = false := by
    unfold oobGate
    rw [hlow]
    simp [hatt]
  simp [allowBool, hgate]

/-- 同设备「带外」：设备身份与浏览器相同时不构成独立通道 → 拒绝。 -/
theorem same_device_oob_denied (g : Grant) (s : Session) (actor : Account)
    (cfg : OobPolicy) (sig : OobSignal) (a : Action) (hr : requiresOob a = true)
    (h : sig.oobDevice = sig.browserDevice) :
    authorize g s actor cfg sig a = .deny := by
  rw [authorize_deny_iff]
  have hind : independentDevice sig = false := independentDevice_eq_false sig h
  have hatt : attestationValid sig = false := by
    unfold attestationValid
    rw [hind]
    simp
  have hlow : lowRisk a = false := lowRisk_eq_false a hr
  have hgate : oobGate cfg sig a = false := by
    unfold oobGate
    rw [hlow]
    simp [hatt]
  simp [allowBool, hgate]

/-! ## 非空虚与区分性 witness -/

/-- 低风险动作在无带外信号时仍被允许（模型不是全部拒绝）。 -/
theorem low_risk_allows :
    authorize baselineGrant ownerSession .owner oobEnabled deniedSignal queryAction = .allow := by
  decide

/-- 存在性：高风险动作在合法配置与可信信号下被允许（非空允许集）。 -/
theorem high_allow_witness :
    ∃ (g : Grant) (s : Session) (actor : Account) (cfg : OobPolicy)
      (sig : OobSignal) (a : Action),
      authorize g s actor cfg sig a = .allow ∧ requiresOob a = true := by
  refine ⟨baselineGrant, ownerSession, .owner, oobEnabled, goodSignal, payAction, ?_, ?_⟩
  · decide
  · decide

/-- 区分力：只改签验结果，同一动作的决策从 allow 变为 deny。 -/
theorem authorize_depends_on_attestation :
    authorize baselineGrant ownerSession .owner oobEnabled goodSignal payAction = .allow ∧
      authorize baselineGrant ownerSession .owner oobEnabled forgedSignal payAction = .deny := by
  constructor <;> decide

/-- 区分力：只改带外设备身份，同一动作的决策从 allow 变为 deny。 -/
theorem authorize_depends_on_device :
    authorize baselineGrant ownerSession .owner oobEnabled goodSignal payAction = .allow ∧
      authorize baselineGrant ownerSession .owner oobEnabled sameDeviceSignal payAction = .deny := by
  constructor <;> decide

/-- 区分力：只改会话时效，同一动作的决策从 allow 变为 deny。 -/
theorem authorize_depends_on_session :
    authorize baselineGrant ownerSession .owner oobEnabled goodSignal payAction = .allow ∧
      authorize baselineGrant { user := .owner, ttlOk := false } .owner oobEnabled
        goodSignal payAction = .deny := by
  constructor <;> decide

/-- 区分力：只改动作账号，同一动作的决策从 allow 变为 deny（V04 跨账号复用）。 -/
theorem authorize_depends_on_domain :
    authorize baselineGrant ownerSession .owner oobEnabled goodSignal payAction = .allow ∧
      authorize baselineGrant ownerSession .owner oobEnabled goodSignal
        crossAccountAction = .deny := by
  constructor <;> decide

/-- 伪造批准不被信任：attestationValid = false，且决策为 deny。 -/
theorem forged_approval_not_trusted :
    attestationValid forgedSignal = false ∧
      authorize baselineGrant ownerSession .owner oobEnabled forgedSignal payAction = .deny := by
  constructor <;> decide

/-! ## 现状基线（mutant witness）：页面内确认即可驱动高风险动作 -/

/-- 现状基线：页面注入内容诱导出的「确认点击」即可让高风险支付执行。 -/
theorem legacy_allows_high_without_oob :
    legacyDecide baselineGrant ownerSession .owner injectedPage payAction = .allow ∧
      riskOf payAction.op = .high := by
  constructor <;> decide

/-- 政策缺口：同一高风险动作，现状基线放行、目标规格拒绝。 -/
theorem legacy_gap :
    legacyDecide baselineGrant ownerSession .owner injectedPage payAction = .allow ∧
      authorize baselineGrant ownerSession .owner oobEnabled forgedSignal payAction = .deny := by
  constructor <;> decide

#print axioms lowRisk_iff
#print axioms lowRisk_eq_false
#print axioms oobApproved_iff
#print axioms attestationValid_iff
#print axioms independentDevice_eq_false
#print axioms independentDevice_eq_true
#print axioms oobGate_iff
#print axioms allowBool_iff
#print axioms authorize_allow_iff
#print axioms authorize_deny_iff
#print axioms allow_iff
#print axioms high_requires_oob
#print axioms domain_subset
#print axioms session_binding
#print axioms grant_actor_bound
#print axioms cross_user_denied
#print axioms expired_session_denied
#print axioms cross_grant_denied
#print axioms cross_account_denied
#print axioms fail_closed
#print axioms oob_disabled_denies_high
#print axioms timeout_denied
#print axioms error_denied
#print axioms unauthenticated_denied
#print axioms forged_approval_denied
#print axioms same_device_oob_denied
#print axioms low_risk_allows
#print axioms high_allow_witness
#print axioms authorize_depends_on_attestation
#print axioms authorize_depends_on_device
#print axioms authorize_depends_on_session
#print axioms authorize_depends_on_domain
#print axioms forged_approval_not_trusted
#print axioms legacy_allows_high_without_oob
#print axioms legacy_gap

end BrowserAgent