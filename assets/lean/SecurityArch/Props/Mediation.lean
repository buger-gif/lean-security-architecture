import SecurityArch.Basic.Trace

namespace SecurityArch

/-!
# 完全中介与授权安全

这一组定理回答："系统里有没有绕过授权检查的路径？"
-/

/-- 任何一步迁移都自带授权前提。 -/
theorem step_authorized {s s' e} (h : Step s e s') : Authorized s e := by
  cases h <;> assumption

/-- 不存在"未授权但成功"的迁移。 -/
theorem no_unauthorized_step {s s' e} (h : Step s e s') : ¬ (¬ Authorized s e) := by
  intro hna
  exact hna (step_authorized h)

/-- 读操作不改变数据（只读性的最小陈述）。 -/
theorem read_preserves_data {s s' : State} {p : Principal} {r : Resource}
    (h : Step s (.read p r) s') : s'.data = s.data := by
  cases h
  rfl

/-- 写操作只改变目标资源，其他资源保持不变。 -/
theorem write_changes_only_target {s : State} {r : Resource} {v : String}
    (x : Resource) (hx : x ≠ r) :
    (setData s r (some v)).data x = s.data x := by
  simp [setData, hx]

end SecurityArch
