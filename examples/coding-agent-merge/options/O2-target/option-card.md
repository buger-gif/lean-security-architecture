# 选项 C：目标形态（试点后升级方向）

## 机制

在 B 的基础上补齐：

1. **配置门**：CI workflow、CODEOWNERS、分支保护规则的变更须发布经理逐项确认（`configReview`），普通独立人审不能替代——对应 `merge_requires_config_review`。
2. **锁文件门**：依赖锁文件变更须专项评审（`lockReview`）——对应 `lockfile_change_requires_lock_review`。
3. **部署门**：部署必须引用一条已过合并门的合并记录，且部署审批人与合并评审人分离、均为发布经理——对应 `deploy_requires_merge_gate`、`deploy_approver_separation`、`deploy_requires_human`。
4. **沙箱边界**：runner 可见凭据集合与生产凭据集合不相交，出网白名单不含生产目标——对应 `sandbox_no_prod_creds`、`sandbox_egress_allowlisted`。
5. **回滚前提**：未完成 from-zero 回滚演练的部署恒被拒，热修不豁免——对应 `deploy_requires_rollback_plan`、`hotfix_requires_drill`。
6. **审计与演练**：变更/合并/部署审计只追加，季度复盘与抽检。

## 安全上得到什么

30 条机检定理覆盖合并、部署、沙箱三条执行链；模型内可绕路径为 0，剩余旁路是模型外人工判断（500 元级社会旁路）或需 3000~8000 元/月的技术投入。

## 牺牲什么

- 交付周期增加约 1 天；半年人审约 79 人时（262 次×18 分钟，估算）。
- 运维成本 3000~8000 元/月（门禁服务、凭据隔离、审计与演练）。
- 组织需要发布经理具备配置确认与硬件密钥能力（P-06）。

## 前置条件

P-01…P-06 全部满足；A-06/A-07/A-08 三条 E0/E1 假设关闭；独立复核取得 I2 证据（S5/S6）。

## 证据与残余风险

- 证据：`lean/Proof.lean`（PO-01–PO-26）；`proof-certificate.md` §8.6。
- 残余：R-01 盲批、R-02 会话复用（高）；R-03/R-04/R-05/R-06（中）。全量回滚未演练是升级前必须补的缺口。

## 结论

**作为 12 周试点后的目标形态**，不是本轮立即实施项：需先关闭 D-06/D-07/D-08、补齐 §13.1 的 S1–S9，再由企业安全委员会评审是否扩面。本轮决策落点为 B 形态的 pilot；若试点数据推翻 §1.2 任一条件，回退 O0。
