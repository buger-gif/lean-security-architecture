# 保证模式：默认安全与业务优先降级

本文件定义 `lean-security-architecture` 在方案设计阶段的**保证模式**（assurance mode）：
默认走安全模式；只有在决策 owner 明确接受残余风险时，才允许切换到业务优先的降级模式。
模式不是定理，不改变任何定理包的内容；它改变的是"部署哪些控制、接受哪些残余风险、
以及如何把'约等于'写成可复审的推导"。

## 0 一句话规则

> **默认 `secure`；降级必须显式选择、书面接受、限期复审，并且只允许用"短效 token"与
> "一次一密"这两类机制做风险弱化；任何"约等于"都必须写成"弱化 + 残余 + 接受人"，
> 不得写成"等价于安全"。**

## 1 三种模式

| 模式 | 适用 | 强制控制 | 允许的放松 | 结论上限 |
|---|---|---|---|---|
| `secure`（默认） | 新设计、跨信任边界、对外声称 A/S、不可逆决策 | 默认拒绝、完全中介、撤销生效、失败即拒绝、外部锚定审计 | 无 | A（有可复用定理）/ S（另有实现级验证） |
| `business-first`（业务优先） | Type2 可逆、上线窗口紧、业务中断代价高于残余风险 | 默认拒绝与完全中介不放松；撤销与审计不放松 | 仅：短效 token、一次一密；可附观察模式作为**限期过渡** | A，且必须在 decision 中声明残差与接受人；不得 S |
| `observe`（只记录） | 上线过渡、灰度、取证期 | 记录完整；不拦截 | 强制执行关闭（`enforce=false`） | B；不得 A/S，不得写"已证明安全" |

`observe` 不是目标模式，是**过渡模式**：必须有退出条件（时间/流量/告警阈值）与接受人；
到期未退出即视为门禁失败。`business-first` 也不等于"关掉安全控制"，它只允许在
**已证明的弱化关系**内调整两个机制，其余控制保持 `secure` 要求。

## 2 交互规则（做方案时怎么问）

1. **W0 问一次**：在 `decision-brief.md` 的"硬约束/可逆性"之后问：
   "默认按安全模式（失败即拒绝、全量控制）出方案；如果业务中断不可接受，是否评估
   业务优先降级（短效 token + 一次一密）？" 不选即 `secure`。
2. **不替用户默认降级**：AI 不得因为"实现简单/上线快"自行选择 `business-first`；
   降级必须由决策 owner 明确选择。
3. **降级必须留痕**：在 `decision.md` §0 TLDR 加一行"保证模式：`business-first`；
   接受人：<角色>；到期：<日期>"，并在 `assumptions.md` 登记为一条假设（含 `ifFalse`）。
4. **观察模式另立期限**：`observe` 必须写退出条件与最长持续时间；不得与
   `business-first` 混写为"先观察再说"。
5. **变更即复审**：TTL、OTP 通道、强制开关、威胁模型任一变化，重跑本文件的推导表；
   到期未复审，模式自动退回 `secure`。

### 2.1 偏好三问（W0 一次问清，只记录不写死）

| 维度 | 问什么 | 影响 |
|---|---|---|
| 组织偏好 | 安全与交付速度的权重；是否有强制合规/审计要求；例外由谁批 | 决定 `secure` 是否不可协商；有强制审计时 `observe` 只能短期 |
| 风险偏好 | 更怕"窗口内重放/实时中继"还是"业务中断"；可接受的残差类型与时长 | 决定是否评估 `business-first`；高风险容忍不等于可跳过接受人 |
| 实现偏好 | 是否允许新增 PDP/网关；能否改客户端；是否只能用短效 token + OTP | 决定弱化机制是否可实现；不能实现时退回 `secure` 或改设计 |

三问的答案写进 `decision-brief.md` 的"保证模式"行与 `assumptions.md`，**不写进定理包**：
偏好是本次决策的上下文，不是通用安全事实。答案缺失或不一致时，默认 `secure`。

## 3 "约等于"的写法：弱化、残余、接受

### 3.1 三种关系，只有一种可以写

| 关系 | 含义 | 本 skill 是否允许 |
|---|---|---|
| 等价 `P' ≡ P` | 双向蕴含，降级不改变保证 | **不允许**（除非另有机器检查的双向定理） |
| 弱化 `P' ⊂ P` | 降级后保证变弱，但仍可精确陈述 | 允许，必须给出严格定理与弱化定理 |
| 残余 `P' ⊄ P` | 降级后出现新的失败路径 | 允许，必须逐条列出并指定接受人 |

写法模板：

```text
严格性质 P：<定理名 / 条目 id>
降级机制 M：<短效 token TTL=t / 一次一密>
弱化后性质 P'：<在什么条件下 P 仍成立>
残余 R：<P' 不覆盖的威胁，逐条对应定理>
量化：<窗口/次数/概率上界；没有数据就写"未量化"，不得编造>
接受人 / 到期：<角色> / <日期>
```

禁止写法："短效 token 约等于安全""OTP 等价于强认证""降级后仍然满足完全中介"。
允许写法："短效 token 把窗口内重放限制在 ttl 内（`identity.ttl-monotone`），
但不关闭窗口内重放（`identity.ttl-window-replay`）与实时中继（`identity.otp-relay-open`）。"

### 3.2 短效 token 的弱化边界

- 严格性质：每次请求都经过当前策略判定（`mediation.complete-mediation` 等）。
- 降级机制：把 bearer 凭据的 TTL 从 `T` 缩到 `t`。
- 可证的弱化：`t ≤ T` 时，短 TTL 的放行集合是长 TTL 的子集
  （`identity.ttl-monotone`）；窗口内重放仍然存在（`identity.ttl-window-replay`）。
