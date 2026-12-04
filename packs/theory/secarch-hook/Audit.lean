import SecarchHook

/-!
# 公理审计（secarch-hook 定理包）

构建后运行：

```bash
lake env lean Audit.lean
```

期望：每条定理只依赖 `propext`、`Classical.choice`、`Quot.sound`（或更少）；
出现未闭合公理时会被 `#print axioms` 直接暴露，必须修掉后才能发布。

覆盖范围（SPEC §11）：
1. `Pack.lean` 中 `entries` 的每个 `theoremName`（四条安全性质定理）；
2. `Companions.lean` 的全部伴随定理（满足性 / 判别力 / 必要性 / 非空虚）；
3. 参考实例与内部引理一并审计，确保元数据与 Lean 不脱节。
-/

-- 条目层：四条安全性质定理（Pack.entries 的 theoremName）
#print axioms SecarchHook.hook_completeness
#print axioms SecarchHook.no_unmediated_effect
#print axioms SecarchHook.escape_impossible
#print axioms SecarchHook.effect_bounded

-- 条目层：可满足性见证（satisfiableBy）
#print axioms SecarchHook.hook_completeness_satisfiable
#print axioms SecarchHook.no_unmediated_effect_satisfiable
#print axioms SecarchHook.escape_impossible_satisfiable
#print axioms SecarchHook.effect_bounded_satisfiable

-- 条目层：判别力反例（discriminates）
#print axioms SecarchHook.hook_completeness_discriminates
#print axioms SecarchHook.no_unmediated_effect_discriminates
#print axioms SecarchHook.escape_impossible_discriminates
#print axioms SecarchHook.effect_bounded_discriminates

-- 必要性（机制必要性 / 配置必要性）与非空虚性
#print axioms SecarchHook.mechanism_necessity
#print axioms SecarchHook.config_necessity
#print axioms SecarchHook.ref_nonvacuous
#print axioms SecarchHook.ref_reachable_after_effect

-- 反例工具与反例机制
#print axioms SecarchHook.not_invariant_of_init_counterexample
#print axioms SecarchHook.incompleteMechanism_not_hookComplete
#print axioms SecarchHook.incompleteMechanism_not_correct
#print axioms SecarchHook.bypassMechanism_not_noUnmediated
#print axioms SecarchHook.bypassMechanism_not_correct
#print axioms SecarchHook.fullHookMechanism_correct
#print axioms SecarchHook.missingHookedConfig_not_matches
#print axioms SecarchHook.missingHookedConfig_not_noEscape
#print axioms SecarchHook.narrowConfig_not_matches
#print axioms SecarchHook.narrowConfig_not_effectBounded

-- 参考迁移系统与参考实例的契约证明（Model.lean 末尾）
#print axioms SecarchHook.ofSurface_mem_allHookPoints
#print axioms SecarchHook.effectSurface_mem_allSurfaces
#print axioms SecarchHook.refStep_effect
#print axioms SecarchHook.refStep_attach
#print axioms SecarchHook.refMechanismCorrect
#print axioms SecarchHook.refConfigMatches
#print axioms SecarchHook.refHookComplete
#print axioms SecarchHook.refNoUnmediatedEffect
#print axioms SecarchHook.refNoEscape
#print axioms SecarchHook.refEffectBounded
-- 威胁向量覆盖（Threats.lean）
#print axioms SecarchHook.hookVectors_captured

-- 不变量引理（Model.lean）
#print axioms SecarchHook.hookPointsCover_init
#print axioms SecarchHook.hookPointsCover_step
#print axioms SecarchHook.hookPointsCover_invariant
#print axioms SecarchHook.hookComplete_init
#print axioms SecarchHook.hookComplete_step
#print axioms SecarchHook.hookComplete_invariant
#print axioms SecarchHook.noUnmediatedEffect_holds
#print axioms SecarchHook.noUnmediatedEffect_invariant
#print axioms SecarchHook.noEscape_holds
#print axioms SecarchHook.noEscape_invariant
#print axioms SecarchHook.effectBounded_holds
#print axioms SecarchHook.effectBounded_invariant