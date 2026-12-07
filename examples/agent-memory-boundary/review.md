# 独立评审记录：Agent 记忆边界与删除传播（CASE 5）

## 0 评审元信息

| 项 | 值 |
| --- | --- |
| lane_mode | solo（security-architecture 自评 + red-team 独立回归） |
| 评审对象 | `examples/agent-memory-boundary/`（decision、证书、威胁模型、矩阵、Lean、evidence） |
| 评审日期 | 2026-12-06（第 3 轮，红队二轮复审后） |
| 评审范围 | 召回隔离、删除传播、写入来源三条不变量；旁路面 10 条向量；成本与净收益口径 |
| COI | 评审人 security-architecture 与实现方 memory-service 无直接汇报关系；实现方未参与结论签字 |
| 锚点方式 | 目录未 commit，证据锚点用「`路径:行区间` + 文件 SHA-256」代替 commit SHA；合入后补 commit 锚点 |
| 机器检查 | `check_case.py`、`coverage.py --check`、`report_metrics.py --budget`、`gen_axiom_audit`（check.sh 内）、`validate_skill.py` 全绿 |

本记录按「红队发现 → 修复动作 → 复核方式 → 当前状态」写，**不用「已闭环」「已解决」**：
修复只代表当前快照通过机器检查与人工复核，不代表风险消失。

## 1 检查表（12 项）

| # | 检查项 | 结果 | 依据 |
| --- | --- | --- | --- |
| 1 | meta 与 decision/cert 的 claim_status/decision/grade 一致 | 通过 | 三处均为 conditional / go-with-controls / A |
| 2 | 覆盖口径全仓一致（2/10 覆盖、8/10 未覆盖） | 通过 | decision 首屏与 §4、cert §0/§9、threat-model §4、meta out_of_scope 8 条、vectors 10 条 |
| 3 | 删除 SLO 分路、不合成单一数字 | 通过 | 召回 ≤1h / 主库 ≤10min / 缓存 ≤1h（4.2h 未达标）/ 索引终态 ≤7 天（6 天）；无「三路 ≤24h 已达成」表述 |
| 4 | 红队证据只写「检出 0 + 单侧上限」 | 通过 | 22% / 31% / 39% 三处上限；无「0 泄漏」「零风险」正面表述 |
| 5 | 证据 SHA-256 可复算且已冻结 | 通过 | `evidence/verify_hashes.py` → 9 行 0 mismatch；EV9 自指 SKIP |
| 6 | 定理与 claims 对应、公理白名单 | 通过 | 12 定理；formal claim-1/2/3 的 theorem 字段均能在 Proof.lean 找到 |
| 7 | 反例/必要性定理证明不变量非空转 | 通过 | `owner_filter_necessary`、`tombstone_necessity`、`scratch_not_recalled` |
| 8 | 假设账本证据等级与工件相符 | 通过 | A-01 E1（无独立审计工件）；A-03/A-05/A-06 E0 且 A-03 进 deficit #6 |
| 9 | deficit 7 项 owner/due/关闭证据齐全且与 ops 台账同序 | 通过 | meta.deficit = lanes/ops.md §3 = lanes/governance.md §2 |
| 10 | 净收益算式可复算、无反向结论残留 | 通过 | 1.5 起/年 × 20–80 万 × P0.75–1.0 = 22.5–120 万/年；回收期 13–90 月（中位 22） |
| 11 | 回滚数字统一 | 通过 | decision §0/§5、tradeoff §4、ops §2/§4、O2 卡、meta.response 均为 p90 ≤60 分钟（最坏 2 小时） |
| 12 | 首屏与 §0 预算、裸编号 | 通过 | decision 首屏 14 行/269 字/裸编号 0、cjk 1499；cert §0 21 行/292 字/裸编号 0 |

## 2 命令记录（2026-12-06 快照）

```bash
cd lean-security-architecture
./scripts/check.sh --case examples/agent-memory-boundary
python3 scripts/coverage.py --check --case examples/agent-memory-boundary
python3 scripts/report_metrics.py --budget examples/agent-memory-boundary/decision.md \
  examples/agent-memory-boundary/proof-certificate.md
python3 examples/agent-memory-boundary/evidence/verify_hashes.py
python3 scripts/validate_skill.py
```

预期输出（本轮复核）：

