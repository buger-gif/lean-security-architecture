import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景五：设备持有证明 + 逐请求绑定

场景：盗用 token 跨终端访问零信任网关。
终端用 Secure Enclave / TPM 私钥对每次请求签 proof（DPoP 风格），
网关验签并把 proof 与会话、令牌、请求绑定。

本模型只回答一件事：**在"持有私钥"这一前提之上能推出什么，推不出什么。**

## 模型边界

- In：设备注册表（jkt → 设备）的函数性、会话与 jkt 的绑定、proof 与
  (method, uri, token) 的绑定、jti/nonce 一次性、四层连接级绑定、
  签名预言机（同机代签）、软件密钥可导出后的能力变化。
- Out：ES256 的具体密码学（用"能否对某 jkt 签名"的能力谓词替代，
  不可伪造性作为显式假设登记在假设账本）、
  SE/TPM 实现缺陷、UDS 调用方鉴权的具体机制、网关与 SSO 的故障降级
  策略、时钟同步实现、IP 风险评分算法。

## 结论提要

- 可解：令牌单独不可用、令牌与证明不可混搭、proof 不可跨请求/跨设备复用、
  proof 一次性、续期不换绑、每次放行可归因到注册设备。
- 不可解：同机代签（设备一致性 ≠ 人的一致性）、四层连接级粒度的逐请求性、
  页面 JS 注入链路、软件密钥降级、合法用户越权、无可信路径时的用户在场证明。
-/

/-! ### 基础类型 -/

abbrev DevId := String
abbrev Jkt := String
abbrev Tok := String

/-- 设备注册表条目：公钥指纹登记到一台设备。 -/
structure DevKey where
  dev : DevId
  jkt : Jkt
deriving Repr, DecidableEq

/-- 网关收到的持有证明。`htm`/`htu`/`ath` 分别是方法、URI、令牌哈希。 -/
structure Proof where
  jkt : Jkt
  htm : String
  htu : String
  ath : Tok
  jti : Nat
  nonce : Nat
deriving Repr, DecidableEq

/-- 一次业务请求。`token` 由 SSO 签发，`dev` 不由客户端声明。 -/
structure GwReq where
  method : String
  uri : String
  token : Tok
deriving Repr, DecidableEq

/-- 服务端会话：令牌签发时已绑定 principal、设备与 jkt。 -/
structure GwSession where
  jkt : Jkt
  principal : Principal
  dev : DevId
deriving Repr, DecidableEq

/-- 网关状态：注册表 + 已消费的 jti / nonce。 -/
structure GwState where
  root : List DevKey
  usedJti : List Nat
  usedNonce : List Nat

/-! ### 注册表 -/

/-- jkt 归属某设备。 -/
def Registered (g : GwState) (jkt : Jkt) (dev : DevId) : Prop :=
  ∃ k, k ∈ g.root ∧ k.jkt = jkt ∧ k.dev = dev

/-- 注册表是函数：一个 jkt 只登记给一台设备（注册时去重 + 与资产/MDM 对账）。 -/
def RootFunctional (g : GwState) : Prop :=
  ∀ k₁ k₂, k₁ ∈ g.root → k₂ ∈ g.root → k₁.jkt = k₂.jkt → k₁.dev = k₂.dev

theorem registered_unique {g : GwState} (hf : RootFunctional g) {jkt : Jkt} {d₁ d₂ : DevId}
    (h₁ : Registered g jkt d₁) (h₂ : Registered g jkt d₂) : d₁ = d₂ := by
  obtain ⟨k₁, m₁, j₁, v₁⟩ := h₁
  obtain ⟨k₂, m₂, j₂, v₂⟩ := h₂
  rw [← v₁, ← v₂]
  exact hf k₁ k₂ m₁ m₂ (j₁.trans j₂.symm)

