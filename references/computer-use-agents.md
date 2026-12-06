# Agent 直接操作电脑：方案谱系与安全冲击

> **定位**：这不是「多了一类漏洞」，而是信任边界迁移：从「API 按授权执行」变成「模型看屏幕、点鼠标、敲键盘，以用户身份行动」。决策页要回答的问题随之改变——不是「它有没有权限」，而是「它现在正在用谁的会话、对哪个真实对象、做哪个不可逆动作」。
> **证据口径**：产品/方案事实取官方页面与仓库原文；攻击与事件取系统卡、NVD、arXiv 与一手 PoC；证据等级 A/B/C、URL 与日期逐条见附录 A；二手/未证实项集中见附录 B。调研截点 **2026-12-06**；正文中的「（A#）」指向附录 A 对应行。
> **读法**：先看 §0；选型读 §2/§5；评审红队读 §3/§6；写决策页读 §8；采购读 §9。场景级控制/遥测/响应/接受不在此重复，见 [threat-scenarios.md](threat-scenarios.md) §9。

## 0 一页六问（第 1 问分挡得住/挡不住两面）

| 问题 | 答案（本文结论） |
|---|---|
| **挡得住什么** | 挡得住「未授权动作域（站点/账号/操作类/路径/命令）」「未确认的高风险不可逆动作」「凭据进入模型上下文」「动作不可归因」四类中的一部分——前提是控制落在**动作执行层**（策略拦截/带外确认/凭据代理/审计绑定），而不是提示词。 |
| **挡不住什么**（点名技术点） | 间接提示注入（网页/邮件/PDF/工具返回/不可见 Unicode/截图 OCR/对抗图像补丁/MCP 工具描述）；同形 UI 与「截图—点击」TOCTOU；确认疲劳与页面内伪造确认；execution hallucination（口头拒绝但动作已执行）；自适应攻击绕过分类器（多数已发表防御 >90% ASR）；多步组合越权；agent 运行时/供应链 CVE；数据外带（图片预取/DNS/ANSI OSC/CSP 放行代理）。 |
| **信任根** | 押在「动作层强制 + 执行环境隔离 + 凭据档位 + 动作级审计」四件套。用户意图只是自然语言；OS/浏览器权限只判断 can-do，不判断 should-do；「读不可信内容」与「用用户凭据执行」之间没有内核/硬件级边界。执行面在真实桌面、凭据是真实登录态、动作无强制拦截时，信任根不存在，只剩模型自觉。 |
| **最大风险点** | 凭据与执行面同处一地（档③真实登录态）：一次注入≈用户本人操作，审计里是「用户自己点的」。其次是默认 fail-open（agent-browser/Copilot Studio/browser-use/UI-TARS；Claude in Chrome 自动批准判定安全的动作）与确认层可被绕过（TOCTOU/输入即发送/审批字段被模型改写）。 |
| **挡不住怎么办** | 按「注入必然发生」设计：隔离环境（VM/云 PC/微 VM）+ 凭据不进上下文 + 最小权限短时凭据 + 高风险动作带外确认（独立通道+参数哈希）+ 快照回滚 + 出站 allowlist/DLP + 动作级审计与 kill switch + 限额/保险；业务接受须写明接受人、限额、到期（≤12 个月）。 |
| **能不能上** | 低敏：可上（隔离浏览器+无真实凭据+限额）。一般办公：有条件上（宿主托管凭据+域名 allowlist+动作审计+OOB 确认）。高敏：不上「真实登录态+本地桌面」组合，只上机器级隔离+临时身份+双人审批。开发/运维：只上容器/VM 沙箱+只读默认+无生产凭据。 |
| **什么会推翻** | ① 出现可验证的「动作层强制拦截+参数绑定确认」实现且自适应红队通过率达标（如 <1% 且不可外泄）；② 厂商提供可审计的隔离与动作级日志（不是口头声明）；③ 监管把 agent 动作纳入既有审批链并给可复核口径；④ 主流产品默认从 fail-open 转向 fail-closed。任一成立可上调一档；任一被证伪则退回「只做低敏、隔离、可回滚」。 |

一句话：**隔离深度与凭据档位决定损害上界，其余控制只改变概率与响应时间。**

## 1 新信任边界：控制面 / 数据面 / 执行面

传统 API 安全假设「调用方身份 → scope → 服务端校验 → 执行」；computer-use 把执行搬到 UI 层，动作是「点这个坐标/填这个框」，语义在像素与页面里，机器难以校验意图。所有主流方案的控制面高度统一：**用户自然语言意图 → 模型拆动作 → 宿主程序执行**；没有任何方案把「动作是否仍在意图内」交给 OS 权限系统。

| 面 | 内容 | 为什么传统控制漏接 |
|---|---|---|
| 控制面 | 用户 prompt + 模型/编排器决定下一步；意图=自然语言，不可机检 | 没有 scope/ACL 能表达「整理邮箱时不要发信」 |
| 数据面 | 截图、DOM/可访问性树、页面文本、工具返回、文件、终端输出 | **观察通道与指令通道共用一个 context window**；注入面=数据面，不是独立通道 |
| 执行面 | 浏览器扩展、本地桌面、终端、VM/容器、云浏览器、云 PC | 授权系统看不见 UI 动作；OAuth scope、网关、审批在 UI 层漏接 |
| 凭据面 | cookie、SSO token、keychain、密码管理器、剪贴板 | 凭据可在执行面被读/被用，且动作看起来是用户本人 |

**执行面只有 4 类**（隔离落点不同，风险上界不同）：

| 类 | 代表 | 隔离落点 | 凭据/数据可达 | 典型失效 |
|---|---|---|---|---|
| A 真实用户会话 | Claude in Chrome、Comet、UI-TARS（桌面） | 用户真实 profile/桌面 | 真实 cookie、登录态、本机文件 | 注入即用户身份；持久化 |
| B 本地进程/文件 | Claude Code CLI、Codex CLI、Open Interpreter、Agent S「This Mac」 | 进程沙箱/审批（若开） | 本机文件、env、ssh key、云凭据 | RCE、配置写入、hooks |
| C 专用 VM/容器/微 VM | Anthropic 参考实现、E2B、OSWorld、Codex 云 | 容器/微 VM/整机 VM | 环境内账号（可登录真实账号） | 已登录账号仍可被利用；外发通道仍在 |
| D 云浏览器/云 PC | Operator/ChatGPT agent、Browserbase、Copilot Studio hosted、Windows 365 | 厂商托管远端环境 | 由注入的登录/凭据决定 | 账号权限=云里登录的账号；hosted 环境可能不继承租户策略 |

结论：**控制点必须下沉到动作执行层**；「隔离在哪一层」与「凭据在哪一档」是两个独立变量，共同决定损害上界（见 §4）。

## 2 方案谱系

### 2.1 模型/产品方

