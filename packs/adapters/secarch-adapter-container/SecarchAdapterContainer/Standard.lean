import SecarchCore.Standard

/-!
# SecarchAdapterContainer.Standard — 元数据类型别名

元数据结构的唯一事实源是 `SecarchCore.Standard`（`packs/core/SecarchCore/Standard.lean`）。
本文件只做别名，不重复定义结构（见 `packs/SPEC.md` §4），保证
`secarch-adapter-container` 的包清单、条目、前提账本与 core 使用同一套 v1.3 格式。
-/

namespace SecarchAdapterContainer

/-- 本包声明的定理包格式版本（与核心包一致）。 -/
abbrev formatVersion : String := SecarchCore.formatVersion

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

end SecarchAdapterContainer