# 定理包分类与索引

> 本文回答三件事：做架构设计时先找哪一类定理；每条定理归到哪个**架构领域**
> （`category`）和**机制层次**（`layer`）；现有哪些包可引用。
> 格式见 [theorem-pack-format.md](theorem-pack-format.md)，流程见
> [theorem-pack-guide.md](theorem-pack-guide.md)，标准包目录见
> [theorem-pack-catalog.md](theorem-pack-catalog.md)。

## 1. 分类原则

- 每条定理带两个自由 slug：
  - `category` —— **架构设计领域**，回答「用户设计哪类系统时会需要它」，决定
    开箱即用的检索入口；一包/一条可多分类。
  - `layer` —— **机制层次**，回答「定理描述的是栈的哪一层」，决定包内文件与
    命名空间组织；标准 12 个 + 已登记扩展层（见 §3）；`packs/` 家族另有
    包级保留值（`core`/`adapter`/`scenario` 与机制线同名值，见 §3.1）。
- 分类只用于检索与组织，**不改变证据等级**。`category` 不因跨域而提升结论。
- 标准分类固定 slug；新增分类按 §4 的规则登记，不复用已有 slug 表示不同含义。
- 分类登记是评审材料：未登记的 slug 不应出现在 `PackMeta.categories` 与
  `Entry.category` 中；发布评审时退回补登记。

## 2. 标准架构分类

| slug | 领域 | 典型设计问题 | 常见基础命题族 |
|---|---|---|---|
| `access-control` | 访问控制 | 谁能对什么执行什么？默认拒绝？授权是否完备？ | 完全中介、默认拒绝、授权单调性、角色/策略一致性 |
| `isolation` | 隔离 | 租户/容器/VM 之间能否互不可见/不可影响？ | 状态等价、不可观测性、ID 映射单射、资源不共享 |
| `confinement` | 限制与沙箱 | 进程被限制后还能做什么？过滤器是否封闭？ | 系统调用封闭、过滤器确定性、能力单调下降 |
| `least-privilege` | 最小权限 | 主体权限是否只降不升？权限边界在哪？ | 权限偏序、降权不可逆、特权集合最小性 |
| `identity-auth` | 身份与认证 | 凭据能否伪造？会话撤销是否完备？ | 认证不可伪造、会话新鲜性、撤销完备、绑定关系 |
| `trust-boundary` | 信任边界与 TCB | 信任从哪来？TCB 多大？证明是否依赖被信组件？ | TCB 最小性、信任传递、证明只依赖白名单假设 |
| `monitoring-audit` | 监控与审计 | 事件能否被抵赖？日志完整性？ | 只追加、事件不可否认、审计覆盖完备 |
| `data-protection` | 数据保护 | 数据在静止/传输/使用中是否保密与完整？ | 加密完整性、密钥隔离、AEAD 语义、访问控制绑定 |
| `network-security` | 网络安全 | 默认拒绝？路径是否可验证？分段是否有效？ | 图可达性、默认拒绝、mTLS 绑定、策略一致性 |
| `supply-chain` | 供应链与完整性 | 制品/依赖是否可验证？构建是否可复现？ | 签名验证、依赖固定、可复现构建、信任链 |
| `resilience-recovery` | 韧性与恢复 | 故障时 fail-open 还是 fail-closed？恢复是否有界？ | fail-safe 状态机、恢复有界、副本一致性 |
| `policy-enforcement` | 策略执行 | PEP/PDP 是否分离？决策与执行是否一致？ | 决策函数正确性、执行点完备、策略一致性 |

### 2.1 已登记扩展分类（v1.3）

扩展分类用于标准 12 类装不下的跨域主题；它们与标准分类同等登记、同等可检索，但明确标注为扩展，避免标准表膨胀。