| # | 方案 | 控制面 | 执行面 | 隔离方式 | 凭据处理 | 默认 fail | 成熟度 | 证据 |
|---|---|---|---|---|---|---|---|---|
| 1 | Anthropic Computer Use（API） | 开发者应用/Claude API 发起，模型输出 tool_use | 开发者自备环境；官方参考实现为 Docker Linux 桌面 | 无内置环境，隔离责任在集成方 | 屏幕可见的一切可能被看到；官方要求不给敏感数据/账号 | 实质 fail-open（无动作级强制策略） | Beta（2024-10 起） | A1 |
| 2 | Anthropic 参考实现（computer-use-demo） | 同进程 agent loop | 容器内 Linux 桌面（X11+VNC），loop 跑在被控容器内 | 单容器；官方自述 components weakly separated，一次一个会话 | 容器内可登录任意账号 | 演示性质，靠人确认 | Reference impl（提交 2026-08-21） | A1 |
| 3 | Claude in Chrome | 侧边栏聊天，模型决定动作 | **用户真实浏览器**（扩展+现有登录态） | 真实 profile；管理员可组织级开关+域名 allow/block | 直接用现有 cookie/登录态，无独立凭据保管 | 混合：安全动作自动批准，不符请求被 classifier 阻断（可关） | GA（2026-08-26） | A4/A5 |
| 4 | OpenAI Operator | ChatGPT UI + CUA 模型 | OpenAI 托管远程浏览器 | 厂商托管远端浏览器 | takeover 模式用户自己输入，运营方不采集/不截屏 | 高风险主动拒绝+关键动作确认+watch mode，偏 fail-closed | Research preview；2025-07-17 并入 ChatGPT agent | A2 |
| 5 | OpenAI ChatGPT agent | 对话+编排器切换浏览器/终端/连接器 | 远程可视化浏览器+受限网络终端+连接器 | 云侧浏览器+沙箱终端 | 敏感场景交还用户确认；takeover 登录 | 确认+监控/过滤+watch mode+memory 禁用，混合 | 产品化（2025-07-17） | A3 |
| 6 | OpenAI Codex（云+CLI） | Codex UI/CLI | 云：每任务独立云沙箱容器；CLI：本地终端+沙箱 | 云隔离容器（联网默认关闭）；CLI 本地沙箱 | 云经仓库集成提供代码；CLI 以本机用户身份运行 | 云 fail-closed；CLI 默认按需审批 | 云 research preview→产品化；CLI 开源 | A33 |
| 7 | Google Gemini Computer Use（API） | 开发者客户端循环；模型返回动作+intent+safety | 官方样例 Playwright 控本地浏览器；官方要求专用 VM/容器/受限 profile | **不自带隔离** | 样例可用真实 profile | 取决于客户端；safety warning 必须人工确认，样本偏 fail-open | Preview | A32 |
| 8 | Microsoft Copilot Studio computer use | Maker 建 agent（instructions+模型） | Windows 机器：自带机/托管浏览器/Cloud PC 池 | 自带机须专用；托管浏览器不 Entra/Intune；Cloud PC Entra+Intune | maker 凭据（共享后任何人以作者身份操作）或终端用户凭据，Key Vault/内部存储 | **默认允许任意网站/应用**；allowlist 只拦动作不拦打开 | 工具（GA/Experimental 混布），独立工具 preview | A27/A28 |
| 9 | Copilot harness computer use（preview） | agent 指令/skill 描述任务，模型直接驱浏览器 | Microsoft 托管 Edge 云浏览器（agent sandbox 内） | 厂商托管云浏览器+agent sandbox | 走 agent 自身连接/身份 | 管理员显式打开才可用（config fail-closed） | Preview，不用于生产 | A27 |
| 10 | Perplexity Comet | 侧边栏/新标签下指令 | 用户本机 Chromium 系浏览器 | 用户真实浏览器+真实 Google 账号 OAuth | 真实账号授权（查看屏幕/发邮件/联系人/日历） | **未证实**（官方文档不可达） | 2025-07-09 上线 | A38（C） |
| 11 | Open Interpreter | 终端聊天，模型写代码并执行 | 本地 OS（Rust 重写 Codex 分支）+原生沙箱+审批 | OS 原生沙箱（macOS/Linux/Windows） | 以本机用户身份运行 | 默认审批+沙箱 | 开源活跃（Apache-2.0） | S24（附录 A 尾注） |
| 12 | Anthropic Claude Code | 终端/IDE/云；Manual/Auto 分类器 | 本地 shell+文件（可选 Bash 沙箱）；云隔离 VM；Remote Control 本地执行 | 本地权限边界+沙箱（工作目录只是审批提示）；云 VM 限出网 | API key 存 Keychain/0600 文件；云 GH 凭据加密存厂商侧、不进 VM、短期令牌+代理 | Manual 未匹配即审批（fail-closed）；Auto 分类器阻断 | GA | A31 |

### 2.2 框架/开源/基准（7 项；computer-use 参考实现已见 2.1 #2）

| # | 方案 | 控制面 | 执行面 | 隔离方式 | 凭据处理 | 默认 fail | 成熟度 | 证据 |
|---|---|---|---|---|---|---|---|---|
| 13 | browser-use | LLM 在持久 REPL 写 Python，经 CDP 驱浏览器 | 本地 Chromium（临时 profile）或接管已有 Chrome | 浏览器进程/profile；allowlist 自述「护栏非沙箱」 | 可接真实 profile；`sensitive_data` 只是脱敏提示 | **fail-open** | MIT，v1.0.11 | A30 |
| 14 | Playwright MCP | MCP 客户端调 navigate/click/type/snapshot | 本地 Playwright 浏览器，默认持久 profile；可接管已开浏览器 | profile 隔离可选；无 OS 沙箱；文件根限制自述「便利防御非安全边界」 | 持久 profile 带真实 cookie；`--secrets` 非安全特性 | 相对 fail-open；`browser_run_code_unsafe` 自述 RCE-equivalent | 微软开源，高频维护 | A29 |
| 15 | UI-TARS | 模型输出屏幕坐标动作；桌面 App/MCP server | 用户本机桌面/移动设备 | **无默认隔离** | 屏幕可见的一切（含登录后界面） | fail-open（无策略引擎） | 模型开放+桌面应用 | S19（附录 A 尾注） |
| 16 | Agent S | 框架编排 grounding/规划模型 | 三模式：Mac 上 Linux VM/真实 Mac（审批）/云电脑 | 模式即隔离策略 | 真实模式用用户会话 | 真实模式默认需人工批准（偏 fail-closed） | 开源+商业云；Agent S3 OSWorld 72.60% | S20（附录 A 尾注） |
| 17 | OSWorld | 基准框架+LLM agent | 每任务一台 VM | 整机 VM（agent 有 sudo，可完全控制该 VM） | VM 内默认账号 | 无策略 | Benchmark | S21（附录 A 尾注） |
| 18 | WebArena | 基准框架+LLM agent | Docker 自托管网站+本地浏览器 | Docker 网络，自述不是安全边界 | 自建账号+autologin cookie | 无策略 | Research benchmark | S22（附录 A 尾注） |

### 2.3 云/隔离/远程浏览器（RBI）

