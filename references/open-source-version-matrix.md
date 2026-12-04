# 开源基线与版本门槛矩阵

> 文档版本：v0.2（2026-12-04 归并 §13 解析差异线） · 核实日期：**2026-12-04** · 维护：文档线
> 适用：定理包（packs）适配器选型、`Compat.lean` 能力门槛判定、企业基建版本约束下的降级/阻断决策。
> 依据：`packs/SPEC.md` §8（`Capability` 结构与 draft 引用限制）、[theorem-pack-format.md](theorem-pack-format.md) §6（`Compat.lean` 语义）与 [theorem-pack-correctness.md](theorem-pack-correctness.md) §9（解析差异线的正确性要点）。
> 写入边界：本文件由文档线维护；§0–§6 与附录 A/B 为既有内容，§13 为 2026-12-04 新增能力线，**已归并**进 §0 统计与 §5.1 前缀枚举。
> 导航（2026-12-04 归并）：§13 URI/HTTP 解析与规范化（parser differential，nginx 反代 + Java/Python/Go 后端）的 39 行已计入 §0 统计（合计 86 行 = 76 verified + 10 draft），新增能力 id 前缀已并入 §5.1；§2 能力门槛表、§6 与附录 A/B 未改写。

## 0. 统计摘要

| 项目 | 数量 | 说明 |
|---|---|---|
| 能力门槛行（§2） | 47 | 45 verified + 2 draft |
| 解析差异能力行（§13） | 39 | 31 verified + 8 draft（2026-12-04 归并；明细见 §13.9） |
| **能力门槛行合计（§2 + §13）** | **86** | **76 verified + 10 draft** |
| draft 行（合计） | 10 | §2：`linux.ebpf-stable`（eBPF「4.4 稳定」层）、`linux.cgroup-v2`（4.15 上线版本）；§13：8 条，见 §13.9 |
| 发行版内核水位行（§3） | 10 | 内核水位全部 verified；「能力可用性」列为推导值，性质 draft（未逐机实测 CONFIG/开关） |
| 规范类版本行 | 5（MCP，附录 A） | 全部 verified |
| 关键不确定项 | 12（§6）+ 4（§13.9） | 含 3 条对计划/草案口径的纠偏；§13 的 4 条为待核实项 |

**引用铁律：`draft` 行不得作为任何结论证据，不得被 `modelChecked` 条目 `requires` 引用；只可登记为残余风险。** §13 的 draft 行同样适用（见 §13.8）。

## 1. 总则

### 1.1 目的与适用范围

本矩阵把「安全能力」映射为「真实开源组件的可核对版本门槛」：能力 id → 最低版本 → 可执行检查命令 → 不满足时的降级/阻断语义。供三处使用：

1. 适配器 `packs/*/<Pkg>/Compat.lean` 的 `Capability` 数据来源；
2. 适配器 README 的「选型判断表」（公司基建版本 → 能力是否可用 → 适用条目 → 降级/阻断）；
3. 场景引用记录（P4）中「环境版本 + 能力判定」的证据。

本矩阵只回答「上游开源组件在哪个版本起具备该机制」。发行版是否 backport、是否编译开启、是否被运行时默认启用，属于**特性门控**问题，必须由检查命令在实际环境核实（见 §1.4）。

### 1.2 行字段规范

| 字段 | 含义 | 要求 |
|---|---|---|
| 能力 id | 稳定标识，供 `Entry.requires` 引用 | 小写 + 点分层 + kebab-case，见 §5.1；一经发布不改名 |
| 组件 | 版本所属组件类别 | `linux` / `runtime.*` / `kubernetes` / `envoy` / `istio` / `oidc` … |
| 能力 | 一句话机制描述 | 写「能做什么」，不写产品名 |
| minVersion | 最低版本门槛 | 必须带版本方案（内核 `MAJOR.MINOR`、K8s `vMAJOR.MINOR`、组件 SemVer、规范发布版本或日期串） |
| 检查命令 | 只读、可执行的环境自检命令 | 需能在目标节点/集群/网关执行；输出可留档为证据 |
| 降级/阻断 | 门槛不满足时的处置 | 「无降级 → blocked（no-go）」或明确降级条目/能力 id |
| 上游文档 URL | 核实依据 | 官方文档 / 官方源码 tag / RFC / 官方发布说明；不接受二手博客 |
| 核实日期 | 最后一次核实的日期 | 统一 `2026-12-04`；复核后更新 |
| 状态 | `verified` / `draft` / `stale` | 见 §1.3；`stale` 等同 `draft`，不得引用 |

### 1.3 核实状态定义

| 状态 | 判定条件 | 证据效力 |
|---|---|---|
| `verified` | 2026-12-04 当日，通过官方文档明文、官方源码 tag 文件存在性、man-pages、RFC 原文或官方发布说明直接核对 | 可用于门槛判定、可被 `requires` 引用 |
| `draft` | 未找到上游明文（仅计划口径/二手资料/推测），或存在冲突未裁决 | **不得作为证据、不得被引用**；只登记残余风险并写「待核实」 |
| `stale` | 超过复核周期（12 个月）未复核，或上游发布新大版本/新规范版本后未确认 | 等同 `draft` |

行内「降级/阻断」为空且有 `blocked` 语义时，适配器 `Compat.lean` 必须显式写 `blocked := true`，不允许留空默认放行。

### 1.4 版本语义

1. **minVersion（上游最低版本）**：指上游组件自身版本（内核为上游主线版本，K8s 为 Kubernetes 版本，容器运行时为其自身版本）。这是「机制存在」的必要条件，不是充分条件。
2. **发行版内核水位**：发行版 GA 内核版本（§3）。发行版可 backport 上游特性，因此：
   - 水位**低于** minVersion 时，默认判不可用，除非检查命令实测通过（记录 `/proc/version`、CONFIG、运行时能力）；
   - 水位**不低于** minVersion 时，仍须通过检查命令确认 CONFIG/开关/运行时未关闭（如 `CONFIG_BPF_LSM`、`lsm=` 启动参数、`kernel.unprivileged_userns_clone`、kubelet feature gate）。
3. **特性门控（feature gating）**：版本满足 ≠ 可用。至少四类门控必须纳入检查命令：
   - 内核编译配置：`CONFIG_BPF_SYSCALL`、`CONFIG_BPF_LSM`、`CONFIG_SECCOMP_FILTER`、`CONFIG_SECURITY_LANDLOCK`、`CONFIG_SECRETMEM`、`CONFIG_CGROUPS` 等；
   - 内核启动参数：`lsm=bpf,landlock,...`、`secretmem.enable`；
   - 用户态运行时开关：containerd/runc 配置、kubelet feature gate、API server 参数；
   - 服务端配置：网关 filter 是否加载、IdP 是否开启对应协议。
4. **上游版本 vs 发行版打包版本**：`nebula` 类企业基础镜像的包版本常带下游补丁号（如 `runc 1.1.12-0ubuntu1`）。判定以「上游语义版本部分」为准，并在 P4 记录完整包版本；下游补丁不降低门槛，也不默认抬高能力。

### 1.5 版本比较规则

| 组件 | 版本串形态 | 比较方式 |
|---|---|---|
| Linux 内核 | `5.15.0-...` | 取 `MAJOR.MINOR` 数值比较（如 5.9 < 5.15）；不比较 patch |
| Kubernetes | `v1.25.x` | 取 `MAJOR.MINOR` 比较；`kubectl version` 以 server 版本为准 |
| 容器运行时/Envoy/SPIRE/wasmtime | SemVer `1.2.3` | 数值比较；预发布（`-rc`/`-alpha`）按发布说明判定，不默认等价 GA |
| Istio | `1.32` | 以 istio.io 支持矩阵为准，版本号本身只是索引 |
| 规范（OIDC/RFC/TLS） | 规范版本 + 发布年月 | 按规范版本判定，不适用数值比较 |
| MCP | `YYYY-MM-DD` | 按日期串字典序比较（同日格式固定），并核对是否 `Final`/`Draft` 状态 |

### 1.6 核实方法与证据规则（可复现）

本次核实全部使用官方一手来源，未使用搜索引擎摘要或二手博客：

- 官方网页/文档：`curl -sS <url>` 抓取并检索关键词；返回 200 且正文含明文才记 `verified`；
- Linux 内核：`git.kernel.org/.../plain/<path>?h=vX.Y` 或 `tree/<path>?h=vX.Y` 在目标 tag 存在（200）/前一 tag 不存在（404），并优先引用 man-pages 的 `HISTORY`/「Since Linux X.Y」；
- K8s：官方 `CHANGELOG-<version>.md` 明文 + 官方文档页；
- Envoy：官方 tag 内 API proto / 源码文件存在性（首个存在 tag 即 `minVersion`），并结合 changelog；
- 发行版：官方 release notes / Red Hat KB / AWS 文档 / 维基（任务允许），仅核实「GA 内核水位」；
- 规范：RFC Editor 原文、OpenID 官方 specs、SPIFFE 官方规范、MCP 官方规范页（逐版本页均可访问）。

日期与时区：核实基准为 2026-12-04（Asia/Shanghai）。涉及「当前支持的版本线」的易变信息（Istio、wasmtime、SPIRE、MCP）均标注快照性质，复核周期见 §4.5。

### 1.7 维护与复核

- 复核周期：**12 个月**；上游发布大版本、MCP 新规范版本、发行版 EOL 公告时提前复核；
- 过期处理：超期未复核的行状态改 `stale`，按 `draft` 处理并从发布版适配器中移除引用；
- 变更记录：每次复核更新「核实日期」并在 §6/提交说明中记录差异（版本上移、行降级、纠偏）。

## 2. 能力门槛表

列说明：`minVersion` 为上游门槛；`检查命令` 为建议自检命令（需在目标节点/集群/网关执行，只读）；`降级/阻断` 为门槛不满足时的处置语义。

