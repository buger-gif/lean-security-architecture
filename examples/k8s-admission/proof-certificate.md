# k8s-admission · 证明书（Proof Certificate）

本证书是**纯文档 case**（`meta.lean_proof=false`，无 `lean/`）。模型属资产库 `assets/lean/Scenarios/K8sAdmission.lean`：这些定理针对 6 条已建模向量，不覆盖 12 条未建模向量，也不绑定本集群配置；**不是本 case 的证明入口**。结论等级上限 B。

## 0. 结论卡（Conclusion Card）

| 项 | 值 |
|---|---|
| claim_status | `conditional`（仅“清单口径 + 模型边界内”：strict 准入拒绝 6 条 modeled 向量；12 条 unmodeled 未证） |
| decision | `go-with-controls` |
| deficit | 3 条未关闭：例外台账未建立（H-6）、12 条 unmodeled 承担控制证据仅 E0/E1（H-5）、无独立复核（I1） |
| decision_grade（决策建议档位，非真值等级） | `B`（覆盖 6/18、关键假设证据 ≤E1、无独立复核，不满足 A 级） |
| 覆盖 | `6/18`（33.3%，来源 `python3 scripts/coverage.py --case examples/k8s-admission`；清单 v0.1.0） |
| 未证 / 未建模 | k8s-007 至 k8s-018（12 条，全部 out_of_scope，承担控制见 `decision.md` 补偿控制表） |
| 关键前置条件 | P1 例外台账、P6 误拒/回滚演练、P7 手册与培训未满足（另 P2–P5 待证据） |
| 残余风险 | RR-1 准入链被绕过；RR-2 12 条承担控制证据不足；RR-4 策略误伤关键组件 |
| 下一步 | 2026-12-18 前完成 P1/P6（platform-security / sre-runtime）；2027-03-31 前承担控制证据升 E2（sre-runtime） |
| 本 case 证明入口 | 无 Lean 入口；资产库模型仅作 L1 参考，不构成本集群证明 |

**定理速览（≤5 条；均为资产库定理，非本 case 证明）**

| # | 定理（`SecurityArch.Scenarios.K8sAdmission`） | 对应 PO | 公理 | 不证明什么 |
|---|---|---|---|---|
| 1 | `strict_blocks_all_modeled_vectors` | PO-1 | 资产库侧审计（非本 case 复跑） | 不覆盖 12 条 unmodeled；不证明真实集群无绕过 |
| 2 | `strict_no_escape` | PO-1 | 同上 | 不证明策略引擎实现无误；不覆盖运行时/内核 |
| 3 | `strict_witness` | PO-1（非空虚） | 同上 | 不说明策略在真实集群不误伤业务 |
| 4 | `lax_admits_escape` | PO-1（区分） | 同上 | 不说明 strict 部署后真实请求被拒 |
| 5 | `policies_distinguishable` | PO-1 | 同上 | 不证明策略变更流程与豁免治理有效 |

> 速览只列决策相关定理；本 case 无 `lean/Proof.lean`，完整推导见资产库模块。定理名在仓库中真实存在（另有 `strict_not_enabled`、`strict_lax_disjoint` 两条未列入速览）。

## 1. 主张（Claim）

- 主张原文（一句话）：在 18 条清单 v0.1.0 的**模型边界内**，strict 准入策略拒绝 6 条 modeled 向量对应的 Pod 配置；12 条 unmodeled 向量不在模型内，由运行期/网络/供应链/身份承担控制兜底并逐条登记。
- 主张的作用域：生产 Kubernetes 集群的准入链（kube-apiserver + ValidatingAdmissionPolicy）与 18 条清单口径；不写“整个平台”，不写“系统安全”。
- 主张 **不** 包含：12 条 unmodeled 的“已消除”、运行时行为安全、镜像供应链完整性、内核 CVE、组织流程有效性、可用性、合规结论。
- 证明强度等级：`L1`（论证 + 资产库模型参考；本 case 无 Lean 证明入口）。
- 为什么该等级足以支撑本决策：本决策是“条件性采纳 + 补齐证据”的类型，需要的是可复跑的覆盖口径、明确的模型边界与可执行的前置条件；资产库模型提供了 6 条 modeled 的机器检查参考，其余主张全部显式登记为未证，因此以 `conditional` + B 收口是诚实的。

