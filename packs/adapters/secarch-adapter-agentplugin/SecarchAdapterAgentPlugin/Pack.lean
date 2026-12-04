import SecarchAdapterAgentPlugin.Standard

/-!
# SecarchAdapterAgentPlugin.Pack — 包元数据与条目清单

本文件给出适配器包的 `PackMeta` 与 `Entry` 字面量（SPEC §6/§9）。条目分两类：

* `adapter.plugin-config-matches`：`layer = "adapter"`、`category = "policy-enforcement"`，
  声明两组配置快照与机制投影的匹配证明（`hookConfigMatches` / `capabilityConfigMatches`）；
* 6 条实例化条目：`layer = "adapter"`，每条引用 `Theorems.lean` 中一条
  `plugin_<theorem>_instantiated`，`premises` 把 `hMech` / `hCfg` / `hCover` 映射到
  `Assumptions.premises` 的前提 id。

所有条目的 `status = .modelChecked`、`confidence = .verified`、
`evidenceSubject = some .model`：定理已在 `lake build` 中机器检查，但证明的是模型，
不是实现。实现漏洞、模型-实现差距与密码学不在本包范围内（见 `excludes`）。
-/

namespace SecarchAdapterAgentPlugin

/-- 适配器包元数据。 -/
def pack : PackMeta :=
  { id := "secarch-adapter-agentplugin"
    title := "Secarch Adapter — Agent Plugin / Tool Runtime"
    version := "0.1.0"
    categories := ["runtime-hooks", "access-control"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现漏洞不在模型内：参数注入、解析器/序列化漏洞、插件供应链、并发竞态/TOCTOU 均不建模"
      , "MechanismCorrect / ConfigMatches 是模型断言；运行时代码与该模型的转移前提未形式化"
      , "不涉及密码学原语：本适配器不碰密码学，无 A-CRYPTO-primitives 前提"
      , "威胁模型只覆盖模型内可表达的插件工具攻击向量；宿主内核/运行时漏洞不在范围" ] }

