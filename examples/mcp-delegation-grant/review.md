# 评审记录

## 评审状态

- 模型与证书：作者自检完成（lake build、公理审计、覆盖一致性、文档预算四项机器检查通过）。
- 独立评审：**未进行**（计划 2027-03-31 前由 case-reviewer 独立复核）；这是定级 B 而非 A 的原因之一。
- 利益冲突：无；作者为平台安全团队成员，本决策不影响个人绩效或采购标的。

## 已检查

| 检查 | 结果 | 证据 |
|---|---|---|
| 模型可编译 | 通过 | `cd lean && lake build`，15 条定理，0 error |
| 公理白名单 | 通过 | `gen_axiom_audit.py --check --dir lean`；前 10 条仅 propext，回归 5 条无公理 |
| 覆盖一致性 | 通过 | `coverage.py --check --case examples/mcp-delegation-grant`，4/10 |
| 文档预算 | 通过 | `report_metrics.py --budget`（2026-12-06 复跑）；decision 首屏 14 行/235 字/裸编号 0；证书 §0 21 行/223 字 |
| 假设与 deficit 对账 | 通过 | assumptions.md A-01–A-08 与 D-01–D-08 一一对应，D-09 为净收益 |
| 禁词与占位符扫描 | 通过 | check_case.py 的 placeholder 与绝对化用词规则 |

## 返工记录（第 1 轮独立红队后）

| # | 发现 | 修复 |
|---|---|---|
| 1 | decision_grade=B 却写 go-with-controls，违反 method 档位规则 | 改为 decision=pilot，meta/decision.md/cert/README/brief 统一 |
| 2 | 净收益写「正」，无实测来源 | 改为「未测量」，补 method §1.6.1 原始威胁路径表与 D-09 |
| 3 | claims 写「路径被阻断」属外推 | claim 收紧为模型字段陈述，证书 §6 补「能区分/不能区分哪些世界」 |
| 4 | claim-5 覆盖分母 n=6/k=6 造假 | 改 n=10/k=4，measured=false，向量扩到 10 条 |
| 5 | §0 用粗体规避预算且首屏 26 行/412 字 | 恢复 `## 0` 标题；第 2 轮复跑实测 21 行/223 字，裸编号 0 |
| 6 | E1 虚标、D 日期三套、PO 注释错位 | 假设降 E0，D 日期统一 2027-03-31，Proof.lean 注释对齐 PO-07/08/09 |
| 7 | 缺 4 条必测旁路 | threat-model 扩到 10 向量并加 §7 必测面对照 |
| 8 | 响应 p90 与 §8 基线不符、接受无具名与限额 | 改为 5/15/15/72 分钟设计目标，补责任角色与 ¥80 万/¥200 万限额 |

## 返工记录（第 2 轮独立红队后）

| # | 发现 | 修复 |
|---|---|---|
| 9 | 首屏无「挡住/挡不住」技术点，仅裸计数 6/10 | 新增结论行点名 confused deputy、供应链、版本漂移、描述注入、代批、直连 stdio、参数回传；裸计数保留在状态行 |
| 10 | 首屏「信任根」写成模型机检（E2 证据） | 改为 Hub 按 sub 签发、Server 校验 aud、grant 目录四眼（A-01～A-03，均 E0）及失效后果 |
| 11 | 页面称「（具名）」接受人，但全案未签署 | 改为「待签署：AI 平台负责人（S8）」；证书 §12 与签字节同步 |
| 12 | 证书 P5 的 deficit 编号 D-04→D-05；§0 下一步与 §14 矛盾 | 编号更正；下一步改为「D-01–D-09 全部关闭后重评（见 §14）」 |
| 13 | tradeoff.md 残留「阻断 confused deputy」外推（P0-3 交付面） | 改为「收窄 aud 与拒转发；confused deputy 未阻断」 |
| 14 | 自检数字失真 | 按 report_metrics 复跑真值更新（见「已检查」） |
| 15 | PO 集不约束 permitted 能力语义（N1） | 证书 §8 补突变实验说明；vectors 对 V1/V4 加 `partial: true`；负信息带前置条件缺口改 7 |

## 第一性提问回答（评审卡 §0）

按 `references/review-checklist.md` §0 逐门作答，证据指针为案例内文件:行；机器检查引用 `review.md`「已检查」中的作者自检记录（2026-12-06），本次未独立复跑全部命令。未答项按 §0 默认动作留痕；本表不改变 `meta.json` 现有 pilot / conditional / B 结论，也不把本 case 提高到 A/S。

