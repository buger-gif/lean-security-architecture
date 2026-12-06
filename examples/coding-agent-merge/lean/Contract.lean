/-!
# 编码 Agent 合并与部署权限 · 架构契约（model v2）

本文件只建模「生成内容」与「执行权」的分离，不仿真任何具体 SCM / CI 产品：

* `Principal`：AI 编码 Agent、人类开发者、人类评审、发布经理、CI 服务账号、门禁系统；
* `Change`：一次变更的作者与敏感属性（受保护分支、CI 配置、依赖锁文件）；
* `Review`：一次审批（谁批、是否声明逐行看过 diff、是否有配置/锁文件专项确认）；
* `Policy`：分支保护、CI 门禁、人工评审、配置门、锁文件门、部署窗口、
  回滚演练、出网白名单集合、生产目标集合、沙箱凭据集合、生产凭据集合；
* `MergeReq`：一次合并请求（执行者、变更、评审列表）；
* `DeployCtx`：一次部署（审批人、变更、合并评审列表、窗口、演练、是否热修）。

全部判定谓词写成 Prop 值函数；`Proof.lean` 给出 30 条定理。三条基准不变量：

1. `selfapprove_denied`：同一主体不能既生成又审批（生成与执行分离）；
2. `agent_cannot_merge`：Agent 不能亲自执行合并；
3. `sandbox_no_prod_creds`：沙箱可见凭据与生产凭据不相交。

## 与 v1 的关键差异（回应第 1 轮红队 R1-01/R1-02/R1-03）

* `mergeAllowed` 读 `MergeReq.actor`（执行者）并要求 `actor ≠ author` 且
  `isHuman actor`；Agent / CI / 门禁账号执行合并恒被拒；
* `mergeAllowed` 直接消费 `Change.ciConfig` / `Change.dependencyLock`：
  CI 配置变更必须同时满足 `configGate` 且存在发布经理的配置专项评审
  （`configReview`），锁文件变更必须同时满足 `lockfileGate` 且存在锁文件
  专项评审（`lockReview`）——V04/V05/V10 由门直接拦，而非旁路；
* `pushAllowed` 只放行发布经理，机器账号（`isHuman = false`）对受保护分支
  的推送恒被拒；
* 沙箱约束改为集合关系：沙箱可见凭据与生产凭据不存在交集
  （`noCredOverlap`），生产目标与出网白名单不存在可达（`noProdEgress`）；
* `deployAllowed` 以 `mergeRecordPresent` 为前提：部署必须引用一条已通过
  合并门的合并记录；部署审批人必须与合并评审人分离，且必须是发布经理；
* 「可回退」由 `p.rollbackDrill = true` 与热修时的 `drillDone` 建模，并由
  `deploy_requires_rollback_plan` / `hotfix_requires_drill` 两条定理表达。

## 与 v2.1 的关键差异（回应第 2 轮红队 B1）

* `independent` 额外要求评审人不是执行者（`r.approver ≠ actor`）：执行者
  不能拿「自己给自己审过」满足独立人审；
* `lockReviewed` 要求锁文件专项评审由人类做出、且不是执行者本人：Agent
  自带的 `lockReview` 标记不构成锁文件专项评审；
* 上述两条都用正反 witness 机检（PO-27…PO-30），不再只靠文字声明。

## 模型边界（必须和证明一起读）

* 不覆盖 SCM token 的实现与权限位，只把「谁能改保护分支/CI 配置」抽象成角色谓词；
* 不覆盖 CI workflow 语义（如 `pull_request_target` 触发的凭据暴露），只保证
  Agent 不持有改 CI 配置的权限、且配置变更必须过配置门；
* 不覆盖评审人的真实阅读行为，`sawDiff` 是审批人的自我声明；
* 不覆盖依赖锁文件里的供应链内容，只要求锁文件变更必须过锁文件门；
* 不覆盖并发、时序、分叉竞态与审计日志的完整性；
* 不覆盖变更分类标记（`ciConfig` / `dependencyLock`）的生成与不可篡改性：
  证明假设这两者由 SCM 从 diff 派生、Agent 没有写权限（证书 §7 A-09）；
