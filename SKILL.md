---
name: lean-security-architecture
description: "Use when a task asks for a security architecture review, a threat model, an architecture decision record, or Lean 4 proof obligations for a design. Output: a reviewable case with an explicit model, an assumption ledger, and a proof certificate; L2 model-level evidence only. 安全架构评审/方案选型/证明书/假设账本; not for code audit / penetration test / certification, compliance sign-off, or generic architecture advice."
license: MIT
metadata:
  version: "0.1.0"
  repository: https://github.com/buger-gif/lean-security-architecture
  keywords: "security architecture, lean4, threat model, architecture decision record, proof obligations, formal verification, 安全架构评审, 方案选型, 证明书, 假设账本"
---

# Lean Security Architecture

把安全架构决策做成可检查、可复审的 **case**：显式模型 + Lean 检查 + 假设账本 + 决策记录。

**等级上限 L2。** 模型未与代码绑定（无 refinement / DRT），L3 一律 out of scope。

**Non-goals。** 本 skill 不：证明系统安全；覆盖读语义、返回内容、错误码、存在性、时序与大小侧信道（Contract v1.1 边界）；覆盖内核 0day、供应链、配置漂移、人的操作；构成认证、审计意见、合规或法律结论；无担保。

允许表述："在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n；结论 B（条件性）。"
禁止表述："已证明安全""系统安全""可认证""数学证明系统安全"。

## 使用原则（AI-native）

本流程是**默认建议，不是强制流水线**；AI 有能力按上下文判断详略。

- **先判断再执行**：先回答"这个决策可逆吗、风险多大、证据够不够"，再决定 light 还是 full、五线跑几条、门禁走到哪。
- **自行缩放**：Type2 可逆、影响面局部 → light（2 文件）即可；需要对抗验证、跨信任边界、要对外声称"已证明/可上线"时再升级 full、补齐五线与证明书。裁剪在 `deficit`/review 留一句理由即可，不为走流程而走流程。
- **强校验只服务于对外的安全声称**：`check.sh`/`check_case` 管的是"别把证据说大"，不是"必须写多少文档"。产物清单是下限不是上限；探索、推理、草稿、内部讨论不受本流程约束。
- **硬底线只针对声称**：不得把未证内容写成"已证明安全"或"可上线"；A 级要有证据与独立性；`refuted` 不得写成可上线；结论等级必须与证据匹配。除此之外，表达与详略由 AI 判断。

## 30 秒上手

| 步骤 | 命令 | 产出 |
|---|---|---|
| 安装（DSH 示例；其他宿主见 [README](README.md)） | `git clone https://github.com/buger-gif/lean-security-architecture.git && mkdir -p ~/.dsh/skills && cp -R lean-security-architecture ~/.dsh/skills/` | skill 目录，`SKILL.md` 在根 |
| 建 case（完整） | `python3 scripts/new_case.py --id tenant-isolation --title "租户隔离对象存储" --owner architecture --out ./cases` | `cases/tenant-isolation/`，18 文件 |
| 建 case（轻量，仅 Type2） | `python3 scripts/new_case.py --id <id> --title "<标题>" --owner <角色> --out ./cases --light` | `cases/<id>/`，2 文件（`meta.json` + `decision.md`；`meta.light=true`、`reversibility=type2`、`lean_proof=null`） |
| 校验 | `./scripts/check.sh --case cases/<id>`；轻量 case 加 `--no-lean` | 契约报告；成功退出码 0 |
| 加 Lean（可选，仅创建时） | 建 case 时加 `--lean`，再 `cd cases/<id>/lean && lake build`；已存在的 case 不能靠重跑加 `--lean` | 22 文件，`Proof.lean` 可编译 |

没装 Lean？用 `./scripts/check.sh --case <dir> --no-lean` 只做结构校验。没有可复用机器检查定理支撑时结论最高 C，不得写 A；轻量 case（Type2）若引用仓库已有 Lean 定理/证据可 B（仍不得 `proved`、不得 A）。

## 适用 / 不适用

| 适用 | 不适用 |
|---|---|
| 安全架构评审，要可复审的决策记录 | 代码审计、SAST/DAST、漏洞扫描 |
| 方案选型，由威胁模型与证据定夺 | 渗透测试、红队演练 |
| 需要机器检查的不变量（租户隔离、默认拒绝、完全中介） | 认证、合规 attestation、审计意见 |
| 已有设计补假设账本与残余风险 | 纯实现编码、bug 修复 |
| 事件倒推改设计（先反驳） | 性能/容量调优 |

