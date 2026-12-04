import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景六：OSS/CDN 公网暴露面收敛

覆盖本场景的 15 条暴露义务。

本模型回答一个问题：**在 CDN 路径透传的前提下，哪些动作能真正缩小公网可读集，
哪些动作只是换了入口而可读集不变。**

## 模型边界

- In：桶内对象集合、域名到桶的绑定（源站）、回源模式、边缘前缀白名单、
  访问者是否有身份、链接时效、回源角色的桶范围、时间线（门禁与迁移的先后）。
- Out：云厂商控制面 API、CDN 边缘脚本的真实能力、签名算法、
  各 CDN 供应商的具体实现差异、日志投递链路。

## 关键建模选择

1. `CdnReadable` 的定义**不读取** `mode` 与 `edgeAllow`。这不是疏忽，而是把
   「CDN 对源站为路径透传，无法把回源范围限制到指定前缀」这一假设写进类型：
   只要域名绑定到桶，桶内每个对象都能经该域名取到。于是"私有回源""前缀白名单"
   这类只改 `mode`/`edgeAllow` 的动作，在定理里必然不改变可读集。
2. 桶内对象用谓词 `holds : BucketId → Key → Prop` 而非列表，避免引入
   List 引理依赖，也让"移除某键"可以精确表达。
3. `Provider.needsAnon` 表达"该 CDN 的回源是否为匿名请求"。这是第 12 条义务
   的核心变量：异构回源无法用单一开关统一收敛。

## 结论提要

- 可证：私有回源/前缀白名单不收缩 CDN 面；可读集只由（绑定，对象集）决定；
  关闭单域名不影响其余域名；移除对象才收缩；收敛态下被服务桶内无内部对象；
  链接过期即失效且判定不含身份；异构回源不存在两全开关；门禁后置必留窗口。
- 反例：桶私有 + 回源私有后，内部对象仍可经 CDN 域名读取（暴露义务 01）。
- 不可解：可发现性无法消除（暴露义务 05）；长期链接无法同时具备认证性（暴露义务 11）；
  外部受众无身份时 SSO 类控制为空（暴露义务 14）。
-/

/-! ### 基础类型 -/

abbrev Key := Nat
abbrev BucketId := String
abbrev Domain := String
abbrev Viewer := String

/-- 回源模式。`pub` 表示 OSS 直连匿名可读，`priv` 表示需签名。 -/
inductive OriginMode where
  | pub
  | priv
deriving DecidableEq, Repr

/-- 一个时刻的存储与分发配置。

`holds` 是桶内对象；`origin` 是域名到源站桶的绑定；`mode` 是直连面的匿名开关；
`edgeAllow` 是边缘前缀白名单——模型允许它存在，但可读性定义不读它，
用以表达"前缀不是内容边界"。 -/
structure Store where
  holds : BucketId → Key → Prop
  origin : Domain → Option BucketId
  mode : BucketId → OriginMode
  edgeAllow : Domain → List Key

/-! ### 可读性 -/

def InBucket (s : Store) (b : BucketId) (k : Key) : Prop := s.holds b k

/-- 域名 d 的源站是桶 b。 -/
def Serves (s : Store) (d : Domain) (b : BucketId) : Prop := s.origin d = some b

/-- 经 CDN 域名读取：只要 d 绑定 b 且 k 在 b 内即可，路径透传。
**定义不读 `mode` 与 `edgeAllow`**，因此改这两项不会改变本谓词的外延。 -/
def CdnReadable (s : Store) (d : Domain) (k : Key) : Prop :=
  ∃ b, Serves s d b ∧ InBucket s b k

/-- 经 OSS 直连读取：要求某个持有 k 的桶为公共读。 -/
def DirectReadable (s : Store) (k : Key) : Prop :=
  ∃ b, s.mode b = .pub ∧ InBucket s b k

