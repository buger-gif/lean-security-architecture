---
name: lean-security-architecture
description: "Use when a task asks for a security architecture review, a threat model, an architecture decision record, or Lean 4 proof obligations for a design. Output: a reviewable case with an explicit model, an assumption ledger, and a proof certificate; L2 model-level evidence only. 安全架构评审/方案选型/证明书/假设账本/定理包格式与引用; not for code audit / penetration test / certification, compliance sign-off, or generic architecture advice."
license: MIT
metadata:
  version: "0.5.0"
  repository: https://github.com/buger-gif/lean-security-architecture
  keywords: "security architecture, lean4, threat model, architecture decision record, proof obligations, formal verification, theorem pack, 安全架构评审, 方案选型, 证明书, 假设账本, 定理包"
---

# Lean Security Architecture

把安全架构决策做成可检查、可复审的 **case**：显式模型 + Lean 检查 + 假设账本 + 决策记录。

**等级上限 L2。** 模型未与代码绑定（无 refinement / DRT），L3 一律 out of scope。

**Non-goals。** 本 skill 不：证明系统安全；覆盖读语义、返回内容、错误码、存在性、时序与大小侧信道（Contract v1.1 边界）；覆盖内核 0day、供应链、配置漂移、人的操作；构成认证、审计意见、合规或法律结论；无担保。

允许表述："在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n；结论状态 evidenced（未实机验证）。"
禁止表述："已证明安全""系统安全""可认证""数学证明系统安全""不可伪造""零风险""绝对安全""已解决"（否定/引用语境除外）。

## 使用原则（AI-native）

本流程是**默认建议，不是强制流水线**；AI 有能力按上下文判断详略。

- **先判断再执行**：先回答"这个决策可逆吗、风险多大、证据够不够"，再决定 light 还是 full、五线跑几条、门禁走到哪。
- **自行缩放**：Type2 可逆、影响面局部 → light（2 文件）即可；需要对抗验证、跨信任边界、要对外声称"已证明/可上线"时再升级 full、补齐五线与证明书。裁剪在 `deficit`/review 留一句理由即可，不为走流程而走流程。
- **强校验只服务于对外的安全声称**：`check.sh`/`check_case` 管的是"别把证据说大"，不是"必须写多少文档"。产物清单是下限不是上限；探索、推理、草稿、内部讨论不受本流程约束。
- **硬底线只针对声称**：不得把未证内容写成"已证明安全"或"可上线"；要声称实现级验证或理论档时，按 [method.md](references/method.md) §1.5 的 S1–S9 清单具备证据与独立性（实现级验证还须实现级证据）；`refuted` 不得写成可上线；结论必须与证据匹配。除此之外，表达与详略由 AI 判断。
- **等级含义统一**：`S` = 实际验证通过（实现级验证）；`A` = 理论最高档（模型内成立、未实机验证）；`B` = 未验证；`C` = 被排除（存在反例或关键假设被反驳）。
- **报告先让人看懂，再给机器检查**：TLDR/结论层里每个数字都必须配技术短语，点名它是哪个技术点、攻击面或假设（如“capabilities、seccomp、镜像供应链等 12 条未证”）；只给“6 条/12 条”“3 项缺口”这类单数字不合格（标准见 [method.md](references/method.md) §12，退回条件 22）。首屏还必须回答安全六问：结论、信任根、最大风险点、挡不住怎么办（监测/缓解/纵深/业务接受）、能不能上、什么会推翻（[method.md](references/method.md) §13，退回条件 23）。
- **升级验收清单与净收益随报告交付**：结论从 A 提到 S 必须按 [method.md](references/method.md) §1.5 的 S1–S9 逐项关闭；证明书 §13.1 携带“状态 / 证据指针 / Owner / due / closing evidence”清单，`decision.md` §3 给“距 S 差 n 项”一行汇总；报告还须带 §13.2 净收益与目标达成（相对现状 O0 无收益不得算通过），用户可逐项验收（退回条件 24、G4 判据）。
- **对抗型控制按可检查的证据评，不按字母**：不存在“不可伪造”的设备 ID；每个控制都记 `bypass_cost.floor / slope / half_life`，设备指纹/设备 ID 默认只是风险信号，不能单独充当认证因子。声明按 `asserted → evidenced → independently_verified → certified` 四状态，带 `valid_until`；证明型与经验型分栏，经验型不得冒充 proved。遥测按 L1–L5（采集/解析/启用/对抗验证/分诊），响应报 MTTD/MTTC/回滚 p90，残余风险走有界接受（owner/限额/到期≤12 月/补偿/保险净损失）。细节见 [references/adaptive-assurance.md](references/adaptive-assurance.md)；场景速查见 [references/threat-scenarios.md](references/threat-scenarios.md)。