| slug | 领域 | 典型设计问题 | 常见基础命题族 | 登记理由 |
|---|---|---|---|---|
| `cryptography` | 密码学配置与算法敏捷性 | 算法配置是否被证明覆盖？换算法是否重写证明？原语假设是否显式？ | 原语基础假设（`primitiveAssumption`）、双算法 `ConfigMatches`、算法退役处置 | 密码学原语不证、只作假设；但「配置与算法选择」是定理包必须显式处理的内容，`data-protection` 覆盖不了「算法可更换」这一维度 |
| `runtime-hooks` | 运行时钩子与扩展点 | 钩子是否完备？是否存在绕过钩子的效果？钩子失败时行为是否安全？ | 钩子完备性、无未中介副作用、逃逸不可能、钩子失败安全 | 容器运行时钩子、网关过滤器、Agent/插件工具钩子共享同一类「扩展点是否被完全中介」的命题，跨栈复用价值高 |
| `canonicalization` | 解析与规范化 | 代理与后端看到的请求是否是同一个对象？编码/路径/缓存键规范化是否一致？差异能否绕过鉴权或路由？ | 规范化幂等、视图一致（`CanonicalAgreement`）、无差分绕过、无路由混淆、无缓存键混淆、无请求走私 | 反向代理 + 多语言后端（nginx、Tomcat、Django、Go 等）的解析差异是独立于内核与网络层的应用数据面问题，标准 12 类无对应域；`proxy` 层是可复用的机制层次 |
| `request-routing` | 请求路由与匹配 | 路由匹配用的是原始路径还是规范化路径？前缀/尾斜杠/路径参数是否导致越界匹配？ | 路由匹配确定性、规范化后路由一致、尾斜杠/点段/编码斜杠语义、路由优先级 | 路由匹配与鉴权匹配共用同一路径视图；该主题反复出现在网关、框架、Servlet 容器与多租户场景中，单列便于跨适配器复用 |
| `http-semantics` | HTTP 消息语义边界 | 请求边界如何确定？`Content-Length`/`Transfer-Encoding` 冲突时谁说了算？ | 消息边界确定性、CL/TE 冲突拒绝（走私帧判定）、hop-by-hop 头处理、缓存键组成 | 走私/缓存投毒类命题横跨代理、运行时与框架，既非 `network-security` 的可达性也非 `data-protection` 的加密语义；作为 HTTP 语义层单独登记 |
| `agent-security` | Agent 与工具调用安全 | 模型/工具/记忆/多租户会话的权限边界在哪？工具调用是否被完全中介？ | 会话隔离、工具调用能力子集、上下文/记忆隔离、钩子完备性、逃逸不可能 | Agent 场景包（多租户 Agent、Agent 插件）的发布单元需要以场景域检索；与 `agent` layer 配合使用，不替代 `access-control`/`isolation` |

新增扩展分类的规则见 §4；扩展分类不改变「标准 12 类 + 扩展层」的检索结构，也不表示该主题优先于标准分类。

## 3. 机制层次（`layer`，保留值）

标准 12 层 + 已登记扩展层。v1.0 登记了 `policy`；v1.3 登记 5 个扩展层（`agent`、`plugin`、`language-runtime`、`proxy`、`crypto-protocol`），用于覆盖非内核栈的定理包。

| layer | 层次 | 典型内容 |
|---|---|---|
| `kernel` | 内核核心 | 系统调用边界、权限检查、引用计数、对象生命周期 |
| `hypervisor` | 虚拟化层 | VM 隔离、内存/设备虚拟化、TEE 与 attestation |
| `namespace` | 命名空间 | 视图隔离、ID 映射、挂载传播 |
| `cgroup` | 资源控制 | 资源限制、统计隔离、层级约束 |
| `capability` | 能力 | 能力集合、降权、文件能力 |
| `seccomp` | 系统调用过滤 | 过滤器语义、允许集封闭、返回值 |
| `lsm` | 强制访问控制 | 策略钩子、标签、完全中介 |
| `mount` | 挂载与文件系统 | 挂载隔离、只读语义、路径解析 |
| `ptrace` | 调试与注入 | 跟踪关系、注入防护、Yama 语义 |
| `ebpf` | 可编程内核 | 程序类型/帮助函数、验证器健全性 |
| `io_uring` | 异步 I/O | 环缓冲区、注册资源、生命周期 |
| `runtime` | 容器/沙箱运行时 | OCI 配置语义、容器边界、运行时策略 |
| `policy` | 策略判定（v1.0 登记的扩展层） | 授权决策、默认拒绝、撤销语义 |
| `agent` | Agent 运行时（v1.3 登记的扩展层） | 会话/工具调用边界、上下文与记忆隔离、计划-执行分离 |
| `plugin` | 插件/扩展机制（v1.3 登记的扩展层） | 插件权限边界、钩子完备性、清单与能力声明、逃逸不可能 |
| `language-runtime` | 语言运行时 / 解释器（v1.3 登记的扩展层） | 沙箱语义、模块加载、权限模型（如 capability-based runtime） |
| `proxy` | 数据面代理 / 网关（v1.3 登记的扩展层） | 过滤器链、转发与鉴权顺序、连接复用、策略一致性 |
| `crypto-protocol` | 密码协议（v1.3 登记的扩展层） | 握手状态机、密钥派生、算法协商、会话绑定 |