/-- 公网可读：CDN 面或直连面任一可达。 -/
def Readable (s : Store) (k : Key) : Prop :=
  (∃ d, CdnReadable s d k) ∨ DirectReadable s k

/-! ### 配置动作 -/

/-- 把单个桶设为私有（直连面收敛的标准动作）。 -/
def SetPrivate (s : Store) (b : BucketId) : Store :=
  { s with mode := fun x => if x = b then .priv else s.mode x }

/-- 账号级「阻止公共访问」：所有桶置私有。 -/
def BlockPublicAccess (s : Store) : Store :=
  { s with mode := fun _ => .priv }

/-- 给域名加边缘前缀白名单（试图用前缀缩小可读集）。 -/
def SetPrefix (s : Store) (d : Domain) (ks : List Key) : Store :=
  { s with edgeAllow := fun x => if x = d then ks else s.edgeAllow x }

/-- 关闭单个域名（删除其源站绑定）。 -/
def CloseDomain (s : Store) (d : Domain) : Store :=
  { s with origin := fun x => if x = d then none else s.origin x }

/-- 从所有桶中移除某个键——**唯一**能收缩 CDN 面的动作。 -/
def RemoveKey (s : Store) (k : Key) : Store :=
  { s with holds := fun b x => s.holds b x ∧ x ≠ k }

/-! ### 反例状态：桶私有、回源私有，内部对象仍经 CDN 可读 -/

def wExposed : Store where
  holds := fun b k =>
    (b = "front" ∧ k = 1) ∨ (b = "front" ∧ k = 2) ∨ (b = "internal" ∧ k = 3)
  origin := fun d => if d = "cdn.example" then some "front" else none
  mode := fun _ => .priv
  edgeAllow := fun _ => []

theorem exposed_binding : Serves wExposed "cdn.example" "front" := by
  simp [Serves, wExposed]

/-- 反例（暴露义务 01）：桶已私有、回源已私有，内部对象仍可经 CDN 读取。 -/
theorem private_private_origin_still_readable :
    CdnReadable wExposed "cdn.example" 1 ∧ wExposed.mode "front" = .priv := by
  refine ⟨⟨"front", exposed_binding, ?_⟩, rfl⟩
  simp [InBucket, wExposed]

/-! ### 暴露义务 01：私有回源不收缩 CDN 面 -/

/-- 把桶设为私有，CDN 面可读集不变。证明即：`CdnReadable` 不读 `mode`。 -/
theorem private_origin_does_not_shrink_cdn {s : Store} {b : BucketId} {d : Domain} {k : Key}
    (h : CdnReadable s d k) : CdnReadable (SetPrivate s b) d k :=
  h

/-- 账号级总闸同样不作用于回源链路：回源请求带服务角色签名，不走匿名判定。 -/
theorem account_block_does_not_affect_cdn {s : Store} {d : Domain} {k : Key}
    (h : CdnReadable s d k) : CdnReadable (BlockPublicAccess s) d k :=
  h

/-- 对照：只有移除对象才真正收缩 CDN 面。这给出"唯一有效动作"的下界。 -/
theorem remove_key_not_cdn_readable {s : Store} {d : Domain} {k : Key} :
    ¬ CdnReadable (RemoveKey s k) d k := by
  rintro ⟨b, _, hb⟩
  exact hb.2 rfl

/-! ### 暴露义务 02：桶是唯一有效的内容边界 -/

/-- 可读集只由「绑定关系」与「桶内对象集」决定：任何只改模式或前缀的变更
都无法改变它。这是"前缀策略对 CDN 面无效"的形式化内容。 -/
theorem readable_determined_by_binding_and_holds {s₁ s₂ : Store}
    (hh : ∀ b k, s₁.holds b k ↔ s₂.holds b k) (ho : s₁.origin = s₂.origin) :
    ∀ d k, CdnReadable s₁ d k ↔ CdnReadable s₂ d k := by
  intro d k
  constructor
  · rintro ⟨b, hs, hi⟩
    exact ⟨b, by simpa [Serves, ho] using hs, (hh b k).mp hi⟩
  · rintro ⟨b, hs, hi⟩
    exact ⟨b, by simpa [Serves, ← ho] using hs, (hh b k).mpr hi⟩

