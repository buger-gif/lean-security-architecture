/-
  SecarchMediation.Failures —— 失败分支：策略缺失、PDP 不可用、观察模式。

  现有 `Config` / `pdpDecide` 只描述"PDP 正常返回"的路径。本文件在其外层加一层
  可用性开关，证明三条失败语义，以及唯一的"放行"来源：

  * 策略未加载 / PDP 不可用 ⇒ 失败即拒绝（fail-closed）；
  * 观察模式（enforce = false）⇒ 只记录不拦截；
  * 若在 PDP 判定为 deny 的情况下仍被放行，则只可能来自上述开关之一。

  这不是新的安全层：layer 仍为 `mediation`，条目与前提登记在 `Pack.lean`。
-/

import SecarchMediation.Interface

namespace SecarchMediation

/-- 带可用性开关的配置：策略是否加载、PDP 是否可用、是否处于观察模式。 -/
structure FailConfig where
  /-- 正常路径的 PDP 策略。 -/
  pdpPolicy : Request → Option Decision
  /-- 策略未命中时是否默认拒绝。 -/
  defaultDeny : Bool
  /-- 策略是否已成功加载。 -/
  policyLoaded : Bool
  /-- PDP 是否可用（未超时/未崩溃）。 -/
  pdpAvailable : Bool
  /-- 是否强制执行；`false` 表示观察模式。 -/
  enforce : Bool

/-- 投影回正常路径配置（PEP 始终开启）。 -/
def FailConfig.toConfig (cfg : FailConfig) : Config :=
  { pdpPolicy := cfg.pdpPolicy,
    defaultDeny := cfg.defaultDeny,
    pepEnabled := true }

/-- 失败关闭的判定：策略未加载或 PDP 不可用时一律 deny，否则走正常 PDP。 -/
def failClosedDecide (cfg : FailConfig) (revoked : List Subject) (r : Request) : Decision :=
  if cfg.policyLoaded && cfg.pdpAvailable then
    pdpDecide cfg.toConfig revoked r
  else
    .deny

/-- 实际放行谓词：观察模式下恒为 true（只记录），否则要求 fail-closed 判定为 allow。 -/
def admits (cfg : FailConfig) (revoked : List Subject) (r : Request) : Bool :=
  if cfg.enforce then
    failClosedDecide cfg revoked r == .allow
  else
    true

/-! ## 1 失败即拒绝 -/

/-- 策略未加载 ⇒ deny。 -/
theorem fail_policy_missing_denies (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (h : cfg.policyLoaded = false) : failClosedDecide cfg revoked r = .deny := by
  simp [failClosedDecide, h]

/-- PDP 不可用（超时/崩溃）⇒ deny。 -/
theorem fail_pdp_error_denies (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (h : cfg.pdpAvailable = false) : failClosedDecide cfg revoked r = .deny := by
  simp [failClosedDecide, h]

/-- 任一失败条件成立 ⇒ deny。 -/
theorem fail_closed_of_unavailable (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (h : cfg.policyLoaded = false ∨ cfg.pdpAvailable = false) :
    failClosedDecide cfg revoked r = .deny := by
  rcases h with h | h
  · exact fail_policy_missing_denies cfg revoked r h
  · exact fail_pdp_error_denies cfg revoked r h

/-! ## 2 观察模式 -/

/-- 观察模式（不强制执行）⇒ 放行谓词恒为 true，只记录不拦截。 -/
theorem fail_observe_mode_admits (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (h : cfg.enforce = false) : admits cfg revoked r = true := by
  simp [admits, h]

/-- 观察模式是唯一的"不看判定也放行"的来源。 -/
theorem fail_observe_mode_only (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (h : admits cfg revoked r = true) : cfg.enforce = false ∨
      failClosedDecide cfg revoked r = .allow := by
  by_cases hE : cfg.enforce = false
  · exact Or.inl hE
  · right
    have hE' : cfg.enforce = true := by
      cases h' : cfg.enforce <;> simp_all
    simpa [admits, hE'] using h

/-! ## 3 放行的唯一来源 -/

/-- 在 PDP 判定为 deny 时仍被放行，只可能来自：观察模式、策略未加载、PDP 不可用。 -/
theorem fail_open_only_by_switch (cfg : FailConfig) (revoked : List Subject) (r : Request)
    (hAdm : admits cfg revoked r = true)
    (hDeny : pdpDecide cfg.toConfig revoked r = .deny) :
    cfg.enforce = false ∨ cfg.policyLoaded = false ∨ cfg.pdpAvailable = false := by
  rcases fail_observe_mode_only cfg revoked r hAdm with hE | hAllow
  · exact Or.inl hE
  · by_cases hL : cfg.policyLoaded = false
    · exact Or.inr (Or.inl hL)
    · by_cases hA : cfg.pdpAvailable = false
      · exact Or.inr (Or.inr hA)
      · exfalso
        have hL' : cfg.policyLoaded = true := by simpa using hL
        have hA' : cfg.pdpAvailable = true := by simpa using hA
        simp [failClosedDecide, hL', hA'] at hAllow
        rw [hDeny] at hAllow
        exact Decision.noConfusion hAllow

end SecarchMediation