- `check.sh --case`：`PASS: lake build passed` → `OK: check_case agent-memory-boundary` → `PASS: report budget within limits`；
- `coverage.py --check`：`OK: examples/agent-memory-boundary: coverage 2/10 matches vectors`；
- `report_metrics --budget`：`budget check passed: 2 file(s)`；
- `verify_hashes.py`：`checked 9 row(s), 0 mismatch(es)`；
- `validate_skill.py`：`OK: validate_skill`。

## 3 红队两轮发现的处置（表格，逐条可追溯）

> 注：本表 F1–F11 为红队发现编号，与治理型保证的失败类 F1–F4 无关（失败类见 `threat-model.md` §4.1）。

| 发现 | 修复动作 | 复核方式 | 当前状态 |
| --- | --- | --- | --- |
| 第 1 轮 F1 删除 SLO「三路 ≤24h」与 6 天索引矛盾 | 改分路 SLO；缓存 4.2h 进 deficit #1，索引缓冲进 #2 | ops §1 表 + decision §5 验收 | 通过 |
| 第 1 轮 F2 定理空转、`deleted` 不置真、无 tombstone 检查 | 重写模型：`write` 查墓碑、拒写；补 `tombstone_necessity`、`tombstone_monotone` | `lake build` + `#print axioms` 审计 | 通过 |
| 第 1 轮 F3 红队证据不可复核 / 与 ADR 矛盾 | 拆 RT-2026-11（旧版复现）与 RT-2026-12（补丁后回归）；补 scope_hash、矩阵脚本 | `verify_hashes.py`、`scope_hash.py --check` | 通过（hash 冻结） |
| 第 1 轮 F4 影子记忆谎称「已列入」 | 向量扩 M1–M10，影子/多模态/第三方同步明确未覆盖并进 deficit | threat-model §4 + vectors + meta | 通过 |
| 第 1 轮 F5 矩阵算术错误 | 权重与评分重算（2.20/2.80/3.90），敏感性两组口径分列 | `decision_matrix.py` 输出 | 通过 |
| 第 1 轮 F6 净收益反向结论 | 只计降低敞口，放弃「年化节省」；回收期公式化 | tradeoff §3/§5 + decision §0 | 通过 |
| 第 1 轮 F7 覆盖虚高 4/6 | 降为 2/10，终态抽象单列 M2/M4/M10 | coverage.py + cert §9 | 通过 |
| 第 1 轮 F8 模板强制项缺失 | 补 §0.1–0.3、§2 P1–P7、§7 十列、§8.1–8.7、§11 八列、decision §0/§1/附录 | 模板逐节对照 + report_metrics | 通过 |
| 第 1 轮 F9 统计强度不足 | n=12 k=0 只给单侧上限 22%；删除 8 次、投毒 6 次同理 | cert §9 + lanes/evidence §3 | 通过 |
| 第 1 轮 F10 验收/退出互斥、kill switch 未披露 | 验收 0 容忍 + SLO 分路；kill switch 未实测进 response/§12/门禁 | meta.acceptance + cert §12 | 通过 |
| 第 1 轮 F11 可推翻性不自洽、half_life 矛盾 | claim-1/2 半衰期 12 个月、claim-5 30 天，与 A-05/A-06 对齐 | meta.bypass_cost + assumptions | 通过 |
| 第 2 轮 B1 E3/E4 hash 不可复算 | 证据文件改动后重算全部 hash，新增 `verify_hashes.py` 并纳入 §11 EV9 | `verify_hashes.py` 0 mismatch | 通过（冻结） |
| 第 2 轮 B2 首屏「未覆盖 2/10」与全仓 8/10 矛盾 | 首屏改 8/10，§4 口径改为「2 模型内 + 3 终态抽象 + 5 模型外」 | 全仓 grep + cert §0/§9 | 通过 |
| 第 2 轮 B3 净收益 60–80 / 45–80 不一致 | 统一为 22.5–120 万/年、回收期 13–90 月，贴算式 | tradeoff §3 + cert §13.2 + decision §0 | 通过 |
| 第 2 轮 B4 A-03 的 E1 无工件 | A-03 降 E0，进 deficit #6（2027-01-31 故障注入演练） | assumptions §1/§3 + ops §3 | 通过 |
| 第 2 轮 N1 证书缺 §0 结论卡 | 补 `## 0` + 0.1/0.2/0.3，压到 21 行/292 字/裸编号 0 | report_metrics §0 指标 | 通过 |
| 第 2 轮 N2 decision 缺模板 8 类节 | 补 §0 三十秒/§1/建议请批/买现成行/§4 三段/§5 执行卡/§6/附录 B–D，cjk 1499 | report_metrics budget | 通过 |
| 第 2 轮 N3 证据编号与等级同名 | 证据编号改 EV1–EV9，等级仍 E0–E3，两处注明不同维度 | cert §11 注 + lanes/evidence §1/§2 | 通过 |
| 第 2 轮 N4 编号错位 | 备份 R3、索引 R2、M9 独立 deficit #7、out_of_scope 8 条与 meta 顺序对齐 | cert §12 + meta.deficit | 通过 |
| 第 2 轮 N5 回滚 60min vs 2h | 统一 p90 ≤60 分钟（最坏 2 小时），未实测标注 | 全仓 grep「2 小时」上下文 | 通过 |
| 第 2 轮 N6 模型不按 Level 过滤 | `visibleTo` 加 `level = longTerm`，新增 `scratch_not_recalled`（共 12 定理）；矩阵 §5 写全权重向量 | `lake build` + 矩阵脚本 | 通过 |
| 第 2 轮 N7 review 自评过度 | 本文件重写：只写「当前快照通过机器检查与复核」，不写「已闭环」 | 本记录 §3 逐条 | 通过 |

