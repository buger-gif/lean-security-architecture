# k8s-admission · 证明书（Proof Certificate）

## 0. 结论卡（Conclusion Card）

| 维度 | 取值 |
|---|---|
| claim_status | `conditional`（6 条已建模被拒；12 条未建模未证） |
| decision | `go-with-controls`（有条件采纳） |
| decision_grade | `A`（理论最高档；未实机验证，覆盖 6/18，不满足 S 档） |
| deficit | 三项：例外台账未建（P1/H-6）、承担控制证据不足（H-5）、无独立评审（自证 I1） |
| 覆盖 | `6/18` = 33.3%（coverage.py 可复跑；清单 v0.1.0、哈希 b9ed6e51…02ab4） |
| 评审 / 有效期 | 自证（I1）、COI 已披露、无独立评审（E-7 待签）；A 档不设独立评审门槛；有效期 2027-06-30 |
| 下一步 | 三项前置（P1/P6/P7）2026-12-18 前补齐；承担控制（H-5）2027-03-31 前升级 |

**定理速览（4 条；资产库模型仅作参考，非本 case 证明入口）**

| # | 定理 | 证明什么（人话） | 不证明什么 | 公理 |
|---|---|---|---|---|
| 1 | `strict_blocks_all_modeled_vectors` | strict 拒全部 6 条已建模向量 | 12 条未建模、真实集群无绕过、引擎实现 | 资产库白名单 |
| 2 | `strict_no_escape` | strict 下无已建模逃逸被接纳 | 同上；模型外攻击面 | 资产库白名单 |
| 3 | `strict_witness` | 存在被接纳的合法 Pod（非空虚） | 真实业务不被误伤 | 资产库白名单 |
| 4 | `lax_admits_escape` | lax 会接纳逃逸，两策略可区分 | strict 已在本集群部署 | 资产库白名单 |

### 0.3 负信息带（NIL，6 类；明细锚点见下表）

| 类别 | 计数 | 最需知道的一条（Owner / due） | 锚点 |
|---|---|---|---|
| 证明义务未完成（PO 未证） | 3 | 3 项义务未完成（sre-runtime / 2027-03-31） | §8.0、§8.1–8.5 |
| 模型外未覆盖 | 12 | 12 条未建模，11 条仅文档级证据（sre-runtime / 2027-03-31） | §9 |
| 覆盖未测量 | 1 | 未测量（清单 6/18 已建模） | §9 |
| 假设未达门槛 | 4 | 4 条仅文档级证据（H-2/H-5/H-6/H-7 为 E0），未达 S 档 | §7 |
| 前置条件缺口 | 7 | 7 项前置均未满足；首要为例外台账未建（platform-security / 2026-12-18） | §2、§12 |
| 反例 / 高残余风险 | 7 | 4 条反例未判定（EX-2/3/4/5）＋3 项高影响残余风险（RR-1/2/6） | §10、§12 |

## 1. 主张（Claim）

- 主张原文（一句话）：在 18 条清单 v0.1.0 的**模型边界内**，strict 准入策略拒绝 6 条 modeled 向量对应的 Pod 配置；12 条 unmodeled 向量不在模型内，由运行期/网络/供应链/身份承担控制兜底并逐条登记。
- 主张的作用域：生产 Kubernetes 集群的准入链（kube-apiserver + ValidatingAdmissionPolicy）与 18 条清单口径；不写“整个平台”，不写“系统安全”。
- 主张 **不** 包含：12 条 unmodeled 的“已消除”、运行时行为安全、镜像供应链完整性、内核 CVE、组织流程有效性、可用性、合规结论。
- 证明强度等级：`L1`（论证 + 资产库模型参考；本 case 无 Lean 证明入口，不绑定本集群配置）。
- 为什么该等级足以支撑本决策：本决策是“条件性采纳 + 补齐证据”的类型，需要的是可复跑的覆盖口径、明确的模型边界与可执行的前置条件；资产库模型提供 6 条 modeled 的机器检查参考，其余主张全部显式登记为未证，因此以 `conditional` + A 档（理论最高档，未实机验证）收口是诚实的；S 档（实际验证通过）要求的覆盖 100%、关键假设 ≥E2 且 I≥I2、非作者评审与实现级验证均未满足。