扩展层登记理由：

- **`agent`**：Agent 系统的安全边界主要不在内核，而在「模型/工具/记忆/多租户会话」之间的对象级权限。用 `runtime` 描述会丢失「同一进程内的逻辑隔离」语义，因此单列。
- **`plugin`**：插件/扩展机制的核心命题是「扩展点是否被完全中介」与「扩展是否有超出声明能力的副作用」，与 `runtime` 的容器边界不同；Agent 工具钩子、网关过滤器、容器运行时钩子可共享这一层。
- **`language-runtime`**：语言运行时（解释器、WASM 运行时、脚本沙箱）的隔离靠语言/解释器语义而非内核机制，归入 `runtime` 会让「容器运行时」与「语言沙箱」混在一起。
- **`proxy`**：网关/代理的定理多是「过滤器链顺序、转发前后鉴权、连接复用不跨主体」这类数据面性质，归入 `network-security` 会与「网络可达性」混淆；单列便于适配器（Envoy 等）复用。
- **`crypto-protocol`**：握手/密钥派生/算法协商的定理属于协议状态机层，既不是 `data-protection` 的数据语义，也不是 `cryptography` 的配置层；单列避免把协议证明与算法假设混为一谈。

说明：

- 扩展层与标准层同等有效；「不在标准 12 层」不等于无效。
- 层只用于组织与检索，**不改变证据等级**；层多不等于证明强。
- `crypto-protocol` 层不建立密码学原语定理线：原语仍是 `primitiveAssumption`，该层只承载协议状态机与算法协商的结构性定理。
- 新层次用自有小写 slug 并在 §4 登记；消费方不应假设「不在上表 = 无效」，但发布评审要求已登记。

### 3.1 包级 layer 保留值（`packs/` 家族）

`layer` 在包级还有一组**保留值**，用于标记条目出自哪类包、以及机制线自身的组织层。
它们与 §3 的机制层次表并存，不参与「栈的哪一层」检索排序：

| layer | 用途 | 说明 |
|---|---|---|
| `core` | 语义内核条目 | 指代 `secarch-core` 的转移系统/不变量/威胁模型条目（`category` 为 `access-control` 或 `policy-enforcement`） |
| `isolation` / `mediation` / `capability` / `trust-boundary` / `hook` / `identity-binding` / `audit-integrity` | 机制线层次 | 理论包条目沿用其机制名作为 `layer`，与同名 `category` **不是同一字段**：`category` 是架构领域，`layer` 是机制线归属；`identity-binding` 与 `audit-integrity` 为 v1.3 新增机制线，已纳入 P2 安全层 |
| `governance` | 治理型保证层（v1.3 新增机制线，**不属于 P2 安全层**） | `secarch-governance` 的条目使用：损失有界、可撤销、可归因等治理型不变量；检查器不按安全层校验，但结论上限受 method §17 约束 |
| `proxy` | 数据面解析层 | `secarch-canonicalization` 与 `secarch-adapter-httpproxy` 的条目使用；对应 §3 扩展层 `proxy`（v1.3 已登记） |
| `adapter` | 适配器实例化条目 | `packs/adapters/*` 的条目；不改变上游理论条目的层 |
| `scenario` | 场景端到端条目 | `packs/scenarios/*` 的条目；组合适配器与理论结论，不发明不受约束的不变量 |

规则：

- 包级保留值是受控词表；新增值需按 §4 登记，不得用 `x-` 前缀绕过。
- `packs/SPEC.md` §9 的 layer 枚举是历史快照，**以本表为受控词表**；`proxy` 与 `core`
  按本节登记，等 SPEC 下次修订时并入其枚举。
- 条目 `layer` 与 `PackMeta.categories` 是不同字段：前者决定文件/命名空间组织，
  后者决定检索入口；不要把 `layer` 值写入 `categories`（见 §4 的已知偏差条款）。

