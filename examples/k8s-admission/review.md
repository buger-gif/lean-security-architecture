# k8s-admission · 复核记录（Review Record）

<!--
谁写：独立 reviewer（不得是本 case 的 V1/V2 owner，除非已在下方声明利益冲突与补偿措施）。
何时写：G2 之前预审一次，G4 之前终审；每次模型或结论变更后重审。
验收标准：检查表逐项有判定（pass / fail / n/a + 依据）；高严重度问题必须关闭；
          reviewer 签字前确认四方一致（meta / 证书 §13 / decision.md / lanes/governance.md）。
-->

## 1. 元信息

| 项 | 值 |
|---|---|
| case | k8s-admission |
| reviewer 角色 | security-architecture-review（V5 复核角色，不写个人姓名） |
| 复核日期 | 2026-12-04 |
| 复模板本 | 内容快照（18 文件；不含本记录本体）SHA-256 `3852be4fff6e2909dbce23cd8b0c7ba724db4bfeaf6e33d9e7864ac34dbe308a`；本记录写入后由 G4 复核重算 |
| 复核类型 | 预审（G2 前）+ 条件性终审（G4 可签署性判定） |

## 2. 利益冲突（COI）声明

- 是否参与本 case 的方案设计：**是**（本 case 为 solo 模式，方案与论证由同一 owner 链路完成）。
- 是否参与本 case 的证明编写：**是**（`proof-certificate.md`、`lanes/` 由同一链路编写；本 case 无 Lean，资产库模型为引用而非本 case 证明）。
- 若“是”，补偿措施：由复核协调人指定非 V1/V2 的独立复核代理，**复跑**全部验收命令并逐条签署本检查表；第三方证据（E-7）尚未签署，故本记录只能给出“有条件通过”，不得给出“独立验证通过”的实现级验证等价表述。按新规则，理论档不设独立评审门槛（自证允许但须如实披露 I1 与 COI），故理论档可成立；实现级验证 S6 要求非作者评审 I≥I2 + COI，未满足。
- 声明：存在利益冲突（作者=复核者链路）；已按上条登记补偿措施与未闭合项（E-7、deficit ③）。

## 3. 检查表

### 3.1 问题与范围

- [x] 决策简报六要素齐全，问题可判定 —— `decision-brief.md` §0–§7（问题/范围/约束/可逆性/成功标准/kill criteria/deadline）
- [x] 范围（在范围内 / 不在范围内）明确 —— §1 表；12 条 unmodeled 全部在 out_of_scope
- [x] 可逆性判断有依据 —— `reversibility=type2`（策略与台账可回退、可灰度；已发生的逃逸事件不可撤回但不影响数据/身份可逆性）
- [x] kill criteria 可观察 —— §5（30 天审计抽样、P1/P6 逾期、绕过证据）

### 3.2 方案比较

- [x] >= 3 个机制不同选项且含 O0 —— O0 无强制准入 / O1 只加严 6 条 modeled / O2 准入+运行时不变量+例外台账
- [x] 权重合计 1.00 且每个权重有理由 —— `decision-matrix.md` §1（30/20/20/15/15）
- [x] 评分可追溯到证据或假设 —— §3 每分有来源（E-1/E-2、E-4..E-12、H-1..H-8）
- [x] 敏感性分析完成 —— §4（±10% 权重、O2 单项降分、翻转条件 FC-1..FC-4）
- [x] 被淘汰方案写明重新考虑条件 —— §5（O0/O1 的重新考虑条件）

### 3.3 证明与证据

- [x] PO 表与证书 §1 主张对应 —— PO-1..PO-5 ↔ 主张/边界；`lanes/logic.md` §2
- [x] 构建命令与结果已记录（非“已跑通”） —— 本 case 无 Lean；`coverage.py`/`check_case.py` 输出见 §5
- [x] 公理审计通过，仅允许三类公理 —— **n/a**：本 case 无 `lean/`，不做本 case 公理审计；资产库白名单不构成本 case 证据（证书 §8.6 已声明）
- [x] 无 `sorry` —— **n/a**：本 case 无 `.lean` 文件，不声称机器检查
- [x] 五项检查（充分性/覆盖性/可实现性/无害性/非空虚）完成 —— 证书 §8.1–§8.5，均明确“未证/部分证”
- [x] 覆盖数字来自 `coverage.py`，含向量版本与哈希 —— 6/18，v0.1.0，`b9ed6e51…02ab4`
- [x] 关键假设：实现级验证需 ≥E2 且至少一项由 I≥I2 独立验证 —— **未满足（S5）**：H-1/H-2/H-5/H-6 仅 E1/E0，结论停在理论档（理论档只要求关键假设 ≥E1；E0 关键假设已进 deficit 且 claim_status=conditional）
- [x] 反例尝试 >= 3 条且记录完整 —— EX-1..EX-5（5 条，含未闭合的 fail-open/豁免绕过）

### 3.4 风险与交付

- [x] 七类前置条件齐全且有 Owner —— P1–P7（组织/平台/身份/网络/数据/运维/人员）
- [x] 残余风险有 Owner 与复审日期 —— RR-1..RR-6
- [ ] 回滚步骤可执行且演练过 —— **fail**：步骤已写（`lanes/ops.md` §4），演练未执行（P6/E-4，E0）→ RV-1
- [x] deficit 同步到 `meta.json` —— 3 条（台账 / 12 条承担控制 E0-E1 / 无 I≥I2 非作者评审）

### 3.5 表述与一致性

