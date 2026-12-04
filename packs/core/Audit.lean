import SecarchCore

#print axioms SecarchCore.applicable_and
#print axioms SecarchCore.noGo_of_mem

/-!
# SecarchCore Audit

逐条 `#print axioms`，检查公理使用是否在白名单内（propext / Classical.choice / Quot.sound）。
本文件由 `scripts/gen_axiom_audit.py --dir packs/core` 生成；手写版先保证 CI 可跑。
-/

#print axioms SecarchCore.reachable_init
#print axioms SecarchCore.reachable_step
#print axioms SecarchCore.invariant_of_init_and_step
#print axioms SecarchCore.invariant_elim
#print axioms SecarchCore.captured_of_mem
#print axioms SecarchCore.attacks_preserve_invariant
#print axioms SecarchCore.nonvacuous_of_init
#print axioms SecarchCore.invariant_rule_satisfiable
#print axioms SecarchCore.invariant_without_init_fails
#print axioms SecarchCore.threat_closure_satisfiable