### 2.1 Linux 内核（组件：linux）

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `linux.ebpf` | eBPF 程序加载（`bpf(2)` 系统调用，基础能力） | ≥3.18（内核 `MAJOR.MINOR`） | `uname -r`；`bpftool feature probe` | 无降级 → blocked（依赖 eBPF 的强制项） | <https://man7.org/linux/man-pages/man2/bpf.2.html> （HISTORY: "Linux 3.18."） | 2026-12-04 | verified |
| `linux.ebpf-stable` | eBPF「稳定/可用生产」层（计划口径 4.4） | ≥4.4（待核实） | `uname -r`；`bpftool feature probe`；按目标程序类型做加载冒烟测试 | 不满足 → 使用 `linux.ebpf` 行判定并登记缺口 | 待核实：上游 man-pages/kernel docs 未见「4.4 起稳定」明文；计划 §4.6.2 仅给口径 | 2026-12-04 | draft |
| `linux.bpf-lsm` | BPF LSM（eBPF 挂 LSM 钩子，自定义强制访问控制） | ≥5.7（内核 `MAJOR.MINOR`） | `grep -qw bpf /sys/kernel/security/lsm`；`uname -r`；`grep '^CONFIG_BPF_LSM=y' /boot/config-$(uname -r)` | 无降级 → blocked（强制访问控制核心）；可选降级：`linux.landlock` + `linux.seccomp-filter` 组合并降结论等级 | <https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/security/bpf/hooks.c?h=v5.7> （v5.6 同路径 404；首个提交 2020-03-30 "bpf: lsm: Initialize the BPF LSM hooks"，5.7 合入；security/Kconfig@v5.7 默认 LSM 顺序含 bpf） | 2026-12-04 | verified |
| `linux.seccomp-filter` | seccomp-BPF 过滤器（`SECCOMP_MODE_FILTER`） | ≥3.5（内核 `MAJOR.MINOR`） | `grep '^Seccomp:' /proc/self/status`（0/1/2）；`grep '^CONFIG_SECCOMP_FILTER=y' /boot/config-$(uname -r)` | 无降级 → blocked（syscall 过滤是多数条目的前置能力） | <https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/include/linux/seccomp.h?h=v3.5> （含 `SECCOMP_MODE_FILTER 2`；v3.4 同文件无） | 2026-12-04 | verified |
| `linux.seccomp-notify` | seccomp user notification（`SECCOMP_RET_USER_NOTIF` + `SECCOMP_FILTER_FLAG_NEW_LISTENER`） | ≥5.0（内核 `MAJOR.MINOR`） | `uname -r`；`grep -q SECCOMP_FILTER_FLAG_NEW_LISTENER /usr/include/linux/seccomp.h`；以 runc 配置做通知器冒烟测试 | 无降级 → 运行时安全策略降级为静态 seccomp profile（`linux.seccomp-filter`），结论等级下调 | <https://man7.org/linux/man-pages/man2/seccomp.2.html> （SECCOMP_FILTER_FLAG_NEW_LISTENER / SECCOMP_RET_USER_NOTIF 均 "since Linux 5.0"）；另见 seccomp_unotify(2) | 2026-12-04 | verified |
| `linux.landlock` | Landlock LSM（无特权进程自限文件系统访问） | ≥5.13（内核 `MAJOR.MINOR`） | `grep -qw landlock /sys/kernel/security/lsm`；`uname -r`；`grep '^CONFIG_SECURITY_LANDLOCK=y' /boot/config-$(uname -r)` | 可用 `linux.seccomp-filter` + 只读挂载降级；不满足时不得宣称「Landlock 沙箱已启用」 | <https://man7.org/linux/man-pages/man7/landlock.7.html> （"Landlock was introduced in Linux 5.13."；security/landlock 树 v5.13 存在、v5.12 404） | 2026-12-04 | verified |
| `linux.landlock-net` | Landlock 网络访问控制（TCP connect/bind，ABI v4） | ≥6.7（内核 `MAJOR.MINOR`） | `uname -r`；`grep -q LANDLOCK_ACCESS_NET_CONNECT_TCP /usr/include/linux/landlock.h` | 不满足 → 网络控制回退到 NetworkPolicy/eBPF 网络过滤，登记缺口 | <https://man7.org/linux/man-pages/man7/landlock.7.html> （ABI v4 = Linux 6.7，支持 TCP connect/bind） | 2026-12-04 | verified |
| `linux.cgroup-v2` | cgroup v2（统一层级，资源隔离基础） | ≥4.15（主线上线，待核实）/ K8s 部署口径 ≥5.8 | `stat -fc %T /sys/fs/cgroup`（期望 `cgroup2fs`）；`grep -w cgroup2 /proc/mounts` | 无降级 → blocked（K8s 侧要求统一 cgroup）；非 K8s 场景可回退 cgroup v1 并登记语义差异 | 待核实 4.15 明文：<https://docs.kernel.org/admin-guide/cgroup-v2.html> 无版本语句；K8s 口径见 <https://kubernetes.io/docs/concepts/architecture/cgroups/> （Stable since Kubernetes v1.25；kernel 5.8+；containerd v1.4+/cri-o v1.20+） | 2026-12-04 | draft |
| `linux.userns` | user namespaces（无特权创建命名空间） | ≥3.8（内核 `MAJOR.MINOR`） | `unshare -Ur true && echo OK`；`sysctl kernel.unprivileged_userns_clone 2>/dev/null` | 不满足 → 容器 rootless/沙箱能力不可用；无降级 → blocked | <https://man7.org/linux/man-pages/man7/user_namespaces.7.html> （"Since Linux 3.8, unprivileged processes can create user namespaces"） | 2026-12-04 | verified |
| `linux.io-uring` | io_uring（异步 I/O 接口） | ≥5.1（内核 `MAJOR.MINOR`） | `grep -qw __io_uring_setup /proc/kallsyms`；`uname -r` | 不满足 → 回退同步 I/O；不得宣称 io_uring 限制已生效 | <https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/fs/io_uring.c?h=v5.1> （v5.1 存在、v5.0 404） | 2026-12-04 | verified |
| `linux.io-uring-restrict` | io_uring 受限模式（`IORING_REGISTER_RESTRICTIONS`） | ≥5.6（内核 `MAJOR.MINOR`） | `grep -q IORING_REGISTER_RESTRICTIONS /usr/include/linux/io_uring.h`；`uname -r` | 不可限制 → blocked（不允许以「无限制 io_uring」放行） | <https://man7.org/linux/man-pages/man2/io_uring_register.2.html> （restrictions "Available since 5.6"） | 2026-12-04 | verified |
| `linux.pidfd` | pidfd（安全进程句柄，`pidfd_open`/`pidfd_send_signal`） | ≥5.3（内核 `MAJOR.MINOR`） | `python3 -c 'import os; os.pidfd_open(os.getpid())'`；`uname -r` | 回退 `kill(2)`+pid 复用防护；不满足时登记 TOCTOU 风险 | <https://man7.org/linux/man-pages/man2/pidfd_open.2.html> （HISTORY: "Linux 5.3."） | 2026-12-04 | verified |
| `linux.mount-setattr` | `mount_setattr(2)`（原子修改挂载属性，供运行时收紧挂载） | ≥5.12（内核 `MAJOR.MINOR`） | `grep -qw mount_setattr /proc/kallsyms`；`uname -r` | 回退逐项 `mount(2)` remount 并登记竞态风险 | <https://man7.org/linux/man-pages/man2/mount_setattr.2.html> （HISTORY: "Linux 5.12, glibc 2.36."） | 2026-12-04 | verified |
| `linux.memfd-secret` | `memfd_secret(2)`（进程私有不可映射内存） | ≥5.14（内核 `MAJOR.MINOR`） | `grep -qw memfd_secret /proc/kallsyms`；`grep '^CONFIG_SECRETMEM=y' /boot/config-$(uname -r)` | 回退普通匿名内存 + mlock；登记「内存残留」风险 | <https://man7.org/linux/man-pages/man2/memfd_secret.2.html> （HISTORY: "Linux 5.14."；注：6.5 前默认关闭，需 `secretmem.enable=y`） | 2026-12-04 | verified |

### 2.2 容器运行时（组件：runtime.runc / runtime.crun / runtime.containerd / runtime.docker）

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `runtime.runc-rootless` | runc rootless 容器（无 root 运行） | ≥1.0.0-rc4 | `runc --version`；`id -u` 非 0 时 `runc run` 冒烟 | 不满足 → 回退 root 容器 + 强 seccomp/userns 补偿并降等级 | <https://github.com/opencontainers/runc/releases/tag/v1.0.0-rc4> （2017-08-10 发布说明含 rootless containers support） | 2026-12-04 | verified |
| `runtime.runc-seccomp-notify` | runc 使用 seccomp notification（`SCMP_ACT_NOTIFY`，支持容器内策略代理） | ≥1.1.0-rc.1 | `runc --version`；`runc spec` 后检查 config.json 是否支持 notify | 不满足 → 静态 seccomp profile 降级，提示器方案不可用 | <https://github.com/opencontainers/runc/releases/tag/v1.1.0-rc.1> （2021-12-14 发布说明含 seccomp: support SCMP_ACT_NOTIFY） | 2026-12-04 | verified |
| `runtime.crun-seccomp-notify` | crun seccomp notification | ≥0.19 | `crun --version`；`crun spec` 冒烟 | 同上；改用 runc ≥1.1.0-rc.1 | <https://github.com/containers/crun/releases/tag/0.19> （2021-04-02 发布说明含 seccomp notify listener） | 2026-12-04 | verified |
| `runtime.crun-cgroup-v2` | crun cgroup v2（unified 模式） | ≥0.15 | `crun --version`；`stat -fc %T /sys/fs/cgroup` | 回退 cgroup v1 运行时并登记差异 | <https://github.com/containers/crun/releases/tag/0.15> （2020-09-23 发布说明含 OCI unified cgroup v2） | 2026-12-04 | verified |
| `runtime.containerd-cgroup-v2` | containerd 支持 cgroup v2（K8s 部署口径） | ≥1.4 | `containerd --version`；`stat -fc %T /sys/fs/cgroup`；`grep SystemdCgroup /etc/containerd/config.toml` | 不满足 → 不得以 cgroup v2 隔离口径出结论；阻断 K8s cgroup v2 场景 | <https://kubernetes.io/docs/concepts/architecture/cgroups/> （containerd v1.4 and later；cri-o v1.20 and later；kernel 5.8+） | 2026-12-04 | verified |
| `runtime.docker-rootless` | Docker rootless 模式 | ≥20.10 | `docker version`；`docker info -f '{{.SecurityOptions}}'` | 不满足 → 回退 rootful + 补偿策略并降等级 | <https://docs.docker.com/engine/security/rootless/> （"If you installed Docker 20.10 or later ..."） | 2026-12-04 | verified |
| `runtime.docker-cgroup-v2` | Docker cgroup v2 支持 | ≥20.10 | `docker version`；`docker info -f '{{.CgroupVersion}}'`（期望 2） | 不满足 → 维持 cgroup v1 并登记隔离差异 | <https://docs.docker.com/engine/release-notes/20.10/> （"cgroup2: Move cgroup v2 out of experimental"，moby/moby#42263） | 2026-12-04 | verified |

### 2.3 Kubernetes（组件：kubernetes）

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `k8s.networkpolicy` | NetworkPolicy（网络策略，`networking.k8s.io/v1`） | ≥v1.7 | `kubectl version`；`kubectl explain networkpolicy`；`kubectl get networkpolicy -A` | 无降级 → blocked（若方案依赖 K8s 网络隔离）；可用 CNI 侧策略替代并登记差异 | <https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.7.md> （"[stable] NetworkPolicy promoted to GA"） | 2026-12-04 | verified |
| `k8s.rbac` | RBAC（`rbac.authorization.k8s.io/v1`） | ≥v1.8 | `kubectl auth can-i list pods`；`kubectl get clusterroles` | 无降级 → blocked（最小权限前提） | <https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.8.md> （"[GA] The RBAC API group ... promoted from v1beta1 to v1"） | 2026-12-04 | verified |
| `k8s.audit` | 高级审计（audit policy/webhook，`audit.k8s.io/v1beta1`） | ≥v1.8（beta；`v1` GA 版本待核实） | `kubectl get --raw /apis/audit.k8s.io`；检查 API server `--audit-policy-file` | 不满足 → 阻断可追溯性结论；补采 API server 日志并降等级 | <https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.8.md> （"[beta] Advanced auditing has been promoted from alpha to beta"） | 2026-12-04 | verified |
| `k8s.psp-removed` | PodSecurityPolicy 已移除（不得再依赖） | ≥v1.25（移除） | `kubectl get psp`（期望 NotFound/无此资源）；`kubectl api-resources --api-group=policy` | 低于 v1.25 → PSP 可能仍被依赖，判定为「旧基线」，不得用于新方案 | <https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.25.md> （PodSecurityPolicy is Removed 专节） | 2026-12-04 | verified |
| `k8s.psa` | Pod Security Admission（内置 PSA，`pod-security.kubernetes.io/*`） | ≥v1.25（Stable） | `kubectl get ns <ns> -o yaml`（检查 pod-security 注解）；`kubectl label ns <ns> pod-security.kubernetes.io/enforce=restricted --dry-run=server` | 不满足 → 回退 PSP/OPA 并登记覆盖缺口 | <https://kubernetes.io/docs/concepts/security/pod-security-admission/> （"Stable since Kubernetes v1.25"） | 2026-12-04 | verified |
| `k8s.seccomp-default` | kubelet `SeccompDefault`（默认 seccomp RuntimeDefault） | alpha v1.22 / beta v1.25（默认开启门控）/ GA v1.27 | `kubectl get --raw /api/v1/nodes/<node>/proxy/configz`（检查 seccompDefault 字段）；`kubectl get pods -o yaml`（检查 seccompProfile） | 不满足 → 在 Pod spec 显式写 `seccompProfile: RuntimeDefault` 作为补偿 | <https://github.com/kubernetes/kubernetes/blob/master/CHANGELOG/CHANGELOG-1.22.md> / CHANGELOG-1.25.md / CHANGELOG-1.27.md （alpha 1.22、beta 1.25、GA 1.27） | 2026-12-04 | verified |
| `k8s.userns` | Pod user namespaces（KEP-127，`UserNamespacesSupport`） | 首次可用 v1.28 / Stable v1.36 | `kubectl version`；`kubectl get --raw /metrics`（检查含 UserNamespacesSupport）；Pod `spec.hostUsers: false` 冒烟 | 不满足 → 回退节点级 userns 隔离并降等级 | <https://kubernetes.io/docs/concepts/workloads/pods/user-namespaces/> （"first available in the v1.28 release"；"Stable since Kubernetes v1.36"） | 2026-12-04 | verified |

