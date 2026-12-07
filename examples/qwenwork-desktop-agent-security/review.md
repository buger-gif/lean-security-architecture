# 评审记录

## 评审状态

- **模型/证书**：作者自检通过（`lake build` 6 jobs；`gen_axiom_audit.py` 单独生成 `Audit.lean` 并检查 16 条定理的公理审计）。
- **独立评审**：`case-reviewer`（非作者）于 2026-12-06 最终复核 **APPROVE**；7 项阻断问题全部闭合。
- **利益冲突**：作者为安全架构团队，无厂商雇佣/资助关系；结论不构成对 QwenWork 的推荐或认证。

## 已检查

| 检查 | 结果 | 证据 |
|---|---|---|
| 16 条定理可复现 | 通过 | `lean/Proof.lean`，`lake build` 6 jobs |
| 公理仅 propext | 通过 | `gen_axiom_audit.py` 生成的 `Audit.lean`（不是 `lake build` 直接执行） |
| 覆盖 14/18，未覆盖 4 条有 owner/due | 通过 | `meta.json`、`vectors/qwenwork-threats.yaml` |
| 关键假设 A-04/A-05/A-07 已登记 | 通过 | `assumptions.md`（A-04/A-05 为 E0，已入 deficit） |
| 结论与证据一致（否定性结论强、肯定性结论带条件） | 通过 | `proof-certificate.md` §13 |
| 无内部标识/本机绝对路径/组织名 | 通过 | 全目录扫描 |
| 外部链接仅公开文档 | 通过 | `README.md` 只引用 `https://docs.qwenwork.cn` |
| G4-Q4 失败类与损失控制链 | 通过 | `proof-certificate.md` §13.3：F2/F3/F4 七环断点、接受人 企业安全委员会、无赔付救济 |
| ⑬–⑱（新口径） | 不适用（迁移） | 本案例为旧格式；`references/review-checklist.md` 迁移窗口内按旧口径复核 |

## 独立评审发现与修复

| # | 发现 | 修复 |
|---|---|---|
| 1 | 证书称 `lake build` 执行 `#print axioms`，与实际工具链不符 | 改为 `gen_axiom_audit.py` 生成 `Audit.lean` 单独检查 |
| 2 | §9 称 14 条向量对应 PO-01..PO-14 | 改为 V1–V14 → PO-02..PO-16，PO-01 不对应单独向量 |
| 3 | 把 schema `.strip()` 归因于 `standard_ignores_custom` | 拆为 E1 代码观察 + 模型后果；V11 只算决策层建模，租户实测列入 deficit |
| 4 | 外发组合定理未把 sandbox 绑定进合取 | 改名 `qxc_shape_auto_exfil`，加入 `p.sandbox = true`，并注明不是端到端利用 |
| 5 | 独立评审/批准仍“待补”；漏 A-05 | 本文件补评审与签字；A-04/A-05/A-07 全部列出 |
| 6 | A-02 在证书里多出“客户端不被本地改写” | 统一为“TLS 下发 + 按托管值覆盖”；完整性归 A-03/MDM |
| 7 | 347/50/180 天/1 小时/30 秒/2 条规则缺锚点 | §11 增补代码字段/清单/公开文档与访问日期；347/50 标“静态计数” |

非阻断项：`meta.artifacts` 已补 `README.md` 与向量清单；打包前删除被 gitignore 的 `lean/.lake`。

## 未检查/限制

- 未在真实企业租户回放 18 条向量；标准版 `.strip()` 是代码阅读结论，需租户实测确认。
- 未做网络抓包、端点遥测、红队；`mttd/mttc/rollback` 是目标值，不是实测值。
- 未验证 Hooks 真实多活/超时行为，只按代码与公开文档建模。
- 未做审查模型效果评估；auto-review 的 30 秒/allow 是配置默认值，不代表实际放过率。
- `hook_error_allows`、`review_timeout_allows`、`review_failure_allows` 等为定义展开，只证模型映射，不证客户端实现。

## 签字

- 作者：security-architecture（2026-12-06）
- 独立评审：case-reviewer（2026-12-06，APPROVE）
- 批准发布：lead（2026-12-06，复核修复项与公开合规后批准）
