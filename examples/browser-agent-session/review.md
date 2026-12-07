# 自检记录：浏览器 Agent 会话边界

本案例为单作者自检（独立性 I0），没有独立评审人，也没有外部签字。A 级证书不要求独立评审（模板口径），但 S 级升级必须 I2；本文件如实记录自检过程、发现与未检查项，不声称任何外部批准。

## 1 自检状态

1. 模型与证明：`(cd examples/browser-agent-session/lean && lake build)` exit 0（Build completed successfully (6 jobs)）；`Proof.lean` 35 条定理，`#print axioms` 全部只依赖 `[propext]`；契约 `Contract.lean` 无 sorry/axiom/unsafe/partial/#eval。
2. 公理审计：`python3 scripts/gen_axiom_audit.py --check --dir examples/browser-agent-session/lean` 输出 `axiom audit: OK`（35 条 theorem/lemma，白名单 propext、Classical.choice、Quot.sound）。
3. 证书与文档：`python3 scripts/report_metrics.py --budget examples/browser-agent-session/decision.md examples/browser-agent-session/proof-certificate.md` 通过（decision 98 行、CJK 1495、首屏 10 行/293 字、裸编号 0、mermaid 1；证书 410 行，§0 25 行/398 字/裸编号 0）。
4. 全仓检查：`python3 scripts/check_case.py --case examples/browser-agent-session --lean` OK（22/22 必填、schema、adaptive、lake build 全 PASS）；`python3 scripts/coverage.py --check --case examples/browser-agent-session` OK（9/20 与向量清单一致；measured=false，out_of_scope 为 11 条字符串 id，脚本按兼容口径只校验 id 存在）。
5. 覆盖与证据：20 条向量、9 条建模、11 条未覆盖；证书 §11 证据表 8 条，其中 E1 四条、E0 四条（40 样本、OOB 独立性、遥测、实现评审如实降级）。

## 2 已检查

| 检查项 | 结果 | 证据 |
|---|---|---|
| 必填文件齐全（22） | 通过 | check_case.py 输出 |
| meta.json schema 与 adaptive claims | 通过 | check_case.py 输出；claims AC-01..AC-07（AC-06 为 empirical，其余 6 条有 theorem） |
| theorem 名与 meta 一致 | 通过 | 6 条带 theorem 的 claim 均在 `Proof.lean` 中（AC-06 无 theorem） |
| 模型非空虚 | 通过 | sat witness `low_risk_allows`、`high_allow_witness` |
| 决策有区分力 | 通过 | 四个 `authorize_depends_on_*` witness + `forged_approval_not_trusted` |
| 反例（mutant） | 通过 | `legacy_gap`、`legacy_allows_high_without_oob` |
| 首屏预算与裸编号 | 通过 | report_metrics 输出：decision 10/293、证书 §0 25/398、裸编号 0 |
| 覆盖率与向量一致 | 通过 | coverage.py OK 9/20 |
| 绝对化短语 | 通过 | check_case.py 未报 banned phrase |
| 无占位符残留 | 通过 | 全文扫描：尖括号占位与双花括号占位均为 0 |

## 3 自检发现与修复

