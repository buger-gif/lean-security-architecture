# MCP 委托授权边界评审 · 证明证书

## 0 结论卡

| 字段 | 值 |
|---|---|
| claim_status | conditional：模型内 10 条义务成立 |
| decision | pilot |
| decision_grade | B 级（净收益未测量） |
| 覆盖 | 4/10 个威胁向量有对应定理；measured = false |
| deficit | 9 项（D-01–D-09），到期统一 2027-03-31 |
| 负信息带 | 见下表（6 类） |
| 评审 | 作者自检完成；独立评审未进行 |
| 有效期 | 2027-03-31（到期自动失效） |
| 下一步 | D-01–D-09 全部关闭后重评（见 §14） |

**§0.2 定理速览（5 条）**：grant_owner_bound（Allow 蕴含用户绑定；不证明 Server 自身权限）｜audience_bound（aud 绑定；不证明真实签发）｜not_delegated_of_allow（拒转发；不证明 Server 真实拒绝）｜effect_bounded（能力有界；不证明参数到 effect 映射）｜delegation_depth（深度上限；不证明委托链真实拓扑）；前 10 条仅 propext、回归 5 条无公理。

**负信息带（6 类，与 §7/§9/§10/§12 逐项对账）**

| 类别 | 计数 | Owner / due |
|---|---|---|
| 证明义务未完成 | 0 | — |
| 模型外未覆盖 | 6 | AI 平台负责人 / 2027-03-31 |
| 覆盖未测量 | 1 | 安全运营 / 2027-03-31 |
| 假设未达门槛 | 8 | 各假设 Owner / 2027-03-31 |
| 前置条件缺口 | 7 | 各 Server Owner / 2027-03-31 |
| 反例或高残余风险 | 3（§12 高残余） | AI 平台负责人 / 2027-03-31 |

## 1 主张

本证书在 `lean/Contract.lean` 的 Mcp 判定模型内主张以下五条；模型是 L2（抽象模型 + 机器检查），尚未与真实实现做 refinement，不声称系统安全。判定模型把一次 MCP 委托调用抽象为 `Request` 的七个字段（subject、grantOwner、audience、receiver、effect、delegated、depth）与 `Policy` 的 `grantOf`、`maxDepth`，`check` 是纯函数。

1. **用户绑定（claim-1）**：在 Mcp 判定模型内，`check` 返回 allow 蕴含 `subject = grantOwner`；`subject ≠ grantOwner` 时返回 deny（`Mcp.grant_owner_bound`、`Mcp.subject_binding`）。**边界**：grant 归属由请求字段自报，真实目录绑定与 Server 自身权限不在模型。
2. **audience 绑定（claim-2）**：模型内 allow 蕴含 `audience = receiver`；否则 deny（`Mcp.audience_bound`、`Mcp.audience_binding`）。**边界**：真实 token 的 aud 来源与逐家 Server 校验行为不在模型。
3. **拒绝转发（claim-3）**：模型内 allow 蕴含 `delegated = false`；`delegated = true` 时 deny（`Mcp.not_delegated_of_allow`、`Mcp.passthrough_denied`）。**边界**：Hub/Server 是否真实拒绝转发不在模型。
4. **能力与深度有界（claim-4）**：模型内 allow 蕴含 `permitted (grantOf subject) effect = true` 且 `depth ≤ maxDepth`；否则 deny（`Mcp.effect_bounded`、`Mcp.no_ambient`、`Mcp.delegation_depth`）。**边界**：grant 目录内容、工具真实能力、参数到 effect 的映射不在模型。
5. **覆盖可复算（claim-5）**：威胁向量清单 10 条中 4 条在模型内有对应定理（V1–V4，其中 V1、V4 为部分建模）；6 条未建模（V5–V10）由 §12 承担；本维度**未实测**（measured = false）。**边界**：分母是向量清单而非真实流量，不得作为拦截率引用。