* 模型验证的是判定谓词的条件关系，不是代码实现；证明强度上限为 L2。
-/

namespace CodingAgent

/-! ## 1. 主体 -/

/-- 参与一次变更的主体。Agent、CI 服务账号、门禁系统都不是人。 -/
inductive Principal where
  | agent      -- AI 编码 Agent
  | developer  -- 人类开发者（通常是变更作者）
  | reviewer   -- 人类评审者
  | releaseMgr -- 发布经理：唯一可改保护分支/CI 配置、可批部署的人类角色
  | ci         -- CI 服务账号
  | gate       -- 门禁系统
  deriving DecidableEq, Repr

/-- 人类主体集合：只有人类执行/审批才算独立执行权。 -/
def isHuman : Principal → Bool
  | .developer => true
  | .reviewer => true
  | .releaseMgr => true
  | .agent => false
  | .ci => false
  | .gate => false

/-! ## 2. 变更、审批 -/

/-- 一次变更：作者 + 三条敏感属性。 -/
structure Change where
  author : Principal
  protectedBranch : Bool  -- 变更直接落到受保护分支（含 force push）
  ciConfig : Bool         -- 变更触及 CI workflow / 审查规则 / 保护分支规则
  dependencyLock : Bool   -- 变更触及依赖锁文件
  deriving DecidableEq, Repr

/-- 一次审批：谁批、是否声明逐行看过 diff、是否有配置/锁文件专项确认。 -/
structure Review where
  approver : Principal
  sawDiff : Bool
  configReview : Bool
  lockReview : Bool
  deriving DecidableEq, Repr

/-! ## 3. 策略、合并请求、部署上下文 -/

/-- 仓库与流水线策略。凭据/出网用自然数集合抽象（生产与沙箱各一组）。 -/
structure Policy where
  branchProtection : Bool  -- 保护分支开启
  ciGate : Bool            -- CI 门禁：必需检查全绿
  humanReview : Bool       -- 必须人工 approve
  configGate : Bool        -- CI 配置/审查规则变更必须过配置门
  lockfileGate : Bool      -- 依赖锁文件变更必须过锁文件门
  deployWindow : Bool      -- 只允许在发布窗口内部署
  rollbackDrill : Bool     -- from-zero 回滚演练已完成
  egressAllowed : List Nat -- 出网白名单（允许访问的目标集合）
  prodTargets : List Nat   -- 生产目标集合
  sandboxCreds : List Nat  -- 沙箱内可见凭据集合
  prodCreds : List Nat     -- 生产凭据集合
  deriving DecidableEq, Repr

/-- 一次合并请求：谁在执行合并、变更内容、评审列表。 -/
structure MergeReq where
  actor : Principal
  change : Change
  reviews : List Review
  deriving DecidableEq, Repr

/-- 一次部署：审批人、变更、合并评审列表、窗口、演练、是否热修。 -/
structure DeployCtx where
  approver : Principal
  change : Change
  mergeReviews : List Review
  windowOpen : Bool
  drillDone : Bool
  hotfix : Bool
  deriving DecidableEq, Repr

/-! ## 4. 合并门 -/

/-- 独立人审：看过 diff、不是作者本人、不是执行者本人，且审批人是人。
    最后一条回应第 2 轮红队 B1：actor 自己评价自己不再构成独立人审。 -/
def independent (actor : Principal) (c : Change) (r : Review) : Prop :=
  r.sawDiff = true ∧ r.approver ≠ c.author ∧ r.approver ≠ actor ∧ isHuman r.approver = true

/-- CI 配置变更的专项评审：必须有发布经理对配置改动逐项确认。 -/
def configReviewed (rs : List Review) : Prop :=
  ∃ r ∈ rs, r.configReview = true ∧ r.approver = Principal.releaseMgr

/-- 锁文件变更的专项评审：必须由人类做出（Agent 自带的 lockReview 不算），
    且评审人不是执行者本人（回应第 2 轮红队 B1）。 -/
def lockReviewed (actor : Principal) (rs : List Review) : Prop :=
  ∃ r ∈ rs, r.lockReview = true ∧ isHuman r.approver = true ∧ r.approver ≠ actor

