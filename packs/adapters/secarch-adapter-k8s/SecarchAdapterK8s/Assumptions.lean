/-
  SecarchAdapterK8s.Assumptions
  =============================

  适配器包的**假设账本**（SPEC §6 / AGENTS.md R3）：所有未在 Lean 中证明的内容
  都在这里登记，每条含 owner、evidence、validUntil、ifFalse。

  `ifFalse` 用本包条目 id 标注：假设不成立时，依赖它的条目不能作为
  「已证明」证据使用。

  分类：
  * 机制迁移前提：A-MECH-isolation、A-MECH-mediation（模型内已证
    `MechanismCorrect`；真实集群行为与模型的一致性未证，E2）；
  * 配置前提：A-CFG-k8s（`restrictedBaseline` 逐字段对应部署快照）；
  * 版本门槛：A-VER-kubernetes、A-VER-linux-seccomp（版本矩阵 verified 行）；
  * 信任计算基：A-TCB-apiserver（apiserver/etcd/kubelet/CNI/运行时实现不在模型内）；
  * 威胁覆盖：A-COVER-k8s（真实攻击者行为落在威胁模型内）。
-/
import SecarchAdapterK8s.Standard
import SecarchAdapterK8s.Model
import SecarchAdapterK8s.Snapshot

namespace SecarchAdapterK8s

