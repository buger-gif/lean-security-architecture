# 非人身份 OIDC 工作负载信任评审 · 决策一页

> **决策**：采用 OIDC 工作负载身份：sub 精确绑定 + 15 分钟 TTL + 吊销联动上线
> **决策人**：安全委员会 · **验收签字**：平台/基础设施安全负责人 · **复审**：2027-03-31
> **一句话**：CI 以 OIDC 短期凭证替代长寿命密钥，sub 精确绑定，fork PR 与非 main 分支换不到生产角色。
> **信任根**：GitHub Actions OIDC issuer + 云 STS audience + sub 三编码精确绑定，不依赖共享密钥。
> **最大风险点**：审计估计 128 条中 96 条仍用仓库通配，可放行 fork PR，约 0.5 人日；未回读（D-01）。
> **挡不住怎么办**：监测异常换取；15 分钟 TTL 与吊销联动兜底；审批与 runner 隔离作纵深；其余按限额接受（D-05 未签）。
> **被滥用 / 被骗 / 误操作**：单起 ≤¥150 万、年 ≤¥400 万；可逆=吊销 ≤5min、轮换 ≤30min；归因=云审计+SIEM；救济=赔付先例未定（D-05）
> **什么会推翻**：① 回读出现 aud 通配/空 issuer/通配 sub；② 吊销 p90 超 15 分钟；③ sub 或 STS 语法变更；④ 泄漏检测 30 天无样本。
> **能否上**：可灰度、不可进生产（D-01/D-03 未闭）。
> **结论状态**：有证据 · **有效至** 2027-06-30 · **未覆盖** 7/11（token 外泄、runner 隔离、provider 时钟、策略漂移、job 绑定、PR target、审批弱化）
> **负信息索引**：见证书 §0.3（负信息索引）。
> **机器行**：claim_status = conditional · decision = go-with-controls

## 1 解决谁的问题

- **谁被保护**：平台安全与发布负责人——CI job 用 OIDC 换短期凭证，仓库不再放长寿命 AK；保护对象是生产部署角色与云资源。
- **不解决会怎样**：fork PR 命中仓库通配策略即可换生产角色（反例已形式化，约 0.5 人日）；长寿命 AK 进日志/artifact 后无法靠过期失效。
- **版本差异**：O0 保持 90 天 AK 轮换；O1 只收紧 sub、不接吊销台账；O2 全量 + 吊销联动 + 出站 DLP + 季度回读。

## 2 选项（不做 / 最小改动 / 目标形态）

| 选项 | 安全上得到 | 为此牺牲 | 成本 | 交付 | 可逆 |
|---|---|---|---|---|---|
| O0 现状 | 无新增控制 | 无 | 现有维护量 | 立即 | 可逆 |
| O1 最小 | sub 收到 main 分支与 production environment，15 分钟 TTL | 旧宽策略清退不彻底，吊销靠 TTL | 2 人周 | 4 周 | type1 可逆 |
| O2 目标 | OIDC 全量 + 吊销台账 + 出站 DLP + 季度回读 | 6 人周开发 + 策略改写 3 人周 | 9 人周 | 8 周 | type1 可逆 |

**推荐 O2**：O1 挡得住 fork PR 与非 main 分支，挡不住「策略漂移未回读」与「token 外泄后吊销不生效」；O2 把两类放进 D-01/D-04 闭环，代价 9 人周。

```mermaid
flowchart LR
  A0[O0 现状 AK] --> A1[O1 收紧 sub + 15min TTL]
  A1 --> A2[O2 全量 OIDC + 吊销联动 + 回读]
```

## 3 凭什么：三道门

| 门 | 机制 | 若不成立 | 最便宜绕过（成本 · 半衰期） | 状态 | 锚点 |
|---|---|---|---|---|---|
| 1 入口门 | 校验 issuer 与 audience，拒绝未校验或通配 | 任意 OIDC token 被接受 | 0.2 人日加一条 aud 通配 · 12 个月 | 模型内成立，通配分支有反例 | A-G1 |
| 2 sub 绑定门 | 三编码精确匹配：分支 job 需 ref=main，environment job 需 production，PR 拒绝 | fork PR 或非 main 分支换生产角色 | 0.5 人日把策略改回通配 · 12 个月 | 收紧策略拒绝；旧宽策略放行（反例） | A-G2 |
| 3 失效门 | 吊销台账为签发与换发共同真值来源，15 分钟 TTL 兜底 | 吊销后旧 token 仍可用 | 1 人日留只验签离线路径 · 6 个月 | 台账成立；离线路径为反例 | A-G3 |

## 4 旁路面（13 行，覆盖 11 条向量：建模 4、未覆盖 7）

