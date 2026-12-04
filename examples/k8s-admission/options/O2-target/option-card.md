# k8s-admission · O2 目标架构（Target Architecture）选项卡

## 1. 机制（做什么）

准入拒绝 6 条 modeled + 运行期不变量校验 + 12 条未建模向量的承担控制登记 + 例外台账。

相对 O1 的增量：

1. 准入层（C1/C2）：ValidatingAdmissionPolicy strict 拒绝 6 条 modeled 字段，`Deny` + fail-closed；策略对象由 GitOps 单一来源下发。
2. 运行期不变量（C7）：周期性 Job/审计规则核对“运行中 Pod 的 securityContext 与策略一致”“节点运行时基线未漂移”，发现漂移告警并按台账处置；不把运行时 agent 作为唯一阻断点。
3. 12 条承担控制登记：逐条指定 Owner、控制点、证据等级与复审日期（见 `decision.md` 补偿控制表与 `threat-model.md` §7）。
4. 例外台账（C10）：命名空间白名单、豁免条目均需 Owner、到期日（≤90 天）、补偿控制与双签；到期自动告警并升级。
5. 审计：准入决策事件与台账变更进入既有审计管道，留存 ≥180 天。

## 2. 收益

- 覆盖向量：6 条 modeled 强制拒绝（k8s-001 至 k8s-006），与资产库 `strict_blocks_all_modeled_vectors` 对应（资产库定理，仅清单口径）。
- 关闭的滥用路径：U1（声明式逃逸配置）被准入拒绝；U2（豁免旁路）被台账+双签+到期收敛；U5（SA 令牌默认挂载）由身份侧承担控制部分收敛。
- 长期收益：统一策略入口、可审计例外、可演进清单；12 条 unmodeled 首次有 Owner 与证据等级，后续可逐条升级到模型内。

## 3. 成本

| 项 | 量级 | 说明 |
|---|---|---|
| 工程 | 8–10 人日（估算） | 策略 2 + 审计/运行期规则 2 + 台账流程 2 + staging 演练 2–4 |
| 运行延迟 | 目标 P99 增量 ≤50ms（待压测，非实测） | 策略求值本地，无外部调用；数值以 staging 压测为准 |
| 运维 | ≤1 人日/月（估算） | 台账复核 + 告警处置 + 季度复审 |
| 迁移 | 存量特权/宿主配置工作负载需改造或进台账 | 需盘点，量级待 E-4 采集 |
| 回退 | 中 | 需同时回退策略、运行期规则与台账（type2） |

## 4. 前置条件

| 前置条件 | Owner | 验证方式 | 缺失后果 |
|---|---|---|---|
| 例外台账建立（双签/到期/补偿控制） | platform-security | 台账 + 首轮审批样例 | HC1 不满足，不得上线 |
| staging 误拒与回滚演练 | sre-runtime | 演练记录 + 回滚单 | HC2 不满足，降 pilot |
| fail-closed 配置与故障演练 | platform-security | 配置审计 + 断网演练 | 失败开放，逃逸 Pod 可创建 |
| 12 条承担控制存在且 Owner 接受 | sre-runtime 等 | 逐条盘点（E-8 至 E-12） | PO-2 失效，`claim_status` 只能 unknown |
| 审计留存 ≥180 天与脱敏 | platform-security | 日志抽样 | 无法复盘 |
| 手册与培训 | platform-security | 培训记录 | 团队绕过流程 |

## 5. 证据

- 模型内：资产库 `strict_blocks_all_modeled_vectors`、`strict_no_escape`、`strict_witness`、`lax_admits_escape`、`policies_distinguishable`（参考，仅 6 条 modeled；不绑定本集群）。
- 模型外：staging 注入 6 条 modeled（全拒）+ 12 条 unmodeled 承接验证（计划 E-4 至 E-12，当前 E0/E1）；台账首轮审批样例（E-5）。
- 失败模式证据：fail-closed 断网演练（计划 E-4，当前 E0）。

## 6. 残余风险

| 风险 | 严重度 | 缓解 |
|---|---|---|
| 准入链被绕过（静态 Pod/启动参数/直写 etcd） | 高 | H-1 假设 + 巡检 + 审计告警；失效即暂停上线（RR-1） |
| 12 条承担控制证据停在 E0/E1 | 高 | 逐条升 E2（E-8 至 E-12），未达标不得升级结论（RR-2） |
| 例外台账腐化/过期例外堆积 | 中 | 到期自动告警 + 季度全量复核 + 双签（RR-3） |
| 策略误伤平台关键组件（可用性） | 中 | staging 演练 + 台账化命名空间例外 + 回滚（RR-4） |
| 新控制点自身成为单点（fail-close） | 中 | 准入组件高可用 + 回滚到 Warn + 超时策略（P4） |

## 7. Kill criterion（可证伪）

若任一条件出现，O2 的“可运营”前提失效并降 `pilot`：① 例外台账上线后 90 天内到期未关闭条目 >20 条，或单条过期 >30 天；② staging fail-close 演练中关键平台组件被误拒且 48 小时内无法通过台账例外与回滚修正。两条均可用台账统计与演练记录直接证伪。

## 8. 结论

- 适合作为：`go-with-controls`（条件性采纳）。
- 最低上线条件：P1（台账）、P6（误拒/回滚演练）、P7（手册培训）在 2026-12-18 前完成；fail-closed 演练通过；12 条承担控制登记齐全。
- 与 O1 的分界：若组织不接受 12 条承担控制台账（HC1 放宽）或估算超过 15 人日，退回 O1 pilot。
- 对应 `meta.json` 中的 decision：`go-with-controls`。