## 30 秒上手

| 步骤 | 命令 | 产出 |
|---|---|---|
| 安装（DSH 示例；其他宿主见 [README](README.md)） | `git clone https://github.com/buger-gif/lean-security-architecture.git && mkdir -p ~/.dsh/skills && cp -R lean-security-architecture ~/.dsh/skills/` | skill 目录，`SKILL.md` 在根 |
| 建 case（完整） | `python3 scripts/new_case.py --id tenant-isolation --title "租户隔离对象存储" --owner architecture --out ./cases` | `cases/tenant-isolation/`，18 文件 |
| 建 case（轻量，仅 Type2） | `python3 scripts/new_case.py --id <id> --title "<标题>" --owner <角色> --out ./cases --light` | `cases/<id>/`，2 文件（`meta.json` + `decision.md`；`meta.light=true`、`reversibility=type2`、`lean_proof=null`） |
| 校验 | `./scripts/check.sh --case cases/<id>`；轻量 case 加 `--no-lean` | 契约报告；成功退出码 0 |
| 测报告注意力预算 | `python3 scripts/report_metrics.py cases/<id>/decision.md --budget` | 首屏/全文汉字数、裸编号数、图像计数；超预算退出码 1 |
| 加 Lean（可选，仅创建时） | 建 case 时加 `--lean`，再 `cd cases/<id>/lean && lake build`；已存在的 case 不能靠重跑加 `--lean` | 22 文件，`Proof.lean` 可编译 |

没装 Lean？用 `./scripts/check.sh --case <dir> --no-lean` 只做结构校验。没有可复用机器检查定理支撑时最高只能到未验证档，不得写理论档；轻量 case（Type2）若引用仓库已有 Lean 定理/证据可到理论最高档（仍不得 `proved`、不得声称实现级验证通过）。

## 适用 / 不适用

| 适用 | 不适用 |
|---|---|
| 安全架构评审，要可复审的决策记录 | 代码审计、SAST/DAST、漏洞扫描 |
| 方案选型，由威胁模型与证据定夺 | 渗透测试、红队演练 |
| 需要机器检查的不变量（租户隔离、默认拒绝、完全中介） | 认证、合规 attestation、审计意见 |
| 已有设计补假设账本与残余风险 | 纯实现编码、bug 修复 |
| 事件倒推改设计（先反驳） | 性能/容量调优 |

**什么时候不要用 Lean**：不存在"任意执行序列上都成立、测试覆盖不了"的不变量时。走 Type2 轻量路径（`--light`，2 文件契约），不建模；结论通常停在未验证档（有可复用定理/证据可到理论档），不得声称实现级验证通过、不得 `proved`。

## 输入最低集

1. 决策问题：一句话，含"在什么约束下选什么"。
2. 范围：系统/团队/数据 in scope，明确 out of scope。
3. 硬约束：可验证、不可协商（安全、合规、成本、时间）。
4. 决策 owner 与签字人：谁接受残余风险。
5. 可逆性：Type1（不可逆 / 高切换成本）或 Type2（可逆 / 低切换成本；仅 Type2 可用轻量模式）。
6. 现有证据：配置、日志、测试、审计、历史事故。
7. 保证模式：默认 `secure`；业务中断不可接受时才评估 `business-first`（只允许短效 token 与一次一密两类弱化），上线过渡可用限期 `observe`。