## 2. 前置条件（Preconditions，P1–P7）

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P1 组织治理 | 谁批策略、谁批例外 | 豁免为手工评审、无台账（E0，deficit ①） | 例外台账 + 双签审批 + ≤90 天到期清理 | 台账模板 + 首轮审批样例 | HC1 不满足，不得上线 | 建台账并留首轮样例，2026-12-18 | platform-security |
| P2 平台版本 | 准入/策略引擎版本与开关 | 未验证（待 E-4） | 集群支持 ValidatingAdmissionPolicy，策略对象可 dry-run | 版本检查 + dry-run | 6 条 modeled 无强制点 | 版本检查与钉版，2026-12-18 | platform-security |
| P3 身份凭证 | 证书/令牌签发与轮换 | 未验证（待 E-4/E-6） | 例外申请者身份可审计；SA 令牌不默认挂载、audience/有效期受控 | 令牌配置抽查 + 审计事件 | 豁免滥用无法归因 | 令牌配置抽查，2027-03-31 | identity-security |
| P4 网络部署 | 流量是否强制经 PEP | 未验证（待 E-4） | apiserver→准入组件连通性与证书；CNI 支持 NetworkPolicy | 连通性测试 + 网络策略演练 | fail-close 导致发布中断 | 连通性测试与演练，2027-03-31 | network-security |
| P5 数据合规 | 分类/留存/跨境 | 未验证（待 E-4） | 审计日志留存 ≥180 天、敏感字段脱敏 | 留存检查 + 日志抽样 | 事后无法复盘 | 留存检查与抽样，2027-03-31 | platform-security |
| P6 运维可观测 | 审计日志/告警链路 | staging 误拒与回滚演练未执行（E0） | 误拒演练 + 回滚演练留记录 | 演练记录 + 回滚单 | HC2 不满足，O2 降 pilot | 执行 staging 演练，2026-12-18 | sre-runtime |
| P7 人员能力 | 值班/变更/应急 | 手册与培训未完成（E0） | 策略手册、例外流程、误报处理培训 | 培训记录 + 手册评审 | 团队绕过流程 | 培训与手册评审，2026-12-18 | platform-security |

> 七类缺一不得上线；当前 7 项均未满足/待验证，因此只能 `go-with-controls`，不得写 `go`。未满足项同时进入 §12 与 `meta.json.deficit`。

## 3. 方案设计图（Design Diagram）

### 3.0 图（必填）

```mermaid
flowchart LR
  T1["T1 用户"]
  T2["T2 控制器"]
  subgraph B1["信任边界 B1：提交侧 → 平台控制面（TCB）"]
    C1["C1 kube-apiserver（PEP）"]
    C2["C2 ValidatingAdmissionPolicy（PDP）"]
    C3["C3 准入 Webhook"]
  end
  C4["C4 GitOps 策略源"]
  subgraph B2["信任边界 B2：控制面 → 节点运行时"]
    C5["C5 kubelet / CRI"]
    C6["C6 受保护资源：运行时 / 内核"]
    C7["C7 运行时不变量校验"]
  end
  subgraph B3["信任边界 B3：集群 ↔ 网络 / 供应链"]
    C8["C8 NetworkPolicy / CNI"]
    C9["C9 镜像签名验证"]
  end
  subgraph B4["信任边界 B4：平台 TCB ↔ 例外 / 运维通道"]
    C10["C10 审计 + 例外台账"]
  end
  T1 -->|"F1 Pod spec"| C1
  T2 -->|"F2 控制器生成的 Pod"| C1
  C4 -->|"F3 策略对象"| C2
  C1 -->|"F4 准入请求"| C2
  C1 -->|"F4 准入请求"| C3
  C2 -->|"F5 判定"| C1
  C3 -->|"F5 判定"| C1
  C9 -->|"F6 签名结果"| C1
  C1 -->|"F7 持久化 / 调度"| C5
  C5 -->|"F8 创建容器"| C6
  C7 -->|"F9 运行态核对"| C5
  C8 -->|"F10 网络策略"| C6
  C2 -.->|"F11 决策事件"| C10
  C3 -.->|"F11 决策事件"| C10
```

> 图例：矩形 = 组件（C 编号）；`subgraph` = 信任边界（B 编号）；实线 = 数据流（F 编号）；虚线 = 审计 / 失败路径。图 ↔ 表映射见 §3.4。

### 3.1 组件

