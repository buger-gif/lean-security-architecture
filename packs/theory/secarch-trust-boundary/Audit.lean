/-
# SecarchTrustBoundary.Audit — 公理审计

对 `Pack.lean` 中每个条目的 `theoremName`、以及 `Companions.lean` 中每条伴随定理
逐条 `#print axioms`，检查公理使用是否在白名单内（`propext` / `Classical.choice` /
`Quot.sound`，或「不依赖任何公理」）。同时 `#check` 一遍条目定理与伴随定理的常量名，
保证 `Pack.lean` 引用的名字真实存在。

本文件对应 `packs/SPEC.md` §11 的自检要求：
- `Audit.lean` 覆盖 `Pack.lean` 中每个 `theoremName` + 每个伴随定理；
- 只允许白名单公理；
- 源码中不出现任何占位符证明（未完成证明会引入占位符公理，本审计输出中不出现该公理）。

审计结论（本包）：以下全部定理的 `#print axioms` 输出要么是「不依赖任何公理」
（`'<name>' does not depend on any axioms`），要么只含白名单公理
`propext` / `Classical.choice` / `Quot.sound`，没有新增自定义公理。
-/

import SecarchTrustBoundary

/-! ## 一、Pack.lean 条目定理（theoremName）与伴随定理的常量检查 -/

-- 条目定理（`Pack.lean` 中 `entries` 的 `theoremName`）
#check SecarchTrustBoundary.auth_binding
#check SecarchTrustBoundary.token_context_bound
#check SecarchTrustBoundary.replay_impossible
#check SecarchTrustBoundary.confused_deputy_impossible

-- 条目定理的初态/单步引理（Theorems 的证明主体）
#check SecarchTrustBoundary.auth_binding_init
#check SecarchTrustBoundary.auth_binding_step
#check SecarchTrustBoundary.token_context_bound_init
#check SecarchTrustBoundary.token_context_bound_step
#check SecarchTrustBoundary.replay_impossible_init
#check SecarchTrustBoundary.replay_impossible_step
#check SecarchTrustBoundary.confused_deputy_impossible_init
#check SecarchTrustBoundary.confused_deputy_impossible_step

-- 参考机制正确性（证明 hMech 前提可满足）
#check SecarchTrustBoundary.refMechCorrect
#check SecarchTrustBoundary.refCfgMatches
#check SecarchTrustBoundary.refCfgRsaMatches
#check SecarchTrustBoundary.algorithm_agility
#check SecarchTrustBoundary.refInit_empty
#check SecarchTrustBoundary.refEmpty_init

-- 威胁模型覆盖性（证明 hCover 前提可满足）
#check SecarchTrustBoundary.threatModelCovers

-- 满足性定理（satisfiableBy）
#check SecarchTrustBoundary.auth_binding_satisfiable
#check SecarchTrustBoundary.token_context_bound_satisfiable
#check SecarchTrustBoundary.replay_impossible_satisfiable
#check SecarchTrustBoundary.confused_deputy_impossible_satisfiable

-- 区分反例（discriminates）与必要性
#check SecarchTrustBoundary.anyStepThreats_covers
#check SecarchTrustBoundary.reachable_anyStepThreats
#check SecarchTrustBoundary.mechanism_necessary
#check SecarchTrustBoundary.config_necessary
#check SecarchTrustBoundary.auth_binding_discriminates
#check SecarchTrustBoundary.token_context_bound_discriminates
#check SecarchTrustBoundary.replay_impossible_discriminates
#check SecarchTrustBoundary.confused_deputy_impossible_discriminates
#check SecarchTrustBoundary.badAuth_not_correct
#check SecarchTrustBoundary.badAuth_not_invariant
#check SecarchTrustBoundary.badToken_not_config
#check SecarchTrustBoundary.badToken_not_invariant
#check SecarchTrustBoundary.badReplay_not_correct
#check SecarchTrustBoundary.badReplay_not_invariant
#check SecarchTrustBoundary.badDeputy_not_correct
#check SecarchTrustBoundary.badDeputy_not_invariant