缺 1/3/4 任意项**停下先问**；缺 2/5/6 可边做边补，但在 `decision-brief.md` 标 `pending`。

## 保证模式（默认安全，降级须显式接受）

默认按 `secure` 出方案：失败即拒绝、完全中介、撤销生效、审计可外部验证。只有决策 owner
明确选择 `business-first` 时，才允许用**短效 token**与**一次一密**做风险弱化；`observe`
（只记录不拦截）只是限期过渡，不是目标模式。

- **不替用户默认降级**：AI 不得因为实现简单或上线快自行切模式；降级必须书面留痕（接受人、到期、退出条件）。
- **约等只能写成"弱化 + 残余"**：短效 token 缩小窗口（`identity.ttl-monotone`），但窗口内仍可重放（`identity.ttl-window-replay`）；一次一密关闭同口令重放（`identity.otp-single-use-rejects-replay`），但不关闭实时中继/钓鱼（`identity.otp-relay-open`）；二者都不证明用户意图（`identity.intent-channel-separates`）。
- **禁止写"等价于安全"**：组合只关闭"窗口内重放"，中继、意图、连接级冒充、首次盗用仍需其他控制；结论按证据给，`business-first` 不得声称实现级验证通过，`observe` 不得声称理论档或实现级验证通过。
- 完整交互规则、推导表模板、验收差异与复审触发见 [references/assurance-modes.md](references/assurance-modes.md)（§2 交互、§3 约等写法、§4 推导表、§6 验收差异）。

## 产物与 case 契约

`scripts/new_case.py` 有两种契约。**完整契约**默认生成 18 文件，`--lean` 追加 4（共 22）：

```text
cases/<case-id>/
├── meta.json                 # schema_version/case_id/title/owner/created_at/updated_at/
│                             # type/reversibility/entry/route/lane_mode/claim_status/
│                             # decision/decision_grade/adaptive/artifacts/lean_proof
│                             # adaptive = 证明型+经验型主张台账、威胁场景、响应时钟、接受记录
├── decision-brief.md
├── threat-model.md
├── assumptions.md
├── decision-matrix.md
├── tradeoff.md
├── adr.md
├── lanes/{logic,attack,evidence,ops,governance}.md
├── options/O0-status-quo/option-card.md
├── options/O1-minimal/option-card.md
├── options/O2-target/option-card.md
├── proof-certificate.md      # 14 节固定结构，模板见 references/certificate-template.md
├── review.md
├── decision.md               # 1 页决策：决策条 + 六问 + 三道门 + 旁路面 + 退出卡 + 条件闸门 + 签字
└── lean/                     # 仅 --lean
    ├── lakefile.toml
    ├── lean-toolchain
    ├── Contract.lean
    └── Proof.lean
```

**轻量契约**（`--light`，仅 Type2）：只生成 `meta.json` + `decision.md` 两个文件，不要求 `lanes/`、证明书与 Lean；`decision.md` 固定六个二级标题（`## 1 决策问题与范围` … `## 6 复审触发`，`## 2` 必须含至少 3 个机制不同的选项（必须含基线 O0），`## 4` 含选型图，`## 5` 含 `claim_status`/`decision`/`deficit` 三维）；首屏 TLDR ≤6 条（安全六问：状态/结论、信任根、最大风险点、挡不住怎么办、能不能上、什么会推翻）、全卡 ≤900 汉字、≥1 张 mermaid，TLDR 用中文自解释（编号只在括号里）、裸编号为 0，`report_metrics.py --budget` 必须通过（信任根/风险点/会推翻为“有”）；档位上限为理论档（需可复用定理/证据），未验证是常态，不得声称实现级验证通过、不得 `proved`。

