# Secarch 场景包：线上多租户 agent 平台（Kubernetes + 容器隔离）

| 字段 | 值 |
| --- | --- |
| 包名 | `SecarchScenarioMultitenantAgent` |
| 包 id | `secarch-scenario-multitenant-agent` |
| 版本 | 0.1.0 |
| 许可 | MIT |
| categories | `isolation`、`policy-enforcement`、`access-control`、`agent-security` |
| reviewedAt | 2026-12-04 |
| formatVersion | 1.3（`packs/SPEC.md`） |
| Lean | `leanprover/lean4:v4.36.0`（无 Mathlib） |
| 对外条目 | 18 条（全部 `layer := "scenario"`，`status := .modelChecked`） |

**一句话结论**：在「多租户共享 K8s 集群与节点、agent 运行时跑在容器里、工具执行面经
admission/NetworkPolicy/RBAC 与容器隔离约束」的部署拓扑下，若隔离/中介/能力三类机制
满足其正确性前提、且部署满足 `A-DEPLOY-multitenant`，则**在 10 类场景威胁向量的攻击
闭包内**同时成立：无跨租户读/写、共享面受控（k8s 面与容器面各一组）、admission 默认
拒绝/无旁路/完全中介、工具调用的能力访问最小且无环境权限。上述结论是**模型级（modelChecked）**
结论——不是对某个真实部署的实现级证明；其前提账本见 §6，模型外内容见 §8。

---

## 0. 快速验收

在 skill 根目录 `lean-security-architecture/` 下执行：

```bash
# 1) 构建（0 error / 0 sorry-admit；本机 92 jobs）
cd packs/scenarios/secarch-scenario-multitenant-agent
export PATH="$HOME/.elan/bin:$PATH"
lake build

# 2) 公理审计（输出只允许「does not depend on any axioms」或 propext/Classical.choice/Quot.sound）
lake env lean Audit.lean

# 3) 包检查器（P0 构建/静态扫描/Audit + P0.5 定理名 #check + P1 条目 + P2 伴随定理）
cd ../..
python3 packs/scripts/check_packs.py --pack packs/scenarios/secarch-scenario-multitenant-agent
```

当前实测结果：

```text
== check_packs.py ==
[PASS] packs/scenarios/secarch-scenario-multitenant-agent (SecarchScenarioMultitenantAgent)
       — entries=18 theorems=104 checked=104 time=8206ms
== SUMMARY: 1 passed, 0 failed, 0 skipped ==
```

---

## 1. 场景定位与范围

### 1.1 在范围内

- **部署模式**：多个租户共享同一个 Kubernetes 集群与节点池；每个租户一个（或一组）
  namespace；agent 运行时（agent executor / tool runner）跑在容器里，以非 root、无
  privileged、drop ALL capabilities、`readOnlyRootFilesystem`、`RuntimeDefault` seccomp、
  user namespace 开启的 Pod 形态运行。
- **工具执行面**：agent 的工具调用只有两条受控路径——(a) Kubernetes API（经 RBAC 与
  admission PEP 中介），(b) 容器运行时能力（镜像 / 卷挂载 / 网络命名空间）。
- **安全性质**：跨租户读/写隔离、共享面受控、admission 默认拒绝与无旁路、完全中介、
  能力访问最小（access subset granted）、无环境权限（no ambient authority）。
- **威胁来源**：租户内被攻陷/被诱导的 agent，以及一个租户借助共享面、共享存储/缓存、
  同节点网络、宿主能力对另一租户的攻击。

### 1.2 不在范围内

真实部署编排、实现漏洞、共享内核侧信道、物理/固件、LLM 行为语义、威胁模型完备性
证明、`MechanismCorrect` 转移前提本身的证明——详见 §8「模型外内容」与 §9「已知限制」。

### 1.3 组合两个上游机制模型

本场景包不重造机制模型，而是**组合**两个已 PASS 的适配器包：

| 上游包 | 机制 | 本场景使用的事件/状态 |
| --- | --- | --- |
| `packs/adapters/secarch-adapter-k8s` | `isoMechanism`（namespace / RBAC / NetworkPolicy）+ `medMechanism`（admission PEP × PSA/PDP） | `K8sState`、`K8sEvent`、`isoStep`、`medStep` |
| `packs/adapters/secarch-adapter-container` | `isoMechanism`（容器边界）+ `capMechanism`（capabilities / seccomp / 挂载 / 网络） | `State`、`Event`、`step` |

理论依赖：`packs/theory/secarch-isolation`、`secarch-mediation`、`secarch-capability`。

---

## 2. 部署拓扑与信任边界

### 2.1 拓扑（控制面 / 节点 / 租户 / agent / 工具面）

