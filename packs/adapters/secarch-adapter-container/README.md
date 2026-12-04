# secarch-adapter-container — 容器运行时（OCI / runc / Linux namespaces）

> 适配器包，把 `secarch-isolation` / `secarch-capability` 两个定理包实例化到
> **标准化定位的容器运行时**（OCI Runtime Spec `config.json`、runc/containerd、
> Linux namespaces / cgroups / seccomp / capabilities）。模型对象是「一份容器配置 +
> 该配置下的访问/能力转移」，**不是**真实部署、不是某个集群的运行时实现。

- 包名：`SecarchAdapterContainer`，版本 `0.1.0`，许可证 MIT
- 依赖：`SecarchCore`（`../../core`）、`SecarchIsolation`（`../../theory/secarch-isolation`）、
  `SecarchCapability`（`../../theory/secarch-capability`）
- Lean：`leanprover/lean4:v4.36.0`，无 Mathlib
- 审查日期：`2026-12-04`

## 怎么验

```bash
cd packs/adapters/secarch-adapter-container
export PATH="$HOME/.elan/bin:$PATH"
lake build                      # 0 error
lake env lean Audit.lean        # 公理白名单：propext / Classical.choice / Quot.sound 或无公理
cd ../.. && python3 packs/scripts/check_packs.py --pack packs/adapters/secarch-adapter-container
```

本包实测：`lake build` 通过；`Audit.lean` 全部定理只依赖 `propext`（白名单内）；
`check_packs.py` → `[PASS] entries=8 theorems=35 checked=35`。

## 1. 选型判断表（版本门槛唯一事实源：`references/open-source-version-matrix.md`）

`Compat.lean` 的 `capabilities : List SecarchCore.Capability`（7 条，**只含 verified 行**）：

