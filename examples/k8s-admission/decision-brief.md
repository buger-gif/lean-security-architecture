# k8s-admission · 决策简报（Decision Brief）

本 case 入口为 I2（既有方案评审）：被评审对象是平台安全团队已提交的 strict 准入草案；本简报补齐“问题是否问对、边界、约束、不可逆性、成功标准与 kill criteria、deadline”六项要素。

## 0. 一句话决策问题

> 在生产 Kubernetes 集群中，我们是否应当以准入控制（kube-apiserver 准入链上的 ValidatingAdmissionPolicy，即 PEP）为强制点，按 18 条容器逃逸向量清单（`assets/vectors/k8s-escape.yaml`，版本 0.1.0）先强制拒绝其中 6 条已建模向量，并为 12 条未建模向量逐条登记运行期/网络/供应链/身份承担控制与有到期的例外台账，以在 2 人、≤10 人日、2026-12-18 变更冻结前把“声明式逃逸配置”的风险降到可审计水平？

口径警示：6/18 是**该清单口径**下的准入层可判定比例，不是“系统整体安全覆盖率”，也不能被渲染成“K8s 已安全”。

## 1. 对象与边界

| 项 | 内容 |
|---|---|
| 决策对象 | 既有 strict 准入草案的覆盖性与可运营性评审，以及 12 条未建模向量的承担控制与例外台账是否足够支撑上线 |
| 在范围内 | ① 18 条清单向量（6 modeled / 12 unmodeled）；② 准入链：kube-apiserver、ValidatingAdmissionPolicy、既有准入 Webhook；③ GitOps 策略源；④ 例外台账与审批流程；⑤ staging 演练与回滚；⑥ 12 条承担控制（运行时检测、节点基线、NetworkPolicy、镜像签名、SA 令牌策略、审计）的登记与证据等级 |
| 明确不在范围内 | 内核 0day 与 CVE 利用链；镜像构建与供应链投毒溯源；凭据外泄后的横向移动与事件响应；多集群/多地域差异；主机与物理运维；运行时内存取证；任何合规认证结论 |
| 直接干系人 | platform-security（case owner）、sre-runtime、network-security、identity-security、supply-chain、security-architecture-review（独立复核）、受影响业务团队（发布方） |
| 决策有效期 | 至 2027-06-30 或首次季度审计后（以先到者为准），到期必须复审；清单版本或哈希变化立即失效 |

## 2. 约束（不可谈判项）

- 预算 / 人力：一次性 ≤10 人日（估算，见 `tradeoff.md` §3），持续 ≤1 人日/月；核心 2 名平台工程师，其余为协作方。
- 时间：2026-12-18 变更冻结点前完成 staging dry-run、误拒演练与例外台账；冻结后只允许紧急修复，不允许扩大策略范围。
- 合规或组织约束：生产 Pod 不得出现清单中 6 类可判定字段；例外必须双签（platform-security + security-architecture-review）且有 ≤90 天到期日。本 case 不引用任何外部认证标准，也不输出“合规达标”结论。
- 技术约束：只使用既有控制面能力（kube-apiserver + ValidatingAdmissionPolicy + 既有审计管道 + 既有 CNI/镜像策略），不新增托管控制面组件；策略对象由 GitOps 单一来源下发；不得把运行时专有 agent 当作唯一阻断点。
- **证据约束**：本 case 无 `lean/` 证明入口，最高只能引用资产库模型（`assets/lean/Scenarios/K8sAdmission.lean`，L1 参考）作为背景；本 case 的证明强度为 L1。按新口径结论为 A 档（理论最高档，未实机验证）：A 档不要求自有 Lean、不要求覆盖实测 100%、不设独立评审门槛，其所需模型级检查（引用资产库定理）、理论缺口登记（覆盖 6/18 的未测部分、承担控制 E0/E1、前置条件）与净收益为正均已具备；S 档所需的覆盖 100%、关键假设 ≥E2 且 I≥I2、非作者评审与实现级验证均不具备。

## 3. 可逆性判断

- 类型：`type2`（可逆 / 可灰度 / 可回滚；切换成本有限）
- 依据：准入策略可先在 staging 灰度、以 Warn 模式观察再逐步强制；回滚只需恢复策略对象、清理已放行例外并重放审计，不迁移数据、不改变对象布局；承担控制（NetworkPolicy、镜像签名）的切换同样可按命名空间灰度。已产生的误拒与审计记录不可撤回，但不构成对既有数据或身份的不可逆破坏，故仍属可逆 / 低切换成本类别。
- 若是 type2（可逆），为什么仍然现在决策：清单 v0.1.0 已冻结、准入链具备 ValidatingAdmissionPolicy 能力、Q4 变更窗口是冻结前唯一可完成 staging 演练的窗口；“不做决定”等于维持 O0，而 O0 对 12 条未建模向量没有任何登记与证据，风险随时间累积。

## 4. 成功标准（可观察）

1. staging 三个命名空间对 6 条 modeled 向量注入的 Pod 创建请求全部被拒（以准入审计事件为准，数字以演练记录为准，不预填）。
2. 12 条 unmodeled 向量逐条登记承担控制、Owner、证据等级与到期复审，并进入 `meta.coverage.out_of_scope` 与假设账本。
3. 例外台账 100% 条目含 Owner、到期日（≤90 天）、补偿控制、审批人；上线时无到期未关闭条目。
4. 关键平台组件（CNI、监控、日志）在 dry-run 与灰度中 0 次由新策略导致的误拒；若出现误拒，回滚步骤可执行并保留审计。
5. 覆盖声明可复跑：`python3 scripts/coverage.py --check` 输出 6/18 与本清单匹配，哈希与版本可引用。

## 5. Kill criteria（出现即停）

- 发现任何可绕过准入链的生产路径（kubelet 静态 Pod、apiserver 启动参数、特权豁免标签、聚合层后门），且 48 小时内无法封堵 → 暂停上线，假设 `A-ADMISSION-ENFORCED` 失效，回到 O0 重新建模。
- staging 演练显示关键平台组件无法豁免或误拒不可消除 → HC2 不满足，方案降为 `pilot`，不得写 `go` / `go-with-controls`。
- 例外台账无法在 2026-12-18 前建立 → `decision_grade` 降为 B 档（unavailable；若被反例否定则 C 档），`decision` 不得写 `go` / `go-with-controls`。
- 向量清单版本或 SHA-256 发生变化 → 现覆盖声明失效，暂停并按 `proof-certificate.md` §14 复审。

## 6. Deadline 与默认动作

- 决策 deadline：2026-12-18（变更冻结日）。
- 到 deadline 仍未完成 staging 演练与台账时的默认动作：保持 O0（不强制 strict），`decision` 打回 `pilot`，登记 deficit，不把草案当成已上线控制。
- 谁有权批准：platform-security（owner）与 security-architecture-review（独立复核）双签；例外条目由两者共同批准。

## 7. 当前状态

- [x] G0 通过（简报六要素齐全，reviewer 已确认）
- [x] 已进入 decision-matrix（G1）