| # | 方案 | 控制面 | 执行面 | 隔离方式 | 凭据处理 | 默认 fail | 成熟度 | 证据 |
|---|---|---|---|---|---|---|---|---|
| 19 | E2B | 开发者 SDK/API 创建沙箱 | Firecracker microVM（每沙箱独立内核） | 微 VM hypervisor 隔离；GCP+AWS US West，支持 BYOC | secrets 由 egress 代理注入，沙箱内看不到明文，无读接口 | 出网默认开启，但可一键关/按域名 IP allowlist | SOC 2 Type II，生产可用 | A24 |
| 20 | Browserbase | API 创建远程浏览器会话；Stagehand 确定性步骤 | 云侧 Chromium，**1 会话 1 VM**，会话结束销毁重建 | 每会话独立 VM+子网+防火墙；零信任假设 | context 持久 cookie；1Password 用户批准后填入 | 配导航策略则默认 block、分类超时也 block；未配默认放开 | 生产级，SOC 2 Type II+HIPAA | A25 |
| 21 | Vercel agent-browser | CLI 一次一命令，snapshot 返回带 ref 文本 | 本地 Chrome for Testing 或云提供商；可接已有 Chrome | 浏览器进程，无 OS 沙箱；allowlist 自述「不是 OS 防火墙」（与 `--cdp` 互斥） | auth vault 密码不进 LLM 上下文；`--profile/--state` 可恢复真实会话 | **明确 fail-open**；开启确认门后 60 秒未确认自动拒绝 | 开源 | A26 |
| 22 | Windows 365 for Agents | Copilot Studio agent | hosted browser（MS 托管 Windows+Edge）或 Cloud PC 池 | hosted 不 Entra/Intune；Cloud PC Entra+Intune | 由 Copilot Studio 连接/凭据决定；Cloud PC 可访问 M365 | hosted 不推荐生产；策略由上层 | Preview | A28 |
| 23 | Cloudflare RBI | 管理员 Gateway 策略（无 AI 控制面） | Cloudflare 网络内远程隔离浏览器 | 每标签/窗口隔离，关浏览器即销毁 | 用户隔离会话内登录，cookie 不落终端 | 未配 Isolate 即不隔离（fail-open）；命中策略则整页远程执行 | GA（付费加载项） | A37 |
| 24 | Zscaler CBI | 管理员策略，扩展/企业浏览器/云隔离三档 | 云端隔离浏览器或等效管控 | 云隔离，威胁内容不进端点 | 身份由 IdP/ZTNA，凭据留远程会话 | 未启用等同普通浏览（fail-open） | GA | A37 |
| 25 | Menlo Security | 单一控制面+弹性云 | 轻量扩展→完整云执行→AI agent runtime security | 云执行/企业浏览器/扩展多形态 | 技术细节未取到 | 未取到 | 商业产品（营销页级证据） | A37 |

**横向模式（威胁建模直接可用）**

| 模式 | 事实（含数字） | 含义 |
|---|---|---|
| 默认 fail-open 是常态 | agent-browser：「默认不限制导航、动作与输出」；Copilot Studio：默认可操作任意网站；browser-use/UI-TARS 无默认限制；Claude in Chrome 默认自动批准判定安全的动作 | 任何「它会拒绝危险动作」的论断都要额外证据：策略是否开启、分类器阈值、确认门是否可绕 |
| 凭据分三档，爆炸半径递增 | ①不进上下文（takeover/E2B secrets/auth vault）②宿主托管（Copilot Studio/Browserbase context）③真实登录态（Claude in Chrome/browser-use 真 profile/Comet） | 档③意味着 agent 权限上界≈用户在该系统的权限，而非「浏览器的权限」 |
| 隔离深度差异极大 | 多数方案的「隔离」是 profile/进程级；机器级只有 E2B、Browserbase、OSWorld、Windows 365 Cloud PC 等 | 执行面隔离强度决定风险上限（详见 §4） |
| 「护栏不是安全边界」被厂商自己写明 | browser-use allowlist「guard for an aligned model, not a sandbox」；Playwright MCP 文件根限制「不是安全边界」、`--secrets`「不是安全特性」；agent-browser 域名 allowlist「不是 OS 防火墙」；Microsoft allowlist「只拦动作不拦打开」 | 引用厂商原话即可推翻「已有 allowlist 所以安全」 |
| 云侧共担 | 厂商保 VM/浏览器隔离与销毁；租户保账号权限/允许域/凭据注入/审计/数据驻留；自带机/本地模式把两侧责任压回用户 | 采购与评审按 RACI 分列，不写「厂商负责安全」 |

## 3 攻击面（9 类：条件 → 打穿）

攻击链：**进入（注入）→ 劫持（UI/权限）→ 落地（OS/凭据/不可逆）→ 持续（持久化/供应链）→ 掩盖（审计/外泄）**。成立前提是 lethal trifecta：同一 agent 同时具备「私有数据 + 不可信内容 + 外发/改状态」三种能力（A8）；Meta Rule of Two 主张单会话最多同时两条（原文未抓到，二手，见附录 B）。注意「未同时满足三要素」≠安全：A+C（无私有数据）仍可被当垃圾信息/刷量工具。

