# 非人身份 OIDC 工作负载信任评审 · 逻辑线（Logic Lane）

## 1 不变量

| 不变量 | 一句话 | 模型位置 | 定理 |
|---|---|---|---|
| 收紧后绑定 | 换取放行当且仅当 issuer、audience、repo 与真实 sub 三编码之一匹配：分支 job 精确 ref，environment job 精确 environment，PR 一律拒绝 | `Oidc.gate` / `Oidc.exchange` / `Oidc.prodPolicy` | `fork_cannot_get_prod`、`main_can_get_prod`、`env_job_can_get_prod`、`feature_branch_denies` |
| 旧宽策略风险 | 历史仓库通配策略接受仓库内任意 job（含 fork PR 的 `pull_request` sub），ref 前缀策略接受全部分支；风险真实存在，不能靠收紧后策略的拒绝定理替代 | `Oidc.wideRepoWildcardPolicy` / `Oidc.widePrefixPolicy` | `legacy_wildcard_accepts_pr`、`legacy_prefix_accepts_feature_branch`、`tightening_changes_decision` |
| 吊销即失效 | 签发与换发都查同一本吊销台账 | `Oidc.Ledger.issue` / `Oidc.Ledger.redeem` | `revoke_then_deny`、`revoke_blocks_issue` |
| 作用域最小 | 云凭证只能换声明资源且未过期 | `Oidc.CloudToken.exchangeTo` / `Oidc.CloudToken.validAt` | `no_cross_exchange`、`expired_credential_denies` |

## 2 模型边界与判定方式

- **sub 语义按真实 token 重建（红队 R2）**：`Sub` 是三种互斥编码 `branch ref` / `environment env` / `pullRequest`；不再把 ref 与 environment 写成同时必填。分支 job 的真实 sub 形如 `repo:ORG/REPO:ref:refs/heads/X`（无 environment），environment job 形如 `repo:ORG/REPO:environment:ENV`（无 ref），PR 形如 `repo:ORG/REPO:pull_request`。
- **旧宽策略显式建模（红队 R1）**：`SubMatch` 有 `anyJob`（仓库通配 `repo:*`）、`refPrefix`（`refs/heads/*`）、`exact`（收紧后）三种模式；`wideRepoWildcardPolicy`/`widePrefixPolicy` 保留在契约里，反例定理给出放行见证。
- **前缀判定自实现**：`String.startsWith` 归约卡在 `memcmpStr` 原语，`decide` 无法判定；因此 `prefixList` 用 `List Char` 逐字符比较（文件头有说明）。
- **判定方式**：全部定理以 `decide` 在 Lean 4 内机器检查；公理审计只允许 `propext`、`Classical.choice`、`Quot.sound`；无 `sorry`/`admit`/`axiom`/`unsafe`。
- **放宽分支**：`issuer=""` 与 `audience="*"` 保留为显式放宽分支，让错误配置的后果在模型中可见（PO-07/PO-08）。

## 3 PO 与定理清单（21 条）

| PO | 定理 | 类型 | 结果 |
|---|---|---|---|
| PO-01 | `fork_cannot_get_prod` | 判定（具体见证） | 通过 |
| PO-02 | `main_can_get_prod` | 判定（真实 branch 编码） | 通过 |
| PO-03 | `env_job_can_get_prod` | 判定（真实 environment 编码） | 通过 |
| PO-04 | `foreign_audience_denies` | 判定 | 通过 |
| PO-05 | `foreign_issuer_denies` | 判定 | 通过 |
| PO-06 | `feature_branch_denies` | 判定 | 通过 |
| PO-07 | `wildcard_audience_accepts_foreign` | 反例 | 通过 |
| PO-08 | `unchecked_issuer_accepts_foreign` | 反例 | 通过 |
| PO-09 | `legacy_wildcard_accepts_pr` | 反例（头号失败模式） | 通过 |
| PO-10 | `legacy_wildcard_accepts_feature_branch` | 反例 | 通过 |
| PO-11 | `legacy_prefix_accepts_feature_branch` | 反例 | 通过 |
| PO-12 | `legacy_prefix_denies_pr` | 判定（说明宽窄） | 通过 |
| PO-13 | `tightening_changes_decision` | 复合判据（新旧策略对照） | 通过 |
| PO-14 | `legacy_wildcard_exploitable` | 非空虚见证 | 通过 |
| PO-15 | `revoke_blocks_issue` | 判定 | 通过 |
| PO-16 | `revoke_then_deny` | 判定 | 通过 |
| PO-17 | `redeem_unrevoked` | 非空虚见证 | 通过 |
| PO-18 | `offline_path_ignores_revocation` | 反例 | 通过 |
| PO-19 | `no_cross_exchange` | 判定 | 通过 |
| PO-20 | `scoped_token_allows_own` | 非空虚见证 | 通过 |
| PO-21 | `expired_credential_denies` | 判定 | 通过 |
| 补充 | `live_credential_usable` | 非空虚见证（非 PO） | 通过 |

## 4 非空虚性

仅有全拒绝的模型也能「证明」fork 拒绝，因此必须同时证非空虚：`main_can_get_prod` 与 `env_job_can_get_prod`（两类真实 job 可换取）、`redeem_unrevoked`（未吊销可兑换）、`scoped_token_allows_own`（声明资源内可换取）、`live_credential_usable`（未过期可用）。反例 PO-07/08/09/11/18 与 PO-14 一起保证定理不是空真。

## 5 已知限制

- 「编译通过」不等于「实现正确」：模型未与 GitHub Actions、云 STS 或部署平台做 refinement（证书 §6 G5）。
- 反例定理证明「错误配置/旧宽策略会放行」，是设计输入与清退依据，不是缺陷修复完成的证据；修复动作在证书 §14 与 decision 页 §5。
- 吊销结论依赖「下游使用时刻查账」（A-05），模型只证「若查账则拒绝」；离线路径反例 PO-18 明确披露这一限制。
- 覆盖为人工选样子集（4/11，D-06），不能当作全量覆盖率。

复跑：`cd lean && lake build`；`python3 scripts/gen_axiom_audit.py --check --dir examples/nonhuman-identity-oidc/lean`。完整论证见 [../proof-certificate.md](../proof-certificate.md)。
