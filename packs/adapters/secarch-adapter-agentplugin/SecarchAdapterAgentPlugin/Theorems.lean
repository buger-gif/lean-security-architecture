import SecarchAdapterAgentPlugin.ConfigMatches
import SecarchHook.Theorems.Hook
import SecarchCapability.Theorems.Capability

/-!
# SecarchAdapterAgentPlugin.Theorems — 理论包定理的适配器实例化

本文件是适配器的核心交付：把 `secarch-hook` 与 `secarch-capability` 两个理论包中
**已经证明**的通用定理，实例化到 `Model.lean` 的具体模型。

实例化方式（SPEC §6）：

* 配置前提 `hCfg` 用本包证明的 `hookConfigMatches` / `capabilityConfigMatches`
  直接消去（它们是定理，不是假设）；
* 机制前提 `hMech` 与威胁模型覆盖前提 `hCover` 保留为定理参数，由引用方提供
  （对应 Pack 条目的 `premises` 映射 `hMech` / `hCover`）；
* 结论保持 `SecarchCore.Invariant` 的攻击闭包形状：对全部威胁模型中向量的
  攻击事件，组合迁移仍保持该不变量。

命名约定：`plugin_<理论定理名>_instantiated`。理论定理的结论字段
`HookComplete` / `NoUnmediatedEffect` / `NoEscape` / `EffectBounded` /
`AccessSubsetGranted` / `NoAmbientAuthority` 全部来自理论包，本文件不重新定义。
-/

namespace SecarchAdapterAgentPlugin

/-! ## hook 侧四条实例化 -/

/-- hook 完整性定理的实例化：效果面被配置覆盖 ⇒ 每次效果都被 hook 覆盖。 -/
theorem plugin_hook_completeness_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchHook.HookComplete hookMechanism strictHookConfig) :=
  SecarchHook.hook_completeness hookMechanism strictHookConfig tm hMech hookConfigMatches hCover

/-- 无未中介效果定理的实例化：效果事件只可能在被 hook 且被 allow 时改变状态。 -/
theorem plugin_no_unmediated_effect_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchHook.NoUnmediatedEffect hookMechanism strictHookConfig) :=
  SecarchHook.no_unmediated_effect hookMechanism strictHookConfig tm hMech hookConfigMatches hCover

/-- 逃逸不可能定理的实例化：效果事件的效果面必须被配置覆盖且钩子点已注册。 -/
theorem plugin_escape_impossible_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchHook.NoEscape hookMechanism strictHookConfig) :=
  SecarchHook.escape_impossible hookMechanism strictHookConfig tm hMech hookConfigMatches hCover

/-- 效果受限定理的实例化：效果事件的效果面在允许集合内且被 allow。 -/
theorem plugin_effect_bounded_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchHook.MechanismCorrect hookMechanism strictHookConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchHook.EffectBounded hookMechanism strictHookConfig) :=
  SecarchHook.effect_bounded hookMechanism strictHookConfig tm hMech hookConfigMatches hCover

/-! ## capability 侧两条实例化 -/

/-- 使用权限是显式持有子集定理的实例化（最小权限基线配置）。 -/
theorem plugin_access_subset_granted_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchCapability.AccessSubsetGranted capMechanism) :=
  SecarchCapability.access_subset_granted capMechanism minimalCapabilityConfig tm hMech
    capabilityConfigMatches hCover

/-- 无环境授权定理的实例化：被认可权限都是显式持有的（最小权限基线配置）。 -/
theorem plugin_no_ambient_authority_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism minimalCapabilityConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchCapability.NoAmbientAuthority capMechanism) :=
  SecarchCapability.no_ambient_authority capMechanism minimalCapabilityConfig tm hMech
    capabilityConfigMatches hCover

/-! ## 第二份能力快照的实例化（含派生只读）

这两条定理说明「同一机制 + 不同授权策略」也能落在同一条不变量上，供 README 的
「配置快照清单」引用；Pack 条目不引用它们（只引用最小权限基线）。 -/

/-- 含派生只读快照下的使用权限子集定理。 -/
theorem plugin_access_subset_granted_derived_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism derivedReadOnlyConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchCapability.AccessSubsetGranted capMechanism) :=
  SecarchCapability.access_subset_granted capMechanism derivedReadOnlyConfig tm hMech
    derivedReadOnlyConfigMatches hCover

/-- 含派生只读快照下的无环境授权定理。 -/
theorem plugin_no_ambient_authority_derived_instantiated
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : SecarchCapability.MechanismCorrect capMechanism derivedReadOnlyConfig)
    (hCover : SecarchCore.ThreatModelCovers Step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') init
      (SecarchCapability.NoAmbientAuthority capMechanism) :=
  SecarchCapability.no_ambient_authority capMechanism derivedReadOnlyConfig tm hMech
    derivedReadOnlyConfigMatches hCover

end SecarchAdapterAgentPlugin