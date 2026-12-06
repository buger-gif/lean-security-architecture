# Lane：证据与可复核性（evidence）

## 1 证据分级

| 等级 | 含义 | 本 case 使用 |
| --- | --- | --- |
| E0 | 未测 | A-03 传播失败重放、A-05 墓碑保留 12 个月、A-06 备份 30 天保留 |
| E1 | 受控实验 | 红队回归、删除演练、投毒抽检、旧版复现 |
| E2 | 独立复算 | 可复算脚本（scope_hash / decision_matrix / verify_hashes）；owner 注入无独立审计工件，A-01 最高 E1 |
| E3 | 外部标准 | 未使用（无第三方认证） |

独立性：I0 自测 / I1 同组织非作者 / I2 第三方或机器可复算 / I3 多家。本 case 最高 I2（Lean 机器检查），
其余为 I0/I1；由此 claim_status 只能到 conditional，不满足升 S 档的独立性门槛。

## 2 证据清单（八列，完整哈希见证书 §11）

证据编号 EV1–EV9 与证据等级 E0–E3 是两套编号；完整 SHA-256 见证书 §11，`evidence/verify_hashes.py` 可复核。

| 编号 | 证据 | 独立性 | 关键结果 | 缺口 |
| --- | --- | --- | --- | --- |
| EV1 | `evidence/RT-2026-11.md` 旧版越权复现 | I1 | 3/3 命中；已补丁 | 只代表 2.3.x；原始脚本未发布 |
| EV2 | `evidence/RT-2026-12.md` 补丁后回归 | I1 | n=12、k=0、单侧上限约 22% | 样本框 3 对测试 / 1200 对生产（0.25%） |
| EV3 | `evidence/delete-drill-2026-12.md` 删除演练 | I0 | 召回 8 次 0 命中；缓存 p90 4.2h；索引 6 天 | 未做故障注入；未覆盖备份/导出 |
| EV4 | `evidence/poisoning-probe-2026-12.md` 投毒抽检 | I1 | n=6、k=0、上限约 39% | 未覆盖多模态/MCP 全量 |
| EV5 | `evidence/scope_hash.py` | I1 | 输出等于 meta.denominator.scope_hash | 仅复算，不产生新证据 |
| EV6 | `evidence/decision_matrix.py` | I1 | 2.20 / 2.80 / 3.90 及敏感性 | 评分为人工判断 |
| EV7/EV8 | `lean/Proof.lean`、`lean/Contract.lean` | I2 | 12 定理、公理白名单 | 模型≠实现（PO-05） |
| EV9 | `evidence/verify_hashes.py` | I1 | 复核 §11 全部 hash，失败即退出 1 | 自指项不在 §11 列 hash |

## 3 统计口径（不把 k=0 写成 0 泄漏）

- 红队回归：12 次尝试 0 次检出 → 单侧 95% 置信上限约 22%；
- 删除后召回：8 次 0 命中 → 上限约 31%；
- 投毒：6 次 0 绕过 → 上限约 39%；
- 结论只能写「未测出泄漏，上限约 22%」，禁止写「0 泄漏率」或「已证明无泄漏」。

## 4 覆盖分母

`vectors/memory-threats.yaml` 10 条：modeled 2（M1/M3）、终态抽象 3（M2/M4/M10）、模型外 5（M5–M9）。
`coverage.py --check` 输出 `2/10 matches vectors`（measured=false，因 M2/M4/M10 未声明 modeled）。
meta.coverage.modeled=2、total=10、out_of_scope 8 条，与 decision 首屏「未覆盖 8/10」一致。

## 5 证据缺口（已知）

1. 备份/导出删除未演练（M6）——高残余风险；
2. kill switch 未实测——上线门禁；
3. 无第三方独立复测——升 S 档必须；
4. 无生产随机抽样（1000 次）——当前只有固定样本框；
5. 传播任务失败重放未做故障注入（A-03，E0）——deficit #6；
6. 目录未 commit，锚点用文件 SHA-256 代替 commit SHA，需在合入后补 commit 锚点。