| # | 发现 | 修复 |
|---|---|---|
| 1 | 第 1 轮 19 条定理均为手写 Bool 定义展开，`oobGate` 定义即结论，评审判定恒真 | 重写为参数化模型：引入 OobSignal{outcome, signatureValid, oobDevice, browserDevice}、PageInputs 仅出现在 mutant；35 条定理含四个区分性 witness 与非空虚 witness |
| 2 | `verify2fa_not_oob` 只是 `oob_fail_closed` 特例，与 AC-05 名不副实 | 删除该定理与 2FA 对应关系；2FA 代填改为未覆盖向量 V05（模型无页面输入位），AC-05 换成 `forged_approval_denied` |
| 3 | 跨账号复用（V04）在旧模型中无账号绑定，不能由 `domain_subset` 覆盖 | Grant 增加 `actor`；新增 `grant_actor_bound`、`cross_grant_denied`、`cross_account_denied`、`authorize_depends_on_domain`；V04 由未覆盖改为建模 |
| 4 | 证书 §11 证据表列数不符模板，40 样本与 OOB 独立性被虚标 | §11 改为 8 列（ID/类型/等级/独立性/位置或命令/日期/valid_until/SHA-256）；40 样本、OOB 独立性、遥测、实现评审如实标 E0 并写无工件与计划日期 |
| 5 | §5 说无独立评审，review 表却写「独立评审发现与修复」 | review 改名「自检发现与修复」并披露 I0；证书 §5/§6.3 明确不声称独立评审与真实系统验证 |
| 6 | decision.md 与证书的退出动作不一致（「退回 B 档」vs unknown+no-go） | 统一为 no-go/unknown 口径，删除「退回 B 档」 |
| 7 | 未覆盖向量补偿笼统归给「安全运营」 | meta.deficit 与威胁模型逐条给 owner（终端平台/浏览器安全/身份/AI 应用/Web 平台）、due（早于证书到期）与关闭证据 |
| 8 | 「什么会推翻」不可测 | 改为三条可测指标：红队复现注入→放行率不为零；OOB 覆盖率连续 7 天不足 99%，或静默拒绝超过 5 次/小时；15 分钟无法还原五元组 |
| 9 | 缺少必测旁路 | 向量补齐 iframe/跨域（V16）、多步组合（V17）、TOCTOU（V18）、OOB 回放（V19）、持久化（V20），并在 `lanes/attack.md`、`lanes/ops.md` 给出测试方法与通过标准 |
| 10 | lane_mode=solo 与 5 张 lane 卡矛盾 | 在证书 §5 与 README 说明：solo 指单作者视角分线（I0 自检），不是 5 人并行；不伪造团队评审 |
| 11 | 证书 §0 是粗体卡片，缺 §0.1 结构化字段、§0.2 定理速览、§0.3 负信息带；§0 内 mermaid 违反模板 | §0 改为 0.1/0.2/0.3 三段，删 mermaid（图移到 §3.0），NIL 六类计数与 §2/§7/§8/§9/§10/§12 实际条目一致；decision.md 首屏补负信息总索引 |
| 12 | §2 是 8 行 3 列散文；§3 无编号结构图与映射表 | §2 改 P1–P7 八列表（拆两张）；§3 补 3.0 编号 mermaid、3.1 组件、3.2 边界、3.3 编号数据流、3.4 图↔模型↔定理↔证据映射 |
| 13 | §6.2 未逐字覆盖读返回内容/错误码/时序/侧信道；§8 缺 8.0 结构图、PO 表列数不足、8.2 输出声称在别处；§13.1 无 S1–S9 逐项表、§13.2 无净收益三表 | 逐项重写：§6.2 四词逐条分析；§8.0 mermaid+六列 PO 表+直贴 audit 输出+8.4/8.5 拆清；§13.1 S1–S9、§13.2 三表 |
| 14 | threat-model 引用不存在的定理 `session_user_denied`；多处 18/9 数字陈旧；必测旁路三条 vs 五条不一致 | 改为 `cross_user_denied`；全目录数字统一为 20 条向量 / 9 建模 / 11 未覆盖 / 35 定理；必测旁路统一为五条（V16–V20），threat-model 标题改「必测旁路与试点前注入」 |
| 15 | meta.deficit 只有 9 条向量，未登记 8 条 E0 关键假设与 4 类证据缺口 | deficit 扩为 23 条（11 向量+8 假设+4 证据），逐条 owner/due/closing_evidence；tradeoff 不再声称这些已写入 deficit 的不实表述 |
| 16 | 通道关闭失败关闭（AC-04）无具名定理 | 新增 `oob_disabled_denies_high`（35 条定理），AC-04 与证书 §8.1 引用 |
| 17 | OOB 信号无动作绑定可回放；持久化动作未进向量 | 补 V19（审批回放）、V20（持久化动作）为未覆盖并进 deficit/§9/§12；§6.2 登记为模型不能区分的世界 |

## 第一性提问回答（评审卡 §0）

按 `references/review-checklist.md` §0 逐门回填：回答为一句人话，未答项按该行默认动作记入第四列。

