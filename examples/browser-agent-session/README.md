# 浏览器 Agent 会话边界评审（可复跑）

本案例对浏览器 / Computer-use Agent 复用员工已登录会话操作 SaaS 的场景做安全设计评审：给出带外确认 + actor 绑定授权 + 会话时效的目标形态，用 Lean 4 把授权判定形式化，证明四个输入属性（验签、设备独立、会话时效、动作域）对决策的作用，并诚实登记 9/20 覆盖与 E0 级证据缺口。

**HTML 决策报告**：[reports/browser-agent-session.html](../../reports/browser-agent-session.html) · 新通用模板（由 `decision.md` 与 `meta.json` 经 `scripts/render_case_report.py` 生成）：深色 Hero 与首个正文区直接展示推荐结论（含边界/前提）和各选项对比，随后保留完整人话六块，再读六问、模型/Lean、评分与证据；源文档仍是唯一事实来源，HTML 只做排版。

## 来源与声明

- 观察对象：员工让 Agent 在已登录浏览器中执行采购、报销、后台管理类动作的通用工作流；不针对任何具体厂商产品。
- 公开参考：浏览器扩展安全与 OAuth 会话最佳实践、OWASP LLM Top 10 的提示注入相关条目（用于威胁分类，不引用具体实现）。
- 无隶属关系：本案例与文中出现的任何供应商无隶属、赞助或背书关系。
- 性质：设计评审与形式化论证，不是渗透测试、认证或合规结论。
- L2 上限：形式化模型是手写布尔抽象，未 refinement 到真实实现；证明等级 E1，不外推为真实系统不可绕过。
- 迁移注（旧口径）：本案例保留旧版决策页主体与证书结构（未按治理型保证逐项标注失败类与七环）；为满足当前报告硬门，已在正文最前回填完整《先看这一页（人话版）》六块，HTML 按新通用模板交付。新方法论见 `references/method.md` §17 与 `references/governance-assurance.md`。

## 复跑

仓库根目录执行：

```bash
(cd examples/browser-agent-session/lean && lake build)
python3 scripts/check_case.py --case examples/browser-agent-session --lean
python3 scripts/coverage.py --check --case examples/browser-agent-session
python3 scripts/report_metrics.py --budget \
  examples/browser-agent-session/decision.md \
  examples/browser-agent-session/proof-certificate.md
./scripts/check.sh --case examples/browser-agent-session
```

## 读法

先读 `decision.md` 首屏（结论、信任根、最大风险、挡不住、什么会推翻、负信息索引），再读 `proof-certificate.md` 的 §0 与 §11（证据等级），最后看 `threat-model.md` 的向量清单与 `lanes/attack.md` 的必测旁路。要看模型细节读 `lean/Contract.lean`；要看覆盖缺口读 `meta.json` 的 deficit 与 `proof-certificate.md` §9。

## 关键边界

- 单作者视角分线（lane_mode=solo，I0 自检）：`lanes/` 的五条线是同一位作者的五个视角，不是五人团队，也没有独立评审；A 级不要求独立评审，S 级才要求 I2。
- 覆盖 9/20：建模 9 条（V01–V04、V06–V10），未覆盖 11 条（V05、V11–V20），未覆盖向量有 owner/到期/关闭证据，证书等级封顶 A。
- 证据等级：Lean 证明与向量清单为 E1；40 条注入样本、OOB 独立性、遥测、端点实现评审均为 E0（无工件，已如实登记，不虚标 E2）。
- 页面确认不进入目标授权路径；现状基线的页面确认缺口由 mutant `legacy_gap` 作为反例保留。

## 文件

| 文件 | 作用 |
|---|---|
| `decision.md` | 一页决策：结论、选项、四道门、旁路、退出、挑战日志 |
| `decision-brief.md` | 决策简报（问题/结论/理由/建议动作） |
| `proof-certificate.md` | 证明证书：§0 结论卡、主张、假设、证明义务、覆盖、反例、证据、残余、复审 |
| `threat-model.md` | 20 条向量、必测旁路与试点前注入、攻击链、控制矩阵 |
| `assumptions.md` | A1–A12 假设账本与 E0 降级规则 |
| `decision-matrix.md` / `tradeoff.md` / `adr.md` | 选项比较、成本权衡、架构决策记录 |
| `lanes/*.md` | 逻辑/攻击/证据/运维/治理五条视角线 |
| `options/O0\|O1\|O2/option-card.md` | 三个选项的机制、收益、成本、残余 |
| `review.md` | 自检记录（I0）、发现与修复、未检查项 |
| `vectors/browser-threats.yaml` | 20 条攻击向量清单（9 建模 / 11 未覆盖） |
| `meta.json` | 机器可读元数据与 adaptive claims AC-01..AC-07、deficit 23 项 |
| `lean/Contract.lean` / `lean/Proof.lean` | L2 契约与 35 条定理（公理仅 propext） |

## 限制

模型不覆盖同形 UI/视觉、iframe/跨域、多步组合、TOCTOU、扩展与文件系统、版本漂移、2FA 代填、OOB 供应商内部与批准回放、持久化动作；这些方向由 `threat-model.md` §5 的补偿控制与 `proof-certificate.md` §14 的可测退出条件承接。证书结论为 conditional（覆盖<100%、证据 E0/E1），A→S 升级需要 20/20 覆盖、独立评审（I2）与运行时/红队证据（E2）。