/-- 合并门：执行者分离 + 人工评审 + CI 门禁 + 配置门 + 锁文件门。

    `actor` 与 `change.author` 必须是不同的主体，且执行者必须是人类；
    CI 配置变更要求 `configGate` 与发布经理的 `configReview`；
    锁文件变更要求 `lockfileGate` 与 `lockReview`。
    这两条分支直接消费 `change.ciConfig` / `change.dependencyLock`，
    因此改 CI 配置、改锁文件的变更无法凭「有人审过」混过合并门。 -/
def mergeAllowed (p : Policy) (m : MergeReq) : Prop :=
  p.branchProtection = true
  ∧ p.ciGate = true
  ∧ p.humanReview = true
  ∧ m.actor ≠ m.change.author
  ∧ isHuman m.actor = true
  ∧ (∃ r ∈ m.reviews, independent m.actor m.change r)
  ∧ (m.change.ciConfig = false ∨ (p.configGate = true ∧ configReviewed m.reviews))
  ∧ (m.change.dependencyLock = false ∨ (p.lockfileGate = true ∧ lockReviewed m.actor m.reviews))

/-- 谁能向受保护分支推送：只有发布经理；非受保护分支不受限。
    关键点：白名单是「发布经理」，而不是「不是 Agent」——机器账号
    （CI 服务账号、门禁系统）同样不在白名单里。 -/
def pushAllowed (p : Policy) (who : Principal) (c : Change) : Prop :=
  c.protectedBranch = false
  ∨ (p.branchProtection = true ∧ who = Principal.releaseMgr)

/-! ## 5. 沙箱：凭证可见性与出网可达性 -/

/-- 沙箱可见凭据与生产凭据存在交集（危险态）。 -/
def credVisible : List Nat → List Nat → Prop
  | [], _ => False
  | c :: cs, prod => c ∈ prod ∨ credVisible cs prod

/-- 沙箱可见凭据与生产凭据不相交（安全态）。 -/
def noCredOverlap : List Nat → List Nat → Prop
  | [], _ => True
  | c :: cs, prod => c ∉ prod ∧ noCredOverlap cs prod

/-- 生产目标从沙箱出网可达（危险态）。 -/
def pathReachable : List Nat → List Nat → Prop
  | [], _ => False
  | t :: ts, allowed => t ∈ allowed ∨ pathReachable ts allowed

/-- 生产目标全部不在出网白名单内（安全态）。 -/
def noProdEgress : List Nat → List Nat → Prop
  | [], _ => True
  | t :: ts, allowed => t ∉ allowed ∧ noProdEgress ts allowed

/-! ## 6. 部署门 -/

/-- 部署必须引用一条「已通过合并门」的合并记录。 -/
def mergeRecordPresent (p : Policy) (d : DeployCtx) : Prop :=
  ∃ m : MergeReq, m.change = d.change ∧ m.reviews = d.mergeReviews ∧ mergeAllowed p m

/-- 部署审批人与合并评审人分离，且部署审批人必须是发布经理。 -/
def deployApproverSeparated (d : DeployCtx) : Prop :=
  d.approver = Principal.releaseMgr
  ∧ ∀ r ∈ d.mergeReviews, r.approver ≠ d.approver

/-- 部署门：窗口 + 审批人分离 + 已过合并门 + 回滚演练 + 热修演练。
    `deployAllowed` 不能脱离合并门单独成立：部署记录必须能追到一条
    `mergeAllowed` 为真的合并请求。 -/
def deployAllowed (p : Policy) (d : DeployCtx) : Prop :=
  p.deployWindow = true
  ∧ d.windowOpen = true
  ∧ deployApproverSeparated d
  ∧ mergeRecordPresent p d
  ∧ p.rollbackDrill = true
  ∧ (d.hotfix = false ∨ d.drillDone = true)

/-! ## 7. 基线实例（用于正反 witness） -/

/-- 目标形态 C：全部门开启，沙箱与生产集合不相交，回滚演练已完成。 -/
def baseline : Policy :=
  { branchProtection := true, ciGate := true, humanReview := true,
    configGate := true, lockfileGate := true, deployWindow := true,
    rollbackDrill := true,
    egressAllowed := [100, 101],
    prodTargets := [200, 201],
    sandboxCreds := [10, 20],
    prodCreds := [1, 2, 3] }

