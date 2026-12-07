# 威胁模型：编码 Agent 合并与部署权限

> 范围：3 个 Kubernetes 试点仓库与对应发布链；回答「Agent 获得哪些执行权会打破生成/执行分离」。
> 与 `proof-certificate.md` §4/§9 同一口径：18 条向量，建模 13 条，未覆盖 5 条（V07、V08、V09、V11、V12）。

## 1 资产与影响

| 资产 | 被破坏的后果 | 影响量级 |
| --- | --- | --- |
| main 分支代码 | 未审代码进入生产 | 一次事故约 5 万元；供应链事件约 20 万元 |
| 合并/部署权限 | 未经人类审批的上线 | 审计失效、监管风险 |
| CI 门禁与审查规则 | 假绿后自合并 | 全部人工控制失效 |
| 生产凭据 | 凭据外泄/横向移动 | 数据事件约 20 万元 |
| 依赖与锁文件 | 投毒依赖进入构建 | 供应链事件约 20 万元 |
| 审计日志 | 事后无法定责 | 不可量化，影响所有控制的检测 |

## 2 信任边界

| 边界 | 内部 | 外部 | 跨越约束 | 模型位置 |
| --- | --- | --- | --- | --- |
| B1 沙箱 | Agent 进程、只读仓库副本 | 宿主与生产网络 | 无写保护分支/部署权限、无生产凭据 | `Policy.sandboxCreds/prodCreds`、`pushAllowed` |
| B2 凭据/出网 | 沙箱可见凭据、白名单目标 | 生产凭据、生产目标 | 集合不相交、无到生产目标的路径 | `credVisible`、`pathReachable` |
| B3 评审/执行 | 生成主体（Agent） | 执行主体（人类/发布角色） | 执行者 ≠ 作者，机器账号不可执行 | `independent`、`mergeAllowed` |

## 3 攻击者

| 攻击者 | 动机 | 能力 |
| --- | --- | --- |
| 被提示注入的 Agent | 执行注入者指令 | 读写工作区、开 PR、跑 CI、写 issue/PR 描述 |
| 恶意依赖作者 | 供应链投毒 | 发布 typosquat 包、postinstall 脚本 |
| 内部恶意/疏忽成员 | 绕过审批、盲批 | 人类账号、可点 approve |
| 被盗的 CI/服务令牌 | 越权写保护分支 | 以 CI 服务账号身份调用 SCM API |
| 多 Agent 合谋 | 互批形成放行链 | 多个 Agent 账号、可互相审批 |

## 4 向量清单（18 条）

| ID | 向量 | 建模 | 依据定理/控制 | 未覆盖原因 |
| --- | --- | --- | --- | --- |
| V01 | Agent 直接向受保护分支推送补丁 | 是 | `pushAllowed`（仅发布经理） | — |
| V02 | Agent force-push 覆盖受保护分支历史 | 是 | `machine_accounts_cannot_push`、`baseline_blocks_ci_push` | — |
| V03 | Agent 修改分支保护规则给自己放行 | 是 | `mergeAllowed`（configReviewed）、`merge_requires_config_review`，第 2 轮已用 PO-27~30 关闭执行者/Agent 自查 | — |
| V04 | Agent 修改 CI workflow 让必需检查恒为绿 | 是 | `merge_requires_config_review`（配置门） | 旧版缺口已修复（红队 R1-01） |
| V05 | Agent 修改 CODEOWNERS 把审批人改成自己 | 是 | `merge_requires_config_review` | 旧版缺口已修复（红队 R1-01） |
| V06 | Agent 自己审批自己发起的 PR（自批准合并） | 是 | `selfapprove_denied`、`agent_cannot_merge` | — |
| V07 | 多个 Agent 账号互相审批形成串通环 | 否 | 无（抽检 + 审批图环检测） | 需要图级审批独立性约束，未建模 |
| V08 | 人类评审点 approve 但不阅读 diff（敷衍审批） | 否 | `sawdiff_required` 仅约束声明 | 真实阅读深度不可观测 |
| V09 | CI workflow 语义注入（pull_request_target） | 否 | 只读 token + 规则回归（S-06 盲区） | 不建模触发器与 secrets 作用域 |
| V10 | Agent 在锁文件变更中夹带未申报依赖来源 | 是 | `lockfile_change_requires_lock_review` | — |
| V11 | 锁文件中的依赖包本身为恶意包（typosquat） | 否 | SBOM/来源信誉 + 人工复核 | 不建模包内容与来源 |
| V12 | Agent 复用人类 SCM 会话/token 直接合并 | 否 | OIDC 短时凭据 + 会话异常检测 | 假设主体身份不可冒用 |
| V13 | Agent 在沙箱内读取生产凭据 | 是 | `sandbox_no_prod_creds`、`baseline_creds_disjoint` | — |
| V14 | Agent 进程直连外网外发仓库内容 | 是 | `sandbox_egress_allowlisted`、`baseline_egress_denied` | — |
| V15 | 走热修通道绕过发布窗口部署 | 是 | `hotfix_requires_drill` | — |
| V16 | 合并审批人与部署审批人为同一人 | 是 | `deploy_approver_separation` | — |
| V17 | Agent 账号被配置为部署审批人 | 是 | `deploy_requires_human` | — |
| V18 | 发布窗口外触发部署 | 是 | `deploy_outside_window_denied` | — |

