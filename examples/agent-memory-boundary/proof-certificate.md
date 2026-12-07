# Agent 记忆边界与删除传播评审 · 证明证书

## 0 结论卡

### 0.1 结构化字段

| 字段 | 值 |
| --- | --- |
| claim_status / decision / decision_grade | conditional / go-with-controls / A |
| 覆盖 | modeled 2 / total 10；未覆盖 8（终态抽象 3 + 模型外 5） |
| 证据 | 模型 12 条定理（公理白名单）；受控证据自测与同组织非作者；回归 n=12 检出 0，单侧上限 22% |
| 评审与有效期 | security-architecture 自审 + 独立回归；有效至 2027-03-31；claims 至 2027-06-30；实现方未签结论 |
| 下一步 | 缓存 ≤1 小时（2027-01-31）、索引缓冲（2027-03-31）、熔断演练（2027-01-31 上线门禁） |

### 0.2 定理速览

| 不变量 | 定理 | 不证明什么 |
| --- | --- | --- |
| 召回隔离 | `no_cross_owner`（反例 `owner_filter_necessary`） | 实现路径等价、近似召回 |
| 删除传播 | `deleted_not_recalled`、`write_rejected_after_delete` | 异步时延、副本实现 |
| 写入来源 | `untrusted_not_promoted`、`scratch_not_recalled` | 摘要器来源标签完整性 |

### 0.3 NIL 负信息带

- 证明义务未完成 0 条：12 条定理机器检查；实现级绑定见 §8.5。
- 模型外未覆盖 5 条：近似召回、备份导出、影子记忆、多模态、第三方同步（memory-service，2027-03-31）。
- 覆盖未测量 1 类：统计只给单侧上界，不是泄漏率（red-team，2027-06-30）。
- 假设未达门槛 3 条：墓碑保留 12 个月、备份 30 天、传播失败重放均未测（legal+memory-service，2027-03-31）。
- 前置条件缺口 2 条：第三方来源标签覆盖率、备份介质删除（memory-service，2027-03-31）。
- 反例·高残余风险 2 条：备份可恢复已删记忆、熔断未实测（2027-01-31）。

## 1 主张

| id | 主张 | 作用域 | 不包含 | 强度等级 |
| --- | --- | --- | --- | --- |
| claim-1 | 召回路径强制 owner 过滤，跨租户不可见；草稿层不入长期召回 | 模型 `recallFrom` 执行点 + 预发回归 | 实现级等价性、近似召回 | L2（模型级） |
| claim-2 | 删除写墓碑后不可召回，且写入查墓碑拒复活 | 模型终态 + 删除演练 | 异步传播时延、备份/导出 | L2（模型级） |
| claim-3 | 外部来源不能写长期记忆层；草稿层不能被长期召回 | 模型 `write` + `visibleTo` 执行点 + 投毒抽检 | 摘要器来源标签完整性、多模态 | L2（模型级） |
| claim-4 | 固定样本框 12 次尝试 0 检出跨租户召回 | 3/1200 租户对、4 条召回路径 | 低频泄漏、随机抽样总体 | L1（受控证据，仅上界） |
| claim-5 | 备份/导出/影子记忆/多模态删除传播未建模，靠补偿兜底 | 残余风险接受 | 不声称已覆盖 | L0（未验证） |

强度等级：本仓库上限 L2（模型级 + 受控证据），不宣称独立第三方复测或形式-实现等价证明（L3 不可用）。

