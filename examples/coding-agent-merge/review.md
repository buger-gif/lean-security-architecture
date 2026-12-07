# 评审记录：编码 Agent 合并与部署权限

## 1 评审信息

| 项 | 内容 |
| --- | --- |
| 评审轮次 | 第 2 轮（第 1 轮红队评审 12 条意见后返工） |
| 评审日期 | 2026-12-06 |
| 评审人角色 | 安全架构评审组（非作者同行，I1）；外部红队（AI 辅助，出具 12 条意见） |
| 独立性 | 评审人不持有试点仓库合并权限，未参与本案例模型编写；同组织，故仅到 I1 |
| COI 声明 | 评审人与被评审方案同属安全架构职能，存在组织内利益相关；已声明，不影响技术核对 |
| 被评材料 | `decision.md`、`proof-certificate.md`（SHA 见 §5）、`lean/`、`vectors/`、`evidence/`、`meta.json` |
| 结论 | **有条件通过（pilot）**：3 仓库 12 周试点；D-06/D-07/D-08 关闭前不得升级为 go |

## 2 检查清单

| 检查项 | 状态 | 证据 | 备注 |
| --- | --- | --- | --- |
| 主张与证据一致 | 通过 | §1 主张 ↔ §8 PO ↔ claim-1…7 | claim-7 只按单服务口径 |
| 模型保真（红队核心质疑） | 通过 | §10 反例 2；`mergeAllowed` 读 `ciConfig`/`dependencyLock` 与 `actor` | 旧模型同义反复已修复，新增 4 条配置/锁文件/执行者定理 |
| 部署门与合并门连接 | 通过 | `deploy_requires_merge_gate`、`deploy_approver_separation` | 旧模型部署不引用合并门的问题已修复 |
| push 白名单 | 通过 | `machine_accounts_cannot_push`、`baseline_blocks_ci_push` | 旧模型只排 `.agent` 的问题已修复 |
| 沙箱非恒真 | 通过 | `sandbox_no_prod_creds`（集合递归）、`baseline_creds_disjoint` | 旧布尔恒真已替换 |
| 公理审计陈述 | 通过 | §8.5：20 空 / 7 propext / 3 三重（30 条） | 与实测输出一致（R1-04 关闭，第 2 轮复核实测） |
| 决策相容 | 通过 | decision=pilot、grade=B，符合 meta-schema B 档 | 不再用 go-with-controls 配 B（R1-05 关闭） |
| 覆盖与清单 | 部分通过 | 13/18，SHA-256 已登记；未覆盖 5 条有 owner/due | measured=false，按规则封顶 A，取 B |
| 数字口径统一 | 通过 | 3000/4000/8000 元、8000 元/月、6/9 个月半衰期；500 元级社会旁路改按 F2 治理、不入口径 | 全文档一致（R1-08 关闭；F2 治理见证书 §13.3） |
| 证据可复核 | 部分通过 | §11 十列含日期/valid_until/SHA-256/复跑命令 | 自报摘要按 glossary 记 E0，配置核对 E1；独立复核未完成（D-06/D-08） |
| 首屏与预算 | 通过 | decision 首屏 12 行/297 字/裸编号 0；证书 §0 13 行/282 字 | `report_metrics --budget` 通过 |
| 评审独立性 | 部分通过 | 本记录 I1；红队意见已进返工 | I2 独立评审待补（S6） |

## 3 红队 12 条处置

