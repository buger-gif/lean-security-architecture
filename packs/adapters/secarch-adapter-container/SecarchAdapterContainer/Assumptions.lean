import SecarchAdapterContainer.ConfigMatches

/-!
# SecarchAdapterContainer.Assumptions — 前提账本

本包中**不在 Lean 里证明**的内容全部登记在此（SPEC §7、AGENTS R3）：每条前提
含 `id / kind / statement / owner / evidence / validUntil / ifFalse / component`。
证据等级沿用仓库约定：E1 命令实测、E2 公开发布文档/规范 + 交叉核对、E3 推断。

分层：
* `A-MECH-*`：机制契约（`MechanismCorrect`）——本包只做实现映射，不证转移语义；
* `A-CFG-*`：配置快照与真实集群一致（`strictConfigItems` 的采集/审计）；
* `A-TM-*`：威胁模型覆盖（只列可执行事件，见 `Theorems.container_emptyThreatModelCovers`）；
* `A-VER-*`：版本门槛，唯一事实源是 `references/open-source-version-matrix.md` 的 verified 行；
* `A-TCB-*`：宿主机内核属于 TCB，内核自身漏洞不在模型内。
-/

namespace SecarchAdapterContainer

/-- 前提账本（7 条）。 -/
def premises : List SecarchCore.Premise :=
  [ { id := "A-MECH-isolation"
      kind := .mechanism
      statement :=
        "隔离机制的转移契约成立：isoMechanism 的 step 满足 SecarchIsolation.MechanismCorrect \
         isoMechanism strictBaseline.iso.toTheory —— 即未授权读/写被拒、授权/撤销按 grantEntry/\
         revokeEntry 更新读写矩阵、策略只放行同租户或显式共享面、主体域约束成立。本包只证明\
         实现映射（事件→targets、State→Matrix），转移语义本身作为前提转移（not proved here）。"
      owner := "secarch-adapter-container 维护者（适配器作者）+ secarch-isolation 定理包评审者"
      evidence :=
        "E2：packs/theory/secarch-isolation/SecarchIsolation/Interface.lean 的 MechanismCorrect \
         接口 + 本包 SecarchAdapterContainer/Model.lean 的投影实现；需非作者独立评审确认映射逐条对应。"
      validUntil := "2027-06-30（OCI Runtime Spec 或 runc/containerd 转移语义变更时提前失效）"
      ifFalse :=
        ["读/写隔离不变式失去转移保证：no_cross_read / no_cross_write 等 5 条实例化定理不再有安全含义",
         "条目的 modelChecked 结论只能降级为分析结论，不得对外表述为已证明",
         "任何容器部署不得引用本包的隔离条目作为安全证据"]
      component := some containerComponent }
  , { id := "A-MECH-capability"
      kind := .mechanism
      statement :=
        "能力机制的转移契约成立：capMechanism 的 step 满足 SecarchCapability.MechanismCorrect \
         capMechanism strictBaseline.cap.toTheory —— 即使用的能力必须在 honored（显式+环境）中、\
         授予来自 grantUniverse、撤销/派生只做衰减且派生记录单调。转移语义作为前提转移。"
      owner := "secarch-adapter-container 维护者（适配器作者）+ secarch-capability 定理包评审者"
      evidence :=
        "E2：packs/theory/secarch-capability/SecarchCapability/Interface.lean 的 MechanismCorrect \
         结构 + 本包 Model.lean 的 caps/honored/derivedLog 实现映射；需非作者独立评审。"
      validUntil := "2027-06-30（Linux capabilities 模型或容器运行时能力语义变更时提前失效）"
      ifFalse :=
        ["access_subset_granted / no_ambient_authority 两条实例化定理失去安全含义",
         "能力域条目只能降级为分析结论",
         "不得把「无环境权限」作为部署保证输出"]
      component := some containerComponent }
  , { id := "A-CFG-container"
      kind := .config
      statement :=
        "被评估容器的实际配置与 strictBaseline 快照一致：securityContext.runAsNonRoot=true、\
         privileged=false、allowPrivilegeEscalation=false、capabilities.drop=[ALL]、\
         capabilities.add=[]、readOnlyRootFilesystem=true、seccompProfile.type=RuntimeDefault、\
         无 hostPath 卷、hostUsers=false 且挂载全部 Linux 关键 namespace。"
      owner := "平台/集群管理员（部署方）"
      evidence :=
        "E2：strictConfigItems 中每条的 check 命令（kubectl jsonpath / jq / unshare 冒烟）在目标\
         集群的采集记录 + 变更审计留痕；hostUsers 键官方版本待核实（draft）。"
      validUntil := "2027-03-31（下一配置审计周期；配置漂移或 PSS 基线变更时立即失效）"
      ifFalse :=
        ["SecarchIsolation.ConfigMatches / SecarchCapability.ConfigMatches 对实际部署不成立",
         "实例化定理的结论不能适用于该部署（配置前提缺失）",
         "必须重新采集配置并按 laxLegacy 反例流程评估"]
      component := some containerComponent }
  , { id := "A-TM-container"
      kind := .binding
      statement :=
        "威胁模型覆盖绑定：条目引用的威胁模型只由本包 step 可执行的事件构成（读/写/授权/撤销/\
         能力使用/授予/撤销/派生/容器生命周期），因此 SecarchCore.ThreatModelCovers isoMechanism.step tm \
         与 capMechanism.step tm 可核对；空威胁模型仅用于非空洞性示例。"
      owner := "secarch-adapter-container 维护者（威胁建模）"
      evidence :=
        "E2：SecarchCore.Threats.Captured / ThreatModelCovers 定义（packs/core/SecarchCore/Threats.lean）\
         + 本包 Theorems.lean 的容器威胁事件清单与 step 分支逐条对应。"
      validUntil := "2027-06-30（威胁清单或 step 分支变更时提前失效）"
      ifFalse :=
        ["攻击面覆盖论证失效：条目不能声称覆盖未建模的容器威胁",
         "hCover 参数无法由实际威胁清单实例化",
         "需重做威胁建模并更新条目 threatModel 字段"]
      component := some containerComponent }
  , { id := "A-VER-linux-"
      kind := .version
      statement :=
        "宿主 Linux 内核版本 ≥ 5.7，且内核配置满足 CONFIG_SECCOMP_FILTER=y、CONFIG_BPF_LSM=y、\
         CONFIG_SECURITY_LANDLOCK=y：这是 linux.bpf-lsm / linux.seccomp-filter / linux.landlock \
         能力的版本门槛（版本矩阵 verified 行；bpf-lsm 门槛为 5.7，不要用 5.9）。"
      owner := "平台/集群管理员（节点运维方）"
      evidence :=
        "E2：references/open-source-version-matrix.md 的 verified 行（linux.ebpf 3.18、\
         linux.bpf-lsm 5.7、linux.seccomp-filter 3.5、linux.seccomp-notify 5.0、linux.landlock 5.13、\
         linux.userns 3.8）+ 节点 `uname -r` 与 /boot/config-$(uname -r) 采集记录。"
      validUntil := "2027-03-31（矩阵修订或节点内核升级时提前失效）"
      ifFalse :=
        ["对应内核能力不可用：Capability.verdict 应为 noGo 或 degraded（见 Compat.lean）",
         "依赖该内核能力的条目必须从 requires 中剔除",
         "不得在对低于门槛的内核上声称能力可用"]
      component := some linuxComponent }
  , { id := "A-VER-runc"
      kind := .version
      statement :=
        "容器运行时 runc 版本 ≥ 1.0.0-rc4（rootless/用户命名空间容器可用）：对应版本矩阵 \
         runtime.runc-rootless verified 行；strictBaseline 的 non-root + user namespace 部署需要它。"
      owner := "平台/集群管理员（运行时运维方）"
      evidence :=
        "E2：references/open-source-version-matrix.md 的 verified 行 runtime.runc-rootless ≥ 1.0.0-rc4 \
         + 节点 `runc --version` 采集记录。"
      validUntil := "2027-03-31（矩阵修订或运行时升级时提前失效）"
      ifFalse :=
        ["rootless / user namespace 部署不成立，隔离配置可能退化为 root 容器",
         "strictBaseline 的 hostUsers=false 不能落地",
         "能力行 runtime.runc-rootless 应判 degraded/noGo"]
      component := some runcComponent }
  , { id := "A-TCB-kernel"
      kind := .tcb
      statement :=
        "宿主机内核（Linux namespaces / cgroups v2 / seccomp / capabilities / BPF LSM 实现）\
         属于信任基，自身不存在可被容器内进程利用的未修补提权/逃逸漏洞；内核漏洞、runc/CVE、\
         mount 解析缺陷、seccomp BPF 细节与 cgroup 逃逸均不在本模型内。"
      owner := "平台安全团队（节点补丁与 CVE 响应）"
      evidence :=
        "E2：节点 CVE 扫描报告（如 kube-bench / trivy --scanners vuln / 发行版安全公告）\
         与补丁 SLA 记录；TCB 清单随发布版本文档维护。"
      validUntil := "2027-03-31（新内核 CVE 或内核版本升级时立即失效）"
      ifFalse :=
        ["模型结论不能外推到「容器不可逃逸」：逃逸风险由内核补丁流程而非本证明覆盖",
         "必须提升威胁模型并补充 A-TCB-kernel 的复审",
         "对外结论需显式声明 TCB 边界"]
      component := some linuxComponent } ]

/-- 前提 id 清单（供 Pack.lean 与 README 引用）。 -/
def premiseIds : List String := premises.map (fun p => p.id)

set_option maxRecDepth 8192

/-- 账本规模自检：7 条前提，id 不重复。 -/
theorem container_premises_registered :
    premises.length = 7 ∧ premiseIds.length = 7 :=
  ⟨rfl, rfl⟩

/-- 每条前提都给出了失效后果（ifFalse 非空）。 -/
theorem container_all_premises_have_ifFalse :
    premises.all (fun p => !p.ifFalse.isEmpty) = true :=
  rfl

/-- 每条前提都给出了 owner / evidence / validUntil（非空字符串）。 -/
theorem container_all_premises_bookkept :
    premises.all (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty) = true :=
  rfl

end SecarchAdapterContainer