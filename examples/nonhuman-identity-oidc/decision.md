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

## 先看这一页（人话版）

### 产品要做什么（需求来源）

评审 `acme/app` 非人身份：以 OIDC 短期凭证+精确 sub 绑定+实时查吊销，替换长寿命 AK+90 天手工轮换，保护 2 生产角色（`role/prod-deploy`、`prod-deployer`）与 128 条信任策略。来源：`decision-brief.md` §1–§2、`README.md`、`adr.md` §1。

### 各选项一句人话版

| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
|---|---|---|---|---|
| 现状（O0，长寿命 AK） | 2 角色共享 AK、90 天轮换；策略不动（审计估多数 sub 通配，E0 未回读，D-01）；无吊销账本 | 零迁移、高可逆、无新增信任根；0.5 人日 | 宽策略放行 fork PR 提权（PO-09/13）；泄露期 90 天；人工吊销、下游只验签不查账（PO-18） | 淘汰：违背生产凭证不共享长寿命密钥底线 |
| 最小改造（O1） | OIDC 换 STS 15 分钟凭证替 AK；sub 三编码精确匹配（分支 job=ref、environment job=environment、PR 全拒）+audience 白名单；吊销手工、无实时查账 | 去共享长寿命密钥；拒 fork PR/非 main；泄露期 90 天→15 分钟；2 人周、4 周，低于（O2） | 下游不查账时 token 15 分钟内可用（PO-18）；漂移无回读（V8）；检测缺位（V2/V5/V7/V10/V11）；96 条旧宽策略未清（E0） | 不推荐：仅降级（演练不达标退回（O1）+冻结角色+5 分钟 TTL） |
| 目标形态（O2） | 最小改造+实时查吊销账本（失败 deny）+季度策略回读、异常告警；停用长期密钥；15 分钟 TTL（热修 60 分钟） | 双门成立：拒 fork PR/非 main、audience 错配、吊销后换发；最小权限；分 3.80 | 6 人周开发+96 条策略改写 3 人周=9 人周、8 周；账本故障即 deny；吊销/检测/回读未实测（E0，D-01..D-06）；7 条未建模；DLP/runner 未覆盖；风险接受书未签 | ✅ 推荐：OIDC 工作负载身份（O2），带控制采用；（D-01/D-03）前只灰度、不进生产 |

### 为什么需要安全方案（一句话威胁）

长寿命 AK 进日志/artifact 即 90 天泄露窗口，吊销靠人工、下游或只验签不查账；旧宽策略放行 fork PR 的 `pull_request` sub，提 PR 可换生产角色、冒用权限。

### 必须满足的硬约束/红线（不过即淘汰）

| 编号 | 硬约束/红线 | 来源 |
|---|---|---|
| G1 | 凭证不共享长寿命密钥；拒 90 天泄露与旧宽策略放行 fork PR 且无模型内缓解 | `decision-matrix.md` §3；`adr.md` §4；（`options/O0-status-quo/option-card.md` §3） |
| G2 | D-01 云策略回读+diff 过评审、D-03 runner 隔离基线过，才可进生产；否则仅（O1）灰度、不进生产 | `decision.md` §5 |
| G3 | 云侧无法回读策略；账本不可用即 deny、发布不可用；runner 无法隔离生产网（任一即不批） | （`options/O2-target/option-card.md` §4）；`tradeoff.md` §4 |
| G4 | 回读不符→回退（O1）、冻结角色；吊销 p90 >15 分钟→TTL 降 5 分钟、重演；泄漏检测 30 天无样本→视为未部署、不计缓解 | `decision.md` §5 |

### 方案成立的前提条件（缺了会怎样）

| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
|---|---|---|---|
| A-01 | STS 按 issuer+audience+sub 校验、不放宽 | 绑定门失效 | 假设（E1，I1，文档+账号抽样，未实测） |
| A-02 | sub 三编码互斥：分支 job=ref、environment job=environment、PR=pull_request | 策略错配、main 见证不可达 | 假设（E1，I1，GitHub 文档，哈希待补） |
| A-05 | 签发/换发均查吊销台账，下游接受实时查账 | 吊销失效：泄露 token 在 TTL 内可用，离线只验签（反例 PO-18） | 假设（E1，I1，审计）；p90 5 分钟设计目标、未演练（D-04） |
| D-01 / D-03 | 进生产门前：D-01 回读+diff 过评审；D-03 runner 隔离/镜像基线过 | 门槛不满足：（O2）不可上生产、仅（O1）灰度 | 待补/待验证：D-01（E0 未回读）；D-03（E0 未验证，due 2027-03-31） |

### 推荐结论与结论强度边界

推荐OIDC工作负载身份（O2）：15 分钟 OIDC 凭证替长寿命 AK，sub 三编码绑定、audience 白名单，加实时查吊销、季度回读/异常告警；比（O0）去共享长寿命密钥、90 天泄露期与宽策略放行 fork PR；比（O1）补漂移未回读、外泄后吊销失效缺口。代价 9 人周/8 周、每请求查账延迟，长任务拆分/热修。结论强度边界：条件性（conditional、go-with-controls）A 档模型级（L2），未实机验证、无 refinement；仅模型内成立，覆盖 4/11（人工选样子集，D-06）、7 条未建模，不能称整体安全或对外覆盖率；吊销/回读实效待 D-01–D-06 关闭。关键前提：STS 按 issuer+audience+sub 校验（A-01）、sub 三编码互斥（A-02）、吊销台账覆盖换发（A-05）、D-01 回读、D-03 runner 隔离过门；否则仅（O1）灰度。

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
