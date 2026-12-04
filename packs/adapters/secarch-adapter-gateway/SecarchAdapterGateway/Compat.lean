/-
  SecarchAdapterGateway.Compat
  ============================

  公开上游能力的**选型判断表**（`SecarchCore.Capability`）与三态裁决示例。

  规则（SPEC §8）：
  * 能力 id 取版本矩阵（`references/open-source-version-matrix.md`）的 verified 行；
  * `minVersion` / `check` / `fallback` 全部来自公开上游文档与官方 tag 证据；
  * 检查命令是真实可执行的部署侧命令（`envoy --version`、配置校验、`openssl`
    握手探测、`istioctl` 审计），不是模型内证明；
  * 版本矩阵中的 draft 行**不**进入本表，只在 README「待核实」中登记。

  本表对应矩阵 §2.4（网关）与 §2.7（密码学）中的 verified 行；核实日期
  2026-12-04。 -/
import SecarchCore
import SecarchAdapterGateway.Standard

open SecarchCore

namespace SecarchAdapterGateway

/-! ## 一、能力清单（真实 check 命令 + 降级/阻断） -/

/-- Istio 受支持版本线能力（单独命名以便正文引用）。 -/
def istioVersionCapability : Capability where
  id := "istio.version"
  component := "istio"
  minVersion := "1.32"
  check := "istioctl version；istioctl x precheck；对照官网支持矩阵"
  fallback := "未受支持版本 → blocked（不进入生产基线）；落后一条版本线 → 限时升级并降级评审"
  blocked := true
  note := "受支持版本线快照（2026-12-04）：1.32 当前，1.31/1.30 受支持，1.29 已 EOL；控制面/配置下发审计依赖"

/-- 网关适配器依赖的公开能力清单（7 条，全部来自版本矩阵 verified 行）。

    `blocked := true` 表示该能力缺失时不应上线（核心安全能力）；
    `blocked := false` 表示可降级但必须登记缺口。 -/
def capabilities : List Capability :=
  [ { id := "envoy.ext-authz"
      component := "envoy"
      minVersion := "1.6.0"
      check :=
        "envoy --version；envoy --mode validate -c <config>（配置含 envoy.filters.http.ext_authz）"
      fallback :=
        "不满足 → 在应用层做授权并登记旁路风险；核心 PEP 场景 blocked"
      blocked := true
      note :=
        "HTTP ext_authz 外部授权过滤器（gRPC/HTTP 授权）；v1.6.0 源码存在、v1.5.0 无；PEP/PDP 中介的核心依赖" }
  , { id := "envoy.jwt-authn"
      component := "envoy"
      minVersion := "1.7.0"
      check :=
        "envoy --version；envoy --mode validate -c <config>（配置含 envoy.filters.http.jwt_authn）"
      fallback := "不满足 → 在 ext_authz/应用层校验 JWT 并登记缺口"
      blocked := false
      note :=
        "JWT authentication filter；v1.7.0 proto 存在、v1.6.0 404；v3 配置自 1.15.0；矩阵 §3 U6：JWT 门槛按 1.7.0" }
  , { id := "envoy.ext-proc"
      component := "envoy"
      minVersion := "1.17.0"
      check :=
        "envoy --version；envoy --mode validate -c <config>（配置含 envoy.filters.http.ext_proc）"
      fallback := "不满足 → 用 ext_authz/Lua 降级并登记「改写能力缺失」"
      blocked := false
      note :=
        "ext_proc 外部处理过滤器（可编程请求/响应改写）；v1.17.0 proto 存在、v1.16.0 404；1.20 起 v3" }
  , { id := "envoy.mtls"
      component := "envoy"
      minVersion := "1.0.0"
      check :=
        "envoy --version；配置校验 require_client_certificate: true；openssl s_client -connect <host>:<port>"
      fallback := "不满足 → 单向 TLS 降级并登记身份伪造风险；不可用则 blocked"
      blocked := false
      note :=
        "mTLS（下游客户端证书校验 + 上游证书认证）；通道绑定 / chanBound 的部署侧载体" }
  , istioVersionCapability
  , { id := "tls13.rfc8446"
      component := "openssl"
      minVersion := "RFC 8446 (2018-08)"
      check := "openssl s_client -connect <host>:443 -tls1_3；openssl version"
      fallback := "不满足 → 仅 TLS 1.2 + 强套件降级并登记；核心链路不可用则 blocked"
      blocked := false
      note := "TLS 1.3 协议（RFC 8446，Standards Track，2018-08）" }
  , { id := "tls13.aead"
      component := "openssl"
      minVersion := "RFC 8446 §9.1；AEAD 框架 RFC 5116"
      check :=
        "抓取握手 openssl s_client -tls1_3 输出套件；禁用非 AEAD 套件做负例"
      fallback := "不满足 → 不可上线（明文/非 AEAD 套件不可用于安全链路）"
      blocked := true
      note := "TLS 1.3 强制 AEAD 套件（AES-GCM / ChaCha20-Poly1305）" } ]

/-! ## 二、三态裁决示例（applicable / degraded / noGo） -/

/-- 全部能力检查通过 → 全表 `applicable`。 -/
def allCapabilitiesOk (_id : String) : Bool := true

/-- JWT filter 缺失（其余通过）→ 全表 `degraded`。 -/
def jwtFilterMissing (id : String) : Bool := id != "envoy.jwt-authn"

/-- Istio 版本线不受支持（其余通过）→ 全表 `noGo`（blocked 能力失败）。 -/
def istioUnsupported (id : String) : Bool := id != "istio.version"

/-- 三态裁决：全部通过时 `overall = applicable`。 -/
theorem gateway_compat_applicable :
    SecarchCore.overall capabilities allCapabilitiesOk = .applicable := by
  decide

/-- 三态裁决：非 blocked 能力缺失时降级为 `degraded`。 -/
theorem gateway_compat_degraded :
    SecarchCore.overall capabilities jwtFilterMissing = .degraded := by
  decide

/-- 三态裁决：blocked 能力缺失时 `noGo`。 -/
theorem gateway_compat_noGo :
    SecarchCore.overall capabilities istioUnsupported = .noGo := by
  decide

/-- 用通用引理给出 `noGo` 的构造性证据：`istio.version` 在清单中且其检查为
    阻断项。 -/
theorem gateway_compat_noGo_constructive :
    SecarchCore.overall capabilities istioUnsupported = .noGo :=
  SecarchCore.noGo_of_mem
    (c := istioVersionCapability)
    (by simp [capabilities])
    (by decide)

end SecarchAdapterGateway