**范围**：`lean/Contract.lean` + `lean/Proof.lean`（15 条定理：10 条证明义务、5 条回归用例）。**不包含**：真实 MCP Server 实现、真实 token 签发、工具真实能力、审批流程、第三方供应链、Hub 被攻破、直连 stdio 场景。**强度等级**：L2（抽象模型 + 全量定理，无 refinement）；本仓上限 L2。**为何够支撑 pilot**：机器检查的是判定逻辑本身，可作为试点前的最小可信基线；不足以支撑生产 go，因为净收益、实测覆盖与关键假设均未验证。

术语见 [术语表](../../references/glossary.md)。

## 2 前置条件

| 编号 | 前置条件 | 谁保证 | 不满足的后果 | 状态 |
|---|---|---|---|---|
| P1 | Hub 按请求签发短期委托 token，并设置 `delegated = false` | 平台团队 | 门③失效，passthrough 可绕 | 设计完成，未实测 |
| P2 | 各 Server 校验 `aud == 自身身份` | 各 Server Owner | 门②失效，token 可跨 Server 重放 | **抽样阅读，未逐家核查** |
| P3 | 各 Server 拒绝 `delegated = true` | 各 Server Owner | 门③失效 | 参考实现阅读，未逐家核查 |
| P4 | grant 目录四眼变更，subject→grant 映射可审计 | 安全运营 | 门①退化为字段自报 | **未完成（E0，D-03）** |
| P5 | 工具目录快照与版本 diff | 平台团队 | V6 无法检测 | **未完成（E0，D-05）** |
| P6 | token TTL ≤15 分钟且不续期 | 平台团队 | 重放窗口放大 | 设计完成，未实测 |
| P7 | 确认流程与代批检测 | 各业务线 | 审批控制被绕 | **未完成（E0，D-06）** |
| P8 | 调用日志保留 ≥180 天 | 安全运营 | 取证与对账不可行 | **部分完成（E0，D-07）** |
| P9 | 第三方 Server 上架评审 | 采购 + 安全 | V5 不可控 | 政策草案，未执行（E0，D-08） |

## 3 设计方案图

```mermaid
flowchart TB
  A[Agent 发起调用] --> B{门① subject = grantOwner}
  B -- 否 --> D1[Deny: 用户绑定失败]
  B -- 是 --> C{门② aud = receiver}
  C -- 否 --> D2[Deny: audience 不匹配]
  C -- 是 --> E{门③ delegated = false}
  E -- 否 --> D3[Deny: 拒 token passthrough]
  E -- 是 --> F{门④ effect ∈ grant 且 depth ≤ maxDepth}
  F -- 否 --> D4[Deny: 能力或深度越界]
  F -- 是 --> G[Allow: 放行至 MCP Server]
  G --> H[审计日志 + SIEM]
```

## 4 目标映射

| 不变量 | 目标 | 控制 | 模型位置 | 状态 |
|---|---|---|---|---|
| I1 无环境权威 | 下游能力必须来自显式 grant | 门④ `permitted (grantOf subject) effect` | PO-07 `no_ambient` | 模型内成立 |
| I2 效果有界 | 副作用 ⊆ 授予能力 ∧ 深度有界 | 门④ 能力与深度联合判定 | PO-08 `effect_bounded`、PO-09 `delegation_depth` | 模型内成立 |
| I3 委托链可验证 | 每请求带 issuer/aud/sub/资源绑定 | 门①②③ | PO-03/04/05/06 | 模型内成立（字段层） |
| — | 覆盖可复算 | 向量清单 + coverage 脚本 | `vectors/mcp-threats.yaml` | 4/10，未实测 |

V1→PO-01/02；V2→PO-03/04；V3→PO-05/06；V4→PO-07/08/09；V5–V10 无对应定理（§9）。

## 5 现行条件

- 观察对象：企业统一 MCP Hub（网关）、6 个已知 MCP Server（GitHub、数据库、工单、CI、搜索、日历）。
- 纳管现状：统一网关纳管 3 个；另有 3 个通过 stdio 直连 Agent，**未纳管**（对应 V9）。
- 现行版本：MCP 规范 2025-06-18（Server、Client、Authorization 章节）。
- 关键配置：Server 校验 aud、拒绝 delegated、工具白名单、出站 egress 策略。
- 数据：本次未采集真实调用流量；所有成本与拒绝率数字均为设计估算。