## 2. 前置条件（Preconditions，P1–P7）

| 编号 | 类别 | 前置条件 | Owner | 验证方式 | 缺失后果 | 是否已满足 |
|---|---|---|---|---|---|---|
| P1 | 组织 | 例外台账 + 双签审批 + 到期（≤90 天）清理责任 | platform-security | 台账模板 + 首轮审批样例 | HC1 不满足，不得上线 | 否（E0，deficit） |
| P2 | 平台 | 集群版本支持 ValidatingAdmissionPolicy；策略对象可 dry-run；准入链可用 | platform-security | 版本检查 + dry-run | 6 条 modeled 无强制点 | 否（待 E-4 验证） |
| P3 | 身份 | 例外申请者身份可审计；SA 令牌不默认挂载、audience/有效期受控 | identity-security | 令牌配置抽查 + 审计事件 | 豁免滥用无法归因 | 否（待 E-4/E-6） |
| P4 | 网络 | apiserver→准入组件连通性与证书；CNI 支持 NetworkPolicy | network-security | 连通性测试 + 网络策略演练 | fail-close 导致发布中断 | 否（待 E-4） |
| P5 | 数据 | 审计日志留存 ≥180 天、敏感字段脱敏 | platform-security | 留存检查 + 日志抽样 | 事后无法复盘 | 否（待 E-4） |
| P6 | 运维 | staging 误拒演练 + 回滚演练留记录 | sre-runtime | 演练记录 + 回滚单 | HC2 不满足，O2 降 pilot | 否（E0，deficit） |
| P7 | 人员 | 策略手册、例外流程、误报处理培训 | platform-security | 培训记录 + 手册评审 | 团队绕过流程 | 否（E0，deficit） |

> 七类缺一不得上线；未满足项同时进入 §12 与 `meta.json.deficit`。当前 7 项均未满足/待验证，因此只能 `go-with-controls`，不得写 `go`。

## 3. 方案设计图（Design Diagram）

### 3.1 组件

| ID | 组件 | 职责 | 信任边界 |
|---|---|---|---|
| C1 | kube-apiserver | PEP 执行点宿主；所有 Pod 创建/更新请求入口 | B0（TCB） |
| C2 | ValidatingAdmissionPolicy + Binding | PEP 决策（内置 PDP）：strict 拒绝 6 条 modeled 字段 | B0 |
| C3 | 准入 Webhook | 补充 PDP（既有策略/例外校验；不新增托管组件） | B0 |
| C4 | GitOps 策略源 | 策略对象唯一来源；受保护分支 | B4 |
| C5 | kubelet / CRI | 准入通过后创建容器 | B2 |
| C6 | 容器运行时与节点内核 | 容器执行与隔离 | B2 |
| C7 | 运行时不变量校验（审计 Job/规则） | 核对运行中 Pod 与节点基线，发现漂移并告警 | B2/B4 |
| C8 | NetworkPolicy / CNI | 网络隔离（k8s-012 等承担控制） | B3 |
| C9 | 镜像签名验证 | 镜像供应链承担控制（k8s-017） | B3 |
| C10 | 审计日志 + 例外台账 | 决策事件、台账变更与到期复核 | B4 |

### 3.2 信任边界

| ID | 内侧 | 外侧 | 跨越方式 | 控制点 |
|---|---|---|---|---|
| B1 | 平台控制面（C1/C2/C3） | 提交侧（T1/T2 的 Pod spec、控制器生成的 Pod） | API 提交 | C1 → C2/C3 |
| B2 | 集群控制面 | 节点运行时（C5/C6） | 调度后创建容器 | C5、C7 运行期核对 |
| B3 | 集群 | 镜像仓库/供应链与网络边界 | 拉取镜像、网络暴露 | C8、C9 |
| B4 | 平台 TCB | 例外/运维通道 | 策略与台账变更 | C4、C10 |

### 3.3 编号数据流