/-- 本适配器包全部未证假设。 -/
def premises : List Premise :=
  [ { id := "A-MECH-isolation"
      kind := .mechanism
      statement :=
        "适配器把真实 Kubernetes 隔离路径（Namespace 边界 + RBAC 授权 + NetworkPolicy 默认拒绝 + PSA 限制 + 共享面放行）实例化为 SecarchIsolation.Mechanism 时满足 MechanismCorrect：读/写事件要求已持有访问位，读/写授权事件要求策略放行且只写对应矩阵一格，撤销事件同时清除读/写位；模型内该性质已对 isoMechanism 证出（isoMechanismCorrect）。"
      owner := "lean-security-architecture"
      evidence :=
        "模型内可证：isoMechanismCorrect（SecarchAdapterK8s/Model.lean）、restrictedBaseline_isoMechanismCorrect（ConfigMatches.lean）；证据等级 E3（模型级）。真实集群的授权/网络策略语义与模型的一致性未证（E2 transfer premise），由 A-CFG-k8s 与 A-TCB-apiserver 承担。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.no-cross-read"
        , "adapter.no-cross-write"
        , "adapter.shared-surface-controlled" ] }
  , { id := "A-MECH-mediation"
      kind := .mechanism
      statement :=
        "适配器把真实 Kubernetes 中介路径（ValidatingAdmissionPolicy/Webhook 作为 PEP，PSA/策略作为 PDP，检查 → createPod/commit → rotateCredential 代数推进）实例化为 SecarchMediation.Mechanism 时满足 MechanismCorrect：检查步记录 PEP 判定并按 allow 签发一次性授权，效果步要求 PEP 在位、授权属当前代数且 PDP 允许，管理步推进代数并清空授权。模型内该性质已对 medMechanism 证出（medMechanismCorrect）。"
      owner := "lean-security-architecture"
      evidence :=
        "模型内可证：medMechanismCorrect（SecarchAdapterK8s/Model.lean）、restrictedBaseline_medMechanismCorrect（ConfigMatches.lean）；证据等级 E3（模型级）。真实 apiserver 的 admission 链顺序与失败语义（webhook 不可用时 fail-open/closed）未证，由 A-TCB-apiserver 与 README 已知限制覆盖。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.complete-mediation"
        , "adapter.default-deny"
        , "adapter.no-bypass" ] }
  , { id := "A-CFG-k8s"
      kind := .config
      statement :=
        "部署配置快照与 `restrictedBaseline` 一致：Namespace 启用 `pod-security.kubernetes.io/enforce: restricted`、NetworkPolicy 以 `policyTypes: [Ingress, Egress]` 默认拒绝、RBAC 最小权限（`automountServiceAccountToken: false`）、Pod `seccompProfile: RuntimeDefault`、admission 拒绝 privileged/hostPath/hostNetwork、admission defaultDeny 且 PEP 启用。该快照的隔离投影与中介投影满足 SecarchIsolation.ConfigMatches 与 SecarchMediation.ConfigMatches。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证：restrictedBaseline_isolationConfigMatches、restrictedBaseline_mediationConfigMatches、k8s_config_matches（见 ConfigMatches.lean）；配置漂移（部署与快照不一致）由 A-TCB-apiserver 与 README 已知限制覆盖。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.config-matches"
        , "adapter.no-cross-read"
        , "adapter.no-cross-write"
        , "adapter.shared-surface-controlled"
        , "adapter.complete-mediation"
        , "adapter.default-deny"
        , "adapter.no-bypass" ] }
  , { id := "A-VER-kubernetes"
      kind := .version
      statement :=
        "Kubernetes 版本门槛取自版本矩阵 verified 行：k8s.networkpolicy ≥ v1.7、k8s.rbac ≥ v1.8、k8s.audit ≥ v1.8、k8s.psa ≥ v1.25、k8s.psp-removed ≥ v1.25、k8s.seccomp-default ≥ v1.27（GA）、k8s.userns ≥ v1.36（Stable，可选能力）。受限基线统一以 Kubernetes v1.27 作为最低门槛（PSA + seccompDefault 同时可用）；启用 user namespaces 加固时需 v1.36。"
      owner := "lean-security-architecture"
      evidence :=
        "版本矩阵 verified 行（references/open-source-version-matrix.md §2.3），核实日期 2026-12-04：NetworkPolicy v1.7 CHANGELOG、RBAC v1.8 CHANGELOG、Audit v1.8 CHANGELOG、PSA v1.25 Stable 文档、PSP v1.25 移除公告、seccompDefault v1.27 GA CHANGELOG、user namespaces v1.28 引入/v1.36 Stable 文档。"
      validUntil := "2027-06-30"
      component :=
        some { name := "kubernetes"
               spec := "≥v1.27（受限基线：PSA + seccompDefault）；userns 加固需 ≥v1.36"
               upstream := "https://github.com/kubernetes/kubernetes"
               version := "v1.27"
               commit := ""
               license := "Apache-2.0" }
      ifFalse :=
        [ "adapter.config-matches"
        , "adapter.no-cross-read"
        , "adapter.no-cross-write"
        , "adapter.shared-surface-controlled"
        , "adapter.complete-mediation"
        , "adapter.default-deny"
        , "adapter.no-bypass" ] }
  , { id := "A-VER-linux-seccomp"
      kind := .version
      statement :=
        "seccomp 用户通知（`SECCOMP_FILTER_FLAG_NEW_LISTENER`，seccomp-notify）能力门槛取自版本矩阵 verified 行：Linux ≥ 5.0。该能力只用于运行时监控/阻断类加固的可选行（Compat 的 `linux.seccomp-notify`），不参与本包隔离/中介不变量；未满足时按静态 seccomp profile 降级并登记。"
      owner := "lean-security-architecture"
      evidence :=
        "版本矩阵 verified 行（references/open-source-version-matrix.md §2.1）：Linux 5.0 引入 seccomp user notification（seccomp(2) man page），核实日期 2026-12-04；`uname -r` 与头文件 `SECCOMP_FILTER_FLAG_NEW_LISTENER` 作为部署侧检查。"
      validUntil := "2027-06-30"
      component :=
        some { name := "linux"
               spec := "≥5.0（seccomp-notify）；不足时回退静态 seccomp profile"
               upstream := "https://man7.org/linux/man-pages/man2/seccomp.2.html"
               version := "5.0"
               commit := ""
               license := "GPL-2.0-only" }
      ifFalse :=
        [ "SecarchAdapterK8s.compat_degraded_example"
        , "SecarchAdapterK8s.compat_noGo_example" ] }
  , { id := "A-TCB-apiserver"
      kind := .tcb
      statement :=
        "信任计算基：kube-apiserver（admission 链、RBAC 判定、PSA 实现）、etcd、kubelet、容器运行时、CNI 插件、ValidatingAdmissionPolicy/Webhook 引擎、kubectl 均按可信处理。本包只建模抽象授权/准入/网络策略路径，不建模这些组件的实现漏洞（含 CVE）、webhook 不可用时的 fail-open 行为、控制器并发与 RBAC 聚合规则展开。"
      owner := "lean-security-architecture"
      evidence :=
        "未形式化；证据等级 E2：集群版本与组件来源校验（`kubectl version`）、控制面审计日志、准入策略 dry-run（`kubectl label --dry-run=server`）、渗透测试与 CVE 扫描（证据登记在部署侧，不在本包）。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.config-matches"
        , "adapter.no-cross-read"
        , "adapter.no-cross-write"
        , "adapter.shared-surface-controlled"
        , "adapter.complete-mediation"
        , "adapter.default-deny"
        , "adapter.no-bypass" ] }
  , { id := "A-COVER-k8s"
      kind := .hypothesis
      statement :=
        "部署场景的实际攻击者行为落在威胁模型内：跨租户读取/写入探测、读/写授权提升（利用 RBAC 绑定或 NetworkPolicy 放行）、撤销尝试、绕过 admission 直连运行时等攻击都对应具体模型迁移；威胁向量在 Companions.lean 中登记（TV-K8S-*）。"
      owner := "lean-security-architecture"
      evidence :=
        "模型级可证：defaultThreats_covered（Companions.lean）证明攻击向量都是隔离机制迁移的子集；真实威胁覆盖由部署侧威胁建模评审保证（本包只登记前提）。"
      validUntil := "2027-06-30"
      ifFalse :=
        [ "adapter.no-cross-read"
        , "adapter.no-cross-write"
        , "adapter.shared-surface-controlled"
        , "adapter.complete-mediation"
        , "adapter.default-deny"
        , "adapter.no-bypass" ] } ]

/-! ## 前提映射（条目 → binder） -/

/-- 隔离侧条目的前提映射：机制前提 + 威胁覆盖（配置前提已由 ConfigMatches 消去）。 -/
def isolationPremises : List PremiseRef :=
  [ { premiseId := "A-MECH-isolation", binder := "hMech" }
  , { premiseId := "A-COVER-k8s", binder := "hCover" } ]

/-- 中介侧条目的前提映射：机制前提 + 威胁覆盖（配置前提已由 ConfigMatches 消去）。 -/
def mediationPremises : List PremiseRef :=
  [ { premiseId := "A-MECH-mediation", binder := "hMech" }
  , { premiseId := "A-COVER-k8s", binder := "hCover" } ]

/-- 配置匹配条目的前提映射：两个机制前提。
    注意：A-CFG-k8s（配置前提）不在 binder 中——它由
    `restrictedBaseline_*ConfigMatches` 的具体证明消去，结论以 `ConfigMatches`
    的形式给出。 -/
def configPremises : List PremiseRef :=
  [ { premiseId := "A-MECH-isolation", binder := "hMechIso" }
  , { premiseId := "A-MECH-mediation", binder := "hMechMed" } ]

end SecarchAdapterK8s