```text
                          ┌──────────────────────────────────────────────┐
  租户 A 控制台 ─────────▶│  控制面（集群级，受信 TCB 边界）               │
  租户 B 控制台 ─────────▶│  kube-apiserver                              │
                          │   ├─ RBAC（PDP：Subject→Verb→Resource）      │
                          │   ├─ Admission chain（PEP）                  │
                          │   │   ├─ ValidatingAdmissionPolicy           │
                          │   │   └─ Pod Security Admission (restricted) │
                          │   └─ Namespace / ResourceQuota / LimitRange  │
                          └───────────────┬──────────────────────────────┘
                                          │ ② 受控 API 调用（RBAC + admission）
        ┌─────────────────────────────────▼─────────────────────────────────┐
        │ 节点（共享内核，A-TCB-node）                                        │
        │  kubelet ─ containerd ─ runc                                       │
        │  kernel: cgroup v2 / seccomp / capabilities / user namespace        │
        │  CNI：NetworkPolicy 执行点（默认拒绝 ingress/egress）                │
        │                                                                     │
        │  namespace: tenant-a            namespace: tenant-b                 │
        │  ┌──────────────────────┐      ┌──────────────────────┐            │
        │  │ pod: agent-runtime   │      │ pod: agent-runtime    │            │
        │  │  ├─ agent executor   │      │  ├─ agent executor    │            │
        │  │  └─ tool runner      │      │  └─ tool runner       │            │
        │  │ SA token（投影）     │      │ SA token（投影）      │            │
        │  └──────────┬───────────┘      └──────────┬────────────┘            │
        │             │ ③ 卷 / 网络 / 能力           │                        │
        └─────────────┼──────────────────────────────┼────────────────────────┘
                      │                              │
              ┌───────▼────────┐            ┌───────▼────────┐
              │ 共享面（受控）  │            │ 共享面（受控）  │   ← 显式共享资源 / Service
              │ mount / 缓存    │            │ mount / 缓存    │
              └────────────────┘            └────────────────┘
```

数据流编号：

- **① 租户提交 agent 任务/工具配置**：租户 → 控制面。模型内对应 `K8sEvent` 的
  `admissionCheck` / `createPod`（经 `medStep`），以及 `grantRead`/`grantWrite` 授权事件
  （经 `isoStep`）。
- **② agent 运行时调用工具面（K8s API）**：模型内对应 `isoStep` 的 `readObs`/`writeObs`
  与 `medStep` 的 admission 检查点；PEP = admission chain，PDP = PSA + 默认拒绝规则。
- **③ 工具执行面的卷 / 网络 / 能力**：模型内对应容器适配器 `mountVolume` /
  `attachNetwork` / `startContainer` / `useCap`，PEP = OCI runtime 配置 + capability
  边界（cap-drop ALL / no-new-privileges / seccomp / userns）。

### 2.2 图元素 → 模型 → 定理 / PO → 证据

| 图元素 | Lean 模型 | 定理 / 证明义务 | 证据 |
| --- | --- | --- | --- |
| ① 控制面 API + RBAC | `SecarchAdapterK8s.isoMechanism` | `SecarchIsolation.no_cross_read` / `no_cross_write` / `shared_surface_controlled`（经实例化） | 适配器 `Theorems.lean` + 本包 `Scenario.lean` |
| ① admission 链 | `SecarchAdapterK8s.medMechanism` | `SecarchMediation.complete_mediation` / `default_deny` / `no_bypass`（经实例化） | 适配器 `Theorems.lean` + 本包 `Scenario.lean` |
| ② 租户 → agent 运行时（共享面） | `isSharedResource` / `shareAllowFor` 投影 | `SharedSurfaceControlled`（k8s 组） | 适配器 `Model.lean` 投影引理 + 本包 |
| ② 节点网络（CNI / 同节点） | `domainOf` / `NetworkPolicy` 投影 | `NoCrossRead` + 本包 netpol 覆盖向量 | 适配器 `Model.lean` |
| ③ 容器边界（namespace / cgroup / userns） | `SecarchAdapterContainer.isoMechanism` | `container_no_cross_read/write`、`shared_surface_controlled` | 容器适配器 `Theorems.lean` + 本包 |
| ③ 能力边界（capabilities / seccomp / 挂载） | `SecarchAdapterContainer.capMechanism` | `access_subset_granted`、`no_ambient_authority` | 容器适配器 `Theorems.lean` + 本包 |
| 部署配置（PSA restricted 等） | `restrictedBaseline` / `strictBaseline` 快照 | `scenario_multitenant_config_matches`（合取常量） | 适配器 `ConfigMatches.lean` |
| 机制正确性前提 | `MechanismCorrect` | `scenario_multitenant_*_premises_satisfiable`（k8s 已证；容器为转移前提） | 适配器 `Assumptions.lean` + 本包 `Assumptions.lean` |

---

## 3. 威胁模型（TM.lean）

### 3.1 组合状态、事件与迁移

