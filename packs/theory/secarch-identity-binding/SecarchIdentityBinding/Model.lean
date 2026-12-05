/-!
# SecarchIdentityBinding.Model — 身份绑定的观测模型

本文件把"凭据能否代表身份/意图"拆成可独立检查的观测谓词：静态凭据、设备绑定、
证明/attestation、请求与通道绑定、会话级检查、短效凭据（TTL）与一次性口令（OTP）。
每个谓词只读取它声明的观测字段；定理用两个"世界"（实际发起者、意图、通道可以不同）
证明该观测不足以区分什么。

模型是抽象观测模型，不含密码学实现：`credential`、`otp`、`attestation` 只是编号，
不声称哈希/签名/口令算法的安全性。密码学强度属于 TCB 与包外假设。
-/

namespace SecarchIdentityBinding

/-- 一次访问请求：声称主体、动作、通道、设备、出示的凭据与一次性口令。 -/
structure Request where
  /-- 声称的主体。 -/
  subject : Nat
  /-- 请求的动作/资源。 -/
  action : Nat
  /-- 请求到达的通道。 -/
  channel : Nat
  /-- 请求来自的设备。 -/
  device : Nat
  /-- 出示的静态凭据编号。 -/
  credential : Nat
  /-- 出示的一次性口令。 -/
  otp : Nat
  deriving DecidableEq, Repr

/-- 一个世界：实际发起者与它声称的身份、凭据、设备、通道、时间、意图、OTP 状态。 -/
structure World where
  /-- 实际发起者（观测通常看不到）。 -/
  actor : Nat
  /-- 声称的主体。 -/
  subject : Nat
  /-- 出示的凭据。 -/
  credential : Nat
  /-- 设备。 -/
  device : Nat
  /-- 通道。 -/
  channel : Nat
  /-- 当前时间。 -/
  now : Nat
  /-- 实际意图的动作。 -/
  intent : Nat
  /-- 出示的一次性口令。 -/
  otp : Nat
  /-- 该口令是否已被消费。 -/
  otpUsed : Bool
  /-- 凭据签发时间。 -/
  mintedAt : Nat
  /-- 凭据有效期（TTL）。 -/
  ttl : Nat
  /-- 设备证明是否通过。 -/
  attested : Bool
  deriving DecidableEq, Repr

/-- 静态观测：凭据、设备、通道、时间；不含实际发起者与意图。 -/
structure StaticView where
  credential : Nat
  device : Nat
  channel : Nat
  now : Nat
  mintedAt : Nat
  ttl : Nat
  deriving DecidableEq, Repr

/-- 从世界投影出静态观测。 -/
abbrev staticView (w : World) : StaticView :=
  { credential := w.credential
    device := w.device
    channel := w.channel
    now := w.now
    mintedAt := w.mintedAt
    ttl := w.ttl }

/-- 静态凭据放行：只看凭据是否匹配。 -/
abbrev admitsStatic (v : StaticView) (r : Request) : Prop :=
  v.credential = r.credential

/-- 设备绑定观测：凭据、设备、时间。 -/
structure DeviceView where
  credential : Nat
  device : Nat
  now : Nat
  deriving DecidableEq, Repr

/-- 从世界投影出设备绑定观测。 -/
abbrev deviceView (w : World) : DeviceView :=
  { credential := w.credential, device := w.device, now := w.now }

/-- 设备绑定放行：凭据与设备都匹配。 -/
abbrev admitsDevice (v : DeviceView) (r : Request) : Prop :=
  v.credential = r.credential ∧ v.device = r.device

/-- 设备证明观测：设备与证明结果；不含意图。 -/
structure AttestView where
  device : Nat
  attested : Bool
  deriving DecidableEq, Repr

/-- 从世界投影出设备证明观测。 -/
abbrev attestView (w : World) : AttestView :=
  { device := w.device, attested := w.attested }

/-- 设备证明放行：证明通过即放行（与具体请求内容无关）。 -/
abbrev admitsAttest (v : AttestView) (_ : Request) : Prop :=
  v.attested = true

/-- 请求级绑定观测：凭据、通道、意图（用户确认的请求摘要编号）。 -/
structure BoundView where
  credential : Nat
  channel : Nat
  intent : Nat
  deriving DecidableEq, Repr

/-- 从世界投影出请求级绑定观测。 -/
abbrev boundView (w : World) : BoundView :=
  { credential := w.credential, channel := w.channel, intent := w.intent }

