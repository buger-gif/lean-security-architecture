# secarch-adapter-k8s

Kubernetes **隔离**与**准入中介**的 Lean 4 适配器包：把 `secarch-isolation`、
`secarch-mediation` 理论包的 `Mechanism` / `Config` / `MechanismCorrect` /
`ConfigMatches` 真实签名实例化到 Kubernetes 公开模型上，并证明受限基线
`restrictedBaseline` 的配置匹配与攻击闭包不变量。

- 包 id：`secarch-adapter-k8s`
- Lean 包名：`SecarchAdapterK8s`（`lakefile.toml`、`lean-toolchain` =
  `leanprover/lean4:v4.36.0`，无 Mathlib）
- 版本：0.1.0 · 许可证：MIT · reviewedAt：2026-12-04
- layer：`adapter`；categories：`isolation`、`policy-enforcement`
- 证据等级：**模型检查（`.modelChecked` / `.verified`，evidenceSubject = model）**。
  不是真实集群证明；真实集群行为依赖假设账本中的 A-MECH-*、A-TCB-apiserver。

## 构建与验收

```bash
# 在 packs/adapters/secarch-adapter-k8s/ 内
export PATH="$HOME/.elan/bin:$PATH"
lake build                              # 期望 0 error
lake env lean Audit.lean                # 审计：公理只允许 propext / Classical.choice / Quot.sound

# 在 skill 根目录（含 packs/ 的目录）内
python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-k8s
```

最近一次验收结果（2026-12-04）：

| 检查 | 结果 |
|---|---|
| `lake build` | PASS（67 jobs，0 error） |
| `lake env lean Audit.lean` | PASS（50 处 `#print axioms`：7 处无公理；其余公理集合仅 `propext` / `Classical.choice` / `Quot.sound`，无未证公理） |
| `check_packs.py --pack packs/adapters/secarch-adapter-k8s` | PASS（entries=7 theorems=63 checked=63） |
| `grep -R` 扫描 `sorry`/`admit` | 无（检查器 P0 静态扫描覆盖） |
| 构建产物 | `.lake/`、`lake-manifest.json`（均被 `.gitignore` 忽略） |

## 选型判断表（版本门槛）

门槛唯一事实源：`references/open-source-version-matrix.md` §2.3 / §4。本表只采用
该矩阵中 **verified** 行；draft 行（`linux.ebpf-stable`、`linux.cgroup-v2`）只作
复核提示，**不**被任何 `.modelChecked` 条目引用。`k8s.seccomp-default` 以矩阵已
纠偏的 v1.27 GA 为准；`k8s.userns` 以矩阵 Stable v1.36 为准。