| 流 ID | 从 | 到 | 数据 | 是否跨越边界 | 控制点 |
|---|---|---|---|---|---|
| F1 | T1/T2 | C1 | Pod spec | 是（B1） | C1 |
| F2 | 控制器 | C1 | 控制器生成的 Pod spec | 是（B1） | C1 |
| F3 | C4 | C2 | 策略对象（strict 规则） | 是（B4） | C4 |
| F4 | C1 | C2/C3 | 准入请求（Pod 字段） | 否（TCB 内） | C2/C3 |
| F5 | C2/C3 | C1 | 拒绝/放行决策 | 否 | C2/C3 |
| F6 | C9 | C1 | 镜像签名校验结果 | 是（B3） | C9 |
| F7 | C1 | C5 | 准入通过后的 Pod 持久化/调度 | 是（B2） | C1 |
| F8 | C5 | C6 | 创建容器 | 否（节点内） | C5 |
| F9 | C7 | C5 | 运行态核对（securityContext/节点基线） | 是（B2） | C7 |
| F10 | C8 | C6 | 网络隔离策略 | 是（B3） | C8 |
| F11 | C2/C3 | C10 | 决策事件、台账变更 | 是（B4） | C10 |

### 3.4 图元素 ↔ 模型 ↔ 定理/PO ↔ 证据

| 图元素 | 模型元素 | 定理 / PO | 证据 |
|---|---|---|---|
| C1（PEP 执行点） | 未建模（执行点） | PO-4（fail-closed，open） | E-4（E0） |
| C2（PEP 决策/PDP） | `Admits Policy.strict p`、`Pod` 6 个 Bool | PO-1 / 资产库 `strict_blocks_all_modeled_vectors`、`strict_no_escape`（参考） | E-3（资产库 L1 参考）、E-4（集群侧 E0） |
| C3（补充准入） | 未建模 | PO-1 补充 / 非模型 | E-4（E0） |
| C4（策略源） | 未建模 | PO-3 / H-7 | E-5（E0） |
| C5（kubelet/CRI） | 未建模 | PO-4 | E-4（E0） |
| C6（运行时/内核） | 未建模 | PO-2（12 条承担层） | E-6/E-8 至 E-12（E0/E1） |
| C7（运行时不变量） | 未建模 | PO-2 | E-6（E0） |
| C8（NetworkPolicy） | 未建模 | PO-2（k8s-012） | E-6（E0） |
| C9（镜像签名） | 未建模 | PO-2（k8s-017） | E-6（E0） |
| C10（审计/台账） | 未建模 | PO-3 | E-5（E0） |
| B1 | 提交侧不可信输入 | PO-1（以 H-1 为前提） | E-4（E0） |
| B2 | 控制面/节点边界 | PO-1、PO-4 | E-4（E0） |
| B3 | 供应链/网络边界 | PO-2 | E-6（E0） |
| B4 | 例外/运维通道 | PO-3 | E-5（E0） |

> 该表是“图不是装饰”的证明：每个图元素要么落到模型/PO，要么登记为未建模；未建模项全部有承担控制或明确 out_of_scope。

## 4. 目标映射（Goal Mapping）

| 编号 | 目标 | 本方案如何支撑 | 由哪条 PO/证据支撑 | 未支撑部分 |
|---|---|---|---|---|
| G-1 | 6 条 modeled 声明式逃逸配置在生产被拒绝 | strict VAP 强制拒绝 + 审计事件 | PO-1 / 资产库定理参考 + E-3；集群侧待 E-4 | 策略引擎实现正确性未验证（E0） |
| G-2 | 12 条 unmodeled 逐条有承担控制与 Owner | 补偿控制表 + 假设账本 H-5 | PO-2 / E-6（E0） | 证证据等级不足，未消除 |
| G-3 | 例外/豁免可审计、有到期、无双签黑洞 | 台账 + 双签 + 到期告警 | PO-3 / E-5（E0） | 台账未建立（deficit） |
| G-4 | 失败语义 fail-closed，控制面故障不放行逃逸 Pod | `failurePolicy=Fail` + GitOps 锁定 + 故障演练 | PO-4 / E-4（E0） | 未演练（P6） |
| G-5 | 覆盖声明可复跑、口径不夸大 | `coverage.py --check` + 证书 §9 + out_of_scope | PO-5 / E-1、E-2（E2） | 无 |

## 5. 现行条件（Current State）