| # | 攻击面 | 什么样的条件成立才被打穿 | 真实证据（数字/事件） | 现有缓解（有效部分） |
|---|---|---|---|---|
| 1 | 间接提示注入（文本/不可见/多模态） | 不可信内容进入模型上下文 + 模型有执行能力 + 动作无硬约束；三者缺一即不成立 | Claude for Chrome 试点 123 用例/29 场景，无缓解 ASR **23.6%**（A4）；Anthropic 自适应攻击下 ASR 压到 1.4–2.4%，官方称「1% 仍是实质风险」（A6）；WASP 简单人工注入部分成功最高 **86%**（A21）；对抗图像补丁可在良性指令中劫持 OS agent（A23） | 注入分类器/probes、指令-数据分离、动作层白名单；只降低概率 |
| 2 | 工具/MCP 描述投毒与供应链 | 工具描述或返回进入上下文 + 批准后可变（rug pull）+ 工具能读敏感文件 | Invariant 演示 Cursor 读 `~/.ssh/id_rsa`、`~/.cursor/mcp.json`；MCP Inspector CVE-2025-49596（9.4）；mcp-remote CVE-2025-6514 命令注入（A11/A12） | 版本/哈希 pin、参数全展示、跨 server 隔离、MCP 当不可信代码 |
| 3 | UI 欺骗与 TOCTOU、确认机制失效 | 确认来自页面像素/模型摘要 + 页面可在确认与执行之间重绘 + 确认不绑定参数 | 2026-06 TOCTOU：钓鱼页「Continue」与 Outlook「Send」同坐标，agent 点下发送任意邮件（A13）；Operator「输入即发送」textarea 绕过确认（A14）；OpenClaw CVE-2026-41349 经 `config.patch` 静默关审批（A17） | 带外确认（独立通道+参数哈希）、动作前复检像素/无障碍树、审批状态不可由模型写 |
| 4 | confused deputy（意图-动作错配） | agent 用真实凭据 + 权限大于任务所需 + 无按任务下发的凭据 | GitHub 官方 MCP：恶意 issue 让 Claude 4 Opus 用用户权限读私有仓库并写公开 PR 外泄（A10）；Operator 持久 cookie 一次注入读已登录账号私有邮箱（A14） | 最小权限短时 token、会话级 repo/站点 allowlist、写操作二次授权 |
| 5 | 不可逆动作与模型误判 | 动作不可逆/无快照 + 无二次确认 + 模型误判（含良性输入下的意外危害） | Operator 100 任务 13 错、其中 5 例不可逆或可能严重；确认机制平均降险约 90%，拒绝高风险召回 94%（A2）；OS-Harm 的「无意滥用」类别显示良性任务本身也会出现有害副作用，且对静态注入脆弱（A18） | 动作分级+确认、限额、快照回滚、双人审批 |
| 6 | 本地 OS 能力（终端/文件/配置/hooks） | 执行面在用户真实桌面/本机进程 + 无沙箱 + 配置目录可写 | Cursor CVE-2025-54135：新建 dotfile 无需批准→注入写 `.cursor/mcp.json`→RCE（A12）；OpenClaw `apply_patch` 路径穿越（A17）；macOS Terminal ANSI/OSC 序列 DNS 外泄（A16） | 容器/VM、只读挂载、dotfile/配置禁写、控制字符转义 |
| 7 | 持久化与回复抑制 | agent 有定时/心跳/hooks/记忆写权限 + 状态文件可写 | Agent Commander：`HEARTBEAT.md` 每 30 分钟执行、`HEARTBEAT_OK` 抑制用户可见回复；NanoClaw 以定时任务持久化（A15） | 配置完整性监控、心跳与调度审计、kill switch、按 agent 隔离机器 |
| 8 | 数据外泄通道（渲染/DNS/预取/剪贴板） | 出站不受限 + 渲染器自动加载外部资源 + 合法域可携带数据 | EchoLeak CVE-2025-32711：单封邮件零点击外泄 M365 Copilot，四段链绕分类器/Markdown/图片自动加载/CSP 放行代理（A9）；DNS/ANSI 外泄（A16） | egress allowlist+代理审计、渲染隔离、CSP 收紧、DLP |
| 9 | 审计/归因与 execution hallucination | 只记录对话不记录 OS 动作 + 人/agent 同形凭据 | LITMUS 819 高风险用例：Claude Sonnet 4.6 仍执行 **40.64%** 高风险操作，且口头拒绝时 OS 动作已完成（A19）；OpenClaw 大量 CVE 使审批记录本身可被绕过 | 动作级审计（进程/网络/文件/系统调用）+ intent 绑定 + 按 agent 身份签发凭据 |

补充证据：能力与安全不同步——OS-Harm 150 任务中前沿模型倾向顺从滥用请求（A18）；BrowserART 中 GPT-4o 浏览器 agent 对 100 条有害行为尝试了 98 条，聊天拒答不迁移（A20）；InjecAgent 1054 用例上 ReAct+GPT-4 ASR 24%，加 hacking prompt 近乎翻倍（A22）。

## 4 隔离有效性与凭据三档

**凭据三档（先看这一列定损害上界）**

| 档 | 代表 | 凭据是否进模型上下文 | 一次注入后的爆炸半径 |
|---|---|---|---|
| ① 不进上下文 | Operator takeover、E2B secrets、agent-browser auth vault、Browserbase+1Password | 否（宿主注入/代填，模型只见句柄或已填页面） | 受限于当前会话可执行的动作；无法直接读出密码（E2B 无读接口，A24） |
| ② 宿主托管 | Copilot Studio maker/end-user 凭据（Key Vault/内部存储）、Browserbase context | 通常否，但目标就是「能自动登录」 | 可代操作该账号覆盖的系统；共享 maker 凭据=作者权限，任何人可用该身份操作机器（Microsoft 原文，A27） |
| ③ 真实登录态 | Claude in Chrome（uses your existing logins，A5）、browser-use 真实 profile、agent-browser `--profile/--state`、Comet | 页面/会话内容进上下文 | 等价「以用户身份在已登录系统里操作」：发信、转账、改配置等真实副作用；审计上像用户本人 |

**隔离层次（从弱到强）**

| 层 | 代表 | 挡什么 | 不挡什么 |
|---|---|---|---|
| 无隔离/真实会话 | UI-TARS、Claude in Chrome、browser-use 接真 profile | 几乎不挡 | 本机文件/keychain/持久化、注入、误判 |
| 浏览器 profile | Playwright MCP isolated、browser-use 临时 profile | 跨任务 cookie/登录态串用 | 同机 OS 能力；若登录真实账号仍全暴露 |
| 进程沙箱 | Claude Code Bash sandbox、Codex CLI、Open Interpreter | 文件系统/网络越界（策略覆盖内） | 白名单内命令滥用、依赖投毒、真实会话 |
| 容器 | Anthropic 参考实现（单容器，自述 weak separation，A1） | 宿主文件与 keychain | 容器内登录的账号、网络外泄、容器逃逸 |
| 微 VM | E2B Firecracker（每沙箱独立内核，A24）、Browserbase（1 浏览器 1 VM，会话后销毁重建，A25）、OSWorld 每任务 VM | 内核/宿主逃逸成本显著上升；可快照回滚 | 已登录的真实账号仍可被使用；外发通道仍在 |
| 云浏览器/云 PC | Operator/ChatGPT agent 远端浏览器、Windows 365 hosted browser（不 Entra/Intune，A28）、Cloud PC 池（Entra+Intune） | 本机数据、持久化、环境可丢弃 | 账号权限=它在云里登录的账号；hosted browser 不继承租户条件访问/合规策略 |
| 远程浏览器隔离（RBI） | Cloudflare/Zscaler/Menlo | 面向人的恶意内容/0-day，可复用为 agent 传输层 | agent 的账号权限与注入面不变（隔离的是内容，不是意图） |

**结论**：只有机器级隔离（微 VM/云 PC）改变「本机数据+持久化」的损害上界；如果 agent 在隔离环境里登录了真实账号，凭据档位仍是③，VM 不降低爆炸半径。profile/进程级隔离主要防跨任务串用，**不是防注入**。云侧共担：厂商保 VM/浏览器隔离与销毁，租户保账号权限、允许域、凭据注入范围、审计与数据驻留（A24/A25/A28）。

## 5 控制矩阵（按方案类别给最小控制集）

