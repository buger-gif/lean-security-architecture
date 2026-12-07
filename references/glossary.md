# 术语表

本文件统一本仓库口径，并给出与既有标准概念的定位映射。**映射只用于沟通，不构成合规、认证或对标达标声明**；标准条款以其原文为准。本仓库 0.3.0 未获得任何认证，也未完成任何正式评估。

相关文档：[workflows.md](workflows.md)、[lanes.md](lanes.md)、[method.md](method.md)、[certificate-template.md](certificate-template.md)、[meta-schema.md](meta-schema.md)、[business-constraints.md](business-constraints.md)、[theorem-pack-format.md](theorem-pack-format.md)、[theorem-pack-guide.md](theorem-pack-guide.md)。

## 一、结论与等级

- **claim_status（主张状态）**：结论第一维。取值 `proved`（模型内已机器检查）、`conditional`（在声明假设下成立）、`refuted`（存在反例）、`unknown`（未检查或无证据）。它回答"论证到哪一步"，不回答"能不能上线"。
- **decision（决策）**：结论第二维。取值 `go`、`go-with-controls`、`pilot`、`no-go`、`defer`。它回答"组织决定怎么做"，与 claim_status 分开记录。
- **deficit（缺口）**：结论第三维。缺口数组，每项含 `gap`、`owner`、`due`、`closing_evidence`。它回答"还差什么、谁在什么时候补齐"。
- **decision_grade（决策建议档位）**：S/A/B/C 四档，只是建议档位，不是安全评级，也不是真值等级。**等级序 S > A > B > C：理论分析能到的最高档是 A；只有实现级验证通过才升 S。** S 需要硬条件全满足（含覆盖实测 100%：`coverage.measured=true`、`modeled==total>0`、`out_of_scope` 为空；任何 out-of-scope 项即最高 A），且关键假设证据 ≥E2、非作者评审 I≥I2、净收益为正、有实现级验证证据；A 是"理论最高档：在声明条件下理论成立，未实机验证"，关键假设证据 ≥E1、理论缺口全部登记，不要求独立评审（solo/自证允许但须披露；I≥I2 非作者评审只在 S 档要求）；B 表示模型不完整、inconclusive、无证据或净收益未证（不等于被反驳）；C 表示存在反例、关键假设被证据反驳、负收益或硬约束失败，不得据此上线。
- **refuted 与 unavailable**：`refuted` 指证据与主张矛盾，处置为 C；`unavailable` 指证据缺失但未反驳，最多 B。两者不得混用：缺证据不能当反驳，也不能当通过。
- **净收益（net benefit，相对于 O0）**：同一原始威胁路径在现状基线（O0）与方案下的结果之差。净收益为零或未证 → 最高 B；负收益 → C；主威胁路径在方案自身前提下仍可达却声称"挡住" → C 且不得 `proved`。判定表见 [method.md](method.md) §1.6、证书 §13.2。
- **目标达成（goal attainment）**：目标逐条判定为 达成/部分达成/未达成/不在范围。**禁止用等级字母（S/A/B/C）表示目标状态**；未达成项不得计入"已挡"，也不得抵消未覆盖威胁。
- **结构性不可达三分法**：把"做不到/没做"分为（1）结构性不可行（需 Lean 不可能性定理或穷举反例，且经独立评审；仍计为残余风险，不得计入"已挡"）；（2）本方案不覆盖（可补控制，不得称结构性不可达）；（3）不在范围（如实登记 owner/理由/到期，不计入目标）。只有第（1）类可称"结构性不可达"。
- **禁止表述**：不得写"已证明安全""系统安全""可认证""数学证明系统 X 安全"。允许的句式是"在模型 M 与假设 A 下，命题 P 已机器检查"。等级 S 不得自评。

## 二、模型与证明