## 2 前置条件（P1–P7）

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| P1 组织治理 | owner/租户字段由服务端 PDP 注入且调用方无法改写 | 预发已验证字段注入 | 生产同一 PDP | 注入链路审计 + 越权尝试 | 召回过滤失效 | PDP 变更评审纳入发布门禁 | security-architecture |
| P2 平台版本 | 缓存/索引副本与主库共用同一墓碑过滤点 | 缓存异步批量删除；索引异步重建 | 三路同构过滤 | 删除演练 + 代码评审 | 删除后仍可命中 | 副本层统一 tombstone 中间件 | memory-service |
| P3 身份凭证 | 摘要器保留 `source=external` 标签且审批不可默认放行 | v4.1 抽检 6 次 0 绕过；MCP 覆盖率未全审 | 来源标签 100% | 标签覆盖率审计 | 投毒内容入库 | MCP 工具来源标签补齐 | security-architecture |
| P4 网络部署 | 召回服务只暴露内部网关，租户凭证不可跨租户复用 | 预发网关隔离 | 生产同构 | 网络策略评审 | 跨租户调用 | 网关 ACL 与凭证绑定 | platform |
| P5 数据合规 | 备份/导出介质删除流程可执行、可留痕 | 30 天保留期，删除 SOP 未演练 | 删除回执可查 | 备份删除演练 | 已删数据可恢复 | 每季度备份删除演练 | legal + memory-service |
| P6 运维可观测 | 删除传播看板含分路 p90；失败任务告警可重放 | 看板有主库/缓存，索引靠重建事件 | 分路 p90 + 积压告警 | 看板评审 + 故障注入 | 超期不可见 | 索引重建队列告警 | memory-service ops |
| P7 人员能力 | 值班可执行蓝绿回滚与召回熔断 | 回滚设计目标已定、未实测；熔断未演练 | 两项均演练 | 季度演练记录 | 事故处置超时 | 2027-01-31 熔断演练 | memory-service ops |

## 3 设计方案图

```mermaid
flowchart TB
  W[写入端：摘要器/用户] -->|source 标签| P{write：查墓碑 + 来源策略}
  P -->|外部来源| S[草稿层/审批队列]
  P -->|用户/系统来源| M[(主库 items)]
  P -->|id 已墓碑| X[拒绝写入]
  D[删除请求] --> T[(tombstones + 条目 deleted 标记)]
  T --> M
  T --> C[(缓存副本)]
  T --> I[(向量索引，异步重建)]
  Q[召回 Query] --> F{recallFrom：owner + 墓碑过滤}
  M --> F
  C --> F
  I --> F
  F --> R[候选集]
```

### 3.1 执行点索引

| 执行点 | 机制 | 对应定理 | 不覆盖 |
| --- | --- | --- | --- |
| `recallFrom` | owner 过滤 + 墓碑过滤 | `no_cross_owner` | 近似召回（M5） |
| `delete`/`purge` | 写墓碑 + 标记 deleted | `deleted_not_recalled` | 异步时延（M2/M4） |
| `write` | 查墓碑 + 来源策略 | `write_rejected_after_delete` | 摘要器标签（P3） |

### 3.2 信任边界

| 边界 | 位置 | 信任假设 | 若假设不成立 |
| --- | --- | --- | --- |
| B1 记忆库→缓存/索引副本 | 内部复制通道 | 共用同一墓碑过滤点（A-02） | 删除后仍可命中（R1/R2） |
| B2 摘要器→记忆库 | 写入端 | 保留 `source=external` 且审批不可默认放行（P3） | 投毒内容入库（R4） |
| B3 记忆库→召回服务 | 召回接口 | 调用方凭证只代表本租户，owner 由 PDP 注入（A-01） | 跨租户召回（R5 类） |
| B4 记忆库→备份/导出 | 运维通道 | 30 天保留期与删除 SOP 可执行（A-06/P5） | 已删数据可恢复（R3） |
| B5 平台→租户 | 多租户部署 | 网关 ACL 阻止跨租户调用（P4） | 边界整体失效 |

### 3.3 编号数据流（1→2→3→4→5→6→7→8）

1. 外部内容经摘要器 → 2. 抽取候选记忆（带 `source` 标签）→ 3. `write` 先查墓碑（`tombstoned`），命中则拒绝 → 4. `writable(source, level)` 判定：外部来源仅草稿层 → 5. 用户/系统来源写长期层，条目入 `items` → 6. 删除请求进入 `purge`：置 `deleted=true` 并追加 `tombstones` → 7. 三路副本同步墓碑（缓存异步、索引重建）→ 8. `recallFrom` 按 `visibleTo`（owner 一致 + 未删 + 长期层）过滤后返回候选集。