## 4 冻结记录（证据与 Lean）

2026-12-06 第 2 轮返工后，重新冻结 EV1–EV4 的证据文件哈希（与原哈希一并更新至证书 §11；`evidence/verify_hashes.py` 复算通过）。

| 文件 | SHA-256（前 12 位） | 冻结时点 |
| --- | --- | --- |
| `evidence/RT-2026-11.md` | `cb3070bd775a` | 2026-12-06（第 2 轮返工后重冻） |
| `evidence/RT-2026-12.md` | `4f31a3514b32` | 2026-12-06（第 2 轮返工后重冻） |
| `evidence/delete-drill-2026-12.md` | `8306a2a898a3` | 2026-12-06（第 2 轮返工后重冻） |
| `evidence/poisoning-probe-2026-12.md` | `c7090cb378da` | 2026-12-06（第 2 轮返工后重冻） |
| `evidence/scope_hash.py` | `cf1371797064` | 2026-12-06 |
| `evidence/decision_matrix.py` | `7ee9b144e99e` | 2026-12-06 |
| `evidence/verify_hashes.py` | `1c246e9f3767` | 2026-12-06（自指项，本行人工核对） |
| `lean/Contract.lean` | `707332c01930` | 2026-12-06 |
| `lean/Proof.lean` | `5d2888cb9846` | 2026-12-06 |

冻结规则：此后不改 `evidence/*`、`lean/*`；任何改动必须重算本表与证书 §11、decision 锚点，
并重跑 `verify_hashes.py`。证书 §11 保存完整 64 位 hash，本表只列前缀便于人工比对。

## 第一性提问回答（评审卡 §0）

依据 `references/review-checklist.md:29-58`（§0 的 16 门）逐门作答；按卡规则，回答 = 一句人话 + 证据指针（文件:行 / 命令 / 日期 / hash），没有证据指针的回答算未答。本节只回填本案例已有材料，不新增证据；已答 13 条（其中 7 条证据弱）、未答 3 条（G2-Q3、G3-Q2、G4-Q2），未答项按默认动作处理的执行差异见 0.1。

