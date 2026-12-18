# QwenWork 普通版 / 企业标准版 / 企业旗舰版 · 决策一页

> **决策**：旗舰版在「受管设备 + 出口网关 + 终端补偿」下「有条件采用」；标准版只作一般办公；普通版只作低敏个人场景 · **决策人**：安全委员会 · **复审**：2027-03-31
> **一句话**：三版共用本地执行点；企业版买的是治理，不是把信任根搬出电脑。
> **信任根**：签名客户端 + 云端下发的策略配置 + 本地 QXC/Seatbelt + 审查模型；没有服务端策略签名、没有硬件 attestation、没有 VM。
> **最大风险点**：策略是客户端「自愿执行」配置；标准版 schema 还会把自定义命令规则丢掉，形成「配了但没生效」的虚假安全感。
> **挡不住怎么办**：高敏场景叠加 VM/云电脑、出口代理+白名单、EDR/DLP、短期凭据；Hooks/AI 日志不作阻断边界。
> **什么会推翻**：旗舰版提供签名策略 + 硬件证明 + 出站域名白名单 + 审查 fail-closed；或标准版实测确实执行自定义规则。
> **结论状态**：有证据 · **有效至** 2027-06-30 · **未覆盖** 4/18
> **机器行**：claim_status = conditional · decision = go-with-controls

## 先看这一页（人话版）

### 产品要做什么（需求来源）

评审 QwenWork 三版能否作办公/研发桌面 Agent 安全基座：共用本地客户端，企业版增后台策略、日志、设备绑定、Hooks；须答哪版能上、到何程度、缺何补偿。来源：`decision.md` 头部与 §1；`decision-brief.md`；`adr.md`。

### 为什么需要安全方案（一句话威胁）

提示注入经网页/文档/工具结果诱导 Agent 读取 `.env`、云凭据或 SSH key，合成不命中危险规则的外发命令；用户切 auto/full 或企业未禁 auto，网络默认开放即可外带密钥，企业仅见 metadata logs，难还原谁读何物、发往何处，或横向移动。

### 必须满足的硬约束/红线（不过即淘汰）

| 编号 | 硬约束/红线 | 来源 |
| --- | --- | --- |
| （HC1） | 门1模式门：默认 `request`，企业可禁 auto/full，旗舰须关 `full_access` | `decision.md` §3 门1、§5；`proof-certificate.md` §13.1 |
| （HC2） | 门2执行门：强制 QXC 写隔离；危险/提权规则拦；旗舰可自定义 deny | `decision.md` §3 门2 |
| （HC3） | 门3归因门：管理员/用户/运行 logs；旗舰 AI 轮次 logs（仅 metadata、最迟1h） | `decision.md` §3 门3、§6；`assumptions.md` A-08 |
| （HC4） | 不批：受管设备禁不了改模式/环境变量；gateway 不能强制代理；旗舰不能关 `full_access`；租户拒 AI logs 限 metadata | `decision.md` §5 不批条件 |

### 方案成立的前提条件（缺了会怎样）

| 编号 | 前提条件/关键假设 | 不成立会怎样 | 状态 |
| --- | --- | --- | --- |
| （A-03） | 受管 user 不能改 mode/环境变量/换 app 包 | 切 auto/full 或改 profile → 企业控制失效、退化为本地配置 | 待验证（E1，MDM 基线待确认） |
| （A-07） | 出口由 gateway 强制，不靠客户端网络/代理白名单 | 可直连外发 → 外发链成立、gateway 补偿失效 | 待验证（E1） |
| （A-02） | 企业 profile 经 TLS 下发，client 用托管值覆盖本地 | 策略门失效、企业版退化为本地配置 | 待验证（E1） |
| （A-04） | auto-review 能识别注入与凭据外发 | 审查放行 → auto 仅剩 2 条内置规则，注入外发风险升 | 假设（E0，无独立样本） |
| （A-05） | 敏感检测 347 条规则对编码、分段、图片外发有效 | 漏报 → DLP 误判安全 | 假设（E0，无绕过样本） |
| （A-06） | Hooks 服务可达且配置正确 | 阻断退化 fail-open，前端拦截失效 | 待验证（E1） |

### 各选项一句人话版