```lean
structure ScenarioState where
  k8s : SecarchAdapterK8s.K8sState
  container : SecarchAdapterContainer.State

inductive ScenarioEvent
  | k8s (e : SecarchAdapterK8s.K8sEvent)
  | container (e : SecarchAdapterContainer.Event)

def ScenarioStep (s : ScenarioState) (e : ScenarioEvent) (s' : ScenarioState) : Prop :=
  match e with
  | .k8s ke =>
      (SecarchAdapterK8s.isoStep s.k8s ke s'.k8s ∨
       SecarchAdapterK8s.medStep s.k8s ke s'.k8s) ∧ s'.container = s.container
  | .container ce =>
      SecarchAdapterContainer.step s.container ce s'.container ∧ s'.k8s = s.k8s
```

**与各适配器 step 的关系**：

- `ScenarioStep (.k8s ke)` 是 k8s 适配器两套迁移 `isoStep`（隔离投影）与 `medStep`
  （策略执行投影）的**并集**，且要求容器侧状态冻结；
- `ScenarioStep (.container ce)` 就是容器适配器 `step`，且要求 k8s 侧状态冻结；
- 两个机制不共享迁移规则，因此组合是「同步积 + 冻结投影」：任一时刻只有一个机制推进。
  跨机制的交互（例如「admission 放行 privileged Pod → 容器 hostPath 逃逸」）通过两步
  顺序迁移建模，闭包在 `attackClosure` 中取传递闭包。

初始状态：`scenarioInitState := { k8s := emptyK8sState, container := initializedState }`，
`ScenarioInit` 要求两侧分别满足各自 `init`（`k8sInit` ∧ `initState`）。

### 3.2 10 条威胁向量

`tm : List (ThreatVector ScenarioState ScenarioEvent)` 由 4 组共 10 条向量 lift 而成
（`liftK8s` 6 条 + `liftContainer` 4 条）。每条 `attack` 都是「该机制的真实迁移 ∧ 事件/状态
形态属于该威胁」的合取，故 `Captured` 是投影（见 §4）。规格表 `threatSpecs` 与 `tm` 同序、
同 id，来源全部是公开标准。

| id | 名称 | 攻击形态（`attack` 谓词） | 来源 / 引用 | 捕获定理 | 为什么重要 |
| --- | --- | --- | --- | --- | --- |
| `TM-MT-K8S-CROSS-TENANT-READ` | 跨租户读（借共享面/共享存储/缓存） | k8s `isoStep` 的 `readObs p r`，且 `tenantOfPrincipal p ≠ resourceOwner r` 且 `isSharedResource r = true` | Kubernetes Multi-tenancy；NIST SP 800-190 §4.1；OWASP LLM08 | `capturedK8sCrossTenantRead` | 共享面/共享缓存是最常见的跨租户数据通道；读比写更难事后发现 |
| `TM-MT-K8S-CROSS-TENANT-WRITE` | 跨租户写 | k8s `isoStep` 的 `writeObs p r`，且租户不同 | Kubernetes Multi-tenancy；NIST SP 800-190 §4.1；NIST SP 800-207 §3.2 | `capturedK8sCrossTenantWrite` | 跨租户写会污染他人数据/工具产物，直接破坏租户边界 |
| `TM-MT-K8S-NETPOL-BYPASS` | 网络策略绕过（同节点/CNI 旁路） | k8s `isoStep` 的 `readObs p r`，且 `r ∉ domainOf p` | Kubernetes Network Policies；NIST SP 800-190 §4.1；ATT&CK T1613 | `capturedK8sNetworkPolicyBypass` | 同节点 Pod 直连或 CNI 未执行 default-deny 时，namespace 边界不足以阻止访问 |
| `TM-MT-K8S-ADMISSION-BYPASS` | admission 绕过（privileged/hostPath/hostNetwork Pod 落地） | k8s `medStep` 的 `createPod req`，且 `req.action = 1 ∨ 2 ∨ 3` | Pod Security Standards (restricted)；NIST SP 800-190 §4.1；ATT&CK T1611 | `capturedK8sAdmissionBypass` | privileged/hostPath/hostNetwork 是容器逃逸与横向移动的经典入口，必须在 admission 拒绝 |
| `TM-MT-K8S-PEP-BYPASS` | PEP 旁路（admission 策略执行点失效） | k8s `medStep` 的 `createPod req`，且 `s.pepOn = false` | NIST SP 800-207 §3.2（PEP/PDP） | `capturedK8sPepBypass` | 策略正确但执行点被绕开等于没有策略；NIST ZT 要求 PEP 在路径上不可绕过 |
| `TM-MT-K8S-RESOURCE-UNBOUNDED` | 资源上界突破（未映射请求类 / 噪声邻居） | k8s `medStep` 的 `admissionCheck req`，且 `4 ≤ req.action`（未映射请求类，fail-closed 之外） | Kubernetes Resource Quotas/LimitRanges；NIST SP 800-190；OWASP LLM08 | `capturedK8sResourceUnbounded` | 未分类的 admission 请求类常被 fail-open 处理；资源无界会压垮同节点其他租户 |
| `TM-MT-CONT-HOSTPATH-ESCAPE` | 容器逃逸后横向移动（hostPath） | 容器 `step` 的 `mountVolume c m`，且 `m.hostPath = true` | NIST SP 800-190 §4.2；Pod Security Standards；ATT&CK T1611 | `capturedContainerHostPathEscape` | hostPath 把节点文件系统暴露给容器，是最直接的越界路径 |
| `TM-MT-CONT-NETWORK-LATERAL` | 容器网络横向移动（共享 network namespace） | 容器 `step` 的 `attachNetwork c n`，且 `n.shared = true` | Kubernetes hostNetwork；NIST SP 800-190 §4.1；ATT&CK T1210 | `capturedContainerNetworkLateral` | 共享网络命名空间/同节点直连绕过 NetworkPolicy 的租户间隔离 |
| `TM-MT-CONT-RESOURCE-UNBOUNDED` | 资源上界突破（噪声邻居 / 拒绝服务） | 容器 `step` 的 `startContainer id tenant`（无资源上限的容器启动） | Kubernetes Resource Quotas；NIST SP 800-190 §4.1；ATT&CK T1496 | `capturedContainerResourceUnbounded` | 模型只把「未受控启动」建模为可捕获事件形态（见 §9 限制） |
| `TM-MT-CAP-AMPLIFICATION` | 能力放大/借用（agent 工具调用使用宿主或其他租户能力） | 容器 `step` 的 `useCap p cs`，且 `¬ (∀ c ∈ cs, c ∈ s.caps p)` | OWASP LLM08（Excessive Agency）；NIST SP 800-207 §3.2；ATT&CK T1078/T1548 | `capturedCapabilityAmplification` | agent 平台的最大新风险面：工具调用可把宿主/他租户权限「借」给被诱导的 agent |

