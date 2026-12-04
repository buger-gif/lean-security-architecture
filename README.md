# Lean 安全架构

[![CI](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml/badge.svg)](https://github.com/buger-gif/lean-security-architecture/actions/workflows/ci.yml)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-compatible-4B5563)](SKILL.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Lean](https://img.shields.io/badge/Lean-4.36.0-5E5086)](assets/lean/lean-toolchain)

中文是默认版本，英文版见 [README.en.md](README.en.md)；[SKILL.md](SKILL.md) 是给 Agent 的入口。

**把一个安全架构决策做成可复盘的 case：显式模型、机器检查的 Lean 4 论证、假设账本、决策记录。**

[English](README.en.md) · [Skill 定义](SKILL.md) · [变更日志](CHANGELOG.md) · [宿主支持](docs/hosts.md)

## 诚实定位

- **证据上限 L2（模型级）。** Lean 模型没有与生产代码绑定：没有 refinement 证明，也没有差分随机测试（DRT）。L3 不在范围内。
- **不是认证、不是审计意见、不是合规结论。** 它不证明系统安全，只产出模型级证据，并如实写明假设与覆盖范围。
- **无担保。** 仓库提供的是方法和一个小规模可检查的模型；结论成立与否取决于模型是否忠实、假设是否为真。

本仓库会主张的句式只有一种：*在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n；决策建议等级为 B（有条件）。*

## 为什么需要它

安全架构评审常见四类失败，本仓库用具体产物逐一应对，而不是流程承诺。

| 常见失败 | 本仓库的做法 |
|---|---|
| 结论是一页 PPT："讨论过了，没问题" | case 文件里有 claim_status、decision、deficit（缺口）和证明书，结论可被证伪 |
| 口头的"不变量"（如"跨租户写不可能"）从未被检查，或只靠测试 | Lean 4 模型 + CI 编译 + 公理审计 + 非空虚 witness（见证） |
| 给了证明，但不写成立的前提 | 10 列假设账本：owner、证据等级、有效期、缺失后果 |
| 评审无法复现，也无法质疑 | case 记录选项、门禁、各验证线结论、证据指针和实际执行的命令 |

## 产出：一个 case 目录

生成出来的 case 是自包含目录（18 个文件，`--lean` 时 22 个）：

```text
cases/<case-id>/
├── meta.json                  # 机器可读：lane_mode、claim_status、decision、grade
├── decision-brief.md          # W0：问题、边界、硬约束、owner、kill criteria（放弃条件）
├── threat-model.md
├── assumptions.md             # 假设账本初始内容
├── decision-matrix.md         # W3：先硬约束，再加权打分
├── tradeoff.md
├── adr.md                     # 架构决策记录
├── lanes/{logic,attack,evidence,ops,governance}.md
├── options/{O0-status-quo,O1-minimal,O2-target}/option-card.md
├── proof-certificate.md       # 固定 14 节，结论卡在最前
├── review.md
├── decision.md                # 一页决策卡
└── lean/                      # 仅 --lean
    ├── lakefile.toml
    ├── lean-toolchain
    ├── Contract.lean
    └── Proof.lean
```

生成物是带占位符的模板；脚手架会替换 case id、标题、owner 和日期，case 校验器会拒绝残留的双花括号占位符。完整契约见 [SKILL.md](SKILL.md) 与 [references/meta-schema.md](references/meta-schema.md)。

## 安装

skill 就是根目录含 `SKILL.md` 的目录。安装等于把整个仓库复制进宿主 skills 目录；不要只复制 `SKILL.md`，因为 `references/`、`assets/`、`scripts/` 都是 skill 的一部分。

**维护者链接。** clone 与徽章链接指向 `github.com/buger-gif/lean-security-architecture`；fork 或镜像发布前，请把维护者账号替换到中英 README、`SKILL.md`、`CHANGELOG.md`、`CITATION.cff`、`.claude-plugin/marketplace.json`、`.github/CODEOWNERS` 与 issue 模板；门禁见 [docs/release-checklist.md](docs/release-checklist.md)。

| 宿主 | 用户级目录 | 项目级目录 | 状态 |
|---|---|---|---|
| DeepSeek Harness（DSH） | `~/.dsh/skills/` | `.dsh/skills/` | Verified（已端到端验证） |
| Claude Code | `~/.claude/skills/` | `.claude/skills/` | Expected to work（预期可用，未端到端验证） |
| Codex | 你所安装版本的 skills 目录，或在 `AGENTS.md` 中引用本 `SKILL.md` | 同左 | Expected to work |
| Cursor | `.cursor/skills/`（宿主支持时），否则把 `SKILL.md` 加入 `.cursor/rules` | 同左 | Expected to work |
| Gemini CLI | 你所安装版本的 skills 目录，或在 `GEMINI.md` 中引用 | 同左 | Expected to work |
| Copilot / OpenCode / 其他 Agent | 无原生 skill 加载：在 Agent 指令文件（如 `AGENTS.md`）加一行指向 `SKILL.md` | 同左 | Generic（通用方式） |

状态含义：**Verified** = 本次发布准备中端到端跑过；**Expected to work** = 遵循同样的目录 + `SKILL.md` 约定，但这里没有端到端测试；**Generic** = 无原生加载。细节与限制见 [docs/hosts.md](docs/hosts.md)。

用户级安装（以 DSH 为例，把目标目录换成你的宿主）：

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p ~/.dsh/skills
cp -R lean-security-architecture ~/.dsh/skills/
```

项目级安装（团队或流水线需要固定某个版本时推荐）：

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
mkdir -p .claude/skills
cp -R lean-security-architecture .claude/skills/
```

归档包安装（skill 目录里不带 git 历史）：

```bash
# 从 releases 页下载 lean-security-architecture-0.1.0.zip 与 SHA256SUMS 并校验
shasum -a 256 -c SHA256SUMS
mkdir -p ~/.dsh/skills
unzip -q lean-security-architecture-0.1.0.zip -d ~/.dsh/skills/
```

升级：按新版本重跑安装命令（先删旧目录，或让 `cp -R` 合并后删掉不再需要的旧文件），
并阅读 `CHANGELOG.md` 的破坏性变更；需要可复现时按项目锁定一个版本。
卸载：删除 skill 目录即可（`rm -rf ~/.dsh/skills/lean-security-architecture`），
不会在目录外安装任何东西。

如果是从 `git clone` 安装，可删除 skills 目录中的 `.git/` 以节省空间并避免把仓库内部
信息暴露给宿主。

部分宿主也支持第三方安装器（`npx skills add buger-gif/lean-security-architecture`）；该路径本仓库未验证。

验证安装：宿主把 `lean-security-architecture` 列为可用 skill，且该 skill 目录根下同时存在 `SKILL.md`、`references/`、`assets/`、`scripts/`。

## 前置条件

| 依赖 | 用途 | 缺失后果 |
|---|---|---|
| Python 3.9+（CI：3.9 跑 Ubuntu 22.04，3.12 跑 ubuntu-latest） | case 脚手架、契约检查、覆盖率 | 脚本无法运行，只能手工读模板 |
| Lean 4.36.0 + elan | 机器检查的模型（V1 验证线，L2 证据） | 用 `--no-lean`；结构仍被校验；无可复用定理时结论最高 C 级（引用已有机器检查定理可 B） |
| bash 3.2+ | `scripts/check.sh` | 逐个运行 Python 脚本 |
| git | 克隆、case 版本管理 | 改为下载压缩包 |

用 elan 安装 Lean（仓库在 `lean-toolchain` 中固定 `leanprover/lean4:v4.36.0`）：

```bash
curl -sSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
source "$HOME/.elan/env"
lean --version   # 4.36.0
```

首次 `lake build` 会下载固定版本的 toolchain，可能需要几分钟。本项目不依赖 mathlib。

## 快速开始（10 分钟）

```bash
git clone https://github.com/buger-gif/lean-security-architecture.git
cd lean-security-architecture

# 1) 可逆（Type2）决策默认：轻量 case（2 文件，不需要 Lean）
python3 scripts/new_case.py --id svc-mesh-pilot --title "Service mesh pilot" --owner architecture --out ./cases --light
./scripts/check.sh --case cases/svc-mesh-pilot --no-lean

# 2) 需要对抗验证时再升级完整契约（18 文件；加 Lean 为 22 文件）
python3 scripts/new_case.py --id tenant-isolation --title "Tenant-isolated object storage" --owner architecture --out ./cases
python3 scripts/new_case.py --id tenant-isolation-lean --title "Tenant-isolated object storage" --owner architecture --out ./cases --lean
(cd cases/tenant-isolation-lean/lean && lake build)
./scripts/check.sh --case cases/tenant-isolation

# 3) 仓库自检（不需要 Lean）
./scripts/check.sh --no-lean
```

从 light 升级到 full（只有 Type2 可逆决策默认 light）：

- 决策跨信任边界，或涉及租户隔离/密钥/数据出境，或需要"任意执行序列"不变量 → Type1，不得用 light；
- 需要对抗验证：反例尝试、非作者评审，或任何 A/B "已证明"声称；
- 评审者必须审五线或 14 节证明书。

预期行为：

- 第 1 步打印 `created .../cases/svc-mesh-pilot` 与 `files: 2`（`meta.json` + `decision.md`；`meta.light=true`、`reversibility=type2`、`lean_proof=null`），其校验检查轻量契约。light case 的 `claim_status` 只能是 `conditional`/`unknown`，`decision_grade` 最高 B（有可复用定理/证据支撑）或 C，不得 A。
- 第 2 步打印 `files: 18`，校验报告含文件清单、`meta.json` 字段与枚举、残留占位符、证明书 14 节标题。退出码 0 表示通过。
- 第 3 步校验 skill frontmatter、相对链接、模板与仓库结构；Lean 相关步骤跳过并给出安装提示。

没有 Lean 时：跳过 `lake build` 一行。case 仍可引用 `assets/lean/` 中已有的机器检查定理作为证据（允许 B）；没有任何可复用定理时最高 C。light case 同样遵守此上限。

## 工作流一览

六个阶段，五道门禁。门禁是评审检查点，不通过就退回上一阶段。

| 阶段 | 回答的问题 | 产物 | 门禁 |
|---|---|---|---|
| W0 入口 | 这是什么决策，值不值得形式化 | `decision-brief.md` | G0：问题、硬约束、owner、kill criteria、可逆性、范围 |
| W1 选项 | 哪些机制有实质差异 | 选项卡 O0–O3 | G1：至少 3 个机制不同的选项且含基线 O0；每个选项有可证伪的 kill criterion |
| W2 验证 | 各选项在哪些条件下成立或失败 | `lanes/*.md`、`lean/Proof.lean` | G2：每个选项 × 每条验证线给出 `pass`/`conditional`/`fail`/`inconclusive` 及证据指针；缺证据记 `inconclusive` |
| W3 收敛 | 在硬约束下哪个选项胜出，为什么 | `decision-matrix.md`、`tradeoff.md` | G3：淘汰原因、分数来源、权重敏感性、支配性检查、问题重述、翻转条件、例外台账 |
| W4 决策与证明 | 承诺什么，建立在哪些假设上 | `adr.md`、`proof-certificate.md`、`decision.md` | G4：结论卡、14 节齐全、等级与证据匹配、图↔定理对应表、假设账本、公理审计、覆盖性、残余风险、非作者评审 |
| W5 变更复审 | 什么会让结论失效 | `review.md` | 触发条件：证据过期、模型或假设变化、发生事件 |

W2 内部包含五条验证线：V1 逻辑（Lean）、V2 攻击（反例）、V3 证据（配置、遥测、第三方）、V4 交付、V5 治理。执行模式记录在 `meta.json` 的 `lane_mode`：`solo`/`team`/`independent`。单个 Agent 不等于五条独立并行验证线；模式必须如实记录，且 A 级要求非作者验证。

## 仓库结构

```text
lean-security-architecture/
├── SKILL.md                       # Agent 入口（frontmatter + 操作说明）
├── README.md / README.en.md
├── LICENSE                        # MIT
├── CHANGELOG.md / CONTRIBUTING.md / CODE_OF_CONDUCT.md / SECURITY.md / CITATION.cff
├── references/                    # 按需阅读，不要一次读完
├── assets/lean/                   # Contract.lean、BusinessRules.lean、Scenarios/、Audit.lean
├── assets/templates/case/         # case 模板（18 个文件，--lean 另加 lean/）
├── assets/vectors/                # k8s-escape.yaml：18 条逃逸向量，6 条建模
├── assets/schemas/                # meta.schema.json
├── scripts/                       # new_case.py、check_case.py、check.sh 及辅助脚本
├── examples/tenant-isolation/     # 完整 case，含可编译的 Lean 证明
├── tests/negative/                # cheat.lean、空证明、假定理
├── docs/hosts.md、docs/release-checklist.md
├── evals/description-queries.jsonl   # 用于评估 skill description 的触发/不触发查询
└── .github/workflows/ci.yml、release.yml
```

## 文档索引

只在任务需要时加载；路由表和默认阅读路径在 `SKILL.md`。

| 文档 | 内容 |
|---|---|
| [references/workflows.md](references/workflows.md) | W0–W5 细则、入口类型 I1–I5、路由 R1–R5、门禁 G0–G4、执行模式、停止规则 |
| [references/lanes.md](references/lanes.md) | 验证线 V1–V5、独立性等级、结论口径、合并与仲裁 |
| [references/method.md](references/method.md) | 建模、五项证明义务、证据等级、模型边界、何时不要用 Lean |
| [references/certificate-template.md](references/certificate-template.md) | 14 节证明书模板与结论卡 |
| [references/review-checklist.md](references/review-checklist.md) | 门禁与证明书的评审清单 |
| [references/decision-matrix-template.md](references/decision-matrix-template.md) | 先硬约束、后加权打分的决策矩阵 |
| [references/business-constraints.md](references/business-constraints.md) | 业务约束线（EB0–EB3）；不是安全证明 |
| [references/lean-patterns.md](references/lean-patterns.md) | 可复用的 Lean 建模模式 |
| [references/examples.md](references/examples.md) | 示例 A–D，含 Kubernetes admission 示例 |
| [references/glossary.md](references/glossary.md) | 术语表与标准概念映射（只做定位，不宣称合规） |
| [references/meta-schema.md](references/meta-schema.md) | `meta.json` 逐字段说明与 schema 指针 |
| [assets/lean/README.md](assets/lean/README.md) | Lean 模型边界、命名空间、构建与复制说明 |
| [docs/hosts.md](docs/hosts.md) | 宿主兼容矩阵与验证状态 |
| [docs/release-checklist.md](docs/release-checklist.md) | 发布前检查项 |

## 示例

### tenant-isolation（可编译）

一个跨租户对象存储设计，带可编译的 Lean 证明，以及如实写明边界的证明书。

```bash
(cd examples/tenant-isolation/lean && lake build)
./scripts/check.sh --case examples/tenant-isolation
```

证明书结论为 B：模型内跨租户写不可能，但读隔离、读返回内容、错误码和时序不在覆盖范围内。证明书引用的定理名存在于 `assets/lean`。

### Kubernetes admission（已测量覆盖）

纯文档 case 在 `examples/k8s-admission/`（18 文件，无独立 Lean 工程）。模型在 `assets/lean/Scenarios/K8sAdmission.lean`；逃逸向量清单在 `assets/vectors/k8s-escape.yaml`（18 条，6 条已建模，其余登记为 out-of-scope 并写明原因）。

```bash
python3 scripts/check_case.py --case examples/k8s-admission
python3 scripts/coverage.py --check                        # 校验 meta.coverage 与清单一致
python3 scripts/coverage.py --case examples/k8s-admission  # 打印 6/18 与清单 SHA-256
```

覆盖率为 6/18。不要把这个数字读成"策略 33% 安全"：它的意思是 18 条清单里有 6 条有模型级论证，其余 12 条没有机器检查的论证。tenant-isolation 示例不声称已测量覆盖（0/0，永不渲染为 100%）。

## 模型边界与非目标

- **等级。** 证据为 L2：Lean 模型已检查，但没有证明模型与实现等价。L3（refinement、代码提取、DRT）不在范围内。
- **不覆盖。** 读语义、读返回内容、错误码、存在性、时序与大小侧信道；内核 0-day；供应链；配置漂移；人的操作。
- **不是证书。** 不构成安全认证、审计意见、合规结论或法律意见。无任何担保。
- **人的责任。** 模型是否忠实、假设是否为真、评审是否诚实，都不自动保证。工具只校验结构与证据指针，不校验证据本身的真假。
- **禁止表述。** 仓库及其产物不得写"已证明安全""系统安全""可认证""数学证明系统 X 安全"。允许："在模型 M 与假设 A 下，命题 P 已机器检查"。

## 版本与兼容性

- **版本 0.1.0**（见 [CHANGELOG.md](CHANGELOG.md)）。发布遵循语义化版本。case 契约——18 个文件清单、`meta.json` 字段、14 节证明书——是有版本的接口；1.0 之前破坏性变更升 minor 版本并写入 CHANGELOG。
- **Lean** 固定在 `assets/lean/lean-toolchain` 的 `leanprover/lean4:v4.36.0`；生成的 case 复制同一固定版本。
- **Python** 脚本只用标准库，目标 Python 3.9+；CI 分别在 Python 3.9（Ubuntu 22.04）与 3.12（ubuntu-latest）上运行。
- **平台：** CI 覆盖 Linux 与 macOS。Windows 未测试；Git Bash 加 Python、elan 预期可用但未验证。
- **宿主：** 见 [docs/hosts.md](docs/hosts.md)。"Expected to work" 不等于 "verified"。

## 参与贡献

先读 [CONTRIBUTING.md](CONTRIBUTING.md)。提交 PR 前跑 `./scripts/check.sh --no-lean`（有 Lean 时跑 `--full`）。示例与证明书只能引用 `assets/lean` 中真实存在的定理名，不得写入个人路径、内部主机名或超出 L2 的主张。安全问题见 [SECURITY.md](SECURITY.md)；参与行为受 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) 约束。

## 许可证

MIT，见 [LICENSE](LICENSE)。Copyright (c) 2026 lean-security-architecture contributors。

## 致谢

方法参考了以下工作，仅做概念映射；本项目未获得任何这些标准的认证：

- 完全中介与引用监控：Saltzer 与 Schroeder，*The Protection of Information in Computer Systems*（1975）。
- 非干扰（noninterference）：Goguen 与 Meseguer（1982）。
- 架构决策记录（ADR）：Nygard（2011）。
- 架构权衡分析：ATAM，Software Engineering Institute。
- 保证案例：Goal Structuring Notation（GSN）与 OMG SACM。
- 架构描述：ISO/IEC/IEEE 42010；保证案例概念：ISO/IEC 15026-2；系统安全工程：NIST SP 800-160；评估等级：Common Criteria（EAL）。
- Lean 4 与 elan：Lean FRO 与 Lean 社区。

Kubernetes、Cilium、Istio、OPA、Cedar、SPIRE 等产品名归各自所有者所有；出现于此不代表背书。
