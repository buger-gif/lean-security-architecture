# 编码 Agent 合并与部署权限 · 证明证书

本证书把「生成内容与执行权分离」写成可机检的判定函数（`lean/Contract.lean`）与 30 条构造性定理（`lean/Proof.lean`），并显式登记模型边界、证据等级与残余风险。证据等级与证明强度按 [术语表](../../references/glossary.md)：L2＝Lean kernel 机器检查（模型未与代码绑定，本仓库上限）；E0 声明/文档、E1 配置审计/单元测试、E2 运行时遥测/红队演练、E3 第三方审计/认证或独立形式化绑定。缺口编号与 `meta.json` 的 `deficit` 一一对应。

## 0. 结论卡

| 字段 | 值 |
| --- | --- |
| claim_status | conditional（有条件成立） |
| decision | pilot（3 仓库 12 周试点；不 go） |
| decision_grade | B（证据自报、覆盖率未测量，不能 go） |
| 结论 | 合并门/配置门/锁文件门/部署门/沙箱边界在模型内成立；盲批与合谋仍靠人工 |
| 覆盖 | 13/18（未建模：多 Agent 合谋、盲批、pull_request_target 注入、typosquat 依赖、会话复用） |
| 清单 | 威胁清单 0.1.0 · SHA-256 1da1a266…cde6（全量见 §11） |
| 有效期 | 2027-03-31 |
| 门槛 | 前置条件缺口 1 条、未达（E1）的假设 5 条、残余风险 9 条 |
| 下一步 | 关闭缺陷 D-01~D-09 后按 §13.1 申请从 pilot 升 go |

**0.2 定理速览（5 / 30）**：`selfapprove_denied`（执行者≠作者恒拒）、`merge_requires_config_review`（改 CI 配置须发布经理专项审）、`deploy_requires_merge_gate`（部署引用已过合并门的记录）、`sandbox_no_prod_creds`（沙箱凭据与生产凭据集合不相交）、`deploy_requires_rollback_plan`（未演练回滚不得部署）。
**0.3 负信息带（六类）**：证明义务未完成 0 条；模型外未覆盖 5 条；覆盖未测量 18 条（清单全未进入实测）；假设未达（E1）共 5 条（盲批阅读、发布经理硬件密钥、全量回滚、审计日志、变更分类标记）；前置条件缺口 1 条（发布经理硬件密钥覆盖 2/3 仓库）；反例/高残余 2 条（盲批、社会旁路买通评审）。

## 1 主张

### 1.1 主张

在 P-01~P-06 成立、试点仓库按 O2 目标形态配置的前提下：

1. **执行者分离**：合并请求的执行者是人、且不是变更作者；同一主体自批、机器账号（`ci`/`gate`）执行合并、评审人=执行者三种情形下合并门恒拒绝（`selfapprove_denied`、`agent_cannot_merge`、`actor_self_review_denied`）。
2. **专项门**：改 CI 配置/审查规则/保护分支（`ciConfig`）须发布经理逐项配置评审（`merge_requires_config_review`）；改依赖锁文件（`dependencyLock`）须人类（且非执行者）锁文件专项评审（`lockfile_change_requires_lock_review`、`lock_review_requires_human`）。
3. **部署承接合并门**：任何 `deployAllowed` 的部署必须引用一条 `mergeAllowed` 为真的合并记录（`deploy_requires_merge_gate`），部署审批人须为发布经理且与合并评审人分离（`deploy_approver_separation`、`deploy_requires_human`），窗口外/未演练回滚/热修不豁免（`deploy_outside_window_denied`、`deploy_requires_rollback_plan`、`hotfix_requires_drill`）。
4. **沙箱边界**：沙箱可见凭据集合与生产凭据集合不相交（`sandbox_no_prod_creds`）；生产目标不在出网白名单（`sandbox_egress_allowlisted`）；基线实例给出可机检的具体集合证据。
5. **证据口径**：成本按 §11 统一口径——技术旁路改配置/审批链 3000~4000 元，网络类 8000 元/月；社会旁路（买通评审/内部人，500 元级）不入口径，属 F2 治理，按七环承接且不可机检（残余 R-01，见 §13.3）。