`meta.json` 必须记录 `lane_mode`（`solo|team|independent`）与三维度 `claim_status`、`decision`、`deficit`，以及迁移字段 `decision_grade`（内部台账，不进入决策页）；轻量 case 另有 `light=true`。

## 工作流 W0–W5 与门禁 G0–G4

入口 I1–I5（新设计/既有评审/事件驱动/选型/合规取证），路由 R1–R5 把入口映射到阶段序列。

| 阶段 | 一句话 | 产物 | 门禁 |
|---|---|---|---|
| W0 入口分诊 | 这是什么决策，值不值得形式化？ | `decision-brief.md` | G0：问题、硬约束、owner、kill criteria、可逆性、范围、保证模式 |
| W1 方案发散 | 有哪些机制上真正不同的做法？ | `options/O0–O2`（O3 可选） | G1：≥3 个机制不同选项含基线 O0；kill criteria 可证伪 |
| W2 验证取证 | 每个选项在每条验证线上成立还是失败？ | `lanes/*.md`、`lean/Proof.lean` | G2：每选项 × 每线 pass/conditional/fail/inconclusive + 证据指针；缺证据 = inconclusive |
| W3 收敛比较 | 硬约束下哪个最优，为什么？ | `decision-matrix.md`、`tradeoff.md` | G3：淘汰原因、分数来源、权重敏感性、支配性、问题重述、翻转条件、例外台账 |
| W4 决策与证明 | 承诺什么，依赖什么，何时失效？ | `adr.md`、`proof-certificate.md`、`decision.md` | G4（18 项）：决策页完整（决策条+六问+三道门含成本列+旁路面分母+退出卡+条件闸门+清单签字）、结论状态（asserted/evidenced/independently_verified/certified + 有效至）、对抗控制成本模型（fingerprint/device ID 不作认证因子）、遥测 L1–L5 与分母、响应 p90+演练+kill switch、接受记录（owner/限额/到期≤12 月/补偿/保险净损失）、`meta.adaptive` 与页面/附录一致；其余证书/覆盖/假设/评审项见 workflows §2 |
| W4.5 对抗与度量 | 证明型之外的控制，最便宜怎么绕、多久测到、多久停、谁接受？ | `decision.md` §3 成本列、§4 看不见/停不住/撑不久、§5 接受记录；`meta.adaptive` | G4 对抗项：成本 floor/slope/half_life、遥测 L1–L5、响应 p90、接受边界、fingerprint/device ID 不作认证因子 |
| W5 变更复审 | 什么变化会让结论失效？ | `review.md` | 触发：证据过期、模型/假设变化、事故 |

五道门禁 G0–G4。门禁失败退回上一阶段，不得带病前进。判据的完整定义在 [references/workflows.md](references/workflows.md) §2；上表只是速查，冲突时以 workflows 为准。

## 验证线 V1–V5 与执行模式

| 线 | 问什么 | 典型证据 |
|---|---|---|
| V1 逻辑 | 模型内不变量是否对所有可达状态成立？ | PO 表、Lean 定理、公理审计、非空虚 witness |
| V2 攻击 | 威胁模型哪些向量能击穿或绕过机制？ | 反例尝试、红队探针 |
| V3 证据 | 假设在现行环境下是否成立？ | 配置审计、遥测、第三方报告（E0–E3） |
| V4 交付 | 能否运维、回滚、迁移？ | SLO、成本、迁移、runbook |
| V5 治理 | 谁负责，有哪些例外？ | owner、policy、例外台账、复审日期 |

**执行模式**必须写进 `meta.json` 的 `lane_mode`：

- `solo`：单 Agent/单人顺序完成，**不是**"独立并行五线"；独立性按实际记录。
- `team`：V3 与评审线至少由不同人完成。
- `independent`：V1 与 V3 由非作者产出或复跑，实现级验证通过必需。