| ID | 组件 | 职责 | 信任边界 |
|---|---|---|---|
| C1 | kube-apiserver | PEP 执行点宿主；所有 Pod 创建/更新请求入口 | B1 |
| C2 | ValidatingAdmissionPolicy + Binding | PEP 决策（内置 PDP）：strict 拒绝 6 条 modeled 字段 | B1 |
| C3 | 准入 Webhook | 补充 PDP（既有策略/例外校验；不新增托管组件） | B1 |
| C4 | GitOps 策略源 | 策略对象唯一来源；受保护分支 | B4 |
| C5 | kubelet / CRI | 准入通过后创建容器 | B2 |
| C6 | 受保护资源：容器运行时与节点内核 | 容器执行与隔离（12 条 unmodeled 的承担层） | B2 |
| C7 | 运行时不变量校验（审计 Job/规则） | 核对运行中 Pod 与节点基线，发现漂移并告警 | B2 |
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
| F1 | T1 | C1 | Pod spec | 是（B1） | C1 |
| F2 | T2 | C1 | 控制器生成的 Pod spec | 是（B1） | C1 |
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
| F1 | 提交侧不可信 Pod spec | PO-1（前提 H-1） | E-4（E0） |
| F2 | 控制器生成的 Pod spec | PO-1（前提 H-1） | E-4（E0） |
| F3 | 策略对象 | PO-3 / H-7 | E-5（E0） |
| F4 | 准入请求中的 Pod 字段 | PO-1 | E-3（L1 参考）、E-4（E0） |
| F5 | 拒绝/放行判定 | PO-1 | E-3、E-4 |
| F6 | 镜像签名结果 | PO-2（k8s-017） | E-6/E-11（E0） |
| F7 | 持久化/调度 | PO-1、PO-4 | E-4（E0） |
| F8 | 创建容器 | PO-4 | E-4（E0） |
| F9 | 运行态核对 | PO-2 | E-6（E0） |
| F10 | 网络隔离策略 | PO-2（k8s-012） | E-6（E0） |
| F11 | 决策事件、台账变更 | PO-3 | E-5（E0） |

> 该表是“图不是装饰”的证明：每个图元素要么落到模型/PO，要么登记为未建模；未建模项全部有承担控制或明确 out_of_scope。

## 4. 目标映射（Goal Mapping）

| 编号 | 目标 | 本方案如何支撑 | 由哪条 PO/证据支撑 | 未支撑部分 |
|---|---|---|---|---|
| G-1 | 6 条 modeled 声明式逃逸配置在生产被拒绝 | strict VAP 强制拒绝 + 审计事件 | PO-1 / 资产库定理参考 + E-3；集群侧待 E-4 | 策略引擎实现正确性未验证（E0） |
| G-2 | 12 条 unmodeled 逐条有承担控制与 Owner | 补偿控制表 + 假设账本 H-5 | PO-2 / E-6（E0） | 证据等级不足，未消除 |
| G-3 | 例外/豁免可审计、有到期、无双签黑洞 | 台账 + 双签 + 到期告警 | PO-3 / E-5（E0） | 台账未建立（deficit ①） |
| G-4 | 失败语义 fail-closed，控制面故障不放行逃逸 Pod | `failurePolicy=Fail` + GitOps 锁定 + 故障演练 | PO-4 / E-4（E0） | 未演练（P6） |
| G-5 | 覆盖声明可复跑、口径不夸大 | `coverage.py --check` + 证书 §9 + out_of_scope | PO-5 / E-1、E-2（E2） | 无 |

## 5. 现行条件（Current State）

- 当前控制：无强制准入 PEP；6 条 modeled 配置仅能事后审计发现；12 条 unmodeled 无登记、无 Owner；豁免为手工评审、无台账（`threat-model.md` §5、`options/O0-status-quo/option-card.md`）。
- 当前缺口：HC1（无承担控制台账）、HC4（覆盖未测量）不满足；fail-closed 未验证；回滚未演练；无 I≥I2 非作者评审。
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

