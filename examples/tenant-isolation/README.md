# tenant-isolation 样例说明

本目录（与 `k8s-admission` 相同）的 `decision.md` 仍是 **0.3.0 页面格式**（首屏 TLDR、选型图、方案图、门禁、证据索引），用于展示可编译 Lean 证明、14 节证书、五线评审与审计链；它不是当前决策页模板的示例。内部档位只留在 `meta.json` 与证明书。

- 新 case 请用 `assets/templates/case/decision.md`（决策条 + 六问 + ①–⑥ + 附录 A–D），或 `new_case.py` 生成。
- 本样例的证明书、Lean 工程、meta 与评审记录仍按当前规则维护；证书结论为理论最高档（未实机验证），不因页面格式旧而改变。
- 迁移时只替换 `decision.md` 的页面结构；内部档位留在 `meta.json`/证明书，不进入新页面。

**HTML 工作台**：[reports/tenant-isolation.html](../../reports/tenant-isolation.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；旧页面格式原样渲染，HTML 只换排版、不改结论。
