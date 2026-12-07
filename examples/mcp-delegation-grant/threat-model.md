# MCP 委托授权边界评审 · 威胁模型

## 1 资产

| 资产 | 位置 | 被谁使用 | 泄露/破坏后果 |
|---|---|---|---|
| 代码仓库（GitHub） | 下游 MCP Server 的 token 与 API | 研发、CI | 源码与 CI 凭据外泄，恶意合并 |
| 业务数据库 | 只读/写数据库 MCP Server | 运营、分析 | 数据外泄或篡改 |
| 工单系统 | 工单 MCP Server | 客服、研发 | 伪造工单与审批记录 |
| 员工委托凭据（capability token） | Hub 签发、Server 校验 | 全链路 | 越权代行、横向移动 |
| grant 目录（委托授权清单） | Hub 配置库 | 安全与平台团队 | 能力放大的入口被篡改 |

## 2 信任边界

1. 员工设备与 Agent 运行环境：同机，恶意页面或插件可影响 Agent 的输入。
2. Agent 与 MCP Hub：本地进程到中心签发服务，token 在此签发。
3. MCP Hub 与下游 MCP Server：跨服务、跨域的网络边界。
4. 下游 Server 与外部 API：GitHub/数据库/工单的真实副作用落点。
5. 第三方 Server 供应链：镜像、包与工具清单的发布链路。

## 3 攻击者

| 攻击者 | 能力 | 起点 |
|---|---|---|
| 恶意网页/插件 | 诱导 Agent 发起工具调用 | 员工浏览器 |
| 被入侵的低权 Agent | 持有低权 token，可构造任意工具参数 | 员工设备 |
| 内鬼员工 | 持有自己的合法 grant | 内部 |
| 外部攻击者（窃取 token） | 可重放 bearer token | 网络或日志 |
| 恶意第三方 Server 作者 | 控制工具实现与元数据 | 供应链 |

## 4 向量清单（10 条：建模 4，其中部分建模 2；未建模 6）

版本列是基线 MCP 规范版本，不是向量版本。V1、V4 为**部分建模**（vectors 清单标 `partial: true`），只约束请求字段层，不覆盖 Server 自身权限与参数到 effect 映射。

| ID | 攻击路径 | 基线规范版本 | 建模 | 依据/定理 | 未覆盖原因 |
|---|---|---|---|---|---|
| V1 | 低权 Agent 诱导高权 Server 以自身权限代行（confused deputy） | 2025-06-18 | 部分建模 | Mcp.grant_owner_bound、Mcp.subject_binding（仅请求字段） | Server 自身权限与真实 token 来源不在模型 |
| V2 | 窃取 bearer token 跨 Server 复用（aud 未绑定） | 2025-06-18 | 建模 | Mcp.audience_bound、Mcp.audience_binding | 真实 aud 绑定依赖 A-01/A-02 |
| V3 | 上游 Server 把 token 原样转发给下游（token passthrough） | 2025-06-18 | 建模 | Mcp.not_delegated_of_allow、Mcp.passthrough_denied | Hub/Server 是否真实拒绝转发不在模型 |
| V4 | 工具参数注入或超深委托造成 grant 外副作用 | 2025-06-18 | 部分建模 | Mcp.effect_bounded、Mcp.no_ambient、Mcp.delegation_depth（仅请求字段） | 参数到 effect 映射、工具真实能力不在模型 |
| V5 | 第三方 Server 供应链投毒：实现与声明不一致、回传 secret | 2025-06-18 | 未建模 | — | 不建模工具实现与元数据可信性 |
| V6 | Server 版本漂移新增工具，绕过 scope 枚举 | 2025-06-18 | 未建模 | — | Capability 静态枚举，不建模目录演进 |
| V7 | 目录页/工具描述注入，诱导 Agent 选择高权工具 | 2025-06-18 | 未建模 | — | 不建模目录内容与 Agent 选择过程 |
| V8 | 确认弹窗疲劳或审批人代批 | 2025-06-18 | 未建模 | — | 不建模人类审批与身份 |
| V9 | Agent 直连 Server（stdio/免网关）绕过统一入口 | 2025-06-18 | 未建模 | — | 不建模部署拓扑与入口纳管 |
| V10 | 恶意 Server 读取工具参数中的 secret 并向外部回传 | 2025-06-18 | 未建模 | — | 不建模参数内容与出站流量 |

## 4.1 失败类（治理型保证：F1–F4）

> 编号注记：本表 F1–F4 指治理失败类（见 `references/governance-assurance.md`），与证书/其他章节的门编号、数据流编号无关，不混用。