- 残余：窃取的 bearer 在 `t` 内可用；撤销延迟、时钟偏差、并发窗口未建模。
- 量化：暴露窗口从 `T` 降为 `t`；重放次数上界约为 `t / 请求间隔`（模型内是离散步，
  真实系统需按实际请求率估算）；不得把 `t` 写成"零风险"。
- 结论：短效 token 是**风险收敛**，不是身份或意图证明；不能替代完全中介与撤销。

### 3.3 一次一密的弱化边界

- 严格性质：凭据出示一次后不可重放（`identity.otp-single-use-rejects-replay`）。
- 可证的弱化：消费标记生效后，同一 OTP 的再次出示被拒绝。
- 残余：实时中继/钓鱼在 OTP 有效期内仍可放行（`identity.otp-relay-open`）；
  OTP 只证明"某持有者此刻能读到口令"，不证明用户在场或意图
  （`identity.attestation-not-intent`、`identity.intent-channel-separates`）。
- 量化：重放概率降为 0（同一 OTP、同一消费标记）；中继概率**不降**；
  若通道可被实时转发，OTP 的安全增益主要是"一次性"而非"不可中继"。
- 结论：一次一密约等于"单次持有证明"，不等于"用户本人在场"，也不等于"请求意图正确"。

### 3.4 组合（短效 token + 一次一密）

组合关闭的是"窗口内重放"这一条路径：TTL 缩短暴露窗口，OTP 关闭同一口令的重放。
组合**不关闭**：

1. 实时中继/钓鱼（`identity.otp-relay-open`）；
2. 意图与通道不匹配（需要请求摘要/通道绑定，`identity.intent-channel-separates`）；
3. 连接级认证冒充逐请求授权（`identity.connection-level-not-per-request`）；
4. 设备/凭据被盗后的首次使用（`identity.static-factor-not-identity`、
   `identity.device-not-identity`）。

因此组合后的准确表述是：**"窗口内重放被关闭；中继、意图与首次盗用仍需其他控制"**，
不是"达到 secure 等价"。

## 4 推导表模板（放进 `decision-matrix.md` 或 `tradeoff.md`）

| 严格性质（条目 id） | 降级机制 | 弱化后性质 | 残余威胁（定理/条目） | 量化 | 补偿控制 | 接受人/到期 |
|---|---|---|---|---|---|---|
| `mediation.complete-mediation` | 短效 token TTL=t | 每次请求仍过 PEP；bearer 窗口缩短 | 窗口内重放（`identity.ttl-window-replay`） | 窗口 t | 撤销、异常检测 | <角色>/<日期> |
| `identity.otp-single-use-rejects-replay` | 一次一密 | 同一 OTP 不可重放 | 实时中继（`identity.otp-relay-open`） | 未量化 | 通道绑定、挑战-响应 | <角色>/<日期> |
| `identity.intent-channel-separates` | 请求摘要/通道绑定 | 意图不匹配被拒绝 | 摘要覆盖不全、UI 欺骗 | 未量化 | 用户确认、来源绑定 | <角色>/<日期> |

表内每一行都必须能指到真实定理或条目；指不到就写"未证"，不得留空冒充已覆盖。

## 5 与定理包引用的关系

- 模式不新增定理，也不改变 `status`/`confidence`；引用时仍用
  `secarch-<pack>@<version>#<entry-id>`。
- `secure` 引用严格条目（如 `mediation.fail-policy-missing-denies`、
  `identity.otp-single-use-rejects-replay`）。
- `business-first` 必须同时引用弱化条目与残余条目（如 `identity.ttl-monotone` 与
  `identity.ttl-window-replay`），只引前者视为"把证据说大"。
- `observe` 引用 `mediation.fail-observe-mode-admits`，并在 decision 中明示
  "只记录不拦截"；不得引用 `secure` 条目来支撑观察模式的保证。

## 6 验收差异

| 检查 | `secure` | `business-first` | `observe` |
|---|---|---|---|
| 默认拒绝/完全中介 | 必须 | 必须 | 记录中必须仍判定 |
| 失败即拒绝 | 必须 | 必须 | 可关闭（有期限） |
| 模式记录 | 一行 | 一行 + 接受人 + 到期 | 一行 + 退出条件 + 最长时限 |
| 残余风险表 | 可选 | **必须** | **必须** |
| 结论上限 | A/S | A | B |
| 到期复审 | 无 | 必须 | 必须 |

## 7 复审触发

- TTL 调整、OTP 通道/载体变化、强制开关切换；
- 观察模式到期或流量超过阈值；
- 发生重放、中继、凭据盗用或审计篡改事件；
- 威胁模型新增向量，或引用的定理包版本变化；
- 组织风险偏好变化（接受人变更）。

复审输出：更新推导表、接受人签字、到期日；无法维持则退回 `secure`。

## 8 最小示例（中性）

某管理面计划上线"短效 token + 短信 OTP"，业务中断不可接受，选择 `business-first`：

```text
模式：business-first；接受人：<业务 owner>；到期：2027-03-31
P：管理操作每次经 PDP 判定（mediation.complete-mediation）
M：token TTL=10m；OTP 一次性
P'：TTL 内 bearer 可用；同一 OTP 不可重放
R1：TTL 内被盗 token 可用（identity.ttl-window-replay），窗口 10m
R2：OTP 可被实时中继/钓鱼（identity.otp-relay-open），未量化
R3：意图未绑定（identity.intent-channel-separates），需补请求摘要
量化：R1 窗口 10m；R2 未量化；R3 未量化
补偿：撤销、异常登录检测、管理操作二次确认
结论：A；不得 S；到期未复审自动退回 secure
```

该示例只引用公开定理与条目，不含任何组织内部信息。
