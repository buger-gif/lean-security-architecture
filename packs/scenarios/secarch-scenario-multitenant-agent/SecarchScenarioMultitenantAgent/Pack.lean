import SecarchScenarioMultitenantAgent.Standard

/-!
# SecarchScenarioMultitenantAgent.Pack — 场景包条目清单

本文件声明场景包元数据（`pack`）与对外条目（`entries`）：每条 `Entry` 把一个
**真实存在**的定理登记为场景层结论（`layer := "scenario"`）。

## 条目分层

* 11 条**场景级端到端定理**（`scenario_multitenant_*`）：结论作用在组合状态
  （k8s × container）的投影上，前提只有对应机制的 `MechanismCorrect`（binder
  `hMech`）；配置匹配由适配器已证常量给出，登记为 `A-DEPLOY-multitenant` 前提
  （binder 指向定理结论中出现的配置常量）；
* 6 条**适配器实例化重包装**（`*_instantiated`）：直接套用
  `SecarchAdapterK8s.*_instantiated` / 适配器定理，把 `hMech` 与 `hCover` 原样
  保留为定理前提，因此它们的 `premises` 显式登记 `A-MECH-*`（binder `hMech`）与
  `A-TM-coverage`（binder `hCover`）；
* 1 条**聚合定理**（`scenario_multitenant_all_properties`）：4 个机制前提 ⇒ 11 条
  性质同时成立，binder 名与定理参数一一对应。

`hCfg`（配置匹配）在场景级定理中不作为参数保留：`restrictedBaseline_*ConfigMatches`
/ `strictIsoConfigMatches` / `strictCapConfigMatches` 是适配器已证的常量，场景定理
直接消费；该前提仍登记在 `A-DEPLOY-multitenant` 中（binder 指向配置常量名），
若配置失效则对应条目结论不适用。

条目 id 形如 `scenario.multitenant-<性质>`；`theoremName` 必须是本包真实定理
（`check_packs.py` 的 P0.5 会逐个 `#check`）。
-/

namespace SecarchScenarioMultitenantAgent

/-- 场景包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-scenario-multitenant-agent"
    title := "Secarch Scenario — Multi-Tenant Agent Platform (Kubernetes + Container Isolation)"
    version := "0.1.0"
    categories := ["isolation", "policy-enforcement", "access-control", "agent-security"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "模型外实现漏洞：Kubernetes 控制面、kubelet、容器运行时、CNI、agent 运行时与工具实现的具体漏洞不在本包证明范围（由部署前提 A-DEPLOY-multitenant 与实现层评审覆盖）。"
      , "共享内核侧信道不在模型内：同节点租户共享内核带来的缓存 / 微架构侧信道、CPU 频率与拓扑泄露未被建模；本包只覆盖访问控制意义上的跨租户读/写。"
      , "物理与固件层：节点硬件、固件、BMC、供应链与物理访问不在威胁模型内。"
      , "LLM 行为语义不在 Lean 内形式化：本包建模 agent 工具调用被攻击者诱导后的效果路径（能力放大 / 借用），不建模模型对提示内容的语义解析或行为倾向。"
      , "威胁模型完备性是假设：`tm` 的 10 类向量覆盖是威胁建模评审结论（A-THRESHOLD），不是 Lean 定理；未被 `tm` 捕获的攻击形态被显式排除。"
      , "MechanismCorrect / ConfigMatches 是转移前提：k8s 隔离与中介机制正确性由适配器已证，容器侧机制正确性是转移前提；结论只在「机制正确性 + 配置匹配」前提下成立（A-MECH-* / A-DEPLOY-multitenant）。"
      , "资源上界只建模为事件形态：噪声邻居 / 资源上界突破在模型中只表现为 startContainer / 未映射请求的可捕获事件，不建模 cgroup 配额与调度器的定量语义。" ] }