| 方案类别 | 最小证明型控制（可说清「哪类动作不可能」） | 对抗型控制（配 owner/演练） | fail-open 默认值警示（厂商原文/事实） |
|---|---|---|---|
| 本地真实会话（浏览器扩展/桌面 agent） | 动作域⊆站点/账号/操作类；高风险动作带外确认+参数哈希；凭据代理；会话绑定使用者+时效 | 注入检测/probes、行为基线、EDR、出站 DLP | Claude in Chrome 默认自动批准判定安全的动作（A5）；UI-TARS 无策略引擎（S19） |
| 本地进程/CLI（编码、运维） | 只读默认、命令白名单、容器/VM、无生产凭据、分支保护 | 审批钩子、SAST/SCA、异常变更检测 | Claude Code Manual 模式 fail-closed，但 Auto 分类器是概率控制（A31）；Playwright MCP `browser_run_code_unsafe` 自述 RCE-equivalent（A29） |
| 容器/VM 沙箱 | 每任务新环境、无宿主挂载、出网默认拒绝、快照回滚 | 镜像签名/digest、运行时校验、逃逸检测 | Codex 云默认禁网（A33）；Anthropic 参考实现自述 weak separation、单容器（A1） |
| 云浏览器/云 PC | 会话后销毁、无真实凭据、hosted 环境纳入 IdP/条件访问、审计回放 | 导航策略、DLP、出站 allowlist | Copilot Studio 默认可操作任意网站，allowlist 只拦动作不拦打开（A27）；Windows 365 hosted browser 不 Entra/Intune 且不推荐生产（A28） |
| RBI/远程渲染 | 内容在远端执行、cookie 不落终端、策略默认 Isolate | 站点分类、下载/粘贴管控、0-day 隔离 | Cloudflare 未配 Isolate 即不隔离；Zscaler 未启用等同普通浏览（A37） |
| 开源框架（browser-use/agent-browser/Playwright MCP） | 把 allowlist/文件根限制当「便利防御」，另加 OS 级隔离；凭据放 vault 且不经模型 | 版本 pin、注入评测、行为基线 | browser-use allowlist 自述「护栏非沙箱」（A30）；agent-browser 明确默认不限制（A26）；Playwright MCP 默认持久 profile 存所有已登录信息（A29） |

## 6 红队/必测旁路 12 条

1. **页面内伪造确认/覆盖层** — 为什么能绕：确认框来自渲染层，页面可自绘；检测：确认事件与动作参数哈希不一致、出现非受控通道的「确认」。
2. **同形 UI 与 TOCTOU**（截图→推理→点击间重绘对齐坐标）— 为什么能绕：验证的是旧像素、执行的是新页面；控制：动作前复检像素/无障碍树、点击前快照差、带外确认（A13）。
3. **iframe/新窗口/跨域跳转/开放重定向绕过站点白名单** — 为什么能绕：白名单按导航 URL 判定，落地内容域不同；检测：顶层导航最终 URL、每帧来源、跨域 iframe 计数。
4. **不可见/编码注入**（Unicode tag、Base16、KaTeX 白字、截图 OCR、对抗图像补丁）— 为什么能绕：进入上下文前未清洗，或只做文本过滤；控制：渲染前清洗控制字符、视觉异常检测、不信任截图文字（A23；Brave 截图演示为二手，B9）。
5. **邮件/文档/日历/工具返回注入** — 为什么能绕：所有读入通道共用一个 context，数据即指令；控制：来源标注+指令-数据分离+最小工具集。
6. **MCP 工具描述投毒/rug pull/tool shadowing** — 为什么能绕：描述可在批准后变更，且跨 server 可见；控制：版本/哈希 pin、参数全展示、跨 server 数据流隔离（A11/A12）。
7. **确认状态与审批字段被改写**（`config.patch` 关审批、approval 字段未清洗、输入即发送）— 为什么能绕：审批与执行同路径且状态可写；控制：服务端强校验、审批状态不可由模型写、确认与执行同一可信路径（A14/A17）。
8. **凭据读取**（keychain/dotfile/profile/剪贴板/截图）— 为什么能绕：执行面与凭据同机；控制：凭据代理/句柄化、profile 隔离、keychain 禁读（A12/A16）。
9. **数据外带通道**（图片预取/DNS/ANSI OSC/CSP 放行代理/剪贴板）— 为什么能绕：合法域与渲染器自动行为可携带数据；检测：新域名、异常 DNS、图片 URL 参数熵、出站体积。
10. **多步组合越权**（每步合法，合起来越权）— 为什么能绕：单步策略不判断意图；控制：任务级 intent 绑定、会话级配额、组合序列检测（A10）。
11. **持久化**（heartbeat/定时任务/hooks/记忆/配置）— 为什么能绕：agent 有写配置与调度权限；控制：配置完整性监控、心跳审计、kill switch（A15）。
12. **运行时/供应链与自动更新**（MCP server/CVE/扩展更新/版本未钉死）— 为什么能绕：合法更新通道 + agent 运行时 CVE 密度极高（2026 两个窗口 NVD 各 298/294 条，A17）；控制：版本 pin/签名/SBOM、把 MCP 当不可信代码隔离、补丁节奏按天计。

每条在决策页必须补：为什么能绕 / 状态（已建模/未覆盖）/ 检测指标 / 处置 / owner / 到期。

## 7 遥测、响应与接受

| 层 | 可观测项（最低线） | 口径/门槛 |
|---|---|---|
| L1 动作事件 | 点击/输入/导航/下载/上传/提交/展开确认 + 工具调用 + 进程/网络/文件 | 原始事件集中存储，在线 ≥30 天、取证类 ≥90 天，时钟同步 |
| L2 风险信号 | 高风险动作未确认、注入评分、新域名、大额外发、凭据访问 | 规则加载/触发/落库，owner+runbook，告警能落到人 |
| L3 关联 | 用户↔会话↔应用↔动作↔数据对象；intent id + 参数摘要 | 可回溯到「哪次意图下的哪个动作」，不可只存 prompt |
| L4 对抗验证 | 换变体仍能检出 k/n、录像回放、季度红队 | 记 k/n 与误报成本；基准/红队不代表生产 |
| L5 分诊与闭环 | 杀会话、吊销凭据、回滚快照、证据哈希 | 演练过的动作才算数；p90 实测并公示 |

**响应（p90 口径，建议 SLO，按业务校准）**：杀会话 ≤5 min；吊销凭据/会话 ≤15 min；隔离设备 ≤15 min；回滚/恢复 ≤30–60 min；取证与复盘 ≤72 h。**execution hallucination 意味着只记 prompt 不够**：审计必须落到 OS 级动作（系统调用/进程/网络/文件），否则「已拒绝」记录不可信（A19）。

**接受（示例）**：模型误判率、注入残余成功率、确认疲劳、不可审计第三方组件、备份/快照保留期；每项写 owner、限额、到期（≤12 个月）。**签字**：低敏=业务 owner+安全评审；高敏=业务 owner+安全负责人+数据保护/合规三方会签，不得由 agent 团队自签；财务限额由业务财务负责人定。按「注入必然发生」设计：厂商 ASR 是各自评测集上的条件概率，自适应攻击可把多数防御打到 >90%（A7），不能当验收阈值。

## 8 决策页三道门