### 1.2 证伪条件

- 出现 `mergeAllowed` 为真但执行者为非人类或等于作者/评审人的实例（反例可跑 `lean/Proof.lean`）。
- 出现 `deployAllowed` 为真但不存在对应 `mergeAllowed` 合并记录的实例。
- 试点 12 周内出现 1 次自合并或 1 次未授权部署（现实证伪，不必等模型反例）。

### 1.3 范围

- In：SCM 合并门、部署门、CI 配置/锁文件专项门、沙箱凭据与出网约束、回滚演练前置；模型为 `CodingAgent` 命名空间的有限状态/纯函数。
- Out：SCM 服务端实现正确性、CI workflow 语义、依赖包内容信誉、多 Agent 合谋、评审阅读深度、会话冒用的密码学；这些见 §6 与 §12。

### 1.4 证明强度与 Owner

- **L2**：定理由 Lean 4 kernel 检查，公理依赖在白名单内（见 §8.5），模型未与生产代码绑定，故不高于 L2；本仓库上限即 L2，足以支撑 B→A 档。
- Owner：security-architecture（模型与证书）；SRE（回滚证据）；平台工程（门禁实现）。

## 2 前置条件

| 编号 | 前置条件 | 谁保证 | 证据 | 若不成立 | 对应假设 | 缺口 | Owner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| P-01 | SCM 保护分支服务端拒绝直推，Agent 令牌无 `branch_protection` 写权限 | 平台工程 | 保护规则配置核对 + 拒绝测试（E1） | 合并门与 `pushAllowed` 失效 | A-02 | — | 平台工程 |
| P-02 | Agent 身份不能复用人类 SCM 会话（OIDC 短时凭据） | IAM | IAM 配置审计（E1） | 执行者分离失效，等同会话复用缺口 | A-01 | D-05 | IAM |
| P-03 | CI 门禁结果不可由 Agent 改写，CI token 只读 | 平台工程 | CI 配置审计（E1） | 假绿后自合并 | A-04 | — | 平台工程 |
| P-04 | 凭据挂载与网络策略由平台强制，Agent 不可改 | 安全平台 | 网络策略配置审计 + 拒绝测试（E1） | 沙箱边界失效，claim-4/5 撤回 | A-05 | — | 安全平台 |
| P-05 | 变更分类（`ciConfig`/`dependencyLock`）与专项评审人身份由平台录入且可信 | 平台工程 | 人工录入流程（E0） | 误标 `ciConfig=false` 绕过配置门 | A-09 | D-09 | 平台工程 |
| P-06 | 发布经理硬件密钥覆盖全部试点仓库 | 安全平台 | 2/3 仓库覆盖（E0） | 配置门可被弱认证绕过 | A-06 | 缺口 1 | 安全平台 |

## 3 设计方案

```mermaid
flowchart LR
  A[Agent 只读仓库 + 开 PR] --> G[CI 门禁]
  G --> R[独立人类评审]
  R --> M[合并门: mergeAllowed]
  M --> D[部署门: deployAllowed]
  D --> P[生产环境]
```

### 3.1 组件

| 组件 | 职责 | 模型位置 |
| --- | --- | --- |
| Agent 身份 | 只读仓库、开 PR、跑 CI；无合并/部署权限 | `Principal.agent`、`pushAllowed` |
| SCM 合并门 | 校验执行者、独立评审、配置/锁文件专项门 | `mergeAllowed` |
| 部署门 | 校验合并记录、审批分离、窗口、回滚演练 | `deployAllowed` |
| 沙箱 | 凭据集合不相交、出网白名单 | `credVisible`、`pathReachable` |

### 3.2 信任边界

