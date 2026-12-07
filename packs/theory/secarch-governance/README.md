# secarch-governance —— 治理型损失有界与可撤销理论包

`secarch-governance` 用 Lean 4 建模治理型保证：当安全目标不再是「无权限者被
拒绝」，而是「已获授权的动作在累计意义上仍有界、且可撤销」时，需要哪些前提、
能证到什么。它证明：**机制正确 + 配置匹配 + 威胁模型覆盖** 三前提下，攻击
闭包内所有可达状态的累计损失不超过累计上限，且可经有限次撤销回到初始零状态。

注意它**不证明**「滥用不会发生」「用户不会被骗」：这些是失败类 F2/F3/F4 的
治理目标，模型只覆盖其中可证的部分（损失有界、可撤销），其余在 §4 排除。

| 项 | 值 |
|---|---|
| 包 id | `secarch-governance` |
| Lean 包名 / 命名空间 | `SecarchGovernance` |
| 版本 | `0.1.0` |
| 许可 | MIT |
| 格式版本 | 定理包格式 v1.3（`SecarchCore.formatVersion = "1.3"`） |
| 评审日期 | 2026-12-07 |
| 依赖 | `SecarchCore`（`packs/core`），Lean 4.36.0，**不依赖 Mathlib** |
| 入口 | `SecarchGovernance.lean`；公理审计入口 `Audit.lean` |
| 条目数 | 1（`governance.bounded-reversible`） |

## 1 范围（证明了什么）

| # | 条目 id | 定理（`SecarchGovernance.*`） | 结论 |
|---|---|---|---|
| 1 | `governance.bounded-reversible` | `bounded_reversible` | 机制正确、配置匹配、威胁模型覆盖 ⇒ 攻击闭包内所有可达状态累计损失 ≤ `totalCap` 且可撤销回零 |

支撑定理：

| 定理 | 作用 |
|---|---|
| `governed_invariant` | 治理型不变式 `Governed` 是迁移系统的归纳不变式 |
| `governed_step` | 限额门给出有界；撤销登记把「已撤销一步」接回撤销序列 |
| `bounded_reversible_satisfiable` | 非空虚见证：成本 5、单次限额 10、累计限额 100 的可达状态 |
| `bounded_discriminates` | 区分力：去掉累计上限门后，101 > 100，损失有界不成立 |
| `restorable_discriminates` | 区分力：undo 为空操作时，任何步数都回不到零状态 |
| `refMechanismCorrect` / `refConfigMatches` | 机制必要性与配置必要性（参考实现见证） |

## 2 建模（`Interface.lean` / `Model.lean`）

* `Action{cost : Nat, reversible : Bool}`：一次被治理的动作，单次最坏损失 +
  是否登记了撤销/补偿路径。
* `Config{perActionCap, totalCap}`：单次上限与窗口累计上限。
* `State{spent, history}`：已累计损失 + 动作损失登记表（撤销回放用）。
* `Mechanism{init, step, undo}`：初始谓词、受控迁移、撤销算子。
* `MechanismCorrect`：初态零损失；每个迁移可撤销、单次不超限、累计不超限、
  状态按登记表推进；撤销精确恢复前一状态。
* `ConfigMatches`：`perActionCap ≤ totalCap`（限额自洽）。
* `LossBounded` / `Restorable` / `Governed`：损失有界、可撤销、二者合取。
* 迭代算子 `iterate` 由本包自带（Lean 4 核心不含 `Function.iterate`）。

参考实现 `refMechanism`（限额 10/100）证明前提可满足；`ungovernedStep` 与
`nonUndoableMechanism` 分别给出两条区分反例。

## 3 前提与 TCB

* `A-MECH-governance`（mechanism）：现实治理机制的行为落在抽象机制内
  （限额门、撤销登记、状态推进），由适配器/实现证据承担。
* `A-CFG-governance`（config）：配置快照满足 `cap_le_total`，限额数值来自策略
  配置而非模型内常量。
* `A-TM-governance`（hypothesis）：攻击者能在机制允许的动作内反复动作（授权内
  滥用、误操作），但不能让机制接受超限或不可撤销的动作。

TCB：Lean 4 内核与观测模型。**不建模**金额/条数等损失口径的计量正确性、
计费系统、审计台账字段与时钟；这些属包外 TCB 与适配器。

## 4 不覆盖（excludes）

* 治理有效性的组织面：规则执行、审核排班、封禁申诉、保险与赔付；
* 损失计量与观测的正确性（成本口径、台账字段、计费系统）；
* 已发生的不可逆外部副作用（已发出的通知、资金、对外提交）：`undo` 只回退
  模型状态，不能撤回真实世界动作；
* 机制正确性本身（A-MECH-governance 由适配器/实现证据承担）；
* 欺诈与钓鱼的欺骗性授权（失败类 F3）：密码学与限额都不证明用户意图真实。

## 5 构建与审计

```bash
cd packs/theory/secarch-governance
export PATH="$HOME/.elan/bin:$PATH"
lake build
lake env lean Audit.lean
python3 ../../scripts/check_packs.py --pack packs/theory/secarch-governance
```

## 6 引用

引用串：`secarch-governance@0.1.0#governance.bounded-reversible`。本包是**候选
理论包**，尚未达到「≥2 个适配器消费」的发布门槛，对外引用须等包 tag 与消费者
登记。

公开参考：NIST SP 800-53 Rev.5 AC-6（最小权限）、CP-10（恢复与重建）、SI-4
（系统监视）；ISO/IEC 27001:2022 A.8.16（监视活动）；OWASP Top 10 A01（授权内
滥用）；NIST SP 800-160 Vol.2（可信系统设计）。