## 4. 扩展分类规则

- slug 规则：`^[a-z][a-z0-9-]*$`，语义单一，不复用。
- 新增 `category`：扩展分类登记到 §2.1 表格（slug、领域、设计问题、命题族、登记理由），并在包 README 说明选用理由；只有当某主题跨多个标准域且反复出现时，才考虑扩展分类，优先复用标准 12 类。
- 新增 `layer`：属格式层变更，按格式文档 §12 的版本政策处理（加默认值/新增枚举值算 1.x，破坏性改 2.0），并在 §3 追加一行；发布评审要求层已登记。
- 分类登记本身只改本文档；`packs/` 检查器若实现分类校验，以本文为准；未登记分类在 P3 评审时退回补登记。
- 分类 slug 与 `PackMeta.categories`、`Entry.category` 必须逐字一致；不做大小写/复数归一化。
- **已知偏差（2026-12 同步实测）**：`packs/adapters/secarch-adapter-httpproxy` 的
  `PackMeta.categories` 仍含 `proxy`、`runtime`（`layer` 值误入分类字段）；
  `secarch-adapter-container` 有条目 `category` 取 `capability`（机制线名）；
  `secarch-scenario-gateway-authn` 有伴随条目用 `aggregate`、`algorithm-agility`、
  `mediation`、`nonvacuity`。按 §7「不追溯修改已发布包」暂不追溯；新包必须只用
  §2/§2.1 已登记 slug，下次 minor 版本统一归一（主分类用登记值，补充信息放说明字段）。

## 5. 基础开源定理/资产分类

「基础开源定理」指做架构设计时反复需要、最好能开箱即用的命题。按域给出建议的
Lean 形态与可参照的开源基础（实现/规范），包作者可按此选题：

| 分类 | 建议的 Lean 形态 | 可参照的开源基础 |
|---|---|---|
| `access-control` | 集合谓词 + 可达性 + 完全中介定理 | SELinux、AppArmor、Open Policy Agent |
| `isolation` | 状态等价/不可观测 + 映射单射 | Linux namespaces、KVM、OCI runtime spec |
| `confinement` | 有限状态机 + 允许集封闭 | seccomp-bpf、Landlock、gVisor |
| `least-privilege` | 偏序 + 降权单调性 | Linux capabilities、IAM 策略模型 |
| `identity-auth` | 协议状态机 + 不可伪造/撤销 | OAuth 2.1、OIDC、TLS 1.3（RFC 8446） |
| `trust-boundary` | 信息流 + TCB 最小性 | TEE（SEV/TDX）、远程证明、TPM |
| `monitoring-audit` | 只追加日志 + 事件完备性 | auditd、transparency log、Sigstore Rekor |
| `data-protection` | AEAD 语义 + 密钥隔离 | TLS 1.3、dm-crypt、age |
| `network-security` | 图可达性 + 默认拒绝 | eBPF/Cilium、NetworkPolicy、mTLS |
| `supply-chain` | 签名验证 + 依赖固定 | Sigstore/cosign、SLSA、in-toto |
| `resilience-recovery` | fail-safe 状态机 + 恢复有界 | Kubernetes 控制器、副本协议 |
| `policy-enforcement` | 决策函数正确性 + PEP/PDP 分离 | OPA、admission controller、Envoy RBAC |
| `cryptography` | 原语假设 + 双算法配置匹配 + 算法退役处置 | TLS 1.3 套件、HPKE（RFC 9180）、BoringSSL/OpenSSL 算法配置 |
| `runtime-hooks` | 钩子完备性 + 无未中介副作用 + 逃逸不可能 | OCI runtime hooks、Envoy filter chain、MCP 工具调用 |
| `canonicalization` | 规范化函数 + `CanonicalAgreement`（视图一致）+ 差分绕过反例 + 走私帧判定 | RFC 3986 §5.2.4/§6、RFC 9110 §3.2、RFC 9112 §6.3、WHATWG URL |
| `request-routing` | 路由关系 + 规范化前后匹配一致 + 尾斜杠/点段/编码斜杠语义 | nginx `merge_slashes`/`proxy_pass` URI、Spring `PathPattern`、Go 1.22 `ServeMux` |
| `http-semantics` | 消息边界谓词 + CL/TE 冲突拒绝 + 缓存键组成 | RFC 9112 §6、OWASP WSTG-CONF-07、RFC 9110 缓存章节 |
| `agent-security` | 会话/工具隔离 + 能力子集 + 上下文与记忆边界 | MCP 工具调用、Agent 插件清单与钩子模型 |