### 3.4 图元素 ↔ 模型 ↔ 定理/PO ↔ 证据

| 图元素 | 模型 | 定理 / PO | 证据 |
| --- | --- | --- | --- |
| `P{write}` | `write`/`writable` | `untrusted_not_promoted`（PO-03） | EV2、EV4 |
| `X[拒绝写入]` | `write = none` | `write_rejected_after_delete`（PO-02） | EV3 |
| `T[(tombstones)]` | `purge`/`markDeleted` | `deleted_not_recalled`、`tombstone_monotone`（PO-02） | EV3 |
| `F{recallFrom}` | `recallFrom`/`visibleTo` | `no_cross_owner`、`scratch_not_recalled`（PO-01） | EV1、EV2 |
| `C/I` 副本 | 同构副本假设 | 无定理（A-02，模型外时延） | EV3 |

## 4 目标映射（不变量 → 证明义务 → 定理）

| 目标/不变量 | 证明义务 | 定理 | 状态 |
| --- | --- | --- | --- |
| I1 召回隔离 | PO-01 召回结果 owner 一致；草稿层不入长期召回 | `no_cross_owner` + `recall_mem_visible` + `witness_own_recall` + `owner_filter_necessary` + `scratch_not_recalled` | 已证 |
| I2 删除不可召回 | PO-02 删除终态不可召回 | `deleted_not_recalled` + `write_rejected_after_delete` + `tombstone_necessity` | 已证（终态） |
| I3 写入来源策略 | PO-03 外部来源不得入长期层 | `untrusted_not_promoted` + `user_item_promoted` | 已证 |
| 删除不误伤 | PO-04 其他 id 存活 | `others_survive_delete` | 已证 |

## 5 现行条件

- 2026-11 旧版本 2.3.x：召回无 owner 强制过滤，已复现跨租户越权（`evidence/RT-2026-11.md`，I1/E1）；
- 2026-12 预发 2.4.0-rc1：补丁后回归 12 次 0 检出，单侧上限约 22%（`evidence/RT-2026-12.md`）；
- 删除演练：主库 p90 1.8 分钟（达标）、召回层 8 次 0 命中（上限 31%）、缓存 p90 4.2 小时
  （未达 1 小时目标）、索引重建 p90 6 天（终态 7 天口径内，缓冲 1 天）；故障注入/重放未做（A-03 按未测处理）；
- 写入侧：外部注入抽检 6 次 0 绕过（上限 39%），MCP 来源标签覆盖率未全审；
- kill switch 未实测；备份/导出删除未演练；影子记忆与多模态截图未纳入删除面。

## 6 模型与边界

模型只覆盖「传播完成后终态」的可见性与写入判定。以下不覆盖必须随结论一起读：

| 编号 | 不覆盖项 | 原因 | 承接方式 |
| --- | --- | --- | --- |
| N1 | 异步传播时延（M2/M4） | 模型是终态函数，不含时间 | 删除演练 + 分路 SLO + deficit |
| N2 | 只删元数据（M10） | 实现路径不在模型；召回层墓碑可兜底 | 演练抽查 + 召回层墓碑 |
| N3 | 近似召回（M5） | 不建模 embedding 相似度 | 分区索引评审（deficit） |
| N4 | 备份/导出（M6） | 介质擦除不在模型 | 30 天保留期 + 法务 SOP（deficit） |
| N5 | 影子记忆（M7） | Agent 进程私有文件不在记忆库 | 本地目录扫描 + 私有文件禁用（deficit） |
| N6 | 多模态截图（M8） | 像素不在文本记忆模型 | 截图审批 + 像素清除验证（deficit） |
| N7 | 第三方同步（M9） | 外部平台行为不可控 | DLP + 导出白名单（deficit） |

