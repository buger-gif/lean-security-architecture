import SecarchIsolation

/-!
# SecarchIsolation Audit

公理审计：逐条 `#check` 锁住陈述（含 `Pack.lean` 中每个 `theoremName`
与全部伴随定理），再逐条 `#print axioms` 检查公理使用。

规则（`packs/SPEC.md` §11）：只允许 `propext` / `Classical.choice` /
`Quot.sound`，或「不依赖任何公理」。本包全部定理均为零公理或仅
`propext`——没有未完成证明，也没有自定义公理。

本文件与 `Pack.lean` 的 `theoremName` / `satisfiableBy` / `discriminates`
一一对应，可被 `packs/scripts/check_packs.py` 静态复核。
-/

/-! ## 1. 条目定理（`Pack.lean` 的 5 个 `theoremName`） -/

#check SecarchIsolation.no_cross_read
#check SecarchIsolation.no_cross_write
#check SecarchIsolation.noninterference_trace
#check SecarchIsolation.shared_surface_controlled
#check SecarchIsolation.resource_bounded

/-! ## 2. 接口契约与参考模型（前提可满足性的证据） -/

#check SecarchIsolation.refMechanismCorrect
#check SecarchIsolation.refConfigMatches
#check SecarchIsolation.defaultThreats_covered

/-! ## 3. 伴随定理：satisfiableBy（每条 entry 一个非空 witness） -/

#check SecarchIsolation.satisfiable_no_cross_read
#check SecarchIsolation.satisfiable_no_cross_write
#check SecarchIsolation.satisfiable_noninterference_trace
#check SecarchIsolation.satisfiable_shared_surface_controlled
#check SecarchIsolation.satisfiable_resource_bounded

/-! ## 4. 伴随定理：discriminates（每条 entry 一个反例） -/

#check SecarchIsolation.discriminates_no_cross_read
#check SecarchIsolation.discriminates_no_cross_write
#check SecarchIsolation.discriminates_noninterference_trace
#check SecarchIsolation.discriminates_shared_surface_controlled
#check SecarchIsolation.discriminates_resource_bounded

/-! ## 5. 伴随定理：必要性（mechanism / config）与非空虚性 -/

#check SecarchIsolation.mechanism_necessity
#check SecarchIsolation.config_necessity
#check SecarchIsolation.config_necessity_write
#check SecarchIsolation.nonvacuity

/-! ## 6. 区分反例所依赖的「放松后前提失败」引理 -/

#check SecarchIsolation.refMechanismCorrect_bad
#check SecarchIsolation.badTenantConfig_not_matches
#check SecarchIsolation.permissiveMechanism_not_correct
#check SecarchIsolation.broadcastMechanism_not_correct

/-! ## 7. 包清单可引用 -/

#check SecarchIsolation.pack
#check SecarchIsolation.entries

/-! ## 8. 公理审计：条目定理 -/

#print axioms SecarchIsolation.no_cross_read
#print axioms SecarchIsolation.no_cross_write
#print axioms SecarchIsolation.noninterference_trace
#print axioms SecarchIsolation.shared_surface_controlled
#print axioms SecarchIsolation.resource_bounded

/-! ## 9. 公理审计：参考模型与接口 -/

#print axioms SecarchIsolation.refMechanismCorrect
#print axioms SecarchIsolation.refConfigMatches
#print axioms SecarchIsolation.defaultThreats_covered

/-! ## 10. 公理审计：satisfiableBy -/

#print axioms SecarchIsolation.satisfiable_no_cross_read
#print axioms SecarchIsolation.satisfiable_no_cross_write
#print axioms SecarchIsolation.satisfiable_noninterference_trace
#print axioms SecarchIsolation.satisfiable_shared_surface_controlled
#print axioms SecarchIsolation.satisfiable_resource_bounded

/-! ## 11. 公理审计：discriminates -/

#print axioms SecarchIsolation.discriminates_no_cross_read
#print axioms SecarchIsolation.discriminates_no_cross_write
#print axioms SecarchIsolation.discriminates_noninterference_trace
#print axioms SecarchIsolation.discriminates_shared_surface_controlled
#print axioms SecarchIsolation.discriminates_resource_bounded

/-! ## 12. 公理审计：necessity / nonvacuity -/

#print axioms SecarchIsolation.mechanism_necessity
#print axioms SecarchIsolation.config_necessity
#print axioms SecarchIsolation.config_necessity_write
#print axioms SecarchIsolation.nonvacuity

/-! ## 13. 公理审计：放松引理 -/

#print axioms SecarchIsolation.refMechanismCorrect_bad
#print axioms SecarchIsolation.badTenantConfig_not_matches
#print axioms SecarchIsolation.permissiveMechanism_not_correct
#print axioms SecarchIsolation.broadcastMechanism_not_correct