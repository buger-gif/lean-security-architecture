# Lean 安全资产地图：按架构场景

> 参考页。文中的 Lean 路径相对 skill 根目录。
>
> 本文只回答一个问题：**做这类架构设计时，有没有现成的 Lean 证明包/定理包可以直接用？**
> 结论先行：**场景级的 Lean 包基本为零。** 能复用的是横向的 7–8 个资产，加上四种"可搬用的东西"（语义骨架、属性模式、证明工程、反例模式）。每个场景仍需自建 200–500 行薄模型。

---

## 1. 场景级结论

| 架构场景 | 有现成 Lean 包吗 | 可直接复用的 Lean 资产 | 必须自建的模型与定理 |
|---|---|---|---|
| **微服务隔离** | **没有** | Cedar（服务间授权决策）；seLe4n（能力隔离的写法，不是库） | 服务图、身份、允许边、mTLS 绑定；default-deny、reachability soundness、identity binding、no-bypass |
| **Docker/K8s 防误配置与逃逸** | **没有** | seLe4n/NØNOS 的 W\^X 与能力不变式（模式）；LNSym（syscall/汇编级）；Sail（ISA 语义） | `PodSpec → Escapable` 判定、`AdmissionPolicy → Compliant`、`Compliant ⇒ ¬Escapable`、基线覆盖性 |
| **客户端零信任** | **没有** | Cedar（条件访问策略）；SecurityNotation（Dolev-Yao 骨架）；LeanTLS（TLS 1.3 实现，部分证明）；ArkLib（密码原语） | 设备姿态、会话、token scope、撤销；`no_attestation_no_access`、scope 单调、撤销完备、无旁路 |
| **对象存储 OSS 易用性 vs 安全** | **没有** | Cedar（资源授权 + 策略等价/切片） | 桶策略/ACL/预签名 URL 语义；`no_public_by_default`、`ACL ⊆ Policy`、`presigned scope`、SSE/版本化约束 |

**一句话**：这些场景的"执行层"（Cilium、Kyverno、SPIRE、MinIO/S3）都是成熟开源项目；但它们的**安全语义没有 Lean 化**。Lean 侧能提供的是"论证框架"，不是"开箱即用的定理包"。

---

## 2. 横向可复用资产（真正能拿来就用的部分）

| 资产 | 类型 | 能复用什么 | 不能复用什么 | 许可 | 成熟度 |
|---|---|---|---|---|---|
| **Cedar / cedar-spec** | 策略语言 + Lean 语义与证明 | 授权语义、deny-overrides、default-deny、策略切片、类型检查、符号编译、验证器健全/完备；Rust 实现 + DRT | 认证、会话、数据流、非干扰、K8s/Istio 配置语义 | Apache-2.0 | 高（AWS 生产、CNCF Sandbox） |
| **LNSym** | Armv8 机器码符号模拟 | 汇编程序功能正确性、密码例程等价、常数时间属性的表达 | 仅 AArch64；不提供安全属性本体 | Apache-2.0 | 中 |
| **Sail（+ Lean backend）** | ISA 语义 | 硬件语义底座（RISC-V/Arm/CHERI），可支撑内核/密码/编译器证明 | 仅 ISA；Lean 后端 WIP，生成代码不可执行/未打磨 | BSD-2-Clause | 高（RISC-V 官方）/ 中（Lean） |
| **ArkLib / leanVM** | 证明系统与 zkVM | SNARK 完备性/knowledge soundness、FRI/STIR/WHIR、递归聚合 | 不表达系统授权/租户隔离 | Apache-2.0 | 中高（EF 资助） |
| **seLe4n** | Lean 4 能力微内核 | 能力不变式、N 域非干扰、W\^X 的**写法与证明结构** | 不能当库；GPL-3.0；无第三方审计；未上真机 | GPL-3.0 | 低（21★，单维护者） |
| **Mathlib** | 数学库 | Finset、关系、代数、序、概率基础 | 无安全语义 | Apache-2.0 | 高 |
| **VCV-io** | 概率推理框架 | 密码博弈、概率性质、期望界 | 学习曲线陡；与系统模型结合需自行搭桥 | Apache-2.0 | 中 |
| **Aeneas/Charon、hax** | Rust → Lean 提取 | 把生产 Rust 代码变成 Lean 函数，绑定证明与实现 | 语义保真需信任提取器；FFI/unsafe 覆盖有限 | Apache-2.0 / MIT | 中 |
| **Veil** | 时序逻辑/模型检查 | liveness、fairness、时序性质 | 不替代归纳不变式证明 | Apache-2.0 | 中 |

> 这些资产的共同点：**它们证明的是"语言/算法/硬件"的性质，不是"你的系统架构"的性质。** 后者必须由你在它们之上建一层。

---

## 3. 为什么没有场景级 Lean 包