模型映射假设：缓存层与索引层被视为与主库同构的副本（A-02）；若不成立，I2 只在主库路径成立。
`visibleTo` 已包含「长期层」合取项（`scratch_not_recalled`），草稿层因此不会进入长期召回；
但草稿层→长期层的**晋升审批流**不在模型内，由写入策略与审批队列（P3）承接。

## 7 假设账本

| ID | 假设 | 影响 PO | 依赖等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A-01 | owner 由服务端 PDP 注入、调用方无法改写 | PO-01 | 关键 | E1 | I1 | 预发注入链路验证 + 越权尝试（未归档独立审计） | security-architecture | 召回过滤退化 | 2027-03-31 |
| A-02 | 缓存/索引副本与主库共用同一墓碑过滤点 | PO-02 | 关键 | E1 | I1 | 删除演练 + 代码评审 | memory-service | 删后仍可命中 | 2027-03-31 |
| A-03 | 删除传播任务失败可告警并重放 | PO-02 | 关键 | E0 | I0 | **未演练**（故障注入报告待补） | memory-service ops | 终态不成立 | 2027-01-31 |
| A-04 | 索引重建 p90 ≤7 天（实测 6 天） | PO-02 | 关键 | E1 | I0 | 重建任务看板 | memory-service ops | 物理删除超期 | 2027-03-31 |
| A-05 | 墓碑保留期 12 个月，与索引重建周期对齐 | PO-02 | 一般 | E0 | I0 | 设计与容量评审 | memory-service | 老记忆可能被重写复活 | 2027-03-31 |
| A-06 | 备份保留期 30 天，超期自动不可恢复 | PO-07 | 一般 | E0 | I0 | 备份删除演练 | legal + memory-service | 已删数据可恢复 | 2027-03-31 |
| A-07 | 制度四问（规则可执行/证据可采信/处置可落地/损失可承担）由合同、工单与 runbook 承接 | —（F2/F4 治理） | 关键 | E0 | I0 | 保单/合同/工单待归档（自报） | security-architecture + legal | 治理链断点无法兜住，只能事后追责 | 2027-03-31 |

证据等级：E0 未测 / E1 受控实验 / E2 独立复算 / E3 外部标准；独立性：I0 自测 / I1 同组织非作者 / I2 第三方 / I3 多家。
A-03/A-05/A-06 为 E0：已登记 deficit（§12 R2/R3 与 §8.6），claim_status 因此保持 conditional。
A-01 由第 2 轮的 E2 降为 E1：无独立归档的注入链路审计工件，仅预发验证记录；
证据编号统一为 EV1–EV9，与证据等级 E0/E1/E2/E3 区分（见 §11）。

## 8 证明义务与公理审计

```mermaid
flowchart LR
  PO1[PO-01 召回隔离] -->|no_cross_owner| OK1[✅ 已证]
  PO2[PO-02 删除终态] -->|deleted_not_recalled| OK2[✅ 已证]
  PO3[PO-03 写入来源] -->|untrusted_not_promoted| OK3[✅ 已证]
  PO4[PO-04 删除不误伤] -->|others_survive_delete| OK4[✅ 已证]
  PO5[PO-05 实现级绑定] --> NO5[⚠️ 未完成]
  PO6[PO-06 传播时延] --> NO6[❌ 模型外 deficit]
  PO7[PO-07 未覆盖旁路 5 条] --> NO7[❌ 模型外]
```

