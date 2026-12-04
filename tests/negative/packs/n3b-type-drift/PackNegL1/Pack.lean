import PackNegL1.Basic

open SecarchCore

/-!
# 负例夹具的包清单

本文件是 `def pack : PackMeta` 与 `def entries : List Entry` 的夹具版本，
由 `tests/negative/packs/` 下的生成脚本维护；只用于工具链负例测试。
-/

namespace PackNeg

/-- 夹具包清单。 -/
def pack : PackMeta :=
  { id := "pack-neg-l1"
    title := "Negative fixture pack (Level 1)"
    version := "0.0.0"
    categories := ["negative-fixture"]
    license := "test-only"
    maintainers := ["tooling"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes := ["仅用于 check_packs.py 负例测试，不是真实安全主张"] }

/-- 夹具条目清单。 -/
def entries : List Entry :=
  [ { id := "neg.structural"
      theoremName := "PackNeg.fixture_theorem"
      layer := "core"
      category := "access-control"
      statement := "结构条目：只验证 P1 元数据完整性，不参与安全层 P2 门禁。"
      status := .formalSemantics
      confidence := .verified
      evidenceSubject := none
      premises := [{ premiseId := "A-MECH-1", binder := "hMech" }]
      source := "tests/negative/packs/README.md"
      reviewedAt := "2026-12-04" }
  , { id := "neg.security"
      theoremName := "PackNeg.fixture_theorem"
      layer := "isolation"
      category := "isolation"
      statement := "安全层条目：真实结构中必须有 nonvacuity witness 与 discriminates 反例。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      premises := [{ premiseId := "A-MECH-1", binder := "hMech" }]
      satisfiableBy := some "PackNeg.fixture_witness"
      discriminates := ["PackNeg.fixture_counterexample"]
      source := "tests/negative/packs/README.md"
      reviewedAt := "2026-12-04" } ]

end PackNeg
