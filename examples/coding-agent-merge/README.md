# 编码 Agent 合并与部署权限评审

> 一个安全架构设计评审案例（pilot 决策）：编码 Agent 能读仓库、开 PR、跑 CI 之后，**能不能直接合并与部署？**
> 结论：生成内容与执行权必须分离；合并与部署恒为具名人类执行，Agent 只保留生成权。

**HTML 决策报告**：[reports/coding-agent-merge.html](../../reports/coding-agent-merge.html) · 新通用模板（由 `decision.md` 与 `meta.json` 经 `scripts/render_case_report.py` 生成）：深色 Hero 与首个正文区直接展示推荐结论（含边界/前提）和各选项对比，随后保留完整人话六块，再读六问、模型/Lean、评分与证据；源文档仍是唯一事实来源，HTML 只做排版。

## 1 来源与声明

- 观察对象：编码 Agent 的合并/部署权限（公开的 CI/SCM 安全机制 + 3 个内部试点仓库流程）。
- 引用：GitHub protected branches、CODEOWNERS、OpenSSF 供应链安全建议等公开文档；内部数字来自试点自报摘要（E1），不是审计结论。
- 性质：设计评审与工控式论证，不是渗透测试，也不代表任何厂商立场。证明强度上限 L2（模型层机检），未绑定生产代码。
- 案例 ID：`coding-agent-merge`；Owner：安全架构；决策：`pilot`（3 仓库 12 周）；`claim_status = conditional`；`decision_grade = B`。

## 2 快速开始

```bash
cd lean && lake build && cd ..
python3 ../../scripts/gen_axiom_audit.py --check --dir lean
python3 ../../scripts/coverage.py --check --case .
shasum -a 256 -c evidence/SHA256SUMS
```

或从仓库根：

```bash
./scripts/check.sh --case examples/coding-agent-merge
```

## 3 怎么读

1. `decision.md`：一页决策（首屏 11 行；未覆盖 5/18 已点名）。
2. `proof-certificate.md`：证明证书（§0 结论卡与负信息带 → §8 30 条证明义务 → §13 升级清单）。
3. `threat-model.md`：18 条向量、4 条攻击链、未覆盖声明。
4. `assumptions.md`：8 条假设与 E 级、降级规则。
5. `lanes/`：逻辑（模型/定理）、攻击（旁路与成本）、证据（可复核性）、运维（上线/监控/演练）、治理（权限/审计/生命周期）。
6. `options/`：A 现状 / B 最小 / C 目标；`decision-matrix.md`、`tradeoff.md`、`adr.md` 为选型记录。
7. `review.md`：第 2 轮评审记录（含红队 12 条处置与未关闭项）。

## 4 关键边界

- **只评执行权**：不评 Agent 生成质量、幻觉与内容安全。
- **模型外**：多 Agent 合谋、盲批、workflow 语义（pull_request_target）、依赖包内容、会话复用、全量回滚（见 §12 残余风险与 `meta.deficit`）。
- **证据等级**：现状与演练数字为 E0 自报摘要（按 `references/glossary.md` 的 E 级定义），只支撑 pilot，不支撑 go；平台配置核对为 E1；独立复核是 D-06/D-08 的关闭证据。
- **迁移注（旧口径）**：本案例保留旧版决策页主体与证书结构（未按治理型保证逐项标注失败类与七环）；为满足当前报告硬门，已在正文最前回填完整《先看这一页（人话版）》六块，HTML 按新通用模板交付。新方法论见 `references/method.md` §17 与 `references/governance-assurance.md`，失败类/七环以 `threat-model.md` §4.1 与证书 §13.3 为准。
- **成本口径**：单点买通 500 元；改配置 3000 元；锁文件 4000 元；审批链 4000 元；沙箱凭据 8000 元；外联通道 8000 元/月；事故 5 万元、供应链/数据 20 万元。
- **公理**：30 条定理实测 20 条无公理、7 条仅 propext、3 条三重白名单公理；无 sorry/axiom。单独复跑：`cd lean && lake build && python3 ../../scripts/gen_axiom_audit.py --check --dir .`

## 5 文件

| 文件 | 作用 |
| --- | --- |
| `meta.json` | 机器可读元数据：decision=pilot、grade=B、7 claims、9 deficit、30 artifacts |
| `decision.md` | 决策一页（结论状态/有效至/未覆盖） |
| `proof-certificate.md` | 证明证书（14 节 + §0 结论卡） |
| `threat-model.md` / `assumptions.md` | 威胁与假设台账 |
| `decision-brief.md` / `decision-matrix.md` / `tradeoff.md` / `adr.md` | 决策过程材料 |
| `lanes/*.md` | 五个工作道 |
| `options/O*/option-card.md` | 三个选项卡 |
| `vectors/coding-agent-merge-threats.yaml` | 18 条威胁向量（13 建模） |
| `evidence/` | 证据工件 + SHA256SUMS + 复跑命令 |
| `lean/Contract.lean` / `lean/Proof.lean` | 模型与 30 条机检定理 |
| `review.md` | 评审记录 |

## 6 已知限制

1. 现状与演练证据为自报（E1），D-06/D-07/D-08 关闭前只能支撑 pilot。
2. 覆盖为模型覆盖而非实测（`measured=false`），按规范封顶 A，本案例取 B。
3. 全量多服务回滚未演练（A-07 / R-09），`rollback_p90` 仅按单服务口径引用。
4. 盲批与会话复用是最高残余风险（R-01/R-06），依赖抽检与 OIDC 短时凭据兜底。
5. `coverage.out_of_scope` 受 schema 限制只能写字符串 id，详细原因见证书 §9 与 `meta.deficit`。