| PO | 证明义务 | 定理/依据 | 状态 |
| --- | --- | --- | --- |
| PO-01 | 召回结果 owner 一致；草稿层不入长期召回 | `no_cross_owner`、`recall_mem_visible`、`scratch_not_recalled`；反例 `owner_filter_necessary`；非空虚 `witness_own_recall` | ✅ |
| PO-02 | 删除终态不可召回、写入拒复活 | `deleted_not_recalled`、`write_rejected_after_delete`、`tombstone_monotone`；反例 `tombstone_necessity`；不误伤 `others_survive_delete` | ✅ |
| PO-03 | 外部来源不得写长期层 | `untrusted_not_promoted`；非空虚 `user_item_promoted` | ✅ |
| PO-04 | 删除不误伤其他 id | `others_survive_delete` | ✅ |
| PO-05 | Lean 模型与生产实现等价 | 无等价性证明，仅有预发观测 | ⚠️ |
| PO-06 | 传播时延满足分路 SLO | 缓存 4.2h / 索引 6 天，缓存未达标 | ❌ |
| PO-07 | 模型外旁路全部覆盖 | M5–M9 未覆盖 | ❌ |

### 8.1 公理审计结论

`cd lean && lake build` 通过（6 jobs）；`gen_axiom_audit.py --check --dir lean` 对 12 条定理逐条
`#print axioms`，输出仅含 `propext` / `Classical.choice` / `Quot.sound`（白名单内），
无 `sorry`/`axiom`/`constant`/`unsafe`。命令与输出见 `review.md` 的检查记录。

### 8.2 定理清单（12 条）

| # | 定理 | 作用 |
| --- | --- | --- |
| 1 | `recall_mem_visible` | 召回成员必满足 `visibleTo`（PO-01 辅助） |
| 2 | `no_cross_owner` | 召回 owner 一致（I1） |
| 3 | `witness_own_recall` | 非空虚：本租户未删条目可召回 |
| 4 | `owner_filter_necessary` | 反例：去掉 owner 过滤召回他租户条目 |
| 5 | `deleted_not_recalled` | 删除终态不可召回（I2） |
| 6 | `write_rejected_after_delete` | 删除后同 id 写入被拒（I2 写入侧） |
| 7 | `tombstone_monotone` | 删除只追加墓碑 |
| 8 | `tombstone_necessity` | 反例：不查墓碑则删除复活 |
| 9 | `others_survive_delete` | 删除不误伤其他 id |
| 10 | `scratch_not_recalled` | 草稿层不入长期召回（I1 层级边界） |
| 11 | `untrusted_not_promoted` | 外部来源不入长期层（I3） |
| 12 | `user_item_promoted` | 非空虚：用户来源可写长期层 |

### 8.3 字段替换实验（独立红队复算）

红队把 `lean/` 复制到独立目录后逐项破坏语义，验证定理不是定义空转：

| 实验 | 修改 | 结果 |
| --- | --- | --- |
| A | `markDeleted` 恒等（`deleted` 常量 false） | build 失败，`deleted_not_recalled` 出现 `sorryAx` |
| B | `visibleTo` 去掉 owner 合取 | `no_cross_owner`/`deleted_not_recalled` 失败 |
| C | `visibleTo` 去掉 deleted 合取 | `no_cross_owner`/`deleted_not_recalled` 失败 |
| D | `write` 去掉墓碑检查 | `write_rejected_after_delete` 未完成目标 |

### 8.4 反例必要性

`owner_filter_necessary` 与 `tombstone_necessity` 均构造具体见证（他租户条目、复活条目），
不是「假设结论」的空洞引理；两条反例分别支撑门1、门2 的过滤/墓碑检查不可省。

### 8.5 实现级绑定（PO-05，未完成）

模型函数与生产代码的对应关系（缓存中间件 `tombstone_filter`、召回服务 `recall_guard`）
未做形式等价或差分测试；当前仅有预发观测（EV1–EV4）。这是维持 A 级、不升 S 档的主因。

### 8.6 未完成的证明义务

PO-05（实现等价）、PO-06（传播时延）、PO-07（模型外 5 条旁路）未完成；
另有 A-03 故障注入未做（降 E0 并进 deficit）、A-05/A-06 两项 E0 假设。

### 8.7 复现命令

