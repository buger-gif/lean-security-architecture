import SecarchScenarioMultitenantAgent.Standard

/-!
# SecarchScenarioMultitenantAgent.Assumptions — 场景级前提登记

本文件登记场景包**未在 Lean 中证明**的前提（`packs/SPEC.md` §9、根 `AGENTS.md`
R3）：每条含 owner、证据等级与位置、有效期、失效后果（`ifFalse` 指向本包
`Pack.lean` 条目）。

## 分层

* **场景级假设**：威胁模型完备性（A-THRESHOLD）、部署约束（A-DEPLOY-multitenant）。
* **机制 attestation**（A-MECH-*）：把适配器包的机制正确性证据绑定到本场景的
  部署拓扑。k8s 适配器已证 `restrictedBaseline_isoMechanismCorrect` /
  `restrictedBaseline_medMechanismCorrect`（隔离/中介）；容器适配器只证了配置
  匹配（`strictIsoConfigMatches` / `strictCapConfigMatches`），其
  `MechanismCorrect` 是**转移前提**，由部署约束维持——本账本不掩饰这一点。
* **版本前提**（A-VER-*）：结论只在矩阵 `verified` 行的版本组合上成立。
* **可信基**（A-TCB-node）：节点内核、容器运行时、CNI 的实现不在证明范围。

场景包与适配器包的分工：机制正确性的 Lean 证明在适配器包；本包只登记「把适配器
证据绑定到本场景威胁模型与部署拓扑」所需的场景级 attestation，不重复登记实现层
数字证书。
-/

namespace SecarchScenarioMultitenantAgent

set_option maxRecDepth 10000

