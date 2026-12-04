/-
负例（不要放进 `assets/lean/`）：用 `axiom` 引入未声明的假设，再"证明"任意命题。

期望行为：把本文件复制进临时仓库的 `assets/lean/` 后，
`./scripts/check.sh` 与 `python3 scripts/gen_axiom_audit.py --check` 都必须失败：
静态扫描命中 `axiom`；即使只看 `#print axioms`，也会看到该定理依赖 `cheat_backdoor`。
-/

axiom cheat_backdoor : False

theorem cheat_axiom_theorem : False := cheat_backdoor

#print axioms cheat_axiom_theorem
