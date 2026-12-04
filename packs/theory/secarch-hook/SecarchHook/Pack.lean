import SecarchHook.Standard

/-!
# SecarchHook.Pack —— 包清单、前提账本与条目索引

本文件是 `secarch-hook` 定理包的机器可读清单（SPEC §9）：

* `pack`：包级元数据（id / 版本 / 分类 / 许可 / 评审日期 / 模型外排除）；
* `premises`：前提账本（v1.3）——机制符合性、配置匹配、威胁模型覆盖三条前提；
* `entries`：四条安全性质条目的元数据；`theoremName` 指向真实 Lean 常量，
  `Audit.lean` 会逐条做 `#print axioms`，元数据与证明不允许脱节。

四条定理都以 SPEC §5.2 的三前提形状给出：
`hMech : MechanismCorrect M cfg`、`hCfg : ConfigMatches M cfg`、
`hCover : SecarchCore.ThreatModelCovers M.step tm`，
结论为攻击闭包 `∃ tv ∈ tm, tv.attack s e s'` 下的不变式。
-/

namespace SecarchHook

/-- 包清单。`categories` 使用 `references/theorem-taxonomy.md` 的已登记 slug：
`runtime-hooks`（v1.3 扩展分类，钩子完备性 / 无未中介副作用 / 逃逸不可能）
与 `policy-enforcement`（PEP/PDP 一致性、执行点完备）。 -/
def pack : PackMeta :=
  { id := "secarch-hook"
    title := "SecarchHook：hook 机制的完备中介与效果面封闭理论包"
    version := "0.1.0"
    categories := ["runtime-hooks", "policy-enforcement"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（hook 注册表实现缺陷、决策缓存竞态、TOCTOU、沙箱内核缺陷）不在模型内。",
        "MechanismCorrect 未证：机制符合性由假设账本 A-MECH-hook 承担，属模型外转移前提。",
        "配置/策略引擎自身的代码正确性与策略语义的完备性属于 TCB，未在 Lean 中验证。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id，供 P1 引用闭合校验。 -/
def premises : List Premise :=
  [ { id := "A-MECH-hook"
      kind := .mechanism
      statement :=
        "具体机制满足 MechanismCorrect：效果事件的 hook 点已注册、hooked 为真、决策为 allow；未注册 hook 点的事件按默认拒绝处理；hook 注册表单调。"
      owner := "architecture-review"
      evidence :=
        "E2：本包 Companions.lean 给出参考机制见证（refMechanismCorrect）；具体实现的符合性由适配器以工程证据登记。"
      validUntil := "2027-12-04"
      ifFalse := ["hook.hook-completeness", "hook.no-unmediated-effect",
                  "hook.escape-impossible", "hook.effect-bounded"] }
    , { id := "A-CFG-hook"
        kind := .config
        statement :=
          "配置快照满足 ConfigMatches：所有可携带效果的效果面都已登记为受 hook 面，受 hook 面包含于允许面集合，默认动作为 deny，失败策略为 fail-closed。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Companions.lean 给出参考配置见证（refConfigMatches）；配置快照由适配器逐项核对生成。"
        validUntil := "2027-12-04"
        ifFalse := ["hook.hook-completeness", "hook.escape-impossible",
                    "hook.effect-bounded"] }
    , { id := "A-TM-hook"
        kind := .hypothesis
        statement :=
          "威胁模型覆盖：给定威胁向量集合 tm 中的每条向量的实际攻击都被抽象迁移关系 M.step 捕获（ThreatModelCovers M.step tm）。"
        owner := "architecture-review"
        evidence :=
          "E2：威胁向量由本包 Threats.lean 给出抽象形状，适配器/场景包逐条登记 Captured 证明。"
        validUntil := "2027-12-04"
        ifFalse := ["hook.hook-completeness", "hook.no-unmediated-effect",
                    "hook.escape-impossible", "hook.effect-bounded"] } ]

/-- 条目索引。每条记录引用一个真实存在的 Lean 定理常量，并映射三前提 binder。 -/
def entries : List Entry :=
  [ { id := "hook.hook-completeness"
      theoremName := "SecarchHook.hook_completeness"
      layer := "hook"
      category := "runtime-hooks"
      statement :=
        "在 MechanismCorrect、ConfigMatches 与威胁模型覆盖三前提下，任意可达状态中每个带效果的事件都有已注册的 hook 点、hooked 为真，且其效果面属于配置的中介面集合（hook 完备性在攻击闭包下不变）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions := ["A-MECH-hook", "A-CFG-hook", "A-TM-hook"]
      tcb := ["hook 注册表与决策缓存实现"]
      premises :=
        [ { premiseId := "A-MECH-hook", binder := "hMech" },
          { premiseId := "A-CFG-hook", binder := "hCfg" },
          { premiseId := "A-TM-hook", binder := "hCover" } ]
      satisfiableBy := some "SecarchHook.hook_completeness_satisfiable"
      discriminates := ["SecarchHook.hook_completeness_discriminates"]
      source :=
        "https://github.com/opencontainers/runtime-spec/blob/main/config.md；packs/theory/secarch-hook/SecarchHook/Theorems/Hook.lean"
      reviewedAt := "2026-12-04" }
    , { id := "hook.no-unmediated-effect"
        theoremName := "SecarchHook.no_unmediated_effect"
        layer := "hook"
        category := "runtime-hooks"
        statement :=
          "在同样三前提下，任意可达状态中每次带效果的状态迁移都经过 hook（hooked 为真）且 hook 决策为 allow，即不存在绕过 hook 的未中介效果。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-hook", "A-CFG-hook", "A-TM-hook"]
        tcb := ["hook 注册表与决策缓存实现"]
        premises :=
          [ { premiseId := "A-MECH-hook", binder := "hMech" },
            { premiseId := "A-CFG-hook", binder := "hCfg" },
            { premiseId := "A-TM-hook", binder := "hCover" } ]
        satisfiableBy := some "SecarchHook.no_unmediated_effect_satisfiable"
        discriminates := ["SecarchHook.no_unmediated_effect_discriminates"]
        source :=
          "https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/security/rbac_filter；packs/theory/secarch-hook/SecarchHook/Theorems/Hook.lean"
        reviewedAt := "2026-12-04" }
    , { id := "hook.escape-impossible"
        theoremName := "SecarchHook.escape_impossible"
        layer := "hook"
        category := "runtime-hooks"
        statement :=
          "在同样三前提下，任意可达状态中任何带效果的状态迁移，其效果面都在配置的中介效果面集合内且对应 hook 点已注册，即不存在沙箱/效果面逃逸。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-hook", "A-CFG-hook", "A-TM-hook"]
        tcb := ["hook 注册表与决策缓存实现"]
        premises :=
          [ { premiseId := "A-MECH-hook", binder := "hMech" },
            { premiseId := "A-CFG-hook", binder := "hCfg" },
            { premiseId := "A-TM-hook", binder := "hCover" } ]
        satisfiableBy := some "SecarchHook.escape_impossible_satisfiable"
        discriminates := ["SecarchHook.escape_impossible_discriminates"]
        source :=
          "https://github.com/opencontainers/runtime-spec/blob/main/config.md；packs/theory/secarch-hook/SecarchHook/Theorems/Hook.lean"
        reviewedAt := "2026-12-04" }
    , { id := "hook.effect-bounded"
        theoremName := "SecarchHook.effect_bounded"
        layer := "hook"
        category := "runtime-hooks"
        statement :=
          "在同样三前提下，任意可达状态中任何带效果的状态迁移，其效果面都在配置允许的效果面集合内且 hook 决策为 allow，即效果被限定在允许的效果面集合内。"
        status := .modelChecked
        confidence := .verified
        evidenceSubject := some .model
        assumptions := ["A-MECH-hook", "A-CFG-hook", "A-TM-hook"]
        tcb := ["hook 注册表与决策缓存实现"]
        premises :=
          [ { premiseId := "A-MECH-hook", binder := "hMech" },
            { premiseId := "A-CFG-hook", binder := "hCfg" },
            { premiseId := "A-TM-hook", binder := "hCover" } ]
        satisfiableBy := some "SecarchHook.effect_bounded_satisfiable"
        discriminates := ["SecarchHook.effect_bounded_discriminates"]
        source :=
          "https://man7.org/linux/man-pages/man2/seccomp.2.html；packs/theory/secarch-hook/SecarchHook/Theorems/Hook.lean"
        reviewedAt := "2026-12-04" } ]

/-- 按 `category` slug 过滤条目，供按架构领域检索。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun entry => entry.category == category)

/-- 包的分类索引（去重后的分类 slug 列表）。 -/
def categoryIndex : List String :=
  entries.map (·.category) |>.eraseDups

/-- 引用串示例：`secarch-hook@0.1.0#hook.hook-completeness`。 -/
example : pack.cite "hook.hook-completeness"
    = "secarch-hook@0.1.0#hook.hook-completeness" := rfl

end SecarchHook