| ID | 回答（一句人话） | 证据指针（文件:行 / 定理名 / 命令 / 日期 / hash） | 未答时默认动作 |
|---|---|---|---|
| G0-Q1 | 赔的是未建模的供应链/目录治理等残余风险，限额单起 ≤¥80 万、年 ≤¥200 万（限额口径非实测分位）；签字人=AI 平台负责人（待签署）+各 Server Owner；可逆性标 Type1，依据是决策跨信任边界且涉及凭据与数据面，但案例未单列判定依据（O1「可逆性高」只是部署回滚口径）。 | `meta.json:9`（type1）、`meta.json:221-223`；`decision.md:10-12`；`proof-certificate.md:192-199`；`threat-model.md:15-19`（信任边界）；`references/glossary.md:38`（Type1 定义）；`decision-matrix.md:6` | — |
| G0-Q2 | 硬约束是规范/配置级可验证来源：MCP 2025-06-18 的 OAuth 2.1 授权章节（E1 公开文档）与 TTL≤15 分钟、aud 校验、egress 的配置基线；但没有合同、数据分级或密钥边界条文，硬约束仍停在规范/设计层。 | `proof-certificate.md:89`、`:181`（MCP 规范 E1，2025-06-18）；`proof-certificate.md:44-56`（P1-P9）；`lanes/ops.md:6`；`lanes/governance.md:14-20` | — |
| G0-Q3 | 不做的代价是现状 confused deputy 与 token passthrough 继续敞开、最便宜路径 <0.5 人日（设计估算未实测）；kill criteria 为 aud 抽检失败、重放成功、拒绝率<90%、误拦率>2%、kill switch 失败等任一触发即停试点；残留接受人=AI 平台负责人（待签署）+各 Server Owner。 | `decision.md:24`、`:89`；`proof-certificate.md:251-255`；`tradeoff.md:15-17`；`meta.json:221-224`；`proof-certificate.md:192-199` | — |
| G1-Q1 | 有 O0/O1/O2 三个机制不同的选项（直连长寿命 token / 短 TTL+aud+拒转发 / per-request capability+四道门+egress）；O0 被定价为 0 迁移成本+风险敞口，但最省力路径 <0.5 人日只是设计估算、未实测。 | `meta.json:86-90`；`options/O0-status-quo/option-card.md:5-13`、`options/O1-minimal/option-card.md:5`、`options/O2-target/option-card.md:5`；`decision-matrix.md:5-7`；`tradeoff.md:5`；`lanes/attack.md:5` | — |
| G1-Q2 | 未答（部分）：三张选项卡只有收益/结论，没有逐选项可证伪 kill criterion；「让什么不可能」可从卡 §2/§6 摘到（O1 收窄 aud 与转发、O2 四门在模型内闭合、O0 不强制任何边界），但只有案例级推翻条件。 | `options/O0-status-quo/option-card.md:23-25`、`options/O1-minimal/option-card.md:23-25`、`options/O2-target/option-card.md:23-25`（均无 kill criterion）；`decision.md:89`（仅案例级）；`adr.md:21-25`（备选否决理由） | 降档：该选项只能进 G2 取证，不得直接参与推荐 |
| G2-Q1 | claim 的判定点在证书 §6「模型能/不能区分」清单与 §8 PO 表；旁路清单来自手工威胁模型 10 条向量（vectors 文件冻结 sha256），不是资产台账/网关路由/IAM/CI 枚举；N=10、k=4、N-k=6 且 measured=false。 | `proof-certificate.md:97-99`、`:122-138`；`threat-model.md:31-46`；`meta.json:198-200`（sha256、n/k）、`:72-85`（coverage/out_of_scope）、`:194-202`（claim-5） | — |
| G2-Q2 | 未答（部分）：15 条定理可编译、公理仅 propext，但唯一突变实验（permitted 改恒真）显示 10 条 PO 仍通过、只有回归 R1/R3/R4 失败，即能力语义的 witness 是回归而非 PO；四道门逐条删除「哪个定理会失败」的突变记录缺失。 | `lean/Proof.lean:17-139`；`proof-certificate.md:140-142`（N1 突变实验）、`:177-178`（lake build/公理审计，2026-12-06） | 降档：V1 记 inconclusive，相关 claim ≤asserted |
| G2-Q3 | 未答：没有失败/超时/吊销后仍 deny 的行为级证据；MTTD 15 分钟与撤销/回滚 5-15 分钟均为设计目标，kill switch 未演练，模型只证判定函数的 deny 分支。 | `meta.json:214-219`（设计目标、kill_switch_tested_at=未演练）；`lanes/ops.md:18`、`:23`；`review.md:75`；`proof-certificate.md:122-140` | 降档：该控制不得当门，只能补偿；response 不得写实测值 |
| G2-Q4 | 分母是 `vectors/mcp-threats.yaml` 的 10 条并冻结 sha256；分子 4 条为人工映射到定理（V1/V4 标 partial），measured=false 故不报百分比；未覆盖 6 条列入 `meta.coverage.out_of_scope` 并由证书 §12 残余风险接受。 | `meta.json:198`（sha256）、`:72-85`；`proof-certificate.md:146-159`、`:10`；`vectors/mcp-threats.yaml` | — |
| G3-Q1 | 输家都有淘汰理由：O0 不采用仅作回滚参照、O2 待治理闭合后重审、ADR 另两个备选被否决；但没有加权分数，只有 0/2/5 人月成本估算（设计估算、未实测），矩阵明写不给收益数值。 | `decision-matrix.md:5-9`；`options/O0-status-quo/option-card.md:25`；`decision.md:43`；`adr.md:21-25`；`tradeoff.md:5-9` | — |
| G3-Q2 | 未答：全案没有加权评分与敏感性表，无法做权重 ±10% 翻转测试；净收益明确未测量（D-09），O0 成本只有 0 迁移+敞口定性，O0 收益与净收益均无实测。 | `meta.json:66-70`（D-09）；`decision-matrix.md:1-9`（无权重/敏感性表）；`proof-certificate.md:247`；`tradeoff.md:5-9`；`lanes/evidence.md:7-9` | 降档：未测净收益最高 B，decision ≤ pilot/defer，不得 go |
| G3-Q3 | 四件套齐全：owner=AI 平台负责人（待签署）、限额单起≤¥80 万/年≤¥200 万、到期 2027-03-31（≤12 个月）、补偿=出口网关/SIEM/日志 180 天/季度复审/kill switch；缺口是 owner 未具名签署，已记 S8 与「未检查」。 | `meta.json:220-225`；`proof-certificate.md:192-199`、`:214`（S8）；`review.md:76`；`decision.md:79` | — |
| G4-Q1 | 是：`decision.md` §0 用八行表一句一答覆盖批什么/挡住挡不住/信任根/错了赔多少/怎么退/谁担/能不能上/什么会推翻，report_metrics 预算复跑通过（首屏 14 行/235 字/裸编号 0）。 | `decision.md:3-14`；`review.md:16`（2026-12-06 复跑）；`decision.md:16-17` | — |
| G4-Q2 | 5 条 claim 有台账（statement/theorem/evidence/valid_until=2027-03-31）与可复跑命令，但只由作者自跑、无独立复跑，按「自报=E0」目前只能记 E0 待复核；对外结论也只在证书 §11 有证据表，未逐条建 claim→证据→valid_until 台账。 | `meta.json:123-212`（claims/valid_until）、`:138/155/172/189/210`；`decision.md:91-98`（附录 A 锚点）；`lanes/evidence.md:11-16`（命令）；`proof-certificate.md:173-186`（§11）；`review.md:5-6` | — |
| G4-Q3 | 未答：`review.md` 两轮「独立红队」只有作者侧发现→修复清单，没有独立账号、挑战计划/命令与「打破/未破/未试」结果；`review.md:6` 明确「独立评审未进行」，独立性只能记 I1（AI 辅助复核），不是 I2（非作者独立评审）；未关闭项有 §12 补偿与 pilot 限额，但无独立验证。 | `review.md:6`、`:20-43`；`decision.md:81-89`（挑战日志）；`proof-certificate.md:184`、`:212`（S6 未做）、`:192-199`（残余风险限额） | 停：未关闭高严重项 = fail，不得签 S/A |
| G4-Q4 | 是治理型保证问题：主要失败类为 F2 授权内滥用（合法 grant 被恶意网页/被入侵 Agent 诱导代行、内鬼越权），F3 欺骗性授权与 F4 误操作/级联次要；受害方=被代行业务用户与第三方数据所有者。证书 §6 写明 F2 主导 → claim_status 最高 conditional、decision_grade 最高 B；§12 按七环列限损/发现/归因/处置/救济断点与 owner/限额/到期；§13 前写制度信任根四问。仍不证明「滥用不会发生」。 | `proof-certificate.md` §6（主要失败类与上限）、§12（救济列、七环断点）、§13 前（制度信任根）；`threat-model.md` §4.1、§6；`decision.md` §0「被滥用/被骗/误操作」行；`lanes/governance.md`「接受与限额」 | — |

回填说明：本表由 AI 辅助复核（独立性 I1）填写，不是非作者独立评审（I2）；`meta.entry=I2` 是入口类型「既有评审」（`references/glossary.md:44`），与独立性无关。「第 1/2 轮独立红队」见 `review.md:20-43`，仅为作者侧发现→修复记录，未留独立账号、计划与结果。

## 未检查/限制

- 未做真实 Server 的 aud 校验实现逐家核查（抽样阅读）。
- 未做红队 payload 流量回放（计划 50 条），无拦截率与误拦率实测数据。
- 未做实现级 refinement；模型只覆盖判定层。
- 未做第三方 Server 供应链审计（D-08）；kill switch 未演练（S7）。
- 接受人签署未完成（S8）。

## 签字

- 作者：security-architecture（平台安全），2026-12-06。
- 独立评审：待指定，截止 2027-03-31。
- 批准：平台安全 owner 与业务安全负责人双签后进入 pilot；当前为作者建议，具名签署未完成。
