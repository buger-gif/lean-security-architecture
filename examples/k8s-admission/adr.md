# k8s-admission · 架构决策记录（ADR）

- 状态：`proposed`（候选：proposed / accepted / rejected / superseded）
- 日期：2026-12-04
- 决策人（角色）：platform-security
- 关联：`decision-brief.md`、`decision-matrix.md`、`proof-certificate.md`

## 背景与问题

平台已提交 strict 准入草案，但只覆盖 18 条容器逃逸向量清单中的 6 条可判定字段；其余 12 条未建模向量没有登记承担控制，例外与豁免仍是手工评审。Q4 变更冻结在 2026-12-18，需要在冻结前决定是否按草案上线、以及未建模部分如何兜底（详见 `decision-brief.md` §0）。

## 决策

我们决定采用 **O2：准入拒绝 6 条 modeled 向量 + 运行期不变量校验 + 12 条未建模向量的承担控制登记 + 例外台账**，并在 2026-12-18 前完成 staging 误拒演练与台账建立后生效。

同时明确：

- `claim_status`：`conditional`（仅就“清单口径 + 模型边界内，strict 策略拒绝 6 条 modeled 向量”而言；12 条 unmodeled 不在模型内）
- `decision`：`go-with-controls`
- `decision_grade`：`A`（理论最高档，未实机验证）
- 覆盖：`6/18`（来源 `python3 scripts/coverage.py --case examples/k8s-admission`）

## 后果（Consequences）

### 正向

- 6 条 modeled 逃逸配置在生产被强制拒绝，且拒绝事件可审计；对应资产库模型命题 `strict_blocks_all_modeled_vectors` / `strict_no_escape`（资产库定理，不绑定本集群配置）。
- 12 条 unmodeled 向量首次有 Owner、承担控制与到期复审，不再处于“无登记”状态。
- 例外通道被台账化、双签化、有到期日，避免“豁免黑洞”。

### 负向

- 研发发布路径多一步校验，平台模板覆盖不足时会产生误拒或额外沟通成本。
- 运行期检测与审计规则增加运维负担（≤1 人日/月，估算）。
- 12 条承担控制证据当前仅 E0/E1，结论必须保持 conditional，不能升为 S 档（A 档已成立：理论最高档，未实机验证）。

### 需要随之建立的前置条件

| 编号 | 前置条件 | Owner | 验证方式 | 缺失后果 |
|---|---|---|---|---|
| P1 | 例外台账：条目含 Owner、到期日（≤90 天）、补偿控制、双签人 | platform-security | 台账登记表 + 首轮审批样例 | HC1 不满足，不得上线 |
| P2 | 集群版本支持 ValidatingAdmissionPolicy 且准入链可用 | platform-security | 版本检查 + 策略对象 dry-run | 策略不生效，6 条 modeled 无强制点 |
| P3 | 例外申请者身份与 SA 令牌策略可审计 | identity-security | 审计日志抽样 | 无法定位豁免滥用，RR-3 升级 |
| P4 | apiserver 到准入 Webhook/VAP 的连通性与证书 | network-security | 连通性测试 | fail-close 造成发布中断 |
| P5 | 审计日志留存 ≥180 天、敏感字段脱敏 | platform-security | 日志抽样与留存检查 | 事后无法复盘逃逸尝试 |
| P6 | staging 误拒演练 + 回滚演练 | sre-runtime | 演练记录 + 回滚单 | HC2 不满足，O2 降 pilot |
| P7 | 策略手册与例外流程培训 | platform-security | 培训记录 + 手册评审 | 团队绕过流程手工变更 |

## 备选方案与否决理由

| 方案 | 否决理由 | 在什么条件下应重新考虑 |
|---|---|---|
| O0（维持现状） | HC1 不满足：无强制拒绝，12 条 unmodeled 无登记；风险随时间累积 | 若组织决定接受当前暴露并登记风险所有者，且不再声称控制 6 条 modeled，可回到 O0 作为临时基线 |
| O1（准入只加严 6 条） | HC1/HC2/HC4 不满足：12 条无承担控制台账、无例外流程与误拒演练、未建模向量未登记；加权评分在成本权重上调时虽可能反超，但门槛先行淘汰 | 若 HC1 被组织放宽，或 O2 成本估算超过 15 人日（FC-2），可转 O1 作为 pilot |
| O2（选中） | — | 若 P1/P6 在 2026-12-18 前未完成，或发现绕过准入链路径（FC-3），降 pilot 或暂停 |

## 风险与复审

- 残余风险：RR-1 准入链被绕过；RR-2 12 条承担控制证据不足；RR-3 例外台账腐化；RR-4 strict 策略误伤平台组件（详见 `proof-certificate.md` §12，不写“风险可控”）。
- 复审日期：2027-03-31（首次季度复审）；决策有效期至 2027-06-30 或首次审计后（以先到者为准）。
- 触发提前复审的条件：清单版本或 SHA-256 变化、`A-ADMISSION-ENFORCED` 被证否、P1/P6 未按期完成、生产出现新的逃逸事件、资产库模型或策略语义变更。

## 变更记录

| 日期 | 变更 | 变更人（角色） |
|---|---|---|
| 2026-12-04 | 初版：O2 候选，go-with-controls / conditional / A | platform-security |
