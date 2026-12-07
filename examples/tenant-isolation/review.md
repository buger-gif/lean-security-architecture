# 评审记录：多租户对象存储前缀隔离

> 本文是 [proof-certificate.md](proof-certificate.md) 的评审记录，按 [review-checklist](../../references/review-checklist.md) 的 G0–G4 逐项勾选。评审者非作者，但仍属**同组评审**（solo 模式，独立性 I0），见 §2。

## 1. 元信息

| 条目 | 内容 |
|---|---|
| 案例 | `examples/tenant-isolation`（type=security，reversibility=type1，entry=I1，route=R1） |
| lane_mode | **solo**：单一 agent 独立完成设计与自审，不冒充并行独立复核；独立性等级 I0 |
| 评审者 | 安全架构评审角色（非本次设计作者） |
| 评审日期 | 2026-12-04 |
| 结论 | claim_status=conditional / decision=go-with-controls / deficit=3 项未关闭；内部台账为理论最高档 |
| 评审范围 | 18 个契约文件 + lean/ 证明入口；不含真实环境与组织数据 |

## 2. 利益冲突（COI）

| 条目 | 说明 |
|---|---|
| 评审者与作者关系 | 同一团队、同一 agent 会话流水线，非独立第三方 |
| 已识别 COI | 评审者参与方案初稿讨论，存在确认偏误风险 |
| 处置 | 结论按理论档（理论最高档）收口——理论档不设独立评审门槛（自证允许但须如实披露 I0 与 COI）；I≥I2 非作者评审由 governance lane 在 2027-03-04 前安排，以满足实现级验证 S6（meta deficit 已登记） |
| 未解决项 | 本轮无 I≥I2 独立评审，故不满足实现级验证 S6 的 I≥I2 非作者评审要求；理论档不设独立评审门槛（solo 自证已如实披露 I0 与 COI），该项不构成理论档阻断 |

## 3. 检查表

### 3.1 G0 — 问题定义与选项

- [x] 决策问题可被回答（边界、前置条件、证据缺口已写明）
- [x] 选项含 O0 不行动基线，且非稻草人（给出了类型/成本与保留判据）
- [x] 允许/禁止表述已列出，未把条件结论外推为系统安全保证
- [x] 结论与证据匹配（停在理论档，无升实现级验证的表述）
- [x] 与仓库规范一致：结论三维度、结论卡、14 节结构

### 3.2 G1 — 模型与主张匹配

- [x] §3 设计图有信任边界与编号数据流（B1–B4、D1–D6），组件编号 C1–C6
- [x] §3.4 图元素 → 模型 → 定理/PO → 证据 对应表齐全
- [x] PO-1 至 PO-4 与 references/examples.md 示例 A 一致
- [x] 模型边界如实声明：不含前缀语法、后端语义、读返回内容、错误码、存在性、大小、时序、侧信道
- [x] 假设账本 10 列齐全（含依赖等级/独立性）；三项关键假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 证据仅 E1：达到理论档门槛（关键假设 ≥E1）、未达实现级验证门槛（关键假设 ≥E2 且至少一项 I≥I2），均登记 owner/证据/有效期
- [x] 未引用历史上已废弃的提案名（见 references/examples.md 历史说明，仓库资产中不存在该定理名）

### 3.3 G2 — 证据质量

- [x] 公理审计：仅 `propext` / `Classical.choice` / `Quot.sound`，无 `sorryAx`
- [x] 定理名可检索：本入口引用并 `#print axioms` 的 16 条全部存在于 `assets/lean/Contract.lean`（共 41 条）
- [x] 证明入口可复跑：`lake build` exit 0（2026-12-04，6 jobs）
- [x] 覆盖状态如实：modeled=0 / total=0 / vectors=null，标注"未测量"，未冒充覆盖率
- [x] 未把 Kubernetes 示例的 6/18 覆盖数字挪用至本 case
- [x] 证据等级：E2（模型内可复跑）、E1（三项关键假设，理论档门槛已满足）、E0/pending（后端、运行时）
- [ ] 是否存在实现级验证所需的 E2 关键假设？（**否**：A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 证据仅 E1，按规则只能停在理论档；关键假设缺 E2/I≥I2 时不得声称实现级验证通过 → S5 未满足）
- [ ] 覆盖测量是否可复核？（**否**，未测量 → deficit 1，S4 未满足）

### 3.4 G3 — 独立性与交付

