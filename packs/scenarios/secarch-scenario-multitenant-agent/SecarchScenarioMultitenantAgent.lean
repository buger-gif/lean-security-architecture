import SecarchScenarioMultitenantAgent.Standard
import SecarchScenarioMultitenantAgent.TM
import SecarchScenarioMultitenantAgent.Coverage
import SecarchScenarioMultitenantAgent.Scenario
import SecarchScenarioMultitenantAgent.Assumptions
import SecarchScenarioMultitenantAgent.Pack

/-!
# SecarchScenarioMultitenantAgent

场景包入口：**线上多租户 agent 平台**（租户共享 Kubernetes 集群与节点、agent
运行时跑在容器里、工具执行面经 Kubernetes admission / NetworkPolicy / RBAC 与
容器隔离约束）的威胁模型 + 覆盖性 + 端到端结论。

* `TM.lean`：组合状态/事件（`ScenarioState` = K8s 集群状态 × 容器运行时状态），
  10 类公开标准威胁向量（跨租户读/写、admission 绕过、网络策略绕过、容器逃逸后
  横向移动、资源上界突破、能力放大/借用），每条给出 `Captured` 证明；
* `Coverage.lean`：`ThreatModelCovers ScenarioStep tm` 覆盖性定理 + 逐向量论证；
* `Scenario.lean`：11 条端到端定理 + 1 条聚合定理，用 k8s 与 container 适配器
  的实例化定理重包装（`hMech` / `hCover` 保留），保留攻击闭包形状；
* `Assumptions.lean`：场景级前提账本（A-THRESHOLD、A-DEPLOY-multitenant、
  A-MECH-isolation/mediation/capability、A-VER-kubernetes/linux、A-TCB-node）；
* `Pack.lean`：18 条 `layer := "scenario"` 的 `Entry`（11 端到端 + 6 实例化重包装 + 1 聚合）；
* `Audit.lean`：104 条定理的公理审计清单。

依赖（只读取，不修改）：`packs/core`、`packs/theory/secarch-isolation`、
`packs/theory/secarch-mediation`、`packs/theory/secarch-capability`、
`packs/adapters/secarch-adapter-k8s`、`packs/adapters/secarch-adapter-container`。
-/
