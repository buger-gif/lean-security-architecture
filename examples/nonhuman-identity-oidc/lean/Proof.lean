/-
  CASE 3 证明义务实现（PO-01..PO-21），映射见 ../proof-certificate.md §8。

  本文件只证两件事：
    1. 收紧后的 prodPolicy 对真实 sub 三种编码（branch / environment / pull_request）
       的判定符合主张：main 分支 job 与 production environment job 放行，
       fork PR 与 feature 分支拒绝；
    2. 历史宽策略（repo 通配、ref 前缀）确实会放行 fork PR 冒用，audience 通配 /
       issuer 不校验、离线路径确实会放行——这些是“反例定理”，用来证明风险真实存在，
       而不是用收紧后的策略证明收紧前的风险已被挡住（红队 R1）。

  不证明什么：不证明云侧策略未被漂移（D-01）、不证明 runner 隔离（D-03）、
  不证明检测有效（AC-06 asserted）、不证明吊销在分布式系统 5 分钟达成（D-04）。
-/
import Contract

namespace Oidc

/-! ## 一、收紧后策略对真实 sub 编码的判定（正例） -/

/-- PO-01：fork PR 的 sub 是 `pull_request`，收紧后的 prodPolicy 拒绝。 -/
theorem fork_cannot_get_prod : exchange prodPolicy forkPrClaims = .deny := by
  decide

/-- PO-02：main 分支 job 的真实 sub 只有 ref、没有 environment，prodPolicy 放行。 -/
theorem main_can_get_prod : exchange prodPolicy mainBranchClaims = .allow := by
  decide

/-- PO-03：production environment job 的真实 sub 只有 environment、没有 ref，prodPolicy 放行。 -/
theorem env_job_can_get_prod : exchange prodPolicy envProductionClaims = .allow := by
  decide

/-- PO-04：audience 不符的 claims 被 prodPolicy 拒绝。 -/
theorem foreign_audience_denies : exchange prodPolicy foreignAudienceClaims = .deny := by
  decide

/-- PO-05：issuer 仿冒的 claims 被 prodPolicy 拒绝。 -/
theorem foreign_issuer_denies : exchange prodPolicy foreignIssuerClaims = .deny := by
  decide

/-- PO-06：非 main 分支（feature）job 被 prodPolicy 拒绝。 -/
theorem feature_branch_denies : exchange prodPolicy featureBranchClaims = .deny := by
  decide

/-! ## 二、放宽分支与旧宽策略的反例（带具体见证） -/

/-- PO-07（反例）：audience 通配 `*` 时，audience 不符的 token 也被放行。 -/
theorem wildcard_audience_accepts_foreign :
    exchange starAudiencePolicy foreignAudienceClaims = .allow := by
  decide

/-- PO-08（反例）：issuer 放宽为空串时，仿冒 issuer 的 token 也被放行。 -/
theorem unchecked_issuer_accepts_foreign :
    exchange uncheckedIssuerPolicy foreignIssuerClaims = .allow := by
  decide

/-- PO-09（反例，头号失败模式）：仓库通配策略 `repo:ORG/REPO:*` 接受 fork PR 的
    `pull_request` sub，冒用者可直接换到生产角色。这正是审计估计 96 条宽策略的风险，
    不能用“收紧后的 prodPolicy 拒绝 PR”（PO-01）代替证明。 -/
theorem legacy_wildcard_accepts_pr :
    exchange wideRepoWildcardPolicy forkPrClaims = .allow := by
  decide

/-- PO-10（反例）：仓库通配策略同样接受任意 feature 分支 job。 -/
theorem legacy_wildcard_accepts_feature_branch :
    exchange wideRepoWildcardPolicy featureBranchClaims = .allow := by
  decide

/-- PO-11（反例）：ref 前缀策略 `refs/heads/*` 接受所有分支 job（含 feature 分支）。 -/
theorem legacy_prefix_accepts_feature_branch :
    exchange widePrefixPolicy featureBranchClaims = .allow := by
  decide

/-- PO-12：ref 前缀策略不接受 PR（PR 的 sub 没有 ref），说明仓库通配（PO-09）是
    比前缀更宽、也是头号失败模式的来源。 -/
theorem legacy_prefix_denies_pr :
    exchange widePrefixPolicy forkPrClaims = .deny := by
  decide

/-- PO-13（有区分力的复合定理）：同一份 fork PR claims，在旧仓库通配策略下放行、
    在收紧后的 prodPolicy 下拒绝。这是“收紧策略消除了该冒用路径”的形式化证据，
    替代旧的恒真装饰定理（红队 R4）。 -/
theorem tightening_changes_decision :
    exchange wideRepoWildcardPolicy forkPrClaims = .allow ∧
    exchange prodPolicy forkPrClaims = .deny := by
  decide

/-- PO-14：存在具体 claim 让旧仓库通配策略放行（非空虚见证）。 -/
theorem legacy_wildcard_exploitable :
    ∃ c : Claims, exchange wideRepoWildcardPolicy c = .allow :=
  ⟨forkPrClaims, by decide⟩

/-! ## 三、吊销台账 -/

/-- PO-15：已吊销的 token 不再签发。 -/
theorem revoke_blocks_issue :
    (Ledger.empty.revoke "token-1").issue "token-1" = none := by
  decide

/-- PO-16：吊销之后换发被拒（吊销即失效的本地语义）。 -/
theorem revoke_then_deny :
    (Ledger.empty.revoke "token-1").redeem "token-1" = none := by
  decide

/-- PO-17：未吊销的 token 正常换发。 -/
theorem redeem_unrevoked :
    (Ledger.empty : Ledger).redeem "token-2" = some "token-2" := by
  decide

/-- PO-18（反例）：离线路径不查台账，已吊销 token 仍被放行。它说明“吊销”依赖
    “所有换发路径都查台账”这一部署条件，不是本地语义自动保证的全局性质。 -/
theorem offline_path_ignores_revocation :
    (Ledger.empty.revoke "token-1").redeemOffline "token-1" = some "token-1" := by
  decide

/-! ## 四、跨域换取与有效期 -/

/-- PO-19：生产凭证不能换取白名单外的资源。 -/
theorem no_cross_exchange :
    deployToken.exchangeTo "role/admin" = none := by
  decide

/-- PO-20：生产凭证可以换取自己绑定的资源。 -/
theorem scoped_token_allows_own :
    deployToken.exchangeTo "role/prod-deploy" = some deployToken := by
  decide

/-- PO-21：过期后的凭证不再有效（`now = exp` 即过期）。 -/
theorem expired_credential_denies : ¬ deployToken.validAt 1000 := by
  unfold CloudToken.validAt
  decide

/-- 补充（非 PO）：未过期的凭证仍有效，说明 PO-21 不是空虚否定。 -/
theorem live_credential_usable : deployToken.validAt 500 := by
  unfold CloudToken.validAt
  decide

end Oidc