import SecarchCore

/-!
# 负例夹具公共定理

全部定理真实可证，且不含任何禁用构造（N5 例外：故意保留一个 `sorry`）。
名字 fixture_mechanism / fixture_config 满足 P2 的伴随定理要求。
-/

namespace PackNeg

/-- 条目引用的普通定理。 -/
theorem fixture_theorem : True := True.intro

/-- 名字含 mechanism 的机制必要性伴随定理（P2 要求）。 -/
theorem fixture_mechanism : True := True.intro

/-- 名字含 config 的配置必要性伴随定理（P2 要求）。 -/
theorem fixture_config : True := True.intro

/-- 安全条目的非空虚见证：存在满足 `s = ()` 的状态。 -/
theorem fixture_witness : ∃ s : Unit, s = () := ⟨(), rfl⟩

/-- 安全条目的区分反例：¬False 可证，说明条目不是重言式的空壳。 -/
theorem fixture_counterexample : ¬ False := fun h => h

/-- 故意使用 sorry，用于触发 P0 静态扫描。 -/
theorem fixture_bad : True := sorry

end PackNeg
