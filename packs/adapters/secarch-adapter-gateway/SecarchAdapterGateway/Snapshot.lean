/-
  SecarchAdapterGateway.Snapshot
  ==============================

  三份**公开配置样例**（只用公开文档可查的字段，不写任何真实部署）。

  样例与真实字段的对应（公开文档）：
  * `ext_authz`：HTTP 过滤器 `envoy.filters.http.ext_authz`，路由级开启后每个请求
    先做外部授权；未命中/失败时的默认行为由部署策略决定（本模型里 `defaultDeny`
    投影「未命中策略是否拒绝」，`pepEnabled` 投影「路由上是否启用 ext_authz」）。
    https://www.envoyproxy.io/docs/envoy/latest/configuration/http/http_filters/ext_authz_filter
  * `jwt_authn`：HTTP 过滤器 `envoy.filters.http.jwt_authn`，provider 的 `issuer` /
    `audiences`；`max_token_age` 类时龄约束。算法白名单字段的公开口径随版本演进
    （见 README 选型表 `envoy.jwt-authn` 行与本文件下方 source 标注），不确定处
    标 draft 并在 README「待核实」登记。
    https://github.com/envoyproxy/envoy/blob/v1.7.0/api/envoy/config/filter/http/jwt_authn/v2alpha/config.proto
  * `ext_proc`：`envoy.filters.http.ext_proc`（可编程请求/响应改写），本模型不建模
    改写细节，只登记能力门槛（见 `Compat`）。
  * mTLS：`require_client_certificate: true`（下游客户端证书校验）。
    https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/security/ssl

  来源状态：`envoy.ext-authz`、`envoy.jwt-authn`、`envoy.ext-proc`、`envoy.mtls`
  在版本矩阵中为 verified（minVersion 见 `Compat`）；配置字段级细节中
  `allowed_algorithms` / `max_token_age` 的公开字段名为 draft（待核实），
  只用于配置样例与 README，不作为任何 modelChecked 条目的能力门槛。
-/
import SecarchAdapterGateway.Model

namespace SecarchAdapterGateway

/-! ## 策略表（两个严格样例共用同一策略，只有算法配置不同） -/

/-- 基线策略表：动作 1（读）允许、动作 2（写）显式拒绝、其它动作未命中
    （交给 `defaultDeny` 决定，严格样例中为拒绝）。 -/
def baselinePolicy (r : SecarchMediation.Request) : Option SecarchMediation.Decision :=
  if r.action = 1 then some .allow
  else if r.action = 2 then some .deny
  else none

/-! ## 样例 1：strictBaseline（RS256 严格基线） -/

/-- 严格基线：`ext_authz` 强制、默认拒绝、JWT 必验、只允许 RS256、短有效期。

    真实字段对照：`ext_authz` 在路由上启用（`pepEnabled := true`）；PDP 未命中
    默认拒绝（`defaultDeny := true`）；`jwt_authn` provider 的 `issuer` /
    `audiences`；`allowed_algorithms` 仅 RS256；`max_token_age` 300 秒。 -/
def strictBaseline : GatewayConfig where
  pdpPolicy := baselinePolicy
  defaultDeny := true
  pepEnabled := true
  jwtRequired := true
  issuer := "auth.example.internal"
  audience := "api.example.com"
  allowedAlgs := ["RS256"]
  selectedAlg := "RS256"
  maxTokenAge := 300

/-! ## 样例 2：agileEs256（算法敏捷性样本） -/

/-- 算法敏捷性样本：与 `strictBaseline` **同一策略、同一状态机、同一证明代码**，
    只把 `jwt_authn` 的算法白名单与选定算法换成 ES256。

    用途：`ConfigMatches` 与实例化定理对两份配置各证一次（见 `ConfigMatches` /
    `Companions`），展示「换算法不改代码」；`Theorems` 中的实例化定理对
    `strictBaseline` 与 `agileEs256` 分别给出。 -/
def agileEs256 : GatewayConfig where
  pdpPolicy := baselinePolicy
  defaultDeny := true
  pepEnabled := true
  jwtRequired := true
  issuer := "auth.example.internal"
  audience := "api.example.com"
  allowedAlgs := ["ES256"]
  selectedAlg := "ES256"
  maxTokenAge := 300

/-! ## 样例 3：laxNoAuthz（反例样例） -/

/-- 宽松样例（**反例**）：路由上未启用 `ext_authz`（`pepEnabled := false`）、
    不做默认拒绝（`defaultDeny := false`）、JWT 不强制（`jwtRequired := false`）、
    `max_token_age` 未设置（`maxTokenAge := 0` 投影「不设时龄上限」）、
    audience 回落到 issuer（`audiences` 未配置时的过宽行为）。

    该样例用于 `ConfigMatches` 的**不匹配反例定理**：它不满足
    `SecarchMediation.ConfigMatches`（defaultDeny / pepEnabled 均不满足），
    也不满足 `SecarchTrustBoundary.ConfigMatches`（`maxTokenAge` 非正）。
    它**不是**推荐部署基线。 -/
def laxNoAuthz : GatewayConfig where
  pdpPolicy := baselinePolicy
  defaultDeny := false
  pepEnabled := false
  jwtRequired := false
  issuer := "auth.example.internal"
  audience := "auth.example.internal"
  allowedAlgs := ["RS256"]
  selectedAlg := "RS256"
  maxTokenAge := 0

end SecarchAdapterGateway