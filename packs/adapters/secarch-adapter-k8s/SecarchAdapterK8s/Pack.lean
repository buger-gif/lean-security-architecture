/-
  SecarchAdapterK8s.Pack
  ======================

  Kubernetes 适配器包清单与条目元数据。条目规则见 `packs/SPEC.md` §9：

  * `layer := "adapter"`、`category` 取架构分类 `isolation` / `policy-enforcement`；
  * `status := .modelChecked`、`confidence := .verified`、
    `evidenceSubject := some .model` —— 结论等级是**模型检查**，不是真实集群证明；
  * 实例化条目采用「三前提 → 不变量」形状，但 `ConfigMatches` 前提已由
    `ConfigMatches.lean` 中的具体证明消去：条目只保留 `hMech`（机制迁移前提，
    A-MECH-*）与 `hCover`（威胁模型覆盖，A-COVER-k8s）；
  * `satisfiableBy` / `discriminates` 指向 `Companions.lean` 中真实定理；
  * `requires` 留空：检查器把 `requires` 当 Lean 名字 `#check`，而 SPEC §8 的
    能力 id 不是 Lean 名字（`k8s.networkpolicy` 等）。能力门槛与本包条目的
    对应关系见 `Compat.lean` 与 README「选型判断表」，运行前提登记为
    `A-VER-kubernetes`；这是已知的规范/检查器差异，已在 README 记录。

  排除项（渲染进证明书「范围与排除」节）：实现层漏洞（apiserver/etcd/kubelet/
  CNI/运行时 CVE）、MechanismCorrect 的转移前提本身、webhook 不可用时的
  fail-open 行为、控制器并发与 RBAC 聚合规则展开均不在模型内。
-/
import SecarchAdapterK8s.Standard
import SecarchAdapterK8s.Assumptions

namespace SecarchAdapterK8s

/-! ## 组件与基线版本（供条目引用） -/

/-- Kubernetes 组件（受限基线）。 -/
def k8sComponent : Component :=
  { name := "kubernetes"
    spec := "受限基线：PSA restricted + NetworkPolicy default-deny + RBAC 最小权限 + admission 拒绝 privileged/hostPath/hostNetwork"
    upstream := "https://kubernetes.io/docs/"
    version := "v1.27"
    commit := ""
    license := "Apache-2.0" }

/-- 基线版本约束（版本矩阵 verified 行：PSA ≥1.25、seccompDefault ≥1.27；userns 可选 ≥1.36）。 -/
def k8sBaselineVersion : VersionConstraint :=
  { component := "kubernetes"
    kind := .range
    ref := ""
    min := "v1.27"
    max := ""
    note := "受限基线最低 v1.27（PSA v1.25 Stable + seccompDefault v1.27 GA）；user namespaces 加固另需 v1.36。" }

/-- 受限基线配置项（字段注释对应真实 API 字段）。 -/
def baselineConfigItems : List ConfigItem :=
  [ { key := "pod-security.kubernetes.io/enforce"
      value := "restricted"
      source := "Kubernetes 官方文档 Pod Security Admission（默认拒绝 privileged/hostPath/hostNetwork 等）"
      check := "kubectl get ns <ns> -o yaml"
      required := true }
  , { key := "networkPolicy.policyTypes"
      value := "[\"Ingress\", \"Egress\"] + 空 podSelector 默认拒绝"
      source := "Kubernetes 官方文档 Network Policies（默认拒绝所有入/出流量）"
      check := "kubectl get networkpolicy -A -o yaml"
      required := true }
  , { key := "securityContext.privileged"
      value := "false（ValidatingAdmissionPolicy 拒绝 privileged/hostPath/hostNetwork）"
      source := "Kubernetes 官方文档 Pod Security Standards: Restricted"
      check := "kubectl apply --dry-run=server -f <pod>.yaml"
      required := true }
  , { key := "automountServiceAccountToken"
      value := "false（RBAC 最小权限，按需显式挂载）"
      source := "Kubernetes 官方文档 Managing Service Accounts"
      check := "kubectl get sa -A -o yaml"
      required := true }
  , { key := "securityContext.seccompProfile.type"
      value := "RuntimeDefault"
      source := "Kubernetes 官方文档 seccompDefault（v1.27 GA）"
      check := "kubectl get pods -A -o yaml | grep seccompProfile"
      required := true } ]

/-! ## 包清单 -/

/-- secarch-adapter-k8s 包清单。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-k8s"
    title := "Secarch Adapter K8s: Kubernetes 隔离与准入中介的适配器实例化"
    version := "0.1.0"
    categories := ["isolation", "policy-enforcement"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（kube-apiserver/etcd/kubelet/CNI/容器运行时/准入 webhook 引擎的 CVE 与实现缺陷）不在模型内",
        "MechanismCorrect 是未证的 transfer premise（A-MECH-isolation / A-MECH-mediation），本包并证明真实集群行为落在模型内；本包只证明「若机制契约成立则隔离/中介不变量成立」",
        "不建模 apiserver/etcd 的故障与共识语义、webhook 不可用时的 fail-open/fail-closed 行为、控制器并发与重启",
        "不建模 RBAC 聚合规则（aggregationRule）展开、admission 链顺序与 mutating webhook 的组合语义",
        "不建模 CNI 插件对 NetworkPolicy 的具体实现差异（falls back to A-TCB-apiserver）",
        "不建模容器逃逸、内核提权、内存破坏等运行时攻击面；不提供侧信道/时序结论",
        "不建模身份认证与密钥管理（ServiceAccount 令牌签发/轮换的安全性由 A-TCB-apiserver 承担）" ] }