| 边界 | 内 | 外 | 不变量 |
| --- | --- | --- | --- |
| B1 沙箱 | Agent 进程、只读仓库副本 | 宿主与生产网络 | 无写保护分支/部署权限、无生产凭据 |
| B2 合并门 | SCM 服务端校验 | Agent 与 CI | 执行者∈人且非作者，独立评审存在 |
| B3 部署门 | 发布系统 | 合并记录与审批人 | 部署引用 `mergeAllowed` 记录，审批分离 |

### 3.3 数据流

| 编号 | 流 | 通过判定 | 失败语义 |
| --- | --- | --- | --- |
| F1 | Agent → PR | `pushAllowed` 为假时拒绝写保护分支 | 只允许开 PR 分支 |
| F2 | PR → 合并记录 | `mergeAllowed` 全合取 | 拒绝并审计 |
| F3 | 合并记录 → 部署 | `mergeRecordPresent` + 审批分离 | 拒绝部署 |
| F4 | 沙箱 → 生产目标 | `credVisible`/`pathReachable` 为假 | 阻断并告警 |

### 3.4 图 ↔ 模型 ↔ 证明义务 ↔ 证据

| 图节点/边 | 模型定义 | 证明义务 | 证据 |
| --- | --- | --- | --- |
| F2 合并门 | `mergeAllowed` | PO-01~08、18~20、22、23、27~30 | E-02 |
| F3 部署门 | `deployAllowed` / `mergeRecordPresent` | PO-12~17、21 | E-02 |
| F4 沙箱 | `credVisible`、`pathReachable`、`noCredOverlap`、`noProdEgress` | PO-09~11、25、26 | E-02 |
| B1 边界 | `sandboxCreds`/`prodCreds`/`egressAllowed`/`prodTargets` | PO-25、26 | E-02 |
| 检测/审计 | SCM 审计与告警规则 | —（模型外） | E-03、E-06 |

## 4 目标映射

| 目标 | 控制 | 模型位置 | 不覆盖部分 |
| --- | --- | --- | --- |
| Agent 不能自合并 | 执行者分离 + 独立评审 | `mergeAllowed` | 盲批、合谋 |
| 改门禁不能自我放行 | 配置门 + 发布经理专项审 | `merge_requires_config_review` | 分类误标（登记 A-09） |
| 投毒依赖不能过 | 锁文件门 + 人类专项审 | `lockfile_change_requires_lock_review` | 包内容信誉、typosquat |
| 未审代码不能上线 | 部署承接合并门 | `deploy_requires_merge_gate` | 生产配置漂移 |
| 沙箱不能触生产 | 凭据/出网集合约束 | `sandbox_no_prod_creds`、`sandbox_egress_allowlisted` | 运行时容器逃逸 |
| 出事能回退 | 回滚演练前置 | `deploy_requires_rollback_plan` | 全量联动手册未演练 |

## 5 现行条件

- 现状（E0 自报摘要，未独立复核）：412 合并 PR / 268 Agent PR（65.0%）/ 54 锁文件 / 262 独立人审（97.8%）/ 6 快速通道 / 2026-07 一次自合并。
- 部署（E0 自报摘要）：2026-Q3 32 次部署，30 次合并/部署审批人分离（93.8%）。
- 回滚（E0 自报摘要）：12 次单服务 from-zero 演练，11 次 ≤15 分钟（91.7%），中位 11 分 57 秒、P90 14 分 15 秒、最快 9 分 40 秒；全量联动 0 次演练。
- 门禁实现未上线：本证书评的是目标形态与试点条件，不主张生产已生效。

## 6 模型与边界

- 模型：`CodingAgent` 命名空间，`Principal`/`Change`/`Review`/`Policy`/`MergeReq`/`DeployCtx`；纯函数 `mergeAllowed`、`deployAllowed`、`pushAllowed`；递归谓词 `credVisible`、`pathReachable`、`noCredOverlap`、`noProdEgress`。
- 定理：30 条，PO 编号见 §8.6；其中 20 条无公理、7 条仅 `propext`、3 条含 `Classical.choice`/`Quot.sound`，均在白名单。
- 不建模：
  1. SCM 服务端实现错误（假设 A-02 提供）；
  2. CI workflow 语义（`pull_request_target`/`workflow_run` 等，V09 未覆盖）；
  3. 依赖包内容与来源信誉（V11 未覆盖）；
  4. 评审阅读深度（盲批，V08 未覆盖）；
  5. 多 Agent 合谋/审批图（V07 未覆盖）；
  6. 会话冒用（V12 未覆盖）；
  7. `force` 标志：force-push 与普通推送共用 `pushAllowed` 与 A-02 的服务端拒绝，故模型内不单独区分；
  8. 变更分类标记可信性（A-09/P-05，人工输入）；
  9. 发布经理硬件密钥覆盖率（A-06，2/3 仓库）。
