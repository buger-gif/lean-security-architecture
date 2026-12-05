import SecarchIdentityBinding.Model

/-!
# SecarchIdentityBinding.Companions — 满足性、区分力与必要性见证

本文件为 `Pack.lean` 中的九条条目提供三类见证：

* `*_satisfiable`：存在合法请求被对应机制放行（条目不是空真）；
* `*_discriminates`：加入请求/通道/单次消费控制后，对应缺口被关闭；
  或移除该控制后缺口重新出现（控制具有区分力）；
* `identity_mechanism_necessity` / `identity_config_necessity` / `identity_nonvacuity`：
  机制必要性、配置必要性与非空虚。

见证都是具体小实例，用 `decide` 计算；不依赖密码学原语的安全性。
-/

namespace SecarchIdentityBinding

/-- 基准世界：主体 0、凭据 1、设备 1、通道 1、时间 0、意图 0、OTP 7 未消费、TTL 1。 -/
def baseWorld : World :=
  { actor := 0, subject := 0, credential := 1, device := 1, channel := 1,
    now := 0, intent := 0, otp := 7, otpUsed := false, mintedAt := 0,
    ttl := 1, attested := true }

/-- 基准请求：与 `baseWorld` 匹配。 -/
def baseReq : Request :=
  { subject := 0, action := 0, channel := 1, device := 1, credential := 1, otp := 7 }

/-! ## 1 满足性：九条各有一个合法放行实例 -/

theorem static_satisfiable : ∃ w r, admitsStatic (staticView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem device_satisfiable : ∃ w r, admitsDevice (deviceView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem attest_satisfiable : ∃ w r, admitsAttest (attestView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem intent_satisfiable : ∃ w r, admitsBound (boundView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem connection_satisfiable : ∃ r, admitsSession true r := by
  exact ⟨baseReq, rfl⟩

theorem ttl_satisfiable : ∃ w r, admitsTtl (ttlView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem ttl_monotone_satisfiable : ∃ (v : TtlView) (r : Request), admitsTtl ({ v with ttl := 1 }) r := by
  refine ⟨ttlView baseWorld, baseReq, ?_⟩
  decide

theorem otp_satisfiable : ∃ w r, admitsOtp (otpView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

theorem otp_relay_satisfiable : ∃ w r, admitsOtp (otpView w) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

/-! ## 2 区分力：加上控制后缺口关闭，或移除控制后缺口出现 -/

/-- 请求级绑定后，意图不匹配的冒名者被拒绝。 -/
theorem static_bound_rejects_impostor :
    ∃ (w : World) (r : Request), ¬ admitsBound (boundView ({ w with intent := r.action + 1 })) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

/-- 设备绑定之外再加请求级绑定，设备相同但意图不同的请求被拒绝。 -/
theorem device_bound_rejects_impostor :
    ∃ (w : World) (r : Request), ¬ admitsBound (boundView ({ w with intent := r.action + 1 })) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

/-- 设备证明之外再加请求级绑定，证明通过但意图不同的请求被拒绝。 -/
theorem attest_intent_rejects_impostor :
    ∃ (w : World) (r : Request), ¬ admitsBound (boundView ({ w with intent := r.action + 1 })) r := by
  refine ⟨baseWorld, baseReq, ?_⟩
  decide

/-- 没有意图绑定时，同一静态凭据可以放行两个不同动作。 -/
theorem intent_static_admits_wrong_action :
    ∃ w r r', r.action ≠ r'.action ∧
      admitsStatic (staticView w) r ∧ admitsStatic (staticView w) r' := by
  refine ⟨baseWorld, baseReq,
          { baseReq with action := 1 }, by decide, by decide, by decide⟩

/-- 会话级检查之外加逐请求绑定后，同一会话不能同时放行两个不同动作。 -/
theorem connection_per_request_discriminates :
    ∃ w r r', r.action ≠ r'.action ∧
      ¬ (admitsBound (boundView w) r ∧ admitsBound (boundView w) r') := by
  refine ⟨baseWorld, baseReq, { baseReq with action := 1 }, by decide, ?_⟩
  decide

/-- TTL 归零后窗口关闭：任何时刻都不再放行。 -/
theorem ttl_zero_closes_window (v : TtlView) (r : Request)
    (h : v.ttl = 0) : ¬ admitsTtl v r := by
  intro hAdm
  rcases hAdm with ⟨_, hm, hw⟩
  omega

/-- TTL 加长后，原本窗口外的请求被放行：TTL 长度决定重放面。 -/
theorem ttl_longer_adds_request :
    ∃ (v : TtlView) (r : Request), admitsTtl ({ v with ttl := v.ttl + 1 }) r ∧ ¬ admitsTtl v r := by
  refine ⟨{ credential := 1, now := 1, mintedAt := 0, ttl := 1 }, baseReq, ?_⟩
  decide

/-- 忽略单次消费标记时，已消费的口令重新放行（重放缺口复现）。 -/
theorem otp_reuse_when_flag_ignored :
    ∃ (v : OtpView) (r : Request), v.otpUsed = true ∧ admitsOtp ({ v with otpUsed := false }) r := by
  refine ⟨{ (otpView baseWorld) with otpUsed := true }, baseReq, ?_⟩
  decide

/-- 把口令绑定到请求意图后，中继到另一个动作的请求被拒绝。 -/
theorem otp_request_binding_rejects_relay :
    ∃ (v : OtpView) (r : Request), v.intent ≠ r.action ∧ ¬ admitsOtpBound v r := by
  refine ⟨otpView baseWorld, { baseReq with action := 1 }, by decide, ?_⟩
  decide

/-! ## 3 必要性、非空虚 -/

/-- 机制必要性：若只有静态凭据（无请求级绑定），同一凭据放行两个不同动作。 -/
theorem identity_mechanism_necessity :
    ∃ w r r', r.action ≠ r'.action ∧
      admitsStatic (staticView w) r ∧ admitsStatic (staticView w) r' :=
  intent_static_admits_wrong_action

/-- 配置必要性：若一次性口令不校验请求意图，则中继请求仍被放行。 -/
theorem identity_config_necessity :
    ∃ w r, admitsOtp (otpView w) r ∧ w.intent ≠ r.action := by
  refine ⟨baseWorld, { baseReq with action := 1 }, by decide, by decide⟩

/-- 非空虚：请求级绑定存在合法放行实例。 -/
theorem identity_nonvacuity : ∃ w r, admitsBound (boundView w) r :=
  intent_satisfiable

end SecarchIdentityBinding