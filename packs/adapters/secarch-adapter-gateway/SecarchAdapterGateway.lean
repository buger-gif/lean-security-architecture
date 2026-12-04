/-
  SecarchAdapterGateway
  =====================

  公开标准 API 边缘网关（Envoy 类）适配器包入口。

  本包把 `secarch-mediation` 与 `secarch-trust-boundary` 两个理论包的抽象模型
  实例化到公开文档描述的 Envoy 网关请求路径上：

  * 中介面：`ext_authz`（PEP）× PDP 策略 → 路由/上游效果；
  * 信任边界面：`jwt_authn` 认证、`allowed_algorithms` 语境校验、nonce/序号
    重放防护、代表调用与显式授权。

  本包只建模公开文档描述的行为，不建模任何真实部署，也不声称任何真实网关
  已通过测试。见 README 的假设账本、算法敏捷性说明与已知限制。
-/
import SecarchAdapterGateway.Standard
import SecarchAdapterGateway.Model
import SecarchAdapterGateway.Snapshot
import SecarchAdapterGateway.ConfigMatches
import SecarchAdapterGateway.Assumptions
import SecarchAdapterGateway.Compat
import SecarchAdapterGateway.Theorems
import SecarchAdapterGateway.Companions
import SecarchAdapterGateway.Pack