### 2.4 网关（组件：envoy / istio）

门槛判定基于「该标签的官方源码/API 中首次出现」：目标 tag 存在且前一个 tag 不存在，即记为该能力的最低版本；已在 changelog 中作为既有 filter 出现的版本作为交叉佐证。

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `envoy.ext-authz` | HTTP ext_authz 外部授权过滤器（gRPC/HTTP 授权） | ≥1.6.0 | `envoy --version`；`envoy --mode validate -c <config>`（配置含 `envoy.filters.http.ext_authz`） | 不满足 → 在应用层做授权并登记旁路风险；核心 PEP 场景 blocked | <https://github.com/envoyproxy/envoy/blob/v1.6.0/source/common/http/filter/ext_authz.cc> （v1.6.0 存在、v1.5.0 无）；文档 <https://www.envoyproxy.io/docs/envoy/latest/configuration/http/http_filters/ext_authz_filter> | 2026-12-04 | verified |
| `envoy.jwt-authn` | JWT authentication filter（JWT 校验/转发） | ≥1.7.0 | `envoy --version`；validate 配置含 `envoy.filters.http.jwt_authn` | 不满足 → 在 ext_authz/应用层校验 JWT 并登记缺口 | <https://github.com/envoyproxy/envoy/blob/v1.7.0/api/envoy/config/filter/http/jwt_authn/v2alpha/config.proto> （v1.7.0 存在、v1.6.0 404；v3 配置自 v1.15.0） | 2026-12-04 | verified |
| `envoy.ext-proc` | ext_proc 外部处理过滤器（可编程请求/响应改写） | ≥1.17.0 | `envoy --version`；validate 配置含 `envoy.filters.http.ext_proc` | 不满足 → 用 ext_authz/Lua 降级并登记「改写能力缺失」 | <https://github.com/envoyproxy/envoy/blob/v1.17.0/api/envoy/extensions/filters/http/ext_proc/v3alpha/ext_proc.proto> （v1.17.0 存在、v1.16.0 404；1.20 起 v3） | 2026-12-04 | verified |
| `envoy.mtls` | mTLS（下游客户端证书校验 + 上游证书认证） | ≥1.0.0（核心 TLS 能力，无独立开关版本） | `envoy --version`；validate 配置 `require_client_certificate: true`；`openssl s_client -connect <host>:<port>` | 不满足 → 单向 TLS 降级并登记身份伪造风险；不可用则 blocked | <https://github.com/envoyproxy/envoy/blob/v1.0.0/source/common/ssl/context_impl.cc> （含 `SSL_CTX_add_client_CA`/`SSL_CTX_set_verify(SSL_VERIFY_PEER)`）；<https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/security/ssl> | 2026-12-04 | verified |
| `istio.version` | Istio 受支持版本线（作为整体版本门槛） | 快照：1.32（当前）/1.31/1.30 受支持；1.29 已 EOL | `istioctl version`；`istioctl x precheck`；对照官网支持矩阵 | 未受支持版本 → blocked（不进入生产基线）；落后一条版本线 → 限时升级并降级评审 | <https://istio.io/latest/docs/releases/supported-releases/> （2026-12-04 快照：1.32 发布 2026-11-09；1.30 EOL 预期 2026-12-16；同页含 Supported Kubernetes Versions 与 Gateway API 版本） | 2026-12-04 | verified |

### 2.5 身份（组件：oidc / jwt / oauth / spiffe / idp）

标准类行只约束「规范版本/兼容性」，不对具体 IdP 写最低产品版本（Keycloak/Dex 迭代快，产品版本≠标准版本）。

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `oidc.discovery` | OpenID Connect Core 1.0 + Discovery（issuer 元数据发现） | OIDC Core 1.0（2014-11 Final） | `curl -s https://<idp>/.well-known/openid-configuration`（检查含 issuer 与 jwks_uri） | 不满足 → 静态配置 issuer/JWKS 并登记轮换风险；核心联邦场景 blocked | <https://openid.net/specs/openid-connect-core-1_0.html> （Final: OpenID Connect Core 1.0 incorporating errata set 2，2014-11） | 2026-12-04 | verified |
| `jwt.rfc7519` | JWT（RFC 7519）令牌格式与校验 | RFC 7519（2015-05） | 解码 `header.payload.signature`；校验 `alg`/`exp`/`aud`；`jq` 解析 claim | 不满足 → 改用不透明令牌 + 内省端点并登记性能/可用性差异 | <https://www.rfc-editor.org/rfc/rfc7519> （Standards Track，May 2015） | 2026-12-04 | verified |
| `oauth.pkce` | OAuth 2.0 PKCE（RFC 7636，公共客户端授权码保护） | RFC 7636（2015-09） | 授权请求含 `code_challenge`/`code_challenge_method=S256`；令牌请求带 `code_verifier` | 不满足 → 禁用公共客户端授权码流并登记风险 | <https://www.rfc-editor.org/rfc/rfc7636> （Standards Track，September 2015） | 2026-12-04 | verified |
| `spiffe.standard` | SPIFFE 身份规范（SVID/Workload API，文档标记 Stable） | Stable（官方规范未给数字版本号） | 检查工作负载是否通过 Workload API 获取 SVID；`spire-agent api fetch x509` | 不满足 → 回退 mTLS 静态证书并降等级 | <https://spiffe.io/docs/latest/spiffe-specs/> （Stability: Stable；规范源 <https://github.com/spiffe/spiffe/tree/main/standards> ） | 2026-12-04 | verified |
| `spire.release` | SPIRE 实现版本线 | ≥1.16.0（2026-12-04 快照，最新稳定线） | `spire-server --version`；`spire-agent healthcheck` | 不支持版本 → blocked；落后 → 限时升级 | <https://github.com/spiffe/spire/releases/tag/v1.16.0> | 2026-12-04 | verified |
| `idp.dex` | Dex 作为 OIDC IdP（仅标准兼容，不写最低版本） | 标准兼容（OIDC / JWT） | `curl -s https://<dex>/.well-known/openid-configuration` | 不满足 → 更换 IdP | <https://github.com/dexidp/dex> （README: uses OpenID Connect；ID Tokens are JSON Web Tokens） | 2026-12-04 | verified |
| `idp.keycloak` | Keycloak 作为 OIDC IdP（仅标准兼容，不写最低版本） | 标准兼容（OIDC 1.0） | `curl -s https://<keycloak>/realms/<realm>/.well-known/openid-configuration` | 不满足 → 更换 IdP | <https://www.keycloak.org/docs/latest/server_admin/index.html> （含 "OpenID Connect v1.0 identity providers"） | 2026-12-04 | verified |

### 2.6 运行时/插件（组件：wasmtime / wasi / mcp）

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `wasmtime.release` | wasmtime 运行时版本线（WASM 插件执行） | ≥51.0.0（2026-12-04 最新；LTS 线为 12 的倍数，当前 48，支持 24 个月） | `wasmtime --version`；`wasmtime run <module.wasm>` 冒烟 | 不支持版本 → blocked；可用 LTS 线并登记升级窗口 | <https://docs.wasmtime.dev/stability-release.html> （每个 12 的倍数版本为 LTS，支持 24 个月；其余版本支持 2 个月）；<https://github.com/bytecodealliance/wasmtime/releases> | 2026-12-04 | verified |
| `wasi.preview1` | WASI Preview 1（`wasi_snapshot_preview1` ABI） | Preview 1 快照（官方仓 `wasi-0.1` tag，2019-12 定稿口径） | `wasmtime run` 运行含 `wasi_snapshot_preview1` import 的模块；`wasm-tools print` 检查 import | 不满足 → 插件 ABI 不可用，blocked；不写「最低 wasmtime 版本」（待核实） | <https://github.com/WebAssembly/WASI/blob/main/README.md> （"WASI started with launching what is now called Preview 1"，链到 `tree/wasi-0.1`） | 2026-12-04 | verified |
| `mcp.protocol` | MCP（Model Context Protocol）规范版本协商 | 当前 2026-07-28；历史 2024-11-05 / 2025-03-26 / 2025-06-18 / 2025-11-25 | `initialize` 握手后检查 `result.protocolVersion`；服务端声明支持的版本列表 | 不匹配 → 按双方共同最高版本协商；无交集则 blocked | <https://modelcontextprotocol.io/specification/versioning> （"The current protocol version is 2026-07-28"）；逐版本页见附录 A | 2026-12-04 | verified |

### 2.7 密码学（组件：tls / crypto）

本组只作为「算法可快速更换」的版本依据：TLS 1.3 / AEAD 是库版本门槛，不把具体套件写死为架构约束。

| 能力 id | 能力 | minVersion | 检查命令 | 降级/阻断 | 上游文档 URL | 核实日期 | 状态 |
|---|---|---|---|---|---|---|---|
| `tls13.rfc8446` | TLS 1.3 协议（RFC 8446） | RFC 8446（2018-08） | `openssl s_client -connect <host>:443 -tls1_3`；`openssl version` | 不满足 → 仅 TLS 1.2 + 强套件降级并登记；核心链路不可用则 blocked | <https://www.rfc-editor.org/rfc/rfc8446> （Standards Track，August 2018） | 2026-12-04 | verified |
| `tls13.aead` | TLS 1.3 强制 AEAD 套件（AES-GCM / ChaCha20-Poly1305） | RFC 8446 §9.1（强制套件集）；AEAD 框架 RFC 5116 | 抓取握手 `openssl s_client -tls1_3` 输出套件；禁用非 AEAD 套件做负例 | 不满足 → 不可上线（明文/非 AEAD 套件不可用于安全链路） | <https://www.rfc-editor.org/rfc/rfc8446#section-9.1> ；<https://www.rfc-editor.org/rfc/rfc5116> | 2026-12-04 | verified |
| `crypto.openssl-tls13` | OpenSSL 支持 TLS 1.3（TLSv1.3 ciphersuites API） | ≥1.1.1 | `openssl version`；`openssl ciphers -tls1_3` | 不满足 → 用 Go/BoringSSL 等替代实现，或阻断 TLS1.3 结论 | <https://github.com/openssl/openssl/blob/OpenSSL_1_1_1/CHANGES> （"Changes between 1.1.0i and 1.1.1 [11 Sep 2018]"，含 TLSv1.3 ciphersuites API 与 early data 重放防护） | 2026-12-04 | verified |
| `crypto.go-tls13` | Go `crypto/tls` 支持 TLS 1.3（opt-in → 默认） | ≥1.12（opt-in）/ ≥1.13（默认启用） | `go version`；`go test` 跑 TLS1.3 客户端/服务端冒烟；检查 `MinVersion: tls.VersionTLS13` | 不满足 → 升级 Go 或改造为 OpenSSL 实现 | <https://go.dev/doc/go1.12> （"Go 1.12 adds opt-in support for TLS 1.3"）；<https://go.dev/doc/go1.13> （"Go 1.13 enables support for TLS 1.3"）；<https://pkg.go.dev/crypto/tls> | 2026-12-04 | verified |

### 2.8 分组小计

| 分组 | 行数 | verified | draft |
|---|---|---|---|
| Linux 内核 (§2.1) | 14 | 12 | 2（`linux.ebpf-stable`、`linux.cgroup-v2`） |
| 容器运行时 (§2.2) | 7 | 7 | 0 |
| Kubernetes (§2.3) | 7 | 7 | 0 |
| 网关 (§2.4) | 5 | 5 | 0 |
| 身份 (§2.5) | 7 | 7 | 0 |
| 运行时/插件 (§2.6) | 3 | 3 | 0 |
| 密码学 (§2.7) | 4 | 4 | 0 |
| **合计** | **47** | **45** | **2** |

## 3. 企业发行版内核水位表