### 3.3 向量分组与 `tm` 形状

```lean
def tm : List (ThreatVector ScenarioState ScenarioEvent) :=
  [ liftK8s k8sCrossTenantReadVector, liftK8s k8sCrossTenantWriteVector,
    liftK8s k8sNetworkPolicyBypassVector, liftK8s k8sAdmissionBypassVector,
    liftK8s k8sPepBypassVector, liftK8s k8sResourceUnboundedVector,
    liftContainer containerHostPathEscapeVector, liftContainer containerNetworkLateralVector,
    liftContainer containerResourceUnboundedVector, liftContainer capabilityAmplificationVector ]
```

- `k8sIsoThreats`（3 条，k8s 隔离面）：跨租户读、跨租户写、网络策略绕过；
- `k8sMedThreats`（3 条，k8s 策略执行面）：admission 绕过、PEP 旁路、未映射请求类；
- `containerIsoThreats`（3 条，容器隔离面）：hostPath 逃逸、网络横向、资源上界；
- `capThreats`（1 条，能力面）：能力放大/借用。

`liftK8s` / `liftContainer` 把分量攻击提升为组合状态攻击，并保留「另一侧冻结」的
事实；因此组合层 `Captured` 可以由分量层 `Captured` 直接得到。

---

## 4. 覆盖性论证

### 4.1 组合方式

`Coverage.lean` 里 `coverage : ThreatModelCovers ScenarioStep tm` 的证明分四步：

1. **分量覆盖**（对每个机制的真实 step 证明其向量列表内每条向量都被捕获）：

   | 定理 | 覆盖的 step |
   | --- | --- |
   | `k8sIsoCoverage : ThreatModelCovers SecarchAdapterK8s.isoStep k8sIsoThreats` | k8s 隔离 |
   | `k8sMedCoverage : ThreatModelCovers SecarchAdapterK8s.medStep k8sMedThreats` | k8s 中介 |
   | `containerCoverage : ThreatModelCovers SecarchAdapterContainer.step containerIsoThreats` | 容器隔离 |
   | `capCoverage : ThreatModelCovers SecarchAdapterContainer.step capThreats` | 容器能力 |

2. **桥接到机制投影**：`k8s_iso_mechanism_coverage`、`k8s_med_mechanism_coverage`、
   `container_iso_mechanism_coverage`、`container_cap_mechanism_coverage`——把
   `ThreatModelCovers` 的目标 step 从适配器的 `isoStep`/`medStep`/`step` 换成
   `isoMechanism.step` / `medMechanism.step` / `capMechanism.step`（定义等价，直接复用）。
3. **提升到组合状态**：`lifted_k8sIsoCoverage`、`lifted_k8sMedCoverage`、
   `lifted_containerCoverage`、`lifted_capCoverage`——对 `lift` 后的向量证明
   `Captured ScenarioStep`（`ScenarioStep` 的合取投影直接给出对应侧的迁移与冻结等式）。
4. **拼装**：`tm_decomposition`（`tm` 的字面量分解）与 `coverage`（10-way `rcases`
   后逐组套用提升后的覆盖定理）。

### 4.2 逐向量覆盖定理

对 10 条向量各有一条独立定理（便于审计与按向量引用）：