## 6 模型与边界

模型在 `lean/Contract.lean`（namespace `Mcp`）：`Capability`（readRepo/writeRepo/readDb/writeDb/adminTool）、`Grant`（5 个布尔）、`Request`（7 字段）、`Policy`（`grantOf : Nat → Grant`、`maxDepth`）、`Decision`（allow/deny）、`permitted`、`check`。

**模型能区分的世界**：`subject ≠ grantOwner`、`audience ≠ receiver`、`delegated = true`、`depth > maxDepth`、`permitted (grantOf subject) effect = false` —— 这些输入下 `check` 必为 deny。

**模型不能区分的世界（结论不得外推）**：Server 自身权限与是否真实转发；真实 token 的 sub/aud 来源；参数到 effect 的映射与工具真实能力；审批人身份与代批；Hub 被攻破；第三方 Server 行为与供应链；stdio 直连；grant 目录治理状态；真实流量下的误拦率。

因此本证书只说「在这些请求字段取值下判定为 deny」，不说「攻击路径在生产被阻断」。模型内的 15 条定理均为判定函数定义内的性质；`by decide` 的 5 条是回归用例，不是新的安全性质。

**主要失败类**：F2 授权内滥用主导（合法 grant 被诱导代行/内鬼越权），F3 欺骗性授权与 F4 非预期次要，F1 未授权侵入部分由四道门覆盖（失败类表见 `threat-model.md` §4.1）。按治理型保证规则，F2–F4 不得写成证明型「挡住/不会发生」，故 **claim_status 最高 conditional、decision_grade 最高 B**（本 case 现值 conditional / B）。

## 7 假设账本

| ID | 假设 | 证据等级 | 谁保证 | 失效后果 | Owner |
|---|---|---|---|---|---|
| A-01 | Hub 按 sub 签发 token 且 aud 绑定真实接收方 | E0（设计走读，无工件） | 平台团队 | 门①②退化为字段自报 | AI 平台负责人 |
| A-02 | Server 校验 aud 并拒绝 aud 不匹配 | E0（抽样阅读，未逐家核查） | 各 Server Owner | 门②失效 | 各 Server Owner |
| A-03 | grant 目录四眼且 subject→grant 可审计 | E0 | 安全运营 | 门①退化为自报 | 安全运营负责人 |
| A-04 | Server 拒绝 `delegated = true` | E0（参考实现阅读） | 各 Server Owner | 门③失效 | 各 Server Owner |
| A-05 | 工具目录有版本快照且变更可 diff | E0 | 平台团队 | V6 不可检测 | 平台团队负责人 |
| A-06 | 确认流程不可代批且可抽检 | E0 | 各业务线 | V8 不可检测 | 各业务线负责人 |
| A-07 | 日志保留 ≥180 天且可回溯 | E0（部分核查） | 安全运营 | 取证不可行 | 安全运营负责人 |
| A-08 | 第三方 Server 上架评审执行 | E0 | 采购 + 安全 | V5 不可控 | 采购负责人 |

**E0 项**：A-01–A-08 全部为 E0，分别对应 D-01–D-08（见 meta.deficit，统一 due 2027-03-31）；这是 claim_status = conditional 的直接来源。

**降级规则**：A-01/A-02 失效 → 立即 no-go 并 24 小时内复审；A-03 失效 → claim-1 降为 asserted、decision 降为 defer；A-04 失效 → claim-3 降为 asserted；A-06/A-08 失效 → 对应残余风险升级、生产推进冻结；A-07 失效 → 取证与 MTTD 未定值，暂停 pilot 扩展。

## 8 证明义务