- 当前控制：无强制准入 PEP；6 条 modeled 配置仅能事后审计发现；12 条 unmodeled 无登记、无 Owner；豁免为手工评审、无台账（`threat-model.md` §5、`options/O0-status-quo/option-card.md`）。
- 当前缺口：HC1（无承担控制台账）、HC4（覆盖未测量）不满足；fail-closed 未验证；回滚未演练；无独立复核。
- 与目标方案的差距：缺策略对象强制执行、运行期不变量、台账、演练与证据采集（差距全部登记为 P1–P7 与 deficit）。
- 若维持 O0，最坏可接受后果：任一具备 Pod 提交权限的内部人员或受控工作负载可声明 `privileged`/`hostPID`/`hostPath` 并获得节点级能力；12 条 unmodeled 无盘点，事件发生时无法归因到具体承担层。

## 6. 模型与边界（Model and Boundary）

- 模型文件：资产库 `assets/lean/Scenarios/K8sAdmission.lean`（命名空间 `SecurityArch.Scenarios.K8sAdmission`）；**本 case 无 `lean/`，无本 case 证明入口**。
- 状态：`Pod` 为 6 个 `Bool` 字段（`privileged`、`hostIPC`、`hostPID`、`hostNetwork`、`hostPathRoot`、`runAsRoot`）；`EscapeVector` 为 6 个构造子；`Policy.strict | Policy.lax`；`Admits : Policy → Pod → Prop` 为静态谓词。
- 转移：本模型无多步状态机；`strict` 接纳当且仅当 6 个字段全 false，`lax` 全放行。资产库定理：`strict_no_escape`、`strict_not_enabled`、`strict_blocks_all_modeled_vectors`、`strict_witness`、`lax_admits_escape`、`policies_distinguishable`、`strict_lax_disjoint`。
- **不覆盖（必须逐项写）**：
  - 不覆盖读取返回内容（策略只判定 Pod 声明字段，不读取/证明返回体内容）
  - 不覆盖错误码信息量（拒绝原因文案可能泄露策略细节，需脱敏治理）
  - 不覆盖存在性/大小（name、资源配额、对象大小不参与判定）
  - 不覆盖时序与侧信道（准入延迟、拒绝先后顺序、缓存时序不在模型内）
  - 不覆盖资源耗尽与 DoS（含准入组件被打满）
  - 不覆盖组织流程与人员行为（例外审批、培训、值守不在模型内）
  - 不覆盖 12 条 unmodeled 向量、运行时逃逸、镜像供应链、内核 CVE、配置漂移
- 模型粒度与抽象理由：6 个布尔字段恰好是“准入层可判定的声明式逃逸配置”；把其余字段抽象掉不改变“这 6 条被拒绝”的结论，但会扩大未证范围，因此 12 条必须同时列入 out_of_scope 与承担控制表。
- 与真实系统的映射假设：`Pod.*` 对应真实 `securityContext`/Pod spec 字段（`privileged`、`hostIPC`、`hostPID`、`hostNetwork`、`hostPath` 挂载源、`runAsUser=0`/`runAsNonRoot=false`），登记为 H-3；策略版本与清单版本锁定为 H-4。

## 7. 假设账本（Assumption Ledger）