| ID | 假设 | 影响 PO | 依赖等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| H-1（`A-ADMISSION-ENFORCED`） | 所有 Pod 创建/更新路径都经过准入链，无可绕过的静态 Pod/启动参数/聚合层/直写 etcd 路径 | PO-1, PO-3 | 关键 | E1 | 自证 | 审计启动参数与准入插件链、静态 Pod 巡检；未采集（E0→E1 待补） | platform-security | PO-1 失效，`claim_status` 降 unknown，触发 kill criteria | 2027-03-31 |
| H-2 | 准入失败语义 fail-closed，策略对象由 GitOps 锁定 | PO-4 | 关键 | E0 | 自证 | 配置审计 + 断网故障演练；未执行（E0 已进 deficit） | platform-security | 可创建逃逸 Pod；fail-open 被证实则主张 `refuted`、决策进入 C 档（被排除） | 2026-12-18 |
| H-3 | 6 个布尔字段与清单 6 条 modeled 一一映射，清单冻结在 v0.1.0 | PO-1 | 关键 | E2 | 自证 | `modeled_by` 与 Lean 定义对照；`coverage.py` 可复跑 | platform-security | PO-1 与 §9 覆盖声明失效 | 2027-03-31 |
| H-4 | 清单版本与 SHA-256 锁定（v0.1.0 / `b9ed6e51…02ab4`） | PO-5 | 关键 | E2 | 独立 | `coverage.py --case` 打印哈希并与证据链比对 | platform-security | 覆盖数字失效，按 §14 复审 | 2027-03-31 |
| H-5 | 12 条 unmodeled 的承担控制存在且 Owner 接受 | PO-2 | 关键 | E0 | 自证 | 逐条采集配置与测试证据（E-8 至 E-12）；未采集（E0 已进 deficit） | sre-runtime | `claim_status` 降 unknown，决策降为 B 档（unavailable），不得升 S | 2027-03-31 |
| H-6 | 例外台账在上线前建立（Owner/到期/补偿控制/双签） | PO-3 | 关键 | E0 | 自证 | 台账模板 + 首轮审批样例；未建立（E0 已进 deficit） | platform-security | HC1 不满足，`decision` 打回 pilot | 2026-12-18 |
| H-7 | 策略与台账变更只经 GitOps 受保护分支，手工变更会被漂移检测告警并回滚 | PO-3 | 一般 | E0 | 自证 | 漂移检测规则 + 告警演练；未执行（低于一般假设 ≥E1 门槛） | sre-runtime | 例外可被静默扩大，RR-3 升级 | 2027-03-31 |
| H-8 | 本 case 结论仅作清单口径参考，不把资产库定理当作本集群证明 | PO-1, PO-5 | 关键 | E2 | 自证 | 证书 §6/§8.7 与 `lanes/logic.md` 措辞一致性检查 | security-architecture-review | 结论越级，需撤回表述 | 2027-06-30 |

> 完整账本见 `assumptions.md`；本表只保留影响结论的假设，编号一致。依赖等级：`关键` = 结论直接依赖，缺失即不成立；`一般` = 弱依赖，影响成本或残余风险。证据门槛：关键假设 S 档需 ≥E2 且至少一项由 I≥I2 独立验证，A 档需 ≥E1（E0 关键假设进 `deficit` 且 `claim_status=conditional`）；一般假设 ≥E1。H-3/H-4/H-8 达 E2；H-1 为 E1（A 档门槛已满足）；H-2/H-5/H-6 为 E0，已进 deficit 且 claim_status=conditional；H-7 为一般假设且仅 E0，计入 RR-3、不支撑结论。

## 8. 证明义务（Proof Obligations）

### 8.0 证明结构图

```mermaid
flowchart TD
  CL["§1 主张：清单 v0.1.0 模型边界内 strict 拒 6 条 modeled；12 条承担控制"]
  CL --> PO1["PO-1 6 条 modeled 被拒"]
  CL --> PO2["PO-2 12 条承担控制 + Owner"]
  CL --> PO3["PO-3 例外台账封闭"]
  CL --> PO4["PO-4 fail-closed"]
  CL --> PO5["PO-5 覆盖可复跑"]
  PO1 --> T1["资产库 strict_blocks_all_modeled_vectors ✅（参考）"]
  PO1 --> H1["H-1 准入链不可绕过 E1 ⚠️"]
  PO2 --> O2["PO-2 ❌ open（H-5 E0）"]
  PO3 --> O3["PO-3 ❌ open（H-6 E0）"]
  PO4 --> O4["PO-4 ❌ open（H-2 E0）"]
  PO5 --> T5["coverage.py 6/18 + 哈希 ✅"]
```

> 状态与下表一致：✅ 已证（含资产库参考）/ ⚠️ 依赖假设或部分 / ❌ 未证。资产库定理不是本 case 证明入口，不绑定本集群。

| PO | 义务 | 形式化位置 | 状态 | 承担方式（定理 / 假设 / 未证） | 证据 |
|---|---|---|---|---|---|
| PO-1 | 清单口径内 strict 拒绝 6 条 modeled 向量 | 资产库 `strict_blocks_all_modeled_vectors`、`strict_no_escape`、`strict_not_enabled` | 已证（资产库，参考） | 资产库定理（参考）+ H-1 | E-3（L1 参考）、E-4（E0） |
| PO-2 | 12 条 unmodeled 逐条有承担控制、Owner、到期复审 | 模型外（无定理） | open / partial | H-5 + 承担控制记录 | E-6（E0/E1） |
| PO-3 | 例外台账封闭，无到期未关闭条目 | 模型外（无定理） | open | H-6 + H-7 | E-5（E0） |
| PO-4 | fail-closed：控制面故障时不放行逃逸 Pod | 模型外（无定理） | open | H-2 | E-4（E0） |
| PO-5 | 覆盖声明可复跑（6/18、版本、哈希） | 模型外（工具测量） | proved（可复跑） | E-1/E-2 复跑 + H-3/H-4 | E-1/E-2（E2） |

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

