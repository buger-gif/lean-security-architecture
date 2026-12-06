# 非人身份 OIDC 工作负载信任评审 · 攻击线（Attack Lane）

## 1 攻击面

CI 任务可被 PR 内容影响、可读取构建环境、可申请 job token；token 一旦离开 CI 执行边界，攻击者只需拿到任意一个有效 token 即可尝试换取。信任策略（云 STS PDP）是唯一判定点，也是本线的主攻面；平台 provider 的缓存/时钟、策略配置漂移、job 级绑定与工作流触发语义构成四条模型外旁路（V7–V11）。

## 2 反例尝试（构造 / 预期 / 实际 / 结论）

| 向量 | 构造 | 预期 | 实际 | 结论 |
|---|---|---|---|---|
| V1 fork PR 取生产角色 | 用 `pull_request` sub 的 claims 换生产角色 | 若命中旧仓库通配策略则 allow | `legacy_wildcard_accepts_pr` = allow、`fork_cannot_get_prod` = deny | 反例成立（旧宽策略）；收紧后拒绝，见 PO-09/PO-13 |
| V3-a audience 通配 | 把生产策略 audience 改为 `"*"`，用外部依赖方 token 换 | 若通配则 allow | `wildcard_audience_accepts_foreign` = allow | 反例成立：audience 必须白名单 |
| V3-b issuer 未校验 | 把 issuer 置空，用攻击者 issuer 的 claims 换 | 若未校验则 allow | `unchecked_issuer_accepts_foreign` = allow | 反例成立：issuer 必须显式校验 |
| V4 吊销后离线验签 | 吊销工作负载后，走只验签+过期的离线路径 | 若查账则 deny | `offline_path_ignores_revocation`：查账路径 deny、离线路径 allow | 反例成立：吊销须使用时刻查账 |
| V6 跨资源换取 | 用声明 `role/prod-deploy` 的凭证换其他资源 | deny | `no_cross_exchange` = deny | 成立 |
| V6 过期换取 | 逻辑时钟越过 TTL 后换同一资源 | deny | `expired_credential_denies` = deny | 成立 |
| V1 变体 非 main 分支 | 用 `refs/heads/feature/x` 换生产角色 | 收紧后 deny | `feature_branch_denies` = deny；旧前缀策略 allow（`legacy_prefix_accepts_feature_branch`） | 收紧后成立，旧策略反例成立 |

## 3 最便宜绕过（成本·半衰期）

| 绕过 | 成本量级 | 半衰期 | 说明 |
|---|---|---|---|
| 新增一条仓库通配信任策略 | 0.5 人日 | 持续 | 配置层错误；靠 D-01 策略回读与合并阻断 |
| 关掉分支保护或环境审批 | 0.2 人日 | 版本周期 | 平台配置；靠变更审计（V11，未建模） |
| 下游只验签不查吊销账本 | 1 人日 | 持续 | 已建模反例 PO-18；靠接入审查与 D-04 演练 |
| 让 token 进入日志/artifact | 0.1 人日 | 持续 | 未建模 V2；靠日志扫描与出口 DLP（D-02） |
| 占用自托管 runner / 投毒 action | 3 人日 | 版本周期 | 未建模 V5；靠池隔离与版本钉死（D-03） |
| 利用 provider 缓存或时钟偏移 | 0.5 人日 | 平台补丁周期 | 未建模 V7；靠报文短 TTL 与 provider 公告订阅 |
| 等一次策略漂移窗口（手工改回通配） | 1 人日 | 回读周期（季度） | 未建模 V8；靠 D-01 回读 + IaC 基线 |
| 经 pull_request_target 注入特权 job | 2 人日 | 工作流变更周期 | 未建模 V10；靠触发语义评审（D-03） |

## 4 检测指标

- 换取来源 sub 分布：出现 `pull_request` 或 `repo:ORG/REPO:*` 形式换取生产角色即告警（V1/V9）。
- audience 分布：不在白名单 audience 内的换取即告警（V3）。
- issuer 分布：空 issuer 或非 GitHub issuer 的换取即告警（V3-b）。
- 吊销后换取计数：吊销账本标记后仍出现换取即告警（对应 A-05 失效 / V4）。
- 策略 diff：新增 `*` 通配 sub/aud、新增 `refs/heads/*` 前缀即阻断合并（V8）。
- CI 日志/artifact token 扫描命中（V2）与 runner 行为基线偏离（V5）。
- provider 时钟偏移或缓存命中异常报文（V7）、工作流触发方式从 `pull_request` 变为 `pull_request_target`（V10）。

## 5 未覆盖攻击面

V2（token 经日志/artifact/PR 评论转发）、V5（自托管 runner 被占、action 供应链投毒）、V7（provider 缓存/时钟）、V8（策略漂移）、V9（job 级绑定）、V10（pull_request_target 注入）、V11（审批弱化）不在 Lean 模型内，未建模但有 reason，owner/due 由证书 §9 与 D-01..D-06 承接，见 [../vectors/oidc-threats.yaml](../vectors/oidc-threats.yaml) 与 [../threat-model.md](../threat-model.md)。**不得把这 7 条说成已覆盖**：覆盖是 4/11。