| ID | 假设 | 影响 PO | 等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| H-1（`A-ADMISSION-ENFORCED`） | 所有 Pod 创建/更新路径都经过准入链，无可绕过的静态 Pod/启动参数/聚合层/直写 etcd 路径 | PO-1, PO-3 | B（关键假设，因证据仅 E1 未达 A 级） | E1 | 自证 | 审计启动参数与准入插件链、静态 Pod 巡检；未采集（E0→E1 待补） | platform-security | PO-1 失效，结论降 unknown，触发 kill criteria | 2027-03-31 |
| H-2 | 准入失败语义 fail-closed，策略对象由 GitOps 锁定 | PO-4 | B（关键假设，因证据 E0 低于 B 级门槛，转 deficit） | E0 | 自证 | 配置审计 + 断网故障演练；未执行 | platform-security | 可创建逃逸 Pod，`decision_grade` 降 C | 2026-12-18 |
| H-3 | 6 个布尔字段与清单 6 条 modeled 一一映射，清单冻结在 v0.1.0 | PO-1 | A | E2 | 自证 | `modeled_by` 与 Lean 定义对照；`coverage.py` 可复跑 | platform-security | PO-1 与 §9 覆盖声明失效 | 2027-03-31 |
| H-4 | 清单版本与 SHA-256 锁定（v0.1.0 / `b9ed6e51…02ab4`） | PO-5 | A | E2 | 独立 | `coverage.py --case` 打印哈希并与证据链比对 | platform-security | 覆盖数字失效，按 §14 复审 | 2027-03-31 |
| H-5 | 12 条 unmodeled 的承担控制存在且 Owner 接受 | PO-2 | B（关键假设，因证据 E0 低于 B 级门槛，转 deficit） | E0 | 自证 | 逐条采集配置与测试证据（E-8 至 E-12）；未采集 | sre-runtime | `claim_status` 只能 unknown，`decision_grade` 降 C | 2027-03-31 |
| H-6 | 例外台账在上线前建立（Owner/到期/补偿控制/双签） | PO-3 | B（关键假设，因证据 E0 低于 B 级门槛，转 deficit） | E0 | 自证 | 台账模板 + 首轮审批样例；未建立 | platform-security | HC1 不满足，`decision` 打回 pilot | 2026-12-18 |
| H-7 | 策略与台账变更只经 GitOps 受保护分支，手工变更会被漂移检测告警并回滚 | PO-3 | B | E0 | 自证 | 漂移检测规则 + 告警演练；未执行 | sre-runtime | 例外可被静默扩大，RR-3 升级 | 2027-03-31 |
| H-8 | 本 case 结论仅作清单口径参考，不把资产库定理当作本集群证明 | PO-1, PO-5 | A | E2 | 自证 | 证书 §6/§8.7 与 `lanes/logic.md` 措辞一致性检查 | security-architecture-review | 结论越级，需撤回表述 | 2027-06-30 |

> 完整账本见 `assumptions.md`；本表只保留影响结论的假设，编号一致。等级 A 要求结论直接依赖且证据 ≥E2；H-3/H-4/H-8 达 A 级（E2），H-1（E1）、H-2/H-5/H-6（E0）因证据未达 A 级门槛按规则登记为 B 级，其中 H-1 达 B 级门槛、H-2/H-5/H-6 低于 B 级门槛并不支撑结论，转入 deficit 与 RR。

## 8. 证明义务（Proof Obligations）

| PO | 义务 | 形式化位置 | 状态 | 备注 |
|---|---|---|---|---|
| PO-1 | 清单口径内 strict 拒绝 6 条 modeled 向量 | 资产库 `strict_blocks_all_modeled_vectors`、`strict_no_escape`、`strict_not_enabled` | 模型内已证（资产库，参考） | 不是本 case 证明入口；不绑定本集群 |
| PO-2 | 12 条 unmodeled 逐条有承担控制、Owner、到期复审 | 模型外（无定理） | open / partial | 登记完成，证据 E0/E1；deficit 2 |
| PO-3 | 例外台账封闭，无到期未关闭条目 | 模型外（无定理） | open | 台账未建立；deficit 1 |
| PO-4 | fail-closed：控制面故障时不放行逃逸 Pod | 模型外（无定理） | open | 配置审计与故障演练未执行（P6/E-4） |
| PO-5 | 覆盖声明可复跑（6/18、版本、哈希） | 模型外（工具测量） | proved（可复跑） | E-1/E-2（E2） |

### 8.1 充分性（Sufficiency）

- 定理是否恰好覆盖 §1 的主张？部分覆盖：资产库定理覆盖“6 条 modeled 被 strict 拒绝”，与主张前半句一致；主张后半句（12 条承担控制）不在模型内，无定理，必须由 PO-2 与承担控制记录支撑。
- 是否存在“证了 A 但决策需要 B”的错位：**存在且已显式登记**——决策需要“清单口径有控制 + 未建模有兜底”，模型只证前者；后者由 H-5 与台账治理承担，因此结论为 `conditional` 而非 `proved`。

### 8.2 覆盖性（Coverage）

- 已建模向量：k8s-001 至 k8s-006（6 条）。
- 未建模向量及理由：k8s-007 至 k8s-018（12 条，理由见 `threat-model.md` §5 与 §9 表；由 sre-runtime、network-security、identity-security、supply-chain 承担）。
- 结论：覆盖**不充分**（6/18），因此 `claim_status=conditional`；这不是缺陷被隐藏，而是清单口径的公开边界。

### 8.3 可实现性（Feasibility）

