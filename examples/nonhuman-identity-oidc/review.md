# 非人身份 OIDC 工作负载信任评审 · 复核记录（Review Record）

## 1 评审模式与独立性披露

- 评审模式：**自评审**（作者 + AI 辅助自检），独立性 **I1**：AI 辅助且在此披露。
- 非作者独立评审：**未执行**。A 档不设独立评审门槛（S 档才要求 I≥I2 非作者评审 + COI），故本记录不构成独立验证。
- 利益冲突（COI）：无外部利益；作者同时是证书与决策页的主要撰写者，存在自评审偏差风险，已在假设账本与本记录披露。
- 评审依据：[certificate-template.md](../../references/certificate-template.md) 的评审退回条件、[review-checklist.md](../../references/review-checklist.md) 的 G4 检查项、`check.sh --case` 的机器检查、红队第 1 轮（12 条发现）与第 2 轮（B1–B6 + N1–N6）自检记录。**证据等级说明（E0）**：两轮红队的原始对话/简报未入库（原引用的 `.demo-briefs/` 路径在本仓不存在），按「自报 = E0」口径引用，只作评审过程留痕，不构成可复跑证据。

## 2 红队第 1 轮发现的关闭记录

| 编号 | 发现 | 严重度 | 本轮处置 | 状态 |
|---|---|---|---|---|
| R1 | 旧宽策略风险未建模却被当已证（收紧后策略证收紧前风险） | 阻断 | 建模旧仓库通配/ref 前缀策略，新增反例 `legacy_wildcard_accepts_pr`、`legacy_wildcard_accepts_feature_branch`、`legacy_prefix_accepts_feature_branch` 与复合判据 `tightening_changes_decision`；decision 全部改口 | 关闭 |
| R2 | sub 语义与 GitHub 不符（ref+environment 同时精确不可达） | 阻断 | `Sub` 改为真实三编码，`main_can_get_prod`/`env_job_can_get_prod` 分别以真实 branch/environment 形态给出见证；A-02 重写 | 部分关闭（语义关闭；证据侧统一为 E1 核对清单，见第 2 轮 N1） |
| R3 | decision 页把 E0 审计估计写成现状事实 | 阻断 | decision 首屏与 §1 改为「审计估计（E0，未回读，D-01）」，证书 §5 同步；不再有「96 条是现状」表述 | 关闭 |
| R4 | 3 条装饰恒真定理支撑门 2 | 严重 | 删除 `allow_iff_bound`/`allow_implies_binding`/`ref_mismatch_denies`；门 2 改引 `fork_cannot_get_prod`/`tightening_changes_decision`，并在证书 §8 披露「哪些是定义式、哪些是具体见证」 | 关闭 |
| R5 | 缺 4 条必测旁路（provider 缓存/时钟、策略漂移、job 绑定、pull_request_target） | 严重 | 新增 V7/V8/V9/V10 向量（未建模、带 reason），§14 复审触发器与检测指标同步 | 关闭（以未建模披露方式） |
| R6 | 覆盖分母手挑 6 条 | 严重 | 分母扩为 11 条人工选样，清单头部注明选样方法与局限，D-06 登记全量重建；4/11 对外如实披露 | 部分关闭（D-06 承接） |
| R7 | AC-05 empirical n=6/k=6 自指 | 严重 | AC-05 降级为 hybrid/asserted（formal 部分引定理、empirical 部分仅 E0），删除自指 denominator | 关闭 |
| R8 | 推翻条件含概念错误且不可操作 | 中 | 改为 4 条可观测触发器（回读出现 `aud=*`/空 issuer/通配 sub、吊销演练 p90>15 分钟、sub/STS 语法变更、检测上线 30 天无真实泄漏样本）；「不批条件」改为「进入生产门」 | 关闭 |
| R9 | A-12 限额写成既成事实、签字人不一致、5 分钟与 60 分钟口径冲突 | 中 | A-12 改为 E0 待签（D-05），meta.acceptance 标 E0；签字人统一为平台/基础设施安全负责人；MTTC 60 分钟=检测 15+处置 45，吊销生效 5 分钟为单列未演练目标（D-04） | 关闭 |
| R10 | review 全 pass 是假的、O2 坏链接、deficit 缺 A-12、vectors 缺 owner/due | 中 | 本记录改如实（见 §2/§3）；O0/O1/O2 卡坏链接全部修复；deficit 增加 D-05/D-06，D-0x 前缀写入 gap 文本（schema 无 id 字段）；vectors owner/due 由证书 §9 承接并在 threat-model 注明 | 关闭 |
| R11 | threat_scenarios 误导 | 低 | 按 lead 指示保持 `other`，缺口记录在此 | 接受（skill 层缺口） |
| R12 | 首屏「未覆盖 2/6」未点名对象 | 低 | 改为「未覆盖 7/11（token 外泄、runner 隔离、provider 时钟、策略漂移、job 绑定、PR target、审批弱化）」 | 关闭 |