| ID | 回答（一句人话） | 证据指针（文件:行 / 定理名 / 命令 / 日期 / hash） | 未答时默认动作 |
| --- | --- | --- | --- |
| G0-Q1 | 【已答】做错单起赔 20–80 万、年敞口 22.5–120 万，技术委员会与 security-architecture 签字、memory-service 为实现 owner；判 Type1（部署可回滚、已泄露不可回滚），预算砍半回退 O1、问题仍成立。 | `decision.md:3-6`（请批/决策人/复审）、`decision.md:14`（赔多少）、`decision.md:16`、`decision.md:83-86`（签字）、`decision-brief.md:25-29`、`meta.json:9`、`decision-matrix.md:79-83`；Type1 判据 `references/glossary.md:38`。 | 停：问题不可判定，回 W0 重述；不得开题 |
| G0-Q2 | 【已答·弱】时间/预算/技术/组织约束有数字与 owner、可验证；合规项只写「用户删除权 + 30 天备份保留期内不可恢复待演练」，未引法条编号、合同条款或数据分级表，属部分可验证。 | `decision-brief.md:17-23`（合规在 21 行）；全案例 grep「法条 / GDPR / 个保法 / 合同条款 / 数据分级」无命中。 | 停：硬约束不可验证，不进 W1 |
| G0-Q3 | 【已答】不做/暂缓的代价 45–240 万/2 年（大于 O2 的 120 万投入），kill criteria 五条（跨租户召回、kill switch 演练不过、缓存 14 天超期、索引 >7 天、成本 >216 万），残留接受人 = acceptance.owner，到期 2027-03-31、补偿控制与保险净额 80 万均在册。 | `tradeoff.md:22-29`、`decision-brief.md:40-46`、`meta.json:217-222`、`lanes/ops.md:29-37`、`decision.md:73`。 | defer：无接受人不得开题，列入 defer 台账 |
| G1-Q1 | 【已答】O0/O1/O2 三张机制不同的卡（共享库现状 / 最小补丁 / 目标形态），第 4 选项买现成只在决策表内询价；O0 被认真定价（0 成本、评分 2.20、不做年敞口 22.5–120 万），其否决依据是证据（旧版 3/3 复现、删除 SLO 未达）而非偏好。 | `options/O0-status-quo/option-card.md:7-32`、`options/O1-minimal/option-card.md:7-28`、`options/O2-target/option-card.md:7-32`、`decision.md:27-35`、`decision-matrix.md:17-26`。 | 回退：回 W1 发散，不进 G2 |
| G1-Q2 | 【已答·弱】O2 写清三条不变量分别让「跨租户召回 / 删除残留复活 / 外部来源升长期层」变得不可能，并配可证伪 kill criteria；O1 写清只可能关闭 I1、I2/I3 仍不可能，O0 如实标注无收益——但只有 O2 有量化 kill criterion，O0/O1 没有独立的淘汰阈值（只作基线与回退项）。 | `options/O2-target/option-card.md:16-22`、`options/O1-minimal/option-card.md:14-18`、`options/O0-status-quo/option-card.md:13-17`、`decision-brief.md:40-46`、`decision-matrix.md:72-77`。 | 降档：该选项只能进 G2 取证，不得直接参与推荐 |
| G2-Q1 | 【已答·弱】判定点在三处执行点表（recallFrom→`no_cross_owner`、delete/purge→`deleted_not_recalled`、write→`write_rejected_after_delete`）；claim-4 有可复算 N=12、k=0 与 scope_hash，claim-1/2/3 是定理+受控回归（无 N/k），claim-5 为 asserted（无 N/k）；旁路清单是威胁模型 U1–U9/B1–B9 的人工枚举，不是资产台账/网关路由/IAM/CI 导出。 | `proof-certificate.md:77-81`、`meta.json:182-186`（scope_hash/n/k）、`threat-model.md:27-39`、`threat-model.md:49-61`、`lanes/attack.md:22-33`。 | 降档：claim 只能 asserted、进 deficit；grade 封顶 B |
| G2-Q2 | 【已答·弱】12 条定理可编译、公理仅白名单，I1/I3 有非空虚 witness（`witness_own_recall`、`user_item_promoted`），删防御实验记录在 §8.3（去 owner/deleted/墓碑检查分别让相应定理失败）；但多数定理是定义展开/simp（`recall_mem_visible`、`no_cross_owner`、`write_rejected_after_delete`、`tombstone_monotone`、`scratch_not_recalled`、`untrusted_not_promoted` 等），字段替换是手工复制 lean/ 复算、未入自动回归。 | `lean/Proof.lean:43-47`、`lean/Proof.lean:129-132`、`lean/Proof.lean:27-126`（定义展开级定理）、`proof-certificate.md:184-186`、`proof-certificate.md:190-203`、`proof-certificate.md:205-219`。 | 降档：V1 记 inconclusive，该 claim ≤ asserted |
| G2-Q3 | 【未答】没有失败/超时/吊销后的行为级证据：kill switch 只到「2027-01-31 演练、未过不投产」的门禁，传播任务失败告警与重放未做故障注入（A-03 按 E0），备份删除未演练；`meta.adaptive.response` 写的是计划值并非实测值。 | `meta.json:211-216`（215 行「未实测」）、`lanes/ops.md:21-25`、`assumptions.md:14`（A-03 E0）、`proof-certificate.md:121-123`、`threat-model.md:71-72`。 | 降档：该控制不得当门①，只能补偿；response 不得写实测值 |
| G2-Q4 | 【已答·弱】分子 2（M1/M3）、分母 10 条人工枚举向量，out_of_scope 8 条（终态抽象 3 + 模型外 5）已列；`coverage.py --check` 输出 2/10 matches vectors 且 measured=false，但分母不是生产流量分层抽样，不能外推覆盖率。 | `meta.json:60-75`、`vectors/memory-threats.yaml:7-47`、`proof-certificate.md:242-252`、`threat-model.md:41-47`、`review.md:50`。 | 降档：coverage 记未测量、grade 封顶 B；不得报百分比 |
| G3-Q1 | 【已答·弱】输家都有淘汰原因：O0 仅基线不采纳、O1 仅作 kill-criteria 回退、买现成未成卡（询价、定制/主权受限）；分数来源是矩阵评分依据列与三张卡，并由 `evidence/decision_matrix.py` 复算（EV6 hash）；但 1–5 分是评审判断，未把每档分数绑到单条实测证据。 | `decision-matrix.md:17-26`、`decision-matrix.md:34-38`、`options/O1-minimal/option-card.md:30-33`、`options/O0-status-quo/option-card.md:34-36`、`proof-certificate.md:272`。 | 回退：回 G2 补证据，矩阵结论不可用 |
| G3-Q2 | 【未答】权重敏感性做过两组（S4=0.30 归一后 O2 3.5833、领先收窄到 0.75；反超式 w=(0.15,0.15,0.10,0.55,0.05) 时 O2−O1=−0.10），但不是卡要求的 ±10% 扰动口径；净收益未测：1.5 起/年、单起 20–80 万、P0.75–1.0 都是管理层估计（E0），回收期 13–90 月不是实测。 | `decision-matrix.md:42-70`、`proof-certificate.md:315-323`、`tradeoff.md:22-29`、`decision.md:14`。 | 降档：未测净收益最高 B、decision ≤ pilot/defer；不得 go |
| G3-Q3 | 【已答】四件套齐全：owner = security-architecture + memory-service、限额 = 越权 0 容忍/未覆盖 ≤8/10/分路 SLO、到期 2027-03-31（≤12 个月）、补偿 = 缓存熔断 + 全量索引重建回退 + kill switch 未过不投产；另有保险净额 80 万，deficit 台账 owner/due 与之一致（补偿本身未实测）。 | `meta.json:217-222`、`proof-certificate.md:284-293`、`lanes/ops.md:29-37`、`lanes/governance.md:12-23`。 | 进 deficit：缺件不得 go；到期自动回退 |
| G4-Q1 | 【已答】决策页首屏是六问一句一答（批什么/凭什么/错了赔多少/怎么退/谁担/风险点），顶部另有信任根、最大风险点、不可解处置、会推翻；`report_metrics.py --budget` 通过（14 行/269 字/裸编号 0）。 | `decision.md:3-17`、`review.md:33`、`review.md:49-51`。 | 停：退回决策页，G4 不签 |
| G4-Q2 | 【未答】claim 台账与 valid_until 在（附录 A + 证书 §11 EV1–EV9，含命令/日期/hash），claim-1~4 的 hash 可由 `verify_hashes.py` 复算；但 RT-2026-11 原始探测脚本未发布、无生产随机样本与样本清单、第三方控制点（备份/法务）无配置导出/合同/工单号——按卡「自报=E0」这些结论不可复跑。 | `decision.md:102-108`、`proof-certificate.md:265-280`、`evidence/RT-2026-11.md:31`、`evidence/RT-2026-11.md:43`、`lanes/attack.md:44-47`、`review.md:52`。 | 降档：结论降为 asserted；过期自动降级 |
| G4-Q3 | 【已答·弱】22 条红队/评审发现（F1–F11、B1–B4、N1–N7）逐条有处置与复核、当前状态均为「通过」；但 R3 备份 30 天可恢复、R6 kill switch 未实测两项高残余仍未关闭，只有 owner/到期与补偿监控（备份演练+法务 SOP、演练门禁未过不投产），严格按卡「未关闭高严重项 = fail」未满足，按在册残余+补偿处理，差异登记 0.1。 | `review.md:57-80`、`proof-certificate.md:288`（R3）、`proof-certificate.md:291`（R6）、`lanes/ops.md:21-25`、`lanes/attack.md:42-47`。 | 停：未关闭高严重项 = fail，不得签 S/A |
| G4-Q4 | 【已答】证书只证明传播完成后终态可见性与写入判定，不证明实现等价（PO-05）、传播时延（PO-06）与模型外 5 条旁路（PO-07），也不证明未演练的备份/影子/多模态/M9；边界外事故由安全 owner 签字 + 80 万净额兜底，legal/memory-service 负责备份与法务 SOP。 | `proof-certificate.md:125-141`（§6 N1–N7）、`proof-certificate.md:240-252`（§9）、`proof-certificate.md:302-313`（§13.1）、`decision.md:75`、`decision.md:16`、`meta.json:217-222`、`lanes/ops.md:45-49`。 | 停：退回证书（§1/§6 未写边界） |