不是"还没人做"，而是四个结构性原因：

1. **规范不在 Lean 里。** K8s 是 YAML + Go 结构体，Istio 是 CRD，S3 是 JSON 策略，OIDC 是 HTTP 流程。要证明它们，先得写"配置 → 形式语义"的编译器；而这个编译器本身是信任边界。
2. **实现由多厂商维护。** 浏览器、K8s、S3、IdP 都有多个实现，且演化快；Lean 证明追不上发布节奏。Cedar 能做，是因为它自己定义语言、自己控制实现。
3. **安全属性多是超属性。** 非干扰、不可链接、匿名性要比较两条执行轨迹；复用性差，每个系统的"可观察量"都不同。
4. **商业激励偏向 SMT/策略分析。** 云厂商更愿意做 IAM Access Analyzer、Zelkova 这类"策略可满足性"工具，而不是交互式定理证明；前者能产品化，后者成本高。

---

## 4. 真正能复用的四种东西

### 4.1 语义骨架

`State`（主体/资源/租户/能力/数据）+ `Event`（跨边界动作）+ `Step`（带授权前提的迁移）+ `Reachable`（归纳可达）。这套骨架在四个参考场景里完全一样，只是字段不同。见 `assets/lean/SecurityArch/Basic/`。

### 4.2 属性模式

| 模式 | Lean 形态 | 适用场景 |
|---|---|---|
| 完全中介 | `Step s e s' → Authorized s e` | 微服务、K8s 准入、OSS 策略 |
| 默认拒绝 | 空白名单/空策略上 `¬ Allowed` | 网络策略、桶策略、scope |
| 租户隔离 | 跨租户写/删不可达 | 多租户 SaaS、OSS |
| 能力不放大 | `grant` 需要 admin；非 admin 的 caps 不增长 | 微服务、零信任、OS |
| scope 单调 | 收缩后仍拒绝 | OAuth/OIDC、预签名 URL |
| 非干扰 | 低等价状态 + 相同低事件 ⇒ 低观察等价 | 多租户、错误码/时延侧信道 |
| 撤销完备 | 撤销后旧凭证不可用 | 零信任、会话管理 |

### 4.3 证明工程

- 假设账本（每个假设：影响哪条定理、怎么验证、失效后果）。
- 公理检查（`#print axioms`，只允许 `propext`/`Classical.choice`/`Quot.sound`）。
- 差分测试/DRT（模型 vs 实现）。
- 变异测试（注入 bug，看证明是否失败）。
- CI 门禁（`lake build` + `sorry` 扫描 + 策略测试）。

### 4.4 反例模式

- **Nyxis 409/201**：授权安全成立，但存在性泄露 → 必须把可观察行为纳入模型。
- **K8s privileged + hostPath + docker.sock**：单看每个字段都"有配置"，组合起来就是逃逸。
- **OSS public bucket**：为了静态网站/ CDN 易用性打开 public，绕过所有应用层授权。
- **零信任"登录即信任"**：只验证用户，不验证设备，等同于没有零信任。

---

## 5. 每个场景的最小可行模型（MVP）

| 场景 | 建议模型规模 | 先证的 3 条定理 | 先绑定的 1 个实现 |
|---|---|---|---|
| 微服务隔离 | 150–250 行 | default-deny、no-edge-no-call、mTLS identity binding | Cilium NetworkPolicy 或 Istio AuthorizationPolicy 的策略测试 |
| K8s 逃逸 | 200–350 行 | strict-compliant-not-escapable、baseline coverage、no-privileged | Kyverno/Gatekeeper 策略 + `kubectl auth can-i`/准入测试 |
| 客户端零信任 | 200–300 行 | no-attestation-no-access、scope monotone、revocation complete | IdP 配置 + 短证书 TTL + 访问日志 |
| OSS 易用性/安全 | 200–300 行 | hardened-not-public、ACL ⊆ policy、presigned scope | 桶策略 + Prowler/Cloud Custodian 扫描 |

> 规模建议来自"一个人两周能写完并讲清楚"的粒度；不是理论下限。

---

## 6. 怎么持续跟踪新出现的 Lean 包

- **Reservoir**：<https://reservoir.lean-lang.org> —— Lean 包索引，可按关键词搜 `security`、`crypto`、`authorization`。
- **GitHub**：`language:Lean topic:security`、`topic:formal-verification`，按最近 push 排序。
- **Lean Zulip**：`#general`、`#announcements`，新库通常在这里首发。
- **awesome-lean4**：社区维护的库列表。
- **论文会议**：IEEE S&P、CCS、USENIX Security、POPL、CPP、ITP；搜 "Lean" + "security"。

判断一个新包值不值得用，先看四件事：**许可证、假设账本、公理检查、维护者数量**。四条缺一条，默认按"研究原型"处理。