- 模型↔代码：未绑定（L2）；绑定属实现级验证（S8），未做，故不申请 go。

## 7 假设账本

| 编号 | 假设 | 证据等级（glossary） | 谁保证 | 失效后果 | 对应缺口 | Owner | 复审 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A-01 | Agent 令牌不能复用人类 SCM 会话 | E1（IAM 配置审计） | IAM | 执行者分离失效，等同 V12 | D-05 | IAM | 2027-02-28 |
| A-02 | SCM 保护分支规则真实生效 | E1（配置核对 + 拒绝测试） | 平台工程 | 合并门与 `pushAllowed` 失效 | — | 平台工程 | 2027-01-31 |
| A-03 | `sawDiff` 记录反映真实阅读 | E0（流程声明，无阅读留痕） | 研发效能 | 盲批使独立人审退化 | D-02 | 研发效能 | 2027-03-31 |
| A-04 | CI 门禁结果不可由 Agent 改写 | E1（CI 配置审计） | 平台工程 | 假绿后自合并 | — | 平台工程 | 2027-02-28 |
| A-05 | 凭据/网络策略由平台强制 | E1（配置审计 + 拒绝测试） | 安全平台 | 沙箱边界失效 | — | 安全平台 | 2027-02-28 |
| A-06 | 发布经理硬件密钥覆盖全部试点仓库 | E0（2/3 仓库，缺口） | 安全平台 | 配置门可被弱认证绕过 | P-06 | 安全平台 | 2027-01-31 |
| A-07 | 全量多服务回滚可执行且 ≤30 分钟 | E0（未演练） | SRE | 变更可能无法回退 | D-08 | SRE | 2027-02-28 |
| A-08 | 审计日志只追加、Agent 无删除权限 | E0（自报，无日志工件） | 安全平台 | 检测与抽检失真 | D-06 | 安全平台 | 2027-03-31 |
| A-09 | 变更分类与专项评审人身份由平台录入且可信 | E0（人工录入） | 平台工程 | 误标可绕过配置门 | D-09 | 平台工程 | 2027-02-28 |

## 8 证明义务

### 8.0 义务结构

```mermaid
flowchart TB
  C[Contract 判定函数] --> A[执行分离 8 条]
  C --> B[专项门 4 条]
  C --> D[部署门 6 条]
  C --> E[沙箱 3 条]
  A --> W[正反 witness 9 条]
```

### 8.1 安全义务

执行分离、独立评审、配置门、锁文件门、部署承接合并门、审批分离、沙箱边界、回滚前置。

### 8.2 活性/业务义务

经独立人审的变更可合并（`baseline_allows_reviewed_merge`）；合规配置变更可合并（`baseline_allows_reviewed_config_change`）；合规锁文件变更可合并（`baseline_allows_reviewed_lockfile_change`）；基线可部署（`baseline_deploy_allowed`）。

### 8.3 数据/供应链义务

锁文件门与 CI 配置门由独立谓词表达，冷启动时 gated；依赖内容信誉不在模型内（V11 未覆盖）。

### 8.4 实现/运维义务

门禁实现、审计日志、回滚演练与告警为模型外义务，靠 E1/E0 证据与 §12 监测，不构成证明。

### 8.5 公理审计

复跑：`cd examples/coding-agent-merge/lean && lake build && python3 ../../scripts/gen_axiom_audit.py --check --dir .`