/-- 包条目清单：1 条 config-matches + 6 条理论定理实例化。 -/
def entries : List Entry :=
  [ { id := "adapter.plugin-config-matches"
      theoremName := "SecarchAdapterAgentPlugin.hookConfigMatches"
      layer := "adapter"
      category := "policy-enforcement"
      statement :=
        "严格基线配置快照与机制投影匹配：hookConfigMatches 证明 hook.surfaces / \
         plugin.allowlist / hook.unknown_decision=deny / plugin.fail_closed=true 与 \
         hookMechanism 满足 SecarchHook.ConfigMatches；capabilityConfigMatches 证明 \
         capability.grant_universe / capability.ambient_caps=[] / capability.max_caps 与 \
         capMechanism 满足 SecarchCapability.ConfigMatches。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-CFG-agentplugin", "A-TCB-runtime"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-CFG-agentplugin", binder := "hookConfigMatches" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_initialState_nonempty"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/ConfigMatches.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-hook-completeness"
      theoremName := "SecarchAdapterAgentPlugin.plugin_hook_completeness_instantiated"
      layer := "adapter"
      category := "runtime-hooks"
      statement :=
        "hook 完整性实例化：在严格基线配置下，对威胁模型中的全部攻击向量，工具调用的 \
         效果面都被配置覆盖（SecarchHook.HookComplete 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-hook", "A-CFG-agentplugin", "A-TM-agentplugin", "A-VER-linux-ebpf"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_hook_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-no-unmediated-effect"
      theoremName := "SecarchAdapterAgentPlugin.plugin_no_unmediated_effect_instantiated"
      layer := "adapter"
      category := "runtime-hooks"
      statement :=
        "无未中介效果实例化：在严格基线配置下，对威胁模型中的全部攻击向量，任何改变状态的 \
         效果事件都必须在被 hook 且 hook 决策为 allow 时才可能发生 \
         （SecarchHook.NoUnmediatedEffect 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-hook", "A-CFG-agentplugin", "A-TM-agentplugin", "A-VER-linux-ebpf"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_hook_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-escape-impossible"
      theoremName := "SecarchAdapterAgentPlugin.plugin_escape_impossible_instantiated"
      layer := "adapter"
      category := "runtime-hooks"
      statement :=
        "逃逸不可能实例化：在严格基线配置下，对威胁模型中的全部攻击向量，效果事件的 \
         效果面必须被配置覆盖且对应钩子点已注册（SecarchHook.NoEscape 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-hook", "A-CFG-agentplugin", "A-TM-agentplugin", "A-VER-linux-ebpf"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_hook_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-effect-bounded"
      theoremName := "SecarchAdapterAgentPlugin.plugin_effect_bounded_instantiated"
      layer := "adapter"
      category := "runtime-hooks"
      statement :=
        "效果受限实例化：在严格基线配置下，对威胁模型中的全部攻击向量，效果事件的效果面 \
         落在 plugin.allowlist 允许集合内且 hook 决策为 allow \
         （SecarchHook.EffectBounded 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-hook", "A-CFG-agentplugin", "A-TM-agentplugin", "A-VER-linux-ebpf"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_hook_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_optionalWideHookConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-access-subset-granted"
      theoremName := "SecarchAdapterAgentPlugin.plugin_access_subset_granted_instantiated"
      layer := "adapter"
      category := "access-control"
      statement :=
        "使用权限子集实例化：在最小权限 capability 快照下，对威胁模型中的全部攻击向量， \
         工具调用声明的使用权限是调用主体显式持有权限的子集 \
         （SecarchCapability.AccessSubsetGranted 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-capability", "A-CFG-agentplugin", "A-TM-agentplugin"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_capability_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_ambientCapabilityConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" },
    { id := "adapter.plugin-no-ambient-authority"
      theoremName := "SecarchAdapterAgentPlugin.plugin_no_ambient_authority_instantiated"
      layer := "adapter"
      category := "access-control"
      statement :=
        "无环境授权实例化：在最小权限 capability 快照（capability.ambient_caps=[]）下， \
         对威胁模型中的全部攻击向量，机制认可的权限都是主体显式持有的权限 \
         （SecarchCapability.NoAmbientAuthority 攻击闭包不变量）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-capability", "A-CFG-agentplugin", "A-TM-agentplugin"]
      tcb := ["lean-4.36.0-kernel", "runtime-host"]
      premises :=
        [ { premiseId := "A-MECH-capability", binder := "hMech" }
        , { premiseId := "A-CFG-agentplugin", binder := "hCfg" }
        , { premiseId := "A-TM-agentplugin", binder := "hCover" } ]
      satisfiableBy := some "SecarchAdapterAgentPlugin.plugin_capability_premises_satisfiable"
      discriminates := ["SecarchAdapterAgentPlugin.plugin_ambientCapabilityConfig_not_matches"]
      source := "SecarchAdapterAgentPlugin/Theorems.lean"
      reviewedAt := "2026-12-04" } ]

/-- 按 layer 过滤条目（引用方按层索引时使用）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer = layer)

/-- 按 category 分组计数（README 的条目清单用）。 -/
def categoryIndex : List (String × Nat) :=
  [ ("policy-enforcement", (entries.filter (fun e => e.category = "policy-enforcement")).length)
  , ("runtime-hooks", (entries.filter (fun e => e.category = "runtime-hooks")).length)
  , ("access-control", (entries.filter (fun e => e.category = "access-control")).length) ]

/-- 引用示例：`<pack-id>@<version>#<entry-id>`。 -/
example : pack.cite "adapter.plugin-hook-completeness" =
    "secarch-adapter-agentplugin@0.1.0#adapter.plugin-hook-completeness" := rfl

end SecarchAdapterAgentPlugin