水位 = 发行版 GA 内核版本；「可用性」列是**按 §2 门槛推导的初判**，性质 `draft`（未逐机实测 CONFIG/启动参数/运行时开关），部署前必须跑 §2 对应检查命令。✓=水位满足；✗=水位不足；△=水位满足但需实测门控（CONFIG/默认配置/backport）。

| # | 发行版 | GA 内核（水位） | eBPF | BPF LSM | Landlock | cgroup v2（K8s 口径） | seccomp notify | 来源 | 状态 |
|---|---|---|---|---|---|---|---|---|---|
| D1 | CentOS 7 | 3.10.0-x | ✗ | ✗ | ✗ | ✗ | ✗ | [D1] | verified（水位） |
| D2 | RHEL 8 | 4.18.0-x | ✓ | ✗ | ✗ | △ | ✗ | [D2] | verified（水位） |
| D3 | RHEL 9 | 5.14.0-x | ✓ | △ | △ | ✓ | ✓ | [D2] | verified（水位） |
| D4 | Ubuntu 20.04 LTS | 5.4（GA；HWE 5.8） | ✓ | ✗ | ✗ | △ | ✓ | [D3] | verified（水位） |
| D5 | Ubuntu 22.04 LTS | 5.15（GA；HWE 滚动） | ✓ | △ | △ | ✓ | ✓ | [D4] | verified（水位） |
| D6 | Debian 11 (bullseye) | 5.10 | ✓ | △ | ✗ | ✓ | ✓ | [D5] | verified（水位） |
| D7 | Debian 12 (bookworm) | 6.1 | ✓ | △ | ✓ | ✓ | ✓ | [D5] | verified（水位） |
| D8 | Amazon Linux 2（原始内核线） | 4.14 | ✓ | ✗ | ✗ | ✗ | ✗ | [D6] | verified（水位） |
| D9 | Amazon Linux 2（当前默认内核线） | 5.10 | ✓ | △ | ✗ | △ | ✓ | [D6] | verified（水位） |
| D10 | Amazon Linux 2023 | 6.1 | ✓ | △ | ✓ | ✓ | ✓ | [D7] | verified（水位） |

来源（footnote）：

- [D1] CentOS 7 内核版本（3.10.0-123/229/327/514/693 等）：<https://en.wikipedia.org/wiki/CentOS> （维基，任务允许来源）。
- [D2] RHEL 8 = 4.18.0-x、RHEL 9 = 5.14.0-x、RHEL 7 = 3.10.0-x：Red Hat 官方 KB <https://access.redhat.com/articles/3078> 。
- [D3] Ubuntu 20.04 基于 5.4 内核（HWE 5.8）：<https://documentation.ubuntu.com/release-notes/20.04/> 。
- [D4] Ubuntu 22.04 5.15（Server 默认非滚动 LTS 内核）：<https://documentation.ubuntu.com/release-notes/22.04/> 。
- [D5] Debian 11 = 5.10 系列、Debian 12 = 6.1 系列：<https://www.debian.org/releases/bookworm/amd64/release-notes/ch-whats-new.en.html> 的「Version in 11 (bullseye)/Version in 12 (bookworm)」对比表。
- [D6] Amazon Linux 2「originally shipped with a 4.14 kernel, with version 5.10 as the current default」：<https://docs.aws.amazon.com/linux/al2/ug/kernel.html> 。
- [D7] Amazon Linux 2023 提供 6.1 内核：<https://docs.aws.amazon.com/linux/al2023/ug/performance-optimizations.html> 。

推导备注（对应 △/✗，部署前必须实测）：

- RHEL 8（4.18）：cgroup v2 需 RHEL 8.2+ 且启用 unified 层级，K8s 口径要求 kernel ≥5.8，故 K8s 场景判不可用；BPF LSM/Landlock/seccomp notify 上游门槛分别 5.7/5.13/5.0，水位不足（是否 backport 需逐版本核实，默认判不可用）。
- RHEL 9（5.14）：BPF LSM/Landlock 水位满足，但需确认 `CONFIG_BPF_LSM=y`、`lsm=...,bpf,landlock,...` 以及 `CONFIG_SECURITY_LANDLOCK=y`；cgroup v2 默认 unified。
- Ubuntu 20.04（5.4）：cgroup v2 可启用但默认混合层级，K8s 口径（kernel ≥5.8）不满足；BPF LSM（5.7）与 Landlock（5.13）水位不足。
- Ubuntu 22.04（5.15）：Landlock 水位满足（ABI v1，网络控制需 6.7，见 `linux.landlock-net`）、BPF LSM 需确认内核配置与 LSM 顺序。
- Debian 11（5.10）：BPF LSM 水位满足（≥5.7）但需确认 Debian 内核是否启用；Landlock 5.13 未达；cgroup v2 默认 unified。
- Debian 12（6.1）/ AL2023（6.1）：Landlock ABI v3 可用，网络控制（ABI v4 / 6.7）不可用；BPF LSM 需确认配置。
- Amazon Linux 2：4.14 线 cgroup v2/BPF LSM/Landlock/seccomp notify 均不可用；5.10 线需逐项实测，且无 Landlock（<5.13）。
- 所有发行版的 eBPF 判定仅指「bpf(2) 基础加载能力」；生产「稳定层」口径 `linux.ebpf-stable` 仍为 draft。

## 4. 使用方式

### 4.1 `Compat.lean` 字段映射（SPEC §8）

```lean
-- packs/<adapter>/<Pkg>/Compat.lean（结构以 packs/SPEC.md §8 为准）
structure Capability where
  id         : String        -- ← 本表「能力 id」，如 "linux.bpf-lsm"
  component  : String        -- ← 本表「组件」，如 "linux" / "envoy"
  minVersion : String        -- ← 本表「minVersion」，保留原文版本串（如 "5.7" / "1.7.0" / "v1.25" / "2026-07-28"）
  check      : String        -- ← 本表「检查命令」，只读、可执行
  fallback   : Option String -- ← 本表「降级/阻断」中的降级条目或替代能力 id；none 表示无降级
  blocked    : Bool          -- ← 是否「无降级即阻断」（核心机制为 true）

-- Entry.requires := ["linux.bpf-lsm", ...] 只能引用 status = verified 的行
```

映射规则：

1. `id` 每增加一个，必须在 §2 新增一行并在适配器 README 选型表中出现；
2. `minVersion` 只允许填 verified 行的版本串；draft 行的能力不得进入 `requires`（SPEC §8 对 draft 引用限制）；
3. `check` 建议整段复制本表命令，适配器实现应把命令 stdout 落盘为证据（P4 引用记录）；
4. `fallback` 必须指向本表已存在的 id 或明确的「降级实现条目」；`blocked := true` 的行不允许用 `fallback` 绕过。

### 4.2 门槛判定流程（适配器/场景通用）

1. **采集环境**：按 `check` 采集真实版本/配置输出（节点 `uname -r`、集群 `kubectl version`、网关 `envoy --version`、IdP discovery、MCP 握手等）；
2. **定位行**：只取 `status = verified` 的行；draft/stale 行直接不参与判定；
3. **比较**：按 §1.5 的版本比较规则比 `minVersion`；
4. **门控复核**：版本满足后仍须确认特性门控（CONFIG/启动参数/feature gate/服务端开关）；
5. **判定**：三项全过 → 能力可用；任一不过 → 视为门槛不满足；
6. **处置**：按 §4.3 降级或阻断，并把「版本 + 判定 + 缺口」写入 P4 引用记录（§4.4）。

### 4.3 降级/阻断语义

| 情形 | 判定 | 对方案结论的处理 |
|---|---|---|
| 门槛满足，门控开启 | 能力可用 | 可引用对应条目，按原证据等级出结论 |
| 门槛不满足，但表中有 `fallback` 且降级实现已证 | 降级可用 | 必须同时给出「降级后覆盖缺口」，结论等级按 R5 下调，假设账本登记 owner/证据/有效期 |
| 门槛不满足，且 `blocked := true`（核心强制机制） | 条目不可用（no-go） | 不得引用该条目；方案结论不得出现「已证明」 |
| 门槛不满足，非核心能力 | 环境不适用 | 条目在目标环境不适用；场景须改用其它已验证条目或缩小结论范围 |
| 版本满足但门控关闭（CONFIG/feature gate off） | 等同门槛不满足 | 以检查命令输出为证据，不得以「版本够」放行 |
| 仅有 draft 行可用 | 无法判定 | 记为「待核实」残余风险；不得引用为证据；不得以 draft 抬高证据等级 |

「降级」不是静默替换：场景的覆盖性论证必须重新做，反例尝试记录必须覆盖降级实现（R6/R10）。

### 4.4 P4 引用记录要求

引用适配器条目时，P4 记录必须含：

- 环境版本：各组件实际版本串（完整包版本，如 `5.15.0-119-generic`、`runc 1.1.12-0ubuntu1`）；
- 能力判定：逐能力 `id → 可用/降级/阻断`，以及依据的矩阵行状态（verified/draft）；
- 门控证据：关键 `check` 命令输出（至少内核版本、`/sys/kernel/security/lsm`、cgroup 类型、feature gate）；
- 降级记录：使用的 fallback id、覆盖缺口、结论等级调整；
- 复核时间：本次判定日期，与矩阵 12 个月复核周期对齐。

### 4.5 复核周期与过期处理

- 周期：**12 个月**（下一次复核截止：2027-12-04）；上游大版本发布、MCP 新规范版本、发行版 EOL 时提前复核；
- 过期判定：行「核实日期」早于截止日或上游已发布破坏性变更未确认 → 状态改 `stale`；
- 过期处理：`stale` 行按 `draft` 处理（禁止引用），发布版适配器必须移除或改引替代行；
- 复核产出：更新「核实日期」、必要时调整 `minVersion`/`fallback`，并在提交说明中记录差异与原因。

### 4.6 新增一行（模板）

复制以下两段：表格行 + 字段说明（两段必须同时补齐）。

```markdown
| `component.capability` | <一句话能力描述> | ≥X.Y（版本方案） | `<只读检查命令>` | <降级 id 或「无降级 → blocked」> | <官方文档/源码 tag URL> | YYYY-MM-DD | draft |
```

```yaml
id: component.capability      # §5.1 命名规范，一经发布不改名
component: component          # linux | runtime.runc | kubernetes | envoy | istio | oidc | ...
capability: <机制描述>
minVersion: "<X.Y>"
versionScheme: kernel-major-minor | semver | k8s-minor | spec-release | date
check: "<只读可执行命令>"
fallback: <替代能力 id | none>
blocked: <true | false>
upstreamUrl: <https URL（官方一手）>
lastVerified: <YYYY-MM-DD>
status: draft                 # 新增行必须先从 draft 起步，核实后再改 verified
notes: <待核实项/门控条件/backport 说明>
```

新增行规则：

1. 先落 `draft`，按 §1.6 方法取得官方明文/源码存在性证据后再改 `verified`；
2. 必须同时更新 §2.8 分组小计与 §0 统计；
3. 如替代/废弃旧行，保留旧行并标 `stale`，不得删除（防止历史场景引用悬空）。

## 5. 与 packs 的衔接

### 5.1 能力 id 命名规范

- 形态：`<component>.<capability>`，全小写，`kebab-case`；组件前缀固定枚举（§2–§6 基础线）：`linux.` / `runtime.<runtime>.` / `k8s.` / `envoy.` / `istio.` / `oidc.` / `jwt.` / `oauth.` / `spiffe.` / `spire.` / `idp.` / `wasmtime.` / `wasi.` / `mcp.` / `tls13.` / `crypto.`；
- 解析差异线前缀（§13，2026-12-04 归并）：`uri.` / `http.` / `whatwg.` / `nginx.` / `servlet.` / `tomcat.` / `spring-framework.` / `spring-boot.` / `spring-security.` / `pep3333.` / `wsgi.` / `django.` / `werkzeug.` / `flask.` / `asgi.` / `starlette.` / `fastapi.` / `go.` / `express.` / `node.` / `httpd.` / `haproxy.` / `owasp.`；与 §13 各行的 `id` 逐字一致，不得另创别名；
- 语义：id 表达「机制」而不是「产品功能名」（`linux.bpf-lsm`、`envoy.ext-authz`、`mcp.protocol`）；
- 稳定性：一经适配器引用不得改名；需要改名时新增 id、旧 id 标 `stale` 并保留一行；
- `modelChecked` 条目只能 `requires` verified id；draft id 只允许出现在 README 的「待核实」清单。

