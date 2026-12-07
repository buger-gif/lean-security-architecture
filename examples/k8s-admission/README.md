# k8s-admission · Kubernetes 准入链控制组合评审（case: k8s-admission）

评审 strict ValidatingAdmissionPolicy 组合能否在 18 条清单口径内阻止容器逃逸配置。结论：`claim_status = conditional` · `decision = go-with-controls` · `decision_grade = A`（理论最高档，未实机验证）；覆盖 `6/18`（清单 v0.1.0，`measured=false`）。本 case 无 `lean/` 与自有 `vectors/`（清单在资产库 `assets/vectors/k8s-escape.yaml`）。

**HTML 工作台**：[reports/k8s-admission.html](../../reports/k8s-admission.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；旧页面格式原样渲染，HTML 只换排版、不改结论。

## 迁移注（治理型保证）

本 case 创建于治理型保证（[governance-assurance.md](../../references/governance-assurance.md)）引入前，原先没有 README，随本轮迁移补建。本轮按 method §17 最小回填：`threat-model.md` §4.1 失败类（F1 主导、F2/F4 次要、F3 不适用）、证书 §0.3 覆盖口径更正、§13 主要失败类一句、§12 RR-3 归因证据；`review.md` RV-4 已关闭。`claim_status`/`decision`/`decision_grade` 沿用旧口径迁移、未改数值（F1 主导故 A 维持；F2/F4 只登记台账/演练限损，不写「挡住」）。

## 文件

`decision.md`（决策页）、`proof-certificate.md`（证明书 §0–§14）、`threat-model.md`、`assumptions.md`、`decision-matrix.md`、`tradeoff.md`、`adr.md`、`lanes/`（逻辑/攻击/证据/运营/治理）、`options/`（O0/O1/O2）、`review.md`。

## 复现

```bash
python3 scripts/report_metrics.py examples/k8s-admission/decision.md examples/k8s-admission/proof-certificate.md --budget
python3 scripts/check_case.py --case examples/k8s-admission
```
