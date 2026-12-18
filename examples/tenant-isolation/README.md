# tenant-isolation 样例说明

本目录（与 `k8s-admission` 相同）的 `decision.md` 保留 **0.3.0 旧主体**（首屏 TLDR、选型图、方案图、门禁、证据索引）作证明与审计链样例，用于展示可编译 Lean 证明、14 节证书、五线评审与审计链；它已按当前交付硬门在最前回填完整《先看这一页（人话版）》六块，但正文主体不是新页面写法范例。内部档位只留在 `meta.json` 与证明书。

- 新 case 请用 `assets/templates/case/decision.md`（决策条 + 六问 + ①–⑥ + 附录 A–D），或 `new_case.py` 生成。
- 本样例的证明书、Lean 工程、meta 与评审记录仍按当前规则维护；证书结论为理论最高档（未实机验证），不因页面格式旧而改变。
- 迁移时只替换 `decision.md` 的页面结构；内部档位留在 `meta.json`/证明书，不进入新页面。

**HTML 决策报告**：[reports/tenant-isolation.html](../../reports/tenant-isolation.html) · 新通用模板（由 `decision.md` 与 `meta.json` 经 `scripts/render_case_report.py` 生成）：深色 Hero 与首个正文区直接展示推荐结论（含边界/前提）和各选项对比，随后保留完整人话六块，再读六问、模型/Lean、评分与证据；源文档仍是唯一事实来源，HTML 只做排版。