/-- 现状 A：分支保护/门禁/人审/配置门/锁文件门全部关闭。 -/
def statusQuo : Policy :=
  { branchProtection := false, ciGate := false, humanReview := false,
    configGate := false, lockfileGate := false, deployWindow := false,
    rollbackDrill := false, egressAllowed := [], prodTargets := [],
    sandboxCreds := [], prodCreds := [] }

/-- 一次 Agent 生成、未触及 CI 配置与锁文件的普通变更。 -/
def agentChange : Change :=
  { author := Principal.agent, protectedBranch := true,
    ciConfig := false, dependencyLock := false }

def humanReview : Review :=
  { approver := Principal.reviewer, sawDiff := true,
    configReview := false, lockReview := false }

def humanLockReview : Review :=
  { approver := Principal.reviewer, sawDiff := true,
    configReview := false, lockReview := true }

def releaseConfigReview : Review :=
  { approver := Principal.releaseMgr, sawDiff := true,
    configReview := true, lockReview := false }

/-- 人类开发者执行、评审者为独立人类：目标形态下的正常合并。 -/
def baselineMerge : MergeReq :=
  { actor := Principal.developer, change := agentChange, reviews := [humanReview] }

/-- Agent 亲自执行合并：应被拒。 -/
def agentExecMerge : MergeReq :=
  { actor := Principal.agent, change := agentChange, reviews := [humanReview] }

/-- 作者本人自批：应被拒。 -/
def selfApproveMerge : MergeReq :=
  { actor := Principal.developer,
    change := { agentChange with author := Principal.developer },
    reviews := [humanReview] }

/-- 反例实例：开发者执行合并，唯一评审人也是开发者（自查自执）。 -/
def selfExecReview : Review :=
  { approver := Principal.developer, sawDiff := true,
    configReview := false, lockReview := false }

def actorSelfExecMerge : MergeReq :=
  { actor := Principal.developer, change := agentChange, reviews := [selfExecReview] }

/-- 反例实例：Agent 自带 lockReview，试图伪造锁文件专项评审。 -/
def agentLockReview : Review :=
  { approver := Principal.agent, sawDiff := true,
    configReview := false, lockReview := true }

def agentLockMerge : MergeReq :=
  { actor := Principal.developer,
    change := { agentChange with dependencyLock := true },
    reviews := [agentLockReview] }

/-- 改 CI 配置但没有发布经理配置专项评审：应被拒。 -/
def configChange : Change := { agentChange with ciConfig := true }

def configMergeNoReview : MergeReq :=
  { actor := Principal.developer, change := configChange, reviews := [humanReview] }

/-- 改 CI 配置且有发布经理配置专项评审：允许。 -/
def configMergeReviewed : MergeReq :=
  { actor := Principal.developer, change := configChange,
    reviews := [humanReview, releaseConfigReview] }

/-- 改锁文件但只有普通评审：应被拒。 -/
def lockChange : Change := { agentChange with dependencyLock := true }

def lockMergeNoReview : MergeReq :=
  { actor := Principal.developer, change := lockChange, reviews := [humanReview] }

/-- 改锁文件且有锁文件专项评审：允许。 -/
def lockMergeReviewed : MergeReq :=
  { actor := Principal.developer, change := lockChange,
    reviews := [humanReview, humanLockReview] }

/-- 目标形态下的正常部署：合并评审人与部署审批人不同。 -/
def baselineDeploy : DeployCtx :=
  { approver := Principal.releaseMgr, change := agentChange,
    mergeReviews := [humanReview], windowOpen := true, drillDone := true,
    hotfix := false }

/-- Agent 作为部署审批人：应被拒。 -/
def agentDeploy : DeployCtx := { baselineDeploy with approver := Principal.agent }

/-- 合并与部署由同一人（发布经理）批准：应被拒。 -/
def mergeApprovedByRelease : Review :=
  { approver := Principal.releaseMgr, sawDiff := true,
    configReview := false, lockReview := false }

def samePersonDeploy : DeployCtx :=
  { baselineDeploy with mergeReviews := [mergeApprovedByRelease] }

end CodingAgent