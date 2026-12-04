import SecarchTrustBoundary.Standard
import SecarchTrustBoundary.Interface
import SecarchTrustBoundary.Model
import SecarchTrustBoundary.Theorems.TrustBoundary
import SecarchTrustBoundary.Threats
import SecarchTrustBoundary.Companions
import SecarchTrustBoundary.Pack

/-!
# SecarchTrustBoundary — 信任边界理论包

信任边界（trust boundary）理论包：认证与通道绑定、令牌语境绑定、重放不可能、
委托混淆（confused deputy）不可能。模型化的安全目标是：认证后的身份不能跨通道、
跨语境复用，一次性凭证不能被重放，代表他人行事必须有显式授权。

包契约见 `packs/SPEC.md`；条目元数据见 `SecarchTrustBoundary/Pack.lean`；
假设账本与已知限制见 `README.md` 与 `Pack.lean` 中的 `premises`。
-/