- **PO（proof obligation，证明义务）**：需要被 Lean 定理或明确假设消解的一条命题，例如"任何跨租户写操作都被拒绝"。PO 表把每条义务映射到定理名与证据指针。
- **五项证明义务**：充分性（自然语言主张与形式命题一致）、覆盖性（枚举范围内每条都被处理）、可实现性（每条假设有证据支持）、无害性（未引入新风险面且不破坏其他属性）、非空虚（模型不是空真）。
- **非空虚 witness（非空虚见证）**：一个满足前件、可到达的状态或执行，用来证明模型不是空真。没有 witness 也没有反例记录的证明书按 B 级处理。
- **distinguishing witness（区分性见证）**：一对状态/执行，分别落入允许与禁止分支，用来说明模型有区分力，而不是把所有行为都判为禁止。
- **coverage（覆盖性）**：以固定清单 `V` 为分母，已建模并被论证覆盖的条目数为分子，写作 k/n，并记录清单版本、哈希与 out-of-scope 清单。6/18 表示 18 条中 6 条有模型级论证，不表示"33% 安全"。
- **assumption ledger（假设账本）**：10 列登记表，至少含假设、依据、owner、证据等级、有效期、缺失后果、补齐动作。任何不在 Lean 中证明的内容都必须进账本。
- **complete mediation（完全中介）**：Saltzer 与 Schroeder 提出的引用监控性质——每次访问都经过检查。本仓库把它作为假设 `A-COMPLETE-MEDIATION` 处理，不把它当作已证明的结论；模型用 RawStep 过近似并证 `step_iff_raw_authorized` 来暴露这层假设。
- **PEP / PDP**：PEP（policy enforcement point）是执行检查的点，PDP（policy decision point）是做出判定的点。本仓库只在设计图里标注两者位置，用来对齐"检查发生在哪里"与"定理覆盖哪一步"。
- **refinement / DRT**：把抽象模型与具体实现绑定的技术（精化证明、差分随机测试）。两者都属于 L3，本仓库 0.3.0 不做，因此证据上限为 L2。
- **noninterference（非干扰）**：Goguen 与 Meseguer 提出的信息流性质。本仓库最多声明"状态非干扰"，因为读语义、返回内容、错误码、时序和侧信道不在模型边界内。
- **策略测试**：针对允许/拒绝路径编写的用例集（V2 攻击线常用），用于寻找反例。测试通过不等于证明，只能作为 E1 级证据。
- **配置审计**：对已部署配置逐项核对（如默认拒绝、拒绝优先），是可复跑的证据来源，通常记为 E1。

## 三、证明强度与证据

- **L0–L3（证明强度）**：L0 测试/模糊测试；L1 模型检查；L2 机器检查证明（但模型未与代码绑定，**本仓库上限**）；L3 证明与代码绑定（精化、代码提取、DRT），out of scope。
- **E0–E3（证据等级）**：E0 声明/文档（仅线索）；E1 配置审计/单元测试（理论档可作关键假设）；E2 运行时遥测/红队演练（S 档关键假设证据）；E3 第三方审计/认证或独立形式化绑定（强成立；`certified` 状态只用于 empirical/hybrid 的第三方认证，formal 的“公理审计 + lake build”单独记）。关键假设在 S 档必须 ≥E2 且至少一项由 I≥I2 独立验证，在 A 档 ≥E1（E0 必须进 deficit）；一般假设 ≥E1。假定依赖等级（关键/一般）与证据等级 E0–E3 是两个独立维度。证据有有效期，过期自动降级、不支撑 S。**证据本身不构成"已实机验证"，S 还要求实现级验证证据（绑定或实机验证，不是补文档）。**
- **Type1 / Type2（可逆性）**：Type1 不可逆 / 高切换成本（跨信任边界、租户隔离、密钥、数据出境等；完整五线，有"任意执行序列"不变量时必须 Lean，结论 S/A/B）；Type2 可逆 / 低切换成本（可灰度、可回滚；轻量，只在争议不变量上 Lean；有证据/可复用定理时 A，无证明支撑时 B，不得 S）。Type2 才允许轻量模式；`light=true` 时 `reversibility` 固定 `type2`。
- **EB0–EB3（业务证据等级）**：业务约束线的证据分级，与 E0–E3 同构，细节见 [business-constraints.md](business-constraints.md)。业务线不构成安全证明。

## 四、流程编号

- **W0–W5（主线阶段）**：W0 入口、W1 选项发散、W2 验证、W3 收敛、W4 决策与证明、W5 变更复审。每阶段有产物和门禁，详见 [workflows.md](workflows.md)。
- **I1–I5（入口类型）**：I1 新方案、I2 既有评审、I3 事件倒推、I4 选型比较、I5 合规取证。入口用 I 编号；不要用 E1–E5 表示入口。
- **R1–R5（路由）**：由入口类型决定后续走哪条线（新建设计线、既有评审线、事件倒推线、选型比较线、合规取证线）。
- **G0–G4（门禁）**：G0 问题门、G1 选项门、G2 证据门、G3 收敛门、G4 结论门。门禁是评审检查点，不通过退回上一阶段。
- **V1–V5（验证线/lane）**：V1 逻辑（Lean）、V2 攻击（反例）、V3 证据、V4 交付、V5 治理。详见 [lanes.md](lanes.md)。
- **lane_mode（执行模式）**：`solo`、`team`、`independent`，必须记录在 `meta.json`。单 Agent 不等于五条独立并行验证线，`solo` 模式下不得宣称"五线独立并行"。
- **independence（独立性）**：证据或评审由非作者、不同角色产出。分级：I0 作者自评、I1 AI 辅助且披露、I2 非作者评审或独立复跑、I3 外部审计。S 级至少要求 I≥I2 的非作者独立验证，评审者需披露利益冲突（COI）；A 级不设独立评审门槛（solo/自证允许，但须如实披露独立性 I0–I3）；solo 最高 A。
- **P1–P7（前置条件）**：组织治理、平台版本、身份凭证、网络部署、数据合规、运维可观测、人员能力，共七类。证明书第 2 节逐条列出。
- **O0–O3（选项）**：O0 现状基线、O1 最小改动、O2 目标架构、O3 替代机制。至少 3 个机制不同的选项，且必须包含 O0；完整契约创建 O0–O2 三个 option 目录（18 文件），O3 作为可选第 4 个选项（19 文件）；选项差异是机制差异，不是版本号差异。
- **light（轻量模式）**：`meta.light=true` 的 Type2 case，产物只有 `meta.json` + `decision.md`（2 文件契约），不要求 lanes/、证明书与 Lean；等级上限 A（有可复用定理/证据支撑）或 B（无证明支撑），不得 `proved`、不得 S。
- **D2–D4（图层）**：D2 组件图、D3 信任边界与编号数据流、D4 细节图。图层用 D 编号；不要用 L2/L3/L4 表示图层，L 只表示证明强度。