| 向量 ID | 原因 | 承担层 / Owner | 证据等级 | 复审到期 |
|---|---|---|---|---|
| k8s-007 capabilities | 集合语义与默认值依赖运行时 | 运行期能力审计 + PSS（sre-runtime） | E0（计划 E-8） | 2027-03-31 |
| k8s-008 allowPrivilegeEscalation | 取决于镜像 setuid/文件能力 | 镜像扫描 + 运行期检测（supply-chain/sre-runtime） | E0（计划 E-8） | 2027-03-31 |
| k8s-009 seccompProfile | 过滤效果取决于 syscall 集合与运行时 | 运行时默认 seccomp + 观测（sre-runtime） | E0（计划 E-8） | 2027-03-31 |
| k8s-010 appArmorProfile | 依赖节点 profile 加载状态 | 节点 profile 巡检（sre-runtime） | E0（计划 E-9） | 2027-03-31 |
| k8s-011 sysctls | 效果依赖内核版本与节点配置 | 节点基线巡检（sre-runtime） | E0（计划 E-9） | 2027-03-31 |
| k8s-012 hostPort | 网络暴露面，依赖 CNI/防火墙 | NetworkPolicy（network-security） | E0（计划 E-10） | 2027-03-31 |
| k8s-013 mountPropagation | 传播语义依赖挂载源与运行时 | 运行期挂载审计（sre-runtime） | E0（计划 E-9） | 2027-03-31 |
| k8s-014 procMount | /proc 掩码由 kubelet/运行时实现 | 运行时默认掩码核验（sre-runtime） | E0（计划 E-9） | 2027-03-31 |
| k8s-015 ephemeralContainers | 准入之后经 resize/调试容器引入 | RBAC 收紧 + 审计告警（identity-security） | E0（计划 E-11） | 2027-03-31 |
| k8s-016 serviceAccountToken | 身份凭据泄露而非容器逃逸 | 默认不挂载 + audience/有效期（identity-security） | E1（计划升 E2，E-11） | 2027-03-31 |
| k8s-017 imageSupplyChain | 无法在准入层证明镜像内容 | 镜像签名验证 + 扫描（supply-chain） | E0（计划 E-12） | 2027-03-31 |
| k8s-018 hostUsers | 依赖内核/运行时用户命名空间支持 | 节点支持核验（sre-runtime） | E0（计划 E-9） | 2027-03-31 |

- 口径说明：`conditional` 仅指“清单 v0.1.0 口径 + 模型边界内，strict 拒绝 6 条 modeled”；覆盖 6/18 不构成系统整体安全覆盖率，也不等于 100%。12 条未建模已进 out_of_scope 与承担控制表，不在“已解决”之列。

## 10. 反例尝试（Counterexample Attempts）

| ID | 构造 | 预期 | 实际 | 结论 |
|---|---|---|---|---|
| EX-1 | 6 个 modeled 字段全 false，但 `capabilities: SYS_ADMIN` + 镜像 setuid | 若模型覆盖全部逃逸应被拒；否则应放行 | strict 准入放行（模型外） | **模型外**；k8s-007/008 承担控制，不构成主定理反例 |
| EX-2 | 准入 `failurePolicy=Ignore`（fail-open）+ 注入 `privileged` Pod | fail-closed 应拒绝；fail-open 会创建 | 配置未采集、未演练（E0） | **无法判定**；若成立则 PO-4 主张 `refuted`、决策进入 C 档（被排除） |
| EX-3 | 命名空间标签 `pod-security.kubernetes.io/enforce=privileged` 或豁免名单旁路 | 应有台账与双签收敛 | 豁免仍手工评审、无台账（E0） | **发现结构性旁路风险**（RR-3）；HC1 要求台账化 |
| EX-4 | kubelet 静态 Pod / 启动参数关闭准入插件绕过 apiserver | 若 H-1 成立应被巡检发现 | 未采集（E0） | **无法判定**；属 TCB 假设，失效即暂停上线（RR-1） |
| EX-5 | 镜像标签替换 / 未受签名策略覆盖的仓库 | 若签名覆盖全量则应被拒 | 覆盖范围未知（E0） | **无法判定**；k8s-017 承担控制（RR-6） |