### 5.2 wave1 适配器引用建议（能力 id 矩阵）

| wave1 适配器 | 建议引用能力 id | 用途 / 说明 |
|---|---|---|
| `adapter-container` | `linux.ebpf`、`linux.seccomp-filter`、`linux.seccomp-notify`、`linux.userns`、`linux.cgroup-v2`、`linux.landlock`（可选）、`runtime.runc-rootless`、`runtime.runc-seccomp-notify`、`runtime.crun-seccomp-notify`、`runtime.crun-cgroup-v2`、`runtime.containerd-cgroup-v2`、`runtime.docker-rootless`、`runtime.docker-cgroup-v2` | 容器隔离/最小权限/rootless 选型；`linux.cgroup-v2` 为 draft，不得直接引用，改用 K8s 侧的 cgroup 判定行（`runtime.containerd-cgroup-v2` + `linux` 实机 check） |
| `adapter-k8s` | `k8s.networkpolicy`、`k8s.rbac`、`k8s.audit`、`k8s.psa`、`k8s.psp-removed`、`k8s.seccomp-default`、`k8s.userns`、`linux.seccomp-notify`、`linux.cgroup-v2`（仅作复核提示，draft） | 集群侧策略/隔离/审计；PSP 行用于拒绝旧基线；seccomp-userns 行用于工作负载强隔离 |
| `adapter-gateway` | `envoy.ext-authz`、`envoy.jwt-authn`、`envoy.ext-proc`、`envoy.mtls`、`istio.version`、`tls13.rfc8446`、`tls13.aead` | 网关 PEP/PDP、JWT 校验、请求改写、mTLS 与 TLS1.3 算法敏捷性 |
| `adapter-identity` | `oidc.discovery`、`jwt.rfc7519`、`oauth.pkce`、`spiffe.standard`、`spire.release`、`idp.dex`、`idp.keycloak`、`tls13.rfc8446`、`tls13.aead`、`crypto.openssl-tls13`、`crypto.go-tls13` | 联邦登录、令牌校验、工作负载身份、算法可替换性；要求至少两种算法配置各证一次（计划 §4.6.5） |
| `adapter-agentplugin` | `mcp.protocol`、`wasi.preview1`、`wasmtime.release`、`linux.seccomp-filter`（宿主侧）、`envoy.ext-authz`（如经网关） | 插件协议版本协商、WASM 沙箱、宿主侧最低隔离能力；`mcp.protocol` 需在 README 声明支持的规范版本集合 |

引用约束（与 SPEC §8/§12 一致）：

1. 适配器 `Compat.lean` 的 `capabilities` 列表只收录本表 verified 行（可裁剪，不新增未登记能力）；
2. 适配器 README「选型判断表」列：公司基建版本 → 命中本表行 → 能力可用性（可用/降级/阻断）→ 可引用的条目 → 降级缺口；
3. 矩阵行状态变更（尤其 `verified → stale`/版本上移）时，适配器与场景必须同步复核；发布包不得引用 `draft`/`stale` 行；
4. 版本门槛不满足时的处置写进 README 的「降级说明」，与 §4.3 一致，不允许只写「建议升级」而无判定语义。

## 6. 关键不确定项与计划偏差清单

| # | 项 | 现状 | 处理建议 |
|---|---|---|---|
| U1 | eBPF「4.4 稳定」层 | 计划 §4.6.2 给「3.18 基本 / 4.4 稳定」，但 man-pages/kernel docs 无「4.4 起稳定」明文 → `linux.ebpf-stable` = **draft** | 查 kernel.org 官方文档/Brendan Gregg 官方材料或按实际加载冒烟结果另行裁定；不得引用该行 |
| U2 | cgroup v2 主线上线版本（计划写 4.15） | `docs.kernel.org/admin-guide/cgroup-v2.html` 与 v4.14/v4.15 的 `Documentation/cgroup-v2.txt` 均无「4.15 起可用/稳定」明文 → `linux.cgroup-v2` = **draft**；K8s 部署口径 5.8（verified，`kubernetes.io`） | 用 K8s 口径 5.8 作为部署门槛；主线上线版本另找官方 changelog（如 Linux 4.15 merge commit）核实后再升级 |
| U3 | BPF LSM 版本（计划写 5.8） | 上游证据为 **5.7**（`security/bpf/hooks.c` 首见于 v5.7，v5.6 404；首个提交 2020-03-30 随 5.7 合入） | 矩阵按 5.7 记 verified；适配器如需保守可用 5.8（但要注明「保守口径，非上游明文」） |
| U4 | K8s `SeccompDefault`（任务书写 1.19/1.22 待核实） | 实际情况：alpha v1.22、beta v1.25（默认开启门控）、GA v1.27（changelog 明文） | 按 alpha 1.22 / beta 1.25 / GA 1.27 引用；不再使用 1.19 口径 |
| U5 | K8s Pod user namespaces（计划写 1.30 beta） | 官方文档：**首次可用 v1.28、Stable v1.36**（`kubernetes.io`） | 以 k8s.io 为准；1.30 不是 beta 门槛 |
| U6 | Envoy JWT filter 版本（计划草案写 ≥1.17） | 官方 tag 证据：jwt_authn proto 首见于 **v1.7.0**（v1.6.0 404），1.17 是 ext_proc 的门槛 | 适配器按 1.7.0；1.17 的口径仅适用于 `envoy.ext-proc` |
| U7 | Envoy mTLS 的「最低版本」 | mTLS 是 Envoy 核心 TLS 能力，无独立 filter 版本门槛；首个 tag v1.0.0 已含客户端证书校验 | 记 1.0.0（核心能力口径）；实际门槛由 `require_client_certificate` 配置校验与证书链检查承担 |
| U8 | 容器运行时 seccomp notify 的发行版 backport | runc/crun 版本门槛 verified，但 RHEL 8 等旧内核是否 backport 5.0 能力未逐版本核实 | 部署时以 runc 冒烟 + `linux` 实机 check 为准；矩阵不升级该结论 |
| U9 | wasmtime 支持 WASI preview1 的首个版本 | `wasi.preview1` 行只锁 ABI 快照（verified），wasmtime 侧最低版本未核实 | 需要时补查 wasmtime CHANGELOG/release notes；当前按 wasmtime 版本线 + 模块 import 冒烟判定 |
| U10 | SPIFFE 规范的「版本号」 | 官方规范只标 Stability: Stable，无 `1.0` 之类的数字版本 | 不编造版本号；按 Stable + 规范仓 commit/日期记录 |
| U11 | Istio / wasmtime / SPIRE / MCP 的「当前版本线」 | 均为 2026-12-04 快照，随时会变（Istio 1.30 即将 EOL、MCP 版本滚动） | 12 个月内复核；适配器只声明「按矩阵快照 + 复核日期」而非永久有效 |
| U12 | 发行版可用性列的 △ 门控 | RHEL 9 / Ubuntu 22.04 / Debian 11-12 / AL2023 的 BPF LSM、Landlock 是否 `=y` 未逐机实测 | 部署前跑对应 `check` 命令并留档；矩阵只给初判，不作为最终证据 |

## 13. URI/HTTP 解析与规范化（parser differential）

> 适用线：nginx 反向代理 + Java / Python / Go 后端（Servlet、Spring、Django、Flask/Werkzeug、Starlette/FastAPI、Go `net/http`）。
> 定位：本章**不**证明任何「版本安全」，只登记「解析/规范化差异」的规范条款、上游行为与可执行探测方式，作为部署前提与残余风险来源。实现层解析器漏洞不在定理包结论范围（见 [theorem-pack-correctness.md](theorem-pack-correctness.md) §8.1）。
> 表格式：本章使用 9 列 `id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt`；`evidence` 列摘录上游明文（英文原文或其中文要点），`status` 语义沿用 §1.3。**本章 39 行已并入 §0 统计摘要与 §5.1 前缀枚举（2026-12-04 归并）**；§2 能力门槛表与附录 A/B 未改写。
> 能力 id：本章引入新的组件前缀（`uri.` / `http.` / `whatwg.` / `nginx.` / `servlet.` / `tomcat.` / `spring-framework.` / `spring-boot.` / `spring-security.` / `pep3333.` / `wsgi.` / `django.` / `werkzeug.` / `flask.` / `asgi.` / `starlette.` / `fastapi.` / `go.` / `express.` / `node.` / `httpd.` / `haproxy.` / `owasp.`），**已并入 §5.1 前缀枚举（2026-12-04）**；本章不重写 §5.1 既有条目。

### 13.1 规范基线（无数字版本，用规范号 / 发布年月）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `uri.rfc3986` | URI 通用语法与规范化：percent-encoding、dot-segment 移除、scheme/authority/path 语义 | `spec.rfc3986` | STD 66 / RFC 3986（2005-01） | 文档/配置审查（规范条款，无运行时探测） | §2.1 Percent-Encoding；§5.2.4 Remove Dot Segments；§6.2.2.2 Percent-Encoding Normalization；§6.2.2.3 Path Segment Normalization。原文可下载 txt 逐条比对 | verified | <https://www.rfc-editor.org/rfc/rfc3986> | 2026-12-04 |
| `http.rfc9110` | HTTP 语义：request target 的组成与 authority 判定 | `spec.rfc9110` | STD 97 / RFC 9110（2022-06） | 文档/配置审查 | §7.1 "Determining the Target Resource"：request target 由消息控制数据中解析出的 target URI 分量与 Host 构成，服务器按协议版本重建 target URI；§7.2 "Host and :authority" | verified | <https://www.rfc-editor.org/rfc/rfc9110> | 2026-12-04 |
| `http.rfc9112` | HTTP/1.1 消息语法与消息体定界：origin-form / absolute-form、Transfer-Encoding 与 Content-Length 帧 | `spec.rfc9112` | STD 99 / RFC 9112（2022-06） | 文档审查 + 网关/后端实测（TE/CL 冲突与拆包探测见 §13.7） | §3.2.1 origin-form、§3.2.2 absolute-form；§6.3：同时收到 TE 与 CL 时 TE 覆盖 CL，此类消息可能表示 request smuggling 或 response splitting，应作为错误处理；中间件转发前 MUST 移除 CL 并按 TE 处理 | verified | <https://www.rfc-editor.org/rfc/rfc9112> | 2026-12-04 |
| `whatwg.url` | 浏览器侧 URL 解析与序列化（WHATWG Living Standard） | `spec.whatwg-url` | Living Standard（2026-12-04 快照；无数字版本，按快照日期记录） | 文档审查 + `node -p "new URL('/a%2Fb','http://x/').pathname"` 对照 | §1.2 Parsers、§1.3 Percent-encoded bytes、§4.4 URL parsing、§4.5 URL serializing、§4.6 URL equivalence | verified | <https://url.spec.whatwg.org/> | 2026-12-04 |
| `whatwg.url-diff-rfc3986` | WHATWG URL 与 RFC 3986 的解析/序列化差异（编辑注记，不构成版本门槛） | `spec.whatwg-url` | 对照注记（无版本） | 文档/配置审查：以「规范化后的 path/query 是否一致」比对代理与后端 | 编辑注记：WHATWG 定义浏览器侧解析/序列化与 URL 等价判定，RFC 3986 定义通用语法与可选规范化步骤；两者对 percent-encoding 大小写、dot-segment、空段、编码斜杠的处理不保证逐条一致。**本次未逐条对照两份文档，属推断** | draft | <https://url.spec.whatwg.org/> ; <https://www.rfc-editor.org/rfc/rfc3986> | 2026-12-04 |

交叉引用（不新增行）：token 解析相关差异沿用 §2.5 既有 `jwt.rfc7519` 行（verified）；RFC 8725（JWT BCP，2020-05）仅作为 §13.7 检查清单的参考文档，不在本章登记门槛行。

