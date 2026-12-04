import SecarchAdapterContainer.Assumptions
import SecarchCore.Compat

/-!
# SecarchAdapterContainer.Compat — 能力/运行时选型判断

本文件把「容器运行时 + 宿主内核」相关能力行整理成 `SecarchCore.Capability`
清单，并用 `SecarchCore.overall` 给出三态裁决（applicable / degraded / noGo）。

**来源纪律**：每条能力的 `minVersion` 只取
`references/open-source-version-matrix.md` 的 **verified** 行（2026-12-04 核对），
`note` 里写规范/文档 URL 与 verified 标注；矩阵中的 **draft** 行
（如 `linux.cgroup-v2`、`linux.ebpf-stable`）**不进入本清单**，只在
`README.md`「待核实」中列出，且**不得进入任何条目的 `requires`**。

`check` 字段给出可执行的观测命令（节点/集群采集用），`fallback` 描述不可用时的
降级路径，`blocked = true` 表示该能力是硬门槛（缺失即 noGo，不允许降级）。
-/

namespace SecarchAdapterContainer

/-! ## 1. 能力行（只含 verified 行） -/

/-- Linux eBPF 系统调用（3.18+）。 -/
def linuxEbpf : SecarchCore.Capability where
  id := "linux.ebpf"
  component := "linux-kernel"
  minVersion := "3.18"
  check := "uname -r（内核主版本 ≥ 3.18）&& bpftool feature probe 2>/dev/null | head"
  fallback := "none（硬门槛：无 eBPF 时 BPF-LSM 类隔离完全不可用）"
  blocked := true
  note :=
    "verified（版本矩阵 2026-12-04）：bpf(2) HISTORY \"Linux 3.18.\" \
     https://man7.org/linux/man-pages/man2/bpf.2.html"

/-- Linux BPF LSM（5.7+）。 -/
def linuxBpfLsm : SecarchCore.Capability where
  id := "linux.bpf-lsm"
  component := "linux-kernel"
  minVersion := "5.7"
  check :=
    "grep -qw bpf /sys/kernel/security/lsm；uname -r；\
     grep '^CONFIG_BPF_LSM=y' /boot/config-$(uname -r)"
  fallback := "none（硬门槛：BPF-LSM 钩子缺失时不能用 LSM 兜底容器逃逸面）"
  blocked := true
  note :=
    "verified（版本矩阵 2026-12-04，矩阵纠正早期 5.8/5.9 说法为 5.7）：\
     security/bpf/hooks.c 于 v5.7 引入 \
     https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/security/bpf/hooks.c?h=v5.7"

/-- Linux seccomp filter 模式（3.5+）。 -/
def linuxSeccompFilter : SecarchCore.Capability where
  id := "linux.seccomp-filter"
  component := "linux-kernel"
  minVersion := "3.5"
  check :=
    "grep '^Seccomp:' /proc/self/status；\
     grep '^CONFIG_SECCOMP_FILTER=y' /boot/config-$(uname -r)；\
     uname -r"
  fallback := "none（硬门槛：无 seccomp filter 时 RuntimeDefault profile 无效）"
  blocked := true
  note :=
    "verified（版本矩阵 2026-12-04）：SECCOMP_MODE_FILTER 于 Linux 3.5 可用 \
     https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/include/linux/seccomp.h?h=v3.5"

/-- Linux seccomp user notification（5.0+），可降级为静态 profile。 -/
def linuxSeccompNotify : SecarchCore.Capability where
  id := "linux.seccomp-notify"
  component := "linux-kernel"
  minVersion := "5.0"
  check :=
    "uname -r；grep -q SECCOMP_FILTER_FLAG_NEW_LISTENER /usr/include/linux/seccomp.h；\
     runc run（notifier 模式）冒烟"
  fallback := "退回静态 seccomp profile（依赖 linux.seccomp-filter），运行时告警并降级"
  blocked := false
  note :=
    "verified（版本矩阵 2026-12-04）：SECCOMP_FILTER_FLAG_NEW_LISTENER 于 Linux 5.0 引入 \
     https://man7.org/linux/man-pages/man2/seccomp.2.html"

