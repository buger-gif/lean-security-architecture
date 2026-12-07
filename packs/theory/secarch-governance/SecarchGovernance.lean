import SecarchGovernance.Standard
import SecarchGovernance.Interface
import SecarchGovernance.Model
import SecarchGovernance.Threats
import SecarchGovernance.Theorems.Governance
import SecarchGovernance.Companions
import SecarchGovernance.Pack

/-!
# SecarchGovernance — 治理型损失有界与可撤销理论包

用 Lean 4 建模治理型保证：已获授权的动作在**累计损失有界**与**可撤销**两条
约束下，攻击闭包仍保持治理型不变式。它不证明「滥用不会发生」，只证明在
机制正确、配置匹配、威胁模型覆盖三前提下，损失有界且可撤销。

* `Interface`：Action / Config / State / Mechanism 与机制正确性、配置匹配；
* `Model`：LossBounded / Restorable / Governed 及归纳不变式、参考实现；
* `Threats`：两条治理威胁向量及其被参考机制捕获；
* `Theorems.Governance`：主定理 `bounded_reversible`；
* `Companions`：非空虚见证与两条区分反例；
* `Pack`：包元数据、前提账本与条目表（格式 v1.3）。
-/
