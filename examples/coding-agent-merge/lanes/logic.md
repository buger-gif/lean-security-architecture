# 逻辑车道：模型、判定函数与证明义务

> 对应 `lean/Contract.lean`、`lean/Proof.lean` 与 `proof-certificate.md` §6/§8。证明强度 L2（模型层穷尽枚举 + Lean kernel 机检），不与生产代码绑定。

## 1 模型分层

| 层 | 内容 | 说明 |
| --- | --- | --- |
| 主体 | `Principal`（agent/developer/reviewer/releaseMgr/ci/gate）+ `isHuman` | 执行者身份是可判定的输入 |
| 变更 | `Change`{author, protectedBranch, ciConfig, dependencyLock} | 内容标记让「配置类/锁文件类变更」可被门禁区分 |
| 评审 | `Review`{approver, sawDiff, configReview, lockReview} | 区分普通评审与配置/锁文件专项评审 |
| 策略 | `Policy`{branchProtection, ciGate, humanReview, configGate, lockfileGate, deployWindow, rollbackDrill} | 开关可被单独关掉用于反例对比 |
| 请求 | `MergeReq`{actor, change, reviews}、`DeployCtx`{approver, change, mergeReviews, windowOpen, drillDone, hotfix} | 执行者与内容分离 |
| 边界 | `credVisible`、`pathReachable`（结构递归）、`noCredOverlap`、`noProdEgress` | 集合关系而非布尔开关 |

## 2 核心判定

```lean
def independent (c : Change) (r : Review) : Bool :=
  r.sawDiff = true && r.approver ≠ c.author && isHuman r.approver = true

def mergeAllowed (p : Policy) (m : MergeReq) : Bool :=
  p.branchProtection = true && p.ciGate = true && p.humanReview = true &&
  m.actor ≠ m.change.author && isHuman m.actor = true &&
  m.reviews.any (independent m.change) &&
  (m.change.ciConfig = false || (p.configGate = true && configReviewed m.reviews)) &&
  (m.change.dependencyLock = false || (p.lockfileGate = true && lockReviewed m.reviews))

def deployAllowed (p : Policy) (d : DeployCtx) : Bool :=
  p.deployWindow = true && d.windowOpen = true &&
  deployApproverSeparated d && mergeRecordPresent d &&
  p.rollbackDrill = true && (d.hotfix = false || d.drillDone = true)
```

要点（红队 R1-01/R1-02 的修复点）：

1. `mergeAllowed` 读取 `ciConfig`/`dependencyLock`，配置变更必须有发布经理 `configReview`，普通独立人审不能替代。
2. `mergeAllowed` 有显式执行者 `actor`，并要求 ≠ 作者且为人；机器账号同时被 `pushAllowed` 拒绝。
3. `deployAllowed` 通过 `mergeRecordPresent` 要求「存在同变更、同评审集合且 `mergeAllowed` 为真的合并记录」；部署上下文只携带合并记录与审批人，不再携带任意审批人字段。
4. `deployApproverSeparated` 要求部署审批人是发布经理且不等于**任一**合并评审人。
5. 沙箱定理从布尔恒真改为集合关系：`credVisible` 递归检查凭据可见性，`noCredOverlap`/`noProdEgress` 检查集合不相交。

## 3 不变量 ↔ 定理

| 不变量 | 定理 | 信息量 |
| --- | --- | --- |
| 生成与执行分离 | `selfapprove_denied`、`agent_cannot_merge` | 禁自批 + 禁机器执行 |
| 执行者必须是发布经理 | `machine_accounts_cannot_push` | 保护分支 push 白名单化 |
| 门禁与内容门 | `merge_requires_gate`、`merge_requires_config_review`、`lockfile_change_requires_lock_review` | 改 CI/CODEOWNERS/锁文件须专项确认 |
| 评审不可缺 | `merge_requires_independent_review`、`sawdiff_required` | 至少一名独立人审且声明看过 diff |
| 沙箱边界 | `sandbox_no_prod_creds`、`sandbox_egress_allowlisted` | 凭据/出网集合不相交 |
| 部署承接合并门 | `deploy_requires_merge_gate`、`deploy_approver_separation`、`deploy_requires_human`、`deploy_outside_window_denied` | 部署不可绕过合并记录、审批分离、窗口与角色约束 |
| 回滚可用 | `deploy_requires_rollback_plan`、`hotfix_requires_drill` | 未演练回滚恒拒，热修不豁免 |
| 区分力 | `baseline_allows_reviewed_merge`、`baseline_deploy_allowed`、`baseline_allows_reviewed_config_change`、`baseline_allows_reviewed_lockfile_change` 等 9 条基线定理 | 证明不是「恒拒空型证明」 |

## 4 证明策略

- 全部为构造性/结构性证明：`rfl`、`by simp [def, hyp]`、`by decide`、列表结构归纳；不使用 `sorry`/`admit`/`axiom`/`unsafe`/`native_decide`。
- 公理审计实测（2026-12-06）：30 条定理中 20 条无公理依赖，7 条仅 `propext`，3 条为 `propext` + `Classical.choice` + `Quot.sound`（基线集合的具体成员否证由 `by decide` 引入），均在 `assets/lean/allowed-axioms.txt` 白名单内。
- 复跑：`cd examples/coding-agent-merge/lean && lake build && python3 ../../scripts/gen_axiom_audit.py --check --dir .`

## 5 建模边界

- 不建模：多 Agent 合谋的图级独立性、评审阅读深度、workflow 语义、依赖包内容信誉、会话冒用、全量回滚、生产事故率（见 `proof-certificate.md` §6）。
- 未覆盖向量 V07/V08/V09/V11/V12 已登记 `meta.deficit`，补偿控制见 `lanes/attack.md` §3。
