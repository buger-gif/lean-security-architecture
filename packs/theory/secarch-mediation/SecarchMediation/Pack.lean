import SecarchMediation.Standard

/-!
# SecarchMediation.Pack —— 包清单、前提账本与条目索引

本文件是 `secarch-mediation` 定理包的机器可读清单（SPEC §9）：

* `pack`：包级元数据（id / 版本 / 分类 / 许可 / 评审日期 / 模型外排除）；
* `premises`：前提账本（v1.3）——机制符合性、配置匹配、威胁模型覆盖三条前提；
* `entries`：六条中介安全性质条目的元数据；`theoremName` 指向真实 Lean 常量，
  `Audit.lean` 会逐条做 `#print axioms`，元数据与证明不允许脱节。

六条定理都以 SPEC §5.2 的三前提形状给出：
`hMech : MechanismCorrect M cfg`、`hCfg : ConfigMatches M cfg`、
`hCover : SecarchCore.ThreatModelCovers M.step tm`，
结论为攻击闭包 `∃ tv ∈ tm, tv.attack s e s'` 下的不变式。
-/

namespace SecarchMediation

/-- 包清单。`categories` 使用 `references/theorem-taxonomy.md` 的已登记 slug：
`policy-enforcement`（PEP/PDP 判定与执行的分离及一致性）。 -/
def pack : PackMeta :=
  { id := "secarch-mediation"
    title := "SecarchMediation：中介（PEP/PDP）的完全中介、默认拒绝、执行一致、不可绕过、撤销生效与 TOCTOU 无关理论包"
    version := "0.1.0"
    categories := ["policy-enforcement"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-04"
    formatVersion := "1.3"
    excludes :=
      [ "实现层漏洞（PEP 旁路、策略引擎解析缺陷、缓存竞态、TOCTOU 竞态窗口、内存破坏、框架/内核 CVE）不在模型内。",
        "MechanismCorrect 未证：机制符合性由假设账本 A-MECH-mediation 承担，属模型外转移前提。",
        "gen / revoked / tokens / checks / effects 是机制需暴露的 ghost 投影，不建模其物理存储、并发同步与审计管道实现；ghost 投影与实现状态的一致性属于 TCB。",
        "威胁模型覆盖（ThreatModelCovers）是前提而非结论：具体机制的威胁向量是否被抽象迁移捕获由适配器/场景包逐条登记。",
        "不建模身份认证、凭据的密码学强度与分发、策略语言的语义与求值、策略管理权限，也不建模 subject/action 的细化属性（二者只是 Nat 编号）。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id，供引用闭合校验。 -/
def premises : List Premise :=
  [ { id := "A-MECH-mediation"
      kind := .mechanism
      statement :=
        "具体机制满足 MechanismCorrect：(1) DecisionConsistent——决策投影等于 pdpDecide 的参考语义（撤销主体拒绝，命中的策略取策略结果，未命中按 defaultDeny）；(2) CheckStepSound——检查步只追加一条 Decision 记录并在 allow 时签发把请求绑定到当前 gen 的 token，且不改 gen/revoked/pepOn/effects；(3) EffectStepSound——执行步只在 PEP 开启、token 属当前 gen、决策为 allow 时追加 effect（checkGen=useGen=gen），且不改 gen/revoked/pepOn/checks/tokens；(4) AdminStepSound——管理步使 gen 前进、只增撤销集合、清空 tokens，且不改 checks/effects/pepOn。"
      owner := "architecture-review"
      evidence :=
        "E2：本包 Companions.lean 给出参考机制见证（referenceMechanism_correct）；具体实现的符合性由适配器以工程证据登记。"
      validUntil := "2027-12-04"
      ifFalse := ["mediation.complete-mediation", "mediation.default-deny",
                  "mediation.pep-pdp-consistent", "mediation.no-bypass",
                  "mediation.revocation-effective", "mediation.toctou-free"] }
    , { id := "A-CFG-mediation"
        kind := .config
        statement :=
          "配置快照满足 ConfigMatches：defaultDeny = true（未命中策略时失败即拒绝）；pepEnabled = true（PEP 开启）；初始状态 gen = 0、revoked = []、tokens = []、checks = []、effects = []、pepOn = pepEnabled。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Companions.lean 给出参考配置见证（referenceMechanism_configMatches）；配置快照由适配器逐项核对生成。"
        validUntil := "2027-12-04"
        ifFalse := ["mediation.complete-mediation", "mediation.default-deny",
                    "mediation.pep-pdp-consistent", "mediation.no-bypass",
                    "mediation.revocation-effective", "mediation.toctou-free"] }
    , { id := "A-TM-mediation"
        kind := .hypothesis
        statement :=
          "威胁模型覆盖：条目使用的威胁向量列表被抽象迁移捕获——TV-MED-EFFECT（执行事件引起的迁移）与 TV-MED-REVOKE（管理/撤销事件引起的迁移）都由机制 step 产生；具体机制的威胁向量集合需由适配器逐条证明 Captured。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Threats.lean 给出 threatModel_covers 见证（对任意 step 成立）；具体机制向量的登记与覆盖由适配器/场景包举证。"
        validUntil := "2027-12-04"
        ifFalse := ["mediation.complete-mediation", "mediation.default-deny",
                    "mediation.pep-pdp-consistent", "mediation.no-bypass",
                    "mediation.revocation-effective", "mediation.toctou-free"] }
    , { id := "A-FAIL-mode"
        kind := .config
        statement :=
          "失败分支开关是可信配置：policyLoaded / pdpAvailable / enforce 由部署控制面读取且不被请求方改写；failClosedDecide 只在两个可用性开关都为 true 时才调用 pdpDecide；enforce = false 表示显式选择的观察模式。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 FailCompanions.lean 给出开关组合的可满足见证（missingPolicyCfg / pdpDownCfg / observeCfg / enforceDenyCfg）；部署侧核对开关来源。"
        validUntil := "2027-12-05"
        ifFalse := ["mediation.fail-policy-missing-denies", "mediation.fail-pdp-error-denies",
                    "mediation.fail-observe-mode-admits", "mediation.fail-open-only-by-switch"] }
    , { id := "A-FAIL-tm"
        kind := .hypothesis
        statement :=
          "威胁模型覆盖：攻击者可造成策略未加载（A-FAIL-POLICY）、PDP 超时/崩溃（A-FAIL-PDP）、或在观察模式下触发只记录不拦截（A-FAIL-OBSERVE）；攻击者不能改写开关配置，也不能在三个开关全开且 PDP 返回 deny 时放行。"
        owner := "architecture-review"
        evidence :=
          "E2：FailCompanions.lean 对每个威胁向量给出区分力定理；具体机制的向量登记由适配器举证。"
        validUntil := "2027-12-05"
        ifFalse := ["mediation.fail-policy-missing-denies", "mediation.fail-pdp-error-denies",
                    "mediation.fail-observe-mode-admits", "mediation.fail-open-only-by-switch"] } ]

/-- 条目元数据。theoremName 指向 Theorems/Mediation.lean 中的三前提定理。 -/
def entries : List Entry :=
  [ { id := "mediation.complete-mediation",
      theoremName := "SecarchMediation.complete_mediation",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "完全中介：在任意可达状态下，每条已生效 effect（effects 中的记录）都对应一条同请求、判定为 allow、且 generation 与 effect 的 checkGen 相同的检查记录（checks 中的记录）。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影（gen / tokens / checks / effects）与实现状态的一致性"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.complete_mediation_satisfiable",
      discriminates := ["SecarchMediation.complete_mediation_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "Saltzer & Schroeder, The Protection of Information in Computer Systems (1975), complete mediation；Anderson, Computer Security Technology Planning Study (1972), reference monitor；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.default-deny",
      theoremName := "SecarchMediation.default_deny",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "失败即拒绝（fail-safe defaults）：在任意可达状态下，对任意请求，若策略未命中（pdpPolicy r = none），则决策为 deny。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影与实现状态的一致性"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.default_deny_satisfiable",
      discriminates := ["SecarchMediation.default_deny_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "Saltzer & Schroeder (1975), fail-safe defaults；NIST SP 800-207 (2020), Policy Decision Point / Policy Enforcement Point；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.pep-pdp-consistent",
      theoremName := "SecarchMediation.pep_pdp_consistent",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "PEP/PDP 一致：在任意可达状态下，每条已生效 effect 记录的 PEP 执行判定 pepDec 等于其 PDP 决策投影 pdpDec（执行与判定不脱节）。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影与实现状态的一致性"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.pep_pdp_consistent_satisfiable",
      discriminates := ["SecarchMediation.pep_pdp_consistent_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "NIST SP 800-207 (2020), PDP/PEP 分离；RFC 3198 Terminology for Policy-Based Management (2001)；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.no-bypass",
      theoremName := "SecarchMediation.no_bypass",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "不可绕过：在任意可达状态下，每条已生效 effect 都发生在 PEP 开启的状态（eff.pepOn = true），即不存在绕过 PEP 的执行路径。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影与实现状态的一致性"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.no_bypass_satisfiable",
      discriminates := ["SecarchMediation.no_bypass_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "Anderson (1972), reference monitor（不可绕过）；NIST SP 800-207 (2020), PEP 强制点；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.revocation-effective",
      theoremName := "SecarchMediation.revocation_effective",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "撤销生效：在任意可达状态下，(1) 状态中现存的 token 都是当前 generation 签发的（旧 generation 的 token 已被撤销清空）；(2) 对任意被撤销主体，其任意请求的决策为 deny。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影与实现状态的一致性",
              "撤销事件本身由可信管理通道发起，不在模型内"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.revocation_effective_satisfiable",
      discriminates := ["SecarchMediation.revocation_effective_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "NIST SP 800-53 撤销相关控制（AC-2/AC-3）、RFC 7009 Token Revocation (2013)；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.toctou-free",
      theoremName := "SecarchMediation.toctou_free",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "无检查-使用间隙：在任意可达状态下，每条已生效 effect 的检查 generation（checkGen）与生效 generation（useGen）相同，即决策与生效基于同一状态版本，不存在 check-use 窗口。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-MECH-mediation", "A-CFG-mediation", "A-TM-mediation"],
      tcb := ["Lean 4 内核与 SecarchCore.Reachable / ThreatModelCovers 语义",
              "机制暴露的 ghost 投影与实现状态的一致性",
              "generation 计数器的原子性与单调性（并发实现假设）"],
      premises := [{ premiseId := "A-MECH-mediation", binder := "hMech" },
                   { premiseId := "A-CFG-mediation", binder := "hCfg" },
                   { premiseId := "A-TM-mediation", binder := "hCover" }],
      satisfiableBy := some "SecarchMediation.toctou_free_satisfiable",
      discriminates := ["SecarchMediation.toctou_free_discriminates"],
      threatModel := ["TV-MED-EFFECT", "TV-MED-REVOKE"],
      source := "CWE-367 Time-of-check Time-of-use (TOCTOU) Race Condition；NIST SP 800-207 (2020), 状态版本与决策绑定；packs/theory/secarch-mediation/SecarchMediation/Theorems/Mediation.lean",
      reviewedAt := "2026-12-04" },
    { id := "mediation.fail-policy-missing-denies",
      theoremName := "SecarchMediation.fail_policy_missing_denies",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "策略缺失失败即拒绝：当策略未成功加载（policyLoaded = false）时，fail-closed 判定对任意请求返回 deny。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-FAIL-mode", "A-FAIL-tm"],
      tcb := ["Lean 4 内核与观测模型",
              "policyLoaded 反映真实加载状态（部署控制面）"],
      premises := [{ premiseId := "A-FAIL-mode", binder := "cfg" },
                   { premiseId := "A-FAIL-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchMediation.fail_policy_missing_denies_satisfiable",
      discriminates := ["SecarchMediation.fail_policy_missing_discriminates"],
      threatModel := ["TV-FAIL-POLICY"],
      source := "NIST SP 800-207 (2020) §3.2, 策略缺失时失败即拒绝；OWASP ASVS v4.0.3 (2021) V1.4, 默认拒绝；packs/theory/secarch-mediation/SecarchMediation/Failures.lean",
      reviewedAt := "2026-12-05" },
    { id := "mediation.fail-pdp-error-denies",
      theoremName := "SecarchMediation.fail_pdp_error_denies",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "PDP 不可用失败即拒绝：当 PDP 不可用（pdpAvailable = false，例如超时或崩溃）时，fail-closed 判定对任意请求返回 deny。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-FAIL-mode", "A-FAIL-tm"],
      tcb := ["Lean 4 内核与观测模型",
              "pdpAvailable 的探测语义与超时阈值（包外）"],
      premises := [{ premiseId := "A-FAIL-mode", binder := "cfg" },
                   { premiseId := "A-FAIL-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchMediation.fail_pdp_error_denies_satisfiable",
      discriminates := ["SecarchMediation.fail_pdp_error_discriminates"],
      threatModel := ["TV-FAIL-PDP"],
      source := "NIST SP 800-207 (2020) §3.2, PDP 不可用时失败关闭；CWE-636 Not Failing Securely；packs/theory/secarch-mediation/SecarchMediation/Failures.lean",
      reviewedAt := "2026-12-05" },
    { id := "mediation.fail-observe-mode-admits",
      theoremName := "SecarchMediation.fail_observe_mode_admits",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "观察模式放行：当 enforce = false 时，放行谓词恒为 true（只记录不拦截），与 PDP 判定无关。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-FAIL-mode", "A-FAIL-tm"],
      tcb := ["Lean 4 内核与观测模型",
              "观察模式的启用/退出由部署控制面控制"],
      premises := [{ premiseId := "A-FAIL-mode", binder := "cfg" },
                   { premiseId := "A-FAIL-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchMediation.fail_observe_mode_admits_satisfiable",
      discriminates := ["SecarchMediation.fail_observe_mode_discriminates"],
      threatModel := ["TV-FAIL-OBSERVE"],
      source := "NIST SP 800-207 (2020) §2.3, 观察/仅记录模式；packs/theory/secarch-mediation/SecarchMediation/Failures.lean",
      reviewedAt := "2026-12-05" },
    { id := "mediation.fail-open-only-by-switch",
      theoremName := "SecarchMediation.fail_open_only_by_switch",
      layer := "mediation",
      category := "policy-enforcement",
      statement := "放行的唯一来源：若在 PDP 判定为 deny 的情况下仍被放行，则必有一个开关成立——观察模式（enforce = false）、策略未加载（policyLoaded = false）或 PDP 不可用（pdpAvailable = false）。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-FAIL-mode", "A-FAIL-tm"],
      tcb := ["Lean 4 内核与观测模型",
              "三个开关的读取与写入路径（部署控制面）"],
      premises := [{ premiseId := "A-FAIL-mode", binder := "cfg" },
                   { premiseId := "A-FAIL-tm", binder := "attacker" }],
      satisfiableBy := some "SecarchMediation.fail_open_only_by_switch_satisfiable",
      discriminates := ["SecarchMediation.fail_open_only_by_switch_discriminates"],
      threatModel := ["TV-FAILOPEN"],
      source := "Saltzer & Schroeder (1975), fail-safe defaults；NIST SP 800-207 (2020) §3.2；packs/theory/secarch-mediation/SecarchMediation/Failures.lean",
      reviewedAt := "2026-12-05" } ]


/-- 按类别取条目（供消费方渲染）。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun e => e.category == category)

/-- 条目类别索引。 -/
def categoryIndex : List String :=
  entries.map (fun e => e.category) |>.eraseDups

/-- 引用串示例：`pack.cite` 生成稳定的包内引用。 -/
example : pack.cite "mediation.complete-mediation" =
    "secarch-mediation@0.1.0#mediation.complete-mediation" := rfl

end SecarchMediation