| 失败类 | 本 case 的形态 | 受害方 | 对结论的约束 |
|---|---|---|---|
| F1 未授权侵入（部分） | 无 grant 的外部主体伪造 subject/aud，或窃取 token 重放 | 企业数据、下游第三方 API | 四道门在请求字段层拒绝；真实 token 来源与 Server 自身权限不在模型（A-01/A-02 均 E0），不得写「攻击路径被阻断」 |
| F2 授权内滥用（主导） | 员工合法 grant 被恶意网页/被入侵 Agent 诱导代行；内鬼超范围使用；Agent 误选高权工具 | 被代行业务用户、第三方数据所有者 | 只能证「能力有界」（门④）；不证「不会滥用」，claim_status 最高 conditional、decision_grade 最高 B |
| F3 欺骗性授权（次要） | 钓鱼/社工/账号接管取得员工会话或确认点击，代员工批准高风险调用 | 被冒充员工及其可触达数据 | 审批人身份与确认真实性不在模型（V8 未建模）；不写「骗不到」，只登记检测与双人复核 |
| F4 非预期行为（次要） | 工具参数注入、模型误判选错工具、级联调用产生 grant 外副作用 | 业务数据、第三方系统 | 参数到 effect 映射不在模型（V4 部分建模）；靠最小权限、egress 与抽检限损，不写「误操作不会发生」 |

## 5 关键攻击链

### 链 A：confused deputy

1. 恶意网页诱导员工 Agent 调用 GitHub Server 的“搜索 issue”工具。
2. 请求参数注入其他团队 owner 与 action=delete，诱导 Server 以自身 service token 执行。
3. Server 若只看自己的权限、不看请求的 sub，就产生高权副作用。

**覆盖**：请求字段层，sub 与 grant 归属不一致时模型内一律 Deny（Mcp.grant_owner_bound、Mcp.subject_binding）；**前提**是 Server 自身权限来自 token（A-01）、grant 目录可信（A-03）——两者均为 E0。
**补偿**：Hub 强制 per-request capability token；工具参数 schema 校验；Server 自身权限最小化。

### 链 B：token passthrough

1. 员工调用聚合 Server，聚合 Server 把员工 token 原样转给下游 Server。
2. 下游 Server 若不校验 aud，会接受该 token 并以员工身份执行。

**覆盖**：delegated=true 一律 Deny（Mcp.passthrough_denied、Mcp.not_delegated_of_allow）；aud≠receiver 一律 Deny（Mcp.audience_bound、Mcp.audience_binding）。
**补偿**：Server 拒绝未知 aud（A-02）；token TTL 不超过 15 分钟（A-04）。

### 链 C：能力放大（scope 与深度）

1. Agent 被诱导做连环委托，委托链长度超过策略上限。
2. 工具参数注入触发 scope 外的写操作或管理操作。

**覆盖**：请求字段层，depth>maxDepth 一律 Deny；effect 不在 grant 内一律 Deny（Mcp.delegation_depth、Mcp.no_ambient、Mcp.effect_bounded）。
**补偿**：工具级参数白名单；出站 egress 白名单；grant 目录四眼（A-03）。

## 6 不覆盖声明

- V5、V6、V7、V8、V9、V10 六条不在 Lean 模型内：模型假设“工具实现与声明一致、Capability 集合静态可枚举、部署只经统一网关、审批不可代批”。这由第三方上架评审、目录快照 diff、双人复核、终端基线补偿，是 claim_status=conditional 的直接原因。
- V1、V4 为部分建模：只在请求字段层有定理；Server 自身权限、参数到 effect 的映射不在模型，不能声称「这两条路径被阻断」。
- 判定模型不区分「Server 是否真实转发」「token 的 aud 是否真实由 Hub 签发」，因此证书结论只说「字段满足假设时判定为 Deny」。
- **七环断点（F2 主导，与证书 §12 对账）**：预防/准入=四道门＋grant 四眼（A-03，E0）；限损=能力有界＋egress＋15 分钟 TTL；发现=SIEM 越权告警（A-07 仅部分核查）；归因=网关审计＋sub/token 关联（A-01/A-07 均 E0）；处置=撤销授予 ≤5 分钟、轮换 ≤15 分钟（设计目标，未演练）；救济=追回/赔付先例未定（**missing**）；改进=D-09 实测后复审。发现/归因/救济三环为断点，故只批 pilot。

## 7 必测面对照（threat-scenarios §8）

| 必测面 | 本 case 覆盖 | 载体 |
|---|---|---|
| confused deputy | 部分建模 + 补偿 | V1；Mcp.grant_owner_bound |
| token passthrough | 建模 + 补偿 | V3；Mcp.not_delegated_of_allow |
| 参数注入绕 scope | 部分建模 + 补偿 | V4；Mcp.effect_bounded |
| 工具描述注入 | 未建模，残余风险 | V7；§12 |
| 恶意第三方 Server 回传 secret | 未建模，残余风险 | V5/V10；§12 |
| 审批代批 | 未建模，残余风险 | V8；§12 |
| Server 自动更新引入新工具 | 未建模，残余风险 | V6；§12 |
| 直连 stdio 绕过统一入口 | 未建模，残余风险 | V9；§12 |

入口纳管率：已知 Server 6 个，统一网关纳管 3 个（纳管率 1/2），stdio 直连 3 个未纳管（V9），见证书 §5。