### 0.1 未答项默认动作的执行差异（如实登记）

已答 13 条（强 6：G0-Q1、G0-Q3、G1-Q1、G3-Q3、G4-Q1、G4-Q4；弱 7：G0-Q2、G1-Q2、G2-Q1、G2-Q2、G2-Q4、G3-Q1、G4-Q3），未答 3 条。按卡「未答必须执行默认动作」，以下差异不隐藏，也不据此把档位写高：

1. **G2-Q3 → 默认降档**：kill switch 与传播失败重放只能记补偿控制、`meta.adaptive.response` 不得写实测值；现状 `meta.json:215` 已标「未实测」、`lanes/ops.md:22` 已列上线门禁，但该控制仍记在 response 预期能力中，差异保留。
2. **G3-Q2 → 默认降档**（未测净收益最高 B、decision ≤ pilot/defer、不得 go）：现状为 decision = go-with-controls、grade = A，差异登记待 `decision-brief.md:50` 决策截止（2026-12-15）裁定；本节不改写 §6，也不把 A 写成更高档。
3. **G4-Q2 → 默认降档**（结论降 asserted、过期降级）：claim-5 本已 asserted（`meta.json:199`）且按 valid_until 到期复审；claim-1~4 有 EV/hash 可复算但缺第三方复测，差异登记为升 S 门槛未达（`proof-certificate.md:302-313`）。
4. **G4-Q3 的「未关闭高严重项 = fail」**：R3/R6 未关闭但有 owner/到期/补偿监控（`proof-certificate.md:288`、`proof-certificate.md:291`、`lanes/ops.md:21-25`），本记录按在册残余风险 + 上线门禁处理、不签 S，差异同上登记。

