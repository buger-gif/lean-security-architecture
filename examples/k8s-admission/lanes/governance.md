# k8s-admission · V5 治理线（Governance Lane）

## 1. 治理检查点（G0–G4）

| 门禁 | 检查内容 | 状态 | 证据 |
|---|---|---|---|
| G0 问题界定 | 决策简报六要素齐全；不做决定也是选项；“6/18 vs 整体安全”口径已写清 | pass | `decision-brief.md` §0–§7 |
| G1 方案比较 | ≥3 个机制不同选项且含 O0；HC1–HC4 先行；权重可追溯；敏感性分析完成 | pass | `decision-matrix.md` §1–§4 |
| G2 证明与证据 | PO 全状态；本 case 无自有 Lean，V1 结论 inconclusive；关键假设 ≥E2 不满足 → 不可声称实现级验证通过（理论档已成立） | pass（以理论档收口） | `proof-certificate.md` §8–§11、`lanes/logic.md` |
| G3 风险与代价 | 残余风险与 deficit 有 Owner/期限；回滚未演练已显式标注 | pass（带 open 项） | 证书 §12 + `meta.json.deficit` |
| G4 决策表述 | 三维度分离、用语合规、可复述；四方一致 | pass（条件性） | `decision.md` + 本节 §5 |

## 2. P1–P7 检查

| 编号 | 前置条件类别 | 当前状态 | 缺口/证据 |
|---|---|---|---|
| P1 | 组织 | 未满足 | 例外台账未建立（deficit 1） |
| P2 | 平台 | 条件满足 | 待策略对象 dry-run（E-4） |
| P3 | 身份 | 条件满足 | 待令牌配置抽查（E-4/E-6） |
| P4 | 网络 | 条件满足 | 待连通性测试（E-4） |
| P5 | 数据 | 条件满足 | 待日志留存与脱敏抽样（E-4） |
| P6 | 运维 | 未满足 | 误拒/回滚演练未执行（deficit 1） |
| P7 | 人员 | 未满足 | 手册与培训未完成 |

> 七类缺一不得上线。P1/P6/P7 未满足 → 本 case 只能 `conditional` + `go-with-controls`，不得写 `go`。

## 3. 例外台账（机制与检查）

- 台账字段：例外 ID、范围（命名空间/工作负载/字段）、理由、补偿控制、Owner、审批人（双签）、生效日期、到期日期（≤90 天）、关闭证据。
- 检查节奏：每周自动扫描到期条目；每季度全量复核；到期未关闭即视为策略违规并升级。
- 反滥用：例外只能经 GitOps 受保护分支变更；手工 `kubectl` 修改由漂移检测告警并回滚（H-7）。
- 当期状态：**台账未建立（E0）**，本条为 HC1 与 P1 的未满足项；建立后须回填 `proof-certificate.md` §2 与 `meta.json.deficit`。

## 4. 结论用语检查（禁止清单）

不得出现：

- “已证明安全”“系统安全”“绝对隔离”“零信任已实现”
- “100% 覆盖”“无风险”“可认证”“合规达标”（除非有独立合规证据并明确范围）
- 把 `claim_status = conditional` 写成“线上已验证”，或把资产库定理写成本集群证明

允许的表述模板：

> 在 `<模型边界>` 内，资产库定理 `<定理名>` 已由 Lean 机器检查（资产库构建与公理审计通过）；该结论只覆盖 6 条 modeled 向量，不覆盖 12 条 unmodeled，也不绑定本集群配置。
> 当前决策为 `go-with-controls`，决策等级 `B`，覆盖 `6/18`（来源 `coverage.py`），未建模 12 条见 `meta.coverage.out_of_scope`。

## 5. 四方一致性核对

| 项 | meta.json | proof-certificate.md | decision.md | 一致？ |
|---|---|---|---|---|
| claim_status | conditional | §13 / §0 | 三维度表 | 是 |
| decision | go-with-controls | §13 / §0 | 三维度表 | 是 |
| deficit | 3 条（台账/证据/复核） | §12 / §13 | 缺口与前置条件 | 是 |
| 内部档位（meta/证明书） | 理论档（未实机验证） | §13 / §0 | 决策建议档位（非三维度） | 是 |
| coverage | 6/18，vectors 与 out_of_scope 12 条 | §9 | 覆盖与缺口 | 是 |
| deficit | 3 条（台账/证据/复核） | §12 / §13 | 关键前置条件 | 是 |

## 6. 独立复核与利益冲突

- V1 owner：platform-security；V2 owner：platform-security（同一角色，solo 模式）。
- 是否同一人：是（`lane_mode=solo`，人类角色层面由 platform-security 兼任，无独立第三方）。
- 补偿措施：由 V5（security-architecture-review 角色）独立复核全部 PO、反例记录与用语；但该复核本身尚未签署（E-7），因此不能声称满足实现级验证 S6 的 I≥I2 非作者评审（理论档不设独立评审门槛，自证 I1 已如实披露）。
- 利益冲突声明：本 case 当前为自证（I1）；见 `review.md` §2。

## 7. 复核意见与回应

| ID | 复核意见 | 严重度 | 回应 | 状态 |
|---|---|---|---|---|
| R-1 | HC1 把“12 条 unmodeled 有承担控制台账”设为硬约束，是否过强、是否应改为加权项？ | 中 | 保持硬约束：否则无法解释为何 12 条无登记也可上线；若组织放宽，按决策矩阵 FC-1 重新决策 | open（待独立 reviewer 确认） |
| R-2 | 12 条承担控制证据仅 E0/E1，`conditional` 是否写轻了？ | 高 | 已在假设账本 H-5 与证书 §12 显式标注；保持 `conditional` + B，不得升级；证据升 E2 前不得改口径 | closed（口径已限） |
| R-3 | 回滚未演练，为何仍给 `go-with-controls`？ | 高 | 条件：P6 演练 2026-12-18 前完成；未完成则降 pilot（kill criteria 已写） | open（依赖 P6） |

> 未关闭的高严重度意见（R-3）阻止把结论升级；但不阻止 `conditional` + `go-with-controls` 这一“带条件”表述。

## 8. 复审登记

- 复审日期：2027-03-31（首次季度复审）；决策有效期至 2027-06-30 或首次审计后（以先到者为准）。
- 触发条件：模型/清单版本或哈希变化；H-1/H-2 被证否；P1/P6 未按期完成；生产出现新的逃逸事件；例外台账到期未关闭数 >0。
- 复审责任人：platform-security（case owner）；独立复核 security-architecture-review。
- 复审时重跑：`python3 scripts/coverage.py --check`、`python3 scripts/check_case.py --case examples/k8s-admission`；若资产库模型变更，另行重跑资产库构建与公理审计（资产库证据，不计入本 case）。

## 9. 完成标志

- [x] G0–G4 均有状态与证据
- [x] 用语检查通过（扫描本 case 全文）
- [ ] 高严重度复核意见全部关闭（R-3 依赖 P6）
- [x] 四方一致
- [x] 复审已登记