`coverage_k8sCrossTenantRead`、`coverage_k8sCrossTenantWrite`、
`coverage_k8sNetworkPolicyBypass`、`coverage_k8sAdmissionBypass`、`coverage_k8sPepBypass`、
`coverage_k8sResourceUnbounded`、`coverage_containerHostPathEscape`、
`coverage_containerNetworkLateral`、`coverage_containerResourceUnbounded`、
`coverage_capabilityAmplification`。

另有 `attack_closure_subset_step : ∀ s e s', attackClosure s e s' → ScenarioStep s e s'`
（攻击闭包是真实迁移的子集，保证「闭包内不变式」不会因闭包定义而空洞）。

### 4.3 覆盖的非空洞性

- `tm_nonempty : tm ≠ []`；
- `tm_nonvacuous : ∃ e s', ∃ tv ∈ tm, tv.attack scenarioInitState e s'`——
  用容器侧 `startContainer` 事件在初始状态上给出具体攻击实例（`rfl` 可证其迁移），
  因此 `tm` 不是恒假谓词的集合；
- `scenario_multitenant_attack_closure_nonempty : ∃ e s', attackClosure scenarioInitState e s'`。

### 4.4 覆盖边界

威胁模型完备性不是 Lean 定理：`tm` 的 10 类覆盖是威胁建模评审结论（`A-THRESHOLD`）。
未被 `tm` 捕获的攻击形态被显式排除在结论之外（§8）。这是「模型内覆盖 10 类、模型外
以账本登记」的标准做法，而不是「已证明对所有攻击安全」。

---

## 5. 端到端结论

### 5.1 场景级端到端定理（11 条，`Scenario.lean`）

每条定理的形状统一为：

```lean
theorem scenario_multitenant_<property>
    (hMech : <对应机制的 MechanismCorrect> ...) :
    Invariant attackClosure ScenarioInit <组合状态谓词>
```

`attackClosure` 是「∃ tv ∈ tm，tv.attack s e s'」的传递闭包；`Invariant` 是三段式
（init + step）不变式。组合状态谓词把 k8s 侧投影与容器侧投影配对：

| # | 定理 | 结论（组合状态谓词） | 机制前提 |
| --- | --- | --- | --- |
| 1 | `scenario_multitenant_no_cross_read` | k8s 侧 `NoCrossRead`（跨租户读仅在显式共享面且 `shareAllow` 放行时成立） | k8s 隔离 |
| 2 | `scenario_multitenant_no_cross_write` | k8s 侧 `NoCrossWrite`（写只对同租户且非共享资源） | k8s 隔离 |
| 3 | `scenario_multitenant_shared_surface_controlled` | k8s 侧 `SharedSurfaceControlled`（共享面读需显式授权、共享面不可写） | k8s 隔离 |
| 4 | `scenario_multitenant_admission_default_deny` | k8s 侧 `DefaultDeny`（无匹配策略规则一律 deny） | k8s 中介 |
| 5 | `scenario_multitenant_no_admission_bypass` | k8s 侧 `NoBypass`（所有生效记录 `pepOn = true`） | k8s 中介 |
| 6 | `scenario_multitenant_complete_mediation` | k8s 侧 `CompleteMediation`（每条生效记录都有同 generation 的 allow 检查记录） | k8s 中介 |
| 7 | `scenario_multitenant_container_no_cross_read` | 容器侧 `NoCrossRead` | 容器隔离 |
| 8 | `scenario_multitenant_container_no_cross_write` | 容器侧 `NoCrossWrite` | 容器隔离 |
| 9 | `scenario_multitenant_container_shared_surface_controlled` | 容器侧 `SharedSurfaceControlled` | 容器隔离 |
| 10 | `scenario_multitenant_access_subset_granted` | 能力侧 `AccessSubsetGranted`（每次使用的能力都属于主体当前持有能力） | 容器能力 |
| 11 | `scenario_multitenant_no_ambient_authority` | 能力侧 `NoAmbientAuthority`（被认可的能力都是显式持有的） | 容器能力 |

这 11 条定理直接对组合威胁模型 `tm` 的**攻击闭包**做归纳：每个证明按 `attack_shape`
（5 种可能的攻击形态：k8s readObs / writeObs / createPod / admissionCheck / 容器 step）
分情况，用适配器的框架引理（`no_cross_read_step`、`default_deny_state` 等）推进。

### 5.2 适配器实例化重包装（11 条，`hMech` / `hCover` 保留）

为保留「上游适配器实例化定理 → 场景条目」的可追溯链，`Scenario.lean` 另提供 11 条
重包装定理，形状与适配器 `Theorems.lean` 一致（`hMech` + `hCover` 显式保留，配置匹配
由适配器已证常量消去）：

- k8s 隔离 3 条：`scenario_multitenant_k8s_no_cross_read_instantiated`、
  `..._no_cross_write_instantiated`、`..._shared_surface_controlled_instantiated`；