| 旁路 | 为什么能绕 | 状态 | 反例或未覆盖后果 | 检测指标 | 处置 |
|---|---|---|---|---|---|
| token 日志/artifact 外泄 | 凭证在传输通道被读走 | 未建模（V2），D-02 | 需 DLP 与扫描 | CI 日志 token 命中数 | 出站 DLP、artifact 扫描 |
| 自托管 runner 被占 | runner 主机与 action 目录可控 | 未建模（V5），D-03 | 需隔离基线 | runner 镜像与进程基线 | 池隔离、镜像钉死 |
| audience 通配（V3） | 策略写 aud=* | 反例定理 | 任意 aud 被接受 | 回读 aud=* 策略条数 | 客户端 schema 拒绝 |
| issuer 未校验（V3） | 策略 issuer 为空 | 反例定理 | 任意 provider 仿冒 | 回读空 issuer 条数 | 客户端校验 issuer |
| 仓库通配 sub（V1） | 策略写 repo:* | 反例定理 | fork PR 直接换生产角色 | 回读通配 sub 条数 | 收紧到精确 sub |
| ref 前缀 sub（V1） | 策略写 refs/heads/* | 反例定理 | 非 main 分支 job 通过 | 回读前缀 sub 条数 | 收紧到 main |
| 吊销不生效 | 离线验签路径不查台账 | 反例定理 | 泄露 token 仍可用 | 台账查询覆盖率 | TTL + 全路径查账 |
| 跨资源换取（V6） | 云侧白名单过宽 | 模型内成立 | 借凭证换其它资源 | 非白名单换取次数 | 白名单最小化 |
| provider 缓存与时钟 | 过期 token 仍被接受 | 未建模（V7） | 需 provider 侧控制 | 时钟偏移告警 | 复审见 §14 |
| 信任策略漂移 | 手工改回通配 | 未建模（V8） | 需定期回读 | 回读 diff 条数 | 季度回读 + IaC |
| job 级绑定缺失 | 调用方 workflow 用 job_workflow_ref 复用，未被 sub 绑定 | 未建模（V9） | 复用工作流被改写后冒用 | 复用工作流清单与 diff | 复审见 §14 |
| pull_request_target 注入 | 触发方式让特权 job 被可控代码驱动 | 未建模（V10） | fork 代码驱动特权上下文 | 工作流触发方式变更告警 | 触发语义评审（D-03） |
| 审批弱化 | environment 审批人配置被改 | 未建模（V11） | 需治理巡检 | 审批变更审计 | 变更评审 + 演练 |

## 5 条件与退出

- **进入生产门**：D-01 回读完成且改写 diff 通过评审、D-03 runner 隔离基线通过；否则只允许 O1 灰度。
- **退出卡**：回读与估计不符 → 回退 O1 并冻结角色；吊销生效 p90 超 15 分钟 → TTL 下调到 5 分钟并重跑演练；泄漏检测 30 天无样本 → 视为未部署，不计入缓解。
- **签字**：安全委员会决策；平台/基础设施安全负责人签验收与 A-12 风险接受，未签前限额不生效。

## 6 挑战日志

| 挑战 | 回应 | 证据 |
|---|---|---|
| 「sub 三元同时绑定」不真实 | 改为三编码互斥：分支 job 只有 ref、environment job 只有 environment、PR 是 pull_request | 证书 §7 A-02 |
| 用收紧后策略证收紧前风险 | 旧仓库通配策略已建模并给出放行 fork PR 的反例，同一 claims 前后判定不同 | tightening_changes_decision |
| 三条恒真定理支撑门 2 | 删除定义展开式定理，门 2 改挂反例与复合判据 | 证书 §8 分类 |
| 覆盖 4/11 是否太窄 | 分母是人工选样子集，非全量；D-06 重建前不作安全结论 | 证书 §6 G4 |

## 附录 A 锚点

- A-G1：Contract.lean:96 `gate` 校验 issuer 与 audience；Contract.lean:149 与 :159 是 audience 通配、issuer 为空的反例策略；Proof.lean:48 与 :53 为其放行反例。
- A-G2：Contract.lean:81 `subOk` 三编码匹配；Contract.lean:139 `prodPolicy`；Contract.lean:183 `forkPrClaims`；Proof.lean:60 `legacy_wildcard_accepts_pr`；Proof.lean:83 `tightening_changes_decision`；Proof.lean:22 `fork_cannot_get_prod`。
- A-G3：Contract.lean:225-237 台账签发、换发、吊销与离线路径；Proof.lean:101 `revoke_then_deny`；Proof.lean:112 `offline_path_ignores_revocation`；Proof.lean:119 `no_cross_exchange`。
- sub 真实形态示例：`repo:acme/app:ref:refs/heads/main`（分支 job）、`repo:acme/app:environment:production`（environment job）、`repo:acme/app:pull_request`（PR job）。
