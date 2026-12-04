import SecarchScenarioAgentPlugin.Standard

/-!
# SecarchScenarioAgentPlugin.Pack — 场景包条目清单

本文件声明场景包元数据（`pack`）与对外条目（`entries`）：每条 `Entry` 把一个
**真实存在**的端到端定理登记为场景层结论（`layer := "scenario"`）。

条目 = 结论 + 前提 + 可满足性 / 反例见证：

* `premises` 把定理的三个前提绑定到假设账本条目：
  `hMech` → 适配器机制正确性（A-MECH-hook / A-MECH-capability），
  `hCfg` → 配置匹配（由适配器已证常量给出，入口在 A-DEPLOY-agent-runtime），
  `hCover` → 场景威胁覆盖（A-TM-coverage）；
* `satisfiableBy` 给出前提可满足的 Lean 见证（非空洞性）；
* `discriminates` 给出放宽配置后结论失效的 Lean 反例（前提必要性）。

条目 id 形如 `scenario.agent-plugin-<性质>`；`theoremName` 必须是本包真实定理
（check_packs 的 P0.5 会逐个 `#check`）。
-/

namespace SecarchScenarioAgentPlugin

/-- 场景包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-scenario-agent-plugin"
    title := "Secarch Scenario — Agent Plugin Runtime / Tool Execution Surface"
    version := "0.1.0"
    categories := ["agent-security", "runtime-hooks", "access-control"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "模型外实现漏洞：宿主内核、agent 运行时、插件沙箱、MCP / LLM 实现的具体漏洞不在本包证明范围（由部署前提 A-DEPLOY-agent-runtime 与实现层评审覆盖）。"
      , "提示注入语义不在 Lean 内形式化：本包只建模提示注入触发的效果路径（越权工具调用迁移），不建模 LLM 对注入内容的语义解析与行为倾向。"
      , "威胁模型完备性是假设：`tm` 的 5 类向量覆盖是威胁建模评审结论（A-THRESHOLD），不是 Lean 定理；不可捕获的攻击被排除在 `tm` 之外。"
      , "MechanismCorrect / ConfigMatches 是转移前提：结论在「机制正确性 + 配置匹配」前提下成立，二者的证明在适配器包，部署维持由 A-MECH-* / A-DEPLOY-agent-runtime 登记。" ] }

/-- 场景包对外条目（6 条端到端结论，覆盖 hook 组与 capability 组）。 -/
def entries : List Entry :=
  [ { id := "scenario.agent-plugin-hook-completeness"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_completeness"
      layer := "scenario"
      category := "runtime-hooks"
      statement :=
        "在场景威胁模型 `tm`（5 类攻击）下，agent 插件运行时对所有效果事件都经过已注册的\
         hook 点（hook 完整性）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-hook", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.unhooked-surface-hookpoint-widening"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.agent-plugin-no-unmediated-effect"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_no_unmediated_effect"
      layer := "scenario"
      category := "runtime-hooks"
      statement :=
        "在场景威胁模型 `tm` 下，不存在不经 hook 中介的效果事件（无未中介副作用）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-hook", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.unhooked-surface-hookpoint-widening"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.agent-plugin-escape-impossible"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_escape_impossible"
      layer := "scenario"
      category := "runtime-hooks"
      statement :=
        "在场景威胁模型 `tm` 下，不存在绕过 hook 中介的效果路径（插件不可逃逸 / 沙箱不可绕过）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-hook", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.unhooked-surface-hookpoint-widening"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.agent-plugin-effect-bounded"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_effect_bounded"
      layer := "scenario"
      category := "runtime-hooks"
      statement :=
        "在场景威胁模型 `tm` 下，每个效果都落在配置允许的中介面内且被 hook 允许（效果有界）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-hook", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_mechanism_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_hook_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.unhooked-surface-hookpoint-widening"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.agent-plugin-access-subset-granted"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_access_subset_granted"
      layer := "scenario"
      category := "access-control"
      statement :=
        "在场景威胁模型 `tm` 下，每次工具调用使用的权限都属于调用主体当前持有的权限（访问最小）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-capability", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" }
  , { id := "scenario.agent-plugin-no-ambient-authority"
      theoremName := "SecarchScenarioAgentPlugin.scenario_agent_plugin_no_ambient_authority"
      layer := "scenario"
      category := "access-control"
      statement :=
        "在场景威胁模型 `tm` 下，机制认可的权限都是主体显式持有的权限，没有环境权限来源（无 ambient authority）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-THRESHOLD", "A-TM-coverage", "A-DEPLOY-agent-runtime", "A-MECH-capability", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host", "plugin-sandbox"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-DEPLOY-agent-runtime", binder := "hCfg" }
        , { premiseId := "A-TM-coverage", binder := "hCover" } ]
      satisfiableBy := some "SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_premises_satisfiable"
      discriminates := ["SecarchScenarioAgentPlugin.scenario_agent_plugin_capability_config_discriminator"]
      threatModel :=
        [ "agent.prompt-injection-privileged-tool-call"
        , "agent.plugin-escape-via-host-spawn"
        , "agent.privilege-borrowing-cross-principal"
        , "agent.ambient-authority-tool-call" ]
      source := "SecarchScenarioAgentPlugin/Scenario.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按层过滤条目。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun entry => entry.layer = layer)

/-- 按 category 分组的条目 id 索引。 -/
def categoryIndex : List (String × List String) :=
  [ ("runtime-hooks",
      [ "scenario.agent-plugin-hook-completeness"
      , "scenario.agent-plugin-no-unmediated-effect"
      , "scenario.agent-plugin-escape-impossible"
      , "scenario.agent-plugin-effect-bounded" ])
  , ("access-control",
      [ "scenario.agent-plugin-access-subset-granted"
      , "scenario.agent-plugin-no-ambient-authority" ]) ]

/-- 场景条目全部登记为 scenario 层。 -/
theorem entries_all_scenario : (entriesIn "scenario").length = 6 := rfl

/-- 条目 id 引用格式示例（`PackMeta.cite` 语义）。 -/
example : pack.cite "scenario.agent-plugin-hook-completeness" =
    "secarch-scenario-agent-plugin@0.1.0#scenario.agent-plugin-hook-completeness" := rfl

end SecarchScenarioAgentPlugin