- [x] lane 结论齐全：V1 logic（通过）、V2 attack（通过，4 类反例闭合 + 1 类模型外登记）、V3 evidence（理论档判据）、V4 ops（附条件）、V5 governance（理论档）
- [x] `meta.json` 与证明书、decision、lane 结论四方一致（见 §3.4）
- [x] review 记录了 lane_mode=solo 与 I0，未冒充独立并行
- [x] 批判性 lane（attack）有实质反例尝试：EX-1 至 EX-5，含模型外未闭合项

### 3.5 G4 — 结论卡与文件齐全

- [x] 结论卡一页内仅含 claim_status / decision / deficit 三维、证明什么/不证明什么、覆盖与边界
- [x] 14 节齐全，§3.1–3.4（§3.5 按需）与 §8.0–8.7 子节存在
- [x] 结论卡含定理速览 ≤5 条（含"不证明什么"与公理审计）
- [x] 残余风险每条含 owner、触发条件、复审日期
- [x] 三种结论表述（claim_status / decision / deficit）在 meta / proof-certificate / decision / review 一致
- [x] G4-Q4：主要失败类 F1 主导、A2/A3 触发 F2/F4；限损（拒绝+日审）、归因（配置双人复核）、救济（无赔付）与接受人见证书 §13
- [x] ⑬–⑱：不适用（迁移），见 references/review-checklist.md 迁移注记
- [x] `python3 scripts/check_case.py --case examples/tenant-isolation --lean` 通过；`./scripts/check.sh --case examples/tenant-isolation` 通过

## 4. 评审发现

| ID | 级别 | 发现 | 处置 | owner |
|---|---|---|---|---|
| RV-1 | 阻断实现级验证 | 三项关键假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 仅 E1，达理论档门槛、未达实现级验证门槛（≥E2 + I≥I2） | 保持理论档；补证前不得声称实现级验证通过 | platform-security |
| RV-2 | 阻断实现级验证 | 威胁向量覆盖未测量（0/0/null） | deficit 登记；建清单后回填，不得估算；S4 未满足 | architecture |
| RV-3 | 阻断实现级验证 | 无 I≥I2 非作者评审（solo I0） | 2027-03-04 前安排独立复核；S6 未满足 | governance |
| RV-4 | 需跟踪 | 后端隔离/参数语义模型外，仅 E0 | RR-1 跟踪；后端复核与渗透待采 | storage-platform |
| RV-5 | 需跟踪 | 读返回内容/错误码/侧信道未模型化 | RR-3 跟踪；专项分析待建 | security |

**无模型内阻断发现**：PO-1 至 PO-4 的推理与公理审计未发现问题；RV-1..RV-3 均为"距 S"类缺口，已在结论中如实体现，不影响理论档（理论最高档）成立。

## 5. 复核命令与结果

| 命令 | 退出码 | 结果摘要 |
|---|---|---|
| `python3 scripts/check_case.py --case examples/tenant-isolation --lean` | 0 | 22 文件齐全、schema、结论卡、14 节、lakefile、lake build 全 PASS |
| `cd examples/tenant-isolation/lean && lake build` | 0 | Build completed successfully（6 jobs） |
| `python3 scripts/coverage.py --check` | 0 | 0 measured / 2 unmeasured（本 case 记为未测量，跳过而非通过） |
| `./scripts/check.sh --case examples/tenant-isolation` | 0 | check_case 通过 |
| `python3 scripts/validate_skill.py` | 0 | OK：链接、相对路径、占位符、敏感信息检查通过 |

## 6. 结论

- **内部台账：理论最高档（conditional / go-with-controls）**。模型内命题已机器检查且公理化审计干净；模型外三项关键假设仅 E1（达理论档门槛、未达实现级验证门槛）、覆盖未测量、独立性 I0，均不满足实现级验证要求。
- **距实现级验证未满足 7 项**：S1 真值仍 conditional、S4 覆盖未测量、S5 关键假设仅 E1 且无 I≥I2、S6 无 I≥I2 非作者评审、S7 前置条件证据未采集、S8 无实现级验证、S9 决策仍 go-with-controls（见 proof-certificate §13.1）。任何一项未闭环都不能声称实现级验证通过。
- **允许的表述**："在模型 M 与关键假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 下，跨租户写/读/删不可达已机器检查（理论最高档，未实机验证）"。
- **禁止的表述**：任何把结论外推为真实系统整体安全保证、合规认证或生产可用依据的说法；不得声称"已实机验证""已证明安全"；不得用"覆盖率 100%"等未测量的说辞替代如实说明。
- **复审**：2027-06-04 到期复审；PEP/映射/身份/后端变更触发即时复审（见 proof-certificate §14）。
