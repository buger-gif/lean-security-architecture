import SecurityArch.Basic.Trace

namespace SecurityArch

/-!
# 隔离属性

跨租户写/删在定义上被禁止：`Step.write` / `Step.delete` 的构造子
带有 `SameTenant` 前提。因此"跨租户写不可能"可由 case 分析直接得到。
-/

theorem cross_tenant_write_impossible {s s' p r v}
    (h : Step s (.write p r v) s') (ht : ¬ SameTenant s p r) : False := by
  cases h with
  | write _ hsame => exact ht hsame

theorem cross_tenant_delete_impossible {s s' p r}
    (h : Step s (.delete p r) s') (ht : ¬ SameTenant s p r) : False := by
  cases h with
  | delete _ hsame => exact ht hsame

/-- 推论：可达状态之间，跨租户写不会发生。 -/
theorem reachable_no_cross_tenant_write {s0 s s' p r v}
    (_hr : Reachable s0 s) (hs : ¬ SameTenant s p r)
    (h : Step s (.write p r v) s') : False :=
  cross_tenant_write_impossible h hs

end SecurityArch