## 五、标准与框架速览（仅定位）

以下条目只用于沟通能力位置，不代表本仓库符合、对齐或通过了任何标准。

- **GSN / SACM**：Goal Structuring Notation 与 OMG Structured Assurance Case Metamodel，把主张逐层分解为子主张并连接证据的保证案例记法。本仓库只借用 claim / argument / evidence 的概念位置，0.3.0 不实现 GSN/SACM 数据模型。
- **ATAM**：Software Engineering Institute 的架构权衡分析方法，用场景、质量属性与权衡点评审架构。本仓库借用"选项—质量属性—权衡"的结构，决策矩阵不是 ATAM 流程。
- **ISO/IEC/IEEE 42010**：架构描述的视点与视图标准。本仓库 D2–D4 图层只借鉴多视图思想，不做符合性声明。
- **ISO/IEC 15026-2**：保证案例（assurance case）标准，规定主张、论证与证据的组织方式。本仓库证明书是它的轻量映射，不声称符合。
- **NIST SP 800-160**：系统安全工程指南，覆盖安全工程生命周期活动。本仓库只借用词汇与生命周期位置，未按该标准实施或评估。
- **Common Criteria（CC）与 EAL**：CC 是信息安全评估标准，EAL 是保证等级。本仓库未做 CC 评估，L0–L3 与 EAL 无对应关系，不得换算或宣称"达到 EALx"。

## 六、标准概念映射

| 本仓库 | 标准/既有概念 | 差异 | 不要声称什么 |
|---|---|---|---|
| claim_status、decision、deficit 三维度 | ISO/IEC 15026-2 保证案例的 claim / argument / evidence 结构 | 本仓库用结构化字段 + Lean 检查，0.3.0 不提供完整论证图或保证案例数据模型 | 不要声称"符合 ISO/IEC 15026-2"或"保证案例通过认证" |
| PO 表 | 保证案例中的 claim 分解 | PO 是 Lean 命题到定理的映射，不是 GSN 图形论证 | 不要声称"PO 齐全等于安全论证成立" |
| 完全中介假设 | Saltzer & Schroeder 的 reference monitor / complete mediation | 只作为模型假设与 RawStep 过近似，不验证真实系统实现 | 不要说"系统实现了完全中介" |
| PEP / PDP 标注 | NIST SP 800-207 零信任逻辑组件与常见 IAM 架构 | 只是设计图标注语言，用于对齐检查点与定理 | 不要声称"零信任合规" |
| 状态非干扰 | Goguen & Meseguer 的非干扰 | 读语义未建模，只覆盖状态层面 | 不要说"无信息泄漏" |
| L0–L3 证明强度 | 无直接对应标准；与 CC EAL 无关 | 自定义口径，L2 指模型内机器检查 | 不要把 L2 读成 EAL2 或任何 Common Criteria 等级 |
| E0–E3 证据等级 | 常见证据分级实践（无单一标准） | 本仓库自定义，按可复跑性与独立性划分 | 不要声称"符合某标准证据分级" |
| EB0–EB3 业务证据 | 同上，业务约束场景 | 与 E0–E3 同构，不代表安全证据 | 不要把业务论证当安全证明 |
| D2–D4 图层 | ISO/IEC/IEEE 42010 的视点/视图思想 | 只是图的层次编号，不是 42010 视点模型 | 不要声称"架构描述符合 42010" |
| 决策矩阵 + 硬约束先行 | ATAM 与 MCDA（多准则决策） | 轻量加权表，硬约束一票否决，不是完整 ATAM 评估 | 不要声称"完成了 ATAM 评估" |
| adr.md | Nygard 架构决策记录（ADR） | 字段是本仓库自定义模板 | 不要声称"标准 ADR 格式" |
| 证明书 14 节 | GSN / OMG SACM 保证案例的结构化思想 | 0.3.0 只做映射，不含 GSN/SACM 数据模型 | 不要声称"GSN/SACM 兼容" |
| 证据有效期与哈希 | in-toto / SLSA 一类供应链证明的元数据实践 | 仅本地证据元数据，无签名与供应链证明链 | 不要声称"SLSA 合规"或"供应链已证明" |
| decision_grade | 风险管理语言（ISO 31000、NIST SP 800-30 的风险讨论） | 自定义决策建议档位（S/A/B/C，理论最高 A、实现验证 S），不是风险评级 | 不要对外写成"安全评级"或"风险等级" |
| 策略测试、配置审计 | E1 级证据实践 | 只用于寻找反例或核对配置，不替代证明 | 不要说"测试通过即证明" |
| 安全架构评审产出 | ATAM、威胁建模等评审实践 | 产出可复盘的 case，而不是一次会议的记录 | 不要声称"通过了安全架构评审"（对外结论需组织授权） |
| 证据上限 L2 | Common Criteria（CC）EAL 等级体系 | 本仓库未做任何 CC 评估，L2 与 EAL 无对应关系 | 不要声称"达到 EALx"或"可认证" |
| 系统安全工程语汇 | NIST SP 800-160 | 只借用"安全工程生命周期"概念位置，未按该标准实施 | 不要声称"符合 NIST SP 800-160" |

