# 非人身份 OIDC 工作负载信任评审 · 假设账本（Assumption Ledger）

与 [proof-certificate.md](proof-certificate.md) §7 同源；证据等级 E0–E2（E2 机器检查、E1 公开文档/配置语义、E0 未实测），独立性 I0 作者自评 / I1 AI 辅助且披露 / I2 非作者评审或独立复跑。E0 条目必须进入 `meta.json` 的 deficit 并让主张保持 conditional。

| ID | 假设 | 证据等级 | 独立性 | 验证方式 | 失效后果 | 影响 PO | 依赖等级 | Owner | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| A-01 | 云 STS 按 issuer+audience+sub 条件校验，不额外放宽 | E1 | I1 | 云文档 + 账号配置抽样 | 绑定门失效 | PO-04/05 | 关键 | platform-security | 2027-03-31 |
| A-02 | sub 为真实三编码互斥：分支 job 只有 ref（`repo:ORG/REPO:ref:refs/heads/X`）、environment job 只有 environment（`repo:ORG/REPO:environment:ENV`）、PR 是 `repo:ORG/REPO:pull_request`；2026-07-15 起新仓库/immutable 格式在 repo 后附 owner/repo 数字 ID，模型抽象为 repo 字符串 | E1 | I1 | GitHub 官方文档 + 可复跑核对清单（样本哈希待补） | 策略匹配错位，main 见证不可达 | PO-01/02/03/09/13 | 关键 | security-architecture | 2027-03-31 |
| A-03 | audience `sts.amazonaws.com` 与云侧配置一致 | E1 | I1 | 云文档 + 配置回读 | 换取被拒或放宽 | PO-04 | 关键 | platform-security | 2027-03-31 |
| A-04 | 不使用 job_workflow_ref 等 job 级绑定字段；调用方 workflow 可信性由分支保护单独保证 | E0 | I0 | 工作流清单审查（未做） | 复用工作流被改写（D-03） | PO-01/09（V9） | 一般 | security-architecture | 2027-06-30 |
| A-05 | 吊销台账对签发与换发路径均被查询 | E1 | I1 | 代码审计 | 吊销不生效 | PO-15/16/18 | 关键 | platform-security | 2027-03-31 |
| A-06 | 15 分钟 TTL 由云 STS 最小会话时长保证 | E1 | I1 | 云配置抽样 | 泄露窗口变长 | PO-21 | 关键 | platform-security | 2027-03-31 |
| A-07 | 资源白名单与部署角色一一对应 | E1 | I1 | 云 IAM 回读 | 跨资源换取 | PO-19/20 | 关键 | platform-security | 2027-03-31 |
| A-08 | 审计日志记录换取事件且保留 180 天 | E1 | I1 | 云审计配置 | 无法检测/取证 | PO-16 | 一般 | secops | 2027-03-31 |
| A-09 | CI job 不向日志/artifact 写原始 token | E0 | I0 | 扫描规则上线（未做） | 凭证泄露 | V2（D-02） | 一般 | secops | 2027-02-28 |
| A-10 | environment 审批门不被绕过 | E0 | I0 | 审批变更审计（未做） | 生产发布被滥用（D-04） | V11（D-04） | 一般 | secops | 2027-03-31 |
| A-11 | 平台 sub 语法与策略模板在有效期内不变 | E1 | I1 | 官方变更公告订阅 | 模型结论过期 | PO-01..06 | 关键 | security-architecture | 2027-03-31 |
| A-12 | 风险接受限额（单起 150 万、年 400 万）由平台/基础设施安全负责人签署；**当前为 E0 提案、尚未签署（D-05）**，未签前不生效，不得写成既成事实 | E0 | I0 | 签字文件 | 缺少书面风险接受依据 | —（D-05） | 关键 | 平台/基础设施安全负责人 | 2027-01-31 |
| A-13 | 覆盖分母为按五类旁路面对人工选样的 11 条子集（D-06），重建全量前不用于对外覆盖率表述 | E0 | I0 | 全量导出与选样说明 | 覆盖率被高估 | —（D-06） | 关键 | security-architecture | 2027-02-28 |

**门槛说明**：A 档关键假设需 E1；A-04/A-09/A-10/A-12/A-13 为 E0，已分别登记 deficit D-03/D-02/D-04/D-05/D-06（承接映射：A-04→D-03、A-09→D-02、A-10→D-04、A-12→D-05、A-13→D-06），主张保持 conditional。**本记录无 I2 独立复跑**：非作者独立评审未执行（A 档不设门槛），若升级 S 档须补 I≥I2 评审，见 [review.md](review.md)。

**口径修正（红队 R2/R3/R9）**：A-02 已按真实 token 形态重写，替代旧版“ref+environment 同时精确”的错误假设；A-12 从“已接受”改为“待签提案”，与证书 §13.2 的签字人、meta.acceptance 的 E0 口径一致。
