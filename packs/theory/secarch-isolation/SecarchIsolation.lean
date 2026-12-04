import SecarchIsolation.Standard
import SecarchIsolation.Interface
import SecarchIsolation.Model
import SecarchIsolation.Threats
import SecarchIsolation.Theorems.Isolation
import SecarchIsolation.Companions
import SecarchIsolation.Pack

/-!
# SecarchIsolation — 隔离线定理包入口

本包在 `packs/core` 的公共语言之上定义「租户隔离」机制接口
（`Interface.lean`）、参考小模型与不变量（`Model.lean`）、默认威胁模型
（`Threats.lean`）、5 条安全性质主定理（`Theorems/Isolation.lean`）、
可满足性/区分性/必要性/非空虚性伴随定理（`Companions.lean`）以及
包清单与条目元数据（`Pack.lean`）。

验收命令（在 `packs/theory/secarch-isolation/` 下）：

```bash
export PATH="$HOME/.elan/bin:$PATH"
lake build && lake env lean Audit.lean
```
-/