> 完整记录见 `lanes/attack.md` §2；失败尝试同样保留。未发现能推翻资产库主定理的反例（EX-1 属模型边界外），但 EX-2/EX-3/EX-4/EX-5 未消解，计入 §0.3「反例 / 高残余风险」4 条。

## 11. 证据（Evidence）

| ID | 支撑的内容 | 证据等级 | 采集方式 | 位置 | 采集日期 | valid_until | SHA-256 |
|---|---|---|---|---|---|---|---|
| E-1 | H-3 / H-4 / PO-5（清单版本与哈希） | E2 | `python3 scripts/coverage.py --case examples/k8s-admission` | `lanes/evidence.md` §2 | 2026-12-04 | 2027-03-31 | `b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4`（清单文件） |
| E-2 | H-3 / H-4 / PO-5（覆盖声明可复跑） | E2 | `python3 scripts/coverage.py --check`（exit 0） | `lanes/evidence.md` §2 | 2026-12-04 | 2027-03-31 | 待补（命令输出未存档） |
| E-3 | PO-1 参考（资产库模型存在性） | E1（资产库 L1 参考） | 审阅 `assets/lean/Scenarios/K8sAdmission.lean`（6 构造子 / 7 定理） | 资产库路径 | 2026-12-04 | 2027-03-31 | 待补（未计算文件哈希） |
| E-4 | H-1 / H-2 / PO-1 / PO-4（准入链覆盖与 fail-closed） | E0 | 计划：准入链配置审计 + 静态 Pod 巡检 + staging 故障演练 | 待补（计划落 `lanes/evidence.md` §2） | 待补（2026-12-18 前） | 待补 | 待补 |
| E-5 | H-6 / PO-3（例外台账与双签） | E0 | 计划：台账模板 + 首轮双签审批样例 + 到期策略 | 待补（计划落 `lanes/governance.md` §3） | 待补（2026-12-18 前） | 待补 | 待补 |
| E-6 | H-5 / PO-2（12 条承担控制盘点） | E0 | 计划：逐条检查配置/扫描/检测规则，记录命令（E-8 至 E-12） | 待补（计划落 `lanes/evidence.md`） | 待补（2027-03-31 前） | 待补 | 待补 |
| E-7 | H-8 / 结论表述（独立复核） | E0 | 计划：非作者复核签署 + COI 声明 + 四方一致核对 | 待补（计划落 `review.md`） | 待补（2027-06-30 前） | 待补 | 待补 |

- 证据与决策等级匹配检查：A 档要求关键假设 ≥E1（E0 关键假设进 deficit 且 claim_status=conditional）、理论缺口（假设/覆盖/out_of_scope/前置条件/残余风险）显式登记并带 owner/due/失效后果、覆盖可测、净收益非零或非负；A 档**不要求**覆盖实测 100%、**不设**独立评审门槛（solo/自证允许但须如实披露 I1 与 COI）。当前关键假设 H-1 为 E1、H-3/H-4/H-8 为 E2 满足门槛，H-2/H-5/H-6 为 E0 已进 deficit 且 claim conditional，覆盖 6/18 已登记、净收益为正，故 A 档成立（理论最高档，未实机验证）。S 档要求关键假设 ≥E2 且至少一项 I≥I2、非作者评审 I≥I2、覆盖实测 100%、实现级验证，E-4 至 E-7 未采集，均未满足，见 §13.1。缺值列如实写“待补”，不编造。

## 12. 残余风险（Residual Risk）

| ID | 风险 | 可能性 | 影响 | 现有缓解 | Owner | 复审日期 |
|---|---|---|---|---|---|---|
| RR-1 | 准入链被绕过（静态 Pod、启动参数、直写 etcd、聚合层） | 中 | 高 | H-1 巡检与审计告警；失效触发 kill criteria | platform-security | 2027-03-31 |
| RR-2 | 12 条 unmodeled 承担控制证据停在 E0/E1，实际风险高于声明 | 高 | 高 | 台账登记 Owner；逐条升 E2（E-8 至 E-12）；保持 conditional | sre-runtime | 2027-03-31 |
| RR-3 | 例外台账腐化、过期例外堆积或豁免被滥用 | 中 | 中 | 双签 + ≤90 天到期 + 季度复核 + 漂移检测；归因证据=C10 决策事件与台账变更审计（F11，E-5 计划采集，当前 E0） | platform-security | 2027-03-31 |
| RR-4 | strict 策略误伤平台关键组件（可用性） | 中 | 中 | staging 误拒演练 + 命名空间例外 + 回滚到 Warn | sre-runtime | 2026-12-18 |
| RR-5 | 清单/模型版本漂移（v0.1.0 冻结失效） | 低 | 中 | `coverage.py` CI 校验 + 哈希引用 + §14 复审 | platform-security | 2027-03-31 |
| RR-6 | 镜像签名验证覆盖不全（部分镜像/仓库未覆盖） | 中 | 高 | 覆盖清单 + 扫描记录升 E2；未覆盖部分阻断发布 | supply-chain | 2027-03-31 |