/-- 请求级放行：凭据、通道、意图三者都匹配。 -/
abbrev admitsBound (v : BoundView) (r : Request) : Prop :=
  v.credential = r.credential ∧ v.channel = r.channel ∧ v.intent = r.action

/-- 会话级检查：只检查连接是否建立，与具体请求无关。 -/
abbrev admitsSession (connected : Bool) (_ : Request) : Prop :=
  connected = true

/-- 短效凭据观测：凭据、当前时间、签发时间、TTL。 -/
structure TtlView where
  credential : Nat
  now : Nat
  mintedAt : Nat
  ttl : Nat
  deriving DecidableEq, Repr

/-- 从世界投影出短效凭据观测。 -/
abbrev ttlView (w : World) : TtlView :=
  { credential := w.credential, now := w.now, mintedAt := w.mintedAt, ttl := w.ttl }

/-- 短效凭据放行：凭据匹配，且当前时间落在 `[mintedAt, mintedAt + ttl)` 窗口内。 -/
abbrev admitsTtl (v : TtlView) (r : Request) : Prop :=
  v.credential = r.credential ∧ v.mintedAt ≤ v.now ∧ v.now < v.mintedAt + v.ttl

/-- 一次性口令观测：口令值、消费标记、通道、绑定的请求意图。 -/
structure OtpView where
  otp : Nat
  otpUsed : Bool
  channel : Nat
  intent : Nat
  deriving DecidableEq, Repr

/-- 从世界投影出一次性口令观测。 -/
abbrev otpView (w : World) : OtpView :=
  { otp := w.otp, otpUsed := w.otpUsed, channel := w.channel, intent := w.intent }

/-- 一次性口令放行（只校验口令与未消费；不校验通道与请求）。 -/
abbrev admitsOtp (v : OtpView) (r : Request) : Prop :=
  v.otp = r.otp ∧ v.otpUsed = false

/-- 请求绑定的一次性口令放行：口令、未消费、请求意图三者都匹配。 -/
abbrev admitsOtpBound (v : OtpView) (r : Request) : Prop :=
  v.otp = r.otp ∧ v.otpUsed = false ∧ v.intent = r.action

/-! ## 静态凭据：能证明"持有"，不能证明"是谁" -/

