import SecarchCore.Standard

/-!
# SecarchTrustBoundary.Standard — 元数据类型别名

定理包格式 v1.3 的元数据结构唯一事实源是 `SecarchCore.Standard`
（`packs/core/SecarchCore/Standard.lean`）。本文件只做别名，不重复定义结构。
-/

namespace SecarchTrustBoundary

/-- 本包实现的定理包格式版本。 -/
def formatVersion : String := SecarchCore.formatVersion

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

end SecarchTrustBoundary