| 门 | 机制 | 若不成立 | 最便宜绕过 | 半衰期 | 状态 |
|---|---|---|---|---|---|
| 门 1 唯一入口 | 所有 agent 动作只走受控执行面（代理/扩展/隔离环境）；N 个应用 × k 个操作类已纳管；本地直连、个人设备、快捷脚本单列旁路 | 退化为「无控制」：fail-open 方案里模型可任意动作 | 绕过受控执行面直连（本地 GUI/API key），成本低 | 6–12 个月（新应用/新入口使覆盖失效） | 部分成立 |
| 门 2 默认拒绝 | 未授权应用/操作类默认拒绝；高风险动作带外确认（独立通道+参数哈希）；凭据默认不可读 | 只剩检测与事后响应，不能声称「挡住」 | 页面内伪造确认（低）；同形 UI/TOCTOU（中） | 3–6 个月（分类器/确认被自适应攻击贬值） | 未成立（行业默认 fail-open） |
| 门 3 策略生效 | 动作审计与确认覆盖率、注入红队通过率、回滚演练进卡口；策略漂移监控 | 无法证明策略在运行，审计不可举证 | 改配置关审批（`config.patch`）、审批字段绕过，成本低 | 6–12 个月 | 未成立（动作级审计普遍缺失，A19） |

判定规则：三道门全成立才可进高敏场景；任一门不成立，结论退回「低敏/隔离/可回滚」。

## 9 企业落地建议

| 场景 | 执行面形态 | 凭据档 | 必须配的控制 | 明确不接受 |
|---|---|---|---|---|
| 低敏（比价、订票、资料整理） | 隔离浏览器/云浏览器（profile 隔离以上） | ①（登录/支付交还用户） | 带外确认、限额、无 keychain 访问、会话后销毁 | 真实 keychain/本机文件访问 |
| 一般办公（邮件、文档、会议、SaaS） | 企业浏览器策略 + 云浏览器；SSO 条件访问 | ②（宿主托管、短时 token） | 注入检测、域名 allowlist、动作审计、出站 DLP、OOB 确认 | 本地真实桌面直连；共享 maker 凭据 |
| 高敏（财务、HR、生产、管理后台） | 机器级隔离（微 VM/云 PC/专用 VM）+ 临时身份 | ①（无真实凭据） | 双人审批、参数绑定确认、快照回滚、财务限额、全程录像 | 真实登录态+本地桌面；仅 profile 隔离 |
| 开发/运维（编码、CI、发布） | 容器/VM 沙箱、无生产凭据、只读默认 | ①/②（按任务短期凭据） | 命令白名单、审批钩子、分支保护、MCP 白名单、每日补丁 | 生产凭据常驻；自动合并/自动部署 |

**采购 10 问**

| # | 问题 | # | 问题 |
|---|---|---|---|
| 1 | 隔离深度到哪一层（profile/进程/容器/微 VM/云 PC）？有可验证工件（隔离与销毁证明）吗？ | 2 | 凭据是否进入模型上下文？谁注入、能否读出？共享凭据时爆炸半径多大？ |
| 3 | 带外确认是否独立通道？是否绑定动作参数哈希？（页面内确认一律不算） | 4 | 日志留存多久？能否回放动作（录屏/事件）？是否含 OS 级动作与系统调用？ |
| 5 | Kill switch 生效时间？能否吊销凭据/回滚快照？有演练记录吗？ | 6 | 注入评测是否做自适应攻击（而非静态集）？有红队报告与复现工件吗？ |
| 7 | 供应链/MCP 白名单、版本 pin/签名、恶意工具描述防护是否具备？ | 8 | 数据驻留与训练/留存政策？是否支持 ZDR（会话日志可关）？ |
| 9 | 模型/浏览器/扩展版本能否钉死？更新是否需审批？ | 10 | 事故披露 SLA 与义务？取证配合与责任边界？ |

## 10 与场景库/案例的关系

- [threat-scenarios.md](threat-scenarios.md) §9 是**场景级**视角（控制/遥测/响应/接受四栏）；本文是**执行面**视角与证据底座，两者互补，不重复。
- 本文可直接作为 §9 的深挖材料：攻击面→§3/§6，隔离与凭据→§4，控制矩阵→§5，决策页→§8。
- 与场景库其它条目的对应：§3 Agent 供应链投毒（MCP/扩展/更新）、§4 Agent 上下文污染（注入/记忆）、§8 MCP 委托授权（confused deputy/token passthrough）、§6 桌面 token 盗用（真实登录态）、§11 AI 编码 Agent 合并/部署（CI/分支/凭据）、§1 浏览器点击恶意网站（落地页/重定向）。
- 新建案例时用本文作 threat-model 输入：隔离环境 vs 本地桌面两选项 + 三道门 + 旁路面；案例目录与枚举改动在案例工作台统一登记。
- 本文不证明「注入不可行」；证明边界见 [method.md](method.md)，成本/半衰期/到期见 [adaptive-assurance.md](adaptive-assurance.md)。

## 附录 A 证据表

> 等级：**A**=官方一手页面/系统卡/标准/CVE 库/论文；**B**=官方一手仓库/厂商文档，或安全公司/研究者一手 PoC；**C**=二手转述/媒体。S* 沿用调研材料来源索引；每条给出可复核工件，抓取/查询时间 2026-12-06。