选题原则：优先「结构性、与实现解耦、能被多个设计复用」的命题（默认拒绝、
完全中介、撤销完备、TCB 最小性），再考虑具体产品性质。

## 6. 已有包索引

新增包或发版时更新本表；引用一律用
`<pack-id>@<pack-version>#<entry-id>`，并注明表中「限制」列。

`packs/` 家族（`secarch-core` + 9 个理论包 + 6 个适配器包 + 4 个场景包，20 个包已于 2026-12-07 全部落盘）的完整目录、条目/定理数与消费关系见 [theorem-pack-catalog.md](theorem-pack-catalog.md)；本表只登记**已发布包 / 参考实现 / 模板**。`packs/` 家族目前尚未按包打发布 tag，「已落盘」不等于「已发布」；发布后按 §7 在本表追加一行。

> 版本注：本表历史版本（v1.3 前）按「1 core + 5 理论 + 5 适配器 + 3 场景」理解 `packs/` 家族；
> 2026-12 起实际为 20 包口径（core 1 / theory 9 / adapters 6 / scenarios 4），
> 新增 `secarch-canonicalization`、`secarch-identity-binding`、`secarch-audit-integrity`、`secarch-governance`（理论）、
> `secarch-adapter-httpproxy`（适配器）与 `secarch-scenario-parser-differential`（场景）；
> 其中 identity-binding、audit-integrity 与 governance 为候选包，尚未达到 ≥2 适配器消费门槛。

| pack id | 版本 | categories | 条目/定理 | 状态 | 引用方式 | 限制 |
|---|---|---|---|---|---|---|
| `os-sec-theorem-pack` | 0.3.0 | `access-control`、`isolation`、`confinement`、`monitoring-audit` | 43 条 / 53 定理 | 参考实现（TOML 条目，非 Lean v1.3 包） | 仓库内 README 与条目 id；迁移完成前不作引用证据包 | 见下方「参考实现限制」 |
| `example-theorem-pack` | 0.1.0 | `access-control`、`isolation` | 2 条 / 5 定理 | Lean 模板（最小可构建示例，v1.3 字段） | `example-theorem-pack@0.1.0#example.isolation.default-deny` | 教学示例，不含真实组件证据 |

### 参考实现限制（`os-sec-theorem-pack` 0.3.0）

审计结论：43 条 TOML 数据干净（无缺失必填/重复 id/区间倒置），Lean 侧 53 条定理
可复现、0 `sorry`、仅 `propext`/`Quot.sound` 公理；但它仍是**条目型参考实现**，
迁移到本格式前有四个已知问题：

1. 3 条模型级证据（`isolation` 中基于本包抽象 `IdMap` 模型的条目）被标为
   `machine-checked`，引用时会被误当成实现级证据；
2. `tools/tp.py validate` 不读 JSON Schema，无法拦截非法 id、超长字段等；
3. `tools/dockercheck.py --emit-lean` 产物不可编译，`--userns-remap` 映射未经真实
   `inspect` 验证；其输出不能作为证据；
4. 文档计数互相矛盾（35/39/43/53 并存），以 Lean 实际编译结果为准。

迁移方式见格式文档 §13；迁移完成前，该包只作为**命题来源与参考实现**登记，不作
为可引用证据包。

## 7. 索引维护

- 新包登记：pack id、版本、categories、条目/定理数、状态、引用串示例、限制。
- 发版/复审：更新版本与日期；过期条目标「勿引用」并说明原因。
- 索引中的「状态」只描述成熟度（规划/模板/参考实现/已发布/已迁移/已过期），**不是证据等级**；
  证据等级看条目 `status` + `evidenceSubject`。
- `packs/` 家族包发布后，先更新 [theorem-pack-catalog.md](theorem-pack-catalog.md)，再在本表 §6 追加一行（避免两处计数不一致）。
- 分类变更：扩展分类/扩展层在 §2.1、§3 登记后，检查已发布包的 `categories` 是否需要补登记；不追溯修改历史包（历史包保持发布时分类）。
