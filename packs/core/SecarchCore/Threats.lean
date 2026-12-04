import SecarchCore.Basic

/-!
# SecarchCore.Threats — 威胁向量与覆盖

威胁模型由一组「威胁向量」组成；每个向量是一个可能被攻击者触发的迁移。
`Captured step tv` 表示该向量的所有攻击迁移都在系统迁移关系内（即被模型捕获）。
`ThreatModelCovers step tm` 表示威胁模型中的每个向量都被捕获。

这三个定义就是定理包三前提中的 `ThreatModelCovers` 分量。
-/

namespace SecarchCore

/-- 威胁向量：id + 来源 + 攻击迁移关系。 -/
structure ThreatVector (S E : Type) where
  /-- 向量 id，如 `TV-CONT-HOSTPATH`。 -/
  id : String
  /-- 来源标准/威胁表（公开编号或 URL）。 -/
  source : String := ""
  /-- 攻击者可以触发的迁移。 -/
  attack : S → E → S → Prop

/-- 向量被模型捕获：攻击迁移是系统迁移的子集。 -/
def Captured {S E : Type} (step : S → E → S → Prop) (tv : ThreatVector S E) : Prop :=
  ∀ (s : S) (e : E) (s' : S), tv.attack s e s' → step s e s'

/-- 威胁模型覆盖：列表中每个向量都被捕获。 -/
def ThreatModelCovers {S E : Type} (step : S → E → S → Prop)
    (tm : List (ThreatVector S E)) : Prop :=
  ∀ tv, tv ∈ tm → Captured step tv

/-- 覆盖消去：给定覆盖与成员关系，得到具体向量的捕获。 -/
theorem captured_of_mem {S E : Type} {step : S → E → S → Prop}
    {tm : List (ThreatVector S E)} (h : ThreatModelCovers step tm)
    {tv : ThreatVector S E} (hm : tv ∈ tm) : Captured step tv :=
  h tv hm

/-- 攻击闭包保持不变式：若系统单步保持 `I`，且威胁模型的每个攻击都是系统一步，
则「攻击可达」的状态仍满足 `I`。这是把模型内归纳结论扩展到威胁模型的关键桥。 -/
theorem attacks_preserve_invariant {S E : Type} {step : S → E → S → Prop}
    {init : S → Prop} {I : S → Prop} {tm : List (ThreatVector S E)}
    (hinv : Invariant step init I)
    (hStep : ∀ s e s', I s → step s e s' → I s')
    (hCover : ThreatModelCovers step tm) :
    Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init I := by
  apply invariant_of_init_and_step
  · intro s hs
    exact hinv s (Reachable.init hs)
  · intro s e s' hI hatt
    rcases hatt with ⟨tv, hmem, hatk⟩
    exact hStep s e s' hI (hCover tv hmem s e s' hatk)

end SecarchCore