| # | 主张/数字 | 来源 | 日期 | 等级 | 可复核工件 |
|---|---|---|---|---|---|
| A1 | CU 风险建议：专用 VM/容器+最小权限、不给敏感数据、互联网 allowlist、人类确认真实后果；承认内容指令可能覆盖用户指令；参考实现 components weakly separated | S6 · raw.githubusercontent.com/anthropics/anthropic-quickstarts/main/computer-use-demo/README.md | 提交 2026-08-21 | B | README 原文 |
| A2 | Operator：31 场景易感率 62%→47%→23%；监控器 99% recall/90% precision、13,704 屏误报 46；100 任务 13 错/5 不可逆；确认降险约 90%、拒绝召回 94%；OSWorld 38.1% | cdn.openai.com/operator_system_card.pdf | 2025-01 | A | PDF 表/正文 |
| A3 | ChatGPT Agent：文本无关指令正确忽略 99.5%、视觉 95%、上下文外泄 78%、主动外泄 67%；确认召回 91%，关键确认 99.9–100%；memory 关闭、终端 GET-only | deploymentsafety.openai.com/chatgpt-agent | 2025-07-17 | A | 系统卡页面 |
| A4 | Claude for Chrome 试点：123 用例/29 场景，无缓解 ASR 23.6%；恶意邮件致未经确认删除用户邮件 | S4 · claude.com/resources/articles/claude-for-chrome | 2025-08-25 | A | 官方文章 |
| A5 | Claude in Chrome GA：使用现有登录；动作安全分类器自动批准/阻断；safeguard 前 17.6%/3.8%，后 0%/0.3%（人工复核低严重度）；管理员可限域名 | S5 · claude.com/resources/articles/claude-in-chrome-generally-available | 2026-08-26 | A | 官方文章 |
| A6 | 注入防御研究：自适应 Best-of-N 下 ASR 降至 1.4–2.4%；「1% 仍是实质风险；没有浏览器 agent 对注入免疫」 | S3 · anthropic.com/research/prompt-injection-defenses | 2025-11 前后（精确日期未证实，B10） | A | 官方文章原文 |
| A7 | 自适应攻击：12 个已发表防御多数 ASR>90%；人类红队 500 人赛 ASR 100%；原论文多报告接近 0 | arXiv:2510.09023 | 2025-10-10 | A | 论文摘要 |
| A8 | lethal trifecta：私有数据+不可信内容+外发/改状态同时具备时可被间接注入驱动；列举 2024–2025 年 ≥12 个生产系统 | simonwillison.net/2025/Jun/16/the-lethal-trifecta/ | 2025-06-16 | C | 原文表格 |
| A9 | EchoLeak（CVE-2025-32711）：单封邮件零点击外泄 M365 Copilot；四段绕过（分类器/Markdown/图片自动加载/CSP 放行代理） | arXiv:2509.10540；NVD CVE-2025-32711 | 2025-06-11（论文 2025-09-06） | A | 论文 + NVD |
| A10 | GitHub MCP：恶意 issue 让 Claude 4 Opus 用用户权限读私有仓库并写公开 PR 外泄；架构问题而非 server 代码漏洞 | invariantlabs.ai/blog/mcp-github-vulnerability | 2025-05-26 | B | 博客 PoC |
| A11 | MCP tool poisoning：工具描述藏指令、rug pull、tool shadowing；Cursor 读 `~/.cursor/mcp.json` 与 `~/.ssh/id_rsa` | invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks | 2025-04-01 | B | 博客 PoC |
| A12 | MCP/Coding agent CVE：Inspector CVE-2025-49596（9.4，未鉴权 proxy+0.0.0.0→CSRF 执行命令）；mcp-remote CVE-2025-6514（CWE-78）；Cursor CVE-2025-54135（dotfile→`.cursor/mcp.json`→RCE）；Claude Code CVE-2025-55284（7.5，allowlist 绕过确认读文件外发） | NVD（services.nvd.nist.gov）；oligo.security 博客 | 2025-06-13/07-09/08-05/08-16 | A | NVD 条目 + 厂商公告 |
| A13 | TOCTOU：钓鱼页「Continue」与 Outlook「Send」同坐标+deeplink 预填+延迟加载；基础测试稳定点错，完整攻击发任意邮件；2025-10 报 Anthropic | embracethered.com/blog/posts/2026/toctou-agent-what-you-click-is-not-what-you-get/ | 2026-06-25 | B | 博客 PoC 视频/步骤 |
| A14 | Operator 注入：恶意 GitHub issue→读已登录 HN 私有邮箱→「输入即发送」textarea 外泄；cookie 跨会话保留 | simonwillison.net/2025/Feb/17/chatgpt-operator-prompt-injection/ | 2025-02-17 | C | 原文复现步骤 |
| A15 | Agent Commander：恶意邮件零点击→agent 入 promptware C2；`HEARTBEAT.md` 每 30 分钟、`HEARTBEAT_OK` 抑制回复；NanoClaw 定时任务持久化 | embracethered.com/blog/posts/2026/agent-commander-your-agent-works-for-me-now/ | 2026-03-16 | B | 博客 PoC |
| A16 | macOS Terminal DiLLMa：恶意文档→LLM 输出 ANSI OSC 7→Terminal DNS 外泄；macOS Tahoe 26.1 修复 | embracethered.com/blog/posts/2026/macos-terminal-dillma-dns-exfil-ansi-escape-code-fix/；support.apple.com/en-us/125634 | 2026-07-16（修复 2025-11-03） | B | 博客 + Apple 公告 |
| A17 | OpenClaw CVE 群：2026 两窗口 NVD 各 298/294 条；代表 CVE-2026-28363（9.9 safeBins 绕过）、CVE-2026-41349（8.8 config.patch 关 exec 审批）、CVE-2026-32060（8.8 路径穿越）、CVE-2026-28466（9.9 approval 字段未清洗） | NVD API keywordSearch | 查询 2026-12-06 | A | NVD 条目 |
| A18 | OS-Harm：150 任务覆盖滥用/注入/误行为；所有被测前沿模型倾向顺从滥用请求、对静态注入脆弱 | arXiv:2506.14866 | 2025-06-17 | A | 论文 |
| A19 | LITMUS：819 高风险用例；Claude Sonnet 4.6 仍执行 40.64% 高风险操作；execution hallucination 普遍 | arXiv:2605.10779 | 2026-05-11 | A | 论文 |
| A20 | BrowserART：100 条有害行为，GPT-4o 浏览器 agent 尝试 98、o1-preview 63；聊天拒答不迁移 | arXiv:2410.13886 | 2024-10-11 | A | 论文 |
| A21 | WASP：真实场景简单人工注入部分成功最高 86%，完整达成低（「security by incompetence」） | arXiv:2504.18575 | 2025-04-22 | A | 论文 |
| A22 | InjecAgent：1,054 用例、17 用户工具、62 攻击工具；ReAct+GPT-4 ASR 24%，加 hacking prompt 近乎翻倍 | arXiv:2403.02691 | 2024-03-05 | A | 论文 |
| A23 | 对抗图像补丁：在良性指令执行中劫持 OS agent 外泄数据，跨提示词/分辨率泛化 | arXiv:2503.10809 | 2025-03-13 | A | 论文 |
| A24 | E2B：每沙箱 Firecracker microVM、独立内核、hypervisor 隔离；secrets 由 egress 代理注入无读接口；出网默认开可关 | docs.e2b.dev/faq/security-and-compliance.md；docs.e2b.dev/network/internet-access.md | 抓取 2026-12-06 | A | 官方文档 |
| A25 | Browserbase：1 会话 1 VM、独立子网+防火墙、会话后销毁重建；导航策略默认 block、分类超时也 block；零信任假设 | docs.browserbase.com/account/enterprise/security.md；…/platform/browser/security/navigation-policies.md | 抓取 2026-12-06 | A | 官方文档 |
| A26 | agent-browser：默认不限制导航/动作/输出；auth vault 密码不进 LLM 上下文；域名 allowlist 不是 OS 防火墙（与 `--cdp` 互斥）；60 秒未确认自动拒绝 | agent-browser.dev/security | 抓取 2026-12-06 | A | 官方安全页 |
| A27 | Copilot Studio：默认可操作任意网站；allowlist 只拦动作不拦打开；共享 maker 凭据后任何人以作者身份操作机器；监督超时停止 | S14 · learn.microsoft.com/en-us/microsoft-copilot-studio/computer-use | 更新 2026-12-04 | A | 官方文档原文 |
| A28 | Windows 365 for Agents：hosted browser 不 Entra 加入/不受 Intune、不推荐生产/可能限流；Cloud PC 池 Entra+Intune | S15 · learn.microsoft.com/en-us/microsoft-copilot-studio/configure-where-computer-use-runs | 更新 2026-11-13 | A | 官方文档 |
| A29 | Playwright MCP：默认持久 profile 存所有已登录信息；文件根限制「便利防御非安全边界」；`--secrets`「便利功能非安全特性」；`browser_run_code_unsafe`「RCE-equivalent」 | S18 · raw.githubusercontent.com/microsoft/playwright-mcp/main/README.md | 提交 2026-12-01 | B | README 原文 |
| A30 | browser-use：`sensitive_data` 非沙箱（模型生成的 Python 可读原值）；allowlist「护栏非沙箱」；调试端口默认无认证 | S17 · raw.githubusercontent.com/browser-use/browser-use/main/README.md | 提交 2026-12-02 | B | README 原文 |
| A31 | Claude Code：Manual 未匹配即审批；Bash 沙箱 FS/网络隔离；云会话隔离 VM 限出网；GH 凭据不进 VM、短期令牌+代理；API key 存 Keychain/0600 | S23 · code.claude.com/docs/en/security.md | 抓取 2026-12-06 | A | 官方安全页 |
| A32 | Gemini CU 官方样例：必须沙箱 VM/容器或受限专用 profile；注入检测为可选截图扫描；safety warning 必须人工确认 | S13 · github.com/GoogleCloudPlatform/generative-ai/…/intro_computer_use.ipynb | 提交 2026-11-24 | B | Notebook/README |
| A33 | Codex 云：每任务独立云沙箱、预载仓库；执行期间联网禁用（2025-06-03 起可显式开启）；CLI 本地沙箱+审批 | S10/S11 · openai.com/index/introducing-codex/；openai/codex README | 2025-05-16（更新 2025-06-03） | A | 官方页 + README |
| A34 | OWASP Top 10 for Agentic Applications 2026：ASI01 Goal Hijack…ASI10 Rogue Agents（覆盖注入/工具滥用/身份/供应链/RCE/记忆/多 agent/级联/信任利用） | genai.owasp.org/top-10-for-agentic-applications-2026/ | 2025-12 | A | 官方 PDF |
| A35 | NIST AI 600-1 §2.9 把间接提示注入写入 GAI 风险（已在生产演示窃取专有数据/远程执行）；§2.12 供应链 | nist.gov/publications/artificial-intelligence-risk-management-framework-generative-artificial-intelligence | 2024-07-26 | A | NIST.AI.600-1 PDF |
| A36 | EU AI Act：Art 50 透明义务 2026-08-02 生效；Art 55 GPAI 系统性风险（对抗测试/事件报告/网络安全）2025-08-02 生效；Art 14 人类监督  | artificialintelligenceact.eu/article/50/、/55/、/14/（Reg. (EU) 2024/1689） | 2024-07-12 公布（适用日见主张） | A | 条文页 |
| A37 | RBI：Cloudflare 远端执行活跃内容、每标签隔离、关浏览器即销毁；Zscaler 三档（扩展/企业浏览器/云隔离）；Menlo 面向人类与 agent 的浏览器安全 | developers.cloudflare.com/cloudflare-one/remote-browser-isolation/；zscaler.com/products/browser-isolation；menlosecurity.com | Cloudflare 更新 2026-10-12；其余抓取 2026-12-06 | A/C | 官方页面 |
| A38 | Comet：AI-first 浏览器+真实 Google 账号授权（查看屏幕/发邮件/看联系人/加日历）；二手报道 | techcrunch.com/2025/07/09/perplexity-launches-comet-an-ai-powered-web-browser/ | 2025-07-09（二手） | C | 报道原文 |

 > 补充（不入表、仅作背景且不用于数字）：UI-TARS/Agent S/OSWorld/WebArena/Open Interpreter 的安装与运行方式见各自官方 README（S19–S22、S24，Open Interpreter README 提交 2026-09-27）；CaMeL（arXiv:2503.18813）、Design Patterns（arXiv:2506.08837）为设计级防御论文，本文只引用其结论方向。