| 选项 | 做法 | 收益 | 代价/风险 | 推荐 |
| --- | --- | --- | --- | --- |
| 普通默认（O0） | 仅普通版默认 `request_approval`；QXC 手开；无企业 console、集中 logs、设备绑定 | 零部署；逐步审批＋敏感/删除保护挡误操作 | 可切 auto/full，企业禁不了；auto 读 workspace 外发，不可见、不可归因 | 不推荐：仅低敏个人，不防注入外发，非企业基座 |
| 标准版＋网关（O1） | console 禁 auto/full、强制 QXC；敏感/删除保护；出口强制 gateway＋白名单 | 集中禁危险模式；sandbox 挡 workspace 外写、gateway 补外发；三类 logs 180天可归因 | 丢 custom rules，配“禁外发”或无效（待实测）；缺 device binding/Hooks/AI logs；非 VM、默认开网；pilot 3人周＋gateway 2人周 | 不推荐作企业基座：缺 custom deny、规则会丢；仅可一般办公 |
| 旗舰版＋gateway/VM（O2） | 旗舰配 custom 命令/敏感规则、强制 QXC、可信 device、Hooks、AI logs；外加受管 device、强制出口 gateway，高敏叠 VM/云电脑 | 唯一可 custom 禁外发/禁读某路径；判定可前移；device binding、AI logs、Hooks 助治理归因 | 押 client 完整：profile unsigned、Hooks/review fail-open；AI logs 仅 metadata、延迟≤1h；需 gateway/VM 补偿；pilot 6人周＋gateway 2人周＋VM 2人周 | ✅ 推荐：有条件采用——仅中敏基座，须受管 device＋强制出口 gateway＋endpoint 补偿；高敏加 VM/cloud PC、allowlist/DLP |

### 推荐结论与结论强度边界

推荐目标形态（O2，旗舰版＋custom 规则＋Hooks＋gateway/VM）：唯一可 custom 禁外发/禁读某路径，判定可前移，并补 device binding、AI logs、Hooks；但执行面未离主机，仅中敏“有条件采用”基座，须叠受管 device、强制出口 gateway、endpoint 补偿；标准版（O1）仅一般办公，普通版（O0）仅低敏个人。结论强度边界：`conditional / go-with-controls` 模型内结论，仅 A 档理论最高档、非 S，未实机验证；16 条义务编译通过，未部署实测；覆盖 14/18、未覆盖 4/18，`measured=false`，非阻断率/全覆盖；信任根：受管 device 不可改写、出口 gateway 强制、旗舰关 `full_access`、auto-review/敏感检测有效，任一失效即降为标准版/普通版强度；残余仍在：敏感漏报、Hooks/review fail-open、AI logs 仅 metadata 延迟1h、MCP/GUI/浏览器绕过；不构成上线安全验收结论。

## 1 解决谁的问题

- **谁被保护**：使用桌面 Agent 的研发与办公人员；资产是工作区源码、`.env`、云凭据、SSO 短期票据、本机文件与操作记录。
- **不解决会怎样**：模型内 auto 允许读工作区并外发；注入能否落地需红队验证。企业侧只见元数据，难还原「谁读了什么、发到哪」。
- **三版差异**：普通版默认每步问，可切 auto/full；标准版可禁高风险模式、强制 QXC、收日志，但丢自定义规则；旗舰版可下发命令策略、敏感规则、设备、Hooks 与 AI 日志。

## 2 选项（不做 / 最小改动 / 目标形态）

| 选项 | 安全上得到 | 为此牺牲 | 成本 | 交付 | 可逆 | 不做会怎样 |
|---|---|---|---|---|---|---|
| O0 仅普通版默认 | 每步审批；写隔离；敏感/删除保护 | 用户可切 full；无审计；auto 可外发 | 0 | 即时 | 高 | 注入型外发不可见、不可归因 |
| O1 标准版 + 强制 QXC + 网关 | 集中禁 auto/full、强制沙箱、日志 | 无自定义规则；仍非 VM；网络默认开 | 试点 3 人周 | 3–4 周 | 中 | 看得见，但挡不住已授权动作 |
| O2 旗舰版 + 自定义规则 + Hooks + 网关/VM | 命令 deny、敏感规则、设备、AI 日志、网关 | 依赖客户端完整性；Hooks/审查 fail-open | 试点 6 人周 | 6–8 周 | 中 | 中敏场景不建议上线 |

**推荐理由**：O2 比 O1 多「命令规则 + 设备/敏感词治理」，可前移部分判定；三版都未把执行面搬出主机，仍需网关/VM。

```mermaid
flowchart LR
  A["普通版 / 默认 request"] --> B["标准版 / 集中开关 + 日志"]
  B --> C["旗舰版 / 自定义规则 + 设备 + 审计"]
  C --> D["VM / 云电脑 + 出口白名单"]
```

## 3 凭什么：三道门

结论：**三门同时成立才「有条件采用」**；门 2 规则仅旗舰可自定义，门 3 AI 日志仅旗舰提供。