| 编号 | 严重度 | 处置 | 证据/位置 |
| --- | --- | --- | --- |
| R1-01 合并定理同义反复 | Critical | 关闭：`mergeAllowed` 读配置/锁文件与执行者，新增 `merge_requires_config_review`、`lockfile_change_requires_lock_review`；V04/V05/V10 真覆盖 | Contract.lean；§10 反例 2 |
| R1-02 部署门无连接/push 只排 `.agent` | Critical | 关闭：`deploy_requires_merge_gate` + `machine_accounts_cannot_push` | Contract.lean；§8.6 |
| R1-03 沙箱恒真/可回退无定理 | Critical | 关闭：集合递归模型 + `deploy_requires_rollback_plan`、`hotfix_requires_drill` | Contract.lean；§8.6 |
| R1-04 公理数写错 | High | 关闭：实测 20 空 / 7 propext / 3 三重（30 条），复跑输出进 §8.5 | §8.5、lanes/logic.md |
| R1-05 B+go-with-controls 违反规范 | High | 关闭：decision 改 `pilot`（B 档只允许 pilot/defer） | meta.json、decision.md、§13.1 |
| R1-06 证据不可复核 | High | 部分关闭：补 evidence/ 工件 + 十列含 hash/日期；未复核部分降 E1 进 D-06/D-08 | §11、evidence/ |
| R1-07 编号/跨文档矛盾 | High | 关闭：改用定理名，统一 E 级与 claim 映射 | 全文 |
| R1-08 成本口径矛盾 | Medium | 关闭：500/3000/4000/8000 元与 8000 元/月 统一 | §4、各 lanes |
| R1-09 覆盖自申报 | Medium | 部分关闭：清单版本 + SHA-256；out_of_scope 对象化受 schema 限制，见 §4 分歧 2 | §9 |
| R1-10 首屏未点名对象/单服务口径 | Medium | 关闭：首屏列 5 个未覆盖对象；回滚标「单服务、全量未演练」 | decision.md 首屏 |
| R1-11 推翻条件/§12 不可操作 | Medium | 关闭：§12 每行 owner/due/监测；推翻条件含监测点与复核时限 | §12、decision.md §5 |
| R1-12 模板化 | Low | 关闭：§3.4、§11 十列、§13.1 按 S1–S9 逐项 | §3.4、§11、§13.1 |

## 3.1 第 2 轮红队（6 条阻断）处置

| 编号 | 阻断 | 处置 | 证据/位置 |
| --- | --- | --- | --- |
| B1 执行分离/专项门可信输入 + 成本矛盾 | High | 关闭：模型改为「执行者≠作者≠评审人」且锁文件评审须人类非执行者（`actor_self_review_denied`、`lock_review_requires_human`、`actor_cannot_self_review`、`lock_review_cannot_be_agent`，PO-27~30）；分类标记可信性登记为 A-09/P-05/D-09；成本统一为「技术旁路 3000~4000 元；社会旁路单点 500 元（R-01）」 | Contract.lean、§8.6、meta claim-1 |
| B2 陈旧 v1 引用 | High | 关闭：Contract/Proof 注释改为 30 条/PO-01~30；`Policy.sandbox`、`configEditAllowed`、`mergeApprover` 旧措辞清除；lanes/logic 按 Prop/∃ 版本重写 | 全文 grep 复核 |
| B3 证据日期/P90 口径 | Med-High | 关闭：claim-7 evidence 改 2026-10-08~11-18；rollback_p90 写「单服务 P90 14:15（中位 11:57、最快 9:40；全量未演练）」；首屏标「单服务」 | meta、decision、cert §11 |
| B4 决策矩阵加权分 | Med | 关闭：复算 A 3.25 / B 3.70 / C 3.60，公开分组权重（安全 50/交付 35/可逆 10/证据 5）与公式 | decision-matrix.md |
| B5 E 级定义 | Med | 关闭：按 `references/glossary.md` 重判（自报摘要→E0、配置核对→E1）；新增 `evidence/config-audit-2026q4.md`；§0.3 未达门槛 5 条 | assumptions、§7、§11 E-08 |
| B6 缺口 due 冲突/无据数字 | Med | 关闭：meta 为单一事实源统一 due；18 分钟/80 小时改为「262×18 分钟≈78.6 人时/半年（E0 估算）」并写入 scm-audit §5 | meta.deficit、evidence/scm-audit、cert §13.2 |

## 第一性提问回答（评审卡 §0）