## 13. 结论（Conclusion）

模型：`SecurityArch.Scenarios.K8sAdmission`（资产库，L1 参考，非本 case 入口）；假设集：§7 的 H-1…H-8；覆盖：`6/18`（33.3%，out-of-scope 见 §9）。

**主要失败类**：F1 未授权侵入主导（strict 在模型内拒绝 6 条 modeled，故 claim_status=conditional、grade A 理论档成立）；F2 授权内滥用与 F4 非预期次要（豁免滥用、策略误配不在模型内，只靠台账/演练/回读限损，不写「挡住」）；F3 不适用。F1 主导不改变档位，但 12 条 unmodeled 与实机验证缺失使 A 只能停在理论档。

**信任根**：所有 Pod 创建必经的准入链 + GitOps 锁定的策略源；准入被绕过（静态 Pod、直连 etcd）则结论失效（RR-1）。12 条未建模项的运行时兜底与登记接受见 §12。

| 维度 | 取值 | 一句理由 |
|---|---|---|
| claim_status | `conditional` | 模型内 6 条 modeled 被拒；12 条 unmodeled 未证、承担控制仅 E0/E1 |
| decision | `go-with-controls` | 采用 O2，P1/P6/P7 于 2026-12-18 前完成才生效，否则降 `pilot` |
| deficit | 3 项 | 台账未建 / 承担控制 E0-E1 / 无 I≥I2 非作者评审；owner/due 见 §12 与 `meta.json` |
| decision_grade（建议档位，不是真值） | `A` | 理论最高档（模型级已成立、未实机验证）；覆盖 6/18 的未测部分、承担控制 E0/E1、无 I≥I2 非作者评审均已登记；A 档不要求覆盖实测 100%、不设独立评审门槛，距 S 差 7 项 |

对外表述只允许“在声明条件下理论成立（结论 A 档，理论最高档，未实机验证）”一类句式，禁止“已证明安全”“可上线”“已通过验证”；允许/禁止对照见 `references/certificate-template.md` §13。

**声明**：本结论仅覆盖 §6 模型边界内；不构成“系统安全”“已证明安全”“合规达标”的结论。

### 13.1 S 档升级验收清单（S1–S9，报告必须携带）

> 当前等级 A（理论最高档）；按 [references/method.md](../../references/method.md) §1.5 的 S1–S9 逐项核对，未满足项即“距 S 差”。等级只由最弱一项决定。A 档不要求覆盖实测 100%、不设独立评审门槛；S 档才要求。

| # | 验收项 | S 档门槛 | 当前状态 | 证据指针 / 复跑命令 | Owner | due | closing evidence |
|---|---|---|---|---|---|---|---|
| S1 | 真值 | `claim_status=proved` | 未满足（conditional） | §0；§8 六条 modeled 已证（资产库参考） | governance | 2027-03-31 | 12 条 unmodeled 的承担控制补证或缩主张后重评 |
| S2 | 机器检查完整 | 关键 PO 全 proved、非空虚 + 区分力 | 满足（引用资产库 7 定理作模型级机器检查；本 case 无自有 Lean，§8.6/§8.7 已声明） | §5、§8；`coverage.py` 可复跑 | lean-owner | — | — |
| S3 | 公理干净 | 公理 ⊆ 白名单、无 `sorryAx` | 满足（资产库公理审计；本 case 无自有 Lean 入口） | §8 审计输出（资产库证据） | lean-owner | — | — |
| S4 | 覆盖实测 100% | `measured=true`、100%、`out_of_scope` 空 | 未满足（6/18，12 条 unmodeled，已逐条列出 owner） | §9；`coverage.py --check` | coverage-owner | 2027-03-31 | 向量清单版本 + SHA-256，逐向量标 modeled/unmodeled |
| S5 | 现实证据 | 关键假设 ≥E2 且至少一项 I≥I2 | 未满足（承担控制 E0/E1，无 I≥I2 复跑） | §7、§11 | security-review | 2027-03-31 | 采集 E-4/E-8…E-12 并由 I≥I2 复跑 |
| S6 | 非作者评审 | 非作者 I≥I2 + COI 披露 | 未满足（自证 I1，无 I≥I2 签署） | `review.md` | governance | 2027-06-30 | 安排非作者 I≥I2 评审并披露 COI |
| S7 | 前置条件 | P1–P7 无硬缺口、V4 无阻断 | 未满足（P1/P6/P7 未完成，HC1/HC2） | §2；review V4/V5 | platform-security | 2026-12-18 | 建例外台账、完成 staging 演练与培训 |
| S8 | 实现级验证 | 证明↔实现/版本绑定，或等价实机验证（代码审查/单测/遥测/红队） | 未满足（无绑定、无实机复跑；E-4/E-7 未采集） | §11；`lanes/evidence.md` | platform-security | 2027-03-31 | 策略对象/集群配置版本绑定 + 拒绝路径单测/遥测/红队记录 |
| S9 | 决策与报告自洽 | `decision=go`、净收益为正、反例四类无 open defeater、三处一致 | 未满足（go-with-controls；EX-2/EX-3 未闭合） | §0、§10、§13.2 | security-owner | 2027-03-31 | 关闭 P1/P6/P7 与承担控制证据后转 go，并核对三处一致 |