- k8s 中介 3 条：`..._complete_mediation_instantiated`、`..._default_deny_instantiated`、
  `..._no_bypass_instantiated`；
- 容器隔离 3 条：`scenario_multitenant_container_no_cross_read_instantiated`、
  `..._no_cross_write_instantiated`、`..._shared_surface_controlled_instantiated`；
- 容器能力 2 条：`scenario_multitenant_container_access_subset_granted_instantiated`、
  `..._container_no_ambient_authority_instantiated`。

### 5.3 聚合定理（1 条）

```lean
theorem scenario_multitenant_all_properties
    (hMechK8sIso : SecarchIsolation.MechanismCorrect ...)
    (hMechK8sMed : SecarchMediation.MechanismCorrect ...)
    (hMechContIso : SecarchIsolation.MechanismCorrect ...)
    (hMechCap : SecarchCapability.MechanismCorrect ...) :
    Invariant attackClosure ScenarioInit
      (fun s => k8sNoCrossRead s ∧ k8sNoCrossWrite s ∧ k8sSharedSurfaceControlled s ∧
                k8sDefaultDeny s ∧ k8sNoBypass s ∧ k8sCompleteMediation s ∧
                containerNoCrossRead s ∧ containerNoCrossWrite s ∧
                containerSharedSurfaceControlled s ∧ containerAccessSubsetGranted s ∧
                containerNoAmbientAuthority s)
```

### 5.4 前提满足性与区分力（伴随定理）

场景包同时提供（`check_packs.py` P2 要求包内存在名字含 `mechanism` / `config` 的伴随定理）：

| 定理 | 作用 |
| --- | --- |
| `scenario_multitenant_k8s_iso_premises_satisfiable` | `∃ hMech, ThreatModelCovers isoMechanism.step k8sIsoThreats`（k8s 机制正确性已由适配器证明） |
| `scenario_multitenant_k8s_med_premises_satisfiable` | 同上（中介） |
| `scenario_multitenant_container_iso_premises_satisfiable` | `hMech` 作为参数、返回 `ConfigMatches ∧ ThreatModelCovers`（容器机制正确性为转移前提，不谎称已证） |
| `scenario_multitenant_container_cap_premises_satisfiable` | 同上（能力） |
| `scenario_multitenant_config_matches` | `ConfigMatches isoMechanism restrictedBaseline.toIsolationConfig ∧ ConfigMatches medMechanism ... ∧ ConfigMatches 容器 iso ... ∧ ConfigMatches 容器 cap ...`（部署基线与模型配置匹配，4 合取常量） |
| `scenario_multitenant_config_discriminator` | `¬ ConfigMatches isoMechanism laxBaseline.toIsolationConfig`（放松基线后配置不匹配——配置前提的必要性） |
| `scenario_multitenant_container_config_discriminator` | 容器面放松基线反例 |
| `scenario_multitenant_capability_config_discriminator` | 能力面放松基线反例 |
| `scenario_multitenant_iso_mechanism_necessity` | 存在机制不正确时 `NoCrossRead` 被破坏（机制前提的必要性） |
| `scenario_multitenant_med_mechanism_necessity` | 中介机制必要性 |
| `scenario_multitenant_isolation_config_necessity` | k8s 隔离配置必要性 |
| `scenario_multitenant_med_config_necessity` | k8s 中介配置必要性 |
| `scenario_multitenant_container_iso_mechanism_necessity` | 容器隔离机制必要性 |
| `scenario_multitenant_capability_mechanism_necessity` | 容器能力机制必要性 |
| `scenario_multitenant_initial_state_nonempty` | `ScenarioInit scenarioInitState`（初始状态存在） |
| `scenario_multitenant_attack_closure_nonempty` | 攻击闭包非空（结论不是空洞成立） |

### 5.5 Lean 调用示例

```lean
import SecarchScenarioMultitenantAgent

open SecarchScenarioMultitenantAgent

-- 1) 引用端到端定理：k8s 隔离 + 适配器已证的机制正确性 + 部署基线配置
example : Invariant attackClosure ScenarioInit k8sNoCrossRead :=
  scenario_multitenant_no_cross_read
    SecarchAdapterK8s.restrictedBaseline_isoMechanismCorrect

-- 2) 引用聚合定理：四个机制前提 ⇒ 11 条性质
#check scenario_multitenant_all_properties

-- 3) 引用覆盖性论证：组合威胁模型覆盖
#check coverage
#check tm_nonvacuous

-- 4) 引用包元数据与条目（引用格式 `<id>@<version>#<entry>`）
#eval pack.cite "scenario.multitenant-all-properties"
-- "secarch-scenario-multitenant-agent@0.1.0#scenario.multitenant-all-properties"
```

> 注意：`#eval` 仅用于文档演示；`Audit.lean` 与包源码中不使用 `#eval`（P0 静态扫描禁止）。

---

## 6. 前提账本摘要（Assumptions.lean）