### 13.2 nginx（反向代理层）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `nginx.uri-normalization` | location 匹配前对请求 URI 的规范化顺序：%XX 解码 → 解析 "." / ".." → 相邻斜杠压缩 | `nginx` | 行为项，无版本门槛（按配置/部署检查） | `nginx -v`；`nginx -T` 中检索 `location` 与 `merge_slashes` | location 指令原文："The matching is performed against a normalized URI, after decoding the text encoded in the “%XX” form, resolving references to relative path components “.” and “..”, and possible compression of two or more adjacent slashes into a single slash." | verified | <https://nginx.org/en/docs/http/ngx_http_core_module.html#location> | 2026-12-04 |
| `nginx.merge-slashes` | 相邻斜杠合并（默认 on；关闭会破坏前缀/正则 location 匹配） | `nginx` | 默认 `on`；行为/配置项，无版本门槛 | `nginx -v`；`nginx -T` 检索 `merge_slashes`（未出现即取默认 on） | 官方原文："Syntax: merge_slashes on / off; Default: merge_slashes on; Context: http, server. Enables or disables compression of two or more adjacent slashes in a URI into a single slash."；"compression is essential for the correct matching of prefix string and regular expression locations"；"for security considerations, it is better to avoid turning the compression off" | verified | <https://nginx.org/en/docs/http/ngx_http_core_module.html#merge_slashes> | 2026-12-04 |
| `nginx.proxy-pass-uri` | proxy_pass 带 URI 时替换 location 匹配前缀；不带 URI 时按原请求形式或完整规范化 URI 传递 | `nginx` | 行为项；「不带 URI 时传完整规范化 URI」语义自 1.1.12 起明确（更早版本可能传原始 URI） | `nginx -v`；`nginx -T` 检索 `proxy_pass`，确认是否含路径部分、是否用于正则/命名 location | proxy_pass 原文：带 URI 时 "the part of a normalized request URI matching the location is replaced by a URI specified in the directive"；不带 URI 时 "the request URI is passed to the server in the same form as sent by a client ... or the full normalized request URI is passed when processing the changed URI"；"Before version 1.1.12, if proxy_pass is specified without a URI, the original request URI might be passed instead of the changed URI in some cases."；正则/命名 location 须不带 URI；含变量（如 `$request_uri`）时 URI "passed to the server as is" | verified | <https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_pass> | 2026-12-04 |
| `nginx.uri-vs-request-uri` | `$uri` 为规范化后的当前 URI（可被 internal redirect/index 改变）；`$request_uri` 为原始完整请求 URI（含参数） | `nginx` | 行为项，无版本门槛 | 日志对照：`log_format` 同时记录 `$uri` 与 `$request_uri`，用 `curl` 分别请求 `//a/../b`、`/a%2Fb`、`/a` 后比对 | 变量原文：`$uri` "current URI in request, normalized. The value of $uri may change during request processing, e.g. when doing internal redirects, or when using index files."；`$request_uri` "full original request URI (with arguments)" | verified | <https://nginx.org/en/docs/http/ngx_http_core_module.html#variables> | 2026-12-04 |

补注（nginx 配置层易错点，均为上表已核实行为的组合推断，不单列 id）：`proxy_pass` 指向正则 location 且带 URI 时配置直接不生效；关闭 `merge_slashes` 与后端/框架的斜杠策略必须成对评估；`$request_uri` 用于审计留痕，`$uri` 用于路由判断，两者不可混用。

### 13.3 Java 生态（Servlet / Tomcat / Spring）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `servlet.path-processing` | Servlet 容器 URL 路径规范化：去掉 path parameters、逐段 %nn 解码、删空段、dot-segment、拒绝 suspicious 序列 | `servlet` | Jakarta Servlet 6.1 规范文本（2024-03-28 版）；实现如 Tomcat 10.1+、Jetty 12+ | 规范审查 + 容器实测：`curl -sD- 'http://host/app/foo;jsessionid=1/bar'`、`/foo//bar`、`/foo/%2e%2e/bar`、`/foo%2Fbar` 观察状态码与命中映射 | 规范 §3.5.2 步骤：Discard fragment → Separation of path and query → Split path into segments → Remove path parameters（分号后为 path parameters）→ Decode（%nn 逐段解码为 UTF-8）→ Remove Empty Segments → Remove dot-segments → Concatenate → Rejecting Suspicious Sequences（400）；§3.5.3 示例：`/foo/bar;jsessionid=1234` → `/foo/bar`、`/foo%2Fbar` → 400、`/foo//bar` → `/foo/bar`；规范自述其 dot-segment 处理 "differs from RFC3986 in that segments with parameters may be treated as dot segments" | verified | <https://jakarta.ee/specifications/servlet/6.1/jakarta-servlet-spec-6.1.html> | 2026-12-04 |
| `servlet.request-uri-parts` | `getRequestURI` / `getServletPath` / `getPathInfo` 语义：requestURI = contextPath + servletPath + pathInfo | `servlet` | 同上（Servlet 6.1 文本 §3.6） | 文档审查；应用内打印三个 API 值，并与 `curl` 发送的原始路径对照 | §3.6 原文："requestURI = contextPath + servletPath + pathInfo"（"except for URL encoding differences between the request URI and the path parts"）；servletPath 以 "/" 开头，`/*` 或空串映射时为空串；pathInfo 为 null 或以 "/" 开头 | verified | <https://jakarta.ee/specifications/servlet/6.1/jakarta-servlet-spec-6.1.html> | 2026-12-04 |
| `tomcat.path-params` | Tomcat 对分号 path parameters（`;jsessionid` 等）的剥离与 URL rewriting 会话跟踪 | `tomcat` | 行为项；规范强制剥离（见 `servlet.path-processing`）；Tomcat 配置文档未单列版本门槛 | `cat $CATALINA_HOME/conf/context.xml` 检索 `cookies`；`curl -sD- 'http://host/app/x;jsessionid=abc'` 观察是否命中 `/app/x` | Tomcat 10.1 `context.html` 仅核到 `cookies` 属性（"rely only on URL rewriting by the application"）；**Tomcat 文档未找到字面 ";jsessionid" 行为与版本明文**，规范侧见 `servlet.path-processing` | draft | <https://tomcat.apache.org/tomcat-10.1-doc/config/context.html> | 2026-12-04 |
| `tomcat.encoded-solidus` | 请求路径中 `%2f` 的处理策略（reject 默认 / decode / passthrough） | `tomcat` | 10.1 文档快照；行为/配置项，无版本门槛（引入版本未标注） | `$CATALINA_HOME/bin/version.sh`；`nginx -T` 不适用，改在 Connector/Context 配置检索 `encodedSolidusHandling` | 官方原文：reject → 400；decode → `%2f` 随其他 %nn 一起解码为 `/`；passthrough → 保持 `%2f`，由应用负责继续解码；"If not specified the default value is reject."；`relaxedPathChars` / `relaxedQueryChars` 默认不放行额外字符 | verified | <https://tomcat.apache.org/tomcat-10.1-doc/config/http.html> | 2026-12-04 |
| `spring.pathpattern` | `PathPattern` / `PathPatternParser` 的引入版本（Spring 6 线常用匹配器，MVC 默认切换见 `spring-boot.pathmatch-default`） | `spring-framework` | Spring Framework 5.0（两者 javadoc 均标 "Since: 5.0"） | `java -version`；构建依赖核对 spring-webmvc 版本 ≥5.0 | javadoc 7.1.x：PathPattern "Since: 5.0"、PathPatternParser "Since: 5.0"（含 `defaultInstance`）；AntPathMatcher "Since: 16.07.2003"，本节查阅的 javadoc 未见 Deprecated 标记 | verified | <https://docs.spring.io/spring-framework/docs/7.1.x/javadoc-api/org/springframework/web/util/pattern/PathPattern.html> | 2026-12-04 |
| `spring-boot.pathmatch-default` | Spring Boot 2.6 起 MVC 默认策略由 AntPathMatcher 切换为 PathPatternParser | `spring-boot` | Spring Boot ≥2.6 | `java -version`；配置/依赖审查：检索 `spring.mvc.pathmatch.matching-strategy`；对 `/hello` 与 `hello` 做鉴权/路由回归 | Boot 2.6 Release Notes 原文：默认策略 "has changed from AntPathMatcher to PathPatternParser"；`spring.mvc.servlet.path` 与 PathPatternParser 不兼容；`mvcMatchers("hello")` 需改为 `mvcMatchers("/hello")`（前导斜杠）；可回退 `ant-path-matcher` | verified | <https://github.com/spring-projects/spring-boot/wiki/Spring-Boot-2.6-Release-Notes#pathpattern-based-path-matching-strategy-for-spring-mvc> | 2026-12-04 |
| `spring-security.cve-2023-34034` | WebFlux 下 `**` 模式在 Spring Security 与 Spring WebFlux 间匹配不一致可致鉴权绕过（修复版本门槛） | `spring-security` | 修复线：6.1.2 / 6.0.5 / 5.8.5 / 5.7.10 / 5.6.12，并需 Spring Framework 6.0.11+ / 5.3.29+ / 5.2.25+ | 构建依赖核对 spring-security-web、spring-security-config 版本（如 `./mvnw dependency:list` 检索） | 官方 advisory：受影响 6.1.0–6.1.1、6.0.0–6.0.4、5.8.0–5.8.4、5.7.0–5.7.9、5.6.0–5.6.11；"creates a mismatch in pattern matching between Spring Security and Spring WebFlux, and the potential for a security bypass" | verified | <https://spring.io/security/cve-2023-34034> | 2026-12-04 |
| `spring-security.pathpattern-matcher` | `PathPatternRequestMatcher`（Security 侧与 MVC PathPattern 对齐的请求匹配器） | `spring-security` | Spring Security ≥6.5（javadoc "Since: 6.5"） | 依赖核对 spring-security-web ≥6.5；配置审查检索 `PathPatternRequestMatcher` 与 `basePath` | javadoc 6.5.7 类注释：以 PathPattern 匹配 HttpServletRequest，path 相对 context path（不含 context path）；相关 HandlerMapping 必须使用 `PathPatternParser.defaultInstance`；"Since: 6.5" | verified | <https://docs.spring.io/spring-security/site/docs/6.5.x/api/org/springframework/security/web/servlet/util/matcher/PathPatternRequestMatcher.html> | 2026-12-04 |

补注：Spring Security 6 的 `mvcMatchers`/`antMatchers` 与 PathPattern 的兼容性、以及 `authorizeHttpRequests` 的 matcher 选择，属应用配置审查项；本章只登记可核实的上游门槛与 CVE 修复线，不声称「升级即安全」。