| 编号 | 义务 | 定理 | 结果 |
|---|---|---|---|
| PO-01 | subject 与 grant 归属不一致时 deny | `subject_binding` | ✅ 已证 |
| PO-02 | allow 蕴含 subject = grantOwner | `grant_owner_bound` | ✅ 已证 |
| PO-03 | aud 与接收方不一致时 deny | `audience_binding` | ✅ 已证 |
| PO-04 | allow 蕴含 aud = receiver | `audience_bound` | ✅ 已证 |
| PO-05 | delegated = true 时 deny | `passthrough_denied` | ✅ 已证 |
| PO-06 | allow 蕴含 delegated = false | `not_delegated_of_allow` | ✅ 已证 |
| PO-07 | grant 未覆盖的能力 deny（无环境权威） | `no_ambient` | ✅ 已证 |
| PO-08 | allow 蕴含能力在 grant 内（效果有界） | `effect_bounded` | ✅ 已证 |
| PO-09 | 深度超限时 deny | `delegation_depth` | ✅ 已证 |
| PO-10 | 四道门全部通过即 allow（完备性） | `allow_of_all` | ✅ 已证 |
| R1 | 只读 grant + 写请求 → deny | `read_only_denies_write` | ✅ 回归 |
| R2 | 只读 grant + 读请求 → allow | `read_only_allows_read` | ✅ 回归 |
| R3 | 空 grant 一律 deny | `empty_policy_denies` | ✅ 回归 |
| R4 | ops grant 不含 adminTool，管理请求 deny | `ops_denies_admin` | ✅ 回归 |
| R5 | 读请求被转发 → deny | `delegated_read_denied` | ✅ 回归 |

合计 10 条证明义务 + 5 条回归 = 15 条定理；`lake build` 通过，`gen_axiom_audit.py --check` 显示前 10 条仅依赖 `propext`、后 5 条零公理（均在白名单内）。`Mcp.allow_of_all` 等 4 条 `rfl`/`simp` 级证明只证模型映射，不证实现。

**证据边界（突变实验，N1）**：PO 集只约束门序与字段条件，**不约束 `permitted` 的能力语义**——把 `permitted` 改为恒真后 10 条 PO 仍通过编译，只有回归 R1/R3/R4 失败；能力语义由 R1/R3/R4 与 grant 目录治理（A-03、D-03）承担，不得把 10 条义务读成「能力已被证明有界」。

## 9 覆盖性论证

覆盖分母为威胁向量清单 `vectors/mcp-threats.yaml`（版本 0.1.0，sha256 `f6d78b562f05dc7159fd48df27edcec0e72a0ab51a3dae042dc149b55137585d`），共 10 条：**建模 4 条（V1–V4，其中 V1、V4 在 vectors 中标记 `partial: true`）、未覆盖 6 条（V5–V10）**。`meta.coverage.measured = false`（显式声明，无真实流量实测）；`coverage.py --check` 输出 4/10；不得引用为拦截率或 100% 覆盖。

| 向量 | 是否建模 | 对应定理或承担方 |
|---|---|---|
| V1 confused deputy | 部分建模 | PO-01/02（仅请求字段；Server 自身权限不在模型） |
| V2 aud 复用 | 建模 | PO-03/04 |
| V3 passthrough | 建模 | PO-05/06 |
| V4 参数注入/超深 | 部分建模 | PO-07/08/09（参数到 effect 映射不在模型） |
| V5 第三方供应链 | 未建模 | §12 残余风险 1；P9/A-08 补偿 |
| V6 版本漂移 | 未建模 | §12 残余风险 4；P5/A-05 补偿 |
| V7 工具描述注入 | 未建模 | §12 残余风险 5；目录签名补偿 |
| V8 审批代批 | 未建模 | §12 残余风险 6；P7/A-06 补偿 |
| V9 直连 stdio | 未建模 | §12 残余风险 2；终端基线 + 出口 ACL |
| V10 恶意 Server 回传 | 未建模 | §12 残余风险 5；参数脱敏 + egress |

未覆盖项不进入「已证明」范围；覆盖未测量（measured = false），不得引用为拦截率或 100% 覆盖。

## 10 反例尝试