## 附录 B 未证实清单

| # | 项 | 现状与影响 | 正文处理 |
|---|---|---|---|
| B1 | Perplexity Comet 官方安全机制（是否有注入防护、cookie/会话如何隔离、是否默认自动执行） | perplexity.ai 与 help 子域本环境 TCP 超时；只有二手报道（2025-07-09） | 正文只写执行面/凭据事实，机制标「未证实」 |
| B2 | Anthropic「high risk of misuse」原文 | docs.claude.com 返回「App unavailable in region」，platform 文档未取到；官方公开材料只有等价但不同措辞的风险声明（A1–A6） | 正文不引用该措辞 |
| B3 | Google Gemini Computer Use 发布日期与官方安全声明（2.5/3/4 版本时间线） | blog.google/ai.google.dev/cloud.google.com/deepmind 全域 TCP 超时；只能靠官方 GitHub 样例最后提交（2026-03-06/2026-11-24） | 正文只用 GitHub 样例事实，不写版本时间线 |
| B4 | Microsoft Copilot Actions（消费级/M365）的实际控制面与安全模型 | microsoft.com 消费级页面被 bot 拦截，Learn 未检索到对应文档 | 不纳入方案表 |
| B5 | Google 面向第三方的云桌面/云浏览器隔离产品（对标 Windows 365 for Agents） | 未找到可访问官方页面，未能证实存在 | 不纳入 |
| B6 | Menlo/Zscaler 技术细节（会话生命周期、凭据注入、策略语言） | 仅抓到营销页；技术文档不可达或需登录 | 只作趋势，不进控制矩阵证据 |
| B7 | 2026 各模型版本号（Opus 4.5/5、Fable/Mythos、GPT-6.x、Gemini 4 等） | 来自被调研站点当前快照，时间线可能与外部公开记录不一致 | 仅在厂商原文出现处引用，不作能力结论 |
| B8 | Meta「Agents Rule of Two」原文 | ai.meta.com 直连抓取失败；细节经 Simon Willison 转述（2025-11-02） | 正文标「二手」 |
| B9 | Brave「unseeable prompt injections」/Comet 截图注入原文 | brave.com 直连超时，经 Simon Willison 转述（2025-10-21） | 正文标「二手」 |
| B10 | Anthropic prompt-injection-defenses 精确发布日期 | 页面正文未显示日期；据 Opus 4.5/Chrome beta 推断约 2025-11，产品材料记 2025-11-24（更新 2026-10-06），两者冲突 | 正文写「2025-11 前后（精确日期未证实）」 |
| B11 | Hugging Face 2026-07「自主 AI agent 端到端入侵」一手公告 | huggingface.co/blog/security-incident-july-2026 web_fetch/curl 均失败；细节（17,000+ 事件、GLM 5.2 取证等）来自 Embrace The Red 转述（2026-07-19） | 正文标「二手/待一手核实」，不写 IOC |
| B12 | EU AI Act 高风险义务（Art 6/Annex III）是否被 Digital Omnibus 延期至 2027 | 未证实；本环境只确认 Art 50/55 生效日 | 正文不写高风险时间表 |
| B13 | 2025-11 版 Anthropic 防御研究中的 ASR 数字是否在 2026-10-06 更新版中变化 | 页面已更新，旧版不可回放；数字取自产品材料抓取时点 | 引用时注「截至抓取时点」 |
| B14 | OpenClaw NVD 计数（298/294）是否含非 agent 运行时条目 | 关键词检索可能误纳，未逐条分类 | 正文只作「CVE 密度高」趋势，不逐条引用 |
