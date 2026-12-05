/-
  SecarchMediation.FailCompanions —— 失败分支条目的可满足见证、区分力与必要性。
-/

import SecarchMediation.Failures

namespace SecarchMediation

/-- 参考请求。 -/
def failReq0 : Request := { subject := 0, action := 0 }

/-- 策略放行、但策略未加载的配置（正常路径会放行）。 -/
def missingPolicyCfg : FailConfig :=
  { pdpPolicy := fun _ => some .allow,
    defaultDeny := true,
    policyLoaded := false,
    pdpAvailable := true,
    enforce := true }

/-- 策略放行、但 PDP 不可用的配置。 -/
def pdpDownCfg : FailConfig :=
  { pdpPolicy := fun _ => some .allow,
    defaultDeny := true,
    policyLoaded := true,
    pdpAvailable := false,
    enforce := true }

/-- 策略拒绝、观察模式的配置。 -/
def observeCfg : FailConfig :=
  { pdpPolicy := fun _ => some .deny,
    defaultDeny := true,
    policyLoaded := true,
    pdpAvailable := true,
    enforce := false }

/-- 策略拒绝、强制执行的配置。 -/
def enforceDenyCfg : FailConfig :=
  { pdpPolicy := fun _ => some .deny,
    defaultDeny := true,
    policyLoaded := true,
    pdpAvailable := true,
    enforce := true }

/-! ## 1 策略缺失 -/

theorem fail_policy_missing_denies_satisfiable :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.policyLoaded = false ∧ failClosedDecide cfg revoked r = .deny :=
  ⟨missingPolicyCfg, [], failReq0, rfl, by simp [failClosedDecide, missingPolicyCfg]⟩

/-- 去掉 fail-closed 开关、直接走正常 PDP 时，策略缺失仍会放行。 -/
theorem fail_policy_missing_discriminates :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.policyLoaded = false ∧ pdpDecide cfg.toConfig revoked r = .allow :=
  ⟨missingPolicyCfg, [], failReq0, rfl,
    by simp [pdpDecide, missingPolicyCfg, FailConfig.toConfig]⟩

/-! ## 2 PDP 不可用 -/

theorem fail_pdp_error_denies_satisfiable :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.pdpAvailable = false ∧ failClosedDecide cfg revoked r = .deny :=
  ⟨pdpDownCfg, [], failReq0, rfl, by simp [failClosedDecide, pdpDownCfg]⟩

/-- 去掉 fail-closed 开关、直接走正常 PDP 时，PDP 不可用仍会放行（若策略本身放行）。 -/
theorem fail_pdp_error_discriminates :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.pdpAvailable = false ∧ pdpDecide cfg.toConfig revoked r = .allow :=
  ⟨pdpDownCfg, [], failReq0, rfl,
    by simp [pdpDecide, pdpDownCfg, FailConfig.toConfig]⟩

/-! ## 3 观察模式 -/

theorem fail_observe_mode_admits_satisfiable :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.enforce = false ∧ admits cfg revoked r = true :=
  ⟨observeCfg, [], failReq0, rfl, by simp [admits, observeCfg]⟩

/-- 同样的策略与可用性下，改成强制执行就拒绝：区分力来自 enforce。 -/
theorem fail_observe_mode_discriminates :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.enforce = true ∧ admits cfg revoked r = false :=
  ⟨enforceDenyCfg, [], failReq0, rfl, by
    simp [admits, enforceDenyCfg, failClosedDecide]
    unfold pdpDecide
    simp [FailConfig.toConfig, failReq0]⟩

/-! ## 4 放行的唯一来源 -/

theorem fail_open_only_by_switch_satisfiable :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      admits cfg revoked r = true ∧ pdpDecide cfg.toConfig revoked r = .deny ∧
        (cfg.enforce = false ∨ cfg.policyLoaded = false ∨ cfg.pdpAvailable = false) :=
  ⟨observeCfg, [], failReq0,
    by simp [admits, observeCfg],
    by simp [pdpDecide, observeCfg, FailConfig.toConfig],
    Or.inl rfl⟩

/-- 三个开关全开、PDP 拒绝时，放行不成立。 -/
theorem fail_open_only_by_switch_discriminates :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.enforce = true ∧ cfg.policyLoaded = true ∧ cfg.pdpAvailable = true ∧
        pdpDecide cfg.toConfig revoked r = .deny ∧ admits cfg revoked r = false :=
  ⟨enforceDenyCfg, [], failReq0, rfl, rfl, rfl,
    by
      unfold pdpDecide
      simp [enforceDenyCfg, FailConfig.toConfig, failReq0],
    by
      simp [admits, enforceDenyCfg, failClosedDecide]
      unfold pdpDecide
      simp [FailConfig.toConfig, failReq0]⟩

/-! ## 5 必要性与非空虚 -/

/-- 机制必要性：没有 fail-closed 包装时，策略缺失会静默放行。 -/
theorem fail_mode_mechanism_necessity :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.policyLoaded = false ∧ pdpDecide cfg.toConfig revoked r = .allow :=
  fail_policy_missing_discriminates

/-- 配置必要性：enforce = false 时，拒绝策略也不拦截。 -/
theorem fail_mode_config_necessity :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      cfg.enforce = false ∧ admits cfg revoked r = true :=
  fail_observe_mode_admits_satisfiable

/-- 非空虚。 -/
theorem fail_mode_nonvacuity :
    ∃ (cfg : FailConfig) (revoked : List Subject) (r : Request),
      admits cfg revoked r = true :=
  ⟨observeCfg, [], failReq0, by simp [admits, observeCfg]⟩

end SecarchMediation