| 组件 / 能力 id | minVersion | check 命令 | fallback | blocked | 来源 | 状态 |
|---|---|---|---|---|---|---|
| kubernetes — `k8s.networkpolicy` | v1.7 | `kubectl version`；`kubectl explain networkpolicy`；`kubectl get networkpolicy -A` | 无降级（CNI 侧策略替代需登记差异） | 是 | [CHANGELOG-1.7](https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.7.md) | verified |
| kubernetes — `k8s.rbac` | v1.8 | `kubectl auth can-i list pods`；`kubectl get clusterroles` | 无降级 | 是 | [CHANGELOG-1.8](https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.8.md) | verified |
| kubernetes — `k8s.audit` | v1.8 | `kubectl get --raw /apis/audit.k8s.io`；检查 API server `--audit-policy-file` | 阻断可追溯性结论；补采 API server 日志并降等级 | 否 | [CHANGELOG-1.8](https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.8.md) | verified（v1 GA 待核实） |
| kubernetes — `k8s.psa` | v1.25 | `kubectl get ns <ns> -o yaml`（`pod-security.kubernetes.io/enforce`）；`kubectl label ns <ns> pod-security.kubernetes.io/enforce=restricted --dry-run=server` | 回退 PSP/OPA 并登记覆盖缺口 | 是 | [Pod Security Admission](https://kubernetes.io/docs/concepts/security/pod-security-admission/) | verified（v1.25 Stable） |
| kubernetes — `k8s.psp-removed` | v1.25（移除） | `kubectl get psp`（期望 NotFound）；`kubectl api-resources --api-group=policy` | 低于 v1.25 判「旧基线」，不得用于新方案 | 否 | [CHANGELOG-1.25](https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.25.md) | verified |
| kubernetes — `k8s.seccomp-default` | v1.27（GA） | `kubectl get --raw /api/v1/nodes/<node>/proxy/configz`（`seccompDefault`）；`kubectl get pods -o yaml`（`seccompProfile`） | Pod spec 显式 `seccompProfile: RuntimeDefault` 补偿 | 否 | [CHANGELOG-1.27](https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.27.md) | verified（alpha v1.22 / beta v1.25） |
| kubernetes — `k8s.userns` | v1.36（Stable） | `kubectl version`；`kubectl get --raw /metrics`（`UserNamespacesSupport`）；Pod `spec.hostUsers: false` 冒烟 | 回退节点级 user namespaces 并降等级 | 否 | [User Namespaces](https://kubernetes.io/docs/concepts/workloads/pods/user-namespaces/) | verified（首次 v1.28，Stable v1.36） |
| linux — `linux.seccomp-notify` | 5.0（≥） | `uname -r`；`grep -q SECCOMP_FILTER_FLAG_NEW_LISTENER /usr/include/linux/seccomp.h` | 静态 seccomp profile 降级，结论等级下调 | 否 | [seccomp(2)](https://man7.org/linux/man-pages/man2/seccomp.2.html) | verified |
| linux — `linux.cgroup-v2` | 部署口径 kernel 5.8（K8s） | `stat -fc %T /sys/fs/cgroup`；`kubectl get --raw /api/v1/nodes/<node>/proxy/configz`（cgroupDriver） | 回退 cgroup v1 并降等级 | 否 | [cgroup v2](https://kubernetes.io/docs/concepts/architecture/cgroups/) | **draft — 待核实**（未用于条目） |
| linux — `linux.ebpf-stable` | 5.4（LTS） | `uname -r`；`bpftool feature probe` | 回退 traPtrace/审计日志 | 否 | [BPF](https://docs.kernel.org/bpf/) | **draft — 待核实**（未用于条目） |

Lean 侧对应物：`SecarchAdapterK8s/Compat.lean` 的 `capabilities : List
SecarchCore.Capability`，三态裁决使用 `SecarchCore.overall`（`.applicable` /
`.degraded` / `.noGo`，示例定理 `compat_applicable_example`、
`compat_degraded_example`、`compat_noGo_example`）。

**已知规范/检查器差异**：`packs/SPEC.md` §8 说 `Entry.requires` 引用能力 id，
而 `check_packs.py` 把 `requires` 当 Lean 名字 `#check`（`k8s.networkpolicy`
不是 Lean 常量）。因此本包 7 条条目的 `requires` 留空，能力门槛→条目的对应关系
放在本表与 `Compat.lean`，运行前提登记为 `A-VER-kubernetes` /
`A-VER-linux-seccomp`；这一偏差已报告给工具维护方。

## restrictedBaseline 配置清单

`SecarchAdapterK8s/Snapshot.lean` 中的 `restrictedBaseline : ClusterSnapshot`
（字段注释对应真实 API 字段，均为公开文档）：

| 配置项 | 值 | 真实 API 字段 | 依据 |
|---|---|---|---|
| Pod 安全准入 | `restricted` | `pod-security.kubernetes.io/enforce: restricted` | PSA / Pod Security Standards |
| 网络策略 | 默认拒绝 | `policyTypes: ["Ingress", "Egress"]`，空 `podSelector` 选中全部 Pod | NetworkPolicy 默认拒绝 |
| 网络策略集 | 存在 | `networkPolicyDefaultDeny = true` | 同上 |
| RBAC | 最小权限 | `rbacLeastPrivilege = true`（按需授予，非 `cluster-admin`） | RBAC 最小权限 |
| 令牌自动挂载 | 关闭 | `automountServiceAccountToken: false` | Managing Service Accounts |
| seccomp | 默认运行时 | `securityContext.seccompProfile.type: RuntimeDefault` | seccompDefault v1.27 GA |
| 命名空间边界 | 开启 | `namespaceBoundary = true` + 租户标签 `secarch.example/tenant` | Namespace / 标签选择器 |
| admission PEP | 启用 | ValidatingAdmissionPolicy / webhook，拒绝 `securityContext.privileged: true`、`hostPath`、`hostNetwork: true` | Pod Security Standards: Restricted |
| admission 默认拒绝 | 开启 | `defaultDeny = true`（无策略判定时 deny） | 失败关闭（fail-closed） |

`laxBaseline`（反例基线）：`psaEnforce = "privileged"`、无 NetworkPolicy
（`networkPolicyTypes = []`）、RBAC 非最小权限、`automountServiceAccountToken =
true`、`seccompProfile = "Unconfined"`、admission 关闭且 `defaultDeny = false`、
不拒绝 privileged/hostPath/hostNetwork。用于反例定理
`laxBaseline_not_isolationConfigMatches`、
`laxBaseline_not_mediationConfigMatches`（配置必要性见证）。

## 模型概要

同一 `K8sState` / `K8sEvent` 上构造两个机制（`SecarchAdapterK8s/Model.lean`）：

- `isoMechanism : SecarchIsolation.Mechanism`：事件为
  `grantRead` / `grantWrite` / `revoke` / `readObs` / `writeObs` /
  `enforceNetworkPolicy` 等；`isoStep` 的授权事件带策略门（`isoPolicy` /
  `isoWritePolicy`），矩阵更新用 `grantEntry` / `revokeEntry`；租户由
  `tenantOfPrincipal`（`p.id / 100`）与 `resourceOwner`（`r.id / 100`）给出，
  共享面为 `r.id = 900`，逐条放行 `shareAllowFor`，资源域 `domainOf`。
  关键定理：`isoMechanismCorrect`、`isoConfigMatches_canonical`。
- `medMechanism : SecarchMediation.Mechanism`：事件 `admissionCheck`（PEP 检查）
  / `createPod`（效果落地）/ `rotateCredential`（管理员操作）；判定函数
  `pdpDecide canonicalMediationConfig`，其中 `admissionPolicy` 把 PSA restricted
  与 admission 拒绝项编码为 PDP 策略（action 0 允许，privileged/hostPath/
  hostNetwork 拒绝，未知动作按 `defaultFailClosed` 失败关闭）。admission 作为
  PEP，PSA/admission 策略集合作为 PDP。关键定理：`medMechanismCorrect`、
  `medConfigMatches_canonical`。
- 配置投影：`ClusterSnapshot.toIsolationConfig` /
  `ClusterSnapshot.toMediationConfig`，`restrictedBaseline` 的投影与
  `canonicalIsolationConfig` / `canonicalMediationConfig` 相等（分别由
  `restrictedBaseline_toIsolationConfig_eq` 与 rfl 级
  `restrictedBaseline_toMediationConfig_eq` 证明）。

## 条目 → 定理对照

`SecarchAdapterK8s/Pack.lean` 中 7 条条目（全部 `layer := "adapter"`）：

| 条目 id | theoremName | 结论（不变量） | 前提 |
|---|---|---|---|
| `adapter.config-matches` | `SecarchAdapterK8s.k8s_config_matches` | 两侧 `ConfigMatches` 同时成立 | hMechIso、hMechMed |
| `adapter.no-cross-read` | `k8s_no_cross_read_instantiated` | `NoCrossRead` | hMech、hCover |
| `adapter.no-cross-write` | `k8s_no_cross_write_instantiated` | `NoCrossWrite` | hMech、hCover |
| `adapter.shared-surface-controlled` | `k8s_shared_surface_controlled_instantiated` | `SharedSurfaceControlled` | hMech、hCover |
| `adapter.complete-mediation` | `k8s_complete_mediation_instantiated` | `CompleteMediation` | hMech、hCover |
| `adapter.default-deny` | `k8s_default_deny_instantiated` | `DefaultDeny` | hMech、hCover |
| `adapter.no-bypass` | `k8s_no_bypass_instantiated` | `NoBypass` | hMech、hCover |

6 条实例化定理的真实签名（与理论包一致，`hCfg` 已消去、结论保留攻击闭包形状）：

```lean
theorem k8s_no_cross_read_instantiated
    (tm : List (SecarchCore.ThreatVector K8sState K8sEvent))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism restrictedBaseline.toIsolationConfig)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init
      (SecarchIsolation.NoCrossRead isoMechanism restrictedBaseline.toIsolationConfig)
```

中介侧同理（`hMech : SecarchMediation.MechanismCorrect medMechanism
restrictedBaseline.toMediationConfig`，不变量为 `CompleteMediation` /
`DefaultDeny` / `NoBypass`）。

必要性与非空性：`k8s_isolation_mechanism_necessity`、
`k8s_isolation_config_necessity`、`k8s_mediation_mechanism_necessity`、
`k8s_mediation_config_necessity`、`k8s_nonvacuity`；满足性与区分性：
`k8s_<inv>_satisfiable`、`k8s_<inv>_discriminates`（共 6 个不变量各一对）。
隔离侧反例由适配器自建：`badK8sIsolationConfig`（租户标签篡改，保持
`MechanismCorrect` 但 `ConfigMatches` 失败）与 `stateGrantReadA`（经
`defaultThreats` 可达的授权状态）；中介侧区分/必要性见证直接委托理论包
`SecarchMediation.complete_mediation_discriminates` /
`default_deny_discriminates` / `no_bypass_discriminates` / `mechanism_necessity` /
`config_necessity`（同一 `ThreatModelCovers` 形状，见各定理 doc 注释）。

## 前提账本摘要

完整账本见 `SecarchAdapterK8s/Assumptions.lean`（`premises : List Premise`，
含 owner / evidence / validUntil / ifFalse）：

| 前提 id | kind | 陈述摘要 | 证据 | 有效期 | 失效后果 |
|---|---|---|---|---|---|
| `A-MECH-isolation` | mechanism | 真实集群隔离行为落在 `isoStep` 模型内（机制迁移前提，未证） | E3：`isoMechanismCorrect` 模型级证明；E2：迁移前提由平台方月度复核 | 2027-06-30 | no-cross-read/write/shared-surface 条目失效 |
| `A-MECH-mediation` | mechanism | Kubernetes admission 链行为落在 `medStep` 模型内（未证） | E3：`medMechanismCorrect`；E2：迁移前提 | 2027-06-30 | complete-mediation/default-deny/no-bypass 条目失效 |
| `A-CFG-k8s` | config | `restrictedBaseline` 快照与部署一致（PSA restricted、NP default-deny、RBAC 最小权限、admission 拒绝项） | `restrictedBaseline_isolationConfigMatches` + `restrictedBaseline_mediationConfigMatches` | 随配置复审 | 全部条目结论不适用于实际集群 |
| `A-VER-kubernetes` | version | 运行版本落在矩阵 verified 行（基线 v1.27：PSA ≥1.25、seccompDefault ≥1.27；userns ≥1.36 可选） | 版本矩阵 §2.3（verified）+ `kubectl version` 证据 | 2027-06-30 | 需重跑 Compat 三态裁决 |
| `A-VER-linux-seccomp` | version | 节点内核 ≥5.0（`SECCOMP_FILTER_FLAG_NEW_LISTENER`） | 版本矩阵 verified 行 + `uname -r` | 2027-06-30 | seccomp notify 加固结论降级 |
| `A-TCB-apiserver` | tcb | kube-apiserver/etcd/kubelet/CNI/运行时/准入引擎/kubectl 受信（不建模其实现漏洞、webhook 失败开放、控制器并发、RBAC 聚合） | 不适用（信任边界声明） | 持续 | 条目结论不能覆盖被信任组件内部缺陷 |
| `A-COVER-k8s` | hypothesis | 威胁模型 `TV-K8S-*` 覆盖的攻击行为均在 `isoMechanism.step` 内；`TV-MED-EFFECT` / `TV-MED-REVOKE` 见中介理论包 | `defaultThreats_covered`、`covers_nil`；中介条目按 theory 的 `ThreatModelCovers` 前提 | 持续 | 攻击闭包定理不覆盖模型外攻击 |

> 说明：`A-VER-kubernetes` 不采用 draft 行（如 cgroup v2/ebpf-stable 的上线
> 版本口径），draft 行只在 README 表中标「待核实」。

## 引用示例

```lean
import SecarchAdapterK8s
open SecarchAdapterK8s

-- 查看实例化定理签名
#check SecarchAdapterK8s.k8s_no_cross_read_instantiated
#check SecarchAdapterK8s.k8s_config_matches

-- 引用条目（证明书 / 场景包统一写法）
-- SecarchAdapterK8s.pack.cite "adapter.no-cross-read"
--   = "secarch-adapter-k8s@0.1.0#adapter.no-cross-read"

-- 把本包实例化定理接到具体威胁模型上：
--   1) 选定或构造 tm : List (SecarchCore.ThreatVector K8sState K8sEvent)
--   2) 提供 hMech : SecarchIsolation.MechanismCorrect isoMechanism restrictedBaseline.toIsolationConfig
--      （模型内可用 isoMechanismCorrect / restrictedBaseline_isoMechanismCorrect；
--        真实集群侧由 A-MECH-isolation 承担）
--   3) 提供 hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm
--   4) 得到 SecarchCore.Invariant（攻击闭包）…（NoCrossRead 等）
```

外部引用格式建议：`SecarchAdapterK8s`（Lean）/
`packs/adapters/secarch-adapter-k8s@0.1.0#adapter.no-cross-read`（文档）。

## 模型外内容与已知限制

**不建模、不保证**（对应 `pack.excludes`，也是结论的适用边界）：

1. **实现层漏洞**：kube-apiserver / etcd / kubelet / CNI 插件 / 容器运行时 /
   准入 webhook 引擎的 CVE 与实现缺陷不在模型内（A-TCB-apiserver 信任边界）。
2. **MechanismCorrect 是未证的转移前提**：A-MECH-isolation / A-MECH-mediation
   把「真实集群行为 ∈ 模型」作为前提；本包只证明「若机制契约成立，则隔离与
   中介不变量成立」，不证明真实集群安全。
3. **apiserver/etcd 故障与一致性**：不建模共识、etcd 备份/恢复、apiserver 重启
   与版本偏斜。
4. **webhook 不可用时的 fail-open/fail-closed**：模型假设默认拒绝与 PEP 在位；
   真实准入 webhook 超时、失败策略（failurePolicy）与控制器并发不在模型内。
5. **不建模控制器并发与重启**：Reconcile 竞争、Deployment/RS 并发、operator
   逻辑。
6. **不建模 RBAC 聚合规则**（`aggregationRule`）展开、`system:` 预置角色的
   实际权限集合；最小权限由配置快照声明。
7. **不建模 CNI 对 NetworkPolicy 的实现差异**：策略是否真正落到节点/容器网络
   由 CNI 实现决定（A-TCB-apiserver）；NetworkPolicy 默认拒绝是声明层结论。
8. **不建模旁路**：静态 Pod、直连 kubelet、`kubectl exec` 内的进程行为、
   hostNetwork/hostPID 的节点级越权、容器逃逸与内核提权、内存破坏等运行时
   攻击面。
9. **不建模身份认证与密钥管理**：ServiceAccount 令牌签发/轮换/投影、证书
   轮换的安全性由 A-TCB-apiserver 承担。
10. **无侧信道/时序结论**：不提供缓存、CPU、网络时序等侧信道保证。
11. **非对称结论边界**：`laxBaseline` 只作为配置不匹配反例与区分性见证；
    它不代表真实集群攻击可行性。
12. **requires/检查器差异**（见「选型判断表」末段）：能力 id→条目的引用关系
    在 README 与 `Compat.lean` 中维护，`Entry.requires` 留空。

## 目录结构

```text
packs/adapters/secarch-adapter-k8s/
├── lakefile.toml            # SecarchAdapterK8s 0.1.0；require core + 两个理论包
├── lean-toolchain           # leanprover/lean4:v4.36.0
├── SecarchAdapterK8s.lean   # 入口（import 全部模块）
├── Audit.lean               # 审计入口：全部条目/定理 #check + #print axioms
├── README.md                # 本文件
└── SecarchAdapterK8s/
    ├── Standard.lean        # SecarchCore.Standard 别名
    ├── Model.lean           # K8s 公开模型 + 两个机制 + 机制正确性
    ├── Snapshot.lean        # restrictedBaseline / laxBaseline 配置快照
    ├── ConfigMatches.lean   # ConfigMatches 证明 + 宽松基线反例
    ├── Assumptions.lean     # 前提账本（A-MECH/A-CFG/A-VER/A-TCB/A-COVER）
    ├── Compat.lean          # 8 条能力门槛 + 三态裁决示例
    ├── Theorems.lean        # 6 条理论定理实例化（消去 hCfg）
    ├── Companions.lean      # 满足性/区分性/必要性/非空性
    └── Pack.lean            # 7 条条目元数据 + pack 清单
```
