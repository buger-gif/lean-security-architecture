import SecarchScenarioAgentPlugin.Standard

/-!
# SecarchScenarioAgentPlugin.Assumptions — 场景级前提登记

本文件登记场景包**未在 Lean 中证明**的前提（对应 `packs/SPEC.md` §9 与根
`AGENTS.md` R3：任何不在 Lean 中证明的内容必须进假设账本，含 owner、证据、
有效期、失效后果）。

字段语义：

* `owner`：负责维持 / 复核该前提的角色（组织角色，不是个人）；
* `evidence`：证明等级与证据位置（E1 形式化证明 / E2 工程证据 / E3 工具链证据）；
* `validUntil`：前提失效日期，过期必须复核；
* `ifFalse`：该前提不成立时受影响的 `Pack.lean` 条目 id；
* `component`：涉及的外部组件版本（仅版本类前提）。

场景包与适配器包的分工：**机制正确性与配置匹配的 Lean 证明在适配器包**
（`packs/adapters/secarch-adapter-agentplugin/`，其 `Assumptions.lean` 的
A-MECH-hook / A-MECH-capability 等已登记），本场景包只登记「把这些机制证据
绑定到本场景威胁模型」所需的场景级 attestation，不重复登记实现层数字证书。
-/

namespace SecarchScenarioAgentPlugin

set_option maxRecDepth 10000

