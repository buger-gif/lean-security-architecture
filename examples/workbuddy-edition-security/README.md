# WorkBuddy 普通版 / 企业版 Agent 安全设计（可复跑）

本示例对 WorkBuddy 桌面 Agent 5.12.3 的两套安全设计做 model-level 评审：普通版（单机沙箱）与企业版（托管策略 + 云端运行时检测 + 中央审计），回答"能否作为企业 Agent 基座、各自边界在哪"。

**HTML 工作台**：[reports/workbuddy-edition-security.html](../../reports/workbuddy-edition-security.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；源文件仍是唯一事实来源，HTML 仅做排版与汇编。

## 来源与声明

- 观察对象：WorkBuddy 5.12.3 公开分发包（macOS 公开分发包），结论来自对 `app.asar`、内嵌 CLI 与配置的静态阅读。
- 与本项目无隶属或背书关系；不包含厂商内部资料、密钥或个人数据。
- 这是设计评审，不是渗透测试、代码审计或认证结论；模型未与代码绑定（无 refinement），等级上限 L2。

## 复跑

```bash
(cd examples/workbuddy-edition-security/lean && lake build)
./scripts/check.sh --case examples/workbuddy-edition-security
python3 scripts/coverage.py --case examples/workbuddy-edition-security   # 13/19 与清单 SHA-256
python3 scripts/report_metrics.py --budget examples/workbuddy-edition-security/decision.md
```

## 读法

先读 `decision.md`（一页决策 + 安全六问），再看 `proof-certificate.md` 的 15 条证明义务与反例；`threat-model.md` 给出信任边界与 19 条攻击路径（建模 13 / 未覆盖 6），`assumptions.md` 是假设账本，`lanes/` 是五线记录。

> **格式注记（迁移窗口）**：本案例为旧格式——`decision.md` 无 §0 表，结论状态见 `decision.md:9`；新口径 ⑬–⑱ 不适用（迁移），复核见 `references/review-checklist.md` 迁移注记。

关键边界：沙箱是 macOS `sandbox-exec` + SBPL，只把"宿主写/删"编成内核拒绝；凭据读取、外发、检测有效性都不在 SBPL 内。企业版增量（托管锁、三场景检测、中央审计）都建立在"CLI 读取的托管配置可信"上——这条假设被 `env_tamper_disables_runtime` 直接反驳，因此案例给的是 `go-with-controls`，不是"企业版更安全"。