### 2.1 红队第 2 轮（B1–B6）关闭记录

| 编号 | 发现 | 严重度 | 处置 | 状态 |
|---|---|---|---|---|
| B1 | 陈旧定理名/PO 编号 | 阻断 | `lanes/attack.md` 的 `prod_policy_denies_pull_request` 改为 `fork_cannot_get_prod`；`Contract.lean` 注释 PO-16/17/18→PO-09/10/11、PO-12→PO-18、PO-13→PO-19；本记录检查表改为 pass-with-warning（发现 1 处已修） | 关闭 |
| B2 | 「任意…分支」过度声明 5 处 | 阻断 | decision/adr/O1/O2 全部改为「非 main 分支」；真描述（旧前缀策略接受全部分支）改写为「全部分支」；全文检索旧措辞 0 残留 | 关闭 |
| B3 | 证书 §0 未按模板 | 阻断 | §0 重构为 0.1 机器字段（与 meta 同值）、0.2 定理速览、0.3 NIL 6 行（计数与 §2/§7/§8/§9/§10/§12 实际条目一致）、0.4 指针；decision 首屏补负信息索引行 | 关闭 |
| B4 | 证书 §13 内容不符模板 | 阻断 | §13 加四行维度表；§13.1 改为 S1–S9 验收表（状态/证据/复跑命令/Owner/due/closing evidence）；§13.2 改为净收益、目标达成、结构性不可达三表 | 关闭 |
| B5 | 结构缺项（§3/§8/§10） | 阻断 | §3 加 3.0 判定点（PEP/PDP）、失败路径虚线与 3.4 五列映射（含证据 ID）；§8 加 8.0 状态标记与六列表、8.1–8.5 五类义务表、`#print axioms` 实数输出块；§10 按四类重排并加「未尝试」行 | 关闭 |
| B6 | 台账列缺失与承接错位 | 阻断 | §7 补影响 PO/依赖等级（10 列）；§11 补 ID/类型/等级/独立性（8 列，E0 不混 SHA）；§12 补 ID/影响/Owner/触发条件（8 列）；§9 改模板五列并逐条 owner/due；§6 补四逐字边界；A-04→D-03、A-10→D-04 承接修正 | 关闭 |
| N1 | A-02 E2/E1 冲突 | 建议 | 统一为 E1（官方文档 + 可复跑核对清单，删「一次真实 token 解码」）；R2 判定改部分关闭 | 关闭 |
| N2 | AC-02 表述与 floor | 建议 | statement 补「模型内」；floor 改为「0.5 人日把 sub 改回仓库通配或 ref 前缀」 | 关闭 |
| N3 | 指针错与六问缺「能否上」 | 建议 | decision 指针改为证书 §6/§7；首屏补「能否上：可灰度、不可进生产」 | 关闭 |
| N4 | PO-09 过定性 | 建议 | 证书 §8 披露 `.anyJob` 短路 `allowPR`、M11 变异不失败，PO-10 承担 allowPR 判别 | 关闭 |
| N6 | §5 现行条件为 bullet | 建议 | 证书 §5 改为表（来源/核查日期/有效期/Owner）；decision 首屏限额补 D-05 未签 | 关闭 |

