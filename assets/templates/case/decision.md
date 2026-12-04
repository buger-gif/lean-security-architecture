# {{CASE_ID}} · 决策（Decision）

<!--
谁写：case owner 定稿，reviewer 在 review.md 签署后生效；篇幅控制在 1 页。
何时写：G4 之前终版；任何维度变化都必须同步本页，本页与 meta.json 冲突时以本页为准并立即修正 meta。
验收标准：三维度（claim_status / decision / deficit）分开写、各自有理由；decision_grade 只作建议档位单列；
          不出现禁止用语；覆盖数字带来源；下一步有 Owner 与日期。本页不复制证书正文。
-->

## 决策问题

> {{TITLE}}

## 三个维度（不要合并成一个）

| 维度 | 取值 | 一句理由 | 依据 |
|---|---|---|---|
| claim_status | `<proved / conditional / refuted / unknown>` | <只在模型边界内成立；例如“模型内跨租户写不可达”> | `proof-certificate.md` §8 / §9 |
| decision | `<go / go-with-controls / pilot / no-go / defer>` | <现在做什么，而不是“安全不安全”> | `decision-matrix.md` §5 |
| deficit | `<缺口数组：gap / owner / due / closing_evidence>` | <还缺什么、谁补、何时补、拿什么关闭> | `proof-certificate.md` §9 / §12 |

## 决策建议档位（不是真值等级）

| 档位 | 取值 | 缺什么就不能更高 | 依据 |
|---|---|---|---|
| decision_grade | `<A / B / C / D / null>` | <例如：覆盖未实测 100% → 最高 B；存在反例 → D> | `proof-certificate.md` §11 / §12 |

## 覆盖与缺口

- 覆盖：`<modeled>/<total>`（来源 `coverage.py`，向量文件 `assets/vectors/k8s-escape.yaml`）
- 未建模：<向量 ID 列表>
- 未证 / 未满足前置条件：<P? / H? / PO?>

## 关键前置条件（未满足项）

| 编号 | 前置条件 | Owner | 补齐日期 |
|---|---|---|---|
| P-? | <...> | {{OWNER}} | {{DATE}} |

## 残余风险

- <RR-? + 一句缓解>

## 下一步

| 动作 | Owner | 截止 |
|---|---|---|
| <补齐证据 E-?> | {{OWNER}} | {{DATE}} |
| <关闭 deficit> | {{OWNER}} | {{DATE}} |
| <复审> | {{OWNER}} | {{DATE}} |

## 约束与有效期

- 本决策有效至：{{DATE}}，到期自动降级为 `defer` 并复审。
- 本决策**不**意味着：系统安全、可认证、覆盖全部攻击面。
- 变更本决策必须：更新 `meta.json`、`proof-certificate.md` §13、`lanes/governance.md` 四方一致。
