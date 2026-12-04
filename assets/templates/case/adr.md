# {{CASE_ID}} · 架构决策记录（ADR）

<!-- 谁写：case owner，reviewer 在 review.md 签署；决策变更时追加新 ADR 而不是改写历史。验收：状态明确（proposed/accepted/rejected/superseded）；决策与后果分离；备选含与否决理由；链接证书与证据不复制其内容。 -->

- 状态：`proposed`（proposed / accepted / rejected / superseded）；日期 {{DATE}}；决策人（角色）{{OWNER}}；关联：decision-brief.md、decision-matrix.md、proof-certificate.md。

## 背景与问题

<2–5 句，写“为什么现在必须做这个决定”；不要重复决策简报全文，链接即可。>

## 决策

我们决定采用 <方案，例如：目标架构（O2）>；`claim_status` <proved | conditional | refuted | unknown>（仅就模型边界内）、`decision` <go | go-with-controls | pilot | no-go | defer>、`decision_grade` <S | A | B | C | null>（理论最高 A，实现验证通过才是 S）；覆盖数字取自 `coverage.py`。

## 后果（Consequences）

### 正向

- <...>

### 负向

- <...>

### 需要随之建立的前置条件

| 编号 | 前置条件（Owner） | 验证方式 | 缺失后果 |
|---|---|---|---|
| P-1 | <...> | <...> | <...> |

## 备选方案与否决理由

| 方案 | 否决理由 | 在什么条件下应重新考虑 |
|---|---|---|
| 维持现状（O0） | <...> | <...> |

## 风险与复审

- 残余风险：<见 proof-certificate §12 的具体项，不写“风险可控”>。
- 复审：{{DATE}}；提前触发条件：<...>。

## 变更记录

| 日期 | 变更 | 变更人（角色） |
|---|---|---|
| {{DATE}} | 初版 | {{OWNER}} |
