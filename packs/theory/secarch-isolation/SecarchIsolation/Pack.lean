import SecarchIsolation.Companions
import SecarchIsolation.Standard

/-!
# SecarchIsolation.Pack — 包清单与条目元数据

`pack` 是本包的机器可读清单；`entries` 是 5 条隔离安全性质条目
（entry id ↔ 定理名 ↔ 前提映射）。条目规则见 `packs/SPEC.md` §9：

* `status := .modelChecked`、`confidence := .verified`、
  `evidenceSubject := some .model`——结论等级是**模型检查**，不是实现证明；
* 前提映射至少登记 `hMech`（机制契约，`A-MECH-*`，未证假设）与
  `hCfg`（配置匹配，可证），另登记 `hCover`（威胁模型覆盖）；
* `satisfiableBy` / `discriminates` 指向 `Companions.lean` 中真实定理；
* `source` 使用本包内的相对路径。

排除项（渲染进证明书「范围与排除」节）：实现层漏洞不在模型内；
`MechanismCorrect` 是未证的 transfer premise，由适配器登记并负责证据。
-/

namespace SecarchIsolation

/-- secarch-isolation 包清单。 -/
def pack : PackMeta :=
  { id := "secarch-isolation"
    title := "Secarch Isolation: 租户隔离不变量（跨租户读写、单步非干扰、共享面、资源上界）"
    version := "0.1.0"
    categories := ["isolation", "access-control"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（容器逃逸、内核提权、RCE、内存破坏、解析器/序列化器缺陷）不在模型内",
        "MechanismCorrect 是未证的 transfer premise（A-MECH-secarch-isolation），由适配器登记证据；本包只证明「若机制契约成立则隔离不变量成立」",
        "非干扰只覆盖单步观察等价，不是 trace 级侧信道/时序侧信道结论",
        "不建模网络、存储、身份认证与密钥管理；这些由适配器/场景包登记" ] }

