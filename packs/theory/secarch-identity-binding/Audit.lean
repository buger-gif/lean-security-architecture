/-
  SecarchIdentityBinding —— 公理审计入口（SPEC §11）。

  本文件对 Pack.lean 中每个 `theoremName`、每个伴随定理（satisfiableBy /
  discriminates / 必要性 / 非空虚）逐条执行 `#print axioms`。允许输出：无公理，
  或 propext / Classical.choice / Quot.sound。

  运行：`export PATH="$HOME/.elan/bin:$PATH" && lake env lean Audit.lean`
-/

import SecarchIdentityBinding

namespace SecarchIdentityBinding

/-! ## 1 九条条目定理（Pack.lean 的 theoremName） -/

#print axioms SecarchIdentityBinding.static_admits_impostor
#print axioms SecarchIdentityBinding.device_admits_impostor
#print axioms SecarchIdentityBinding.attestation_admits_any_intent
#print axioms SecarchIdentityBinding.intent_mismatch_rejected
#print axioms SecarchIdentityBinding.channel_mismatch_rejected
#print axioms SecarchIdentityBinding.connection_level_admits_distinct
#print axioms SecarchIdentityBinding.ttl_admits_within_window
#print axioms SecarchIdentityBinding.ttl_window_replay
#print axioms SecarchIdentityBinding.ttl_shorter_admits_subset
#print axioms SecarchIdentityBinding.otp_replay_rejected
#print axioms SecarchIdentityBinding.otp_relay_admits
#print axioms SecarchIdentityBinding.otp_request_binding_rejects_other_request

/-! ## 2 satisfiableBy 见证（九条各有可满足实例） -/

#print axioms SecarchIdentityBinding.static_satisfiable
#print axioms SecarchIdentityBinding.device_satisfiable
#print axioms SecarchIdentityBinding.attest_satisfiable
#print axioms SecarchIdentityBinding.intent_satisfiable
#print axioms SecarchIdentityBinding.connection_satisfiable
#print axioms SecarchIdentityBinding.ttl_satisfiable
#print axioms SecarchIdentityBinding.ttl_monotone_satisfiable
#print axioms SecarchIdentityBinding.otp_satisfiable
#print axioms SecarchIdentityBinding.otp_relay_satisfiable

/-! ## 3 discriminates 见证（控制开启/关闭的区分力） -/

#print axioms SecarchIdentityBinding.static_bound_rejects_impostor
#print axioms SecarchIdentityBinding.device_bound_rejects_impostor
#print axioms SecarchIdentityBinding.attest_intent_rejects_impostor
#print axioms SecarchIdentityBinding.intent_static_admits_wrong_action
#print axioms SecarchIdentityBinding.connection_per_request_discriminates
#print axioms SecarchIdentityBinding.ttl_zero_closes_window
#print axioms SecarchIdentityBinding.ttl_longer_adds_request
#print axioms SecarchIdentityBinding.otp_reuse_when_flag_ignored
#print axioms SecarchIdentityBinding.otp_request_binding_rejects_relay

/-! ## 4 机制必要性、配置必要性与非空虚 -/

#print axioms SecarchIdentityBinding.identity_mechanism_necessity
#print axioms SecarchIdentityBinding.identity_config_necessity
#print axioms SecarchIdentityBinding.identity_nonvacuity

end SecarchIdentityBinding