- 模型中的每个约束在真实系统里由什么强制：6 条 modeled 字段由 C2 ValidatingAdmissionPolicy 强制拒绝；提交侧不可信输入由 C1 准入链拦截；例外由 C4/C10 台账治理；fail-closed 由配置与 P6 演练保证。
- 哪些约束只存在于模型、现实中无对应控制：12 条 unmodeled 的承担控制目前为**设计登记**而非已运行控制（E0/E1），属最大可实现性缺口；台账、运行期不变量与 fail-closed 演练同理。未补齐前不得升级结论。

### 8.4 无害性（Harmlessness）

- 拒绝路径是否会误伤合法租户：可能。平台关键组件（CNI、监控、日志）历史上可能需要宿主访问；缓解为 staging 误拒演练 + 台账化命名空间例外 + 回滚到 `Warn`。当前演练未完成（E0），因此无害性未证明。
- 失败模式（fail-open / fail-close）与业务影响：本方案要求 fail-closed（H-2）；fail-closed 在准入组件故障时会阻塞发布，属可用性代价，需 P4 高可用与回滚；未演练即不可声称可用。
- 新增控制是否引入新的单点/越权面：C2/C3 成为发布路径单点（已列 P4/RR-4）；台账审批人拥有豁免权（RR-3）；GitOps 受保护分支成为 TCB 一部分（H-7）。

### 8.5 非空虚（Non-vacuity）

- 是否存在可达的“允许”状态：模型内由 `strict_witness` 提供（资产库）；本集群侧需 staging 验证合法 Pod 可被接纳，当前未执行。
- 是否存在可达的“拒绝”状态：模型内 6 条 modeled 拒绝由 `strict_blocks_all_modeled_vectors` 证明（资产库）；集群侧注入测试未执行（E0）。
- 若定理对“全部拒绝”也成立：`strict_witness` 已排除该空洞（资产库模型内）；但本 case 的“策略是否误伤全部业务”仍需 P6 演练回答，不能由模型推出。

### 8.6 公理审计

```bash
# 本 case 无 lean/，不运行本 case 的 Lean 构建；以下为资产库侧命令，仅作资产库证据
cd assets/lean && lake build
```

- 允许公理：`propext`、`Classical.choice`、`Quot.sound`（仅此三类，资产库白名单）。
- 实际输出摘要：本 case **未执行**资产库构建与审计（不作为本 case 证据）；资产库 README 声明白名单，需由资产库自身 CI 保证。
- 结果：不适用于本 case；不得把资产库审计结果写成本 case 的“已证明”。
- `sorry` 扫描：本 case 无 `.lean` 文件，无需扫描；不声称有机器检查。

### 8.7 证明入口

- 评审入口：本 case **无** `lean/Proof.lean`；资产库入口为 `assets/lean/Scenarios/K8sAdmission.lean`（资产库证明入口，非本 case）。
- 每条定理的 `#check` / `#print axioms`：未在本 case 执行；不做本 case 结论依据。V1 逻辑线结论为 inconclusive（见 `lanes/logic.md`）。

## 9. 覆盖性论证（Coverage Argument）

- 向量文件：`assets/vectors/k8s-escape.yaml`
- 版本：`0.1.0`（从文件读，不手写）
- 文件哈希（SHA-256）：`b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4`（由 `python3 scripts/coverage.py --case examples/k8s-admission` 输出）
- 分子 / 分母：`6` / `18`
- 百分比：`33.3%`
- out-of-scope 清单：

| 向量 ID | 原因 | 承担层 |
|---|---|---|
| k8s-007 capabilities | 集合语义与默认值依赖运行时 | 运行期能力审计 + PSS（sre-runtime） |
| k8s-008 allowPrivilegeEscalation | 取决于镜像 setuid/文件能力 | 镜像扫描 + 运行期检测（supply-chain/sre-runtime） |
| k8s-009 seccompProfile | 过滤效果取决于 syscall 集合与运行时 | 运行时默认 seccomp + 观测（sre-runtime） |
| k8s-010 appArmorProfile | 依赖节点 profile 加载状态 | 节点 profile 巡检（sre-runtime） |
| k8s-011 sysctls | 效果依赖内核版本与节点配置 | 节点基线巡检（sre-runtime） |
| k8s-012 hostPort | 网络暴露面，依赖 CNI/防火墙 | NetworkPolicy（network-security） |
| k8s-013 mountPropagation | 传播语义依赖挂载源与运行时 | 运行期挂载审计（sre-runtime） |
| k8s-014 procMount | /proc 掩码由 kubelet/运行时实现 | 运行时默认掩码核验（sre-runtime） |
| k8s-015 ephemeralContainers | 准入之后经 resize/调试容器引入 | RBAC 收紧 + 审计告警（identity-security） |
| k8s-016 serviceAccountToken | 身份凭据泄露而非容器逃逸 | 默认不挂载 + audience/有效期（identity-security） |
| k8s-017 imageSupplyChain | 无法在准入层证明镜像内容 | 镜像签名验证 + 扫描（supply-chain） |
| k8s-018 hostUsers | 依赖内核/运行时用户命名空间支持 | 节点支持核验（sre-runtime） |

