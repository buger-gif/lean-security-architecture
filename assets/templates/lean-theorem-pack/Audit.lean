import ExampleTheoremPack

/-!
# 公理审计（每个定理包必带）

构建后运行：

```bash
lake env lean Audit.lean
```

期望：每条定理只依赖 `propext`、`Classical.choice`、`Quot.sound`（或更少）；
出现 `sorryAx` 说明证明未闭合，必须修掉后才能发布。

新增定理时，在下面补一行 `#print axioms <定理全名>`。`Pack.lean` 的
`entries` 中每条记录都应有对应的审计行；v1.3 还要求把 `satisfiableBy` 与
`discriminates` 指向的伴随定理一并审计——这是「元数据与 Lean 不脱节」以及
P2（非空虚/区分力）的最低成本检查。
-/

open ExampleTheoremPack.Theorems.Isolation

-- 示例层：安全性质（用全名，便于检查器把审计行与 entry 的 theoremName 对齐）
#print axioms ExampleTheoremPack.Theorems.Isolation.default_deny
#print axioms ExampleTheoremPack.Theorems.Isolation.closed_world
#print axioms ExampleTheoremPack.Theorems.Isolation.revocation_sound

-- 示例层：伴随定理（P2）
#print axioms ExampleTheoremPack.Theorems.Isolation.default_deny_satisfiable
#print axioms ExampleTheoremPack.Theorems.Isolation.lax_default_deny_fails
#print axioms ExampleTheoremPack.Theorems.Isolation.mechanism_required
#print axioms ExampleTheoremPack.Theorems.Isolation.config_required

/-!
真实包的审计清单会很长，可分组注释，例如：

```lean
-- kernel 层
#print axioms OsSec.Namespace.userns_idmap_injective
...
```
-/