| 门 | 机制 | 若不成立 | 最便宜绕过（成本·半衰期） | 状态 | 锚点 |
|---|---|---|---|---|---|
| 门 1 模式门 | 默认 request；企业可禁用 auto/full | 用户切 full，命令层全放行 | 普通版改本机模式；0.2 人日；持续 | 模型内定理 + 代码 | `A-G1` |
| 门 2 执行门 | QXC 写隔离 + 危险/提权规则 + 旗舰自定义 deny | 读工作区 + 开放网络直接外发 | 不触发危险/提权规则的外发命令；0.1 人日；持续 | 模型内定理 + 代码 | `A-G2` |
| 门 3 归因门 | 管理员/用户/运行日志；旗舰 AI 轮次日志 | 事件只能看到元数据，难以还原内容 | 等 1 小时延迟或绕过 AI 日志开关；0.5 人日；版本周期 | 代码参数，未实测 | `A-G3` |

> 网络白名单是终端访问企业服务的配置，不是 Agent 出站 DLP。

## 4 旁路面（18 条，建模 14，未覆盖 4）

| 旁路 | 为什么能绕 | 状态 | 若未覆盖 | 检测指标 | 处置 |
|---|---|---|---|---|---|
| 工作区密钥读取 | QXC 允许读 | 定理 `qxc_reads_workspace` | 密钥进入模型上下文 | 敏感文件访问计数 | 工作区不放长期密钥 |
| 默认开放出站 | QXC 网络默认放行 | 定理 `qxc_network_open` | 数据可直连外发 | 网关侧域名/SNI 覆盖 | 出口网关强制 |
| 外发组合 | 读 + 网 + auto（模型形状） | 定理 `qxc_shape_auto_exfil` + 代码推理 | 注入可把工作区密钥带出 | 外发体积/目的地异常 | 网关 + DLP |
| 标准版规则被 strip | 代码观察：schema 擦除 rules；模型：擦除后决策不变 | E1 + 定理 `standard_ignores_custom` | 企业以为配了 deny | 租户规则回读与命中数 | 实测后升级旗舰 |
| Hooks fail-open | 非 2xx/超时继续 | 定理 `hook_error_allows` | 拔网线即退化 | Hook 错误率与超时 | 不作为唯一阻断 |
| 审查 fail-open | 30s 超时默认 allow | 定理 `review_timeout_allows` | 慢响应即放行 | 审查超时率 | 关键动作前置网关 |
| 敏感检测有效性 | 347 条规则未回放 | 未建模（V15） | DLP 误判为安全 | 抽样复核 | 季度红队回放 |
| 策略无签名 | profile 无验签 | 未建模（V16） | 本机改配置即失效 | 配置基线偏离 | MDM 基线 |
| MCP/GUI/浏览器 | 不在命令判定面 | 未建模（V17） | 绕过命令规则 | 工具调用分布 | 连接器白名单 |
| 审计只到元数据 | AI 日志仅元数据 | 未建模（V18） | 无法还原内容 | 日志缺口对账 | SIEM + 终端取证 |

## 5 条件与退出

**不批条件**：受管设备无法禁止改本地模式/环境变量；网关不能强制代理；旗舰版不能关闭 `full_access`；租户不接受 AI 日志只到元数据。

**退出卡**：审查超时率 >5% 持续 30 分钟、Hook 错误率 >1% 持续 10 分钟、或网关发现未授权外发域名 → 切 `request_approval`、禁 auto、网关切阻断，30 分钟内完成。

**签字**：安全委员会（owner），独立评审见 `review.md`；形式=书面接受 + 季度复审。

## 6 挑战日志

| 挑战 | 回应 | 证据 |
|---|---|---|
| 默认每步问就安全了 | 用户可切 auto/full；auto 只挡危险/提权 | `request_prompts`、`full_allows`、`auto_personal_allows_curl` |
| 企业版有自定义规则 | E1 代码：只有旗舰 schema 保留 rules，标准版 strip；定理只证擦除后决策不变 | `standard_ignores_custom`（决策层）+ schema 代码 |
| QXC 是沙箱，能防外发 | QXC 主要限制写；读工作区、网络默认开 | `qxc_blocks_outside_writes`、`qxc_network_open` |
| Hooks 能兜底 | 非 2xx/超时/断网 fail-open | `hook_error_allows` |
| AI 日志能追责 | 按轮次、1 小时延迟、元数据级 | 证书 §12、V18 |

## 附录 A 锚点

- `A-G1`：`out/main/main.js` 权限模式默认值、`isModeAllowedByPolicy`、企业 `sandboxExecutionEnvironment` 覆盖；定理 `request_prompts`、`full_allows`。
- `A-G2`：`SECURITY_POLICY_MODE_DOCUMENTS`（内置 2 条规则、full_access 为空）、`compileQxcPolicy`、`isQxcStrictReadControlActive`；定理 `qxc_shape_auto_exfil`、`auto_dangerous_prompts`、`auto_elevated_prompts`。
- `A-G3`：AI 日志 180 天/最迟 1 小时/元数据；`resolveTurnSafetyPlan.signature = sha256(JSON.stringify(plan))`；Hooks 非 2xx 继续；定理 `hook_error_allows`、`review_timeout_allows`。