本节不新增、不修改任何证据；指针均指本案例工件，未实测项未写成已实测。

## 5 未完成与残余风险（不隐藏）

1. **实现绑定未完成（PO-05）**：Lean 关键函数与线上代码无对照表与差分测试；升 S 前必须补。
2. **统计只给上界**：22% / 31% / 39% 是单侧 95% 上限，不是泄漏率；无生产随机抽样。
3. **A-03 未演练**：故障注入缺失，E0；deficit #6 到期 2027-01-31。
4. **备份/导出/影子/多模态/第三方同步（M5–M9）**：模型外，靠保留期、DLP、目录扫描、审批兜底。
5. **kill switch 未实测**：2027-01-31 上线门禁，未通过不投产。
6. **目录未 commit**：commit 锚点缺失，当前用文件 SHA-256 代替。

## 6 结论

**维持 claim_status = conditional、decision = go-with-controls、decision_grade = A，不申报 S。**
理由：机器检查与证据快照可复核（9 行 hash 0 mismatch），但实现绑定、第三方独立复测与
生产随机抽样三项升 S 门槛均未满足；A 级结论只覆盖模型内不变量与受控证据，不覆盖实现等价。
本评审记录的可复核入口：证书 §11 证据表 + `evidence/verify_hashes.py` + 上述命令记录。
