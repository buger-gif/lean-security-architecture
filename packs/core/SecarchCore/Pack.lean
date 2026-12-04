import SecarchCore.Standard
import SecarchCore.Basic
import SecarchCore.Threats
import SecarchCore.Companions

/-!
# SecarchCore.Pack — core 包子集清单与条目元数据

条目规则：
- 每个 entry 对应本包中真实存在的定理（`SecarchCore.*`）；
- core 条目是迁移系统层面的形式语义定理（`status = formalSemantics`），
  不直接主张系统安全，不参与「安全性质必须有 witness/discrimination」的状态门禁；
- 其中归纳规则与威胁闭包给出 `satisfiableBy` / `discriminates` 作为示范。
-/

namespace SecarchCore

/-- core 包清单。 -/
def pack : PackMeta :=
  { id := "secarch-core"
    title := "Secarch Core: transition systems, invariants, threat models"
    version := "0.1.0"
    categories := ["access-control", "policy-enforcement"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（RCE、内存破坏、解析器/序列化器缺陷）不在模型内",
        "MechanismCorrect 是未证的 transfer premise，由适配器登记" ] }

/-- 包内条目清单。 -/
def entries : List Entry :=
  [ { id := "core.reachable-init"
      theoremName := "SecarchCore.reachable_init"
      layer := "core"
      category := "access-control"
      statement := "若 s 满足初始谓词 init，则 s 相对于 (step, init) 可达。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Basic.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.reachable-step"
      theoremName := "SecarchCore.reachable_step"
      layer := "core"
      category := "access-control"
      statement := "若 s 可达且存在迁移 step s e s'，则 s' 可达。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Basic.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.invariant-rule"
      theoremName := "SecarchCore.invariant_of_init_and_step"
      layer := "core"
      category := "access-control"
      statement := "若所有初态满足 I，且每个系统迁移在 I 下保持 I，则 I 是所有可达状态的不变式。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      satisfiableBy := some "SecarchCore.invariant_rule_satisfiable"
      discriminates := ["SecarchCore.invariant_without_init_fails"]
      source := "SecarchCore/Basic.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.invariant-elim"
      theoremName := "SecarchCore.invariant_elim"
      layer := "core"
      category := "access-control"
      statement := "不变式 I 在任一满足 init 的状态上成立。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Basic.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.nonvacuous"
      theoremName := "SecarchCore.nonvacuous_of_init"
      layer := "core"
      category := "access-control"
      statement := "若存在满足 init 的状态，则系统非空虚（存在可达状态）。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Companions.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.attacks-preserve-invariant"
      theoremName := "SecarchCore.attacks_preserve_invariant"
      layer := "core"
      category := "access-control"
      statement := "若 I 在系统迁移下保持，且威胁模型的每个攻击迁移都是系统一步，则 I 在攻击可达状态下仍成立。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      satisfiableBy := some "SecarchCore.threat_closure_satisfiable"
      source := "SecarchCore/Threats.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.compat-applicable-and"
      theoremName := "SecarchCore.applicable_and"
      layer := "core"
      category := "access-control"
      statement := "能力裁决中 applicable 对 Verdict.and 是左单位，空能力表的整体裁决与单项裁决语义一致。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Compat.lean"
      reviewedAt := "2026-12-04" }
  , { id := "core.compat-nogo-monotone"
      theoremName := "SecarchCore.noGo_of_mem"
      layer := "core"
      category := "access-control"
      statement := "若能力表中某项能力的裁决为 noGo，则整体裁决为 noGo（版本门槛阻断不会被静默降级）。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      source := "SecarchCore/Compat.lean"
      reviewedAt := "2026-12-04" }
  ]

/-- 按层过滤（供工具/文档生成）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

end SecarchCore