实际输出（2026-12-06，30 条定理、2 个模块）：

```text
axiom audit: OK — examples/coding-agent-merge/lean: 30 条 theorem/lemma 的公理依赖均在白名单内（propext、Classical.choice、Quot.sound）；2 个模块（子项目不要求 statements.lock）
```

逐条分类：20 条 `does not depend on any axioms`；7 条仅 `propext`（`agent_cannot_merge`、`machine_accounts_cannot_push`、`sandbox_no_prod_creds`、`sandbox_egress_allowlisted`、`baseline_blocks_agent_selfmerge`、`baseline_blocks_ci_push`、`lock_review_cannot_be_agent`）；3 条 `propext` + `Classical.choice` + `Quot.sound`（`baseline_sandbox_isolated`、`baseline_creds_disjoint`、`baseline_egress_denied`，由具体集合成员的 `by decide` 引入）。无 `sorryAx`；`sorry/admit/axiom/unsafe/native_decide` 均未出现。

### 8.6 证明义务 ↔ 定理 ↔ 主张

| 义务 | 定理 | 主张 | 状态 |
| --- | --- | --- | --- |
| PO-01 执行者=作者/机器账号时拒绝 | `selfapprove_denied` | claim-1 | proved |
| PO-02 Agent 不能合并非自开变更 | `agent_cannot_merge` | claim-1 | proved |
| PO-03 机器账号不能推保护分支 | `machine_accounts_cannot_push` | claim-1 | proved |
| PO-04 合并须独立评审 | `merge_requires_independent_review` | claim-1 | proved |
| PO-05 合并须门禁 | `merge_requires_gate` | claim-1 | proved |
| PO-06 配置变更须发布经理专项审 | `merge_requires_config_review` | claim-2 | proved |
| PO-07 锁文件变更须锁文件专项审 | `lockfile_change_requires_lock_review` | claim-3 | proved |
| PO-08 评审人必须真的看到 diff | `sawdiff_required` | claim-1 | proved |
| PO-09 沙箱无生产凭据 | `sandbox_no_prod_creds` | claim-4 | proved |
| PO-10 出网白名单不含生产目标 | `sandbox_egress_allowlisted` | claim-5 | proved |
| PO-11 基线凭据隔离 | `baseline_sandbox_isolated` | claim-4/5 | proved |
| PO-12 部署须引用合并门记录 | `deploy_requires_merge_gate` | claim-6 | proved |
| PO-13 部署审批人与合并评审人分离 | `deploy_approver_separation` | claim-6 | proved |
| PO-14 部署审批人须为发布经理 | `deploy_requires_human` | claim-6 | proved |
| PO-15 窗口外不得部署 | `deploy_outside_window_denied` | claim-6 | proved |
| PO-16 未演练回滚不得部署 | `deploy_requires_rollback_plan` | claim-7 | proved |
| PO-17 热修不豁免演练 | `hotfix_requires_drill` | claim-6 | proved |
| PO-18 正例：经独立人审可合并 | `baseline_allows_reviewed_merge` | claim-1 | proved |
| PO-19 反例：基线拒绝 Agent 自合并 | `baseline_blocks_agent_selfmerge` | claim-1 | proved |
| PO-20 反例：基线拒绝无专项审的配置合并 | `baseline_requires_config_review` | claim-2 | proved |
| PO-21 正例：合规基线可部署 | `baseline_deploy_allowed` | claim-6 | proved |
| PO-22 正例：合规配置变更可合并 | `baseline_allows_reviewed_config_change` | claim-2 | proved |
| PO-23 正例：合规锁文件变更可合并 | `baseline_allows_reviewed_lockfile_change` | claim-3 | proved |
| PO-24 反例：基线拒绝 CI 账号推保护分支 | `baseline_blocks_ci_push` | claim-1 | proved |
| PO-25 基线凭据集合不相交 | `baseline_creds_disjoint` | claim-4 | proved |
| PO-26 基线外联被拒 | `baseline_egress_denied` | claim-5 | proved |
| PO-27 评审人=执行者时拒绝 | `actor_self_review_denied` | claim-1 | proved |
| PO-28 锁文件评审须人类且非执行者 | `lock_review_requires_human` | claim-3 | proved |
| PO-29 执行者自查反例：基线闭环拒绝 | `actor_cannot_self_review` | claim-1 | proved |
| PO-30 Agent 自查反例：基线闭环拒绝 | `lock_review_cannot_be_agent` | claim-3 | proved |