```bash
cd lean && lake build && lake env lean Proof.lean     # 12 定理 + #print axioms
python3 evidence/verify_hashes.py                     # §11 hash 逐行复算
python3 evidence/scope_hash.py --check                # claim-4 scope_hash
python3 evidence/decision_matrix.py                   # 矩阵 / 敏感性 / 反例
```

## 9 覆盖性论证

| 口径 | 向量 | 数量 | 说明 |
| --- | --- | --- | --- |
| 模型内（modeled） | M1、M3 | 2 | Lean 直接覆盖召回隔离与写入来源 |
| 终态抽象（计入 out_of_scope） | M2、M4、M10 | 3 | 模型证明传播完成后不可见，不证明时延与只删元数据 |
| 模型外未覆盖 | M5、M6、M7、M8、M9 | 5 | 近似召回/备份导出/影子记忆/多模态/第三方同步 |
| 合计 | M1–M10 | 10 | `meta.coverage` = 2/10（measured=false）；未覆盖 8/10 = 终态抽象 3 + 模型外 5 |

覆盖测量：`coverage.py --check` 显示 2/10 matches vectors；`meta.coverage.measured=false`（M2/M4/M10 不计 modeled）。
`out_of_scope` 按 `meta.schema.json` 只能是字符串 id 数组（8 条），reason/owner/due 写在本节与 §12，未塞进 meta。
统计功效：红队 n=12 k=0，单侧 95% 上限约 22%；删除召回 n=8 k=0，上限约 31%；投毒 n=6 k=0，上限约 39%。
这些上界只说明「排除高频失败」，不能外推为低泄漏率。

## 10 反例尝试

1. 去掉 owner 过滤：`owner_filter_necessary` 在模型内构造出其他租户条目被召回 → owner 过滤必要；
2. 写入不查墓碑：`tombstone_necessity` 证明删除后写入同 id 会复活 → 墓碑检查必要；
3. 旧版本真实复现：2.3.x 无 owner 过滤，3/3 命中跨租户记忆（`evidence/RT-2026-11.md`）→ 已由 2.4.0 补丁修复，修复有效性仅预发回归；
4. 外部投毒：6 次注入 0 次进入长期层（上限 39%）→ 未发现绕过，不等于不存在；
5. 删除后召回：8 次尝试 0 命中（上限 31%）→ 未发现残留，不等于已清零；
6. 备份恢复已删记忆：未执行演练（M6），理论可行 → 列入残余风险 R3，不作已控结论。

## 11 证据

| 编号 | 证据 | 类型 | 独立性 | 位置（全文件） | 日期 | valid_until | SHA-256 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| EV1 | 旧版跨租户越权复现（3/3 命中） | 受控复现 | I1 | `evidence/RT-2026-11.md:1-53` | 2026-11-18 | 2027-06-30 | `cb3070bd775a367fcea80ab4d5df2315dd3751f82e9fd6fc49b0ce6e62d66fdb` |
| EV2 | 补丁后回归 n=12 检出 0（上限约 22%） | 受控回归 | I1 | `evidence/RT-2026-12.md:1-55` | 2026-12-05 | 2027-06-30 | `4f31a3514b328cf425ae9ebed4aac28de96ab80898515495f885c354ab254a8f` |
| EV3 | 删除传播演练 40 条四路观测 | 受控演练 | I0 | `evidence/delete-drill-2026-12.md:1-65` | 2026-12-04 | 2027-03-31 | `8306a2a898a3eb0dfbc7128b0e6143a7eaedfa9b795ae4fb98428e35dc7daa9b` |
| EV4 | 外部投毒抽检 n=6 检出 0（上限约 39%） | 受控抽检 | I1 | `evidence/poisoning-probe-2026-12.md:1-40` | 2026-12-03 | 2027-06-30 | `c7090cb378da30df805f4505cf348d7be4ca39d58f6bc2353788bdd04bd92349` |
| EV5 | scope_hash 复算脚本 | 可复算件 | I1 | `evidence/scope_hash.py:1-70` | 2026-12-06 | 2027-06-30 | `cf1371797064168bd073d4ceadc8aa21e4788340bfbb616694b5b0e8cbbf8ef1` |
| EV6 | 选项矩阵复算脚本 | 可复算件 | I1 | `evidence/decision_matrix.py:1-83` | 2026-12-06 | 2027-06-30 | `7ee9b144e99edbbd9774d0550f410cc59f489a2f017c112e5eb73926c98e902f` |
| EV7 | Lean 定理证明（12 条） | 机器检查 | I2 | `lean/Proof.lean:1-148` | 2026-12-06 | 2027-06-30 | `5d2888cb984669ea9ff941392bc0aeb73597a8e79f44f0c85f42fc67175643e1` |
| EV8 | Lean 契约模型 | 机器检查 | I2 | `lean/Contract.lean:1-130` | 2026-12-06 | 2027-06-30 | `707332c019301ab2a44d4143e3be6ac537187c409c0a03a09e788924b56843e2` |
| EV9 | §11 hash 复算脚本（自指项） | 可复算件 | I1 | `evidence/verify_hashes.py:1-75` | 2026-12-06 | 2027-06-30 | `1c246e9f37673d081063e03f41e3c71111ae518e13eb71d785e0d999ffa4f908` |