**什么时候不要用 Lean**：不存在"任意执行序列上都成立、测试覆盖不了"的不变量时。走 Type2 轻量路径（`--light`，2 文件契约），不建模；结论 C 是常态（有可复用定理/证据可 B），不得 A、不得 `proved`。

## 输入最低集

1. 决策问题：一句话，含"在什么约束下选什么"。
2. 范围：系统/团队/数据 in scope，明确 out of scope。
3. 硬约束：可验证、不可协商（安全、合规、成本、时间）。
4. 决策 owner 与签字人：谁接受残余风险。
5. 可逆性：Type1（不可逆 / 高切换成本）或 Type2（可逆 / 低切换成本；仅 Type2 可用轻量模式）。
6. 现有证据：配置、日志、测试、审计、历史事故。

缺 1/3/4 任意项**停下先问**；缺 2/5/6 可边做边补，但在 `decision-brief.md` 标 `pending`。

## 产物与 case 契约

`scripts/new_case.py` 有两种契约。**完整契约**默认生成 18 文件，`--lean` 追加 4（共 22）：

```text
cases/<case-id>/
├── meta.json                 # schema_version/case_id/title/owner/created_at/updated_at/
│                             # type/reversibility/entry/route/lane_mode/claim_status/
│                             # decision/decision_grade/artifacts/lean_proof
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
├── decision.md               # 一页决策卡
└── lean/                     # 仅 --lean
    ├── lakefile.toml
    ├── lean-toolchain
    ├── Contract.lean
    └── Proof.lean
```

**轻量契约**（`--light`，仅 Type2）：只生成 `meta.json` + `decision.md` 两个文件，不要求 `lanes/`、证明书与 Lean；`decision.md` 固定六个二级标题（`## 1 决策问题与范围` … `## 6 复审触发`，`## 2` 必须含 O0 与至少 3 个机制不同选项，`## 5` 含 `claim_status`/`decision`/`deficit` 三维）；等级上限 B（需可复用定理/证据），C 是常态，不得 A、不得 `proved`。

`meta.json` 必须记录 `lane_mode`（`solo|team|independent`）与三维度 `claim_status`、`decision`、`deficit`，以及决策建议档位 `decision_grade`；轻量 case 另有 `light=true`。

## 工作流 W0–W5 与门禁 G0–G4

入口 I1–I5（新设计/既有评审/事件驱动/选型/合规取证），路由 R1–R5 把入口映射到阶段序列。

| 阶段 | 一句话 | 产物 | 门禁 |
|---|---|---|---|
| W0 入口分诊 | 这是什么决策，值不值得形式化？ | `decision-brief.md` | G0：问题、硬约束、owner、kill criteria、可逆性、范围 |
| W1 方案发散 | 有哪些机制上真正不同的做法？ | `options/O0–O2`（O3 可选） | G1：≥3 个机制不同选项含基线 O0；kill criteria 可证伪 |
| W2 验证取证 | 每个选项在每条验证线上成立还是失败？ | `lanes/*.md`、`lean/Proof.lean` | G2：每选项 × 每线 pass/conditional/fail/inconclusive + 证据指针；缺证据 = inconclusive |
| W3 收敛比较 | 硬约束下哪个最优，为什么？ | `decision-matrix.md`、`tradeoff.md` | G3：淘汰原因、分数来源、权重敏感性、支配性、问题重述、翻转条件、例外台账 |
| W4 决策与证明 | 承诺什么，依赖什么，何时失效？ | `adr.md`、`proof-certificate.md`、`decision.md` | G4：结论卡、14 节齐全、等级匹配证据、图↔定理表、假设账本、公理审计、覆盖性、残余风险、非作者评审 |
| W5 变更复审 | 什么变化会让结论失效？ | `review.md` | 触发：证据过期、模型/假设变化、事故 |

五道门禁 G0–G4。门禁失败退回上一阶段，不得带病前进。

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
- `independent`：V1 与 V3 由非作者产出或复跑，A 级必需。

`solo` 模式下 `review.md` 必须写明哪些线是自检，不得写成独立验证。

## 结论三维度与 decision_grade

三维度分开写，不得合并成一个等级：

| 维度 | 取值 | 含义 |
|---|---|---|
| `claim_status` | proved / conditional / refuted / unknown | 证据对主张的结论 |
| `decision` | go / go-with-controls / pilot / no-go / defer | 现在做什么 |
| `deficit` | 缺口数组（gap/owner/due/closing_evidence） | 还缺什么 |