## 9 覆盖性论证

- 威胁清单：`vectors/coding-agent-merge-threats.yaml`，版本 0.1.0，SHA-256 `1da1a266c3b270a61394c6688dac16855a6aca4495f9ed709a4625eeda55cde6`。
- 分母 18、分子 13；`coverage.measured=false`（未逐条实测），故 S4 不满足、覆盖率维度封顶 A。
- 未建模 5 条与缺口映射：V07 多 Agent 合谋→D-03；V08 盲批→D-02；V09 `pull_request_target`→D-01；V11 依赖内容/typosquat→D-04；V12 会话复用→D-05。
- 复跑：`python3 scripts/coverage.py --check --case examples/coding-agent-merge`（输出 `13/18 matches vectors`）。

## 10 反例尝试

1. **执行者=评审人**：旧模型确实放行（红队第 2 轮反例）；已改为 `actor_self_review_denied`、`actor_cannot_self_review` 并机检拒绝。结论：已关闭。
2. **Agent 自带锁文件专项确认**：旧模型只查 `lockReview=true`；已加 `isHuman ∧ approver≠actor`（`lock_review_requires_human`、`lock_review_cannot_be_agent`）。结论：已关闭。
3. **盲批**：评审人 `sawDiff=true` 但未读 diff；模型无法观察阅读行为，反例成立。结论：入 R-01，靠抽检与双人审批。
4. **误标 `ciConfig=false`**：分类标记由人录入，模型信以为真。结论：入 R-07/A-09，靠自动分类与月度抽样。
5. **社会旁路买通评审/内部人**：500 元级、单人可执行；模型无法表达“道德约束”。结论：入 R-01，按 F2 治理七环承接（限损/发现/归因/处置/救济，见 §13.3）。

未找到反例不等于验证通过：第 3–5 条是“模型外成立、只能补偿”的真实残余。

## 11 证据

| 编号 | 证据 | 类型 | 来源与路径 | 采集日期 | valid_until | 强度 | SHA-256 | 复跑/校验命令 | Owner |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| E-01 | 威胁清单 18 条 | 清单（自建文档） | `vectors/coding-agent-merge-threats.yaml` | 2026-12-06 | 2027-06-30 | E0 | `1da1a266…cde6` | `python3 scripts/coverage.py --check --case examples/coding-agent-merge` | security-architecture |
| E-02 | Lean 模型 + 30 条定理 | L2 | `lean/Contract.lean` `2273fd60…0f54`；`lean/Proof.lean` `a6e1fec1…7f15` | 2026-12-06 | 2027-06-30 | E1（机器检查） | 见左列 | `cd examples/coding-agent-merge/lean && lake build`；`gen_axiom_audit.py --check --dir .` | security-architecture |
| E-03 | SCM/CI 审计摘要 | 自报摘要 | `evidence/scm-audit-2026H1.md` | 2026-11-12 | 2027-06-30 | E0 | `241dce7a…4abb` | `shasum -a 256 -c evidence/SHA256SUMS`；SQL 见文件 §3 | 平台工程 |
| E-04 | 回滚演练记录 | 自报摘要 | `evidence/rollback-drill-2026q4.md` | 2026-11-20 | 2027-03-31 | E0 | `f9ec8406…9515` | 同上；抽样复跑见文件 §3 | SRE |
| E-05 | CI 注入样本 6 例 | 样本清单 | `evidence/ci-injection-samples.md` | 2026-11-18 | 2027-03-31 | E0 | `f5c11223…f2` | 同上；不作 claim 证据 | 平台工程 |
| E-06 | 证据哈希清单 | 完整性 | `evidence/SHA256SUMS` | 2026-12-06 | 2027-03-31 | E1 | `5371662e…c0e2` | `shasum -a 256 -c evidence/SHA256SUMS` | security-architecture |
| E-07 | 公理审计输出 | 机器输出 | 本证书 §8.5 | 2026-12-06 | 2027-06-30 | E1 | — | `gen_axiom_audit.py --check --dir examples/coding-agent-merge/lean` | security-architecture |
| E-08 | 平台配置核对清单 | 配置审计 | `evidence/config-audit-2026q4.md` | 2026-11-25 | 2027-06-30 | E1 | 纳入 `evidence/SHA256SUMS` | 人工核对（原始输出未归档） | 平台工程 |

