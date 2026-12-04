# V5 治理 lane：评审关口、独立性与用语

> **结论先行**：**有条件通过（G0–G4，条件性）**。五道关口均无阻断性缺陷，但三项条件未闭合：覆盖未测量、A-COMPLETE-MEDIATION 仅 E1、solo 执行（I0）未获 I≥I2 独立复核。据此等级为 **A 档（理论最高档，未实机验证）**；本 lane 负责防止结论被上推为 S 档或被外推为"系统安全已获保证"。

## 1. 关口勾选

| 关口 | 含义 | 结果 | 备注 |
|---|---|---|---|
| G0 问题与证据对齐 | 问题、选项、证据三者一致 | 通过 | 三个选项卡与磁盘一致，meta.options 排序一致 |
| G1 模型与使命匹配 | 模型覆盖主张所需语义 | 有条件通过 | 模型覆盖租户一致性判定；读内容/后端/侧信道在边界外 |
| G2 证据质量 | 证据等级与结论等级匹配 | 有条件通过 | 三项关键假设仅 E1（达 A 档门槛、未达 S 档门槛）、覆盖未测量 → 不可升 S |
| G3 独立性与利益冲突 | 非作者复核、无未披露利益 | 有条件通过 | solo，I0；自审已声明，未冒充独立复核 |
| G4 结论卡与文件齐全 | 22 文件、14 节、结论卡、四方一致 | 通过 | 见 [review.md](../review.md) |

## 2. 独立性与执行模式

- `lane_mode=solo`（见 [meta.json](../meta.json)）：V1–V5 由同一执行者完成，独立性 **I0**。**不冒充**独立并行 lane，也不声称五条 lane 相互独立验证。
- 结论等级 A 档不设独立评审门槛（solo + 自证允许，但须如实披露 I0 与 COI）；升 S 需要至少一项由 I≥I2 非作者评审（见 method 的独立性分级）。
- 利益冲突：本示例为公开脱敏案例，无组织内数据与真实配置；采用者须替换为自身证据。未披露的利益冲突：无。

## 3. 用语检查

- **允许**："在模型 M 与关键假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 下，跨租户写/读不可达已机器检查（结论 A 档，理论最高档，未实机验证）"。
- **禁止**：把模型内结论外推为真实系统安全、合规认证、生产可用；用覆盖率百分比替代未测量的如实说明；把假设写成已验证事实。
- 本 case 全部文件不使用结论性外推表述；`claim_status=conditional`、`decision=go-with-controls`、`decision_grade=A` 三处一致。

## 4. 四方一致性核对

| 载体 | 主张 | 决策 | 等级 | 覆盖 |
|---|---|---|---|---|
| meta.json | conditional | go-with-controls | B | 0/0，null（未测量） |
| 证明书结论卡 | conditional | go-with-controls | B | 未测量，不渲染百分比 |
| decision.md | conditional | go-with-controls | B | 未测量 |
| review.md | conditional 通过 | 采用 O1 + 控制项 | B | 未测量 |

## 5. 复核意见

**有条件通过**：允许以 A 档、go-with-controls 推进；三项 deficit 必须在 2027-06-04 前关闭，kill 判据命中即降级 pilot 并重开。若后续将覆盖回填为实测数据，须同步更新 meta、证明书 §9、本 lane 与 review.md，不得只改一处。

## 6. 复审

复审日期 **2027-06-04**；触发条件：架构入口变更、映射方案变更、身份来源变更、后端越权事件、权重情景翻转、独立复核推翻结论。复审时重跑 `python3 scripts/check_case.py --case examples/tenant-isolation --lean` 与 Lean 构建。