/-- 场景包对外条目（11 端到端 + 6 实例化重包装 + 1 聚合 = 18 条）。 -/
def entries : List Entry :=

  [ { id := "scenario.multitenant-k8s-cross-tenant-read"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_no_cross_read"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm`（10 类攻击）下，k8s 隔离矩阵不会出现跨租户读授权，除非资源被显式标记为共享面并按 `shareAllow` 放行。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-READ",
        "TM-MT-K8S-NETPOL-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-cross-tenant-write"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_no_cross_write"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm` 下，k8s 隔离矩阵不会出现跨租户写授权；写授权只对同租户且非共享资源成立。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-WRITE" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-shared-surface-controlled"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_shared_surface_controlled"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm` 下，跨租户读共享资源必须来自显式共享授权（`shareAllow = true`），且共享面永远不可写。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-READ",
        "TM-MT-K8S-CROSS-TENANT-WRITE" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-admission-default-deny"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_admission_default_deny"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "在场景威胁模型 `tm` 下，admission 对没有匹配策略规则的请求一律拒绝（fail-closed 默认拒绝）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-RESOURCE-UNBOUNDED" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-no-admission-bypass"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_no_admission_bypass"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "在场景威胁模型 `tm` 下，所有真实生效的 Pod 创建记录都带 `pepOn = true`，即不存在绕过在位 PEP 的执行路径。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-PEP-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-complete-mediation"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_complete_mediation"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "在场景威胁模型 `tm` 下，每条生效记录都能找到对应的 admission 检查记录（同请求、allow、同 generation），即完全中介。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-PEP-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-container-cross-tenant-read"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_container_no_cross_read"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm` 下，容器隔离矩阵不会出现跨租户读授权（容器边界 / 卷 / 网络抽象上的跨租户读被排除）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-linux"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "strictBaseline.iso.toTheory" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_container_config_discriminator"]
      threatModel :=
        [ "TM-MT-CONT-NETWORK-LATERAL" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-container-cross-tenant-write"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_container_no_cross_write"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm` 下，容器隔离矩阵不会出现跨租户写授权（hostPath / 共享卷的跨租户写被排除）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-linux"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "strictBaseline.iso.toTheory" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_container_config_discriminator"]
      threatModel :=
        [ "TM-MT-CONT-HOSTPATH-ESCAPE",
        "TM-MT-CONT-NETWORK-LATERAL" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-container-shared-surface-controlled"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_container_shared_surface_controlled"
      layer := "scenario"
      category := "isolation"
      statement := "在场景威胁模型 `tm` 下，容器面跨租户读共享资源必须来自显式共享授权，且共享面不可写。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-linux"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "strictBaseline.iso.toTheory" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_container_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_container_config_discriminator"]
      threatModel :=
        [ "TM-MT-CONT-NETWORK-LATERAL" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-access-subset-granted"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_access_subset_granted"
      layer := "scenario"
      category := "access-control"
      statement := "在场景威胁模型 `tm` 下，每次工具调用使用的权限都属于调用主体当前显式持有的权限（访问最小、无借用放大）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-capability", "A-TCB-node", "A-VER-linux"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "strictBaseline.cap.toTheory" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_container_cap_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_capability_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_capability_config_discriminator"]
      threatModel :=
        [ "TM-MT-CAP-AMPLIFICATION" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-no-ambient-authority"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_no_ambient_authority"
      layer := "scenario"
      category := "access-control"
      statement := "在场景威胁模型 `tm` 下，机制认可的权限都是主体显式持有的权限，不存在环境（隐式）权限来源。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-capability", "A-TCB-node", "A-VER-linux"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" },
        { premiseId := "A-DEPLOY-multitenant", binder := "strictBaseline.cap.toTheory" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_container_cap_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_capability_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_capability_config_discriminator"]
      threatModel :=
        [ "TM-MT-CAP-AMPLIFICATION" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-no-cross-read-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_no_cross_read_instantiated"
      layer := "scenario"
      category := "isolation"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s 隔离机制在攻击闭包下保持无跨租户读。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-READ",
        "TM-MT-K8S-NETPOL-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-no-cross-write-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_no_cross_write_instantiated"
      layer := "scenario"
      category := "isolation"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s 隔离机制在攻击闭包下保持无跨租户写。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-WRITE" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-shared-surface-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_shared_surface_controlled_instantiated"
      layer := "scenario"
      category := "isolation"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s 共享面在攻击闭包下保持受控。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toIsolationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_iso_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_iso_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_isolation_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-READ",
        "TM-MT-K8S-CROSS-TENANT-WRITE" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-complete-mediation-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_complete_mediation_instantiated"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s admission 在攻击闭包下保持完全中介。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-PEP-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-default-deny-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_default_deny_instantiated"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s admission 在攻击闭包下保持默认拒绝。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-RESOURCE-UNBOUNDED" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-k8s-no-bypass-instantiated"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_no_bypass_instantiated"
      layer := "scenario"
      category := "policy-enforcement"
      statement := "适配器实例化重包装：保留 `hMech` 与 `hCover`，k8s admission 在攻击闭包下无旁路。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-mediation", "A-TCB-node", "A-VER-kubernetes"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-mediation", binder := "hMech" },
        { premiseId := "A-TM-coverage", binder := "hCover" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline.toMediationConfig" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_k8s_med_premises_satisfiable"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_med_mechanism_necessity", "SecarchScenarioMultitenantAgent.scenario_multitenant_med_config_necessity"]
      threatModel :=
        [ "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-PEP-BYPASS" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.multitenant-all-properties"
      theoremName := "SecarchScenarioMultitenantAgent.scenario_multitenant_all_properties"
      layer := "scenario"
      category := "isolation"
      statement := "聚合结论：在场景威胁模型 `tm` 下，k8s 面与容器面同时满足隔离（无跨租户读/写、共享面受控）、策略执行（默认拒绝、无旁路、完全中介）与能力（访问最小、无环境权限）共 11 条性质。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-MECH-mediation", "A-MECH-capability", "A-VER-kubernetes", "A-VER-linux", "A-TCB-node"]
      tcb := ["lean-4.36.0-kernel", "kubernetes-apiserver", "container-runtime", "node-kernel"]
      premises :=
        [ { premiseId := "A-MECH-isolation", binder := "hMechK8sIso" },
        { premiseId := "A-MECH-mediation", binder := "hMechK8sMed" },
        { premiseId := "A-MECH-isolation", binder := "hMechContIso" },
        { premiseId := "A-MECH-capability", binder := "hMechCap" },
        { premiseId := "A-DEPLOY-multitenant", binder := "restrictedBaseline / strictBaseline" } ]
      satisfiableBy := some "SecarchScenarioMultitenantAgent.scenario_multitenant_config_matches"
      discriminates := ["SecarchScenarioMultitenantAgent.scenario_multitenant_config_discriminator"]
      threatModel :=
        [ "TM-MT-K8S-CROSS-TENANT-READ",
        "TM-MT-K8S-CROSS-TENANT-WRITE",
        "TM-MT-K8S-NETPOL-BYPASS",
        "TM-MT-K8S-ADMISSION-BYPASS",
        "TM-MT-K8S-PEP-BYPASS",
        "TM-MT-K8S-RESOURCE-UNBOUNDED",
        "TM-MT-CONT-HOSTPATH-ESCAPE",
        "TM-MT-CONT-NETWORK-LATERAL",
        "TM-MT-CONT-RESOURCE-UNBOUNDED",
        "TM-MT-CAP-AMPLIFICATION" ]
      source := "SecarchScenarioMultitenantAgent/Scenario.lean"
      reviewedAt := "2026-12-04" }
  ]

/-- 按层过滤条目。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun entry => entry.layer = layer)

/-- 条目总数（18）。 -/
theorem entries_length : entries.length = 18 := rfl

/-- 场景条目全部登记为 scenario 层（18）。 -/
theorem entries_all_scenario : (entriesIn "scenario").length = 18 := rfl

/-- 按 category 分组的条目 id 索引。 -/
def categoryIndex : List (String × List String) :=
  [ ("isolation",
      [ "scenario.multitenant-k8s-cross-tenant-read"
      , "scenario.multitenant-k8s-cross-tenant-write"
      , "scenario.multitenant-k8s-shared-surface-controlled"
      , "scenario.multitenant-k8s-no-cross-read-instantiated"
      , "scenario.multitenant-k8s-no-cross-write-instantiated"
      , "scenario.multitenant-k8s-shared-surface-instantiated"
      , "scenario.multitenant-container-cross-tenant-read"
      , "scenario.multitenant-container-cross-tenant-write"
      , "scenario.multitenant-container-shared-surface-controlled"
      , "scenario.multitenant-all-properties" ])
  , ("policy-enforcement",
      [ "scenario.multitenant-k8s-admission-default-deny"
      , "scenario.multitenant-k8s-no-admission-bypass"
      , "scenario.multitenant-k8s-complete-mediation"
      , "scenario.multitenant-k8s-complete-mediation-instantiated"
      , "scenario.multitenant-k8s-default-deny-instantiated"
      , "scenario.multitenant-k8s-no-bypass-instantiated" ])
  , ("access-control",
      [ "scenario.multitenant-access-subset-granted"
      , "scenario.multitenant-no-ambient-authority" ]) ]

/-- 条目按 category 的分布与 `categoryIndex` 一致（10 隔离）。 -/
theorem entries_isolation_count : (entries.filter (fun e => e.category = "isolation")).length = 10 := rfl

/-- 条目按 category 的分布与 `categoryIndex` 一致（6 策略执行）。 -/
theorem entries_mediation_count : (entries.filter (fun e => e.category = "policy-enforcement")).length = 6 := rfl

/-- 条目按 category 的分布与 `categoryIndex` 一致（2 访问控制）。 -/
theorem entries_capability_count : (entries.filter (fun e => e.category = "access-control")).length = 2 := rfl

/-- 条目 id 引用格式示例（`PackMeta.cite` 语义）。 -/
example : pack.cite "scenario.multitenant-all-properties" =
    "secarch-scenario-multitenant-agent@0.1.0#scenario.multitenant-all-properties" := rfl

end SecarchScenarioMultitenantAgent