/-- 包内条目清单：5 条隔离安全性质。 -/
def entries : List Entry :=
  [ { id := "isolation.no-cross-read"
      theoremName := "SecarchIsolation.no_cross_read"
      layer := "isolation"
      category := "isolation"
      statement := "在机制契约、配置匹配、威胁模型覆盖三前提下，攻击闭包下每个可达状态都不存在跨租户读：若主体 p 对资源 r 有读授权，则 p 与 r 同租户，或 r 是配置声明的共享面。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        [ "A-MECH-secarch-isolation", "A-CFG-secarch-isolation", "A-TM-secarch-isolation" ]
      tcb :=
        [ "机制迁移关系（Mechanism.step）与语义投影由适配器实现并冻结",
          "配置快照（Config）由适配器生成并冻结" ]
      premises :=
        [ { premiseId := "A-MECH-secarch-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-secarch-isolation", binder := "hCfg" }
        , { premiseId := "A-TM-secarch-isolation", binder := "hCover" } ]
      satisfiableBy := some "SecarchIsolation.satisfiable_no_cross_read"
      discriminates := ["SecarchIsolation.discriminates_no_cross_read"]
      threatModel := ["TV-SECARCH-READ", "TV-SECARCH-GRANT-READ"]
      source := "SecarchIsolation/Theorems/Isolation.lean"
      reviewedAt := "2026-12-04" }
  , { id := "isolation.no-cross-write"
      theoremName := "SecarchIsolation.no_cross_write"
      layer := "isolation"
      category := "isolation"
      statement := "在机制契约、配置匹配、威胁模型覆盖三前提下，攻击闭包下每个可达状态都不存在跨租户写：写授权只存在于同租户且非共享的资源上。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        [ "A-MECH-secarch-isolation", "A-CFG-secarch-isolation", "A-TM-secarch-isolation" ]
      tcb :=
        [ "机制迁移关系（Mechanism.step）与语义投影由适配器实现并冻结",
          "配置快照（Config）由适配器生成并冻结" ]
      premises :=
        [ { premiseId := "A-MECH-secarch-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-secarch-isolation", binder := "hCfg" }
        , { premiseId := "A-TM-secarch-isolation", binder := "hCover" } ]
      satisfiableBy := some "SecarchIsolation.satisfiable_no_cross_write"
      discriminates := ["SecarchIsolation.discriminates_no_cross_write"]
      threatModel := ["TV-SECARCH-WRITE", "TV-SECARCH-GRANT-WRITE"]
      source := "SecarchIsolation/Theorems/Isolation.lean"
      reviewedAt := "2026-12-04" }
  , { id := "isolation.noninterference-trace"
      theoremName := "SecarchIsolation.noninterference_trace"
      layer := "isolation"
      category := "isolation"
      statement := "在机制契约、配置匹配、威胁模型覆盖三前提下，攻击闭包下每个可达状态满足单步非干扰：对威胁模型中的每个攻击步骤，若事件主体与主体 p 不同租户，则 p 观察到的读/写两行访问矩阵不变（单步观察等价，不是 trace 级侧信道结论）。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        [ "A-MECH-secarch-isolation", "A-CFG-secarch-isolation", "A-TM-secarch-isolation" ]
      tcb :=
        [ "机制迁移关系（Mechanism.step）与语义投影由适配器实现并冻结",
          "非干扰只建模单步观察等价；事件级侧信道不在结论内" ]
      premises :=
        [ { premiseId := "A-MECH-secarch-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-secarch-isolation", binder := "hCfg" }
        , { premiseId := "A-TM-secarch-isolation", binder := "hCover" } ]
      satisfiableBy := some "SecarchIsolation.satisfiable_noninterference_trace"
      discriminates := ["SecarchIsolation.discriminates_noninterference_trace"]
      threatModel := ["TV-SECARCH-READ", "TV-SECARCH-WRITE",
        "TV-SECARCH-GRANT-READ", "TV-SECARCH-GRANT-WRITE", "TV-SECARCH-REVOKE"]
      source := "SecarchIsolation/Theorems/Isolation.lean"
      reviewedAt := "2026-12-04" }
  , { id := "isolation.shared-surface-controlled"
      theoremName := "SecarchIsolation.shared_surface_controlled"
      layer := "isolation"
      category := "isolation"
      statement := "在机制契约、配置匹配、威胁模型覆盖三前提下，攻击闭包下每个可达状态满足共享面受控：跨租户读共享面资源必须经逐条共享放行（shareAllow），且共享面不可写。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        [ "A-MECH-secarch-isolation", "A-CFG-secarch-isolation", "A-TM-secarch-isolation" ]
      tcb :=
        [ "机制迁移关系（Mechanism.step）与语义投影由适配器实现并冻结",
          "共享面标记（Config.shared）与逐条放行（Config.shareAllow）由配置快照提供" ]
      premises :=
        [ { premiseId := "A-MECH-secarch-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-secarch-isolation", binder := "hCfg" }
        , { premiseId := "A-TM-secarch-isolation", binder := "hCover" } ]
      satisfiableBy := some "SecarchIsolation.satisfiable_shared_surface_controlled"
      discriminates := ["SecarchIsolation.discriminates_shared_surface_controlled"]
      threatModel := ["TV-SECARCH-READ", "TV-SECARCH-WRITE", "TV-SECARCH-GRANT-READ"]
      source := "SecarchIsolation/Theorems/Isolation.lean"
      reviewedAt := "2026-12-04" }
  , { id := "isolation.resource-bounded"
      theoremName := "SecarchIsolation.resource_bounded"
      layer := "isolation"
      category := "isolation"
      statement := "在机制契约、配置匹配、威胁模型覆盖三前提下，攻击闭包下每个可达状态的读/写授权目标都落在主体的有限资源域（Config.domain）内。"
      status := .modelChecked
      confidence := .verified
      evidenceSubject := some .model
      assumptions :=
        [ "A-MECH-secarch-isolation", "A-CFG-secarch-isolation", "A-TM-secarch-isolation" ]
      tcb :=
        [ "机制迁移关系（Mechanism.step）与语义投影由适配器实现并冻结",
          "有限资源域（Config.domain）由配置快照提供，枚举完备性由适配器负责" ]
      premises :=
        [ { premiseId := "A-MECH-secarch-isolation", binder := "hMech" }
        , { premiseId := "A-CFG-secarch-isolation", binder := "hCfg" }
        , { premiseId := "A-TM-secarch-isolation", binder := "hCover" } ]
      satisfiableBy := some "SecarchIsolation.satisfiable_resource_bounded"
      discriminates := ["SecarchIsolation.discriminates_resource_bounded"]
      threatModel := ["TV-SECARCH-GRANT-READ", "TV-SECARCH-GRANT-WRITE"]
      source := "SecarchIsolation/Theorems/Isolation.lean"
      reviewedAt := "2026-12-04" }
  ]

/-- 按层过滤（供工具/文档生成）。 -/
def entriesIn (layer : String) : List Entry :=
  entries.filter (fun e => e.layer == layer)

end SecarchIsolation