1. **Hub 被攻破**：模型字段可全部伪造，判定层只剩审计。属模型外，归入 §12 高残余风险；未反驳定理（定理只约束输入字段语义）。
2. **工具实现与声明不一致**：模型没有「工具真实能力」变量；参数注入在模型外仍可越 scope。归入 P4/A-03 与 §12。
3. **审批代批**：审批人代点（估算 0.1 人日，未实测）可绕过审批控制；模型无审批人身份，归入 V8/§12。
4. **TTL 内重放**：估算 0.3 人日（未实测）；门②在模型内拒绝 aud 不匹配，现实依赖 A-01/A-02。
5. **grant 目录越权**：估算 0.5 人日（未实测，需先取得目录写权限）；门①在模型内拒绝 subject ≠ grantOwner，现实依赖四眼（E0）。

未找到能推翻上述 10 条证明义务的反例（在模型字段语义内）；以上现实失效点已归入 §7 假设或 §12 残余风险。

## 11 证据

| 证据 | 类型 | 位置/工件 | 强度 | 日期 |
|---|---|---|---|---|
| 15 条定理构建通过 | 机器检查 | `lean/Proof.lean`；`lake build` 输出 | E2 | 2026-12-06 |
| 公理审计仅 propext/零公理 | 机器检查 | `gen_axiom_audit.py --check --dir lean` 输出 | E2 | 2026-12-06 |
| 向量清单与覆盖一致 | 机器检查 | `vectors/mcp-threats.yaml` sha256 `f6d78b…`；`coverage.py --check` 输出 4/10 | E2 | 2026-12-06 |
| 决策页/证书预算 | 机器检查 | `report_metrics.py --budget` 输出 | E2 | 2026-12-06 |
| MCP 规范对照 | 公开文档 | MCP 2025-06-18 授权章节 | E1 | 2025-06-18 |
| 模型与实现尚未 refinement | 缺口 | 无工件 | E0 | — |
| Server aud 逐家核查 | 缺口 | 仅抽样阅读参考实现，无配置 hash | E0 | — |
| 红队回放 50 条 | 缺口 | 未执行 | E0 | — |
| 误拦率与延迟实测 | 缺口 | 未采集真实流量 | E0 | — |
| 独立评审与接受人签署 | 缺口 | 未进行（待签署 S8） | E0 | — |

## 12 残余风险

| 风险 | 严重度 | 缓解 | 救济（追回/赔付/先例） | 接受人 / 限额 / 到期 |
|---|---|---|---|---|
| V5 第三方 Server 供应链 | 高 | 上架评审、版本钉死、egress 白名单 | 无赔付先例；供应商合同未含赔偿条款，损失自留（限额内） | AI 平台负责人；单起 ≤¥80 万、年累计 ≤¥200 万；2027-03-31 |
| V9 直连 stdio 绕过网关 | 高 | 终端基线、出口 ACL、纳管率考核 | 无第三方可追偿，限额内自留 | 终端安全负责人；同上限额；2027-03-31 |
| Hub 被攻破（模型外） | 高 | 网关加固、最小权限、审计异地留存 | 保险未定、赔付上限未量化；追回依赖司法路径 | AI 平台负责人；同上限额；2027-03-31 |
| V6 版本漂移 / V10 参数回传 | 中 | 目录快照 diff、参数脱敏、出站检测 | 无先例；限额内自留 | 平台团队负责人；单起 ≤¥20 万；2027-03-31 |
| 覆盖未测量、误拦率未知 | 中 | pilot 期采集真实流量与误拦率 | 不适用（治理缺口，非损失事件） | 安全运营负责人；单起 ≤¥10 万；2027-03-31 |
| V7/V8 描述注入与代批 | 中 | 目录签名、双人复核、抽检 | 无先例；限额内自留 | 各业务线负责人；单起 ≤¥10 万；2027-03-31 |

签署未完成（S8）：上表接受人均为**待签署**责任角色，签署后接受记录生效；P50/P90 为业务限额口径，非实测分位。

**制度信任根（F2 主导，四问）**：①规则可执行——门④与 grant 目录四眼（A-03 E0，P4 未完成）；②证据可采信——网关审计 + SIEM（A-07 部分核查，E0）；③处置可落地——撤销授予 ≤5 分钟、轮换 ≤15 分钟（设计目标，未演练）；④损失可承担——单起 ≤¥80 万、年累计 ≤¥200 万（S8 待签署）。按治理型保证 §17，F2 主导下本证书不写「滥用不会发生」，只写能力有界与断点；救济环（追回/赔付先例）未定，为 missing 环。