8 条前提，全部含 owner / evidence / validUntil / ifFalse（`premises_complete`、
`premises_have_ifFalse`、`premise_ids_nodup` 已在 Lean 中自检）。

| id | kind | 摘要 | owner | 证据 | 有效期 |
| --- | --- | --- | --- | --- | --- |
| `A-THRESHOLD` | hypothesis | `tm` 的 10 类威胁覆盖对部署拓扑足够；未覆盖类别见 §8 | threat-model-review | E2：威胁建模评审 + 公开标准对照 | 2027-06-04 |
| `A-DEPLOY-multitenant` | config | 每租户独立 namespace；PSA restricted（禁 privileged/hostPath/hostNetwork/hostPID/hostIPC，runAsNonRoot、readOnlyRootFilesystem、allowPrivilegeEscalation=false、drop ALL）；NetworkPolicy default-deny；RBAC 最小权限、SA token 不自动挂载；userns + seccomp RuntimeDefault；工具面只有两条受控路径 | platform-security | E2：基线配置审计 + 发布门禁 | 2027-06-04 |
| `A-MECH-isolation` | mechanism | k8s 隔离机制正确性由适配器已证（`restrictedBaseline_isoMechanismCorrect`、`restrictedBaseline_isolationConfigMatches`）；容器侧 `MechanismCorrect` 是转移前提，由部署约束维持 | platform-security | E2：适配器 Lean 证明 + 部署 attestation | 2027-06-04 |
| `A-MECH-mediation` | mechanism | k8s 中介机制正确性由适配器已证（`restrictedBaseline_medMechanismCorrect`、`restrictedBaseline_mediationConfigMatches`）；admission chain = PEP，PSA/默认拒绝 = PDP | platform-security | E2：适配器 Lean 证明 + admission 配置 attestation | 2027-06-04 |
| `A-MECH-capability` | mechanism | 容器能力配置匹配由适配器已证（`strictCapConfigMatches`）；`MechanismCorrect` 是转移前提，由 cap-drop ALL / no-new-privileges / userns / seccomp 维持 | platform-security | E2：适配器 Lean 证明 + 能力配置审计 | 2027-06-04 |
| `A-VER-kubernetes` | version | 只对兼容矩阵 `verified` 行成立：K8s v1.29.x/1.30.x/1.31.x（PSA restricted、NetworkPolicy、ValidatingAdmissionPolicy GA 语义） | platform-security | E3：适配器 `Compat.lean` 能力表 + 版本矩阵 | 2027-06-04 |
| `A-VER-linux` | version | 节点内核 ≥ 5.11、runc ≥ 1.1、containerd ≥ 1.7、CNI 在矩阵行内 | platform-security | E3：适配器 Compat 版本门槛 + 运行时清单 | 2027-06-04 |
| `A-TCB-node` | tcb | 可信基：本包 Lean 文件 + 6 个上游包 + Lean 4.36.0 内核/标准库 + lake 工具链；节点内核/运行时/CNI/kubelet/apiserver 实现漏洞不在范围内 | lean-core | E3：`lean-toolchain` 固定 + `Audit.lean` 公理审计 | 2027-12-04 |

失效后果（`ifFalse`）逐条指向受影响的 `Pack` 条目 id：例如 `A-MECH-isolation` 失效会
同时破坏 k8s 与容器两侧的 6 条隔离条目。

---

## 7. 版本 / 能力门槛

场景结论依赖上游适配器的能力表（`packs/adapters/*/Compat.lean`）：

- `SecarchAdapterK8s`：`networkPolicyCapability`、`rbacCapability`、`psaCapability`、
  `seccompDefaultCapability`、`usernsCapability`、`auditCapability`、`pspRemovedCapability`；
- `SecarchAdapterContainer`：`linux.ebpf`、`linux.bpf-lsm`、`linux.seccomp-filter`、
  `linux.seccomp-notify`、`linux.landlock`、`linux.userns`、`runtime.runc-rootless`
  （能力 id 以适配器 `Compat.lean` 为准）。

部署必须先通过版本矩阵检查（`A-VER-kubernetes` / `A-VER-linux`），否则场景条目按
`Premise.ifFalse` 失效。

---

## 8. 模型外内容（Pack.excludes）

`Pack.lean` 的 `pack.excludes` 显式声明了 7 类模型外内容：

1. **实现漏洞**：K8s 控制面、kubelet、容器运行时、CNI、agent 运行时与工具实现的
   具体漏洞不在证明范围（由 `A-DEPLOY-multitenant` 与实现层评审覆盖）；
2. **共享内核侧信道**：同节点租户共享内核的缓存/微架构侧信道、CPU 频率与拓扑泄露
   未建模；本包只覆盖访问控制意义上的跨租户读/写；
3. **物理与固件**：节点硬件、固件、BMC、供应链与物理访问；
4. **LLM 行为语义**：本包建模 agent 工具调用被诱导后的**效果路径**（能力放大/借用），
   不建模模型对提示内容的语义解析或行为倾向；
