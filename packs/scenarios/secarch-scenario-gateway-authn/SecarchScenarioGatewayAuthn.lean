import SecarchScenarioGatewayAuthn.Standard
import SecarchScenarioGatewayAuthn.TM
import SecarchScenarioGatewayAuthn.Coverage
import SecarchScenarioGatewayAuthn.Scenario
import SecarchScenarioGatewayAuthn.Assumptions
import SecarchScenarioGatewayAuthn.Pack

/-!
# SecarchScenarioGatewayAuthn

场景包入口：**公开标准的「API 网关 + 统一身份认证」架构场景**的威胁模型 +
覆盖性 + 端到端结论。外网请求经 Envoy 类网关做认证（JWT/OIDC、mTLS）与授权
（ext_authz，默认拒绝），后端服务只信任网关转发的身份上下文；IdP 签发/校验
令牌（RS256/ES256 可换）。不绑定厂商。

* `TM.lean`：9 类公开标准威胁向量（令牌伪造、跨受众/签发方重放、过期令牌、
  跨通道重放、confused deputy、授权旁路、算法降级/混淆、IdP 越权签发、
  凭据跨通道），每条给出 `attack` 与 `captured` 证明；
* `Coverage.lean`：`ThreatModelCovers Step tm` 覆盖性定理 + 逐向量论证；
* `Scenario.lean`：≥8 条端到端定理（中介四性质 / 信任边界四性质 / 算法敏捷性）
  + 聚合定理；
* `Assumptions.lean`：场景级未证前提账本；
* `Pack.lean`：`layer := "scenario"` 的 `Entry`；
* `Audit.lean`：公理审计清单。

依赖（只读取，不修改）：`packs/core`、`packs/theory/secarch-mediation`、
`packs/theory/secarch-trust-boundary`、`packs/adapters/secarch-adapter-gateway`、
`packs/adapters/secarch-adapter-identity`。
-/