/-- 场景级前提清单（8 条）。 -/
def premises : List Premise :=
  [ { id := "A-THRESHOLD"
      kind := .hypothesis
      statement :=
        "威胁模型完备性：本场景 `TM.tm` 的 10 类攻击（跨租户读、跨租户写、\
         admission 绕过（privileged / hostPath / hostNetwork Pod 落地）、网络策略绕过\
         （同节点 / CNI 旁路）、容器逃逸后横向移动、容器 hostPath 逃逸、网络横向、\
         容器资源上界突破、能力放大 / 借用、未映射请求类 / 资源上界）对「租户共享 K8s\
         集群与节点 + 容器内 agent 运行时 + 工具执行面」部署拓扑是**足够**的威胁覆盖。\
         未被纳入的类别（共享内核侧信道、内核 / 容器运行时实现漏洞、物理 / 固件、\
         LLM 行为语义、真实部署编排错误）已作为模型外内容显式登记（见 README\
         「模型外内容」）。完备性不是 Lean 定理，是威胁建模评审结论（K8s 官方安全\
         文档 + NIST SP 800-190/207 + OWASP LLM Top 10 2025 + MITRE ATT&CK 对照）。"
      owner := "threat-model-review"
      evidence :=
        "E2 工程证据：威胁建模评审记录（README 威胁模型表 + 覆盖性论证 + 模型外内容\
         清单）；评审对象为公开标准，不绑定厂商。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-cross-tenant-read"
        , "scenario.multitenant-k8s-cross-tenant-write"
        , "scenario.multitenant-k8s-shared-surface-controlled"
        , "scenario.multitenant-k8s-admission-default-deny"
        , "scenario.multitenant-k8s-no-admission-bypass"
        , "scenario.multitenant-k8s-complete-mediation"
        , "scenario.multitenant-container-cross-tenant-read"
        , "scenario.multitenant-container-cross-tenant-write"
        , "scenario.multitenant-container-shared-surface-controlled"
        , "scenario.multitenant-access-subset-granted"
        , "scenario.multitenant-no-ambient-authority"
        , "scenario.multitenant-all-properties" ] }
  , { id := "A-DEPLOY-multitenant"
      kind := .config
      statement :=
        "部署约束：目标多租户 agent 平台满足 (1) 每租户独立 namespace，跨租户共享资源\
         只经显式共享面（`isSharedResource` 投影）暴露；(2) PSA 强制 `restricted`\
         profile——禁止 privileged / hostPath / hostNetwork / hostPID / hostIPC，\
         runAsNonRoot、readOnlyRootFilesystem、`allowPrivilegeEscalation=false`、\
         capabilities drop ALL；(3) NetworkPolicy 默认拒绝 ingress/egress，按租户与\
         agent 运行时显式放行；(4) RBAC 最小权限，service account token 不自动挂载；\
         (5) 容器 userns 开启、seccomp `RuntimeDefault`、agent 运行时以非 root uid 运行；\
         (6) 工具执行面只经 K8s API（admission 中介）与容器运行时（镜像 / 卷 / 网络）\
         两条受控路径。该前提把模型内的 `restrictedBaseline` / `strictBaseline` 绑定到\
         真实部署；模型外实现漏洞因此由部署评审与发布门禁覆盖。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：部署基线与配置审计记录（namespace 隔离清单、PSA 标签与\
         admission 配置、NetworkPolicy 清单、RBAC Role/Binding 清单、seccomp / userns /\
         capabilities 的 pod securityContext 审计）；纳入发布门禁。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-cross-tenant-read"
        , "scenario.multitenant-k8s-cross-tenant-write"
        , "scenario.multitenant-k8s-shared-surface-controlled"
        , "scenario.multitenant-k8s-admission-default-deny"
        , "scenario.multitenant-k8s-no-admission-bypass"
        , "scenario.multitenant-k8s-complete-mediation"
        , "scenario.multitenant-container-cross-tenant-read"
        , "scenario.multitenant-container-cross-tenant-write"
        , "scenario.multitenant-container-shared-surface-controlled"
        , "scenario.multitenant-access-subset-granted"
        , "scenario.multitenant-no-ambient-authority"
        , "scenario.multitenant-all-properties" ] }
  , { id := "A-MECH-isolation"
      kind := .mechanism
      statement :=
        "隔离机制正确性 attestation（场景层）：K8s 适配器已证\
         `restrictedBaseline_isoMechanismCorrect : SecarchIsolation.MechanismCorrect\
         isoMechanism restrictedBaseline.toIsolationConfig` 与\
         `restrictedBaseline_isolationConfigMatches`，其投影覆盖 namespace 边界、RBAC\
         授权矩阵与 NetworkPolicy 默认拒绝；容器适配器已证 `strictIsoConfigMatches :\
         SecarchIsolation.ConfigMatches isoMechanism strictBaseline.iso.toTheory`。本\
         场景 attestation 声明：两套机制模型分别是部署中「K8s 控制面授权」与「容器\
         namespace / cgroup / userns 边界」的忠实投影；容器侧 `MechanismCorrect` 是\
         转移前提（适配器未证），由 A-DEPLOY-multitenant 的 PSA restricted、userns、\
         seccomp、cap-drop ALL 配置维持。Lean 侧只消费适配器已证定理，不重证实现。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：K8s 适配器 `isoMechanismCorrect` / `isoConfigMatches` 的 Lean 证明\
         （A 级形式化证据在适配器包）+ 容器适配器 `strictIsoConfigMatches` 的 Lean 证明\
         + 本场景部署 attestation（A-DEPLOY-multitenant）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-cross-tenant-read"
        , "scenario.multitenant-k8s-cross-tenant-write"
        , "scenario.multitenant-k8s-shared-surface-controlled"
        , "scenario.multitenant-container-cross-tenant-read"
        , "scenario.multitenant-container-cross-tenant-write"
        , "scenario.multitenant-container-shared-surface-controlled" ] }
  , { id := "A-MECH-mediation"
      kind := .mechanism
      statement :=
        "中介机制正确性 attestation（场景层）：K8s 适配器已证\
         `restrictedBaseline_medMechanismCorrect : SecarchMediation.MechanismCorrect\
         medMechanism restrictedBaseline.toMediationConfig` 与\
         `restrictedBaseline_mediationConfigMatches`；admission 投影以\
         ValidatingAdmissionPolicy / webhook 为 PEP、PSA 与默认拒绝规则为 PDP。本场景\
         attestation 声明该机制对应部署中的 admission 链（含 fail-closed 行为与\
         `enforceNetworkPolicy` 收敛点），其配置匹配由 A-DEPLOY-multitenant 维持。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：K8s 适配器 `medMechanismCorrect` / `medConfigMatches` 的 Lean 证明\
         （A 级形式化证据在适配器包）+ 本场景 admission 配置 attestation。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-admission-default-deny"
        , "scenario.multitenant-k8s-no-admission-bypass"
        , "scenario.multitenant-k8s-complete-mediation" ] }
  , { id := "A-MECH-capability"
      kind := .mechanism
      statement :=
        "能力机制正确性 attestation（场景层）：容器适配器已证\
         `strictCapConfigMatches : SecarchCapability.ConfigMatches capMechanism\
         strictBaseline.cap.toTheory`，其投影把 Linux capabilities、seccomp、\
         readOnlyRootFilesystem、hostPath 挂载与网络接入抽象为「显式持有的能力」；\
         `MechanismCorrect capMechanism strictBaseline.cap.toTheory` 是**转移前提**\
         （适配器未证），由 A-DEPLOY-multitenant 的 cap-drop ALL、no-new-privileges、\
         userns、seccomp RuntimeDefault 与工具授权接口维持。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：容器适配器 `strictCapConfigMatches` 的 Lean 证明 + 部署能力配置\
         审计（capabilities drop ALL / no-new-privileges / userns / seccomp）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-access-subset-granted"
        , "scenario.multitenant-no-ambient-authority" ] }
  , { id := "A-VER-kubernetes"
      kind := .version
      statement :=
        "版本前提：结论只在兼容矩阵 `verified` 行上成立——Kubernetes v1.29.x / v1.30.x /\
         v1.31.x（PSA `restricted` 稳定、NetworkPolicy `Ingress`/`Egress` 稳定、\
         ValidatingAdmissionPolicy GA、service account token 投影与 audience 绑定）与对应\
         官方文档描述的准入 / 网络 / RBAC 语义一致；矩阵外版本需要重新评审。"
      owner := "platform-security"
      evidence :=
        "E3 工具链证据：适配器包 `Compat.lean` 能力表（`networkPolicyCapability`、\
         `rbacCapability`、`psaCapability`、`seccompDefaultCapability`、\
         `usernsCapability`）的 `minVersion` / `check` / `blocked` 字段 + 版本矩阵\
         `verified` 行；对照 Kubernetes 官方文档与 release notes。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-admission-default-deny"
        , "scenario.multitenant-k8s-no-admission-bypass"
        , "scenario.multitenant-k8s-complete-mediation"
        , "scenario.multitenant-all-properties" ] }
  , { id := "A-VER-linux"
      kind := .version
      statement :=
        "版本前提：节点内核 ≥ 5.11（seccomp notify / user namespace 行为）、容器运行时\
         runc ≥ 1.1（userns 与 no-new-privileges 语义）、containerd ≥ 1.7、CNI 插件在\
         矩阵 `verified` 行内；seccomp `RuntimeDefault` profile 与 user namespace 的\
         内核行为是模型内事件的现实语义来源。矩阵外版本需要重新评审。"
      owner := "platform-security"
      evidence :=
        "E3 工具链证据：适配器包 `Compat.lean` 的 `seccompDefaultCapability`、\
         `seccompNotifyCapability`、`usernsCapability` 的版本门槛 + 节点运行时版本\
         清单 + 版本矩阵 `verified` 行。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.multitenant-container-cross-tenant-read"
        , "scenario.multitenant-container-cross-tenant-write"
        , "scenario.multitenant-container-shared-surface-controlled"
        , "scenario.multitenant-access-subset-granted"
        , "scenario.multitenant-no-ambient-authority" ] }
  , { id := "A-TCB-node"
      kind := .tcb
      statement :=
        "可信基：结论只覆盖 (1) 本包 10 个 Lean 文件（7 个模块 + 根入口 + Audit + 元文件），\
         import 范围内 `SecarchCore` + `SecarchIsolation` + `SecarchMediation` +\
         `SecarchCapability` + `SecarchAdapterK8s` + `SecarchAdapterContainer`（版本与\
         lock / manifest 一致）；(2) Lean 4.36.0 内核 + 标准库；(3) 生成审计结果的\
         `lake` 工具链。节点内核、容器运行时、CNI、kubelet、apiserver 的实现漏洞不在\
         可信基内，其风险由 A-DEPLOY-multitenant、A-VER-* 与 README「模型外内容」承担。"
      owner := "lean-core"
      evidence :=
        "E3 工具链证据：`lean-toolchain` 固定 leanprover/lean4:v4.36.0；依赖包 `.lake`\
         构建产物与 `lake-manifest.json`；`Audit.lean` 公理审计只允许 propext /\
         Classical.choice / Quot.sound 或「不依赖公理」。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "scenario.multitenant-k8s-cross-tenant-read"
        , "scenario.multitenant-k8s-cross-tenant-write"
        , "scenario.multitenant-k8s-shared-surface-controlled"
        , "scenario.multitenant-k8s-admission-default-deny"
        , "scenario.multitenant-k8s-no-admission-bypass"
        , "scenario.multitenant-k8s-complete-mediation"
        , "scenario.multitenant-container-cross-tenant-read"
        , "scenario.multitenant-container-cross-tenant-write"
        , "scenario.multitenant-container-shared-surface-controlled"
        , "scenario.multitenant-access-subset-granted"
        , "scenario.multitenant-no-ambient-authority"
        , "scenario.multitenant-all-properties" ] } ]

/-- 前提清单长度（8 条）。 -/
theorem premises_length : premises.length = 8 := rfl

/-- 每个前提都带完整字段（owner / evidence / validUntil 非空）。 -/
theorem premises_complete :
    premises.all
      (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty) = true :=
  rfl

/-- 前提 id 互不重复。 -/
theorem premise_ids_nodup : (premises.map (fun p => p.id)).Nodup := by
  decide

/-- 每条前提都声明了失效后果（`ifFalse` 非空）。 -/
theorem premises_have_ifFalse :
    premises.all (fun p => !p.ifFalse.isEmpty) = true := rfl

/-- 场景假设清单摘要（供 README / Pack 引用）。 -/
def premiseIds : List String := premises.map (fun p => p.id)

/-- 场景假设 id 清单与 `A-*` 命名一致。 -/
theorem premiseIds_eq :
    premiseIds =
      [ "A-THRESHOLD", "A-DEPLOY-multitenant", "A-MECH-isolation", "A-MECH-mediation"
      , "A-MECH-capability", "A-VER-kubernetes", "A-VER-linux", "A-TCB-node" ] :=
  rfl

end SecarchScenarioMultitenantAgent
