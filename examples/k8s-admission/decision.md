# k8s-admission · 决策卡（Decision）

<!--
谁写：case owner 定稿，reviewer 在 review.md 签署后生效；篇幅控制在 1 页。
本页与 meta.json 冲突时以本页为准并立即修正 meta；不复制证书正文。
-->

## 决策问题

> Which container escapes does the admission PEP block? —— 在本集群准入链上采用哪种控制组合，使 18 条逃逸向量清单 v0.1.0 中的 6 条 modeled 被强制拒绝、12 条 unmodeled 有登记的承担控制与 Owner，并在证据不足时不越级声称“已证明安全”。

## 三个维度（不要合并成一个；decision_grade 是单独的决策建议档位）

| 维度 | 取值 | 一句理由 | 依据 |
|---|---|---|---|
| claim_status | `conditional` | 只在清单 v0.1.0 口径与模型边界内成立：strict 准入拒绝 6 条 modeled；12 条 unmodeled 未证、仅有承担控制。 | `proof-certificate.md` §1 / §6 / §9 |
| decision | `go-with-controls` | 现在采用 O2（准入 + 运行时不变量 + 例外台账），但以 P1/P6/P7 在 2026-12-18 前完成为生效条件；未完成则降 `pilot`。 | `decision-matrix.md` §3–§5 |
| deficit | 3 项未关闭：例外台账未建立、12 条 unmodeled 承担控制证据仅 E0/E1、无独立复核（I1） | 逐项见下方覆盖与缺口与 `meta.json` 的 `deficit` | `proof-certificate.md` §12 / §13 |
| decision_grade（决策建议档位，非真值等级） | `B` | 覆盖 6/18、关键假设证据 ≤E1（H-1/E1 达 B 级门槛；H-2/H-5/H-6/E0 低于 B 级门槛）、无独立复核（I1），故不能更高；缺一项以上即降 C。 | `proof-certificate.md` §8 / §11 / §12 |

## 覆盖与缺口

- 覆盖：`6/18`（33.3%；来源 `python3 scripts/coverage.py --case examples/k8s-admission`，向量文件 `assets/vectors/k8s-escape.yaml` v0.1.0，SHA-256 `b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4`）。
- 未建模：`k8s-007, k8s-008, k8s-009, k8s-010, k8s-011, k8s-012, k8s-013, k8s-014, k8s-015, k8s-016, k8s-017, k8s-018`（12 条，全部在 `meta.coverage.out_of_scope`，见下表承担控制）。
- 未证 / 未满足前置条件：P1 例外台账、P6 误拒与回滚演练、P7 手册与培训（P2–P5 待证据）；H-1/H-2/H-5/H-6 未达 E2；H-7 未验证；PO-2/PO-3/PO-4 open；EX-2/EX-3 未消解。

## 补偿控制：12 条 unmodeled 向量（否则降 C）

12 条**不在**本 case 模型内，依靠运行期检测、网络策略、镜像签名、身份控制兜底；每条必须有 Owner 与证据等级，任一条缺失即 `decision_grade` 降 `C` 且 `decision` 降 `pilot`。

| 向量 ID | 承担控制 | 承担层 / Owner | 证据等级 | 备注 |
|---|---|---|---|---|
| k8s-007 capabilities | PSS restricted 基线 + 运行期能力审计 | sre-runtime | E0（计划 E-8） | 集合语义不建模，靠运行期 |
| k8s-008 allowPrivilegeEscalation | 镜像扫描（setuid/文件能力）+ 运行期检测 | supply-chain / sre-runtime | E0（计划 E-8） | 依赖镜像内容，准入不可判 |
| k8s-009 seccompProfile | 运行时默认 seccomp + 拒绝事件观测 | sre-runtime | E0（计划 E-8） | 过滤效果依赖运行时 |
| k8s-010 appArmorProfile | 节点 profile 加载巡检 | sre-runtime | E0（计划 E-9） | 依赖节点状态 |
| k8s-011 sysctls | 节点内核基线巡检 | sre-runtime | E0（计划 E-9） | 内核版本相关 |
| k8s-012 hostPort | NetworkPolicy 默认拒绝 + 端口登记 | network-security | E0（计划 E-10） | 网络暴露面 |
| k8s-013 mountPropagation | 运行期挂载审计 + 告警 | sre-runtime | E0（计划 E-9） | 传播语义依赖挂载源 |
| k8s-014 procMount | 运行时 /proc 掩码核验 | sre-runtime | E0（计划 E-9） | 实现内建行为 |
| k8s-015 ephemeralContainers | RBAC 收紧 + 调试容器审计告警 | identity-security | E0（计划 E-11） | 准入之后引入 |
| k8s-016 serviceAccountToken | 默认不挂载 + audience/有效期限制 | identity-security | E1（计划升 E2，E-11） | 身份凭据类，非容器逃逸 |
| k8s-017 imageSupplyChain | 镜像签名验证 + 扫描阻断 | supply-chain | E0（计划 E-12） | 准入层无法证明镜像内容 |
| k8s-018 hostUsers | 节点用户命名空间支持核验 | sre-runtime | E0（计划 E-9） | 依赖内核/运行时 |

## 关键前置条件（未满足项）

| 编号 | 前置条件 | Owner | 补齐日期 |
|---|---|---|---|
| P1 | 例外台账 + 双签审批 + ≤90 天到期清理 | platform-security | 2026-12-18 |
| P6 | staging 误拒演练 + 回滚演练留记录 | sre-runtime | 2026-12-18 |
| P7 | 策略手册、例外流程、误报处理培训 | platform-security | 2026-12-18 |
| P2–P5 | 平台/身份/网络/数据四类前置的验证证据（E-4） | platform-security / identity-security / network-security | 2027-03-31 |

## 残余风险

- RR-1 准入链被绕过（静态 Pod/启动参数/直写 etcd）——H-1 巡检与审计告警；失效即暂停上线。
- RR-2 12 条 unmodeled 承担控制证据停在 E0/E1——本卡补偿控制表逐条 Owner，2027-03-31 前升 E2，期间保持 `conditional`。
- RR-4 strict 策略误伤平台关键组件——staging 误拒演练 + 命名空间例外 + 回滚到 `Warn`（P6）。
- 完整清单见 `proof-certificate.md` §12。

## 下一步

| 动作 | Owner | 截止 |
|---|---|---|
| 建立例外台账并完成首轮双签样例（关闭 deficit ①） | platform-security | 2026-12-18 |
| 执行 staging 误拒与回滚演练（E-4，P6） | sre-runtime | 2026-12-18 |
| 12 条承担控制逐条盘点取证（E-8 至 E-12） | sre-runtime / network-security / identity-security / supply-chain | 2027-03-31 |
| 非作者独立复核并签署（E-7，关闭 deficit ③） | security-architecture-review | 2027-06-30 |
| 季度复审（重跑 `coverage.py --check` 与 `check_case.py`） | platform-security | 2027-03-31 |

## 约束与有效期

- 本决策有效至：**2027-06-30** 或首次审计后（以先到者为准）；到期自动降级为 `defer` 并走复审。
- 生效条件：P1/P6/P7 于 2026-12-18 前完成；未完成则降 `pilot`，不得对外声称已阻断 6 条 modeled。
- 本决策**不**意味着：系统安全、已证明安全、可认证、合规达标、覆盖全部攻击面。6/18 是清单口径，不是系统整体安全覆盖率。
- 变更本决策必须：更新 `meta.json`、`proof-certificate.md` §13、`decision.md`、`lanes/governance.md` 四方一致，并重跑 `python3 scripts/coverage.py --check`。