/-- 前缀白名单不构成边界：加了白名单，原本可读的对象照样可读。 -/
theorem prefix_policy_not_a_boundary {s : Store} {d : Domain} {k : Key} (ks : List Key)
    (h : CdnReadable s d k) : CdnReadable (SetPrefix s d ks) d k :=
  h

/-! ### 暴露义务 03：直连面与 CDN 面正交 -/

/-- 直连面已收敛（全私有）但 CDN 面仍可读。 -/
theorem cdn_face_orthogonal :
    ∃ k, (∃ d, CdnReadable wExposed d k) ∧ ¬ DirectReadable wExposed k := by
  refine ⟨1, ⟨"cdn.example", private_private_origin_still_readable.1⟩, ?_⟩
  rintro ⟨b, hm, _⟩
  simp [wExposed] at hm

/-- 反向：桶公共读但没有任何域名绑定，直连可读而 CDN 不可读。 -/
def wDirect : Store where
  holds := fun b k => b = "direct" ∧ k = 9
  origin := fun _ => none
  mode := fun b => if b = "direct" then .pub else .priv
  edgeAllow := fun _ => []

theorem direct_face_orthogonal :
    ∃ k, DirectReadable wDirect k ∧ ¬ ∃ d, CdnReadable wDirect d k := by
  refine ⟨9, ⟨"direct", ?_, ?_⟩, ?_⟩
  · simp [wDirect]
  · simp [InBucket, wDirect]
  · rintro ⟨d, b, hs, _⟩
    simp [Serves, wDirect] at hs

/-! ### 暴露义务 04：关闭单域名不影响其余域名 -/