## 3 检查表

| 检查项 | 判定 | 依据 |
|---|---|---|
| 14 节完整、顺序正确、§13.1/§13.2 存在 | pass | `check_case.py` 通过 14 节与结论卡检查 |
| 结论卡与 meta.json / decision.md 三方一致（conditional / go-with-controls / A） | pass | 机器行与结论卡同值；`check.sh --case` |
| 定理名可在 `lean/Proof.lean` 检索，且非注释 | pass | 22 条定理全部 `theorem` 声明，`lake build` → 6 jobs |
| 公理审计无 sorry/axiom/unsafe，公理集在白名单内 | pass | `gen_axiom_audit.py --check --dir` → OK（22 条 theorem/lemma） |
| 覆盖分母/分子/清单版本/hash 可复跑 | pass-with-warning | 4/11（人工核对清单与 meta 一致）；`coverage.py --check --case` → exit 0，两条 INFO：`out_of_scope` 为字符串 id、coverage not measured（已显式 `measured=false`） |
| 假设账本有 owner/证据等级/复审日期，E0 进 deficit | pass | 13 条假设，D-01–D-06 登记 |
| 首屏预算（≤15 行、≤300 汉字、裸编号 0、六问齐全） | pass | `report_metrics.py --budget` 通过（13 行 / 298 字 / 裸编号 0） |
| 证书 §0 无裸编号、无重复人读卡 | pass | 结论卡仅机器字段 + 结论 + 证据范围 |
| 无未替换的双花括号与尖括号占位内容 | pass | 全目录扫描无占位符 |
| 内部链接与路径可解析 | pass | 全部相对链接指向仓库内存在的文件（含本轮修复的 O0/O1/O2 卡与 glossary 链接） |
| 决策页不含绝对化表述（按 check_case.py 禁用词表） | pass | `check_case.py` 禁用词检查通过 |

## 4 发现与回应

| 发现 | 严重度 | 回应 | 状态 |
|---|---|---|---|
| 覆盖 4/11，7 条未建模，不能升 S | 高 | 结论保持 conditional、grade A；未覆盖项在证书 §9/§12 逐条披露 | 接受（不升档） |
| 策略基线 128/96 为审计估计（E0），非回读结果 | 高 | D-01，2027-01-31 前回读；decision/证书/assumptions 统一标注「审计估计」 | 已登记 |
| 检测、runner 隔离、吊销演练、风险接受书均未实测/未签（E0） | 高 | D-02/D-03/D-04/D-05 跟踪；证书 §12 列为残余风险并指定承接人 | 已登记 |
| 覆盖分母为人工选样子集（D-06） | 中 | 对外只报「已建模 4/11」，不报全量覆盖率；升 S 前必须重建 | 已登记 |
| 自评审非独立评审（I1），存在自评审偏差 | 中 | 如实披露；若升 S 档须补 I≥I2 非作者评审与 COI 复核 | 接受 |

## 第一性提问回答（评审卡 §0）

按 [review-checklist.md](../../references/review-checklist.md) §0 的 16 问逐条作答：回答 = 一句人话 + 证据指针，未答项写默认动作。本记录为自评审（I1，solo），下列证据均来自本案例工件，不构成非作者独立验证；表中路径相对本案例目录，日期均为工件记录的 2026-12-06。