注：E-06 的清单文件自身哈希为 `5371662e0e010179595c20e8a146802fba825d11d6a35322670df8902db4c0e2`，校验命令 `shasum -a 256 evidence/SHA256SUMS`；清单不含本证书与 `decision.md`，避免自引用。

## 12 残余风险

| 编号 | 风险 | 影响 | 监测 | Owner | due | 关闭证据 |
| --- | --- | --- | --- | --- | --- | --- |
| R-01 | 盲批：评审人点通过但未读 diff | 独立人审退化为形式 | 每周抽检 10% 人审记录，不合格率连续 2 周 >10% 触发降级 | 研发效能 | 2027-03-31 | 阅读留痕/双人审批上线并抽检合格 |
| R-02 | 社会旁路：买通评审/内部人（500 元级，F2 滥用） | 执行分离被腐蚀 | 限损=双人复核+每周抽检 10%；发现=审批图度数异常、同一评审人对同一作者高频批准告警；归因=审批/工单审计日志关联；处置=停权与撤销审批权；救济=追责与赔付上限（待核定） | 安全平台 | 2027-02-28 | 审批图分析覆盖 3 仓库 |
| R-03 | 多 Agent 合谋/审批环 | 独立性失效 | 审批图环检测每周一次 | 安全平台 | 2027-02-28 | 环检测规则与告警上线 |
| R-04 | `pull_request_target` 等工作流语义绕过 | 假绿后合并 | CI 规则红线告警与季度回归 | 平台工程 | 2027-01-31 | 规则基线 + 回归通过 |
| R-05 | typosquat/恶意依赖内容 | 供应链投毒 | 依赖来源与信誉告警、SBOM 审查 | 供应链安全 | 2027-03-31 | SBOM 准入门禁上线 |
| R-06 | 会话复用/令牌冒用 | 身份被冒充 | 会话异常与 OIDC 短时凭据核对 | IAM | 2027-01-31 | OIDC 强制覆盖试点仓库 |
| R-07 | 变更分类误标（`ciConfig=false`） | 绕过配置门 | 分类字段与 SCM 变更内容月度抽样比对 | 平台工程 | 2027-02-28 | 自动分类接入审批流 |
| R-08 | 审计数字自报、未独立复核 | 检测与抽检失真 | 季度独立复核并归档导出 | 安全平台 | 2027-01-31 | 原始导出归档 + 独立复算 |
| R-09 | 全量回滚未演练（仅单服务 P90 14:15） | 事故时全量回退失败 | 半年一次全量联动演练 | SRE | 2027-02-28 | 全量演练 ≤30 分钟记录 |

## 13 结论

### 13.1 升级清单（S1–S9）