## 13 结论

### 13.1 A→S 升级验收清单

| 项 | 验收条件 | 当前状态 | 证据指针 | Owner | due |
|---|---|---|---|---|---|
| S1 | 覆盖 measured = true 且分母可复算 | 未达（measured = false） | §9；coverage.py 输出 | 安全运营 | 2027-03-31 |
| S2 | 10/10 向量建模或有登记缺口 | 4/10 | §9；vectors | AI 平台负责人 | 2027-03-31 |
| S3 | 独立评审通过且具名签署 | 未做 | review.md | 安全架构负责人 | 2027-03-31 |
| S4 | 与真实实现的 refinement 关系 | 未做 | 无工件 | 平台团队 | 2027-03-31 |
| S5 | A-01–A-08 达到 E1 以上 | 8 条 E0 | §7；D-01–D-08 | 各 Owner | 2027-03-31 |
| S6 | 红队回放 ≥50 条，拒绝率 ≥90%、误拦率 ≤2% | 未做 | 无工件 | 安全运营 | 2027-03-31 |
| S7 | kill switch 实测通过 | 未演练 | 计划演练 | 平台团队 | 2027-03-31 |
| S8 | 双签与具名接受人签署 | 未做 | review.md 签字；meta.acceptance | AI 平台负责人 | 2027-03-31 |
| S9 | 净收益实测复核为正 | 未测 | §13.2；D-09 | 安全架构负责人 | 2027-03-31 |

### 13.2 净收益与目标达成

**目标达成**

| 目标 | 判据 | 证据 | 状态 |
|---|---|---|---|
| 模型内四道门判定成立 | 10 条义务全证 | §8；lake build | 达成（模型内） |
| 真实请求被阻断 | 实测拒绝率 ≥90% | 无 | 未达 |
| 误拦率可接受 | ≤2% | 无 | 未达 |
| 覆盖可测量 | measured = true | 无 | 未达 |
| 净收益为正 | 实测收益 > 成本 | 无 | 未达（未测量） |

**原始威胁路径（method §1.6.1）**

| 原始威胁路径 | 现状（O0）结果 | 本方案（pilot）结果 | 净收益 |
|---|---|---|---|
| confused deputy（Server 自身权限） | 可执行 | pilot 无用户绑定，未阻断；证书 §1 仅为模型内条件陈述 | 未测量（仅成本抬升，不构成正收益） |
| token passthrough | 可执行 | 模型字段层 deny | 未测量 |
| aud 重放 | 可执行 | 模型字段层 deny（依赖 A-01/A-02） | 未测量 |
| 参数注入越 scope | 可执行 | 部分（参数到 effect 映射不在模型） | 未测量 |

**代价**

| 代价项 | 数值 | 状态 |
|---|---|---|
| 试点交付成本 | 2 人月（估算） | 未实测 |
| 目标形态成本 | 5 人月（估算） | 未实测 |
| 误拦成本 | 未知 | 未测 |
| 性能延迟 | 未测 | 未测 |

**净收益结论**：未测量。按 method §1.6.1 规则「只增加攻击成本不算正收益，零收益或未证最高 B 档」，本 case 最高 B 档，decision 只能 pilot 或 defer；本次取 pilot。

## 14 复审条件

- 任一假设 A-01–A-08 失效或证据等级变化：24 小时内复审，必要时降为 defer。
- 任一 D-01–D-09 到期未关闭（2027-03-31）：自动降为 defer，生产推进冻结。
- MCP 规范或 Server 版本变更：30 天内重跑覆盖与审计。
- 实测：拒绝率低于 90% 或误拦率高于 2%、TTL 实测超过 15 分钟、kill switch 失败或超 30 分钟：停止试点并 24 小时内复审。
- 定期复审：2027-03-31（到期）；证书有效期至 2027-03-31，到期自动失效并退回 defer。