`solo` 模式下 `review.md` 必须写明哪些线是自检，不得写成独立验证。

## 决策页（对外唯一结论）

对外只交付**一页决策**，不把内部档位当结论。页面回答安全六问（结论、信任根、最大风险点、挡不住怎么办、能不能上、什么会推翻），落成五件事：批什么、凭什么、错了赔多少、怎么退、谁担。固定结构：决策条 → 三十秒 → ①解决谁的问题 → ②选项对比（含不做/分阶段/买现成；安全收益/牺牲/成本/交付/可逆/不做后果）→ ③三道门（每门含最便宜绕过的成本/半衰期）→ ④旁路面（含来源分母、检测指标、看不见/停不住/撑不久）→ ⑤退出、担责与接受（owner/限额/到期/补偿/保险净损失）→ ⑥签字与失效 → 附录 A–D（claim 台账/旁路/反例/证明）。模板见 [assets/templates/case/decision.md](assets/templates/case/decision.md)，方法见 [references/method.md](references/method.md) §15，对抗与度量见 [references/adaptive-assurance.md](references/adaptive-assurance.md)。

轻量模式（`meta.light=true`）没有附录：§5 里的 `claim_status` / `decision` / `deficit` 是机器台账字段，只能以代码或括号内机器值出现，不得当作结论档位；页面正文不出现任何内部档位判断。

九条硬规则：

1. **每个判断带锚点**：`commit SHA · 路径:行区间 · 行内容哈希`；无锚点 = 未验。
2. **状态带范围**：实测·全量 / 实测·抽样 k/N / 推演·模型 / 假设·未验 / 反例·已复现；只写“已测/已验证”不合格。
3. **旁路有分母**：清单来自资产台账/网关路由/IAM/CI，共 N 条、已覆盖 k 条；未覆盖项必须有补偿监控，否则不批；不得写“已解决”。
4. **条件必须是门禁**：可机器判定的谓词 + 非作者核验人 + 到期 + 未满足自动降级；口头条件无效。
5. **签字绑清单**：页面 + 附录逐文件哈希；评审人用本人账号/密钥签；任一哈希变化即失效。
6. **权衡要标价**：每个选项写清安全收益、牺牲、一次性/年化成本与谁承担；“不做”必须是一行；成本无依据写“未测算”并列为条件。
7. **对抗控制有成本模型**：设备指纹/设备 ID 默认只是风险信号，不能单独充当认证因子；每个控制记 `floor`（最便宜绕过一次的成本）、`slope`（换变体/规模化时成本上升多快）、`half_life`（成本衰减到不可接受前撑多久）。只有当 `floor` 高于“单次收益 × 预期尝试次数”（预期尝试次数 = 对手预算档 × 窗口内可复用次数，单位先折算）才可作为认证门；否则只能 step-up、检测或限时接受。
8. **声明有状态、证据有阶梯**：`asserted / evidenced / independently_verified / certified` + `valid_until`；遥测按 L1 采集/L2 解析/L3 启用/L4 对抗验证/L5 分诊，分母来自资产/入口/事件类，规则存在 ≠ 启用 ≠ 测过；经验型结论不得冒充 proved。
9. **响应有数字、接受有边界**：MTTD/MTTC/回滚 p90 + 最近演练日 + kill switch 实测；无观测信号不得上线；接受记录必须有场景、残余 P50–P90、owner、限额、到期（≤12 个月）、补偿控制与保险净损失，超限升级；无响应数字封顶“试点”。

角色读法：决策人读顶部 + §0/§2/§5；安全评审读 §3/§4 + 附录 A–C；审计读 §5 接受记录 + §6 清单；运维读 §4 检测列 + §5 回退卡。

## 结论三维度与 decision_grade（内部台账，迁移兼容）

> **本节是旧口径，仅用于内部证据台账与旧 case 迁移**；档位不进入决策页、对外汇报或审批材料。新 case 的对外结论以“决策页”为准。

