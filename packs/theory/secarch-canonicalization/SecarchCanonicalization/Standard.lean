import SecarchCore.Standard

/-!
# SecarchCanonicalization.Standard — 定理包标准元数据类型别名

元数据结构的唯一事实源是 `SecarchCore.Standard`（`packs/core/SecarchCore/Standard.lean`）。
本文件只做别名，不重复定义结构（`packs/SPEC.md` §4）。
-/

namespace SecarchCanonicalization

abbrev formatVersion : String := SecarchCore.formatVersion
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

end SecarchCanonicalization
