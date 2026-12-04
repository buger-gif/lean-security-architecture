import SecarchCore.Standard

/-!
# SecarchCapability.Standard — 定理包格式 v1.3 的元数据别名

本文件只做别名：定理包元数据结构的唯一事实源是 `SecarchCore.Standard`，本包不重复定义。
`PackMeta`、`Entry`、`Premise` 等结构在 `SecarchCore` 中定义，本包通过类型别名引用。
格式版本（`formatVersion`）严格等于核心包声明的 v1.3。
-/

namespace SecarchCapability

/-- 本包声明的定理包格式版本（与核心包一致）。 -/
def formatVersion : String := SecarchCore.formatVersion

/-! ## 元数据结构别名 -/

abbrev PackMeta := SecarchCore.PackMeta
abbrev Component := SecarchCore.Component
abbrev ConfigItem := SecarchCore.ConfigItem
abbrev ConstraintKind := SecarchCore.ConstraintKind
abbrev VersionConstraint := SecarchCore.VersionConstraint
abbrev Status := SecarchCore.Status
abbrev Confidence := SecarchCore.Confidence
abbrev EvidenceSubject := SecarchCore.EvidenceSubject
abbrev PremiseKind := SecarchCore.PremiseKind
abbrev Premise := SecarchCore.Premise
abbrev PremiseRef := SecarchCore.PremiseRef
abbrev Entry := SecarchCore.Entry

end SecarchCapability