/-- 一个 jkt 不允许同时登记给两台设备：冲突即注册失败。 -/
theorem conflicting_registration_rejected {g : GwState} (hf : RootFunctional g)
    {jkt : Jkt} {d₁ d₂ : DevId} (h₁ : Registered g jkt d₁)
    (hne : d₂ ≠ d₁) : ¬ Registered g jkt d₂ := by
  rintro ⟨k₂, m₂, j₂, v₂⟩
  obtain ⟨k₁, m₁, j₁, v₁⟩ := h₁
  have hdd : d₂ = d₁ := by
    rw [← v₂, ← v₁]
    exact (hf k₁ k₂ m₁ m₂ (j₁.trans j₂.symm)).symm
  exact hne hdd

/-! ### 网关校验 -/

/-- 一次放行的全部条件。缺一条即拒绝。

注意它**不包含**任何"请求来自哪台物理机""由哪个进程发起""用户是否在场"的观测项，
这一事实是后面所有不可解结论的根源。 -/
structure Verify (g : GwState) (s : GwSession) (r : GwReq) (p : Proof) : Prop where
  /-- 证明所用 jkt 已登记给会话所属设备。 -/
  reg : Registered g p.jkt s.dev
  /-- 证明所用 jkt 就是令牌签发时绑定的 jkt（不允许令牌与证明混搭）。 -/
  sess : s.jkt = p.jkt
  /-- 证明与 HTTP 方法绑定。 -/
  htm : p.htm = r.method
  /-- 证明与 URI 绑定。 -/
  htu : p.htu = r.uri
  /-- 证明与令牌绑定（令牌被换则哈希不符）。 -/
  ath : p.ath = r.token
  /-- jti 一次性。 -/
  freshJti : p.jti ∉ g.usedJti
  /-- nonce 一次性。 -/
  freshNonce : p.nonce ∉ g.usedNonce

/-- 放行后把 jti / nonce 记账，用于去重。 -/
def consume (g : GwState) (p : Proof) : GwState :=
  { g with usedJti := p.jti :: g.usedJti, usedNonce := p.nonce :: g.usedNonce }

/-! ### 可证：proof 不可复用 -/

/-- 同一份 proof 被放行后立即失效：重放必被拒。 -/
theorem jti_single_use {g : GwState} {s : GwSession} {r : GwReq} {p : Proof}
    (_h : Verify g s r p) : ¬ Verify (consume g p) s r p := by
  intro h₂
  have hmem : p.jti ∈ (consume g p).usedJti := by simp [consume]
  exact h₂.freshJti hmem

