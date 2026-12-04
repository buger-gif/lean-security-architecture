import SecarchCore.Standard
import SecarchCore.Basic
import SecarchCore.Threats
import SecarchCore.Companions
import SecarchCore.Compat
import SecarchCore.Pack

/-!
# SecarchCore — 核心定理包入口

`SecarchCore` 提供所有安全定理包共用的迁移系统语言、威胁模型语言与证明组合定理。
本包不含具体机制的契约；具体机制见 `packs/theory/*`，真实组件绑定见 `packs/adapters/*`。
-/