/-- 静态凭据不能区分实际发起者：任何被接受的静态凭据请求，换一个发起者仍然被接受。 -/
theorem static_admits_impostor (w : World) (r : Request)
    (h : admitsStatic (staticView w) r) :
    ∃ w' : World, w'.actor ≠ w.actor ∧ staticView w' = staticView w ∧
      admitsStatic (staticView w') r := by
  refine ⟨{ w with actor := w.actor + 1 }, Nat.succ_ne_self w.actor, by simp [staticView], ?_⟩
  simpa [staticView] using h

/-- 设备绑定不能区分实际发起者：设备与凭据都可被搬运/盗用，观测相同则放行相同。 -/
theorem device_admits_impostor (w : World) (r : Request)
    (h : admitsDevice (deviceView w) r) :
    ∃ w' : World, w'.actor ≠ w.actor ∧ deviceView w' = deviceView w ∧
      admitsDevice (deviceView w') r := by
  refine ⟨{ w with actor := w.actor + 1 }, Nat.succ_ne_self w.actor, by simp [deviceView], ?_⟩
  simpa [deviceView] using h

/-- 设备证明不能区分意图：证明只说明设备状态，换一个意图仍然放行。 -/
theorem attestation_admits_any_intent (w : World) (r : Request)
    (h : admitsAttest (attestView w) r) :
    ∃ w' : World, w'.intent ≠ w.intent ∧ attestView w' = attestView w ∧
      admitsAttest (attestView w') r := by
  refine ⟨{ w with intent := w.intent + 1 }, Nat.succ_ne_self w.intent, by simp [attestView], ?_⟩
  simpa [attestView] using h

/-- 请求级绑定能拒绝意图不匹配：放行蕴含观测中的意图等于请求动作。 -/
theorem intent_mismatch_rejected (v : BoundView) (r : Request)
    (h : v.intent ≠ r.action) : ¬ admitsBound v r := by
  intro hb
  exact h hb.2.2

/-- 通道绑定能拒绝通道不匹配。 -/
theorem channel_mismatch_rejected (v : BoundView) (r : Request)
    (h : v.channel ≠ r.channel) : ¬ admitsBound v r := by
  intro hb
  exact h hb.2.1

/-! ## 会话级检查：连接建立不等于逐请求授权 -/

/-- 会话级检查放行任意两个不同动作的请求。 -/
theorem connection_level_admits_distinct :
    ∃ r r' : Request, r.action ≠ r'.action ∧ admitsSession true r ∧ admitsSession true r' := by
  refine ⟨{ subject := 0, action := 0, channel := 0, device := 0, credential := 0, otp := 0 },
          { subject := 0, action := 1, channel := 0, device := 0, credential := 0, otp := 0 },
          by decide, rfl, rfl⟩

/-! ## 短效凭据：时间窗内的 bearer，不是逐请求证明 -/

/-- 在有效期内，短效凭据对匹配请求放行。 -/
theorem ttl_admits_within_window (v : TtlView) (r : Request)
    (hc : v.credential = r.credential) (hm : v.mintedAt ≤ v.now)
    (hw : v.now < v.mintedAt + v.ttl) : admitsTtl v r :=
  ⟨hc, hm, hw⟩

/-- 同一凭据可在窗口内被两个不同发起者在不同时间使用（重放窗口）。 -/
theorem ttl_window_replay :
    ∃ w w' : World, w.actor ≠ w'.actor ∧ w.credential = w'.credential ∧
      w.now ≠ w'.now ∧
      admitsTtl (ttlView w)
        { subject := 0, action := 0, channel := 0, device := 0, credential := 42, otp := 0 } ∧
      admitsTtl (ttlView w')
        { subject := 0, action := 0, channel := 0, device := 0, credential := 42, otp := 0 } := by
  refine ⟨{ actor := 0, subject := 0, credential := 42, device := 1, channel := 1,
            now := 1, intent := 0, otp := 0, otpUsed := false, mintedAt := 0,
            ttl := 10, attested := true },
          { actor := 1, subject := 0, credential := 42, device := 1, channel := 1,
            now := 9, intent := 0, otp := 0, otpUsed := false, mintedAt := 0,
            ttl := 10, attested := true },
          by decide, rfl, by decide, by decide, by decide⟩

/-- 更短的 TTL 放行的请求集合是更长 TTL 的子集：缩短窗口只会减少重放面。 -/
theorem ttl_shorter_admits_subset (v : TtlView) (r : Request) (ttl' : Nat)
    (hle : ttl' ≤ v.ttl) (h : admitsTtl { v with ttl := ttl' } r) : admitsTtl v r := by
  rcases h with ⟨hc, hm, hw⟩
  exact ⟨hc, hm, Nat.lt_of_lt_of_le hw (Nat.add_le_add_left hle v.mintedAt)⟩

/-! ## 一次性口令：关闭重放，不关闭实时中继 -/

/-- 已消费的一次性口令不能再放行（重放关闭）。 -/
theorem otp_replay_rejected (v : OtpView) (r : Request)
    (h : v.otpUsed = true) : ¬ admitsOtp v r := by
  simp [admitsOtp, h]

/-- 同一口令可从不同通道被实时中继：只校验口令值时，通道不同仍放行。 -/
theorem otp_relay_admits :
    ∃ w w' : World, w.channel ≠ w'.channel ∧ w.otp = w'.otp ∧
      admitsOtp (otpView w)
        { subject := 0, action := 0, channel := 1, device := 1, credential := 0, otp := 7 } ∧
      admitsOtp (otpView w')
        { subject := 0, action := 0, channel := 2, device := 1, credential := 0, otp := 7 } := by
  refine ⟨{ actor := 0, subject := 0, credential := 0, device := 1, channel := 1,
            now := 0, intent := 0, otp := 7, otpUsed := false, mintedAt := 0,
            ttl := 0, attested := false },
          { actor := 1, subject := 0, credential := 0, device := 1, channel := 2,
            now := 0, intent := 0, otp := 7, otpUsed := false, mintedAt := 0,
            ttl := 0, attested := false },
          by decide, rfl, by decide, by decide⟩

/-- 把口令绑定到请求意图后，同一口令不能放行另一个动作（中继被收窄）。 -/
theorem otp_request_binding_rejects_other_request (v : OtpView) (r : Request)
    (h : v.intent ≠ r.action) : ¬ admitsOtpBound v r := by
  intro hb
  exact h hb.2.2

end SecarchIdentityBinding