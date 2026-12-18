# Agent 记忆边界与删除传播评审（CASE 5）

团队版桌面 Agent 把会话要点写入长期记忆并在后续会话召回注入 system context。本评审回答：
记忆库的**召回隔离、删除传播、写入来源**三条边界是否足够，能怎么绕过，花多少钱换到什么。

> 性质：设计评审与形式化论证，不是渗透测试、认证或合规结论；模型未与生产代码绑定（无 refinement），证明强度上限 L2。
>
> **迁移注（旧口径）**：本案例保留旧版决策页主体与证书结构（未按治理型保证逐项标注失败类与七环）；为满足当前报告硬门，已在正文最前回填完整《先看这一页（人话版）》六块，HTML 按新通用模板交付。新方法论见 `references/method.md` §17 与 `references/governance-assurance.md`。

**HTML 决策报告**：[reports/agent-memory-boundary.html](../../reports/agent-memory-boundary.html) · 新通用模板（由 `decision.md` 与 `meta.json` 经 `scripts/render_case_report.py` 生成）：深色 Hero 与首个正文区直接展示推荐结论（含边界/前提）和各选项对比，随后保留完整人话六块，再读六问、模型/Lean、评分与证据；源文档仍是唯一事实来源，HTML 只做排版。

## 结论

- **claim_status**：conditional（模型内不变量已证，实现级证据为受控实验且统计只给上界）
- **decision**：go-with-controls（分路 SLO + 召回熔断 + deficit 到期关闭，先门禁后放量）
- **decision_grade**：A；证书有效至 2027-03-31；claims valid_until 2027-06-30
- **覆盖**：2/10 向量（模型内 2；终态抽象 3：M2/M4/M10；模型外 5：M5–M9）→ 未覆盖 8/10
- **门槛**：kill switch 演练 2027-01-31 上线门禁；缓存删除 ≤1 小时、备份删除演练 2027-03-31 前关闭

## 目录

| 路径 | 作用 |
| --- | --- |
| `decision.md` | 决策一页（首屏结论卡 / 选项 / 三道门 / 旁路面 / 退出与担责） |
| `proof-certificate.md` | 证明证书（14 节 + 结论卡 + NIL 负信息带 + 假设账本 + 证据八列） |
| `decision-brief.md` / `decision-matrix.md` / `tradeoff.md` / `adr.md` | 简报 / 矩阵重算 / 取舍 / 架构决策记录 |
| `threat-model.md` / `assumptions.md` | 威胁模型（U1–U9 → M1–M10、旁路面、SLO 分路）/ 假设账本 |
| `lanes/` | 五条评审线：logic / attack / evidence / ops / governance |
| `options/` | O0 现状 / O1 最小改动 / O2 目标形态 |
| `vectors/memory-threats.yaml` | 威胁向量（10 条，modeled 2 条，供 `coverage.py` 复算） |
| `evidence/` | 红队回归、旧版复现、删除演练、投毒抽检、scope_hash / 矩阵复算 / hash 复核脚本 |
| `lean/` | Contract.lean 记忆模型 + Proof.lean 12 条定理（`lake build` 通过） |

## 快速复现

```bash
cd lean-security-architecture
./scripts/check.sh --case examples/agent-memory-boundary
python3 scripts/coverage.py --check --case examples/agent-memory-boundary
python3 scripts/report_metrics.py --budget examples/agent-memory-boundary/decision.md \
  examples/agent-memory-boundary/proof-certificate.md
python3 examples/agent-memory-boundary/evidence/verify_hashes.py
cd examples/agent-memory-boundary/lean && lake build
```

## 证据与统计口径

| 证据 | 结果 | 口径 |
| --- | --- | --- |
| 旧版 2.3.x 越权复现（RT-2026-11） | 3/3 命中跨租户记忆 | 已复现，已由 2.4.0 补丁修复 |
| 补丁后红队回归（RT-2026-12） | 12 次尝试 0 检出 | 单侧 95% 上限约 22%，**不写「0 泄漏」** |
| 删除演练（40 条四路） | 召回 8 次 0 命中 | 上限约 31%；缓存 p90 4.2h、索引 p90 6 天 |
| 投毒抽检 | 6 次 0 绕过 | 上限约 39% |
| Lean 12 定理 | `lake build` 通过 | 公理仅 propext / Classical.choice / Quot.sound |

## 已知边界（先看这里再读结论）

1. 删除 SLO 是**分路口径**：召回层 ≤1h、主库 ≤10min、缓存 ≤1h（实测 4.2h 未达标）、
   索引终态 ≤7 天（实测 6 天）、备份不可恢复 ≤30 天（未演练）；不存在「三路 ≤24h 已达成」的说法。
2. 影子记忆（M7）、多模态截图（M8）、第三方同步（M9）不在记忆库删除面内，靠本地扫描/DLP/审批兜底，
   属残余风险 R5，不是已覆盖。
3. 备份/导出（M6）30 天内可恢复已删记忆 → R3；kill switch 未实测 → R6，2027-01-31 上线门禁。
4. 模型证明的是**终态**，不证明传播时延与实现等价；实现绑定（PO-05）未完成，升 S 档前必须补。
5. 证据文件已冻结：SHA-256 见证书 §11，`evidence/verify_hashes.py` 可复核；目录未 commit，锚点用文件哈希代替 commit SHA。