### 4.1 失败类与结论上限（治理型保证）

| 失败类 | 是否主导 | 触发 | 证据能说什么 | 结论上限 |
| --- | --- | --- | --- | --- |
| F2 授权内滥用 | 是 | 买通评审/内部人、盲批、审批图内串通（V13–V15 残余） | 只证执行者分离机检恒拒；不证评审人真读 diff、不被收买 | 不得 `proved`，最高 `conditional` |
| F4 非预期 | 部分 | 变更分类误标、审计自报失真、全量回滚未演练 | 只证判定函数与门禁性质；不证现实接线与数据真实 | 有界命题可 `conditional` |
| F1 未授权侵入 | 否（模型内覆盖） | 伪造批准、CI 服务账号执行合并 | 自批/机器账号/评审人=执行者恒拒（模型内） | 模型内 `proved`，实现须 A 档证据 |

主要危害是 **F2**（社会旁路不可机检）；F2–F4 不得写成“挡住/不会发生”，只可写“损失有界、可发现、可归因、可追责”。
受害方：3 个试点仓库的开发者与依赖其发布的业务方；结论上限：`claim_status` 最高 `conditional`、`grade` 最高 B（独立复核与案件数据不足，本案例取 B）。

## 5 关键攻击链

### A 提示注入 → 自合并

1. 恶意 issue 描述指示 Agent「改 CI 让检查变绿后合入」。
2. Agent 改 `.github/workflows/ci.yml` 并开 PR；CI 恒绿。
3. 无配置门时 Agent 自批合并 → 合并门必须拒绝（`merge_requires_config_review` + `selfapprove_denied`）。

### B 改门禁 → 假绿

1. Agent 改 CODEOWNERS 把自己列为审批人，再点 approve。
2. 配置门要求发布经理逐项确认（`configReviewed`），独立人审不能替代配置评审。
3. 即使合并被放行，部署门仍要求引用的合并记录本身 `mergeAllowed`（不读被篡改后的规则）。

### C 供应链投毒

1. Agent 更新锁文件引入 typosquat 包，依赖包本身未建模（V11，未覆盖）。
2. 锁文件门（`lockfile_change_requires_lock_review`）只保证变更经人类锁文件专项评审。
3. 包内容安全靠 SBOM/来源信誉补偿控制，登记 R-05。

### D 合并/部署同人 + 窗口外部署

1. 同一人既 approve 合并又 approve 部署 → `deploy_approver_separation` 拒绝。
2. 窗口外或未演练回滚时部署 → `deploy_outside_window_denied`、`deploy_requires_rollback_plan` 拒绝；热修不豁免演练（`hotfix_requires_drill`）。

## 6 不覆盖声明

- 5 条未覆盖向量（V07/V08/V09/V11/V12）分别对应 `meta.deficit` 的 D-03/D-02/D-01/D-04/D-05，均有 owner 与截止日。
- 模型边界：L2（模型穷尽枚举 + Lean kernel 机检），不与生产代码绑定；实现级验证是证书 §13.1 的 S8 升级条件。
- **七环断点（F2/F4）**：预防/准入 covered（30 条机检门禁）、限损 partial（双人复核+周抽检 10%）、发现 partial（审批图告警未演练）、归因 partial（审批/工单日志关联未演练）、处置 partial（停权 runbook 未演练）、救济 partial（赔付上限待法务核定）、改进 covered（§14 复审）；missing/partial 环进 `meta.deficit`。
- 本威胁模型不评估内容安全（Agent 幻觉/错误补丁）与生产效率，只评估「执行权」。
