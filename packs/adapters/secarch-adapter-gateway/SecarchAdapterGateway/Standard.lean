/-
  SecarchAdapterGateway.Standard
  =============================

  适配器包与 `SecarchCore.Standard` 之间的稳定契约层。

  本文件只把 SecarchCore 的公共类型在本包内重新导出（`abbrev` 别名），
  不引入新的类型定义，从而保证 Pack / Assumptions 中构造的 `Entry`、
  `Premise`、`PackMeta` 与核心包的类型定义一致（SPEC v1.3 §4）。
-/
import SecarchCore.Standard

namespace SecarchAdapterGateway

-- 格式版本（核心包当前为 "1.3"）
abbrev formatVersion : String := SecarchCore.formatVersion

-- 包元数据
abbrev PackMeta := SecarchCore.PackMeta

-- 组件与配置项
abbrev Component := SecarchCore.Component
abbrev ConfigItem := SecarchCore.ConfigItem

-- 版本约束
abbrev ConstraintKind := SecarchCore.ConstraintKind
abbrev VersionConstraint := SecarchCore.VersionConstraint

-- 结论状态与证据置信度
abbrev Status := SecarchCore.Status
abbrev Confidence := SecarchCore.Confidence
abbrev EvidenceSubject := SecarchCore.EvidenceSubject

-- 前提账本
abbrev PremiseKind := SecarchCore.PremiseKind
abbrev Premise := SecarchCore.Premise
abbrev PremiseRef := SecarchCore.PremiseRef

-- 条目
abbrev Entry := SecarchCore.Entry

end SecarchAdapterGateway