三维度分开写，不得合并成一个等级：

| 维度 | 取值 | 含义 |
|---|---|---|
| `claim_status` | proved / conditional / refuted / unknown | 证据对主张的结论 |
| `decision` | go / go-with-controls / pilot / no-go / defer | 现在做什么 |
| `deficit` | 缺口数组（gap/owner/due/closing_evidence） | 还缺什么 |

`decision_grade` 是 0.3.0 遗留的建议档位，只表示证据完整度与决策就绪度，不是真值也不是风险评级：S=实现级验证通过，A=理论最高档，B=未验证，C=被排除；新 case 可不填。`refuted` 只能对应 C；`unavailable` 最高 B；作者不得自评 S。完整条件、E/I 门槛与净收益门以 [references/method.md](references/method.md) §1.3–§1.6 为准，档位不得写进决策页、对外汇报或审批材料。

## 真实示例：租户隔离

`examples/tenant-isolation/` 是跨租户对象存储隔离的完整可编译 case。`examples/workbuddy-edition-security/` 是 WorkBuddy 5.12.3 普通版/企业版 Agent 安全设计的完整 case（覆盖 13/19，`go-with-controls`）。`examples/qwenwork-desktop-agent-security/` 是 QwenWork 2.4.4 普通版/企业标准版/企业旗舰版的完整 case（覆盖 14/18，`go-with-controls`；标准版 schema 擦除自定义规则、旗舰 Hooks/审查 fail-open）。

以下定理名来自 assets/lean，可复跑；不覆盖读返回内容/错误码/时序/侧信道。

| 定理 | 说明 | 边界 |
|---|---|---|
| `wellformed_step_authorized` | 良构迁移的每一步都带授权前提 | 模型良构性，不等于"完全中介"已证 |
| `step_iff_raw_authorized` | Step ⟺ RawStep ∧ Authorized | "无绕过"依赖模型对 Step 的定义 |
| `raw_unauthorized_possible` | 存在未授权原始操作 | 模型有区分力（非空虚） |
| `cross_tenant_write_impossible` | 任何可达迁移都不能跨租户写 | 只覆盖写；读在模型内无状态 |

诚实结论："在模型 M 与假设 A 下，跨租户写不可能；读隔离、返回内容、错误码、时序不在覆盖内。结论状态 evidenced（理论最高档，未实机验证）。"

Kubernetes 准入示例只做链接：见 [references/examples.md](references/examples.md)；覆盖 6/18 条逃逸向量，清单在 `assets/vectors/k8s-escape.yaml`。

## 定理包（开箱即用的 Lean 基础定理）

定理包是一个 **Lean 4 项目**：命题、证明、依赖组件的版本与开源标准、配置前提、条目元数据都在 Lean 里；消费方式是 Lake 依赖 + `import`，验证只需 `lake build` 与 `Audit.lean` 的 `#print axioms`。仓库在 `packs/` 下维护 19 个已落盘标准包（1 core + 8 theory + 6 adapters + 4 scenarios），并提供 `packs/scripts/check_packs.py`（P0–P2 包检查）与根 `scripts/check_packs.py` 薄包装；Lean 源码仍是唯一事实源，不另设 TOML/JSON 条目副本。