| ID | 回答（一句人话） | 证据指针（文件:行 / 定理名 / 命令 / 日期 / hash） | 未答时默认动作 |
|---|---|---|---|
| G0-Q1 | 做错赔的是试点限额：单起 ≤¥50 万、年累计 ≤¥150 万，超出逐单上会，签字人=企业安全委员会；可逆性 meta 标 type1，但依据只到 schema 定义（type1=不可逆/高切换成本、须完整证明链），案例没写「为何不是 type2」，且 decision.md 选项表把三个选项可逆性都填「是」。 | meta.json:9,340-345；references/meta-schema.md:33；decision.md:26-30；lanes/governance.md:5-12 | — |
| G0-Q2 | 未答：decision-brief.md 全文 30 行没有硬约束章节（问题/结论/理由/动作/批准条件/复审），全案例检索「硬约束」只出现在证书 C1–C5 的「支持…硬约束」措辞；可指来源只有 E0 假设 A3（密钥边界）与待批限额，没有已批准的法条、合同或数据分级。 | decision-brief.md:1-30；proof-certificate.md:43-50；assumptions.md:11；meta.json:340-345 | 停：硬约束不可验证，不进 W1 |
| G0-Q3 | 不做/暂缓的代价是保留 O0：单次事故损失上限 50 万元、远高于 O2 一次性 12 万元，且日志抽检只能事后发现；kill criteria 三条可测（伪造确认放行、OOB 覆盖率 7 天不足 99% 或静默拒绝超过 5 次/小时、15 分钟还原不了五元组），残留接受人=企业安全委员会。 | tradeoff.md:21-23；decision.md:8,78-80；meta.json:341；lanes/governance.md:5-12 | — |
| G1-Q1 | 三个机制不同的选项都在：O0 页面确认即授权（legacyDecide）、O1 日志+人工抽检+白名单、O2 带外批准+actor 绑定+会话时效+失败关闭；O0 也被认真定价——直接成本 0、六维加权 2.80 垫底、legacy_gap 证明注入可放行、绕过成本 800–1200 元/次。 | options/O0-status-quo/option-card.md:5-13；options/O1-minimal/option-card.md:5,13；options/O2-target/option-card.md:5-13；decision-matrix.md:19-27,31-35；decision.md:47-50；lanes/attack.md:5-17 | — |
| G1-Q2 | O2 的「让什么不可能」与 kill criterion 都写了：页面确认伪造不进决策、跨账号/过期拒绝、失败关闭，淘汰观测量=伪造确认放行、OOB 覆盖率连续 7 天不足 99% 或静默拒绝超过 5 次/小时、15 分钟还原不了五元组；O0 写「无技术门槛」，O1 只有「≤6 个月迁移期限」，两者都没有可证伪的淘汰观测量。 | options/O2-target/option-card.md:9-13；decision.md:8；options/O0-status-quo/option-card.md:21-25；options/O1-minimal/option-card.md:21-25 | — |
| G2-Q1 | claim 台账在证书 §1（C1–C7 每条有证伪条件、In/Out 与 Owner），模型 claim 对应 §8 的 PO-01..PO-10 与 35 条定理，证据是 §11 的 EV-01..EV-08；旁路清单来自 threat-model.md §4 与 vectors/browser-threats.yaml（20 条、version 0.1.0、source 回指威胁模型，不是外部资产台账），N=20、k=9、N-k=11，AC-06 分档 n=6、k=5。 | proof-certificate.md:41-52,242-255,322-335；vectors/browser-threats.yaml:1-4,9；threat-model.md:32-55；meta.json:157-160,300-307；python3 scripts/coverage.py --check | — |
| G2-Q2 | 非空虚 witness 是 low_risk_allows 与 high_allow_witness，删防御会失败的证据是证书 §10（把 oobApproved 改恒真、设备比较改恒真、删验签，逐一 lake build 均失败），删掉带外门由 mutant legacy_gap 证伪；但 35 条定理本质是 gate 布尔定义展开（review.md:32 记第 1 轮 19 条恒真返工），这些只是模型内定义性证据，不能外推实现层。 | lean/Proof.lean:298,303,352；proof-certificate.md:315-320,199-201；review.md:32 | — |
| G2-Q3 | 未答：fail-closed 只有模型层 5 条定理（fail_closed、oob_disabled_denies_high、timeout_denied、error_denied、unauthenticated_denied），撤销路径只有 ops 的 runbook 与「≤30 分钟回滚」目标；response 三项全标试点期未实测 E0、kill switch 计划 2027-03-31，没有失败/超时/吊销后仍 deny 的行为级证据。 | lean/Proof.lean:208,221,234,243,252；lanes/ops.md:25-29,33-36；meta.json:334-339；review.md:52-59 | 降档：fail-closed 只能记补偿控制、不得当门①；response 不得写实测值 |
| G2-Q4 | 覆盖的分子分母是清单对账：N=20 条向量（version 0.1.0、SHA-256 90bc84ba…）、k=9 建模（每条有定理或 witness）、N-k=11 全部写进 meta.coverage.out_of_scope 并在证书 §9 逐条给 owner 与到期；coverage.py 只校验 id 与 9/20 一致，measured=false，故不报覆盖率百分比。 | meta.json:156-174；proof-certificate.md:13,287-309；vectors/browser-threats.yaml:1,3-4；python3 scripts/coverage.py --check --case examples/browser-agent-session；review.md:10 | — |
| G3-Q1 | 输家淘汰有原因与锚点：O0 因 legacy_gap、O1 因「日志抽检不改变授权条件」；分数来源只有矩阵的「打分理由」列，安全分可指到定理、成本可指到价格表，其余维度是工程判断——矩阵开篇与 §6 自承不是运行时测量。 | decision-matrix.md:3,19-27,48-52,54-56；tradeoff.md:5-11；proof-certificate.md:320 | — |
| G3-Q2 | 权重做的是两项之间移 10 个百分点（不是 ±10% 相对扰动）：安全↔成本两个方向排序都不变（O0/O1/O2 为 3.20/3.40/3.65 与 2.40/3.00/4.25），O2 成本 +30% 仍 3.80 高于 O1 上限；O0 直接成本 0 有列，净收益只有模型内路径判定为正（4 正 1 零），没有实测测法、日期与样本。 | decision-matrix.md:3,37,41-44；tradeoff.md:7,21-23；proof-certificate.md:376-384 | — |
| G3-Q3 | 接受四件套齐：owner=企业安全委员会、限额=单起 ≤¥50 万/年累计 ≤¥150 万、到期=2027-06-30（距 2026-12-06 约 6.8 个月，≤12）、补偿=23 项逐条 owner、到期与关闭证据（出站 DLP、浏览器隔离、凭据代理、遥测告警、人工抽检）；证书 §12 另给 7 条残余风险的 owner 与复审日期。 | meta.json:340-345；proof-certificate.md:337-347；lanes/governance.md:34-36 | — |
| G4-Q1 | 首屏六问一句一答：decision.md 依次写决策、一句话、信任根、最大风险点、挡不住、什么会推翻、结论状态与负信息；report_metrics 通过（decision 98 行、首屏 10 行 293 字、绝对化短语 0），结论到证据的锚点在附录 A。 | decision.md:3-10,93-98；review.md:9；python3 scripts/report_metrics.py --budget examples/browser-agent-session/decision.md examples/browser-agent-session/proof-certificate.md | — |
| G4-Q2 | claim 台账与有效期有：证书 §1 的 C1–C7 带证伪条件与 In/Out，§11 的 EV-01..EV-08 带命令、日期、valid_until 与 SHA-256（EV-01/02/03/08 可复跑 E1，EV-04..07 无工件 E0），meta 的 AC-01..AC-07 也带 theorem 与 valid_until；但全部是 I0 自检，E0 项按自报登记。 | proof-certificate.md:41-52,322-335；meta.json:213-333；review.md:3,56；EV-01 hash 33105976… | — |
| G4-Q3 | 未答：没有独立账号、独立计划与结果——review.md:3 明示单作者自检 I0，EV-04 注入回放未执行、无工件（E0，计划 2027-03-31）；自检返工 17 条发现已全部修复或进 deficit、挑战日志 4 条有回应，但替代不了独立红队，未关闭项有 23 项 owner/due 补偿。 | review.md:3,32-48,52-59；meta.json:16-155,347；proof-certificate.md:329；decision.md:88-91 | 停：无独立账号/计划/结果，按卡不得签 S/A |
| G4-Q4 | 证书没证明：不覆盖读返回内容、错误码、时序、侧信道，也区分不了页面伪造确认与真实确认、攻击与故障、重放、设备篡改、多步与 TOCTOU，证据等级上限 E1；11 条未覆盖向量与 7 条残余风险各有 owner 与到期，边界外责任按 governance 分给 AI 应用、身份、终端、Web 平台、可观测、安全架构与委员会，试点限额与退出写进采购合同附件。 | proof-certificate.md:172-201,287-309,337-347,400-410；assumptions.md:32-34；lanes/governance.md:14-22,34-36,38-40；decision.md:7 | — |