`decision_grade` 是决策建议档位，不是真值等级：

| 档 | 硬规则 | 允许表述 |
|---|---|---|
| A | proved；五项义务齐全；覆盖 100% 或未覆盖全 out-of-scope 有 owner/理由/到期；A 级假设 ≥E2 且至少一项非作者独立验证；评审非作者且披露 COI；无 open defeater | "在模型 M 与假设 A 下，P 已机器检查；有条件适用" |
| B | 模型内已证，但覆盖 <100%、或存在 E1/未验证假设、或评审独立性不足 | 只能写"在声明条件下通过检查"；不得写"已证明安全" |
| C | 模型不完整 / inconclusive / 无证明 / 证据缺失（≠ 已被反驳） | 仅"论证/预研/限时试点" |
| D | 存在反例，或关键假设被证据反驳 | 不得上线或批准 |

`refuted`（反驳）→ D；`unavailable`（没跑/不可得）→ 最多 C，不得判 D。禁止自评 A：作者不能给自己的 A 级结论签字。

## 真实示例：租户隔离

`examples/tenant-isolation/` 是跨租户对象存储隔离的完整可编译 case。

以下定理名来自 assets/lean，可复跑；不覆盖读返回内容/错误码/时序/侧信道。

| 定理 | 说明 | 边界 |
|---|---|---|
| `wellformed_step_authorized` | 良构迁移的每一步都带授权前提 | 模型良构性，不等于"完全中介"已证 |
| `step_iff_raw_authorized` | Step ⟺ RawStep ∧ Authorized | "无绕过"依赖模型对 Step 的定义 |
| `raw_unauthorized_possible` | 存在未授权原始操作 | 模型有区分力（非空虚） |
| `cross_tenant_write_impossible` | 任何可达迁移都不能跨租户写 | 只覆盖写；读在模型内无状态 |

诚实结论："在模型 M 与假设 A 下，跨租户写不可能；读隔离、返回内容、错误码、时序不在覆盖内。结论 B。"

Kubernetes 准入示例只做链接：见 [references/examples.md](references/examples.md)；覆盖 6/18 条逃逸向量，清单在 `assets/vectors/k8s-escape.yaml`。

## 文件导航与默认读法

| 按需加载 | 文件 |
|---|---|
| W0–W5、I1–I5、R1–R5、门禁、停止规则 | [references/workflows.md](references/workflows.md) |
| V1–V5 验证线、独立性、合并与仲裁 | [references/lanes.md](references/lanes.md) |
| 建模、五项义务、证据等级、模型边界 | [references/method.md](references/method.md) |
| 14 节证明书模板 | [references/certificate-template.md](references/certificate-template.md) |
| 评审清单 | [references/review-checklist.md](references/review-checklist.md) |
| 决策矩阵模板 | [references/decision-matrix-template.md](references/decision-matrix-template.md) |
| 业务轨道（EB0–EB3，非安全证明） | [references/business-constraints.md](references/business-constraints.md) |
| Lean 建模模式 | [references/lean-patterns.md](references/lean-patterns.md) |
| 示例 A–D 细节 | [references/examples.md](references/examples.md) |
| 术语表与标准映射 | [references/glossary.md](references/glossary.md) |
| meta.json 字段 | [references/meta-schema.md](references/meta-schema.md) |
| Lean 模型边界与用法 | [assets/lean/README.md](assets/lean/README.md) |

默认先读 [references/workflows.md](references/workflows.md) 的 **W4 决策与证明** 一节（加 G0–G4 门禁），不要全读。Type2 轻量决策只需看 [workflows.md](references/workflows.md) §4 与 [examples.md](references/examples.md) 示例 D；Type1 再按需打开 `method.md` 的五项义务，写证明书时才看 `certificate-template.md`。

## 局限与演进

- 上限 L2；代码绑定、refinement/DRT、trace 非干扰、代码级非干扰均 out of scope。
- 标准映射只做定位：不是 GSN/SACM 合规、不是 ISO 42010 / ISO/IEC 15026-2 符合性、不是 NIST 800-160 对齐、不是 CC 评估。
- 模型是否贴切、假设是否真实、评审是否诚实，责任在人。
- 路线图与已知缺口见 [CHANGELOG.md](CHANGELOG.md) 的 Unreleased 一节，以及 [README.md](README.md) 的 Model boundary and non-goals。
