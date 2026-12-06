# 非人身份 OIDC 工作负载信任评审 · 架构决策记录（ADR）

- **状态**：`accepted`（2026-12-06 安全委员会带控制评审通过；实际进入生产以 D-01 回读与 D-03 隔离基线通过为前置条件）
- **决策人**：安全委员会；**Owner**：security-architecture
- **关联**：[decision.md](decision.md)、[proof-certificate.md](proof-certificate.md)、[decision-matrix.md](decision-matrix.md)

## 1 背景（Context）

`acme/app` 的 CI/CD 部署凭证目前是长寿命 AK：2 个生产角色共享密钥、90 天手工轮换；审计估计（E0，未回读，D-01）128 条信任策略中 96 条把 sub 写成仓库通配或 ref 前缀。这带来两个不可接受的问题：

1. fork PR 的 CI 任务（`pull_request` sub）可以匹配旧仓库通配策略，提一个 PR 就能换取生产角色——该路径已用反例定理 PO-09/PO-13 形式化，不是仅凭经验判断；
2. 密钥一旦进入日志/artifact，泄露窗口是 90 天；吊销靠人工，且下游只验签不查账时吊销不生效（已建模反例 PO-18）。

OIDC 工作负载身份可以消除长寿命密钥，但它不是安全默认值：信任策略若仍然通配，等于把「提 PR 即拿生产权限」包装成现代方案。

## 2 决策（Decision）

采用 **O2 目标形态**：OIDC 短期凭证 + 真实 sub 三编码精确绑定（分支 job 精确 ref、environment job 精确 environment、PR 的 pull_request 一律拒绝）+ audience 白名单 + **使用时刻查吊销** + 季度策略回读与异常换取告警；以长寿命部署密钥下线为完成标志。claim_status = conditional，decision = go-with-controls，decision_grade = A。

## 3 后果（Consequences）

**正面**：生产角色不再接受共享长寿命密钥；fork PR 与非 main 分支被收紧后策略拒绝（`fork_cannot_get_prod`/`feature_branch_denies`）；吊销台账语义成立（PO-15/16）；策略漂移可通过回读发现（D-01）。

**负面**：换取路径多了账本查询依赖（账本不可用即 deny）；长任务需要拆分或走 60 分钟热修通道；96 条通配策略改写需要 3 人周（审计估计）；7 条未建模项（V2/V5/V7/V8/V9/V10/V11）不在本期，其中 token DLP 与 runner 隔离由 D-02/D-03 承接；吊销生效 p90 5 分钟为设计目标、未演练（D-04）；风险接受书未签（D-05）。

**中性**：审计日志只记元数据，不记 token 内容；检测告警依赖云审计管道。

## 4 备选与否决理由

| 备选 | 否决理由 |
|---|---|
| O0 维持长寿命 AK | 无法满足「生产凭证不共享长寿命密钥」底线；泄露窗口 90 天；旧宽策略放行 fork PR 无缓解 |
| O1 仅 OIDC + 精确 sub | 吊销仍靠人工、下游不查账；泄露 token 在 TTL 内仍可用（且未覆盖策略漂移） |
| 只加检测不加绑定 | 检测不能阻断，且未实测；不能替代绑定门 |
| 自建 token 代理签发 | 新信任根，迁移与运维成本更高，收益与 O2 重叠 |

## 5 后续动作

- D-01 云侧策略回读（2027-01-31，platform-security）
- D-02 token 扫描/检测上线（2027-02-28，secops）
- D-03 runner 隔离与 action 钉版本（2027-03-31，platform-security）
- D-04 吊销演练（2027-03-31，secops）
- D-05 风险接受书签署（2027-01-31，平台/基础设施安全负责人）
- D-06 威胁分母重建（2027-02-28，security-architecture）
- 季度复审 2027-03-31；证书有效期 2027-06-30。决策变更时追加新 ADR，不改写本条历史。