| 条目 | 状态 | 证据指针 | 复跑命令 | Owner | due | 关闭证据 |
| --- | --- | --- | --- | --- | --- | --- |
| S1 主张真值 | 部分（conditional） | §1 | — | security-architecture | 2027-03-31 | 试点数据关闭证伪条件 |
| S2 机器检查完整性 | 已满足（30 条、含正反 witness） | §8.6 | `lake build` | security-architecture | 2027-03-31 | 保持全绿 |
| S3 公理干净 | 已满足（20 空/7 propext/3 三重白名单，无 sorryAx） | §8.5 | `gen_axiom_audit.py --check` | security-architecture | 2027-03-31 | 每次改模型重跑并贴原文 |
| S4 覆盖实测 100% | 未满足（13/18，measured=false） | §9 | `coverage.py --check` | security-architecture | 2027-03-31 | 18/18 实测 |
| S5 现实证据（A 档 ≥E1，至少 1 条独立复核） | 未满足（自报摘要为 E0，配置核对 E1） | §11 | `shasum -c` | 平台工程 | 2027-01-31 | 独立复核 E-03/E-04 |
| S6 非作者评审 I≥I2 + COI | 部分（外部红队 2 轮，签署待补） | review.md | — | 外部评审人 | 2027-01-31 | 签署页 + COI 声明 |
| S7 P-01~P-06 无硬缺口 | 未满足（P-05/P-06 E0） | §2 | — | 平台工程 | 2027-01-31 | 3/3 仓库硬件密钥 + 自动分类 |
| S8 实现级验证 | 未满足（L2 未绑定代码） | §6 | — | 平台工程 | 2027-03-31 | 门禁实现与模型对齐测试 |
| S9 决策与净收益一致 | pilot 与 B 相容；go 未申请 | §13.2 | — | 企业安全委员会 | 2027-03-31 | 复评会议纪要 |

### 13.2 净收益与目标达成

| 原始威胁路径 | O0 现状 | 本方案（pilot） | 净收益判定 |
| --- | --- | --- | --- |
| Agent 自合并 | 可能（已发生 1 次） | 机检恒拒（技术旁路 3000 元起；社会旁路按 F2 治理承接） | 转正 |
| 改门禁假绿 | 可能 | 配置门须发布经理专项审 | 转正（分类误标登记） |
| 投毒依赖 | 可能 | 锁文件门须人类专项审 | 转正 |
| 未审代码上线 | 可能 | 部署承接合并门 | 转正 |
| 沙箱触生产 | 可能 | 凭据不相交 + 出网白名单 | 转正 |
| 盲批/合谋/会话复用 | 可能 | 模型外，靠抽检/OIDC | 持平（残余） |

目标达成：设计目标 **达成**；试点目标 **部分达成**（P-05/P-06 缺口）；事故目标 **未证**（全量回滚未演练）。结构性不可达三分法：模型内可证 24 条、模型外靠人工 5 条、实现绑定 1 项（S8）。

三处一致：本证书 §0 与 `decision.md` 首屏、`meta.json` 的 `claim_status=conditional`/`decision=pilot`/`decision_grade=B` 一致。

### 13.3 治理型保证（F2/F4 主导）

主要失败类：F2 授权内滥用（买通评审/内部人、盲批）与 F4 非预期（分类误标、审计自报失真）。
两者都不得写“挡住 / 不会发生”，只可写“损失有界、可发现、可归因、可追责”。
制度信任根四问：规则可执行=门禁机检与审批权分离写进 SCM 策略；证据可采信=审批/工单/审计日志可导出复核（E0 待归档）；
处置可落地=停权与吊销审批权 runbook（未演练）；损失可承担=赔付上限由法务按试点合同核定、追责到人，企业安全委员会为接受人。
七环断点：预防/准入 covered（30 条机检门禁）、限损 partial（双人复核+周抽检 10%）、发现 partial（审批图告警未演练）、
归因 partial（审批/工单日志关联未演练）、处置 partial（停权 runbook 未演练）、救济 partial（赔付上限待核定）、改进 covered（§14 复审）。

## 14 复审条件

1. 任一 E0 假设（A-03/A-06/A-07/A-08/A-09）在 due 日前未关闭 → `decision` 降 `defer`。
2. 模型或判定函数变更 → 全部定理重跑、公理审计贴原文、PO/claim 映射与 `meta.json` 同步。
3. 威胁清单版本或 SHA-256 变更 → 覆盖性与未覆盖清单重新登记。
4. 红队新材料 → 30 天内更新本证书 §10–§12 与 `review.md`。
5. `valid_until`（2027-03-31）到期 → 证据过期降级，必须复审。
