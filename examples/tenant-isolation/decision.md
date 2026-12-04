# 决策：跨租户对象存储隔离（conditional / go-with-controls / B）

> **结论先行**：决定以 **O1 最小闭环 + 补偿控制**推进，三维度记录为 **claim_status=conditional、decision=go-with-controls、deficit=覆盖未测量＋三项关键假设仅 E1＋solo I0**；决策建议档位 **decision_grade=B**（档位不是真值等级）。该决定只允许在"模型 + 声明假设"条件下推进，禁止外推为真实系统安全或合规结论；有效期至 **2027-06-04**，三项 deficit 未关闭即降级 pilot/C。

## 1. 决策问题

是否在对象存储访问链路上建立服务端强制的"前缀↔租户"一致性判定，以阻止跨租户读/写/删除？采用 O1（既有网关最小改造）还是 O2（独立 PDP + 后端策略核验）？

## 2. 三维度结论与建议档位

| 维度 | 结论 | 依据 |
|---|---|---|
| claim_status | **conditional** | 模型内 PO-1 至 PO-4 已机器检查（E2 可复算）；真实系统依赖三项关键假设（A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED，证据 E1，按规则评为 B 级）与后端隔离（E0，不支撑结论，转 RR-1），条件未闭环 |
| decision | **go-with-controls** | O1 通过硬约束筛选、加权分 3.60 略高于 O2 的 3.50；以审计告警、配置双人复核、日审兜底，并与补证计划绑定 |
| deficit | **3 项未关闭**：覆盖未测量（0/0，vectors=null）、三项关键假设仅 E1、solo 执行 I0 | 逐项见 §4 C-1~C-5、§5 RR-1~RR-5；数组见 `meta.json` 的 `deficit` |
| decision_grade（决策建议档位，非真值等级） | **B** | 一侧不足且已登记：覆盖未测量（0/0，null）、三项关键假设仅 E1（按规则评为 B 级，无 A 级假设）、solo 执行 I0 未获独立复核 |

## 3. 覆盖缺口

- 本示例**未做威胁向量覆盖测量**：`coverage` 为 modeled=0、total=0、vectors=null，out_of_scope=[]。这是"未测量"而非"全部覆盖"，**任何地方不得把它渲染为百分比或通过率**。
- 模型外未覆盖：读返回内容、错误码、对象存在性、大小、时序、侧信道；后端实现与供应链；策略发布延迟与运维误操作。
- 仓库内的 6/18 属于 Kubernetes 逃逸示例 B 的向量清单，与本 case 无关，禁止混用。

## 4. 前置条件与补偿控制

| ID | 控制 | owner | 验证方式 | 期限 |
|---|---|---|---|---|
| C-1 | 完全中介核验：PEP 入口清单与拒绝日志抽样形成 E2 | platform-security | 目标环境连续两周日志抽样 + 入口清单核对 | 2027-06-04 |
| C-2 | 映射配置双人复核与版本化发布，前缀唯一性检查 | platform-security | 变更记录与配置比对 | 持续，2027-06-04 复审 |
| C-3 | 跨租户拒绝事件告警与日审 | ops | 告警规则 + 值班记录 | 持续 |
| C-4 | 后端隔离复核（参数越权与命名空间边界） | storage-platform | 后端配置复核 / 渗透测试（E2） | 2027-06-04 |
| C-5 | 证据过期与复审：到期未补证自动降级 | governance | 本文件 §6 与 meta.deficit | 2026-12-04 起生效 |

七类前置条件（组织/平台/身份/网络/数据/运维/人员）的完整表见 [proof-certificate.md](proof-certificate.md) §2。

## 5. 残余风险

RR-1 后端隔离未模型化（storage-platform）；RR-2 前缀映射漂移/回收遗漏（platform-security）；RR-3 读内容/错误码/时序/侧信道（security）；RR-4 PEP 性能与单点（platform-security）；RR-5 公开示例证据不能替代目标环境证据（architecture）。每条含触发条件与复审日期，见证明书 §12。

## 6. 下一步与约束有效期

**下一步（按序）**：① 对目标环境执行 C-1、C-4 并更新 E-2/E-3；② 建设威胁向量清单并回填 coverage，重跑 `python3 scripts/coverage.py --check`；③ 非作者独立复核 V1–V5；④ 若 S1 权重上调或出现后端越权事件，重开 O1/O2 对比；⑤ 2027-06-04 复审。

**约束**：本决策仅在声明的模型与假设内成立；不得对外表述为系统安全或合规已获保证；不得以本示例替代目标环境的证据采集。到期未满足 → 决策降级为 pilot（单租户类型试点），重开评审。
