# workbuddy-edition-security · 假设账本（Assumption Ledger）

## 0. 使用说明

证据等级：E0=未验/无样本；E1=代码或文档可复现；E2=本机实测或机器检查可复现；E3=独立第三方验证。A 档要求关键假设 ≥E1，E0 必须登记为 deficit 并使主张保持 conditional。

## 1. 账本

| ID | 假设 | 等级 | 影响的门 | 失效后果 | Owner | 复审 |
|---|---|---|---|---|---|---|
| A-01 | macOS SBPL 由内核执行，profile 合成无遗漏 | E2 | 沙箱 | 宿主写不再被挡 | platform | 2027-03-31 |
| A-02 | 托管配置通道可信，客户端不被本地改写 | E1 | 策略锁 | 企业版退化为普通版 | product | 2027-01-31 |
| A-03 | 运行时检测端点可用、租户持有效 token | E1 | 检测 | fail-open 窗口或全拒 | cloud | 2027-03-31 |
| A-04 | 受管设备用户无管理员能力 | E2（基线待确认） | 策略锁/检测 | 改环境变量即绕过 | endpoint | 2027-01-31 |
| A-05 | 中央审计管道可达且有容量 | E1 | 归因 | 服务端无记录 | secops | 2027-02-28 |
| A-06 | 检测模型对注入与凭据外发有效 | E0 | 检测 | 检测形同虚设 | security-architecture | 2027-03-31 |

## 2. 证据明细

### A-01 内核沙箱

0007 案例已确认执行链为 CLI → `sandbox-cli` → `/usr/bin/sandbox-exec` + SBPL 临时文件，`(deny default)` 加 allow 规则；ask 会编译成内核 deny，审批后用 token 重入。证据在 `/tmp/wb/findings/sandbox-core.md`。未覆盖 SBPL 语义遗漏与内核漏洞。

### A-02 托管配置

桌面端 `getManagedSecurityPolicy` 从 `productManager.waitConfiguration()` 取 `clientSecurity`，`assertNotManaged` 在 managed 时拒绝本地写并抛 `SecurityCenterManagedError`。CLI 侧 `readManagedSecurityPolicy` 优先产品配置，其次读 `ACC_PRODUCT_CONFIG_V3`/`ACC_PRODUCT_CONFIG_V2`/`ACC_PRODUCT_CONFIG_PATH`；后者是反例入口。

### A-03 运行时服务

`RuntimeAuditClient` 指向 `/v1/runtime-proxy/audits`，单次请求受 `timeoutMs`（500–10000）约束；连续 3 次失败熔断 60 秒。无 token 时 prompt/toolCall fail-closed，其余异常 fail-open。

### A-04 受管设备

企业版策略锁与检测都假设终端用户不能改写进程环境或替换 app 包。该假设是**关键假设**：失效则 `env_tamper_disables_runtime` 直接适用，企业版强度回到普通版。

### A-05 审计管道

OTLP reporter：batch 50、flush 10 秒、限速 500 事件/分、队列上限 500（溢出丢最旧）、最多重试 3 次；429/5xx 重试，其余 4xx 丢弃。审计模块开关为 `securityAuditLog.{sandbox,sensitive,runtime}`。

### A-06 检测有效性

只有配置矩阵与代码路径（3 场景 × 8 类风险 × 4 种动作），没有阻断率样本；empirical claim AC-06 以 n=5、k=0 登记，不报告任何百分比。

## 3. 失效与复审

- A-02/A-04 失效：立即触发退出卡，切网关阻断模式。
- A-03 失效：监控 `degraded=true` 与 breaker_open；超过 1% 持续 10 分钟告警。
- A-05 失效：审计对账缺口 >5% 时升级。
- A-06 失效：红队回放发现漏报即下调 assurance，并重开本案例。

## 4. 与结论的对应关系

主张 `conditional` 由 A-02/A-04/A-06 的未闭合缺口直接支撑；A-01/A-03/A-05 已有 E1/E2 证据但仍属部署前状态。因此 decision_grade=A 而非 S：没有实现级验证证据。
