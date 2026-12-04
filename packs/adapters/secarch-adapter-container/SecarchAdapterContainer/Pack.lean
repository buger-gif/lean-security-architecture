import SecarchAdapterContainer.Standard
import SecarchAdapterContainer.Theorems
import SecarchAdapterContainer.Assumptions
import SecarchAdapterContainer.Compat

/-!
# SecarchAdapterContainer.Pack — 包元数据与条目清单

SPEC §6/§9 的 `PackMeta` + `Entry` 字面量。条目分两类：

* `adapter.container-config-matches`：`layer = "adapter"`，声明严格基线快照
  `strictBaseline` 与两侧机制投影的 `ConfigMatches` 证明；
* 7 条实例化条目：`layer = "adapter"`，每条引用 `Theorems.lean` 中一条
  `container_<name>_instantiated`，`premises` 把 `hMech` / `hCfg` / `hCover`
  映射到 `Assumptions.lean` 的前提 id。

所有条目 `status = .modelChecked`、`confidence = .verified`、
`evidenceSubject = some .model`：定理已在 `lake build` 中机器检查，证明的是**模型**，
不是具体实现（见 `excludes` 与 `README.md`「模型外内容」）。
-/

namespace SecarchAdapterContainer

/-- 适配器包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-container"
    title := "Secarch Adapter — Container Runtime (OCI / runc / Linux namespaces)"
    version := "0.1.0"
    categories := ["isolation", "capability"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现漏洞不在模型内：runc/containerd CVE、镜像供应链、运行时实现缺陷均不建模"
      , "MechanismCorrect 转移前提不在本包证明：机制契约是登记前提（A-MECH-isolation / A-MECH-capability），不是本包定理"
      , "宿主机内核漏洞不在内（A-TCB-kernel）：内核提权/逃逸由补丁流程而非本证明覆盖"
      , "mount 解析、seccomp BPF 细节、cgroup 逃逸、并发竞态/TOCTOU 均不建模"
      , "不建模真实部署拓扑与网络策略：hostNetwork/CNI/NetworkPolicy 只作为配置键出现在快照中" ] }