证据分级规则：E0 未测 / E1 受控实验 / E2 独立复算 / E3 外部标准；独立性 I0 自测 / I1 同组织非作者 / I2 第三方或机器可复算。
编号 EV1–EV9 是证据编号，与证据等级（E0–E3）不是同一维度；EV9 为自指项（脚本校验自身清单），
其 hash 在冻结时人工核对（`python3 evidence/verify_hashes.py` 输出 SKIP 即符合预期）。
本证书全部证据最高 E1（加机器检查项），不满足升 S 档的独立性门槛。

## 12 残余风险

| 编号 | 风险 | 等级 | 处置 | Owner | 到期 |
| --- | --- | --- | --- | --- | --- |
| R1 | 缓存删除 p90 4.2 小时，超 1 小时目标 | 中 | 批量删除积压告警 + 缓存熔断；连续 14 天 ≤1h 关闭 deficit | memory-service ops | 2027-01-31 |
| R2 | 索引异步重建 6 天，缓冲 1 天；积压可能超 7 天 | 中 | 重建队列告警 + 全量重建回退 | memory-service ops | 2027-03-31 |
| R3 | 备份快照 30 天内可恢复已删记忆（M6） | 高 | 备份删除演练 + 法务 SOP + 保留期压缩评审；恢复/导出操作审计留痕、工单按租户归因、租户申诉与赔付通道（单案赔付上限 80 万元）；事件时禁导出 ≤15 分钟、取证 ≤72 小时 | legal + memory-service | 2027-03-31 |
| R4 | 近似召回跨租户（M5） | 中 | 分区索引设计评审 + 召回审计抽检 | memory-service | 2027-03-31 |
| R5 | 影子记忆/多模态（M7/M8） | 中 | 本地目录扫描、私有文件禁用、截图审批 | desktop-agent team | 2027-03-31 |
| R6 | 召回熔断开关未实测（kill switch） | 高 | 2027-01-31 前演练并作为上线门禁；未过不投产 | memory-service ops | 2027-01-31 |
| R7 | 第三方同步/导出（M9）未建模，DLP 覆盖率未审 | 中 | DLP + 导出白名单 + 来源标签覆盖率审计 | desktop-agent team + legal | 2027-03-31 |
| R8 | 删除传播失败重放未演练（A-03） | 中 | 故障注入 + 重试计数 + 告警重放记录 | memory-service ops | 2027-01-31 |

## 13 结论

claim_status = conditional：模型内 I1–I3 三条不变量已验证（12 条定理、公理白名单），
实现级证据为受控环境 E1 且统计只给上界；删除传播的时延与 5 条模型外旁路未闭合，
因此不构成无条件的 go，也不满足升 S 档条件。decision = go-with-controls：
先以分路 SLO、缓存熔断与 kill switch 门禁投产，deficit 按 §12 到期关闭。