theorem closing_domain_keeps_other {s : Store} {d₁ d₂ : Domain} {k : Key}
    (hne : d₁ ≠ d₂) (h : CdnReadable s d₂ k) : CdnReadable (CloseDomain s d₁) d₂ k := by
  obtain ⟨b, hs, hi⟩ := h
  refine ⟨b, ?_, hi⟩
  have hne' : d₂ ≠ d₁ := Ne.symm hne
  simpa [Serves, CloseDomain, hne'] using hs

/-- 一个桶绑定多个域名（报告中的 27 个多 host 桶）。 -/
def wMultiHost : Store where
  holds := fun b k => b = "shared" ∧ k = 7
  origin := fun d =>
    if d = "a.example" then some "shared"
    else if d = "b.example" then some "shared"
    else none
  mode := fun _ => .priv
  edgeAllow := fun _ => []

theorem multi_host_shared_bucket :
    CdnReadable wMultiHost "a.example" 7 ∧ CdnReadable wMultiHost "b.example" 7 := by
  refine ⟨⟨"shared", ?_, ?_⟩, ⟨"shared", ?_, ?_⟩⟩
  · simp [Serves, wMultiHost]
  · simp [InBucket, wMultiHost]
  · simp [Serves, wMultiHost]
  · simp [InBucket, wMultiHost]

/-- 反例侧：关闭 a.example 之后，b.example 仍能读到同一对象。
"关一个域名等于止血"因此不成立。 -/
theorem closing_one_host_keeps_other :
    CdnReadable (CloseDomain wMultiHost "a.example") "b.example" 7 :=
  closing_domain_keeps_other (by decide) multi_host_shared_bucket.2

/-! ### 暴露义务 05：存在性可区分 -/

/-- 探测响应的三态。`forbidden` 与 `notFound` 的区分即存在性泄露。 -/
inductive Probe where
  | ok
  | forbidden
  | notFound
deriving DecidableEq, Repr

/-- 探测语义（关系式，避免对 Prop 做 `if` 带来的可判定性噪声）。 -/
def Probes (s : Store) (d : Domain) (k : Key) (p : Probe) : Prop :=
  (p = Probe.ok ∧ CdnReadable s d k) ∨
  (p = Probe.forbidden ∧ ¬ CdnReadable s d k ∧ (∃ b, InBucket s b k)) ∨
  (p = Probe.notFound ∧ ¬ (∃ b, InBucket s b k))

/-- 存在但无权返回 403，不存在返回 404，二者可区分：可发现性无法被访问控制消除。 -/
theorem existence_distinguishable :
    Probes wExposed "cdn.example" 3 Probe.forbidden ∧
      Probes wExposed "cdn.example" 99 Probe.notFound ∧
      Probe.forbidden ≠ Probe.notFound := by
  have h3 : ¬ CdnReadable wExposed "cdn.example" 3 := by
    rintro ⟨b, hs, hi⟩
    simp [Serves, wExposed] at hs
    subst hs
    simp [InBucket, wExposed] at hi
  have h3e : ∃ b, InBucket wExposed b 3 := ⟨"internal", by simp [InBucket, wExposed]⟩
  have h99 : ¬ (∃ b, InBucket wExposed b 99) := by
    rintro ⟨b, hb⟩
    simp [InBucket, wExposed] at hb
  refine ⟨?_, ?_, ?_⟩
  · exact Or.inr (Or.inl ⟨rfl, h3, h3e⟩)
  · exact Or.inr (Or.inr ⟨rfl, h99⟩)
  · intro h; cases h

/-! ### 暴露义务 06：数字主键导致全区间可枚举 -/

def seqKeys (n : Key) : List Key := List.range n

/-- 若桶内键为 `0..n-1` 的单调数字主键，则上界内每个键都可枚举。 -/
theorem sequential_keys_enumerable {n k : Key} (h : k < n) : k ∈ seqKeys n :=
  List.mem_range.mpr h

/-! ### 暴露义务 07：发布即信任 -/

inductive ItemKind where
  | artifact
  | context
deriving DecidableEq, Repr

structure Item where
  kind : ItemKind
  key : Key

/-- 发布=把目录中每个条目写入桶。**不读 `kind`**——这就是"构建目录含源码/密钥"的成因。 -/
def Publish (s : Store) (b : BucketId) (dir : List Item) : Store :=
  { s with holds := fun x k => (x = b ∧ ∃ i ∈ dir, i.key = k) ∨ s.holds x k }

theorem publish_uploads_every_item (s : Store) (b : BucketId) (dir : List Item) (i : Item)
    (hi : i ∈ dir) : InBucket (Publish s b dir) b i.key :=
  Or.inl ⟨rfl, i, hi, rfl⟩

/-- 上下文条目（源码、`.git`、CI 配置）与产物同样落桶，机密性因此依赖目录卫生。 -/
theorem context_item_reaches_bucket (s : Store) (b : BucketId) (dir : List Item) (i : Item)
    (hi : i ∈ dir) (_hk : i.kind = ItemKind.context) :
    InBucket (Publish s b dir) b i.key :=
  publish_uploads_every_item s b dir i hi

/-! ### 暴露义务 08：凭据外溢与桶暴露解耦 -/

structure Cred where
  grants : List BucketId

def CanWrite (c : Cred) (b : BucketId) : Prop := b ∈ c.grants

/-- 凭据的写范围完全由 `grants` 决定，与它被放在哪个桶里无关。 -/
theorem cred_scope_independent_of_host_bucket (c : Cred) (_b : BucketId) :
    ∀ x, CanWrite c x ↔ x ∈ c.grants := fun _ => Iff.rfl

/-- 因此单对象暴露可放大为对未暴露桶的写。 -/
theorem cred_reaches_beyond_host_bucket (c : Cred) {b' : BucketId} (h : b' ∈ c.grants) :
    CanWrite c b' := h

/-! ### 暴露义务 09：回源授权是账号级 -/

def RoleScope := BucketId → Prop

def AccountWide (p : RoleScope) : Prop := ∀ b, p b

theorem account_wide_reads_all {p : RoleScope} (h : AccountWide p) (b : BucketId) : p b :=
  h b

/-- 账号级回源角色使桶间隔离在回源链路失效：任意两个桶都可被同一角色回源。 -/
theorem cdn_role_breaks_bucket_isolation {p : RoleScope} (h : AccountWide p)
    (b₁ b₂ : BucketId) : p b₁ ∧ p b₂ := ⟨h b₁, h b₂⟩

/-- 收敛到桶级最小权限的必要条件：必须存在某桶不在角色范围内。 -/
theorem narrowing_needed {p : RoleScope} (b : BucketId) (h : ¬ p b) : ¬ AccountWide p :=
  fun ha => h (ha b)

/-! ### 暴露义务 10：改造量下界 -/

/-- k 位于某个被域名服务的桶中。 -/
def ServedBucket (s : Store) (k : Key) : Prop :=
  ∃ b d, Serves s d b ∧ InBucket s b k

theorem readable_implies_served_or_direct {s : Store} {k : Key} (h : Readable s k) :
    ServedBucket s k ∨ DirectReadable s k := by
  rcases h with ⟨d, b, hs, hi⟩ | hd
  · exact Or.inl ⟨b, d, hs, hi⟩
  · exact Or.inr hd

/-- 收敛条件：任何内部对象都不可公网读。则被服务的桶里不得存在内部对象。
因此"需迁移的对象数"是可证的下界——它不由业务系统数量决定。 -/
theorem converged_no_internal_in_served {s : Store} {Internal : Key → Prop}
    (hc : ∀ k, Internal k → ¬ Readable s k) :
    ∀ b d k, Serves s d b → InBucket s b k → ¬ Internal k := by
  intro b d k hs hi hInt
  exact hc k hInt (Or.inl ⟨d, b, hs, hi⟩)

/-! ### 暴露义务 11：链接时效上界与"无身份"判定 -/

structure Link where
  sigValid : Bool
  expiresAt : Nat
deriving Repr, DecidableEq

/-- 链接可用的唯一判定依据：签名有效且在有效期内。**不含任何身份项，也无撤销位。** -/
def LinkWorks (l : Link) (t : Nat) : Prop := l.sigValid = true ∧ t ≤ l.expiresAt

theorem expired_link_no_access {l : Link} {t : Nat} (h : l.expiresAt < t) :
    ¬ LinkWorks l t :=
  fun hw => Nat.not_le_of_lt h hw.2

/-- 判定函数不接受访问者身份：同一链接在有效期内对任何持有者都放行。 -/
def judge (l : Link) (t : Nat) (_v : Viewer) : Bool :=
  l.sigValid && decide (t ≤ l.expiresAt)

theorem any_viewer_within_window {l : Link} {t : Nat} (h : LinkWorks l t) (v : Viewer) :
    judge l t v = true := by
  have hb : decide (t ≤ l.expiresAt) = true := decide_eq_true h.2
  simp [judge, h.1, hb]

/-- 模型里 `Link` 没有撤销字段：判定与"是否已撤销"无关，因为不存在该通道。
这就是"预签名 URL 发出后不可撤销"的形式化。 -/
theorem presigned_has_no_revocation_channel (l : Link) (t : Nat) :
    LinkWorks l t ↔ (l.sigValid = true ∧ t ≤ l.expiresAt) := Iff.rfl

/-! ### 暴露义务 12：异构回源不存在两全开关 -/

/-- `needsAnon = true` 表示该 CDN 回源为匿名请求，只有在总闸关闭时才可用。 -/
structure Provider where
  needsAnon : Bool

/-- 总闸开启（`true`）时直连面关闭。 -/
def DirectClosed (blockPublic : Bool) : Prop := blockPublic = true

/-- 该 CDN 是否仍能回源：支持签名回源的 provider 恒可用；匿名回源的 provider
只在总闸关闭时可用。 -/
def CdnWorks (blockPublic : Bool) (p : Provider) : Prop :=
  p.needsAnon = false ∨ blockPublic = false

/-- **核心结论**：只要存在一个匿名回源的 provider，"关闭直连匿名"与"该 CDN 仍可用"
不可同时成立。v1 方案因此不可执行——它假设了所有 provider 都支持签名回源。 -/
theorem no_uniform_switch_for_heterogeneous_origins (p : Provider) (h : p.needsAnon = true) :
    ¬ (DirectClosed true ∧ CdnWorks true p) := by
  rintro ⟨-, hc⟩
  simp [CdnWorks, h] at hc

/-- 反过来：为保住该 provider 可用，必须让总闸保持关闭，即直连匿名面继续敞开。 -/
theorem keeping_anon_provider_requires_open_direct (p : Provider) (_h : p.needsAnon = true) :
    CdnWorks false p ∧ ¬ DirectClosed false := by
  refine ⟨Or.inr rfl, ?_⟩
  simp [DirectClosed]

/-! ### 暴露义务 13：存量 URL 只能靠重定向层承接 -/

/-- 对象是否已被迁走；是否存在重定向层。 -/
def Resolves (moved : Bool) (hasRedirect : Bool) : Prop :=
  hasRedirect = true ∨ moved = false

theorem redirect_keeps_link_alive (moved : Bool) : Resolves moved true := Or.inl rfl

/-- 迁走且无重定向层，链接必断。 -/
theorem moved_without_redirect_breaks : ¬ Resolves true false := by
  simp [Resolves]

/-- 可撤销令牌：网关层独有的能力。 -/
structure Token where
  revoked : Bool
deriving Repr, DecidableEq

def TokenWorks (t : Token) : Prop := t.revoked = false

theorem revoked_token_denied {t : Token} (h : t.revoked = true) : ¬ TokenWorks t := by
  intro hw
  simp [TokenWorks, h] at hw

/-! ### 暴露义务 14：外部受众无身份 ⇒ 认证型控制为空 -/

structure Visitor where
  hasIdentity : Bool
deriving Repr, DecidableEq

def SsoGate (v : Visitor) : Prop := v.hasIdentity = true

/-- 对无身份访问者，SSO 类门禁恒不通过——不是配置问题，是模型上的空集。 -/
theorem sso_empty_for_external (v : Visitor) (h : v.hasIdentity = false) : ¬ SsoGate v := by
  intro hg
  simp [SsoGate, h] at hg

/-- 但令牌类控制对无身份者仍有效：控制来自"持有凭证"，不来自"身份"。 -/
theorem token_works_for_external {t : Token} (h : TokenWorks t) :
    TokenWorks t ∧ ¬ SsoGate { hasIdentity := false } :=
  ⟨h, sso_empty_for_external { hasIdentity := false } rfl⟩

/-! ### 暴露义务 15：门禁必须前置 -/

def GateOn (gateAt : Nat) (t : Nat) : Prop := gateAt ≤ t

theorem unguarded_write_before_gate {gateAt t : Nat} (h : t < gateAt) : ¬ GateOn gateAt t :=
  fun hg => Nat.not_le_of_lt h hg

/-- 若迁移时刻早于门禁生效时刻，则区间内必存在未被门禁覆盖的写入窗口。 -/
theorem migration_before_gate_leaves_window {m g : Nat} (h : m < g) :
    ∃ t, m ≤ t ∧ t < g ∧ ¬ GateOn g t :=
  ⟨m, Nat.le_refl m, h, unguarded_write_before_gate h⟩

end SecurityArch