/-- 包条目清单：1 条 config-matches + 7 条理论定理实例化。 -/
def entries : List Entry :=
  [ { id := "adapter.container-config-matches"
      theoremName := "SecarchAdapterContainer.container_strict_config_matches"
      layer := "adapter"
      category := "isolation"
      statement :=
        "严格基线配置快照与机制投影匹配：strictIsoConfigMatches 证明 strictBaseline.iso 的 \
         租户/归属/共享面/读写策略/资源域与 isoMechanism 满足 SecarchIsolation.ConfigMatches；\
         strictCapConfigMatches 证明 strictBaseline.cap 的初始能力（空）/允许域/环境能力（空）/\
         最大能力数与 capMechanism 满足 SecarchCapability.ConfigMatches。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-container"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      configs := strictConfigItems
      premises :=
        [ { premiseId := "A-CFG-container", binder := "strictBaseline" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_lax_config_not_matches"]
      source := "SecarchAdapterContainer/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-no-cross-read"
      theoremName := "SecarchAdapterContainer.container_no_cross_read_instantiated"
      layer := "adapter"
      category := "isolation"
      statement :=
        "容器读隔离实例化：在前提 hMech（A-MECH-isolation）与 hCover（A-TM-container）下，\
         strictBaseline 配置的容器中，对威胁模型内全部攻击向量，任何被放行的读事件都必须满足 \
         「同租户或显式共享面」——攻击闭包不变量 SecarchIsolation.NoCrossRead 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-isolation", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-VER-runc",
         "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictIsoConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_iso_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_iso_mechanism_necessity"]
      threatModel := ["container.cross-tenant-read"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-no-cross-write"
      theoremName := "SecarchAdapterContainer.container_no_cross_write_instantiated"
      layer := "adapter"
      category := "isolation"
      statement :=
        "容器写隔离实例化：在前提 hMech（A-MECH-isolation）与 hCover（A-TM-container）下，\
         strictBaseline 配置下任何被放行的写事件都必须满足「同租户且非共享面」——攻击闭包不变量 \
         SecarchIsolation.NoCrossWrite 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-isolation", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-VER-runc",
         "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictIsoConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_iso_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_iso_mechanism_necessity"]
      threatModel := ["container.cross-tenant-write"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-noninterference-trace"
      theoremName := "SecarchAdapterContainer.container_noninterference_trace_instantiated"
      layer := "adapter"
      category := "isolation"
      statement :=
        "容器非干扰实例化：在前提 hMech（A-MECH-isolation）与 hCover（A-TM-container）下，\
         strictBaseline 下跨租户主体的攻击向量不改变其它租户的观察（ObsEq）——攻击闭包不变量 \
         SecarchIsolation.NoninterferenceTrace 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-isolation", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-VER-runc",
         "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictIsoConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_iso_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_iso_mechanism_necessity"]
      threatModel := ["container.cross-tenant-side-channel"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-shared-surface-controlled"
      theoremName := "SecarchAdapterContainer.container_shared_surface_controlled_instantiated"
      layer := "adapter"
      category := "isolation"
      statement :=
        "共享面受控实例化：在前提 hMech 与 hCover 下，strictBaseline 的共享资源（资源 4：\
         共享数据集）读访问必须经共享面显式放行、写访问一律禁止——攻击闭包不变量 \
         SecarchIsolation.SharedSurfaceControlled 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-isolation", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-VER-runc",
         "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictIsoConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_iso_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_iso_mechanism_necessity"]
      threatModel := ["container.shared-volume-escalation"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-resource-bounded"
      theoremName := "SecarchAdapterContainer.container_resource_bounded_instantiated"
      layer := "adapter"
      category := "isolation"
      statement :=
        "资源域有界实例化：在前提 hMech 与 hCover 下，strictBaseline 中任何被放行的读/写都落在 \
         该主体声明的资源域内——攻击闭包不变量 SecarchIsolation.ResourceBounded 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-isolation", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-VER-runc",
         "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictIsoConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_iso_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_iso_mechanism_necessity"]
      threatModel := ["container.resource-confusion"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-access-subset-granted"
      theoremName := "SecarchAdapterContainer.container_access_subset_granted_instantiated"
      layer := "adapter"
      category := "capability"
      statement :=
        "能力使用受限实例化：在前提 hMech（A-MECH-capability）与 hCover（A-TM-container）下，\
         strictBaseline 中任何事件使用的能力都必须是该主体已显式授予的能力（环境能力为空）——\
         攻击闭包不变量 SecarchCapability.AccessSubsetGranted 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-capability", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictCapConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_cap_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_cap_mechanism_necessity"]
      threatModel := ["container.ambient-capability-abuse"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.container-no-ambient-authority"
      theoremName := "SecarchAdapterContainer.container_no_ambient_authority_instantiated"
      layer := "adapter"
      category := "capability"
      statement :=
        "无环境权限实例化：在前提 hMech 与 hCover 下，strictBaseline 中主体被认可（honored）的\
         能力恒等于其显式能力（恰好体现了 capabilities.drop=[ALL] 且无 ambient 的配置）——\
         攻击闭包不变量 SecarchCapability.NoAmbientAuthority 成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        ["A-MECH-capability", "A-CFG-container", "A-TM-container", "A-VER-linux-", "A-TCB-kernel"]
      tcb := ["lean-4.36.0-kernel", "linux-kernel", "runc-containerd", "node-os"]
      components := [containerComponent, linuxComponent, runcComponent]
      versions := versionConstraints
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-CFG-container", binder := "strictCapConfigMatches" }
        , { premiseId := "A-TM-container", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterContainer.container_cap_premises_satisfiable"
      discriminates := ["SecarchAdapterContainer.container_cap_mechanism_necessity"]
      threatModel := ["container.privileged-capability-escalation"]
      source := "SecarchAdapterContainer/Theorems.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按 layer 过滤条目（与 core/theory 包一致）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

/-- 条目规模自检：1 条 config-matches + 7 条实例化 = 8 条。 -/
theorem container_entries_count : entries.length = 8 :=
  rfl

end SecarchAdapterContainer