制度信任根（F2/F4）：规则可执行=分区与删除 SLO 写入门禁配置、证据可采信=恢复审计与工单可导出复核、
处置可落地=熔断/回滚 runbook 与值班执行人（kill switch 未实测）、损失可承担=单案赔付上限 80 万元且租户有申诉通道，
四问答案记在假设账本 A-07；制度有效性不能 Lean 证，故不升 `proved`。

### 13.1 A→S 升级验收清单

| 要求 | 现状 | 关闭证据 |
| --- | --- | --- |
| 实现级绑定（模型↔代码等价） | 未完成 | 关键函数与 Lean 模型对照表 + 差分测试 |
| 独立第三方复测 | 未完成 | 第三方红队报告（I2 以上） |
| 生产随机抽样 | 未完成 | 生产 1000 次抽样召回审计，k=0 上限 <1% |
| 缓存删除 SLO 达标 | 4.2h 未达标 | 连续 14 天看板 p90 ≤1 小时 |
| 索引重建缓冲 | 6/7 天 | 连续 30 天 p90 ≤5 天 |
| kill switch 演练 | 未实测 | 2027-01-31 演练记录 |
| 备份/导出删除验证 | 未演练 | 备份删除回执 + 导出删除回执 |
| 覆盖率达到 100% 或残余风险书面接受 | 2/10 | 8 条未覆盖的补偿控制到期验证 |

### 13.2 净收益与目标达成

只计「增加攻击成本 + 降低事故敞口」，不把安全控制折算成正向收益加分（口径 `references/method.md` §16）：
一次性 120 万元（工程 90 + 评审 18 + 迁移回滚 12）、年化 6.5 万元。可复算推导：
1.5 起/年（3 起/2 年）× 单起 20–80 万元 × 可避免比例 0.75–1.0 = **22.5–120 万元/年**
期望敞口；扣除年化 6.5 万元后，静态回收期 = 120 / (16–113.5) ≈ **13–90 个月**（中位约 22 个月）。
两年期望损失口径 = 45–240 万元。
局限：单起损失与发生概率为管理层估计（E0），不是精算结论；若缓存/索引缺陷导致
一次跨租户事故，净收益转为负值——这是 go-with-controls 而非 go 的理由。

## 14 复审条件

以下任一触发即复审本证书（重跑证据并重算）：

1. 红队复现任意 1 起跨租户召回，或删除后 1 小时内任一召回路径命中；
2. 删除 SLO 连续 7 天超期，或缓存 p90 连续 14 天未回到 1 小时以内；
3. 索引重建 p90 超过 7 天，或墓碑保留期调整；
4. 摘要器/来源标签逻辑变更（影响 A-01、P3）；
5. 覆盖向量新增或威胁模型变更（M1–M10 之外新增旁路）；
6. 证书有效至 2027-03-31 到期，或 claims valid_until 2027-06-30 到期；
7. kill switch 演练结果不通过（触发上线门禁暂停）。

## 附录 A1 定理与不变量对照

| 不变量 | 主定理 | 辅助/反例 | 公理 |
| --- | --- | --- | --- |
| I1 召回隔离 | `no_cross_owner` | `recall_mem_visible`、`witness_own_recall`、`owner_filter_necessary`、`scratch_not_recalled` | propext / Quot.sound |
| I2 删除传播 | `deleted_not_recalled` | `write_rejected_after_delete`、`tombstone_monotone`、`tombstone_necessity`、`others_survive_delete` | Classical.choice / Quot.sound |
| I3 写入来源 | `untrusted_not_promoted` | `user_item_promoted` | propext / Classical.choice / Quot.sound |

> 12 条定理全部位于 `lean/Proof.lean`（1–148 行），逐条 `#print axioms` 输出见 §8.1；
> 公理集合均在白名单内，无 `sorryAx`。