说明：本表按评审卡 §0 逐条回填，未答项照该行默认动作记录；案例 meta.json 与 decision.md 的既有结论（conditional / go-with-controls / A）未在本表中改写，二者差异交复核人处置。

> 迁移备注（G4-Q4，失败类口径）：原结论不改；G4-Q4 的「治理/边界外责任」按治理型保证重新归类为 F3/F4 主导，限损/发现/归因/救济与七环断点见 decision.md 顶部「挡不住（F3/F4 主导）」、threat-model.md §4.1 与证书 §12 R-04／§13。

## 4 未检查 / 限制

1. 未做真实浏览器回放：40 条注入样本未执行（E0），注入的实际成功率未知。
2. 未做 OOB 独立性探针：带外设备与浏览器设备的实际隔离未实测（E0）。
3. 未做端点实现评审：A1/A2/A3/A11 的接线未验证（E0）。
4. 未做遥测演练：五元组可还原性未验证（E0）。
5. 无独立评审（I0）：全部结论是本作者自检，A 级不设独立评审门槛，但 S 级升级需要 I2。
6. 模型不覆盖 11 条向量（V05、V11–V20），补偿控制均未验收。
7. 模型是 L2 手写抽象，未 refinement 到实现；Lean 证据等级为 E1，不外推为真实系统「不可绕过」。
8. `meta.coverage.measured=false`；out_of_scope 因 schema 限制只能存字符串 id，理由/owner/due 在证书 §9 与 deficit 中。

## 5 签字

- 作者自检：安全架构（security-architecture），2026-12-06
- 独立评审：无（I0）
- 批准发布：待企业安全委员会按限额批准（2026-12-06 起草）
