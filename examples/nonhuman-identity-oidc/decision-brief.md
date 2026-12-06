# 非人身份 OIDC 工作负载信任评审 · 决策简报（Decision Brief）

## 1 一句话决策问题

我们是否应当把 CI/CD 部署凭证从「长寿命 AK + 手工轮换」迁移到「OIDC 短期凭证 + 精确 sub 绑定 + 使用时刻查吊销」，以把 fork PR 与 token 泄露的可利用窗口压到可接受范围？

## 2 七要素

| 要素 | 内容 |
|---|---|
| 决策对象 | `acme/app` 发布流水线的 2 个生产角色（云 `role/prod-deploy`、部署平台 `prod-deployer`）与 128 条信任策略 |
| 为什么现在 | 长寿命 AK 泄露窗口 90 天；审计估计 128 条策略中 96 条 sub 通配（E0，未回读，D-01），旧仓库通配策略会放行 fork PR 的 pull_request sub（反例定理 PO-09） |
| 选项 | O0 维持长寿命 AK；O1 OIDC + 精确 sub + 15 分钟 TTL；O2 再加使用时刻查吊销 + 季度策略回读（见 [decision-matrix.md](decision-matrix.md)） |
| 建议 | O2，带控制采用（go-with-controls），claim_status = conditional |
| 保证模式 | L2 模型检查：22 条定理覆盖真实 sub 三编码、旧宽策略反例、吊销、作用域；未与实现做 refinement，云侧回读与检测未实测 |
| 失败成本 | 单起 ≤ ¥150 万、年累计 ≤ ¥400 万（E0 提案，待平台/基础设施安全负责人签署，D-05；未签前不生效）；生产部署被冒用是最高损失项 |
| 退出 | 云侧无法回读策略、吊销生效 p90 超过 15 分钟或出现未授权换取时冻结部署角色 |

## 3 三个选项的一页对比

| 维度 | O0 现状 | O1 最小改造 | O2 目标形态 |
|---|---|---|---|
| 工作负载绑定 | 无（共享 AK） | sub 按真实三编码精确匹配（分支 job 精确 ref、environment job 精确 environment） | 同 O1，且 fork PR 的 pull_request sub 显式拒绝 |
| 泄露窗口 | 90 天轮换 | 15 分钟 TTL | 15 分钟 TTL + 吊销生效 p90 目标 5 分钟（未演练，D-04） |
| 检测 | 只有原始日志 | 日志 + 手工查 | 日志扫描 + 异常换取告警 |
| 迁移成本 | 0 | 2 人周开发 / 4 周交付 | 6 人周开发 + 96 条策略改写 3 人周 = 9 人周 / 8 周交付 |
| 可逆性 | 高 | 中 | 中 |

## 4 不做什么（明确排除）

- 不把 OIDC 当「安全默认值」：信任策略写成仓库通配时，OIDC 等于给 fork PR 发生产钥匙。
- 不以审计日志作为阻断边界：日志只证明发生过，不能阻止换取。
- 不把 7 条未建模项当已覆盖：token 外泄（V2）、runner 隔离（V5）、provider 缓存/时钟（V7）、策略漂移（V8）、job 级绑定（V9）、pull_request_target 注入（V10）、审批弱化（V11）都不在模型内，按 [vectors/oidc-threats.yaml](vectors/oidc-threats.yaml) 与证书 §6/§12 披露。
- 不把权威估计当实测：128/96 条通配是审计估计（E0），回读完成前只在证书 §5 作为风险面说明。

## 5 与证明的衔接

本简报只陈述问题与建议；成立条件、假设、反例与覆盖见 [proof-certificate.md](proof-certificate.md)。决策页见 [decision.md](decision.md)。