/-- Linux Landlock LSM（5.13+），可由 seccomp+只读挂载补偿。 -/
def linuxLandlock : SecarchCore.Capability where
  id := "linux.landlock"
  component := "linux-kernel"
  minVersion := "5.13"
  check :=
    "grep -qw landlock /sys/kernel/security/lsm；uname -r；\
     grep '^CONFIG_SECURITY_LANDLOCK=y' /boot/config-$(uname -r)"
  fallback := "seccomp 过滤 + 只读根文件系统/最小挂载集补偿（能力降级，不是等价替代）"
  blocked := false
  note :=
    "verified（版本矩阵 2026-12-04）：landlock(7) 于 Linux 5.13 引入 \
     https://man7.org/linux/man-pages/man7/landlock.7.html"

/-- 非特权 user namespace（3.8+），部分发行版通过 sysctl 关闭。 -/
def linuxUserns : SecarchCore.Capability where
  id := "linux.userns"
  component := "linux-kernel"
  minVersion := "3.8"
  check :=
    "unshare -Ur true && echo OK；sysctl -n kernel.unprivileged_userns_clone 2>/dev/null；\
     uname -r"
  fallback := "noGo（发行版关闭 unprivileged userns 时 strictBaseline 的 hostUsers=false 无法落地）"
  blocked := true
  note :=
    "verified（版本矩阵 2026-12-04）：user_namespaces(7) \"Since Linux 3.8, unprivileged \
     processes can create user namespaces\" https://man7.org/linux/man-pages/man7/user_namespaces.7.html"

/-- runc rootless / 用户命名空间容器（1.0.0-rc4+）。 -/
def runtimeRuncRootless : SecarchCore.Capability where
  id := "runtime.runc-rootless"
  component := "runc"
  minVersion := "1.0.0-rc4"
  check := "runc --version；以非 root 用户执行 runc run 冒烟测试（rootless 路径）"
  fallback := "以 root 运行容器并依赖其它隔离层（降级；不满足 strictBaseline 的 hostUsers=false）"
  blocked := false
  note :=
    "verified（版本矩阵 2026-12-04）：runc v1.0.0-rc4 起支持 rootless \
     https://github.com/opencontainers/runc/releases/tag/v1.0.0-rc4"

/-- 容器运行时能力清单（7 条，全部来自版本矩阵 verified 行）。 -/
def capabilities : List SecarchCore.Capability :=
  [linuxEbpf, linuxBpfLsm, linuxSeccompFilter, linuxSeccompNotify, linuxLandlock,
   linuxUserns, runtimeRuncRootless]

/-- 清单规模自检。 -/
theorem container_compat_table_has_seven : capabilities.length = 7 :=
  rfl

/-- 硬门槛能力 id 清单（missing ⇒ noGo，不允许降级）。 -/
def hardRequirements : List String :=
  ["linux.ebpf", "linux.bpf-lsm", "linux.seccomp-filter", "linux.userns"]

/-! ## 2. `overall` 三态裁决示例定理

`overall caps ok` 把所有能力的 `verdict` 合取：任一 noGo 吸收为 noGo；
否则任一 degraded 即 degraded；全 applicable 才 applicable。
下面的示例用单元素/双元素子清单把三种裁决各走一遍（纯定义展开，无字符串求值）。
-/

/-- 三态示例 1：全部能力可用 ⇒ applicable。 -/
theorem container_compat_all_applicable :
    SecarchCore.overall capabilities (fun _ => true) = SecarchCore.Verdict.applicable :=
  rfl

/-- 三态示例 2：非硬门槛能力（landlock）缺失 ⇒ degraded（可降级）。 -/
theorem container_compat_landlock_degraded :
    SecarchCore.overall [linuxLandlock] (fun _ => false) = SecarchCore.Verdict.degraded :=
  rfl

/-- 三态示例 3：硬门槛能力（bpf-lsm）缺失 ⇒ noGo（不可降级）。 -/
theorem container_compat_bpf_lsm_no_go :
    SecarchCore.overall [linuxBpfLsm] (fun _ => false) = SecarchCore.Verdict.noGo :=
  rfl

/-- 三态示例 4：noGo 吸收 degraded ⇒ noGo（同一次裁决中混合缺失）。 -/
theorem container_compat_no_go_absorbs_degraded :
    SecarchCore.overall [linuxLandlock, linuxBpfLsm] (fun _ => false) =
      SecarchCore.Verdict.noGo :=
  rfl

/-- 三态示例 5：单条硬门槛能力可用 ⇒ applicable（不是 noGo）。 -/
theorem container_compat_bpf_lsm_applicable :
    SecarchCore.overall [linuxBpfLsm] (fun _ => true) = SecarchCore.Verdict.applicable :=
  rfl

end SecarchAdapterContainer