/-- 场景级前提清单。 -/
def premises : List Premise :=
  [ { id := "A-THRESHOLD"
      kind := .hypothesis
      statement :=
        "场景威胁模型完备性：本场景 `TM.tm` 的 5 类攻击（提示注入导致的越权工具调用、\
         未挂钩表面的副作用（模型内可表达的注册迁移）、插件逃逸 / 沙箱绕过、权限放大 /\
         借用宿主权限、能力环境权限）对「agent 运行时 + 插件沙箱 + 工具执行面」部署拓扑\
         是**足够**的威胁覆盖；未被纳入的类别（提示注入的语义内容、插件供应链、宿主内核 /\
         运行时实现漏洞、直接 syscall 网络 / 文件写入）已作为模型外内容显式登记并在\
         A-DEPLOY-agent-runtime 中由部署前提覆盖。完备性不是 Lean 定理，属威胁建模评审\
         结论（OWASP LLM Top 10 2025 + MITRE ATT&CK / ATLAS 对照评审）。"
      owner := "threat-model-review"
      evidence :=
        "E2 工程证据：威胁建模评审记录（威胁向量表 + 覆盖性论证 + 模型外内容清单，见\
         本包 README「威胁模型」与「模型外内容」两节）；评审对象为公开标准，不绑定厂商。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.agent-plugin-hook-completeness"
        , "scenario.agent-plugin-no-unmediated-effect"
        , "scenario.agent-plugin-escape-impossible"
        , "scenario.agent-plugin-effect-bounded"
        , "scenario.agent-plugin-access-subset-granted"
        , "scenario.agent-plugin-no-ambient-authority" ] }
  , { id := "A-TM-coverage"
      kind := .hypothesis
      statement :=
        "威胁模型捕获假设：`TM.tm` 中每个向量的 `attack` 谓词完整刻画了该攻击类在适配器\
         模型状态 / 事件上的**全部**现实迁移形态；因此 `Coverage.coverage :\
         ThreatModelCovers Step tm` 的 Lean 证明（attack ⊆ Step）可以代表场景覆盖性，\
         而不是只覆盖了攻击类的一个子形态。该假设支撑覆盖性论证的「代表性」部分。"
      owner := "threat-model-review"
      evidence :=
        "E2 工程证据：逐向量覆盖性论证（`Coverage.lean` 模块注释 + README 覆盖性论证表）；\
         攻击谓词只使用适配器 `State` / `Event` 字段，评审确认每个攻击类在模型字母表内的\
         全部可达形态都被对应谓词包含。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.agent-plugin-hook-completeness"
        , "scenario.agent-plugin-no-unmediated-effect"
        , "scenario.agent-plugin-escape-impossible"
        , "scenario.agent-plugin-effect-bounded"
        , "scenario.agent-plugin-access-subset-granted"
        , "scenario.agent-plugin-no-ambient-authority" ] }
  , { id := "A-DEPLOY-agent-runtime"
      kind := .config
      statement :=
        "部署约束：目标 agent 插件运行时满足 (1) 插件白名单——只有清单内插件可被加载且\
         只能经 `ToolOp` 暴露的工具接口执行副作用；(2) fail-closed 配置——hook 未知事件\
         默认 deny、`escapePolicy = .failClosed`、工具钩子面覆盖 fs / proc / ipc（对应\
         `strictHookConfig`）；(3) 运行时版本——宿主运行时与工具沙箱版本在兼容矩阵内，\
         插件无直接网络 / 文件系统访问（工具执行面是唯一副作用出口）；(4) 能力初始配置\
         与快照一致（`minimalCapabilityConfig`，`ambientCaps = []`）。\
         该前提把模型内的「中介面」绑定到真实部署；模型外实现漏洞因此被部署评审覆盖。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：部署基线与配置审计记录（插件白名单清单、fail-closed 配置项截图 /\
         声明式配置、运行时版本矩阵、工具面清单）；纳入发布门禁。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.agent-plugin-hook-completeness"
        , "scenario.agent-plugin-no-unmediated-effect"
        , "scenario.agent-plugin-escape-impossible"
        , "scenario.agent-plugin-effect-bounded"
        , "scenario.agent-plugin-access-subset-granted"
        , "scenario.agent-plugin-no-ambient-authority" ] }
  , { id := "A-MECH-hook"
      kind := .mechanism
      statement :=
        "hook 机制正确性前提（场景 attestation）：适配器包已证\
         `hookMechanismCorrect : SecarchHook.MechanismCorrect hookMechanism strictHookConfig`\
         与 `hookConfigMatches : SecarchHook.ConfigMatches hookMechanism strictHookConfig`；\
         本场景 attestation 声明：场景威胁模型 `tm` 下，适配器 hook 机制正是本场景部署\
         拓扑（agent 运行时 + 插件沙箱 + 工具执行面）的 hook 实现模型，其「机制正确性」\
         的转移前提（MechanismCorrect 的 `step_mediated` 等字段）在部署中由\
         A-DEPLOY-agent-runtime 的 fail-closed 配置与插件白名单维持。Lean 侧只消费适配器\
         已证的定理，不重新证明实现正确性。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：适配器包 `hookMechanismCorrect` / `hookConfigMatches` 的 Lean 证明\
         （`SecarchAdapterAgentPlugin/Model.lean` / `ConfigMatches.lean`，A 级形式化证据放在\
         适配器包）+ 本场景部署 attestation（A-DEPLOY-agent-runtime）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.agent-plugin-hook-completeness"
        , "scenario.agent-plugin-no-unmediated-effect"
        , "scenario.agent-plugin-escape-impossible"
        , "scenario.agent-plugin-effect-bounded" ] }
  , { id := "A-MECH-capability"
      kind := .mechanism
      statement :=
        "capability 机制正确性前提（场景 attestation）：适配器包已证\
         `capMechanismCorrect : SecarchCapability.MechanismCorrect capMechanism\
         minimalCapabilityConfig` 与 `capabilityConfigMatches :\
         SecarchCapability.ConfigMatches capMechanism minimalCapabilityConfig`；本场景\
         attestation 声明该能力机制模型对应部署中的工具授权 / 插件能力接口，且\
         `MechanismCorrect` 的转移前提（使用 ⊆ 持有、无环境权限）由部署配置与工具接口\
         维持。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：适配器包 `capMechanismCorrect` / `capabilityConfigMatches` 的 Lean\
         证明 + 部署 attestation（工具授权接口与能力配置审计）。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "scenario.agent-plugin-access-subset-granted"
        , "scenario.agent-plugin-no-ambient-authority" ] }
  , { id := "A-TCB-runtime"
      kind := .tcb
      statement :=
        "可信基：结论只覆盖 (1) 本包 7 个 Lean 文件，import 范围内\
         `SecarchCore` + `SecarchHook` + `SecarchCapability` + `SecarchAdapterAgentPlugin`\
         （依赖包版本与 lock / manifest 一致）；(2) Lean 4.36.0 内核 + 标准库；(3) 生成\
         审计结果的 `lake` 工具链。宿主内核、agent 运行时、插件沙箱、LLM 推理服务的实现\
         不在可信基内，其风险由 A-DEPLOY-agent-runtime 与 README「模型外内容」承担。"
      owner := "lean-core"
      evidence :=
        "E3 工具链证据：`lean-toolchain` 固定 leanprover/lean4:v4.36.0；依赖包 `.lake`\
         构建产物与 `lake-manifest.json`；`Audit.lean` 公理审计只允许 propext /\
         Classical.choice / Quot.sound 或「不依赖公理」。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "scenario.agent-plugin-hook-completeness"
        , "scenario.agent-plugin-no-unmediated-effect"
        , "scenario.agent-plugin-escape-impossible"
        , "scenario.agent-plugin-effect-bounded"
        , "scenario.agent-plugin-access-subset-granted"
        , "scenario.agent-plugin-no-ambient-authority" ] } ]

/-- 前提清单非空。 -/
theorem premises_length : premises.length = 6 := rfl

/-- 每个场景级前提都带完整字段（owner / evidence / validUntil 非空）。 -/
theorem premises_complete :
    premises.all (fun p => !p.owner.isEmpty && !p.evidence.isEmpty && !p.validUntil.isEmpty) = true :=
  rfl

/-- 前提清单的 id 互不重复。 -/
theorem premise_ids_nodup :
    (premises.map (fun p => p.id)).Nodup := by
  decide

end SecarchScenarioAgentPlugin