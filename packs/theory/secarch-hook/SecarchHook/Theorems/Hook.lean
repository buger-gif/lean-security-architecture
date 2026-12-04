import SecarchHook.Model
import SecarchCore.Threats

/-!
# SecarchHook.Theorems.Hook —— 本包对外安全定理

本文件给出 hook 安全架构的四条包级安全定理。每条定理严格采用 SPEC §5.2 的
三前提形状：

* `hMech : MechanismCorrect M cfg`：机制实现了先 hook 后放行的完整中介；
* `hCfg : ConfigMatches M cfg`：配置声明完整、合法且 fail-closed；
* `hCover : ThreatModelCovers M.step tm`：威胁模型攻击被迁移关系捕获；

结论是：在威胁模型攻击闭包（`Reachable`）下，对应安全不变量始终成立。

## 定理清单

| 定理 | 条目 | 安全命题 |
|------|------|----------|
| `hook_completeness` | hook.hook-completeness | 所有 effect 事件的 hook 点都存在且被调用 |
| `no_unmediated_effect` | hook.no-unmediated-effect | 不存在不经 hook 的 effect |
| `escape_impossible` | hook.escape-impossible | 效果面逃逸不可能 |
| `effect_bounded` | hook.effect-bounded | effect 限定在允许的效果面集合内 |

## 与机制层引理的关系

机制层引理（`Model.lean`）证明「单步迁移保持不变量」；本文件用
`SecarchCore.attacks_preserve_invariant` 把单步结论提升到威胁闭包，并显式接收
`hCover`，从而与其它定理包保持统一的证明义务形状。
-/

namespace SecarchHook

/-- **hook 完备性**：在机制正确、配置匹配、威胁模型被迁移关系捕获的前提下，
威胁闭包内任意可达状态下，每个带效果的事件都有已注册的 hook 点、其效果面在
配置的中介面集合内，并且该事件被 hook 覆盖。

对应条目 `hook.hook-completeness`。 -/
theorem hook_completeness
    (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init
      (HookComplete M cfg) := by
  apply SecarchCore.attacks_preserve_invariant
  · exact hookComplete_invariant M cfg hMech hCfg
  · intro s e s' hI hstep
    exact hookComplete_step M cfg hMech s e s' hI hstep
  · exact hCover

/-- **无未中介效果**：在机制正确、配置匹配、威胁模型被迁移关系捕获的前提下，
威胁闭包内任意可达状态下，任何带效果的状态迁移都被 hook 覆盖且决策为 `allow`；
即不存在不经 hook 的 effect。

对应条目 `hook.no-unmediated-effect`。 -/
theorem no_unmediated_effect
    (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (_hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init
      (NoUnmediatedEffect M cfg) := by
  apply SecarchCore.attacks_preserve_invariant
  · exact noUnmediatedEffect_invariant M cfg hMech
  · intro s e s' hI hstep
    exact noUnmediatedEffect_holds M cfg hMech s'
  · exact hCover

/-- **效果面逃逸不可能**：在机制正确、配置匹配、威胁模型被迁移关系捕获的前提下，
威胁闭包内任意可达状态下，任何带效果的状态迁移，其效果面都在配置声明的被 hook
面集合内，且对应 hook 点已注册；即沙箱/效果面逃逸不可能。

对应条目 `hook.escape-impossible`。 -/
theorem escape_impossible
    (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init
      (NoEscape M cfg) := by
  apply SecarchCore.attacks_preserve_invariant
  · exact noEscape_invariant M cfg hMech hCfg
  · intro s e s' hI hstep
    exact noEscape_holds M cfg hMech hCfg s'
  · exact hCover

/-- **效果受界**：在机制正确、配置匹配、威胁模型被迁移关系捕获的前提下，
威胁闭包内任意可达状态下，任何带效果的状态迁移，其效果面都在配置允许的效果面
集合内，且 hook 决策为 `allow`。

对应条目 `hook.effect-bounded`。 -/
theorem effect_bounded
    (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)
    (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init
      (EffectBounded M cfg) := by
  apply SecarchCore.attacks_preserve_invariant
  · exact effectBounded_invariant M cfg hMech hCfg
  · intro s e s' hI hstep
    exact effectBounded_holds M cfg hMech hCfg s'
  · exact hCover

end SecarchHook