按 `references/review-checklist.md` §0（L26、L34–35）逐门作答：回答须带证据指针（文件:行 / 定理名 / 命令 / 日期 / hash），没有指针算未答；未答按该行默认动作处置并在此留痕。本节只回填现状与证据边界，不改变 §1 结论（conditional / pilot / B，不声称更高档）。统计：已答 13 条，未答 3 条（G2-Q1、G2-Q3、G3-Q2）。

| ID | 回答（一句人话） | 证据指针（文件:行 / 定理名 / 命令 / 日期 / hash） | 未答时默认动作 |
| --- | --- | --- | --- |
| G0-Q1 | 已答：做错最坏是 Agent 自合并进 main 或未授权上线，按案例口径一次事故约 5 万元、供应链/数据事件约 20 万元，签字人是企业安全委员会；决策对象是 Type1（执行权与生产凭据、不可逆/高切换成本），但本轮动作是 3 仓库 12 周 pilot、一天可退回 A，故是「Type1 对象 + 可逆试点」。范围砍一半问题仍成立：2026-07 已有 1 次自合并，损失量级变小但机制不变。 | `meta.json:9`（type1）、`meta.json:260-261`（acceptance.owner）、`decision.md:69`（签字）、`threat-model.md:6-15`（5 万/20 万）、`tradeoff.md:45`（一天可退回 A）、`references/glossary.md:38`（Type1 定义） | 停：问题不可判定，回 W0 重述；不得开题 |
| G0-Q2 | 已答（弱）：硬约束不是法条/合同，而是平台硬约束与密钥边界——保护分支+拒绝测试、OIDC 短时凭据、CI token 只读、凭据/网络策略（2026-11-25 配置核对，E1），加发布经理硬件密钥覆盖 2/3。但硬件密钥、人工分类标记、人审真实阅读（A-03 盲批）仍是 E0，硬约束未全部可验证，故只能试点不能 go。 | `proof-certificate.md:50-59`（P-01~P-06）、`evidence/config-audit-2026q4.md:7-14`（C-01~C-06 实测）、`evidence/config-audit-2026q4.md:16-20`（原始导出未归档、C-05/C-06 缺口）、`assumptions.md:12`（A-03 盲批 E0）、`assumptions.md:15-18`（A-06~A-09） | 停：硬约束不可验证，不进 W1 |
| G0-Q3 | 已答：不做的代价是实的——2026-07 已发生 1 次 Agent 服务账号自合并，现状 412 个合并中 268 个（65.0%）由 Agent 发起、6 个走快速通道；kill criteria 三条（24 小时内 1 次自合并 / 1 次未授权部署 / 盲批抽检不合格率连续 2 周 >10%），残留接受人是企业安全委员会，限额 3 仓库、2027-03-31 到期。 | `decision.md:19-20`（事件与现状）、`decision.md:68`（退出触发）、`meta.json:261-263`（接受人/限额/到期）、`tradeoff.md:29-33`（不做的代价） | defer：无接受人不得开题，列入 defer 台账 |
| G1-Q1 | 已答：三张卡机制不同——A 现状给 Agent 与人类同权（0 元）、B 只开 PR+保护分支+1 人审+CI 只读（约 3000 元/次改造）、C 在 B 上补配置门/锁文件门/部署门/沙箱/回滚（3000~8000 元/月）。O0 被认真定价（0 元 vs 事故 5 万/供应链 20 万），加权 3.25 垫底（安全维度仅 1.4），是被证据/威胁模型淘汰而非偏好。 | `options/O0-status-quo/option-card.md:3-29`、`options/O1-minimal/option-card.md:3-24`、`options/O2-target/option-card.md:3-22`、`decision-matrix.md:19-31`（3.25/3.70/3.60、安全分 1.45）、`threat-model.md:10-14` | 回退：回 W1 发散，不进 G2 |
| G1-Q2 | 已答（弱）：A「让有前置阻断不可能」、B「让 Agent 自合并/自部署不可能」、C「让模型内绕过配置/锁文件/部署门不可能（30 条定理、可绕路径 0）」均有指针；kill criterion 也可证伪（证书 §1.2 三条 + 决策页三条退出触发），但没有按选项逐条单列 kill criterion，只能算整体可证伪。 | `options/O0-status-quo/option-card.md:12-16`、`options/O1-minimal/option-card.md:10-14`、`options/O2-target/option-card.md:14-16`、`proof-certificate.md:34-38`（§1.2）、`decision.md:68` | 降档：该选项只能进 G2 取证，不得直接参与推荐 |
| G2-Q1 | 未答：claim 判定点（三道门/PO-01~30）和 k/N/N-k（13/18/5、out_of_scope=V07/V08/V09/V11/V12）都有，但旁路清单来自自建 `vectors/coding-agent-merge-threats.yaml`（E-01 清单类文档、E0），没有资产台账/网关路由/IAM/CI 导出对账；且 `lanes/attack.md` 与证书 §12 的 R 编号互相矛盾（如合谋在 attack 记 R-05、证书记 R-03），清单无单一事实源，不满足「不手挑」。 | `proof-certificate.md:249-253`（E-01 自建、E0）、`proof-certificate.md:232-237`（13/18、measured=false、coverage.py 输出）、`meta.json:72-84`、`threat-model.md:35-56`、`lanes/attack.md:24-28` vs `proof-certificate.md:268-273`（R 编号不一致） | 降档：claim 只能 asserted、进 deficit；grade 封顶 B（案例已 B，但 claim-1~6 仍标 evidenced、未进 deficit，默认动作只执行了一半） |
| G2-Q2 | 已答（弱）：有可编译、非空虚 witness（9 条基线正反定理 PO-18~26 证明不是恒拒空型，`lake build` 可复跑），但「删掉防御哪个定理失败」没有突变实验记录；且多数定理是 `mergeAllowed`/`deployAllowed` 的定义展开（`by simp [def, hyp]`），红队 R1-01 已指旧版同义反复，返工后才新增执行者/配置/锁文件读取。 | `proof-certificate.md:197-230`（PO 表）、`lanes/logic.md:43-60`（9 条 witness 与证明策略）、`review.md:36`（R1-01）、`proof-certificate.md:185-195`（§8.5 复跑命令、20 空/7 propext/3 三重） | 降档：V1 记 inconclusive，claim ≤ asserted（案例未显式记 inconclusive，只以 pilot/B 承担） |
| G2-Q3 | 未答：只有模型定理（`deploy_requires_rollback_plan`、`hotfix_requires_drill`）与 E0 自报，没有失败/超时/吊销后仍 deny 的行为级证据；回滚仅单服务 12 次（11 次 ≤15 分钟、中位 11:57、P90 14:15、全量 0 次、无录像/流水号、D-08 根因未修复验证），kill-switch 写「2026-11-20 演练，记录见 evidence/README.md」但该文件并无此记录，指针悬空。 | `proof-certificate.md:256`（E-04，E0）、`evidence/rollback-drill-2026q4.md:29-37`（结果与限制）、`meta.json:258`（kill_switch 悬空指针）、`evidence/README.md:12-20`（清单无 kill-switch 记录）、`lanes/ops.md:24-28`（15/60 分钟为处置口径） | 降档：该控制不得当门①，只能补偿；response 不得写实测值（案例把回滚当部署前置门 PO-16、`meta.json:254-258` 写自报值，未执行默认动作，只靠 pilot/B 兜底） |
| G2-Q4 | 已答（弱）：分母 18、分子 13、out_of_scope 5 条都登记了，但分子不是实测——`coverage.py --check` 只输出 `13/18 matches vectors`、`measured=false`，案例据此封顶 A 取 B 且没报 100% 覆盖，符合默认动作。 | `proof-certificate.md:232-237`（§9）、`meta.json:72-84`、`threat-model.md:4`、`threat-model.md:83-87`、`review.md:26`、`review.md:63`（schema 只许字符串） | 降档：coverage 记未测量，grade 封顶 B；不得报百分比 |
| G3-Q1 | 已答（弱）：唯一输家 A 的淘汰原因有指针（安全维度五条 1–2 分、安全分 1.45、加权 3.25；B 3.70/C 3.60），根因是无前置阻断+2026-07 已自合并 1 次；但 11 维逐格分数没有逐条证据 ID，属评审判断，矩阵也只声明用于排序、不代替证书 §13.2 净收益，未按默认动作回 G2 补证据。 | `decision-matrix.md:19-31`、`options/O0-status-quo/option-card.md:12-25`、`decision.md:20`、`proof-certificate.md:294-305`（§13.2）、`review.md:56`（B4 复算） | 回退：回 G2 补证据，矩阵结论不可用 |
| G3-Q2 | 未答：没有权重 ±10% 敏感性表（矩阵只有一组权重），净收益也未实测——18 分钟/PR 是 E0 估算（262×18≈78.6 人时/半年），现状 412/268 是 E0 自报摘要；只有 O0 成本被定价（0 元 vs 5 万/20 万）。 | `decision-matrix.md:3`（唯一权重、无敏感性表）、`evidence/scm-audit-2026H1.md:57-61`（18 分钟 E0 估算）、`decision-matrix.md:33-37`（成本口径）、`proof-certificate.md:294-305`（净收益为定性判定） | 降档：未测净收益最高 B，decision ≤ pilot/defer，不得 go（案例正是 pilot/B，符合） |
| G3-Q3 | 已答：四件套齐——owner 企业安全委员会、限额 3 仓库/每周 ≤40 Agent PR/单次人审 ≤20 分钟、到期 2027-03-31（<12 个月）、补偿每周抽检 10% 人审记录+人审 SLA 超 4 小时自动降双人审批；残余风险也逐条有 owner/due/监测。 | `meta.json:260-265`（acceptance 四件套）、`proof-certificate.md:264-276`（R-01~R-09 含 owner/due/监测）、`review.md:77-83`（D-06/D-07/D-08）、`assumptions.md:32-36`（E0 假设到期未关降 defer） | 进 deficit：缺件不得 go；到期自动回退 |
| G4-Q1 | 已答：首屏 12 行/297 字、裸编号 0（`report_metrics --budget` 通过），用三行两两成对回答「解决什么/谁拍板、信任根/最大风险、挡不住/什么会推翻」，另 L3-6 四行给决策/风险/兜底/推翻；六问都有答案，但形式是两句一行而非严格一问一行。 | `decision.md:3-14`（首屏与 §0 六问）、`review.md:29`（首屏与预算通过）、`decision.md:6`（结论状态） | 停：退回决策页，G4 不签 |
| G4-Q2 | 已答（弱）：7 条 claim 均有 theorem/strength/evidence/bypass_cost/valid_until/owner（claim-1~6 至 2027-06-30、claim-7 至 2027-03-31），证书 §11 十列证据带日期、valid_until、SHA-256 与复跑命令；但 E-03/E-04 是 E0 自报摘要、原始导出未归档，只能校验 hash 不能复算，独立复核在 D-06/D-08，故对外只写「有证据」，过期由 §14 自动降 defer。 | `meta.json:128-252`（claims 与 valid_until）、`proof-certificate.md:249-262`（§11 十列）、`proof-certificate.md:309-315`（§14）、`evidence/README.md:5-10`（自报与未独立复核）、`evidence/scm-audit-2026H1.md:51-55`（无法对外复算） | 降档：结论降为 asserted；过期自动降级（案例只如实标注 E0/E1 与复核缺口，未显式改结论词） |
| G4-Q3 | 已答（弱）：两轮红队 12+6 条都有处置（第一轮 R1-01~R1-12，其中 R1-06/R1-09 部分关闭；第二轮 B1~B6 全关闭），未关闭的 D-06/D-07/D-08 与 R-01~R-09 均有 owner/due/监测/补偿；但红队签署与 I2 独立评审未完成（S6），且「部分关闭」实际由 D-06/D-08 承接，故只签 conditional/pilot/B、不签 S/A。 | `review.md:32-58`（两轮处置）、`review.md:77-83`（未关闭项）、`proof-certificate.md:264-276`（残余监测）、`proof-certificate.md:288-289`（S5/S6 状态）、`meta.json:46-64`（D-06~D-08） | 停：未关闭高严重项 = fail，不得签 S/A |
| G4-Q4 | 已答（弱）：证书明列 9 项不建模（SCM 实现、CI workflow 语义、依赖包内容、评审阅读深度、多 Agent 合谋、会话冒用、force 标志、分类标记、硬件密钥）+ 模型↔代码未绑定（L2）+ 范围 Out，边界外靠抽检/规则回归/SBOM/OIDC 补偿；责任分工有（企业安全委员会 Owner、平台工程门禁、SRE 回滚）。迁移备注：按治理型保证补 F2/F4 失败类（F 编号为失败类，红队发现编号与之无关），赔付上限待法务按试点合同核定、追责到人、申诉通道与企业安全委员会为接受人，受害方=试点仓库开发者与依赖其发布的业务方，七环断点见证书 §13.3。 | `proof-certificate.md:126-140`（§6）、`proof-certificate.md:40-43`（§1.3）、`decision.md:69`（签字/分工）、`threat-model.md:83-87`、`proof-certificate.md:280-292`（S1~S9）、证书 §13.3 | 停：退回证书（§1/§6 未写边界） |

