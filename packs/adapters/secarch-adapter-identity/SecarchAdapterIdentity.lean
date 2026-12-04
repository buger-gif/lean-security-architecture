import SecarchAdapterIdentity.Standard
import SecarchAdapterIdentity.Model
import SecarchAdapterIdentity.Snapshot
import SecarchAdapterIdentity.ConfigMatches
import SecarchAdapterIdentity.Theorems
import SecarchAdapterIdentity.Companions
import SecarchAdapterIdentity.Assumptions
import SecarchAdapterIdentity.Compat
import SecarchAdapterIdentity.Pack

/-!
# SecarchAdapterIdentity — OIDC / JWT 身份认证适配器定理包

本包把 `SecarchTrustBoundary`（信任边界线）的转换期不变量实例化到一组公开标准
（OpenID Connect Core 1.0、RFC 7519 JWT、RFC 7517 JWKS、RFC 8446 TLS 1.3）描述的
身份认证方案上，不绑定任何厂商或具体 IdP 实现。

模块入口：标准类型别名 → 身份模型 → 参考配置样例 → 配置匹配证明 → 前提账本 →
兼容性清单 → 实例化定理 → 伴随对照定理 → 包清单。
-/