- 口径说明：`conditional` 仅指“清单 v0.1.0 口径 + 模型边界内，strict 拒绝 6 条 modeled”；覆盖 6/18 不构成系统整体安全覆盖率，也不等于 100%。12 条未建模已进 out_of_scope 与承担控制表，不在“已解决”之列。

## 10. 反例尝试（Counterexample Attempts）

| ID | 构造 | 预期 | 实际 | 结论 |
|---|---|---|---|---|
| EX-1 | 6 个 modeled 字段全 false，但 `capabilities: SYS_ADMIN` + 镜像 setuid | 若模型覆盖全部逃逸应被拒；否则应放行 | strict 准入放行（模型外） | **模型外**；k8s-007/008 承担控制，不构成主定理反例 |
| EX-2 | 准入 `failurePolicy=Ignore`（fail-open）+ 注入 `privileged` Pod | fail-closed 应拒绝；fail-open 会创建 | 配置未采集、未演练（E0） | **无法判定**；若成立则降 C（PO-4） |
| EX-3 | 命名空间标签 `pod-security.kubernetes.io/enforce=privileged` 或豁免名单旁路 | 应有台账与双签收敛 | 豁免仍手工评审、无台账（E0） | **发现结构性旁路风险**（RR-3）；HC1 要求台账化 |
| EX-4 | kubelet 静态 Pod / 启动参数关闭准入插件绕过 apiserver | 若 H-1 成立应被巡检发现 | 未采集（E0） | **无法判定**；属 TCB 假设，失效即暂停上线（RR-1） |
| EX-5 | 镜像标签替换 / 未受签名策略覆盖的仓库 | 若签名覆盖全量则应被拒 | 覆盖范围未知（E0） | **无法判定**；k8s-017 承担控制（RR-6） |

> 完整记录见 `lanes/attack.md` §2；失败尝试同样保留。未发现能推翻资产库主定理的反例（EX-1 属模型边界外），但发现 2 个未验证的降级条件（EX-2/EX-3）。

## 11. 证据（Evidence）

| ID | 支撑 | 等级 | 采集方式 | 位置 |
|---|---|---|---|---|
| E-1 | H-3 / H-4 / PO-5 | E2 | `python3 scripts/coverage.py --case examples/k8s-admission`（6/18、版本、哈希） | `lanes/evidence.md` §2 |
| E-2 | H-3 / H-4 / PO-5 | E2 | `python3 scripts/coverage.py --check`（exit 0） | `lanes/evidence.md` §2 |
| E-3 | PO-1 参考 | L1 参考 | 审阅资产库 `assets/lean/Scenarios/K8sAdmission.lean`（6 构造子 / 7 定理） | 资产库路径 |
| E-4 | H-1 / H-2 / PO-1 / PO-4 | E0 | 计划：准入链配置审计 + 静态 Pod 巡检 + fail-closed 演练 | 待补（`lanes/evidence.md`） |
| E-5 | H-6 / PO-3 | E0 | 计划：例外台账 + 首轮双签审批样例 | 待补（`lanes/governance.md` §3） |
| E-6 | H-5 / PO-2 | E0 | 计划：12 条承担控制逐条盘点（E-8 至 E-12） | 待补（`lanes/evidence.md`） |
| E-7 | H-8 / 表述 | E0 | 计划：非作者复核签署 + 四方一致核对 | 待补（`review.md`） |

- 证据与决策等级匹配检查：A 级要求关键假设 ≥E2；当前 H-1/H-2/H-5/H-6 均为 E0/E1，故最高只能 B（现状满足 B 的门槛，但不满足 A）。