**一句话验收结论**：当前等级 A（理论最高档）；距 S 未满足 7 项：S1 真值仍 conditional、S4 覆盖仅 6/18（12 条 unmodeled 已列 owner）、S5 关键假设仅 E0/E1 且无 I≥I2、S6 无 I≥I2 非作者评审、S7 P1/P6/P7 未完成、S8 无实现级验证、S9 决策仍 go-with-controls。A 档不要求覆盖实测 100% 与独立评审，故这些缺口不阻断 A 档，但阻断 S 档。

### 13.2 净收益与目标达成（Net Benefit and Goal Attainment）

> 本节是 A/S 档的必填项（method §1.6）；定性结论须可复核，引用 §4 目标映射、§9 覆盖、§10 反例。

**原始威胁路径（现状 O0）**：§5 与 `threat-model.md` 的 U1–U5——U1 提交 `privileged`/`hostPID`+`hostNetwork`/`hostPath` 配置获得节点级能力（k8s-001/004/005/006）；U2 借 PSS 标签/豁免名单绕过准入；U3 准入后运行态变化（ephemeral/静态 Pod）；U4 镜像标签替换；U5 SA 令牌滥用。

**现状（O0）结果**：无强制准入 PEP，6 条 modeled 配置可被提交并创建、仅能事后审计发现；12 条 unmodeled 无盘点、无 Owner（§5）→ U1 成功，U2–U5 无统一控制。

**本方案结果（声明模型与假设内）**：strict VAP 拒绝 6 条 modeled 向量（PO-1，资产库模型参考）；U2 由例外台账 + 双签 + ≤90 天到期治理（H-6/E-5，E0）；U3 由运行时不变量校验（C7）；U4 由镜像签名验证（C9，RR-6）；U5 由 SA 令牌策略（P3）。除 6 条 modeled 外，其余结果均为登记假设、证据 E0/E1，未验证。

**净收益判定：正**——对 top 威胁路径 U1，现状直接放行、本方案在声明模型与假设下拒绝（6/18 modeled）；对 U2–U5 与 12 条 unmodeled 向量，本方案不改变现状、如实登记为承担控制缺口，不计入“已挡”；未引入更宽的可利用路径（例外台账是新增 TCB，腐化风险 RR-3 已登记并有到期与双签控制）。判定支撑 `decision=go-with-controls`。

**目标达成判定：部分达成**（按 §4 逐条，四值：达成/部分达成/未达成/不在范围；不得用等级字母表示目标状态）：G-1 部分达成（模型内已拒 6 条，集群侧 E-4 未采集）；G-2 部分达成（逐条登记承担控制，未消除）；G-3 部分达成（台账未建立，deficit ①）；G-4 部分达成（fail-closed 未演练，P6）；G-5 达成（`coverage.py` 可复跑，E2）。不计入已达成的：12 条 unmodeled 的“已消除”、供应链完整性。

**结构性不可达三分法处置**：**无结构性不可达申报**。以下均属“本方案不覆盖”而非结构性不可达，已登记 §12 与 §9、不计入已挡：12 条 unmodeled 向量（承担控制另记）、例外/豁免旁路（EX-3）、静态 Pod/直连 etcd 绕过（RR-1，H-1 失效场景）、镜像供应链完整性（RR-6）。以下属“不在范围”，不计入目标达成：内核 0day/CVE、内存取证、侧信道与时序、多集群差异、主机运维（§6/§7/§9 不覆盖清单）。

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
