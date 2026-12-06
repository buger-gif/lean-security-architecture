# SCM / CI 审计摘要（2026 上半年，试点仓库）

> 证据等级 **E1（自报摘要，未独立复核）**。Owner：平台工程（SCM 治理）。采集日期 2026-11-12，有效期至 2027-06-30。原始导出未归档，独立复核列 `meta.deficit` 的 D-06。

## 1 数据口径

- 范围：3 个 Kubernetes 试点仓库，main 分支，2026-01-01 至 2026-06-30。
- 合并口径：merged PR（不含 revert 后再合入）。
- Agent PR：提交者身份为 Agent 服务账号、且 PR 事件链中无人工提交的 PR。
- 独立人审：approve 者 ≠ PR 作者、且 approve 时未见同一评审人对该 PR 的 `changes-requested` 后重批。
- 快速通道：带 `fast-track` 标签、绕过双人审批的合并。

## 2 结果摘要

| 指标 | 值 | 说明 |
| --- | --- | --- |
| 合并 PR 总数 | 412 | 3 仓库 main 分支 |
| Agent 发起 PR | 268（65.0%） | 412 中的占比 |
| 触及锁文件变更 | 54 | package-lock / go.sum / poetry.lock |
| 独立人审覆盖 | 262（97.8%） | 其余 6 个走快速通道 |
| 快速通道合并 | 6（1.5%） | 其中 4 个 Agent PR |
| 事后发现的自合并 | 1（2026-07） | 开发分支 → main 的一次合并用了 Agent 服务账号执行 |
| 部署审计次数（2026-Q3） | 32 | 见发布系统导出 |
| 合并审批人与部署审批人分离 | 30（93.8%） | 2 次同人，均为值班交接 |

## 3 提取方法（可复跑）

```sql
-- 合并 PR 总数与 Agent 占比
SELECT count(*) AS merged_prs,
       count(*) FILTER (WHERE author_is_agent) AS agent_prs
FROM scm.pull_requests
WHERE repo IN ('pilot-a','pilot-b','pilot-c')
  AND base = 'main' AND merged_at IS NOT NULL
  AND merged_at >= '2026-01-01' AND merged_at < '2026-07-01';
```

```bash
# 复核独立人审覆盖率
python3 - <<'PY'
import json
d = json.load(open('scm-export-2026H1.json'))
merged = [p for p in d['prs'] if p['merged']]
indep = [p for p in merged if any(
    r['state'] == 'APPROVED' and r['author'] != p['author'] and r['author'] != p['agent_account']
    for r in p['reviews'])]
print(len(merged), len(indep), len(indep) / len(merged))
PY
```

## 4 限制

- 口径来自内部导出，无法对外复算；2026-07 自合并为启动本评审的事件，复盘记录未独立归档。
- 快速通道的 6 个样本未逐条标注豁免理由，规则漂移风险已登记证书 §12。
- 本文件不作为 `go` 级证据；试点结束前的独立复核见 D-06 关闭证据。

## 5 人审时长估算（估算口径，非计时工件）

- 方法：研发效能自报的 3 名评审人 review 会议中位数约 18 分钟/PR，无计时工件，故该数字为 **E0 估算**，只用于成本量级，不作效率承诺。
- 计算式：262 次独立人审 × 18 分钟 ≈ 78.6 人时/半年（3 仓库、每周 ≤40 个 Agent PR 的试点上限下）。
- 若试点后 PR 量翻倍，人审成本按同一系数线性外推；关闭证据是把计时表归档进 `evidence/` 并抽查 10 条。