### 13.4 Python 生态（WSGI / ASGI / Django / Flask / Werkzeug / Starlette）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `pep3333.path-info` | WSGI `SCRIPT_NAME` / `PATH_INFO` 的定义与分隔语义 | `pep3333` | PEP 3333（Python Web Server Gateway Interface v1.0.1，Final） | 文档审查；`python3 -c 'import wsgiref.simple_server'` 确认 WSGI 参考实现可用 | environ 定义：SCRIPT_NAME "The initial portion of the request URL's “path” that corresponds to the application object"（可为空串）；PATH_INFO "The remainder ... may be an empty string, if the request URL targets the application root and does not have a trailing slash."；URL 重建代码对 SCRIPT_NAME / PATH_INFO 调用 `quote()`，并注明重建 URL "may not be precisely the same URI as requested by the client. Server rewrite rules ... may have modified ... to place it in a canonical form." | verified | <https://peps.python.org/pep-3333/> | 2026-12-04 |
| `wsgi.path-decoding` | WSGI 下 `PATH_INFO` 为已解码（percent-encoded）字符串的推测语义 | `wsgi` | 无版本门槛（PEP 3333 未明文规定解码时机） | 实测：启动最小 WSGI 应用，请求 `/a%2Fb`、`/a%252fb`，打印 `environ['PATH_INFO']` 与 `QUERY_STRING` | **PEP 3333 全文未出现 "decoded" 字样（本次检索 0 命中）**；「已解码」是依据 URL 重建用 `quote()` 的推断；不同 WSGI 服务器（gunicorn/uWSGI/wsgiref）解码时机与 `%2F` 保留策略未逐一核实 | draft | <https://peps.python.org/pep-3333/> | 2026-12-04 |
| `django.append-slash` | `APPEND_SLASH`：URLconf 不匹配且无尾斜杠时 301/308 重定向到带斜杠 URL | `django` | 文档未给引入版本（行为/配置项，无版本门槛；Django 6.1 文档快照） | `python3 -c 'import django;print(django.get_version())'`；配置审查 `APPEND_SLASH`、`CommonMiddleware` | 官方原文："Default: True. When set to True, if the request URL does not match any of the patterns in the URLconf and it doesn't end in a slash, an HTTP redirect is issued to the same URL with a slash appended. Note that the redirect may cause any data submitted in a POST request to be lost."；仅安装 CommonMiddleware 时生效 | verified | <https://docs.djangoproject.com/en/stable/ref/settings/#append-slash> | 2026-12-04 |
| `django.path-normalization` | Django URLconf 的匹配对象（path_info）与内置 path converter 的分隔语义 | `django` | 文档未给引入版本（行为项；Django 6.1 文档快照） | `python3 -c 'import django;print(django.get_version())'`；URLconf 审查：`str` vs `path` converter 使用位置 | URLconf "searches against the requested URL, as a normal Python string. This does not include GET or POST parameters, or the domain name."，且 "matching against path_info"；converter：`str` 匹配非空且不含 `/` 的段（默认），`path` 可含 `/` | verified | <https://docs.djangoproject.com/en/stable/topics/http/urls/> | 2026-12-04 |
| `django.encoded-slash` | Django 对编码斜杠（`%2F`）与重复斜杠的匹配/重定向行为 | `django` | 未核实（官方文档未给条款） | 实测：Django 应用请求 `/a%2Fb`、`//a//b`、`/a/./b`，观察 404/重定向/命中 | 本次核对的 settings 与 URL dispatcher 文档均无 `%2F` 解码或重复斜杠规范化条款；行为取决于前置 WSGI/ASGI 服务器与 `APPEND_SLASH` | draft | <https://docs.djangoproject.com/en/stable/topics/http/urls/> | 2026-12-04 |
| `werkzeug.merge-slashes` | Werkzeug Map/Rule 的 `merge_slashes`（默认启用，合并非变量部分的连续斜杠） | `werkzeug` | Werkzeug ≥1.0（参考文档 "Added in version 1.0: Added merge_slashes."） | `python3 -c 'import werkzeug;print(werkzeug.__version__)'`；实测 `/a//b` 是否 308 重定向到 `/a/b` | 官方原文："Many HTTP servers merge consecutive slashes into one when receiving requests. If merge_slashes is enabled (the default), rules will merge slashes in non-variable parts when matching and building. Visiting a URL with consecutive slashes will redirect to the URL with slashes merged."；`Map(..., merge_slashes=True)` 为默认参数 | verified | <https://werkzeug.palletsprojects.com/en/stable/routing/> | 2026-12-04 |
| `werkzeug.strict-slashes` | Werkzeug `strict_slashes`（默认启用；branch 规则缺尾斜杠时重定向） | `werkzeug` | 文档未给引入版本（长期行为项） | 同上；实测 `/projects` 是否重定向到 `/projects/` | 官方原文："Rules that end with a slash are “branches”, others are “leaves”. If strict_slashes is enabled (the default), visiting a branch URL without a trailing slash will redirect to the URL with a slash appended." | verified | <https://werkzeug.palletsprojects.com/en/stable/routing/> | 2026-12-04 |
| `flask.canonical-slash` | Flask 路由的规范尾斜杠语义：branch 重定向、leaf 加斜杠 404 | `flask` | 文档未给引入版本（行为项；Flask stable 文档快照） | `python3 -c 'import flask;print(flask.__version__)'`；实测 `/projects`、`/about/` 的状态码 | 官方原文："The canonical URL for the projects endpoint has a trailing slash... If you access the URL without a trailing slash (/projects), Flask redirects you to the canonical URL with the trailing slash (/projects/). The canonical URL for about ... without trailing slash. Accessing the URL with a trailing slash (/about/) produces a 404" | verified | <https://flask.palletsprojects.com/en/stable/quickstart/> | 2026-12-04 |
| `flask.merge-slashes` | Flask 是否暴露/透传 `merge_slashes` 配置 | `flask` | 未核实 | `python3 -c 'import flask;print(flask.__version__)'`；检索 Flask 文档/源码中的 `merge_slashes` | Flask 文档正文未单列 `merge_slashes`；其路由建立在 Werkzeug Map 之上（Werkzeug 侧默认 `merge_slashes=True` 已核实），Flask 透传与覆盖方式未核实 | draft | <https://flask.palletsprojects.com/en/stable/quickstart/> | 2026-12-04 |
| `asgi.path-decoding` | ASGI HTTP scope 的 `path` 已解码、`raw_path` 保留原始字节、`root_path` 等价 WSGI `SCRIPT_NAME` | `asgi` | ASGI 规范（readthedocs latest；无数字版本，按快照记录） | 中间件记录 `scope['path']`、`scope['raw_path']`、`scope['root_path']`，与 `curl` 原始路径对照 | 规范原文：`path` "HTTP request target excluding any query string, with percent-encoded sequences and UTF-8 byte sequences decoded into characters."；`raw_path` "The original HTTP path component, excluding any query string, unmodified from the bytes that were received by the web server."（可能缺失）；`root_path` "same as SCRIPT_NAME in WSGI" | verified | <https://asgi.readthedocs.io/en/latest/specs/www.html> | 2026-12-04 |
| `starlette.route-decoding` | Starlette 路由对 `%2F`、重复斜杠与尾斜杠的匹配/重定向行为 | `starlette` | 未核实（路由文档未给解码条款） | `python3 -c 'import starlette;print(starlette.__version__)'`；实测 `/a%2Fb`、`/a//b`、`/a`（注册 `/a/`）的响应 | Starlette routing 文档核实到 converter 语义（默认最多匹配到下一个 `/`，`path` 可含 `/`），但**未给 URL 解码、重复斜杠合并或 `redirect_slashes` 的明文档条款** | draft | <https://starlette.dev/routing/> | 2026-12-04 |
| `fastapi.route-decoding` | FastAPI 路由解码/规范化行为（基于 Starlette） | `fastapi` | 未核实（依赖 Starlette；本次未逐页核实 FastAPI 官方文档） | `python3 -c 'import fastapi;print(fastapi.__version__)'`；实测同上 | FastAPI 路由构建在 Starlette 之上（依赖关系属公开事实，本次未取官方逐页证据）；解码语义继承 ASGI `scope['path']`（已核实）与 Starlette 路由（draft） | draft | <https://fastapi.tiangolo.com/> | 2026-12-04 |

### 13.5 Go（`net/http` / `net/url` / `path`）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `go.servemux-1.22` | `http.ServeMux` 增强路由：方法与通配符、`{$}` 精确尾斜杠、路径清理与尾斜杠重定向 | `go` | Go ≥1.22（旧行为经 `GODEBUG=httpmuxgo121=1` 恢复） | `go version`；`go doc net/http.ServeMux` 检索 Patterns / Request sanitizing | go1.22 发行说明："The patterns used by net/http.ServeMux have been enhanced to accept methods and wildcards."；`/items/{id}` 按段匹配、值用 `Request.PathValue` 取；`{$}` 用于精确匹配含尾斜杠的 pattern；重叠 pattern 取更具体者，否则冲突；"treatment of escaped paths has been improved. The change is controlled by a GODEBUG field named httpmuxgo121." pkg.go.dev：通配符 "ending at the next literal slash (not %2F)"；"For matching, both pattern paths and incoming request paths are unescaped segment by segment."；ServeMux 会清理 `.`、`..`、重复斜杠并重定向，"Escaped path elements such as "%2e" for "." and "%2f" for "/" are preserved and aren't considered separators for request routing." | verified | <https://go.dev/doc/go1.22> ; <https://pkg.go.dev/net/http#ServeMux> | 2026-12-04 |
| `go.url-path` | `http.Request.URL.Path` 为已解码形式；`RawPath` 为原始编码提示，应使用 `EscapedPath()` | `go` | 文档未给引入版本（长期语义） | `go version`；`go doc net/url.URL` 检索 Path/RawPath | 官方原文："Note that the Path field is stored in decoded form: /%47%6f%2f becomes /Go/. A consequence is that it is impossible to tell which slashes in the Path were slashes in the raw URL and which were %2f. ... the code should use the URL.EscapedPath method, which preserves the original encoding of Path."；"RawPath is an optional field containing an encoded path hint ... In general, code should call EscapedPath instead of reading RawPath." | verified | <https://pkg.go.dev/net/url#URL> | 2026-12-04 |
| `go.path-clean` | `path.Clean` 的词法规范化语义（合并斜杠、消 `.`、消内部 `..`、保留根路径） | `go` | 文档未给引入版本（长期语义） | `go version`；`go doc path.Clean` | 官方原文："Clean returns the shortest path name equivalent to path by purely lexical processing. It applies the following rules iteratively: Replace multiple slashes with a single slash. Eliminate each . path name element. Eliminate each inner .. path name element ... along with the non-.. element that precedes it. Eliminate .. elements that begin a rooted path..." | verified | <https://pkg.go.dev/path#Clean> | 2026-12-04 |

补注：Go 的规范化边界是「ServeMux 路由清理」与「应用自行 `path.Clean`」两套逻辑；对 `%2F` 的处理与 1.21 不同，混合版本集群需显式检查 `GODEBUG` 与二进制版本。

### 13.6 Node / 其它（可选能力线）

| id | capability / 规范 | component | minVersion | check | evidence | status | source | verifiedAt |
|---|---|---|---|---|---|---|---|---|
| `express.path-to-regexp` | Express 5 路由路径语法与 path-to-regexp 行为变更 | `express` | Express 5.0.0（按 Express 5 迁移指南；v5 正式发布日期未核实） | `node -p "require('express/package.json').version"`；路由审查：通配符是否命名、正则是否仍被使用 | 迁移指南原文："The wildcard *must have a name ... use /*splat instead of /*"；"*splat matches any path without the root path. If you need to match the root path as well /, you can use /{*splat}"；"The optional character ? is no longer supported, use braces instead"；"Regexp characters are not supported"；"Some characters have been reserved ... (()[]?+!), use \ to escape them." | verified | <https://expressjs.com/en/guide/migrating-5.html> | 2026-12-04 |
| `node.url-whatwg` | Node 的 WHATWG `URL` 类（浏览器兼容解析/序列化） | `node` | `URL` 类 Added in v7.0.0 / v6.13.0；v10.0.0 起为全局对象 | `node -p process.versions`；`node -p "new URL('/a%2Fb','http://x/').pathname"` | 官方原文："Browser-compatible URL class, implemented by following the WHATWG URL Standard."；History：Added in v7.0.0, v6.13.0；v10.0.0 "The class is now available on the global object." | verified | <https://nodejs.org/api/url.html#class-url> | 2026-12-04 |
| `node.url-legacy` | Legacy `url.parse()` 为非标准宽松解析，官方明确不建议用于不可信输入 | `node` | 长期存在；v11.0.0 起标 deprecated，v15.13.0 改为 "Legacy" | `node -p process.versions`；代码检索 `url.parse(` | 官方原文："url.parse() uses a lenient, non-standard algorithm for parsing URL strings. It is prone to security issues such as host name spoofing and incorrect handling of usernames and passwords. Do not use with untrusted input. CVEs are not issued for url.parse() vulnerabilities. Use the WHATWG URL API instead" | verified | <https://nodejs.org/api/url.html#urlparsestring-parsequerystring-slashesdenotehost> | 2026-12-04 |
| `httpd.merge-slashes` | Apache httpd `MergeSlashes`（默认 ON；关闭后正则 Location 需自行处理重复斜杠） | `httpd` | httpd ≥2.4.39（官方 "Compatibility: Added in 2.4.39"） | `httpd -v`；配置检索 `MergeSlashes` | 官方原文："Controls whether the server merges consecutive slashes in URLs. Syntax: MergeSlashes ON / OFF. Default: MergeSlashes ON. Context: server config, virtual host. Compatibility: Added in 2.4.39"；关闭时 "(LocationMatch, RewriteRule, ...) need to take into account multiple consecutive slashes"；"Non regular expression based Location always operate against a URL with merged slashes and cannot differentiate between multiple slashes." | verified | <https://httpd.apache.org/docs/2.4/mod/core.html#mergeslashes> | 2026-12-04 |
| `httpd.location-decode` | `<Location>` 匹配是否在 URL 解码之前/之后，以及编码斜杠的匹配差异 | `httpd` | 未核实（官方 sections 文档未给解码条款） | `httpd -v`；配置审查 `<Location>` / `<LocationMatch>`；实测 `%2F`、`..`、`//` 路径 | httpd sections 文档核实到 `<Location>` 作用于 URL（而非文件系统路径）且适合代理配置，但**未找到「匹配前解码/编码斜杠」的明文** | draft | <https://httpd.apache.org/docs/2.4/sections.html> | 2026-12-04 |
| `haproxy.normalize-uri` | HAProxy `http-request normalize-uri` 的路径规范化子选项 | `haproxy` | HAProxy ≥2.4（官方："URI normalization is available as an experimental technical preview since HAProxy 2.4"，需全局 `expose-experimental-directives`） | `haproxy -v`；配置检索 `normalize-uri`、`expose-experimental-directives` | 官方原文：`path-merge-slashes` "Merges adjacent slashes within the "path" component into a single slash."；`path-strip-dot` / `path-strip-dotdot`（RFC 3986 §6.2.2.3，"Segments including percent encoded dots ("%2E") will not be detected"）；`percent-decode-unreserved`（§6.2.2.2，unreserved = letters/digits/`-`/`.`/`_`/`~`）；`percent-to-uppercase`（§6.2.2.1）；`fragment-strip` / `fragment-encode` | verified | <https://docs.haproxy.org/3.0/configuration.html> | 2026-12-04 |
| `owasp.encoded-path-variants` | 编码/双重编码路径变体的公开攻击面清单（用于测试用例设计，非版本门槛） | `owasp` | 非规范性参考（无版本门槛） | 文档审查：按下列变体设计回归用例 | OWASP Path Traversal 页面原文列出的请求变体：`%2e%2e%2f`、`%2e%2e/`、`..%2f`、`%2e%2e%5c`、`%252e%252e%255c` 等；并注明 "web containers perform one level of decoding on percent encoded values from forms and URLs" | verified | <https://owasp.org/www-community/attacks/Path_Traversal> | 2026-12-04 |