格式规范、正确性门禁、目录、使用/创作、分类与版本矩阵共 6 份文档，以及可构建骨架，统一在下文[文件导航](#文件导航与默认读法)中路由：第一次做包任务先读 guide，查包先读 catalog，写包/改格式时再读 format 与 correctness。不要在入口重复展开。

引用条目写 `<pack-id>@<pack-version>#<entry-id>`，并核对版本、配置、假设与 TCB、证据对象、时效；`gate` 只说明机制存在，不说明性质成立。`machineChecked` 条目的 `evidenceSubject` 必须是 `implementation`，模型级证明只能标 `modelChecked`。

当前状态：19 个包全部落盘，合计 168 条条目 / 1054 条定理（以 `check_packs.py --all --skip-build` 输出为准，2026-12-05 实测 19/19 PASS）。版本矩阵 §13 的解析差异线（URI/HTTP 规范化）已并入统计，为 nginx + 多语言后端选型提供 verified/draft 行；`secarch-adapter-httpproxy` 与 `secarch-scenario-parser-differential` 的评审卡、README 版本表与包 tag 属发布收尾项（见 catalog §10）。参考实现 `os-sec-theorem-pack` 0.3.0 为 TOML 条目型，迁移状态与已知限制见分类索引。

## 内置场景模型（SecurityArch）

`assets/lean/SecurityArch/` 是本 skill 自带的通用架构场景 Lean 包（6 个含定理模块、68 条 theorem/lemma；整个 `assets/lean` 为 141 条 / 13 个含定理模块，计数以 `python3 scripts/gen_axiom_audit.py --check` 输出为准），覆盖租户隔离、K8s 准入/逃逸、微服务、设备绑定、对象存储与 OSS 公网暴露。它用于给方案设计提供可复用的模型与反例，不替代生产验证。单次 design 专用模型（零信任接入重建、fail-open 路径、网关路径身份等）放在对应设计的 `lean/` 目录，不进本包。入口：[assets/lean/SecurityArch.lean](assets/lean/SecurityArch.lean)；模块地图与每个场景的边界见 [assets/lean/README.md](assets/lean/README.md)。

引用时只写真实存在的定理名，并同时写明 `claim_status`、模型边界与假设；不得把模型内定理外推为“系统已证明安全”。`Contract.lean` 的 `RawStep`/`Step` 分离是契约示例，场景包仍使用 `SecurityArch.Basic.Step` 的授权前提，两者不要混用。按威胁入口查设计要点、旁路与遥测：[references/threat-scenarios.md](references/threat-scenarios.md)。

## 文件导航与默认读法

长文档按节读，不要整篇加载；下表括号里是**开始读的节**。

| 按需加载（先读括号内章节） | 文件 |
|---|---|
| W0–W5、I1–I5、R1–R5、门禁、停止规则 | [references/workflows.md](references/workflows.md)（主线 §2；轻量 §4；停止规则 §5） |
| V1–V5 验证线、独立性、合并与仲裁 | [references/lanes.md](references/lanes.md)（按线读 §2–§6；合并 §7） |
| 保证模式（默认安全 / 业务优先降级 / 观察过渡；约等推导） | [references/assurance-modes.md](references/assurance-modes.md)（§1 模式、§2 交互、§3 约等、§4 推导表） |
| 对抗型保证：成本公理、claim 台账、遥测阶梯、响应时钟、有界接受 | [references/adaptive-assurance.md](references/adaptive-assurance.md)（§1 成本、§2 状态、§3 遥测、§4 响应、§5 接受） |
| 威胁场景速查（浏览器恶意网站 / 办公下载 / Agent 供应链 / Agent 上下文 / 服务端 RCE / 桌面 token / 内网横向） | [references/threat-scenarios.md](references/threat-scenarios.md) |
| 建模、五项义务、证据等级、模型边界、报告叙述标准 | [references/method.md](references/method.md)（§1.3–§1.6 等级与净收益；§4 五项义务；§12–§13 报告硬规则；§16 对抗型保证） |
| 1 页决策报告模板（决策条/五问/三道门/旁路面/退出与接受/附录） | [assets/templates/case/decision.md](assets/templates/case/decision.md) |
| 14 节证明书模板与图示规范 | [references/certificate-template.md](references/certificate-template.md)（先看「评审退回条件」；写哪节查哪节） |
| 评审清单 | [references/review-checklist.md](references/review-checklist.md)（G4 结论门与「AI 失败模式」必读） |
| 角色碰撞工作坊（跨角色找间隙、控制点有效性） | [references/role-collision.md](references/role-collision.md)（§3–§8 铁律/两轮/判定/owner/控制点三问；§11 质量门） |
| 决策矩阵模板 | [references/decision-matrix-template.md](references/decision-matrix-template.md) |
| 业务轨道（EB0–EB3，非安全证明） | [references/business-constraints.md](references/business-constraints.md) |
| Lean 建模模式 | [references/lean-patterns.md](references/lean-patterns.md) |
| Lean 安全资产地图（可复用项目/四种可复用物/场景 MVP） | [references/lean-landscape.md](references/lean-landscape.md) |
| 公开 Lean/安全项目与规范链接 | [references/links.md](references/links.md) |
| 定理包格式（Lean 原生，v1.3） | [references/theorem-pack-format.md](references/theorem-pack-format.md)（§0 增量、§9 引用；创作再按 §2–§8 查） |
| 定理包正确性语义与门禁（三前提、P0–P4、解析差异建模） | [references/theorem-pack-correctness.md](references/theorem-pack-correctness.md)（§0–§1 定义、§4 P0–P4） |
| 定理包目录（19 包总览、依赖图、引用串） | [references/theorem-pack-catalog.md](references/theorem-pack-catalog.md)（§1 总览、§7 引用串；发布收尾 §10） |
| 开源基线/版本门槛矩阵（§0 统计、§5.1 能力 id、§13 解析差异） | [references/open-source-version-matrix.md](references/open-source-version-matrix.md)（按 §2 能力门槛、§13 解析差异检索） |
| 定理包使用/创作/维护/引用规则 | [references/theorem-pack-guide.md](references/theorem-pack-guide.md)（消费 §1/§6；创作 §3/§7；校验 §8） |
| 定理包架构分类与已有包索引 | [references/theorem-taxonomy.md](references/theorem-taxonomy.md)（§6 包索引） |
| 可构建的定理包骨架 | [assets/templates/lean-theorem-pack/README.md](assets/templates/lean-theorem-pack/README.md) |
| 示例 A–F 细节 | [references/examples.md](references/examples.md)（示例 D 是轻量决策） |
| 术语表与标准映射 | [references/glossary.md](references/glossary.md) |
| meta.json 字段 | [references/meta-schema.md](references/meta-schema.md) |
| Lean 模型边界与用法 | [assets/lean/README.md](assets/lean/README.md)（模块地图 + 两套契约的区别） |
| 内置 SecurityArch 场景包入口 | [assets/lean/SecurityArch.lean](assets/lean/SecurityArch.lean) |

默认先读 [references/workflows.md](references/workflows.md) §2（W0–W5 与 G0–G4 速查，约 60 行），进入 W4 再细读该节；不要全读。Type2 轻量决策只需看 [workflows.md](references/workflows.md) §4 与 [examples.md](references/examples.md) 示例 D；Type1 再按需打开 `method.md` 的五项义务，写证明书时才看 `certificate-template.md`。做定理包任务（找/引用/创作/维护）先读 [theorem-pack-guide.md](references/theorem-pack-guide.md)，按分类选定所需定理后查 [theorem-taxonomy.md](references/theorem-taxonomy.md) 的包索引。

## 局限与演进

- 上限 L2；代码绑定、refinement/DRT、trace 非干扰、代码级非干扰均 out of scope。
- 标准映射只做定位：不是 GSN/SACM 合规、不是 ISO 42010 / ISO/IEC 15026-2 符合性、不是 NIST 800-160 对齐、不是 CC 评估。
- 模型是否贴切、假设是否真实、评审是否诚实，责任在人。
- 定理包格式 v1.3 已定义并有 19 个可构建包；包条目是模型内结论，部署引用时仍须核对配置、版本门槛（`open-source-version-matrix.md`）与假设账本。
- 路线图与已知缺口见 [CHANGELOG.md](CHANGELOG.md) 的 Unreleased 一节，以及 [README.md 的「模型边界与非目标」](README.md#模型边界与非目标)。
