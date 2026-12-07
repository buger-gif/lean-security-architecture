# K8s 准入链控制组合 · conditional / go-with-controls（未实机验证）

> `claim_status = conditional` · `decision = go-with-controls` · `deficit = 3 项` · 有效期 `2027-06-30` · case `k8s-admission` · owner `platform-security`

## 0 TLDR（30 秒）

- **结论**：只挡 privileged/hostPath 等 6 类字段逃逸；capabilities、seccomp、镜像供应链等 12 条向量未证（覆盖 6/18）。**未实机验证**，距实现级验证还缺 7 项（S1/S4/S5/S6/S7/S8/S9，§13.1）。
- **信任根**：安全押在所有 Pod 经准入链、策略由 GitOps 锁定；被绕过（静态 Pod/直连 etcd）即全盘失效。
- **最大风险点**：未覆盖运行时字段、镜像供应链与台账腐化可能绕过准入。
- **挡不住时**：12 条未建模靠运行时检测、镜像签名、漂移告警兜底（E0/E1）；sre-runtime 接受（H-5），2027-03-31 前补齐（E2）。
- **兜得住吗（被滥用/误操作）**：豁免滥用与误伤靠台账双签 + staging 误拒演练 + 回滚 Warn 兜底（E0/E1，未演练）；归因靠 C10 台账/审计事件（F11，E-5 待采）；单起损失与赔付来源未量化（deficit ②）。
- **能不能上**：台账、演练、培训未补齐则降试点。
- **什么会推翻**：准入可被绕过或承担控制被证伪 → 降 unknown。

## 1 选型：为什么是 O2

```mermaid
flowchart LR
  O0["O0 现状：无强制准入"] -->|"kill：HC1 / HC4 不满足"| X0["淘汰"]
  O1["O1 最小闭环：只拒 6 条 modeled"] -->|"score 3.30 · HC1 / HC2 / HC4 不满足"| X1["淘汰"]
  O2["O2 准入 + 运行时不变量 + 例外台账"] -->|"score 3.60 · HC1–HC4 通过（HC2 条件）"| PICK["选定 O2"]
```

O1 加权分高于 O0，但两者都被硬约束淘汰：O0 无强制拒绝且覆盖未测量；O1 放 12 条 unmodeled 无台账、无例外流程。O2 是唯一四项全满足的选项，加权排序在成本权重上调时翻转，故门槛而非分数定案（`decision-matrix.md` §1/§3–§5）。

## 2 方案与信任边界

```mermaid
flowchart LR
  subgraph B1["信任边界 B1：提交侧 → 平台控制面"]
    C1["C1 kube-apiserver（PEP）"]
    C2["C2 ValidatingAdmissionPolicy（PDP）"]
  end
  U["用户 / 工作负载"] -->|"F1 Pod spec"| C1
  CT["控制器"] -->|"F2 生成的 Pod"| C1
  C4["C4 GitOps 策略源"] -->|"F3 策略对象"| C2
  C1 -->|"F4 准入请求"| C2
  C2 -->|"F5 判定"| C1
  C1 -->|"F7 持久化 / 调度"| C5["C5 kubelet / CRI"]
  C5 -->|"F8 创建容器"| C6["C6 受保护资源：运行时 / 内核"]
  C2 -.->|"F11 决策事件"| C10["C10 审计 + 例外台账"]
```

- 一句话：PEP 在 B1 上拦 Pod 创建/更新，交 PDP 判 6 个声明字段并 fail-closed；12 条 unmodeled 由 C6/C7/C8/C9 的运行期、网络、供应链、身份控制兜底。
- **信任根**：所有 Pod 必过 C1 准入、策略由 C4 GitOps 锁定；静态 Pod 或直连 etcd 绕过即全盘失效。
- 省略：`F10`、`B2/B3/B4` 及完整组件表、边界表、「图元素 → 模型 → 定理/PO → 证据」映射见证书 §3.1–§3.4。

## 3 门禁与风险

> P1 ❌ 组织治理 · P2 ⚠️ 平台版本 · P3 ⚠️ 身份凭证 · P4 ⚠️ 网络部署 · P5 ⚠️ 数据合规 · P6 ❌ 运维可观测 · P7 ❌ 人员能力

| 未关闭项 | Owner | 关闭日期 | 未关闭的后果 |
|---|---|---|---|
| P1 例外台账 + 双签 + ≤90 天清理（deficit ①） | platform-security | 2026-12-18 | HC1 不满足，不得上线 |
| P6 误拒/回滚演练（HC2） | sre-runtime | 2026-12-18 | 降 `pilot` |
| P7 手册、例外流程与培训 | platform-security | 2026-12-18 | 团队绕过流程 |
| 12 条承担控制证据仅 E0/E1（deficit ②） | sre-runtime | 2027-03-31 | 保持 `conditional`，不得声称实现级验证通过；关键假设缺 E2 即 S5 未满足 |
| 无 I≥I2 非作者评审（deficit ③，当前自证 I1） | security-architecture-review | 2027-06-30 | 不满足实现级验证的 S6；理论档不设独立评审门槛，自证允许但 I1 已如实披露 |

**净收益：正** —— top 威胁 U1（privileged/hostPath 逃逸）在 O0 放行、本方案由 6 条 modeled 策略拒绝；U2–U5 与 12 条 unmodeled 不变现状、登记为承担缺口；目标达成部分达成（§4 G-1–G-5）；结构性不可达无（EX-3 属不覆盖）。支撑 go-with-controls（§13.2）。

**Top 残余风险**（逐项兜底、Owner 与复审见证书 §12）：准入链可被静态 Pod/直写 etcd 绕过、12 条承担控制的证据停在 E0/E1、strict 策略误伤关键组件。

## 4 证据索引

| 你想确认 | 去看 |
|---|---|
| 证明强度与五类义务 | 证书 §1、§8 |
| 假设、证据等级与现行条件 | 证书 §5、§7、§11 |
| 覆盖了哪些攻击面、反例试过什么 | 证书 §9、§10 |
| 净收益与目标达成（正/零/负、达成/部分达成/未达成/不在范围、结构性不可达三分法） | 证书 §13.2 |
| 距 S 还差哪些验收项（7 项） | 证书 §13.1（S1/S4/S5/S6/S7/S8/S9 逐项状态与证据指针） |
| 实施与运维风险、复审条件 | 证书 §12、§14 |
| 选型过程、打分与取舍 | `decision-matrix.md`、`tradeoff.md` |

## 5 落地与下一步

| 事项 | 内容 | Owner |
|---|---|---|
| 改动点 | VAP strict 策略 + binding；例外台账模板；运行时审计规则 | platform-security |
| 接口与依赖 | kube-apiserver + ValidatingAdmissionPolicy（钉版本）、GitOps 策略源、审计管道 | platform-security |
| 上线顺序 | staging dry-run → 2 staging + 1 非关键生产灰度 → 全量；先 `Warn` 后 `Enforce` | sre-runtime |
| 回滚与观测 | binding 降 `Warn` → 观察一个发布周期 → 移除；观测拒绝率、P99 延迟、台账超期数、误拒数 | sre-runtime |
| 验证命令 | `python3 scripts/check_case.py --case examples/k8s-admission`；`python3 scripts/coverage.py --check` | platform-security |

---

有效至 `2027-06-30`（或首次审计后，以先到者为准）；模型、前置条件或覆盖清单任一变化即重跑并更新本页与 meta.json。本页是决策报告，不是系统安全的证明。