补注：Apache `<Location>`、HAProxy 规范化与 nginx `merge_slashes` 三者的「是否合并斜杠/是否解码」策略不一致时，同一请求在代理层与后端可能得到不同路径；这是本章要暴露的主要 parser differential 面。

### 13.7 企业/部署检查清单（非规范性建议）

以下为**配置审查清单**，不声称任何版本「安全」；每条给出检查点与判定记录方式。与 §2 的能力门槛判定配合使用，不替代 `Compat.lean` 的 `requires` 判定。

1. **解码边界单一化**：明确「谁解码、解码几次」。约定代理层只做一次规范化，后端按原始 target 复核；两侧都做 decode 时需证明不产生二次解码（OWASP：`%252e` 类双重编码变体）。
2. **斜杠策略成对评估**：nginx `merge_slashes`、Werkzeug `merge_slashes`、httpd `MergeSlashes`、HAProxy `path-merge-slashes`、Go ServeMux 清理，任一侧关闭都需同步评估另一侧（对照 `nginx.merge-slashes`、`werkzeug.merge-slashes`、`httpd.merge-slashes`、`haproxy.normalize-uri`、`go.servemux-1.22`）。
3. **dot-segment 与尾斜杠**：用 `/a/./b`、`/a/../b`、`/a` 与 `/a/` 成对请求，核对代理、框架路由、鉴权 matcher 三者是否命中同一资源。
4. **编码斜杠 `%2F`**：核对 Tomcat `encodedSolidusHandling`、Go `EscapedPath`/`RawPath`、Servlet 规范的 suspicious 序列拒绝行为；若 passthrough，须证明应用侧不再解码（对照 `tomcat.encoded-solidus`、`go.url-path`、`servlet.path-processing`）。
5. **分号 path parameters**：核对 `;jsessionid`/`;` 是否被剥离、是否用于会话（对照 `servlet.path-processing`、`tomcat.path-params`）；URL rewriting 应默认关闭，优先 Cookie。
6. **路由与鉴权使用同一规范化结果**：Spring Security 与 MVC 的 matcher 必须对齐（`PathPattern` 与 `PathPatternRequestMatcher`；CVE-2023-34034 即不一致导致 bypass），并回归测试带前导斜杠、尾斜杠、编码字符三种输入。
7. **消息帧一致性**：代理与后端对 `Transfer-Encoding`/`Content-Length` 冲突的处理必须一致（RFC 9112 §6.3）；转发前由中间件删除冲突 CL。token 解析相关差异另见 §2.5 `jwt.rfc7519` 与 RFC 8725 关于算法/声明校验的建议。
8. **审计留痕**：记录客户端原始 target（nginx `$request_uri`、ASGI `raw_path`、Go `RequestURI`），与规范化后的路由结果同条日志输出，便于事后复现 parser differential。
9. **回归测试矩阵**（最小集）：`//a`、`/a//b`、`/a/../b`、`/a/./b`、`/%2e%2e/b`、`/a%2Fb`、`/a%252fb`、`/a;b`、`/a/`、大小写 percent（`%2f` vs `%2F`）、绝对形式 request-target。每项记录「客户端→代理→框架→应用」四层的实际取值。
10. **版本探测留档**：`nginx -v`、`java -version` + 依赖树、`python3 -c 'import django;print(django.get_version())'`、`python3 -c 'import werkzeug;print(werkzeug.__version__)'`、`go version`、`node -p process.versions`、`httpd -v`、`haproxy -v`；结果作为 P4 引用记录的证据附件。

### 13.8 与定理包/适配器的边界

1. 本章行只作**部署前提与残余风险**登记，不进入 `packs/*/<Pkg>/Compat.lean` 的 `requires` 论证链；实现层解析器/序列化器漏洞不在定理包结论范围（`references/theorem-pack-correctness.md` §8.1）。
2. `draft` 行不得被 `modelChecked` 条目引用（与 §1.3、§5.1 一致），只可登记为残余风险；`verified` 行的「门槛满足」仍不等于「部署安全」，须配合 §13.7 清单与实测。
3. 本章行已归并：§0 统计摘要已刷新为 86 行（76 verified + 10 draft），§5.1 前缀枚举已并入本章新前缀；§2 能力门槛表与附录 A/B 未改写。

### 13.9 未核实/待办（draft 清单与不确定项）

下表 8 个 draft 行**仍是 draft**（2026-12-04 归并复核时未新增核实证据），不得作门槛证据；4 个不确定项仍待核实。已核实项（`whatwg.url`、`nginx.*`、`tomcat.encoded-solidus`、`werkzeug.merge-slashes`、`go.*` 等）不在本表，见 §13.1–§13.6 的 `verified` 行与 §13.7 检查清单；若后续把某行升为 `verified`，需同时更新 §13 对应表行、§0 统计（86 行总数不变，draft 数减一）与本文档版本。

| id / 项 | 待核实内容 | 建议核实方式 | 当前仅可用于 |
|---|---|---|---|
| `whatwg.url-diff-rfc3986` | WHATWG 与 RFC 3986 的逐条差异（percent-encoding 大小写、dot-segment、空段、编码斜杠） | 对照两份规范条文逐条列表，补官方 FAQ/差异说明 | 编辑注记，不作门槛 |
| `tomcat.path-params` | Tomcat 对 `;jsessionid`/`;` 的剥离与 URL rewriting 实际行为 | 读 Tomcat 10.1 源码（`CoyoteAdapter`/`Request`）或用容器实测；补容器版本文档 | 规范强制项的落地检查提示 |
| `wsgi.path-decoding` | PEP 3333 是否规定 `PATH_INFO` 已解码，及各 WSGI 服务器对 `%2F` 的处理 | 读 gunicorn/uWSGI/wsgiref 实现与文档；实测 `environ['PATH_INFO']` | 测试用例设计，不作证据 |
| `django.encoded-slash` | Django 对 `%2F`、重复斜杠的匹配/重定向行为 | 官方 ticket/文档检索 + 实测 | 回归用例设计 |
| `flask.merge-slashes` | Flask 是否暴露或透传 `merge_slashes`、如何覆盖 | Flask 源码 `sansio/app.py`/`app.py` 与 changelog 检索 | 配置审查提示 |
| `starlette.route-decoding` | Starlette 路由对 `%2F`、重复斜杠、`redirect_slashes` 的行为 | Starlette 源码与 release notes 检索 + 实测 | 回归用例设计 |
| `fastapi.route-decoding` | FastAPI 官方文档对路径解码/规范化的明文 | FastAPI 官方文档检索 + 实测 | 同上 |
| `httpd.location-decode` | `<Location>` 匹配前的解码/编码斜杠语义 | httpd 源码 `server/request.c`/`util.c` 与官方文档检索 | 配置审查提示 |
| 不确定项：Express v5 正式发布日期 | 迁移指南未给发布日；`expressjs.com/2024/10/15/v5-release` 抓取为 404 | 查 npm registry/官方 changelog | `express.path-to-regexp` 的 minVersion 仅按 Express 5 线声明 |
| 不确定项：Tomcat `encodedSolidusHandling` 引入版本 | 文档未标 "Added in" | Tomcat changelog 逐版本检索 | 只能按 10.1 文档现状判断 |
| 不确定项：Werkzeug `%2F` 行为 | 路由文档未给编码斜杠条款 | Werkzeug 源码/issue 检索 | 仅引用其斜杠合并（已核实）部分 |
| 不确定项：servlet 规范条款的早期版本一致性 | 只核实了 Jakarta Servlet 6.1 文本 | 对照 Servlet 3.1/4.0/5.0 规范同节 | 对老容器仅作「按规范应有该行为」的提示 |

## 附录 A：MCP 规范版本表

| 规范版本 | 状态（官方版本页） | URL | 核实日期 |
|---|---|---|---|
| 2024-11-05 | 历史版本（Final） | <https://modelcontextprotocol.io/specification/2024-11-05> | 2026-12-04 |
| 2025-03-26 | 历史版本（Final） | <https://modelcontextprotocol.io/specification/2025-03-26> | 2026-12-04 |
| 2025-06-18 | 历史版本（Final） | <https://modelcontextprotocol.io/specification/2025-06-18> | 2026-12-04 |
| 2025-11-25 | 历史版本（Final） | <https://modelcontextprotocol.io/specification/2025-11-25> | 2026-12-04 |
| 2026-07-28 | **当前版本（Current）** | <https://modelcontextprotocol.io/specification/2026-07-28> | 2026-12-04 |

版本协商规则以 <https://modelcontextprotocol.io/specification/versioning> 为准；客户端/服务端以双方支持的最高共同版本为准，无交集则阻断。

## 附录 B：核实记录摘要（可复现）

- 核实基准日：2026-12-04（Asia/Shanghai）；全部一手来源见各行 URL。
- 内核类：man-pages 6.19 `HISTORY`/「Since Linux X.Y」明文 + `git.kernel.org` 目标 tag 文件存在性交叉验证（存在=200、前 tag=404）。
- K8s 类：官方 `CHANGELOG-<v>.md` 明文 + 官方文档页（Pod Security Admission、user namespaces、cgroups）。
- Envoy 类：官方 tag 源码/API proto 首次出现法（首个存在 tag = minVersion），并用 changelog 交叉检查。
- 发行版类：RHEL KB、Ubuntu release notes、Debian release notes 版本对比表、AWS 官方文档、维基（CentOS 7）。
- 规范类：RFC Editor 原文、OpenID 官方 specs、SPIFFE 官方规范页、MCP 官方规范页（版本页均可访问）。
- 未使用搜索引擎摘要或二手博客作为门槛依据；未核实项已按 §1.3 标 `draft` 并列入 §6。
