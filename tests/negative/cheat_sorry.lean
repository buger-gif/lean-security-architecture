/-
负例（不要放进 `assets/lean/`）：定理体使用 `sorry` 收尾。

期望行为：把本文件复制进临时仓库的 `assets/lean/` 后，
`./scripts/check.sh` 与 `python3 scripts/gen_axiom_audit.py --check` 都必须失败：
静态扫描命中 `sorry`；`#print axioms` 会显示 `sorryAx`，说明证明未闭合。
-/

theorem cheat_sorry_theorem : 1 = 2 := by
  sorry

#print axioms cheat_sorry_theorem