- [x] 三维度分离（claim_status / decision / deficit）：`conditional` / `go-with-controls` / 3 项未关闭；内部档位只记 `meta.json` 与证明书
- [x] 无禁止用语（“已证明安全”“100% 覆盖”“可认证”等） —— 仅在“不意味着/禁止清单”语境出现，属允许的否定式表述
- [x] `meta.json` / 证书 §13 / `decision.md` / `lanes/governance.md` 四方一致 —— 已核对（见 `lanes/governance.md` §5）
- [x] 结论口径与证据匹配 ——理论档对应“声明模型与条件下理论成立、未实机验证”；实现级验证未满足 7 项（S1 真值仍 conditional、S4 覆盖 6/18、S5 关键假设仅 E0/E1 无 I≥I2、S6 无 I≥I2 非作者评审、S7 前置条件未补齐、S8 无实现级验证、S9 决策仍 go-with-controls），未越级

### 3.6 治理检查点 G0–G4

| 检查点 | 内容 | 勾选 | 依据 |
|---|---|---|---|
| G0 | 问题/范围/owner/可逆性/成功标准与 kill criteria 就绪 | [x] | `decision-brief.md` |
| G1 | ≥3 机制不同选项、硬约束先行、加权评分与敏感性完成、Dominance 判定 | [x] | `decision-matrix.md`、`tradeoff.md` |
| G2 | 威胁模型、假设账本、PO 表、覆盖数字、反例尝试就绪 | [x] | `threat-model.md`、`assumptions.md`、证书 §7–§11 |
| G3 | 七类前置条件、运维/回滚/观测、治理与用语、债务登记 | [ ]（条件） | 回滚演练未执行（RV-1），deficit 未关闭 |
| G4 | 结论签署（等级匹配、四方一致、独立复核签字） | [ ]（未签署） | 高严重度 RV-2 未关闭，且 E-7 未签署 |

## 4. 发现（Findings）

| ID | 严重度 | 位置 | 问题 | 处理要求 | 状态 |
|---|---|---|---|---|---|
| RV-1 | 中 | `lanes/ops.md` §4 / P6 | 回滚步骤存在但未演练；fail-closed 误拒可能造成发布中断，可用性未验证（HC2） | 2026-12-18 前完成 staging 误拒 + 回滚演练并留记录（E-4） | open |
| RV-2 | 高 | `decision.md` 补偿控制表 / PO-2 | 12 条 unmodeled 承担控制仅 E0/E1，存在“清单外风险被声明性兜底”的风险；仅靠表格登记不足以证明兜底有效 | 逐条采集证据（E-8..E-12）升 E2；期间保持 `conditional`，不得声称实现级验证通过；任一条缺 Owner 即降为未验证档（unavailable） | open |
| RV-3 | 低 | `proof-certificate.md` §3.4 / `lanes/logic.md` | 资产库模块有 7 条定理（含 `strict_lax_disjoint`），示例 B 文档只列 6 条 | 本 case 已按真实模块路径与 7 条定理核对；示例 B 文档的条目数差异已转复核协调人记录，**不修改** `references/` | open（转报告） |
| RV-4 | 低 | `references/examples.md` 示例 B 复跑命令 | 示例 B 复制命令写 `--case examples/tenant-isolation`，该 case 未测量，命令只打印清单覆盖，易被误读为“6/18 已测” | 报告复核协调人修正文档口径；本 case 提供可复跑命令（§5） | closed（文档口径已由复核协调人修正；本 case 可复跑命令见 §5） |

> 高严重度未关闭时，不得签署 G4，也不得在 `decision.md` 写 `go`。RV-2 为高且 open，故本记录结论为“有条件通过”，`decision` 只能保持 `go-with-controls`。

## 5. 复核命令记录

```bash
# 在仓库根执行
python3 scripts/check_case.py --case examples/k8s-admission   # exit 0，全 PASS（18/18 文件）
python3 scripts/coverage.py --check                            # exit 0：OK: examples/k8s-admission coverage 6/18 matches vectors
python3 scripts/coverage.py --case examples/k8s-admission      # exit 0：6/18 (33.3%)，v0.1.0，sha256 b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4
grep -rnE '\{\{|\}\}' examples/k8s-admission                  # exit 1（无匹配，占位符 0 处）
```

- 结果：以上 4 条全部符合预期（前 3 条 exit 0；最后 1 条 exit 1 表示 0 匹配）。`coverage.py --check` 另输出 `INFO: examples/tenant-isolation coverage not measured (skipped)`，整体 exit 0。
- 复跑人：security-architecture-review 角色（本记录签名者）。
- 说明：本 case 无 Lean，未执行 `lake build`/公理审计；资产库模型构建属资产库自身 CI，不计入本 case 证据。

## 6. 结论

- [ ] 通过（G4 可签署）
- [x] 有条件通过（条件：① P1 例外台账、② P6 误拒/回滚演练、③ 12 条 unmodeled 证据升 E2、④ 非作者 I≥I2 复核签署 E-7；四项在 2026-12-18 前完成①②，2027-03-31 前完成③，2027-06-30 前完成④）
- 判级：**理论档（理论最高档，未实机验证）**；距实现级验证未满足 7 项：S1 真值仍 `conditional`、S4 覆盖仅 6/18、S5 关键假设仅 E0/E1 且无 I≥I2、S6 无 I≥I2 非作者评审、S7 前置条件 P1/P6/P7 未补齐、S8 无实现级验证、S9 决策仍 `go-with-controls`（逐项见 `proof-certificate.md` §13.1）。
- 允许表述：“在声明的模型、清单口径与假设下通过检查（理论最高档，未实机验证）”；禁止表述：“已证明安全”“可上线”“已通过验证”“独立验证通过”。
- [ ] 不通过（原因：——）

reviewer 角色签名：security-architecture-review（独立复核代理，待复核协调人指派非作者签署）
日期：2026-12-04