/-! ## 条目清单：1 条配置匹配 + 6 条理论定理实例化 -/

/-- 包内条目清单。 -/
def entries : List Entry :=
  [ { id := "adapter.config-matches"
      theoremName := "SecarchAdapterK8s.k8s_config_matches"
      layer := "adapter"
      category := "isolation"
      statement := "在隔离机制与中介机制的机制正确性前提（hMechIso/hMechMed）下，restrictedBaseline 的两个投影配置同时满足 SecarchIsolation.ConfigMatches 与 SecarchMediation.ConfigMatches：租户标签/资源归属/读写策略/资源域逐字段匹配，admission 默认拒绝且 PEP 启用。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-isolation", "A-MECH-mediation", "A-CFG-k8s"]
      tcb :=
        [ "集群授权/准入/网络策略语义与模型的一致性由 A-TCB-apiserver 承担",
          "配置快照（restrictedBaseline）由适配器生成并冻结；部署漂移不在模型内" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMechIso" }
        , { premiseId := "A-MECH-mediation", binder := "hMechMed" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_config_matches_witness"
      discriminates :=
        [ "SecarchAdapterK8s.laxBaseline_not_isolationConfigMatches"
        , "SecarchAdapterK8s.laxBaseline_not_mediationConfigMatches" ]
      source := "SecarchAdapterK8s/ConfigMatches.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.no-cross-read"
      theoremName := "SecarchAdapterK8s.k8s_no_cross_read_instantiated"
      layer := "adapter"
      category := "isolation"
      statement := "在隔离机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 NoCrossRead：主体对资源有读授权时，二者同租户或资源是配置声明的共享面。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-isolation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "机制迁移关系（isoStep）与策略投影（isoPolicy）由适配器实现并冻结",
          "集群 RBAC/NetworkPolicy 语义与模型的一致性由 A-TCB-apiserver 承担" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_no_cross_read_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_no_cross_read_discriminates"]
      threatModel := ["TV-K8S-READ", "TV-K8S-GRANT-READ"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.no-cross-write"
      theoremName := "SecarchAdapterK8s.k8s_no_cross_write_instantiated"
      layer := "adapter"
      category := "isolation"
      statement := "在隔离机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 NoCrossWrite：写授权只存在于同租户且非共享的资源上。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-isolation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "机制迁移关系（isoStep）与写策略投影（isoWritePolicy）由适配器实现并冻结",
          "共享面不可写由配置声明（Config.shared）提供，配置漂移不在模型内" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_no_cross_write_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_no_cross_write_discriminates"]
      threatModel := ["TV-K8S-WRITE", "TV-K8S-GRANT-WRITE"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.shared-surface-controlled"
      theoremName := "SecarchAdapterK8s.k8s_shared_surface_controlled_instantiated"
      layer := "adapter"
      category := "isolation"
      statement := "在隔离机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 SharedSurfaceControlled：跨租户读共享面资源必须经逐条共享放行（shareAllow），且共享面不可写。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-isolation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "共享面标记（isSharedResource）与逐条放行（shareAllowFor）由适配器实现并冻结",
          "共享面资源（如日志/对象存储）的真实访问控制语义不在模型内" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_shared_surface_controlled_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_shared_surface_controlled_discriminates"]
      threatModel := ["TV-K8S-READ", "TV-K8S-GRANT-READ"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.complete-mediation"
      theoremName := "SecarchAdapterK8s.k8s_complete_mediation_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement := "在中介机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 CompleteMediation：每个 createPod 效果都对应一条允许的 admissible 检查记录（同请求、allow、同代数）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "admission 链（ValidatingAdmissionPolicy/Webhook）作为 PEP 的语义由 A-TCB-apiserver 承担",
          "策略集合（PSA/admission 拒绝项）作为 PDP 的判定语义不在模型内" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_complete_mediation_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_complete_mediation_discriminates"]
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.default-deny"
      theoremName := "SecarchAdapterK8s.k8s_default_deny_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement := "在中介机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 DefaultDeny：策略未给出判定（pdpPolicy = none）时 admission 决策为 deny。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "defaultDeny 与 policy 缺失语义由 admission 链实现，属于 A-TCB-apiserver",
          "PSA restricted 的默认拒绝项由配置快照逐项声明" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_default_deny_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_default_deny_discriminates"]
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" }
  , { id := "adapter.no-bypass"
      theoremName := "SecarchAdapterK8s.k8s_no_bypass_instantiated"
      layer := "adapter"
      category := "policy-enforcement"
      statement := "在中介机制契约（hMech）与威胁模型覆盖（hCover）下，restrictedBaseline 配置消去 hCfg 后，攻击闭包下每个可达状态满足 NoBypass：每个 createPod 效果记录都标记 PEP 在位（pepOn = true），不存在绕过 admission 的效果。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-mediation", "A-CFG-k8s", "A-COVER-k8s"]
      tcb :=
        [ "「不存在绕过 admission 的 Pod 创建路径」依赖 apiserver 是唯一创建入口，由 A-TCB-apiserver 承担",
          "静态 Pod/直连 kubelet 等旁路不在模型内（README 已知限制）" ]
      components := [k8sComponent]
      versions := [k8sBaselineVersion]
      configs := baselineConfigItems
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" }
        , { premiseId := "A-COVER-k8s", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterK8s.k8s_no_bypass_satisfiable"
      discriminates := ["SecarchAdapterK8s.k8s_no_bypass_discriminates"]
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"]
      source := "SecarchAdapterK8s/Theorems.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按 layer 过滤条目（场景包按需引用）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

end SecarchAdapterK8s