-- 非空虚性（nonvacuity）
#check SecarchTrustBoundary.refInit_nonempty
#check SecarchTrustBoundary.nonvacuity

/-! ## 二、条目定理的公理审计 -/

#print axioms SecarchTrustBoundary.auth_binding
#print axioms SecarchTrustBoundary.token_context_bound
#print axioms SecarchTrustBoundary.replay_impossible
#print axioms SecarchTrustBoundary.confused_deputy_impossible

/-! ## 三、证明主体的公理审计（初态 / 单步保持） -/

#print axioms SecarchTrustBoundary.auth_binding_init
#print axioms SecarchTrustBoundary.auth_binding_step
#print axioms SecarchTrustBoundary.token_context_bound_init
#print axioms SecarchTrustBoundary.token_context_bound_step
#print axioms SecarchTrustBoundary.replay_impossible_init
#print axioms SecarchTrustBoundary.replay_impossible_step
#print axioms SecarchTrustBoundary.confused_deputy_impossible_init
#print axioms SecarchTrustBoundary.confused_deputy_impossible_step

/-! ## 四、参考机制与配置的公理审计 -/

#print axioms SecarchTrustBoundary.refInitEmpty
#print axioms SecarchTrustBoundary.refAuthStep_spec
#print axioms SecarchTrustBoundary.refBindFrame
#print axioms SecarchTrustBoundary.refTokenAccept_spec
#print axioms SecarchTrustBoundary.refTokenFrame
#print axioms SecarchTrustBoundary.refMonotone
#print axioms SecarchTrustBoundary.refReplayStep_spec
#print axioms SecarchTrustBoundary.refDelegateStep_spec
#print axioms SecarchTrustBoundary.refGrantStep_spec
#print axioms SecarchTrustBoundary.refOtherStep_spec
#print axioms SecarchTrustBoundary.refLogFrame
#print axioms SecarchTrustBoundary.refActedFrame
#print axioms SecarchTrustBoundary.refMechCorrect
#print axioms SecarchTrustBoundary.refCfgMatches
#print axioms SecarchTrustBoundary.refCfgRsaMatches
#print axioms SecarchTrustBoundary.algorithm_agility
#print axioms SecarchTrustBoundary.refInit_empty
#print axioms SecarchTrustBoundary.refEmpty_init

/-! ## 五、威胁模型与伴随定理的公理审计 -/

#print axioms SecarchTrustBoundary.threatModelCovers
#print axioms SecarchTrustBoundary.anyStepThreats_covers
#print axioms SecarchTrustBoundary.reachable_anyStepThreats
#print axioms SecarchTrustBoundary.auth_binding_satisfiable
#print axioms SecarchTrustBoundary.token_context_bound_satisfiable
#print axioms SecarchTrustBoundary.replay_impossible_satisfiable
#print axioms SecarchTrustBoundary.confused_deputy_impossible_satisfiable
#print axioms SecarchTrustBoundary.nonvacuity
#print axioms SecarchTrustBoundary.refInit_nonempty
#print axioms SecarchTrustBoundary.mechanism_necessary
#print axioms SecarchTrustBoundary.config_necessary
#print axioms SecarchTrustBoundary.auth_binding_discriminates
#print axioms SecarchTrustBoundary.token_context_bound_discriminates
#print axioms SecarchTrustBoundary.replay_impossible_discriminates
#print axioms SecarchTrustBoundary.confused_deputy_impossible_discriminates
#print axioms SecarchTrustBoundary.badAuth_not_correct
#print axioms SecarchTrustBoundary.badAuth_not_invariant
#print axioms SecarchTrustBoundary.badToken_not_config
#print axioms SecarchTrustBoundary.badToken_not_invariant
#print axioms SecarchTrustBoundary.badReplay_not_correct
#print axioms SecarchTrustBoundary.badReplay_not_invariant
#print axioms SecarchTrustBoundary.badDeputy_not_correct
#print axioms SecarchTrustBoundary.badDeputy_not_invariant