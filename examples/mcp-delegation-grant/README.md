# MCP 委托授权边界评审（case: mcp-delegation-grant）

企业 MCP Hub 中「员工 → Agent → MCP Hub → GitHub / 数据库 / 工单 Server → 外部 API」的委托授权边界评审。

> 性质：设计评审与形式化论证，不是渗透测试、认证或合规结论；模型未与生产代码绑定（无 refinement），证明强度上限 L2。

**HTML 工作台**：[reports/mcp-delegation-grant.html](../../reports/mcp-delegation-grant.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；源文件仍是唯一事实来源，HTML 仅做排版与汇编。

## 结论

- decision：pilot；claim_status：conditional；decision_grade：B（净收益未测量）。
- 判定模型在 `lean/Contract.lean`（namespace `Mcp`），15 条定理在 `lean/Proof.lean`，前 10 条仅 propext、回归 5 条无公理。
- 威胁向量 10 条、建模 4 条（V1–V4，其中 V1/V4 在 vectors 中标记 `partial: true`）：`vectors/mcp-threats.yaml`；未覆盖 V5–V10 由残余风险补偿。
- 证据边界：10 条证明义务只约束门序与字段条件，不约束 `permitted` 能力语义（证书 §8 突变实验）；能力语义由回归 R1/R3/R4 与 grant 目录治理承担。

## 复现

```bash
cd lean && lake build
cd .. && python3 ../../scripts/coverage.py --check --case .
python3 ../../scripts/report_metrics.py --budget decision.md proof-certificate.md
```

完整验收：在仓库根执行 `./scripts/check.sh --case examples/mcp-delegation-grant`。

## 结构

`decision.md`（决策一页）、`proof-certificate.md`（证明证书 15 节，§0–§14）、`threat-model.md`（威胁模型与 10 条向量、§4.1 失败类）、`assumptions.md`（E0 假设账本）、`lanes/`（逻辑/攻击/证据/运营/治理五条线）、`options/`（O0/O1/O2 方案卡）、`review.md`（评审记录，独立评审与具名签署未完成）。
