<!-- expect: pass -->

# Gateway consolidation

## 先看这一页（人话版）

### 产品要做什么（需求来源）

把三个公网入口收敛成一个统一入口。来源：PRD《统一入口改造》2027 版。

### 为什么需要安全方案（一句话威胁）

老入口没人看管，攻击者可以绕进内网偷走业务数据。

### 必须满足的硬约束/红线（不过即淘汰）

| 编号 | 硬约束/红线 | 来源 |
|---|---|---|
| HC1 | 2027-03 前上线，不能停服 | 立项书 §2 |
| HC2 | 预算 ≤ 300 万，满足等保三级 | 合规评估 |

### 方案成立的前提条件（缺了会怎样）

| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
|---|---|---|---|
| A1 | 旧入口能按时下线 | 旧入口仍可绕过统一入口，方案作废 | 待验证：排期未确认 |
| A2 | 预算按 300 万封顶 | 超预算则缩范围并重评 | 假设分：成本尚未报价 |

### 各选项一句人话版

| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
|---|---|---|---|---|
| O0 现状 | 维持三个入口各自暴露 | 不投入改造资源 | 红线不过，风险继续敞口 | 淘汰：不满足硬约束 |
| O1 最小改动 | 在现有网关补策略 | 较快上线，改动较小 | 入口仍分散，旁路收不干净 | 不推荐：收敛不了旁路 |
| O2 目标架构 | 重建统一入口并默认拒绝 | 入口收敛，旁路最少 | 投入最大，交付周期最长 | ✅ 推荐：满足红线后作为目标态 |

### 推荐结论与结论强度边界

推荐目标架构（O2）：O0 过不了红线，O1 收敛不了旁路。结论强度边界：模型级推演，未实机验证。

## 1. Decision matrix

Decision question: collapse three gateways into one by 2027-03. Hard constraints: budget <= 3M, no downtime.

| Option | Security | Residual risk | Cost | Delivery | Reversibility |
|---|---|---|---|---|---|
| O0 status quo | 1 | 1 | 5 | 5 | 5 |
| O1 minimal | 3 | 3 | 4 | 4 | 4 |
| O2 target | 5 | 4 | 2 | 2 | 3 |

Recommend O2: O0 leaves 23 unowned bypasses.
Rejected O0: unowned bypasses; rejected O1: default values differ across gateways.
Flip condition: move to O1 if the budget drops below 1M or the window shrinks to 8 weeks.
Residual risk: 3 cross-tenant bypasses, accepted by the architecture owner, review 2027-06.