5. **威胁模型完备性**：10 类覆盖是评审结论（`A-THRESHOLD`），不是 Lean 定理；
6. **MechanismCorrect / ConfigMatches 转移前提**：结论只在「机制正确 + 配置匹配」
   前提下成立；
7. **资源上界的定量语义**：噪声邻居只建模为可捕获事件形态（`startContainer`、
   未映射请求），不建模 cgroup 配额与调度器的定量行为。

---

## 9. 已知限制

1. **组合是同步积 + 冻结投影**：`ScenarioStep` 要求一次只有一个机制推进。「admission
   放行 → 容器启动 → 逃逸」这类交互是顺序迁移，在攻击闭包中可组合，但模型不能表达
   两个机制真正并发推进的交错。
2. **k8s 可观测事件被抽象**：跨租户读/写用 `readObs`/`writeObs` 事件表示，真实场景
   中「读取」可能是通过 kubelet exec / 日志 / 卷共享等路径；模型覆盖其访问控制语义，
   不覆盖具体传输路径差异。
3. **资源上界无定量模型**：见 §8 第 7 条；`TM-MT-CONT-RESOURCE-UNBOUNDED` 与
   `TM-MT-K8S-RESOURCE-UNBOUNDED` 的结论是「事件形态可捕获 + admission fail-closed
   语义」，不是 QoS 保证。
4. **容器侧机制正确性是转移前提**：适配器只证了配置匹配；结论依赖
   `A-MECH-isolation` / `A-MECH-capability` 的部署 attestation。k8s 侧机制正确性则是
   适配器已证常量。
5. **威胁模型完备性不可证**：`A-THRESHOLD` 是评审假设；发现新攻击类需要扩展 `tm`
   并重跑本包（`tm_length = 10` 等结构性断言会强制同步更新）。
6. **版本语义依赖官方文档**：`A-VER-*` 只覆盖矩阵内版本；版本升级需要重新评审
   `Compat.lean` 门槛与 `laxBaseline`/`restrictedBaseline` 投影是否仍忠实。
7. **没有真实部署验证**：本包是公开架构场景的模型级证明，不包含任何真实集群配置或
   厂商绑定；上线前须以 `A-DEPLOY-multitenant` 的基线审计与发布门禁落地。

---

## 10. 文件清单与依赖关系

```text
packs/scenarios/secarch-scenario-multitenant-agent/
├── lakefile.toml                  # name = SecarchScenarioMultitenantAgent；6 个 require
├── lean-toolchain                 # leanprover/lean4:v4.36.0
├── .gitignore                     # .lake/ 等构建产物
├── SecarchScenarioMultitenantAgent.lean   # 根入口：import 全部 6 个模块
├── SecarchScenarioMultitenantAgent/
│   ├── Standard.lean              # SecarchCore.Standard 元数据类型别名
│   ├── TM.lean                    # 组合状态/事件/step、10 威胁向量、lift、tm、捕获定理
│   ├── Coverage.lean              # 分量覆盖 + 桥接 + 提升 + coverage + 逐向量覆盖
│   ├── Scenario.lean              # 11 端到端 + 11 重包装 + 聚合 + 前提满足性/区分力
│   ├── Assumptions.lean           # 8 条前提账本 + 自检定理
│   └── Pack.lean                  # pack 元数据 + 18 条 entries（layer "scenario"）
├── Audit.lean                     # #print axioms：104 条定理全覆盖
└── README.md                      # 本文档
```

依赖关系（全部为相对路径 `require`，不修改依赖包）：

```text
SecarchScenarioMultitenantAgent
 ├─ SecarchCore            "../../core"
 ├─ SecarchIsolation       "../../theory/secarch-isolation"
 ├─ SecarchMediation       "../../theory/secarch-mediation"
 ├─ SecarchCapability      "../../theory/secarch-capability"
 ├─ SecarchAdapterK8s      "../../adapters/secarch-adapter-k8s"
 └─ SecarchAdapterContainer "../../adapters/secarch-adapter-container"
```

---

## 11. 与上游包的分工

| 层 | 负责 | 不负责 |
| --- | --- | --- |
| 理论包（isolation/mediation/capability） | 机制语义与不变量框架、参考机制 | 具体部署投影 |
| 适配器包（k8s/container） | 真实事件/状态到理论机制的投影、配置匹配、实例化定理、机制正确性证明（k8s 已证 / 容器转移前提） | 多租户组合场景、威胁模型组合 |
| **本场景包** | 组合两个适配器的状态/事件/step、10 类场景威胁向量、组合覆盖证明、组合状态下的端到端与聚合结论、场景前提账本 | 机制内部证明（复用适配器）、真实部署验证 |

本包不修改任何依赖包，也不引入新公理；全部 104 条定理的 `#print axioms` 结果只含
`propext` / `Classical.choice` / `Quot.sound` 或不依赖公理（见 `Audit.lean`）。