| ID | 回答（一句人话） | 证据指针（文件:行 / 定理名 / 命令 / 日期 / hash） | 未答时默认动作 |
|---|---|---|---|
| G0-Q1 | 做错最坏是生产部署角色被 fork PR 冒用，失败成本按单起 ¥150 万、年累计 ¥400 万接受（E0 提案，未签前不生效）；可逆性标 Type1（不可逆/高切换成本；决策页把 O1/O2 记为「type1 可逆」即 Type1 但保留回退路径），风险接受与限额随签字生效，范围砍半先覆盖分支 job 即 O1 灰度，问题仍成立。 | `meta.json:9`（reversibility=type1）、`decision.md:26-27`（可逆性列）、`meta.json:226-231`（接受四件套）；`decision-brief.md:16`（失败成本）；`decision.md:4,67`（决策人/验收签字，D-05 未签）；`decision.md:65-66`、`proof-certificate.md:131`（O1 灰度）；`tradeoff.md:35-37`（降级路径）；`lanes/governance.md:8`（签字人） | 停：问题不可判定，回 W0 重述；不得开题 |
| G0-Q2 | 硬约束写成了可证伪句：O0 因「生产凭证不共享长寿命密钥」底线不满足被淘汰（不是成本问题）；来源是云账号配置、GitHub Actions OIDC 与云 STS 官方文档（E1），但存量 128 条/96 条通配基线是审计估计、未回读（E0，D-01），不能把「硬约束已验证」写成实测。 | `decision-matrix.md:28`、`options/O0-status-quo/option-card.md:19`（硬约束/淘汰理由）；`proof-certificate.md:129`（云账号配置）、`lanes/evidence.md:18-20`（E1 文档 / E0 基线）；`meta.json:18-22`（D-01） | 停：硬约束不可验证，不进 W1 |
| G0-Q3 | 不做的代价是 fork PR 可换生产角色 + 90 天泄露窗口；kill criteria / 退出卡有 4 条可观测触发（回读不符、吊销 p90>15 分钟、sub/STS 语法变更、检测 30 天无样本）；残留风险接受人已指定为平台/基础设施安全负责人，但风险接受书未签（D-05），限额尚不生效。 | `options/O0-status-quo/option-card.md:15`（不做代价）；`decision.md:9,66`、`proof-certificate.md:400-404`（退出触发）；`meta.json:42-46`（D-05）、`lanes/governance.md:8,15`（接受人与未签） | defer：无接受人不得开题，列入 defer 台账 |
| G1-Q1 | O0/O1/O2 三张选项卡齐全、失效机制不同（共享长寿命密钥 / 无状态 OIDC+TTL / 使用时刻查吊销台账），且 O0 被认真定价 2.10 分（卡内列收益、轮换成本与保留条件，不是稻草人）。ADR 另列「只加检测」「自建 token 代理」两条机制不同备选但只有否决理由、未入矩阵定价（`adr.md:28-35`），机制多样性只有这 3 类可评分选项。 | `meta.json:69-73`；`options/O0-status-quo/option-card.md:11-15`、`options/O1-minimal/option-card.md:5`、`options/O2-target/option-card.md:5`；`decision-matrix.md:20-24`（O0=2.10 与算式）；`adr.md:28-35`（未定价备选） | 回退：回 W1 发散，不进 G2 |
| G1-Q2 | 「让什么不可能」可由定理反推：O1 让 fork PR 与非 main 分支在收紧策略下换生产角色不可能（`fork_cannot_get_prod` / `feature_branch_denies`），O2 再让吊销后换发不可能（`revoke_then_deny`，模型内依赖 A-05），O0 不消除任一路径；可证伪 kill/退出条件以 O2 退出卡三条与 O1 的 D-04 降级触发为主，选项卡未逐句用「让 X 不可能」句式写。 | `options/O1-minimal/option-card.md:11,25`、`options/O2-target/option-card.md:11,24`、`options/O0-status-quo/option-card.md:15,21-24`；`decision.md:66`；`proof-certificate.md:198-199`；`lanes/logic.md:7-10` | 降档：该选项只能进 G2 取证，不得直接参与推荐 |
| G2-Q1 | 判定点唯一：云 STS 信任策略 PDP（PEP 在 OIDC provider 签发/换取处），证书 §3.0 把 F3′–F5′ 失败路径逐条落到 deny；旁路清单来自 `vectors/oidc-threats.yaml` 的 11 条人工选样向量，N=11、k=4、N−k=7，来源是五类面人工选样而非 CMDB/IAM 全量导出（D-06）。 | `proof-certificate.md:67-71,101`、`lanes/attack.md:5`（判定点）；`meta.json:54-68`（N/k/N−k 与 out_of_scope）；`proof-certificate.md:279-298`（分母与向量表）、`lanes/evidence.md:17`（清单 hash） | 降档：claim 只能 asserted，进 deficit；grade 封顶 B |
| G2-Q2 | 非空虚见证有 5 条定理（`main_can_get_prod`、`env_job_can_get_prod`、`redeem_unrevoked`、`scoped_token_allows_own`、`live_credential_usable`），证明「全拒绝模型」不成立；但「删掉防御哪个定理失败」只有 PO-09 有突变记录（M5 改 .exact 使 PO-09 失败、M11 改 allowPR 不失败，由 PO-10 承担 allowPR 判别），吊销与作用域没有逐条突变证据——该半问未答。 | `lanes/logic.md:47-49`、`proof-certificate.md:259-264`（非空虚）；`proof-certificate.md:208`（M5/M11 突变披露）；`lanes/logic.md:20-45`（PO 清单与定理名） | 降档：V1 记 inconclusive，该 claim ≤ asserted |
| G2-Q3 | 未答（行为级）：吊销只有模型内定理 `revoke_then_deny` / `revoke_blocks_issue`（「若下游查账则拒绝」），fail-closed 仅为设计声明（证书 §3.0 写「不允许 fail-open」）；失败/超时/吊销后仍 deny 的行为证据未采集，吊销演练 D-04 未做，`meta.adaptive.response` 明写 `kill_switch_tested_at=未实测`。 | `lanes/logic.md:9`、`proof-certificate.md:71,198-199`；`meta.json:220-225`（尤其 :224）；`lanes/evidence.md:23`（E0 未演练）、`proof-certificate.md:401`（演练触发） | 降档：该控制不得当门①，只能补偿；response 不得写实测值 |
| G2-Q4 | 未答（实测口径）：分子 4 = 清单中 modeled=true 的条目（`coverage.py` 校验），分母 11 = 人工选样（D-06 自认非全量导出），`meta.coverage.measured=false` 明示未测量；7 条未覆盖已全部进 `out_of_scope` 并由证书 §9 的 owner/due 承接，因此只报「已建模 4/11」，不得报覆盖率。 | `meta.json:54-68`；`proof-certificate.md:279-299`、`lanes/evidence.md:17`；`proof-certificate.md:152`（D-06 选样披露）；`decision.md:11`（未覆盖 7/11） | 降档：coverage 记未测量，grade 封顶 B；不得报百分比 |
| G3-Q1 | O0 因硬约束不满足被淘汰（不是成本问题），O1 因吊销/检测两个维度低分只保留为降级路径，O2 是推荐；加权分数有算式（O2=0.30×5+…=3.80），但各分数只有方向性来源（成本为 E0 估计、检测未实测），分数只用于方案比较、不得当证据。 | `decision-matrix.md:28-30`（淘汰/降级理由）、`:20-24`（分数与算式）、`:5,44`（估计口径）；`tradeoff.md:31`（成本未实测）；`meta.json:16-53`（E0 缺口） | 回退：回 G2 补证据，矩阵结论不可用 |
| G3-Q2 | 未答（实测口径）：权重敏感性只有 3 个情景（成本 0.40 / 检测 0.25 / 绑定 0.15），不是严格 ±10%；O0 成本只有「0.5 人日/次、90 天轮换」估计，净收益没有测法/日期/样本（`tradeoff.md:31` 明说成本未实测）；证书 §13.2 的「净收益正」是模型内判定，不是实测。 | `decision-matrix.md:32-40`；`options/O0-status-quo/option-card.md:12`；`tradeoff.md:31`；`proof-certificate.md:373-381`；`decision-matrix.md:5` | 降档：未测净收益最高 B，decision ≤ pilot/defer，不得 go |
| G3-Q3 | 接受四件套在 `meta.adaptive.acceptance` 齐：owner=平台/基础设施安全负责人、限额单起 ¥150 万/年 ¥400 万、到期 2027-06-30（≤12 个月）、补偿=云审计/出口 DLP/季度演练；但接受书仍是 E0 提案未签（D-05），未签前限额不生效。 | `meta.json:226-231`；`lanes/governance.md:13-17`；`assumptions.md:18`（A-12）；`meta.json:42-46`（D-05） | 进 deficit：缺件不得 go；到期自动回退 |
| G4-Q1 | 首屏六问一句一答齐全：挡住什么（一句话）、信任根、最大风险点、挡不住怎么办、能否上、什么会推翻，另有「被滥用/被骗/误操作」治理行；`report_metrics.py --budget` 记录通过（13 行 / 298 汉字 / 裸编号 0，2026-12-07 复跑）。 | `decision.md:5-14`；`review.md:53`（机检记录）；命令：`python3 scripts/report_metrics.py --budget examples/nonhuman-identity-oidc/decision.md examples/nonhuman-identity-oidc/proof-certificate.md` | 停：退回决策页，G4 不签 |
| G4-Q2 | 7 条 claim 台账 AC-01..07 均有 valid_until/owner/evidence（formal 引定理名、hybrid 明标 E0 asserted），证书 §11 的 EV-01..11 带证据等级、日期与 SHA-256，复跑命令在证据线 §3；E0 行不附 hash、自报即 E0，未与 E2 混列。 | `meta.json:106-218`；`proof-certificate.md:317-333`；`lanes/evidence.md:26-36`（复跑命令与期望输出）；`proof-certificate.md:361-371`（S1–S9 逐项状态） | 降档：结论降为 asserted；过期自动降级 |
| G4-Q3 | 两轮红队共 23 条编号记录（R1–R12、B1–B6、N1–N4/N6）均有逐条关闭/接受记录，未关闭项 R2/R6 由 N1 核对清单与 D-06 承接、有 RK-01/RK-07 补偿监控；但红队是 AI 辅助自评审（I1、solo），没有独立账号复跑——「独立账号」口径未答，不构成独立验证。 | `review.md:10-41`（两轮闭合记录）、`review.md:5-8`（自评审披露）；`lanes/evidence.md:8`（I0/I1 口径）；`proof-certificate.md:339-346`（RK-01/RK-07）；`lanes/governance.md:11` | 停：未关闭高严重项 = fail，不得签 S/A |
| G4-Q4 | 是治理型保证问题：F1 未授权侵入主导（模型内拒绝，保住 grade A），F2 不在本层，F3 欺骗性授权与 F4 非预期次要——账号被接管/审批被欺骗时凭证可能有效、身份可能被冒用，**不写「防住」**；受害方=被冒充员工、生产部署角色与云资源。证书 §6 写主要失败类与上限，§12 加救济列，§13.0 写制度四问+七环（发现/救济两环 missing）；对外仍只写「在声明的模型、条件与版本下通过检查」。 | `proof-certificate.md` §6、§12、§13.0；`threat-model.md` §4.1；`decision.md` §0「被滥用/被骗/误操作」行；`lanes/governance.md` 接受记录 | 停：退回证书（§1/§6 未写边界） |

**小结**：16 行均给出回答与证据指针；其中 G2-Q2 的「删防御」半问、G2-Q3 的行为级证据、G3-Q2 的实测净收益、G4-Q3 的独立账号四项按未答留痕（默认动作见该行），分别沿用模型级/设计口径，不据此升档。

## 5 结论

`conditional` / `go-with-controls` / grade `A`：模型内 21 条 PO + 1 条补充定理成立且可复跑，覆盖与未建模边界已登记，E0 缺口有 owner 与日期。**不能对外表述为「已证明系统安全」**；复审 2027-03-31，证书有效期 2027-06-30。签字页见 [lanes/governance.md](lanes/governance.md)，决策见 [decision.md](decision.md)。
