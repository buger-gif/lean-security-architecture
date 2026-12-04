# {{CASE_ID}} · 架构决策记录（ADR）

<!--
谁写：case owner（决策提出者），reviewer 在 review.md 中签署。
何时写：decision-matrix 与 tradeoff 完成、decision 已定时；决策变更时追加新 ADR 而不是改写历史。
验收标准：状态明确（proposed/accepted/rejected/superseded）；决策与后果分离；
          Alternatives 段必须包含被否选项与否决理由；链接到证明书与证据，不复制其内容。
-->

- 状态：`proposed`（候选：proposed / accepted / rejected / superseded）
- 日期：{{DATE}}
- 决策人（角色）：{{OWNER}}
- 关联：`decision-brief.md`、`decision-matrix.md`、`proof-certificate.md`

## 背景与问题

<2–5 句，写“为什么现在必须做这个决定”。不要重复决策简报的全文，链接即可。>

## 决策

<一句话结论：我们决定采用 <O?> 方案。>

同时明确：

- `claim_status`：<proved | conditional | refuted | unknown>（仅就模型边界内而言）
- `decision`：<go | go-with-controls | pilot | no-go | defer>
- `decision_grade`：<A | B | C | D | null>
- 覆盖：<modeled>/<total>（来自 `coverage.py`）

## 后果（Consequences）

### 正向

- <...>

### 负向

- <...>

### 需要随之建立的前置条件

| 编号 | 前置条件 | Owner | 验证方式 | 缺失后果 |
|---|---|---|---|---|
| P-1 | <...> | <角色> | <...> | <...> |

## 备选方案与否决理由

| 方案 | 否决理由 | 在什么条件下应重新考虑 |
|---|---|---|
| O0 | <...> | <...> |
| O1 | <...> | <...> |
| O3（若有） | <...> | <...> |

## 风险与复审

- 残余风险：<见 proof-certificate §12 的具体项，不写“风险可控”>
- 复审日期：{{DATE}}
- 触发提前复审的条件：<...>

## 变更记录

| 日期 | 变更 | 变更人（角色） |
|---|---|---|
| {{DATE}} | 初版 | {{OWNER}} |