/-- 一份 proof 只对应一个 (method, uri, token) 三元组：
拿它去访问另一个 URI 或换一个令牌都不成立。 -/
theorem proof_bound_to_request {g : GwState} {s : GwSession} {r r' : GwReq} {p : Proof}
    (h : Verify g s r p) (h' : Verify g s r' p) :
    r'.method = r.method ∧ r'.uri = r.uri ∧ r'.token = r.token := by
  refine ⟨?_, ?_, ?_⟩
  · rw [← h'.htm, ← h.htm]
  · rw [← h'.htu, ← h.htu]
  · rw [← h'.ath, ← h.ath]

/-- 拿 A 的令牌配 B 自己的合法证明：会话 jkt 绑定不匹配，必被拒。 -/
theorem token_proof_mismatch_rejected {g : GwState} {s : GwSession} {r : GwReq}
    {p₁ p₂ : Proof} (h : Verify g s r p₁) (hne : p₂.jkt ≠ p₁.jkt) :
    ¬ Verify g s r p₂ := by
  intro h₂
  exact hne (h₂.sess.symm.trans h.sess)

/-- 换绑攻击：证明属于设备 A 的 jkt，但会话已换到别的设备上，则矛盾。 -/
theorem bound_device_mismatch_rejected {g : GwState} {s : GwSession} {r : GwReq} {p : Proof}
    (hf : RootFunctional g) (h : Verify g s r p) (hreg : Registered g p.jkt "dev-A")
    (hne : s.dev ≠ "dev-A") : False := by
  obtain ⟨k₁, m₁, j₁, v₁⟩ := hreg
  obtain ⟨k₂, m₂, j₂, v₂⟩ := h.reg
  have hkk : k₁.dev = k₂.dev := hf k₁ k₂ m₁ m₂ (j₁.trans j₂.symm)
  rw [v₁, v₂] at hkk
  exact hne hkk.symm

/-! ### 攻击者能力 -/

/-- 攻击者能力：能否让某个 jkt 的私钥签名，以及手里已捕获的 proof 集合。

`canSign jkt = true` 覆盖两种现实情形：
1) 攻击者导出了软件私钥；
2) 攻击者在失陷机上能调用 Agent 的 UDS 签名接口（代签）。
模型故意不区分二者——因为网关也区分不了，这正是不可解结论的一部分。 -/
structure AdvCap where
  canSign : Jkt → Bool
  captured : List Proof

/-- 某 jkt 出现在注册表里（攻击者可从令牌 cnf 或报错中获知）。 -/
def KnownJkt (g : GwState) (jkt : Jkt) : Prop := ∃ k, k ∈ g.root ∧ k.jkt = jkt

/-- 攻击者能够提交的证明集合：要么它能让私钥签，要么它重放已捕获的。 -/
inductive Available (cap : AdvCap) (g : GwState) : Proof → Prop
  | forge {p : Proof} : KnownJkt g p.jkt → cap.canSign p.jkt = true → Available cap g p
  | replay {p : Proof} : p ∈ cap.captured → Available cap g p

/-- 核心命题：拿不到私钥的攻击者，只能原样重放，不能为任意内容造新证明。 -/
theorem no_key_only_replay {cap : AdvCap} {g : GwState} {p : Proof}
    (h : Available cap g p) (hk : cap.canSign p.jkt = false) : p ∈ cap.captured := by
  cases h with
  | forge _ hs => rw [hs] at hk; cases hk
  | replay hm => exact hm

/-- 安全性的唯一支点：`canSign = true` 时攻击者无需重放即可构造任意可接受证明。 -/
theorem key_breaks_binding {cap : AdvCap} {g : GwState} {p : Proof}
    (hk : KnownJkt g p.jkt) (hs : cap.canSign p.jkt = true) : Available cap g p :=
  Available.forge hk hs

/-! ### 可证：跨设备重放的三种手段全部失败 -/

/-- 具体状态：只登记一台设备 A。 -/
def gA : GwState := { root := [⟨"dev-A", "jkt-A"⟩], usedJti := [], usedNonce := [] }

def sA : GwSession := { jkt := "jkt-A", principal := "alice", dev := "dev-A" }

def reqExport : GwReq := { method := "GET", uri := "/admin/export", token := "tok-A" }

def proofExport : Proof :=
  { jkt := "jkt-A", htm := "GET", htu := "/admin/export", ath := "tok-A", jti := 7, nonce := 42 }

theorem registered_A : Registered gA "jkt-A" "dev-A" :=
  ⟨⟨"dev-A", "jkt-A"⟩, by simp [gA], rfl, rfl⟩

theorem admit_export : Verify gA sA reqExport proofExport :=
  { reg := registered_A
    sess := rfl
    htm := rfl
    htu := rfl
    ath := rfl
    freshJti := by simp [gA]
    freshNonce := by simp [gA] }

/-- 空注册表（未做设备注册/注册未生效）时，任何请求都放不进来：
"只有 token" 在模型里直接不可达。 -/
theorem empty_registry_rejects {s : GwSession} {r : GwReq} {p : Proof}
    (h : Verify { root := [], usedJti := [], usedNonce := [] } s r p) : False := by
  obtain ⟨k, hk, _, _⟩ := h.reg
  simp at hk

/-! ### 不可解 #1：设备一致性 ≠ 人的一致性 -/

/-- 反例：失陷机上任何进程都能调用签名接口，于是"被放行的请求"
完全可以是攻击者构造的、用户从未意图的请求。`intent` 由外部给定，
网关侧没有任何可观测量能影响它——这正是不可解的形式化表述。 -/
theorem device_binding_not_user_binding (intent : GwReq → Bool)
    (h : intent reqExport = false) :
    ∃ (g : GwState) (s : GwSession) (r : GwReq) (p : Proof),
      Verify g s r p ∧ intent r = false :=
  ⟨gA, sA, reqExport, proofExport, admit_export, h⟩

/-! ### 不可解 #2：四层连接级绑定退化为"一次放行、整条隧道放行" -/

/-- 本地代理在 CONNECT 时做一次绑定，隧道内的请求不再逐条验。 -/
structure Tunnel where
  proof : Proof
  reqs : List GwReq

/-- 四层放行：隧道内只要有一条请求验过，整条隧道即通。 -/
def L4Admit (g : GwState) (s : GwSession) (t : Tunnel) : Prop :=
  ∃ r, r ∈ t.reqs ∧ Verify g s r t.proof

def reqDelete : GwReq := { method := "POST", uri := "/admin/delete", token := "tok-A" }

/-- 反例：隧道由一条合法请求建立，隧道内另一条未通过校验的请求同样被放行。
因此"逐请求 proof"在四层链路上不成立。 -/
theorem l4_admits_unverified_request :
    L4Admit gA sA ⟨proofExport, [reqExport, reqDelete]⟩ ∧
      ¬ Verify gA sA reqDelete proofExport := by
  refine ⟨⟨reqExport, by simp, admit_export⟩, ?_⟩
  intro h
  have hne : reqDelete.uri ≠ reqExport.uri := by decide
  exact hne (h.htu.symm.trans admit_export.htu)

/-! ### 不可解 #3：私钥可导出（软件密钥降级）后绑定失效 -/

def capAll : AdvCap := { canSign := fun _ => true, captured := [] }

def proofDelete : Proof :=
  { jkt := "jkt-A", htm := "POST", htu := "/admin/delete", ath := "tok-A", jti := 999, nonce := 1 }

theorem admit_delete_by_forgery : Verify gA sA reqDelete proofDelete :=
  { reg := registered_A
    sess := rfl
    htm := rfl
    htu := rfl
    ath := rfl
    freshJti := by simp [gA]
    freshNonce := by simp [gA] }

/-- 反例：一旦私钥可被导出/可被远程调用，攻击者能对**从未发生过的请求**
造出合法 proof，跨设备重放重新可行。这只否定了设备绑定假设，不否定机制本身。 -/
theorem exported_key_breaks_binding :
    ∃ (cap : AdvCap) (p : Proof),
      cap.canSign "jkt-A" = true ∧ Available cap gA p ∧ Verify gA sA reqDelete p :=
  ⟨capAll, proofDelete, rfl,
    Available.forge ⟨⟨"dev-A", "jkt-A"⟩, by simp [gA], rfl⟩ rfl,
    admit_delete_by_forgery⟩

/-! ### 不可解 #4：没有可信路径时，"用户在场"不是证据 -/

/-- 用户在场：`claimed` 是本地进程可写的布尔量，`actual` 是真实意图。 -/
structure Presence where
  claimed : Bool
  actual : Bool

def ObservedPresence (p : Presence) : Prop := p.claimed = true

/-- 反例：可观测的"已确认"与真实意图不一致。除非存在硬件可信显示/输入路径，
否则任何基于本地信号的 step-up 都可被代答。 -/
theorem local_presence_not_evidence :
    ∃ p : Presence, ObservedPresence p ∧ p.actual = false :=
  ⟨⟨true, false⟩, rfl, rfl⟩

/-! ### 可证：归因能力（检测，而非阻止） -/

/-- 每次放行都能归因到一台已注册设备；
这就是"提高失陷感知能力"的形式化内容：它不阻止代签，但让代签留痕。 -/
theorem accepted_attributable {g : GwState} {s : GwSession} {r : GwReq} {p : Proof}
    (h : Verify g s r p) :
    ∃ k, k ∈ g.root ∧ k.jkt = p.jkt ∧ k.dev = s.dev := h.reg

end SecurityArch
