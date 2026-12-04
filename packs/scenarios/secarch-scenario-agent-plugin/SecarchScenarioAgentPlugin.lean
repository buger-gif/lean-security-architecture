import SecarchScenarioAgentPlugin.Standard
import SecarchScenarioAgentPlugin.TM
import SecarchScenarioAgentPlugin.Coverage
import SecarchScenarioAgentPlugin.Scenario
import SecarchScenarioAgentPlugin.Assumptions
import SecarchScenarioAgentPlugin.Pack

/-!
# SecarchScenarioAgentPlugin

场景包入口：**agent 插件运行时 / 工具执行面** 的威胁模型 + 覆盖性 + 端到端结论。

* `TM.lean`：5 类公开标准威胁向量（提示注入越权调用、未挂钩表面、插件逃逸、
  权限放大、环境权限），每条给出 `captured` 证明；
* `Coverage.lean`：`ThreatModelCovers Step tm` 覆盖性定理 + 逐向量论证 + 非空洞性见证；
* `Scenario.lean`：6 条端到端定理（hook 完整性 / 无未中介副作用 / 不可逃逸 /
  效果有界 / 访问最小 / 无环境权限）；
* `Assumptions.lean`：场景级未证前提账本（A-THRESHOLD、A-TM-coverage、
  A-DEPLOY-agent-runtime、A-MECH-hook、A-MECH-capability、A-TCB-runtime）；
* `Pack.lean`：6 条 `layer := "scenario"` 的 `Entry`；
* `Audit.lean`：公理审计清单。

依赖（只读取，不修改）：`packs/core`、`packs/theory/secarch-hook`、
`packs/theory/secarch-capability`、`packs/adapters/secarch-adapter-agentplugin`。
-/