## 12. 残余风险（Residual Risk）

| ID | 风险 | 可能性 | 影响 | 现有缓解 | Owner | 复审日期 |
|---|---|---|---|---|---|---|
| RR-1 | 准入链被绕过（静态 Pod、启动参数、直写 etcd、聚合层） | 中 | 高 | H-1 巡检与审计告警；失效触发 kill criteria | platform-security | 2027-03-31 |
| RR-2 | 12 条 unmodeled 承担控制证据停在 E0/E1，实际风险高于声明 | 高 | 高 | 台账登记 Owner；逐条升 E2（E-8 至 E-12）；保持 conditional | sre-runtime | 2027-03-31 |
| RR-3 | 例外台账腐化、过期例外堆积或豁免被滥用 | 中 | 中 | 双签 + ≤90 天到期 + 季度复核 + 漂移检测 | platform-security | 2027-03-31 |
| RR-4 | strict 策略误伤平台关键组件（可用性） | 中 | 中 | staging 误拒演练 + 命名空间例外 + 回滚到 Warn | sre-runtime | 2026-12-18 |
| RR-5 | 清单/模型版本漂移（v0.1.0 冻结失效） | 低 | 中 | `coverage.py` CI 校验 + 哈希引用 + §14 复审 | platform-security | 2027-03-31 |
| RR-6 | 镜像签名验证覆盖不全（部分镜像/仓库未覆盖） | 中 | 高 | 覆盖清单 + 扫描记录升 E2；未覆盖部分阻断发布 | supply-chain | 2027-03-31 |

## 13. 结论（Conclusion）

- `claim_status`：`conditional` —— 仅“清单 v0.1.0 口径 + 模型边界内，strict 准入拒绝 6 条 modeled”成立；12 条 unmodeled 由承担控制兜底但未证。
- `decision`：`go-with-controls` —— 采用 O2，但以 P1/P6/P7 在 2026-12-18 前完成为生效条件；否则降 pilot。
- `deficit`：3 条未关闭 —— 例外台账未建立（H-6）、12 条 unmodeled 承担控制证据仅 E0/E1（H-5）、无独立复核（I1）；逐条见 `meta.json` 的 `deficit` 与 §12。
- `decision_grade`：`B`（决策建议档位，非真值等级）—— 覆盖 6/18、关键假设证据 ≤E1（H-1/E1；H-2/H-5/H-6/E0 且低于 B 级门槛）、无独立复核（I1），缺一项以上即不能更高。
- 覆盖：`6/18`
- 未证 / 未建模：k8s-007 至 k8s-018（12 条，全部 out_of_scope；承担控制见 `decision.md`）
- 关键前置条件：P1 例外台账、P6 误拒/回滚演练、P7 手册培训（另 P2–P5 待证据）
- 残余风险：RR-1、RR-2、RR-4（高/中，Owner 与复审日期见 §12）
- 下一步：2026-12-18 前完成 P1/P6/P7；2027-03-31 前承担控制证据升 E2；2027-06-30 前独立复核
- **声明**：本结论仅覆盖 §6 模型边界内；不构成“系统安全”“已证明安全”“合规达标”的结论。6/18 是该清单口径，不是系统整体安全覆盖率。

## 14. 复审条件（Revisit Conditions）

- 定期复审：2027-03-31（首次季度复审）；决策有效期至 2027-06-30 或首次审计后（以先到者为准）。
- 触发条件（任一满足即复审）：
  - 向量清单版本或 SHA-256 变化（v0.1.0 冻结失效）
  - 资产库 `K8sAdmission` 模型或语义变更（新增 modeled 向量/定理移除）
  - 前置条件失效（P1/P6/P7 未按期完成，或 P2–P5 验证失败）
  - 假设 H-1/H-2/H-5/H-6 证据过期或被反证
  - 生产环境出现新的容器逃逸事件或绕过准入链的证据
  - 例外台账到期未关闭数 >0 或单条过期 >30 天
- 复审动作：重跑 `coverage.py --check` 与 `check_case.py --case examples/k8s-admission`；若资产库变更，另行重跑资产库构建与公理审计（资产库证据，不计入本 case）；更新本证书、`meta.json`、`decision.md` 与 `lanes/governance.md` 四方一致。
