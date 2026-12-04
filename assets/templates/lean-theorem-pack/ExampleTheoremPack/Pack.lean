import ExampleTheoremPack.Standard

/-!
# ExampleTheoremPack.Pack — 包清单、前提账本与条目索引

每个定理包用**一个 Lean 文件**给出机器可读清单：

* `pack`：包级元数据（id/版本/分类/许可/评审日期/模型外排除）；
* `premises`：前提账本（v1.3）——机制假设、配置/版本前提、密码学原语假设等，
  每条带 owner、证据、有效期、失效后果；
* `entries`：全部条目的元数据列表，与原定理在同一 Lean 项目里，不允许出现
  「元数据说有、Lean 里找不到」的条目——`Audit.lean` 会对每个 `theoremName`
  做 `#print axioms`，编译失败即暴露脱节。

本文件是模板示例；复制模板后替换为你的包内容。真实包的安全性质条目应使用
`.modelChecked`（或更高），并按格式文档 §5 配齐 witness 与区分力定理；本模板
保持 `.analysis` 仅用于演示字段，不构成任何安全结论。
-/

namespace ExampleTheoremPack

open ExampleTheoremPack.Standard

/-- 包清单。`categories` 使用 references/theorem-taxonomy.md 的 slug。 -/
def pack : PackMeta :=
  { id := "example-theorem-pack"
    title := "示例 Lean 定理包（模板）"
    version := "0.1.0"
    categories := ["access-control", "isolation"]
    license := "MIT"
    maintainers := ["architecture-review"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（内存破坏、TOCTOU 之外的实现缺陷）不在模型内。",
        "策略引擎自身的代码正确性未验证，属于 TCB。",
        "模型不覆盖时序侧信道与并发调度细节。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id 或 invariant 名，
用于 P1 引用闭合校验；`mechanism` 前提由适配器登记，理论包不证明。 -/
def premises : List Premise :=
  [ { id := "A-EXAMPLE-1"
      kind := .binding
      statement := "策略语义就是授权边的有限集合，判定函数直接读取该集合，不包含隐式放行规则。"
      owner := "architecture-review"
      evidence := "E2：模板示例的定义级说明，由非作者评审确认。"
      validUntil := "2027-12-04"
      ifFalse := ["example.isolation.default-deny"] }
    , { id := "A-EXAMPLE-2"
        kind := .mechanism
        statement := "判定只读当前策略快照：不存在缓存、连接复用或旁路路径使撤销延迟生效。"
        owner := "architecture-review"
        evidence := "E1：模板示例；真实包需附实现核对命令与测试证据。"
        validUntil := "2027-12-04"
        ifFalse := ["example.isolation.revocation-sound"] }
    , { id := "A-EXAMPLE-3"
        kind := .binding
        statement := "空策略表示没有任何授权边；部署未注入策略时等价于空策略，不存在内置的默认放行。"
        owner := "architecture-review"
        evidence := "E1：模板示例；真实包需给出策略注入路径的核对记录。"
        validUntil := "2027-12-04"
        ifFalse := ["example.isolation.default-deny"] } ]

/-- 条目索引。每条记录引用一个真实存在的 Lean 定理常量。 -/
def entries : List Entry :=
  [ { id := "example.isolation.default-deny"
      theoremName := "ExampleTheoremPack.Theorems.Isolation.default_deny"
      layer := "policy"
      category := "access-control"
      statement := "空策略下任何主体都不能访问任何资源；默认拒绝是策略语义的直接推论。"
      status := .analysis
      confidence := .reported
      assumptions :=
        [ "A-EXAMPLE-1: 策略语义就是授权边的有限集合，不包含隐式放行规则。",
          "A-EXAMPLE-3: 空策略等价于未配置策略，不存在内置的默认放行。" ]
      tcb := ["策略表示与判定函数"]
      components :=
        [ { name := "ExamplePolicyModel"
            spec := "internal"
            upstream := "local"
            version := "0.1.0"
            license := "MIT" } ]
      versions :=
        [ { component := "ExamplePolicyModel"
            kind := .pin
            ref := "0.1.0" } ]
      configs := []
      premises := [{ premiseId := "A-EXAMPLE-3", binder := "hEmpty" }]
      satisfiableBy := some "ExampleTheoremPack.Theorems.Isolation.default_deny_satisfiable"
      discriminates := ["ExampleTheoremPack.Theorems.Isolation.lax_default_deny_fails"]
      source := "模板示例；无外部上游。"
      reviewedAt := "2026-12-04" }
    , { id := "example.isolation.revocation-sound"
        theoremName := "ExampleTheoremPack.Theorems.Isolation.revocation_sound"
        layer := "policy"
        category := "access-control"
        statement := "在「判定只读当前策略快照」前提下，删除授权边后，该主体对该资源的访问必然被拒绝；撤销立即生效且不可绕过。"
        status := .analysis
        confidence := .inferred
        assumptions :=
          [ "A-EXAMPLE-2: 判定只读当前策略快照；不存在缓存或旁路路径（mechanism 前提，未独立验证）。" ]
        tcb := ["策略表示与判定函数", "策略加载路径"]
        components :=
          [ { name := "ExamplePolicyModel"
              spec := "internal"
              upstream := "local"
              version := "0.1.0"
              license := "MIT" } ]
        versions :=
          [ { component := "ExamplePolicyModel"
              kind := .pin
              ref := "0.1.0" } ]
        configs := []
        premises := [{ premiseId := "A-EXAMPLE-2", binder := "hPolicy" }]
        satisfiableBy := none
        discriminates := []
        source := "模板示例；无外部上游。"
        reviewedAt := "2026-12-04" } ]

/-- 分类视图：按 `category` slug 过滤条目，供「开箱即用」消费方按架构领域检索。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun entry => entry.category == category)

/-- 包的分类索引（去重后的分类 slug 列表）。 -/
def categoryIndex : List String :=
  entries.map (·.category) |>.eraseDups

/-- 引用串示例：`example-theorem-pack@0.1.0#example.isolation.default-deny`。 -/
example : pack.cite "example.isolation.default-deny"
    = "example-theorem-pack@0.1.0#example.isolation.default-deny" := rfl

end ExampleTheoremPack