映射的用法：在与外部团队沟通时借用标准词汇定位能力边界；对外材料一律以"本仓库未认证"开头，再说明"在模型 M 与假设 A 下的机器检查结果"。

## 七、定理包

- **定理包（theorem pack）**：一个 Lean 4 项目，把一组架构不变量的命题、证明、依赖组件的版本/开源标准/许可、配置前提与条目元数据放在同一份源码里；消费方式是 Lake 依赖 + `import`，验证方式是 `lake build` 与 `Audit.lean` 的公理审计。格式见 [theorem-pack-format.md](theorem-pack-format.md)。
- **条目（entry）**：`entries : List Entry` 中的一项，含 id、theoremName、layer、category、statement、status、confidence、evidenceSubject、assumptions、tcb、components、versions、configs、source、reviewedAt。
- **evidenceSubject（证据对象）**：`implementation` 或 `model`。`machineChecked` 必须是 `implementation`，`modelChecked` 必须是 `model`。它防止模型级证据被写成实现级结论（证据等级被凭空抬高一级）。
- **VersionConstraint（版本约束）**：`pin`（证明针对精确版本）、`range`（区间）、`gate`（机制自某版本起存在，只说明存在性）、`delta`（行为变更把结论拆成两条）。`gate` 不能当作性质已证。
- **Component / ConfigItem（组件与配置）**：组件记录 name/spec/upstream/version/commit/license；配置项记录 key/value/source/check/required。它们是定理前提，不是背景描述：`required` 的配置不满足时该引用作废。
- **引用串（citation string）**：`<pack-id>@<pack-version>#<entry-id>`。引用前核对版本、配置、假设与 TCB、证据对象、时效；规则见 [theorem-pack-guide.md](theorem-pack-guide.md) §2。

## 八、治理型保证

- **失败类（F1–F4）**：按"谁触发、以什么权限触发"划分的四类失败——F1 未授权侵入、F2 授权内滥用、F3 欺骗性授权（钓鱼 / 社工 / 账号接管）、F4 非预期行为（系统自身误判 / 级联 / 配置错误）。失败类决定结论上限：F2–F4 不得写"防住"，`proved` 只给有界命题。见 [governance-assurance.md](governance-assurance.md) §1。
- **损失控制链（loss-control chain）**：预防 / 准入 → 限损 → 发现 → 归因 → 处置 → 救济 → 改进 七环；每环需 owner、指标、时限、证据与状态，断环进 `deficit`。只有预防环不构成治理闭环。
- **治理型保证（governance assurance）**：证明型、对抗型之外的第三类主张——不证"不发生"，证"损失有界、可发现、可归因、可撤销、可救济"，并把不可证部分交给制度与接受。
- **制度信任根（institutional trust root）**：F2–F4 的信任根，四问为规则可执行、证据可采信、处置可落地、损失可承担；不能 Lean 证，只能记 `assurance_state` 与 `valid_until`。
- **治理型不变量**：效应有界（`effect_bounded`）、可逆（`reversible`）、可归因（`attributable`）、职责分离（`separation`）、意图绑定（`intent_bound`）等结构性质，可作 PO 候选，但只证结构，不证治理有效性。