| id | 组件 | minVersion | check（节点采集） | fallback | blocked | 来源 | 状态 |
|---|---|---|---|---|---|---|---|
| `linux.ebpf` | linux-kernel | 3.18 | `uname -r`；`bpftool feature probe` | none（硬门槛） | true | [bpf(2) HISTORY "Linux 3.18."](https://man7.org/linux/man-pages/man2/bpf.2.html) | verified |
| `linux.bpf-lsm` | linux-kernel | **5.7** | `grep -qw bpf /sys/kernel/security/lsm`；`uname -r`；`grep '^CONFIG_BPF_LSM=y' /boot/config-$(uname -r)` | none（硬门槛） | true | [security/bpf/hooks.c @ v5.7](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/security/bpf/hooks.c?h=v5.7) | verified（矩阵纠正：不是 5.8/5.9） |
| `linux.seccomp-filter` | linux-kernel | 3.5 | `grep '^Seccomp:' /proc/self/status`；`grep '^CONFIG_SECCOMP_FILTER=y' /boot/config-$(uname -r)` | none（硬门槛） | true | [include/linux/seccomp.h @ v3.5](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/include/linux/seccomp.h?h=v3.5) | verified |
| `linux.seccomp-notify` | linux-kernel | 5.0 | `uname -r`；`grep -q SECCOMP_FILTER_FLAG_NEW_LISTENER /usr/include/linux/seccomp.h` | 退回静态 seccomp profile（告警 + 降级） | false | [seccomp(2)](https://man7.org/linux/man-pages/man2/seccomp.2.html) | verified |
| `linux.landlock` | linux-kernel | 5.13 | `grep -qw landlock /sys/kernel/security/lsm`；`grep '^CONFIG_SECURITY_LANDLOCK=y' /boot/config-$(uname -r)` | seccomp 过滤 + 只读挂载补偿（降级） | false | [landlock(7)](https://man7.org/linux/man-pages/man7/landlock.7.html) | verified |
| `linux.userns` | linux-kernel | 3.8 | `unshare -Ur true && echo OK`；`sysctl -n kernel.unprivileged_userns_clone` | noGo（发行版关闭时无法落地 hostUsers=false） | true | [user_namespaces(7)](https://man7.org/linux/man-pages/man7/user_namespaces.7.html) | verified |
| `runtime.runc-rootless` | runc | 1.0.0-rc4 | `runc --version`；非 root 用户 `runc run` 冒烟 | 以 root 运行 + 其它隔离层（降级） | false | [runc v1.0.0-rc4](https://github.com/opencontainers/runc/releases/tag/v1.0.0-rc4) | verified |

三态裁决由 `SecarchCore.overall` 给出（noGo 吸收 degraded，全 applicable 才 applicable），
`Compat.lean` 有 5 条示例定理（`container_compat_all_applicable`、
`container_compat_landlock_degraded`、`container_compat_bpf_lsm_no_go`、
`container_compat_no_go_absorbs_degraded`、`container_compat_bpf_lsm_applicable`）。

### 待核实（draft，**不进入** `capabilities`，**不得进入**任何条目的 `requires`）

| 候选行 | 矩阵状态 | 本包处理 |
|---|---|---|
| `linux.cgroup-v2`（≥ 4.15） | draft | 只在此表出现；cgroup v2 的部署口径与 containerd 门槛待矩阵核实后另行加入 |
| `linux.ebpf-stable`（≥ 4.4） | draft | 不引用；eBPF 用 verified 的 `linux.ebpf`（3.18） |
| Kubernetes `spec.hostUsers`（user namespace 的 GA 版本/默认值） | draft | 作为配置键写入 `strictConfigItems` 并标「draft（待核实）」，不作为版本门槛 |

## 2. strictBaseline 配置清单（`Snapshot.strictConfigItems`）

容器定位：non-root 进程（uid 1000，`runAsNonRoot: true`）、`capabilities.drop = ["ALL"]`、
`capabilities.add = []`、`readOnlyRootFilesystem: true`、无 `hostPath`、`seccompProfile.type = RuntimeDefault`、
`hostUsers: false`（user namespace 开启）、全套关键 namespace（pid/network/mount/ipc/uts/user）。

| 配置键 | 严格基线值 | 来源 |
|---|---|---|
| `securityContext.runAsNonRoot` | `true` | Kubernetes 安全上下文（verified） |
| `securityContext.privileged` | `false` | Pod Security Standards Restricted（verified） |
| `securityContext.allowPrivilegeEscalation` | `false` | Pod Security Standards Restricted（verified） |
| `securityContext.capabilities.drop` | `["ALL"]` | Pod Security Standards（verified）+ capabilities(7) |
| `securityContext.capabilities.add` | `[]` | OCI Runtime Spec config-linux（verified） |
| `securityContext.readOnlyRootFilesystem` | `true` | Pod Security Standards Restricted（verified） |
| `securityContext.seccompProfile.type` | `RuntimeDefault` | Kubernetes seccomp 教程（verified） |
| `spec.volumes[*].hostPath` | 未使用 | Pod Security Standards Restricted（verified） |
| `spec.hostUsers` | `false` | Kubernetes user namespaces 文档（**draft（待核实）**） |
| `linux.namespaces` | pid/network/mount/ipc/uts/user | OCI Runtime Spec config-linux#namespaces（verified） |

每条都带可执行 `check`（`kubectl get pod ... -o jsonpath=...` / `jq` / `unshare` 冒烟）。

反例快照 `Snapshot.laxLegacy`（**不是推荐配置**）：`privileged: true`、`hostPath` 挂载
`/var/run/docker.sock` 与 `/`、`capabilities.add = ["NET_ADMIN","SYS_ADMIN"]`、
`readOnlyRootFilesystem: false`、`seccompProfile.type: Unconfined`、`hostNetwork: true`、
`hostUsers: true`。它用于判别性：
`container_iso_lax_not_matches` / `container_cap_lax_not_matches` 证明宽松配置**不满足**
两侧 `ConfigMatches`。

## 3. 前提账本摘要（`Assumptions.premises`，7 条）

| 前提 id | 类型 | 证据 | 失效后果（摘要） | 有效期 |
|---|---|---|---|---|
| `A-MECH-isolation` | 机制契约（未证转移） | E2：`SecarchIsolation.MechanismCorrect` 接口 + 本包实现映射，需独立评审 | 隔离 5 条实例化定理失去安全含义，条目降级为分析结论 | 2027-06-30 |
| `A-MECH-capability` | 机制契约（未证转移） | E2：`SecarchCapability.MechanismCorrect` 结构 + 实现映射，需独立评审 | 能力 2 条实例化定理失去安全含义 | 2027-06-30 |
| `A-CFG-container` | 配置一致性 | E2：`strictConfigItems` 的采集记录 + 变更审计（hostUsers 待核实） | `ConfigMatches` 对实际部署不成立，结论不可用 | 2027-03-31 |
| `A-TM-container` | 威胁模型覆盖绑定 | E2：`Threats.lean` 定义 + 事件清单逐条对应 | 攻击面覆盖论证失效，不能声称覆盖未建模威胁 | 2027-06-30 |
| `A-VER-linux-` | 版本门槛 | E2：矩阵 verified 行（内核 ≥ 5.7 等）+ `uname -r`/config 采集 | 对应内核能力 noGo/degraded，条目需剔除依赖 | 2027-03-31 |
| `A-VER-runc` | 版本门槛 | E2：矩阵 verified 行 `runtime.runc-rootless ≥ 1.0.0-rc4` | rootless/hostUsers=false 不能落地 | 2027-03-31 |
| `A-TCB-kernel` | TCB | E2：节点 CVE 扫描 + 发行版安全公告与补丁 SLA | 结论不能外推到「容器不可逃逸」 | 2027-03-31 |

## 4. 条目 → 定理对照（`Pack.entries`，8 条，layer `"adapter"`）

| 条目 id | 定理 | 类别 |
|---|---|---|
| `adapter.container-config-matches` | `container_strict_config_matches` | isolation（配置匹配 + 判别性） |
| `adapter.container-no-cross-read` | `container_no_cross_read_instantiated` | isolation |
| `adapter.container-no-cross-write` | `container_no_cross_write_instantiated` | isolation |
| `adapter.container-noninterference-trace` | `container_noninterference_trace_instantiated` | isolation |
| `adapter.container-shared-surface-controlled` | `container_shared_surface_controlled_instantiated` | isolation |
| `adapter.container-resource-bounded` | `container_resource_bounded_instantiated` | isolation |
| `adapter.container-access-subset-granted` | `container_access_subset_granted_instantiated` | capability |
| `adapter.container-no-ambient-authority` | `container_no_ambient_authority_instantiated` | capability |

所有实例化结论形状统一为
`SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') <init> <不变式>`；
`hCfg` 已由 `strictIsoConfigMatches` / `strictCapConfigMatches` 消除，**`hMech` / `hCover`
保留为入参**（对应前提账本条目，不是已被本包证明的事实）。

伴生结论（SPEC §10）：机制必要性 `container_iso_mechanism_necessity` /
`container_cap_mechanism_necessity`；配置判别性 `container_lax_config_not_matches`；
非空洞性 `container_iso_nonvacuity`、`container_iso_premises_satisfiable`、
`container_cap_premises_satisfiable`、`container_emptyThreatModelCovers`。

## 5. 引用示例（别处的设计如何引用本包）

```lean
-- 假设某设计已实例化本适配器包：
import SecarchAdapterContainer

-- 引用实例化条目（把未证前提作为入参显式保留）：
example (tm : List (SecarchCore.ThreatVector isoMechanism.State isoMechanism.Event))
    (hMech : SecarchIsolation.MechanismCorrect isoMechanism strictBaseline.iso.toTheory)
    (hCover : SecarchCore.ThreatModelCovers isoMechanism.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      isoMechanism.init (SecarchIsolation.NoCrossRead isoMechanism strictBaseline.iso.toTheory) :=
  container_no_cross_read_instantiated tm hMech hCover
```

引用时必须在设计文档里写明：`hMech` 来自前提 `A-MECH-isolation`（E2，未形式化）、
`tm` 的覆盖论证来自 `A-TM-container`、配置一致性来自 `A-CFG-container`。

## 6. 模型外内容（不在证明内，必须进前提账本/失效后果）

- runc / containerd 的实现漏洞与 CVE、镜像供应链（`excludes` 第 1 条）；
- `MechanismCorrect` 的转移语义（登记为 `A-MECH-*` 前提而非本包定理）；
- 宿主机内核自身漏洞与提权（`A-TCB-kernel`）；
- mount 解析、seccomp BPF 指令级细节、cgroup 逃逸、并发竞态 / TOCTOU；
- 真实部署拓扑、网络策略（hostNetwork/CNI/NetworkPolicy 只作为配置键出现）；
- 配置采集与实际集群的一致性（登记为 `A-CFG-container`，不由 Lean 证明）。

## 7. 已知限制

1. **模型不是实现**：`isoMechanism` / `capMechanism` 是对 OCI 语义的抽象，事件只有 15 种，
   不含真实 runc 的全部系统调用路径；实现偏离模型时条目结论不适用。
2. **`MechanismCorrect` 未证**：本包只证实现映射与配置匹配；隔离/能力的转移契约是
   E2 前提转移（`A-MECH-*`），需要独立评审确认「模型事件 ↔ 真实运行时行为」的对应。
3. **`ConfigMatches` 的可证性依赖快照**：`rfl` 级别成立是因为快照字段直接引用模型函数；
   换成真实集群 YAML 采集后需要重新做「采集值 ↔ 模型函数」的映射证明。
4. **共享面语义简化**：资源 4 作为唯一共享面（`shared = true`），写一律禁止；真实场景的
   只读 hostPath、共享卷、Unix socket 等更细粒度共享面未建模。
5. **能力模型只到 read/write/admin 三档**：Linux capability 有约 40 种，模型用
   `Capability.read/write/admin` 抽象，`NET_ADMIN` 等具体能力名只出现在配置键里。
6. **威胁模型列举式**：`ThreatModelCovers` 只对显式列出的威胁向量成立；未列入的容器攻击
   （如内核零日、侧信道、供应链）不受结论保护。
7. **版本门槛随矩阵更新**：矩阵 draft 行（`linux.cgroup-v2`、`linux.ebpf-stable`、
   `spec.hostUsers`）核实后需更新 `Compat.lean` / `Snapshot.lean` 并重新审查。
