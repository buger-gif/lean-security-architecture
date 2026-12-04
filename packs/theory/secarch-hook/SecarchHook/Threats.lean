import SecarchHook.Model
import SecarchCore.Threats

/-!
# SecarchHook.Threats —— 抽象威胁向量

本文件把 hook 机制面对的三类攻击抽象为 `SecarchCore.ThreatVector`：

1. `TV-HOOK-UNHOOKED`：带效果的事件在没有 hook 覆盖（`hooked = false`）时发生
   ——「无中介效果」攻击。
2. `TV-HOOK-ESCAPED-SURFACE`：带效果的事件其效果面不在配置声明的被 hook 面集合内
   ——「效果面逃逸」攻击。
3. `TV-HOOK-UNALLOWED`：带效果的事件在 hook 决策不是 `allow` 时发生
   ——「决策绕过」攻击。

每个向量的 `attack` 都内建 `M.step s e s'` 为第一个合取项，因此所有攻击都被迁移
关系捕获（`hookVectors_captured`），可以直接作为 SPEC §5.2 的 `hCover` 前提使用。
-/

namespace SecarchHook

/-- 威胁向量：带效果的事件在未被 hook 覆盖时发生。 -/
def unhookedEffectVector (M : Mechanism) (_cfg : Config) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-HOOK-UNHOOKED"
  source := "hook line abstraction: effect-bearing event occurs without an active hook point"
  attack := fun s e s' =>
    M.step s e s' ∧ ∃ eff : Effect, M.effect e = some eff ∧ M.hooked s e = false

/-- 威胁向量：带效果的事件其效果面不在被 hook 的效果面集合内。 -/
def escapedSurfaceVector (M : Mechanism) (cfg : Config) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-HOOK-ESCAPED-SURFACE"
  source := "hook line abstraction: effect escapes the configured set of hooked surfaces"
  attack := fun s e s' =>
    M.step s e s' ∧ ∃ eff : Effect, M.effect e = some eff ∧
      effectSurface eff ∉ cfg.hookedSurfaces

/-- 威胁向量：带效果的事件在 hook 决策不是 `allow` 时发生。 -/
def unallowedDecisionVector (M : Mechanism) (_cfg : Config) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-HOOK-UNALLOWED"
  source := "hook line abstraction: effect-bearing event occurs without an allow decision"
  attack := fun s e s' =>
    M.step s e s' ∧ ∃ eff : Effect, M.effect e = some eff ∧
      M.hookDecision s e ≠ .allow

/-- 本包使用的抽象威胁模型（三条向量）。 -/
def hookVectors (M : Mechanism) (cfg : Config) :
    List (SecarchCore.ThreatVector M.State M.Event) :=
  [unhookedEffectVector M cfg, escapedSurfaceVector M cfg, unallowedDecisionVector M cfg]

/-- 威胁模型覆盖：`hookVectors` 中每条向量的攻击都是机制迁移的子关系。

这条定理是 `Companions.lean` 中可满足性见证的 `hCover` 来源，也说明本包的
抽象威胁建模是保守的：不引入迁移关系之外的攻击。
-/
theorem hookVectors_captured (M : Mechanism) (cfg : Config) :
    SecarchCore.ThreatModelCovers M.step (hookVectors M cfg) := by
  intro tv hmem
  simp only [hookVectors, List.mem_cons, List.mem_nil_iff, or_false] at hmem
  rcases hmem with rfl | rfl | rfl <;>
    (intro s e s' hattack
     exact hattack.1)

end SecarchHook