## 4 分歧与未采纳项

1. **沙箱 claim 改 empirical**：红队建议；本案例改为 **hybrid**（定理 + 集合实例），核心仍是机检，empirical 部分只有 runner 配置自报。
2. **out_of_scope 对象化**：`assets/schemas/meta.schema.json` 中 `coverage.out_of_scope.items` 只允许字符串，无法写 reason/owner/due；采用字符串 id + 证书 §9/§12 详表解决，作为已知 schema 约束记录在案。
3. **覆盖率 100% 实测**：红队要求；本轮无生产注入实测，接受 `measured=false`，按规则封顶 A，因此取 B（pilot），不伪造测量。
4. **补 A 级证据后 go**：本轮不采纳；证据为 E0 自报摘要，独立复核需 6–8 周，故先 pilot，升级条件见 §13.1。
5. **证据独立复核**：本轮无法完成，登记 D-06/D-08 与 S5/S6。

## 5 材料完整性

| 材料 | SHA-256 |
| --- | --- |
| `vectors/coding-agent-merge-threats.yaml` | `1da1a266c3b270a61394c6688dac16855a6aca4495f9ed709a4625eeda55cde6` |
| `lean/Contract.lean` | `2273fd601755985c9575dddc11d50a656f893f39e35f4a5998507a8d5a810f54` |
| `lean/Proof.lean` | `a6e1fec182ca0d674456eb75dc2ea1160435f72188495f911cd1469979187f15` |
| `evidence/SHA256SUMS` | `3307011ee701ae70b97b2096048ca832b2ee3e1038b611f159d0014cebf47cdb` |

本表于 2026-12-06 第 2 轮返工后用当前文件重算，与 `evidence/SHA256SUMS` 同源；在该目录下 `sha256sum -c evidence/SHA256SUMS` 全通过。

## 6 未关闭事项

- D-06 SCM/CI 审计数字独立复核（安全平台，2027-01-31）。
- D-07 CI 注入样本包归档（平台工程，2027-02-28）。
- D-08 回滚演练独立复核 + 全量演练（SRE，2027-02-28）。
- R-01…R-06 残余风险（owner/due 见 `proof-certificate.md` §12）。
- S1、S4、S5、S6、S7、S8 未达，升级清单见 §13.1。

## 7 复核命令

```bash
./scripts/check.sh --case examples/coding-agent-merge
python3 scripts/coverage.py --check --case examples/coding-agent-merge
python3 scripts/report_metrics.py --budget \
  examples/coding-agent-merge/decision.md \
  examples/coding-agent-merge/proof-certificate.md
cd examples/coding-agent-merge/lean && lake build && \
  python3 ../../scripts/gen_axiom_audit.py --check --dir .
```

签署：安全架构评审组（I1，非作者）；外部红队意见 2026-12-06 已并入本记录。
