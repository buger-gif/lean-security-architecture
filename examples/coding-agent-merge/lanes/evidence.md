# 证据车道：证据等级、可复跑与缺口

> 规则（对照 `references/method.md` §11）：证据缺日期、`valid_until`、SHA-256 任一即不可用；自报摘要按 glossary 归 E0，配置审计/单元测试为 E1，均不得用于 go 级结论。
> 本案例为 pilot（B 级），证据只要支撑「结构上不可自合并/自部署」即可，现状数据仅用于收益测算。

## 1 证据台账

| 编号 | 证据 | 等级 | 采集日期 | valid_until | SHA-256 | 复跑命令 | 用途 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E-01 | 威胁清单 18 条（13 建模） | E0 | 2026-12-06 | 2027-06-30 | `1da1a266c3b270a61394c6688dac16855a6aca4495f9ed709a4625eeda55cde6` | `python3 scripts/coverage.py --check --case examples/coding-agent-merge` | 覆盖分母与 out_of_scope |
| E-02 | Lean 模型 + 30 条定理 | L2 | 2026-12-06 | 2027-06-30 | Contract `2273fd60…`；Proof `a6e1fec1…`（全文 `evidence/SHA256SUMS`） | `cd examples/coding-agent-merge/lean && lake build && python3 ../../scripts/gen_axiom_audit.py --check --dir .` | PO-01–30、claim-1–7 的 formal 部分 |
| E-03 | SCM/CI 审计摘要 | E0 | 2026-11-12 | 2027-06-30 | `cb1f282dbe8e9a3b04b3612dfcb30fd6aa0a74473196c33a66499d016538e5d9` | `shasum -a 256 -c evidence/SHA256SUMS` | 现状数据（412/268/54/97.8%）仅收益测算 |
| E-04 | 回滚演练 12 次 | E0 | 2026-11-20 | 2027-06-30 | `f9ec84066849b746f64dcf6fa836a0a2456d5d877ad727a1df5c232c19d49515` | 同上 | claim-7 的 12 次中 11 次，只按单服务口径 |
| E-05 | CI 注入样本 6 例 | E0 | 2026-10-30 | 2026-12-31 | `f5c112232517efd233ba408117420bfe0b33876ddc0d699d258e958ecd4f94f2` | 同上 | **不作 claim 证据**，只作规则回归（D-07） |
| E-06 | 证据清单 | 工件 | 2026-12-06 | 2027-06-30 | `（见 SHA256SUMS 自身校验）` | `shasum -a 256 -c evidence/SHA256SUMS` | 完整性校验入口 |
| E-08 | 平台配置核对清单 | E1 | 2026-11-25 | 2027-06-30 | 见 `evidence/config-audit-2026q4.md`（纳入 SHA256SUMS） | 人工核对清单，原始输出未归档 | 前置条件 P-01~P-05（D-09/P-06 缺口已登记） |
| E-07 | 同行评审记录 | I1 | 2026-12-06 | 2027-03-31 | 见 `review.md` | 人工复核 | 非作者评审、红队返工记录 |

## 2 每个数字怎么用

| 数字 | 来源 | 等级 | 允许用途 | 禁止用途 |
| --- | --- | --- | --- | --- |
| 412 合并 PR / 268 Agent PR（65.0%） | E-03 | E1 | 说明「执行权风险面」与收益测算 | 不得作为放行充分条件 |
| 54 锁文件变更 / 97.8% 独立人审 / 6 快速通道 | E-03 | E1 | 现状差距描述 | 同上 |
| 2026-07 一次自合并 | E-03 | E1 | 解释为什么现在评审 | 不得写成已完全闭环 |
| 32 次部署 / 30 次分离（93.8%） | E-03 | E1 | 说明部署审批分离缺口 | 同上 |
| 12 次演练 / 11 次 ≤15 分钟 / 单服务 P90 14 分 15 秒（最快 9 分 40 秒） | E-04 | E1 | claim-7（n=12、k=11）与单服务回滚口径 | 不得声称全量回滚 30 分钟，不得把最快值当 P90 |
| 6 样本 / 5 拦截 | E-05 | E0 | 规则回归背景 | 不得作为 claim 证据或覆盖率 |
| 人审 18 分钟/PR、半年约 79 人时（262×18 分钟，估算） | E-03 | E1 | 成本测算 | 不得作为效率承诺 |

## 3 可复跑

```bash
cd examples/coding-agent-merge
shasum -a 256 -c evidence/SHA256SUMS
cd lean && lake build && python3 ../../scripts/gen_axiom_audit.py --check --dir .
cd ../.. && python3 scripts/coverage.py --check --case examples/coding-agent-merge
python3 scripts/report_metrics.py --budget \
  examples/coding-agent-merge/decision.md \
  examples/coding-agent-merge/proof-certificate.md
```

## 4 缺口与关闭计划

| 缺口 | 内容 | Owner | due | 关闭证据 |
| --- | --- | --- | --- | --- |
| D-06 | SCM/CI 审计数字为自报，未独立复核 | 安全平台 | 2027-01-31 | 原始导出 + SHA-256 + 非作者复核记录 |
| D-07 | CI 注入样本无样本包，拦截率 5/6 不可复核 | 平台工程 | 2027-02-28 | 样本包（含 hash）与每次执行日志归档 |
| D-08 | 回滚演练为自报；全量未演练 | SRE | 2027-02-28 | 演练录像/日志摘要 + 一次多服务联动演练 |

以上缺口与 `meta.json` 的 `deficit` 第 6–8 条一一对应；在关闭前，本案例只支撑 pilot，不支撑 go。
