# 非人身份 OIDC 工作负载信任评审（CASE 3）

CI/CD 流水线用 OIDC 向云 STS 与部署平台换取短期凭证，替代长寿命部署密钥。本 case 评审两件事：**信任策略是否按真实 token 语义把工作负载唯一绑定**（sub/aud 条件、fork PR 隔离），以及**吊销与凭证作用域是否真的生效**。模型见 `lean/Contract.lean`（namespace `Oidc`），证明见 `lean/Proof.lean`。

> 性质：设计评审与形式化论证，不是渗透测试、认证或合规结论；模型未与生产代码绑定（无 refinement），证明强度上限 L2。

**结论摘要**：claim_status = conditional · decision = go-with-controls · decision_grade = A · 覆盖 4/11（7 条未建模）· 22 条定理（21 条 PO + 1 条补充）全部机器检查通过 · 未做云侧策略回读、检测部署与吊销演练（见 `meta.json` 的 deficit D-01..D-06）。

**HTML 工作台**：[reports/nonhuman-identity-oidc.html](../../reports/nonhuman-identity-oidc.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；源文件仍是唯一事实来源，HTML 仅做排版与汇编。

## 本轮（红队第 1/2 轮后）关键修正

- **真实 sub 三编码**：`repo:ORG/REPO:ref:refs/heads/X`（分支 job，无 environment）、`repo:ORG/REPO:environment:ENV`（environment job，无 ref）、`repo:ORG/REPO:pull_request`（PR）；旧模型“ref+environment 同时精确”是错误抽象，已重写。
- **旧宽策略显式建模**：旧仓库通配策略会放行 fork PR 的 `pull_request` sub（反例 `legacy_wildcard_accepts_pr` / 复合判据 `tightening_changes_decision`），不再用收紧后策略的拒绝定理替代收紧前的风险证明。
- **证据等级诚实化**：128/96 条通配为审计估计（E0，未回读，D-01），在 decision 页标注为估计而非现状事实。
- **覆盖按清单披露**：4/11，7 条未建模逐条说明；分母是人工选样子集（D-06），不得当作全量覆盖率。
- **第 2 轮结构补齐**：证书 §0 改为 0.1 机器字段 / 0.2 定理速览 / 0.3 NIL / 0.4 指针；§8 加五类义务与 `#print axioms` 实数输出；§13.1 为 S1–S9 升级清单；§7/§11/§12 补影响 PO、证据 ID、Owner 与触发条件列；陈旧定理名与旧过度声明清零。

## 目录

| 文件 | 作用 |
|---|---|
| [decision.md](decision.md) | 人读决策页：选项、三道门、旁路面、进入生产门与退出 |
| [proof-certificate.md](proof-certificate.md) | 证明证书：主张、假设账本、证明义务、覆盖与反例 |
| [threat-model.md](threat-model.md) | 威胁模型与 11 条向量（4 建模 / 7 未建模） |
| [vectors/oidc-threats.yaml](vectors/oidc-threats.yaml) | 攻击向量清单（覆盖分母，11 条） |
| [assumptions.md](assumptions.md) | 假设账本 A-01..A-13（与证书 §7 同源） |
| [decision-matrix.md](decision-matrix.md) | O0/O1/O2 加权矩阵与敏感性 |
| [tradeoff.md](tradeoff.md) | 取舍与代价 |
| [adr.md](adr.md) | 架构决策记录 |
| [lanes/](lanes/logic.md) | 逻辑 / 攻击 / 证据 / 运维 / 治理五条线 |
| [options/](options/O0-status-quo/option-card.md) | O0 基线、O1 最小改造、O2 目标形态卡片 |
| [review.md](review.md) | 自评审记录与独立性披露 |
| `lean/` | Lean 4 模型与 22 条定理 |

## 迁移注（治理型保证）

本 case 创建于治理型保证（[governance-assurance.md](../../references/governance-assurance.md)）引入前。本轮按 method §17 最小回填：`threat-model.md` §4.1 失败类（F1 主导、F2 不在本层、F3/F4 次要）、证书 §6 主要失败类与上限、§12 救济列、§13.0 制度四问+七环、`decision.md` §0「被滥用/被骗/误操作」行。`claim_status`/`decision`/`decision_grade` 沿用旧口径迁移、未改数值：F1 主导故 grade A 维持；F3/F4 只登记检测与兜底，不写「防住」。

## 复现

```bash
cd examples/nonhuman-identity-oidc/lean && lake build
cd ../../..
python3 scripts/gen_axiom_audit.py --check --dir examples/nonhuman-identity-oidc/lean
python3 scripts/coverage.py --check --case examples/nonhuman-identity-oidc
python3 scripts/report_metrics.py --budget examples/nonhuman-identity-oidc/decision.md \
  examples/nonhuman-identity-oidc/proof-certificate.md
./scripts/check.sh --case examples/nonhuman-identity-oidc
```

## 边界

- 模型是 L2 配置语义模型，未与 GitHub Actions、云 STS 或部署平台实现做 refinement；证书 §1/§6 写明能证与不能证的范围。
- 策略基线 128 条 / 96 条通配是审计估计（E0），回读校验见 deficit D-01；token 日志扫描（D-02）、runner 隔离（D-03）、吊销演练（D-04）、风险接受书签署（D-05）、覆盖分母重建（D-06）均未完成。
- 覆盖 11 条向量的人工选样子集，7 条未建模（V2/V5/V7/V8/V9/V10/V11）；覆盖结论只对已建模 4 条成立。
- 术语见 [glossary.md](../../references/glossary.md)；方法见 [method.md](../../references/method.md)；CI/CD 场景假设见 [threat-scenarios.md](../../references/threat-scenarios.md)。
