import SecarchCore.Basic
import SecarchCore.Threats
import SecarchMediation.Interface
import SecarchMediation.Model

/-!
# SecarchMediation.Threats — 中介威胁模型

本文件把 PEP/PDP 中介的两类经典攻击模式编码为 `SecarchCore.ThreatVector`：

1. **TV-MED-EFFECT**：执行效果绕过前置检查（PEP 旁路 / 检查与执行顺序倒置）；
2. **TV-MED-REVOKE**：撤销后仍使用旧凭据或旧判定（撤销不即时生效）。

威胁向量只声明"攻击者可以尝试的真实迁移"，其 `attack` 关系必须被实现迁移
关系 `step` 覆盖（`Captured`）。`threatModel` 是这两个向量的具体实例，
证明条目在 `ThreatModelCovers` 前提成立时仍然安全（见
`Theorems/Mediation.lean` 的 `hCover` 前提）。

空威胁模型平凡地被任意迁移关系覆盖——这保证可满足性伴随定理可以取
`tm := []`；真实部署应把本文件的 `threatModel` 作为下界，而非空表。
-/

namespace SecarchMediation

/-- 中介的两类经典威胁向量。 -/
def threatModel (step : State → Event → State → Prop) :
    List (SecarchCore.ThreatVector State Event) :=
  [{ id := "TV-MED-EFFECT"
     source := "执行效果绕过前置检查（PEP 旁路 / 检查-执行顺序倒置）"
     attack := fun s e s' => (∃ r : Request, e = .commit r) ∧ step s e s' },
   { id := "TV-MED-REVOKE"
     source := "撤销后仍使用旧凭据或旧判定（撤销不即时生效）"
     attack := fun s e s' => (∃ subj : Subject, e = .advance subj) ∧ step s e s' }]

/-- 中介威胁模型被实现迁移关系覆盖：两类攻击都只能经真实迁移发生。 -/
theorem threatModel_covers (step : State → Event → State → Prop) :
    SecarchCore.ThreatModelCovers step (threatModel step) := by
  intro tv hmem
  simp only [threatModel, List.mem_cons, List.not_mem_nil, or_false] at hmem
  rcases hmem with rfl | rfl
  · intro s e s' hatk
    exact hatk.2
  · intro s e s' hatk
    exact hatk.2

/-- 空威胁模型平凡地被任意迁移关系覆盖。

可满足性伴随定理用它取得"覆盖性前提成立"的最小见证；它不是对真实威胁的
完整刻画，只保证前提之间不互相矛盾。 -/
theorem covers_nil {S E : Type} (step : S → E → S → Prop) :
    SecarchCore.ThreatModelCovers step ([] : List (SecarchCore.ThreatVector S E)) := by
  intro tv hmem
  cases hmem

end SecarchMediation