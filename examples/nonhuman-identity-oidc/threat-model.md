# 威胁模型：CI/CD 非人身份（OIDC 工作负载身份）

## 1 资产与参与者

| 资产 | 说明 | 影响 |
|---|---|---|
| 生产部署角色 `role/prod-deploy` | CI 换取后用于发布生产 | 被冒用等于生产发布权泄露 |
| 云资源白名单 | 短期凭证可操作的对象集合 | 过宽等于横向移动 |
| OIDC token 与 claims | issuer/audience/repo/sub | 被仿造或转发即身份冒用 |
| 吊销台账 | 已吊销 token 的本地真值来源 | 不生效则泄露 token 在 TTL 内可用 |
| CI 日志与 artifact | 可能夹带 token | 二次泄露通道 |

参与者：fork PR 作者（不可信）、外部 OIDC provider（敌意）、被投毒的 action 或自托管 runner（部分可控）、平台安全与发布负责人（防守方）。

## 2 威胁向量（11 条，与覆盖清单一一对应）

清单：`vectors/oidc-threats.yaml`（版本 0.1.0，建模 4 条、未建模 7 条）。本文件只登记 id/modeled/source/reason，owner 与 due 由证书 §9 与 D-01..D-06 承接。

### 2.1 已建模（4 条）

| 向量 | 攻击路径 | 攻击成本量级 | 检测指标 | 模型锚点 |
|---|---|---|---|---|
| V1-fork-pr-prod | fork PR 的 job 用 `pull_request` sub 换取生产角色：若命中的是旧仓库通配策略（repo:ORG/REPO:*）则直接放行 | 0.5 人日（改一条策略为通配，审计估计 E0） | 回读通配 sub 条数、异常换取告警 | PO-01、PO-09、PO-13 |
| V3-aud-issuer-misconfig | 策略写 audience 通配 `*` 或未校验 issuer，任意 provider/任意 aud 的 token 被接受 | 0.2 人日（加一条通配条目） | 回读 aud=*、空 issuer 条数 | PO-04/05/07/08 |
| V4-revocation-not-effective | 泄露 token 在吊销后仍能换发，或走离线验签路径绕过台账 | 1 人日（保留下游只验签路径） | 台账查询覆盖率、吊销后换发次数 | PO-15/16/17/18 |
| V6-cross-resource-exchange | 用生产凭证换取白名单外资源，形成横向移动 | 0.5 人日（补一条更宽 resource 策略） | 非白名单换取次数、resource 映射 diff | PO-19/20/21 |

### 2.2 未建模（7 条，必须按未覆盖披露）

| 向量 | 攻击路径 | 为什么不在模型内 | 承接 |
|---|---|---|---|
| V2-token-forward-leak | token 经日志、artifact、PR 评论外泄后转发 | 传输通道控制（脱敏/DLP/扫描）不是身份判定 | D-02 |
| V5-self-hosted-runner | 自托管 runner 被占用，或 action 供应链投毒 | 主机与 action 完整性不在判定逻辑内 | D-03 |
| V7-oidc-provider-cache-clock | provider 缓存或时钟偏移使过期/吊销 token 仍被接受 | 运行期行为不可静态推导 | §14 复审触发器 |
| V8-trust-policy-drift | 云侧策略被手工改回通配且未审计 | 静态模型只证明“给定策略”下的判定 | D-01 回读 + IaC |
| V9-job-level-binding | job 级绑定缺失（job_workflow_ref/reusable workflow 未绑定） | 真实 sub 不含调用方 workflow 元组（A-04） | §14 复审触发器 |
| V10-pull-request-target-injection | pull_request_target 注入让特权 job 被可控代码驱动 | 工作流触发与代码检出语义不在身份判定内 | D-03 |
| V11-workflow-approval-bypass | environment 审批人或分支保护被弱化 | 治理配置，不在判定逻辑内 | D-04/D-05 |

## 3 信任边界与旁路

- B1 CI 平台 / B2 身份判定 / B3 云资源；口令与 token 的传递发生在 B1→B2（V2 面），凭证换取发生在 B2→B3（V6 面）。
- 旁路面 11 条：token 外泄、runner 被占、aud 通配、issuer 未校验、仓库通配 sub、ref 前缀 sub、吊销不生效、跨资源换取、provider 缓存/时钟、策略漂移、审批弱化。

## 4 旧宽策略为何是头号失败模式

审计估计（E0，未回读，D-01）：128 条生产信任策略中 96 条把 sub 写成仓库通配或 ref 前缀。只证明“收紧后的 prodPolicy 拒绝 PR”（PO-01）不能证明“收紧前的风险已被挡住”；因此模型显式保留旧宽策略并给出反例：

- 仓库通配策略放行 fork PR 的 `pull_request` sub：PO-09（反例）、PO-13（同一 claims 旧放行/新拒绝的复合判据）；
- ref 前缀策略放行所有分支 job：PO-11；同策略拒绝 PR（PO-12），说明仓库通配比前缀更宽。

**这一节的正确读法**：旧宽策略风险成立是“存量清退为什么要作为进入生产门”的依据，不是“OIDC 无效”的结论。

## 4.1 失败类（治理型保证：F1–F4）

> 编号注记：本表 F1–F4 为治理失败类（见 `references/governance-assurance.md`），与证书 §3.3 的数据流 F1–F7 编号无关，不混用。

| 失败类 | 本 case 的形态 | 受害方 | 对结论的约束 |
|---|---|---|---|
| F1 未授权侵入（主导） | fork PR、非 main 分支或伪造 issuer/aud 的主体换生产凭证 | 生产部署角色、云资源 | 收紧策略在模型内拒绝（PO-01/PO-04/PO-05/PO-06）；保住 grade A（理论档），但仅模型内，存量未回读（D-01） |
| F2 授权内滥用（否，不在本层） | 有合法 main/production 身份者超范围使用凭证 | 云资源、其他租户 | 本层不承担；作用域由资源白名单（PO-19）限损，「滥用本身」不证 |
| F3 欺骗性授权（次要） | 账号/会话被钓鱼或接管后攻击者持有效 OIDC 会话换凭证；或 environment 审批人被欺骗点击 | 被冒充员工、生产资源 | 凭据可能有效、身份被冒用：**不写「防住」**；只写异常换取检测（D-02 未部署，E0）与吊销联动（D-04 未演练） |
| F4 非预期行为（次要） | workflow 误配、策略被手工改回通配、job 误用 environment | 生产资源 | 策略漂移/审批弱化不在模型（V8/V11）；靠季度回读与审批审计限损，均未执行（E0），不写「误操作不会发生」 |

## 5 向量与证明义务映射

| 向量 | 证明义务 | 结论 |
|---|---|---|
| V1 | PO-01 / PO-09 / PO-13 | 收紧后拒绝；旧策略放行（反例） |
| V3 | PO-04/05/07/08 | 收紧后拒绝；通配/空 issuer 放行（反例） |
| V4 | PO-15/16/17/18 | 台账语义成立；离线路径放行（反例） |
| V6 | PO-19/20/21 | 白名单外拒绝；自身资源放行 |
| V2/V5/V7/V8/V9/V10/V11 | 无 | 未建模，不得计入覆盖 |

## 6 残余风险

token 外泄、runner/供应链、provider 缓存与时钟、策略漂移、job 级绑定、pull_request_target 注入、审批弱化七类仍未闭环，分别由 D-01..D-06 与证书 §14 承接；任何“OIDC 已堵住全部凭证攻击”的表述都与本表的 7/11 未覆盖相矛盾，应视为错误表述。
