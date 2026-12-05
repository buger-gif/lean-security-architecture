# secarch-mediation —— 中介（PEP/PDP）理论包

`secarch-mediation` 是 `lean-security-architecture` 定理包体系中的**中介（mediation）安全层**
理论包：用 Lean 4 形式化 PEP（Policy Enforcement Point）与 PDP（Policy Decision Point）
的判定—执行分离，证明六条中介安全性质，并在 `Failures.lean` 中证明四条失败分支性质
（策略缺失、PDP 不可用、观察模式、放行的唯一来源），共十条条目；每条都给出可满足
见证（satisfiableBy）与区分力反例（discriminates）。

| 项 | 值 |
|---|---|
| 包 id | `secarch-mediation` |
| Lean 包名 / 命名空间 | `SecarchMediation` |
| 版本 | `0.1.0` |
| 许可 | MIT |
| 格式版本 | 定理包格式 v1.3（`SecarchCore.formatVersion = "1.3"`） |
| 评审日期 | 2026-12-04 |
| 依赖 | `SecarchCore`（`packs/core`），Lean 4.36.0，**不依赖 Mathlib** |
| 入口 | `SecarchMediation.lean`；公理审计入口 `Audit.lean` |

## 1 范围（证明了什么）

六条安全性质均按 SPEC §5.2 的三前提形状给出：

```text
theorem <name> (M : Mechanism) (cfg : Config) (tm : List (ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg)          -- 机制符合性（前提，不证）
    (hCfg  : ConfigMatches M cfg)             -- 配置匹配（可证部分前提）
    (hCover : SecarchCore.ThreatModelCovers M.step tm) -- 威胁模型覆盖（前提）
    : SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init (<不变量> M cfg)
```

| # | 条目 id | 定理（`SecarchMediation.*`） | 不变量含义 |
|---|---|---|---|
| 1 | `mediation.complete-mediation` | `complete_mediation` | 每条已生效 effect 都有同请求、allow、同 generation 的检查记录（完全中介） |
| 2 | `mediation.default-deny` | `default_deny` | 策略未命中（`pdpPolicy r = none`）时决策为 deny（失败即拒绝） |
| 3 | `mediation.pep-pdp-consistent` | `pep_pdp_consistent` | 每条 effect 的 PEP 判定 `pepDec` = PDP 决策 `pdpDec`（判定与执行不脱节） |
| 4 | `mediation.no-bypass` | `no_bypass` | 每条 effect 都发生在 PEP 开启的状态（不存在绕过 PEP 的执行） |
| 5 | `mediation.revocation-effective` | `revocation_effective` | 现存的 token 都是当前 generation 签发；被撤销主体的请求决策为 deny |
| 6 | `mediation.toctou-free` | `toctou_free` | 每条 effect 的 `checkGen = useGen`（决策与生效基于同一状态版本） |
| 7 | `mediation.fail-policy-missing-denies` | `fail_policy_missing_denies` | `policyLoaded = false` 时 fail-closed 判定为 deny |
| 8 | `mediation.fail-pdp-error-denies` | `fail_pdp_error_denies` | `pdpAvailable = false`（超时/崩溃）时 fail-closed 判定为 deny |
| 9 | `mediation.fail-observe-mode-admits` | `fail_observe_mode_admits` | `enforce = false`（观察模式）时放行谓词恒为 true，只记录不拦截 |
| 10 | `mediation.fail-open-only-by-switch` | `fail_open_only_by_switch` | PDP 判 deny 仍放行 ⇒ 必是观察模式/策略未加载/PDP 不可用之一 |

条目 1–6 的结论都在**任意可达状态**上成立（`SecarchCore.Invariant`），并在攻击闭包
`∃ tv ∈ tm, tv.attack s e s'` 语义下归纳：证明先建立强不变式，再用
`SecarchCore.attacks_preserve_invariant` 提升到 SPEC 规定的形状。条目 7–10 是
`Failures.lean` 中的判定层结论，不经过状态机归纳；它们刻画"失败时是否关闭"而非
"正常路径的性质"。

## 2 建模（`Interface.lean` / `Model.lean`）

* **State**：`gen`（状态版本/generation）、`revoked`（被撤销主体列表）、`pepOn`、
  `tokens`（检查时签发、绑定到 generation 的凭证）、`checks`（决策记录历史）、
  `effects`（副作用执行历史）。
* **Event**：`check r`（PEP 请求 PDP 检查）、`commit r`（执行 effect）、
  `advance subj`（管理/撤销步：generation 前进、主体入撤销集合、清空 tokens）。
* **语义投影**：`request : Event → Option Request`、`effect : Event → Option Effect`、
  `decision : State → Request → Decision`；另外暴露 ghost 投影
  `gen / revoked / pepOn / tokens / checks / effects`。
* **`Config`**：`pdpPolicy : Request → Option Decision`、`defaultDeny`、`pepEnabled`。
* **`MechanismCorrect M cfg`**（前提，适配器登记）：四条契约的合取——
  `DecisionConsistent`（决策 = `pdpDecide` 参考语义）、`CheckStepSound`
  （检查步记账并签发绑定当前 gen 的 token）、`EffectStepSound`
  （执行步要求 PEP 开启、token 属当前 gen、决策 allow，effect 记录 `checkGen = useGen = gen`）、
  `AdminStepSound`（管理步 gen 前进、只增撤销集合、清空 tokens）。
* **`ConfigMatches M cfg`**（本包证明的配置契约）：`defaultDeny = true`、
  `pepEnabled = true`，且初始状态各字段为空、`pepOn = pepEnabled`。
* **参考模型** `referenceMechanism cfg`：`ReferenceStep` 的三种迁移实现上述机制，
  并证明 `referenceMechanism_correct` 与 `referenceMechanism_configMatches`，
  作为全部见证的证据地基。

## 3 假设（前提账本）

| 前提 id | kind | 内容 | 失效后果 |
|---|---|---|---|
| `A-MECH-mediation` | mechanism | 具体机制满足 `MechanismCorrect`（四条契约） | 六条条目全部失效 |
| `A-CFG-mediation` | config | 配置满足 `ConfigMatches`（`defaultDeny`/`pepEnabled` 为 true，初始状态为空） | 六条条目全部失效 |
| `A-TM-mediation` | hypothesis | 威胁向量 `TV-MED-EFFECT` / `TV-MED-REVOKE` 被机制迁移捕获（`ThreatModelCovers`） | 六条状态机条目全部失效 |
| `A-FAIL-mode` | config | `policyLoaded` / `pdpAvailable` / `enforce` 是可信部署配置；fail-closed 判定只在两个可用性开关都为 true 时调用 `pdpDecide` | 四条失败分支条目失效 |
| `A-FAIL-tm` | hypothesis | 攻击者可造成策略缺失、PDP 不可用或观察模式；不能改写开关，也不能在三开关全开且 PDP 拒绝时放行 | 四条失败分支条目失效 |

三者均登记在 `SecarchMediation/Pack.lean` 的 `premises`，owner 为 `architecture-review`，
有效期 `2027-12-04`；`Companions.lean` 分别给出参考实现见证。

## 4 非目标（excludes）

* 实现层漏洞（PEP 旁路、策略引擎解析缺陷、缓存竞态、TOCTOU 竞态窗口、内存破坏、
  框架/内核 CVE）不在模型内。
* `MechanismCorrect` 未证：机制符合性由 `A-MECH-mediation` 承担，属模型外转移前提。
* `gen / revoked / tokens / checks / effects` 是机制需暴露的 ghost 投影，不建模其物理
  存储、并发同步与审计管道实现；ghost 投影与实现状态的一致性属于 TCB。
* `ThreatModelCovers` 是前提而非结论：具体机制的威胁向量是否被捕获由适配器/场景包登记。
* 不建模身份认证、凭据密码学强度与分发、策略语言语义与求值、策略管理权限，
  也不建模 subject/action 的细化属性（二者只是 `Nat` 编号）。

## 5 条目元数据（`Pack.lean`）

每条 entry 均为 `status := .modelChecked`、`confidence := .verified`、
`evidenceSubject := some .model`、`layer := "mediation"`、`category := "policy-enforcement"`，
`premises` 映射 `hMech` / `hCfg` / `hCover` 到上表前提 id，`threatModel` 登记
`TV-MED-EFFECT` / `TV-MED-REVOKE`，并给出 `satisfiableBy` 与 `discriminates` 的真实定理名。
失败分支四条 layer 仍为 `mediation`（不新增安全层），`premises` 只映射
`A-FAIL-mode` / `A-FAIL-tm`，威胁向量分别为 `TV-FAIL-POLICY` / `TV-FAIL-PDP` /
`TV-FAIL-OBSERVE` / `TV-FAIL-OPEN`。

## 6 伴随定理（`Companions.lean`）

| 类别 | 定理（`SecarchMediation.*`） | 内容 |
|---|---|---|
| 可满足性 ×6 | `complete_mediation_satisfiable`、`default_deny_satisfiable`、`pep_pdp_consistent_satisfiable`、`no_bypass_satisfiable`、`revocation_effective_satisfiable`、`toctou_free_satisfiable` | 各条目存在满足 `MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers` 且结论成立的实例（参考机制 + 良构配置 + 空威胁向量；default-deny 用 `denyByDefaultConfig`） |
| 区分力 ×6 | `complete_mediation_discriminates`、`default_deny_discriminates`、`pep_pdp_consistent_discriminates`、`no_bypass_discriminates`、`revocation_effective_discriminates`、`toctou_free_discriminates` | 放松机制（`unsafeMechanism`：step 恒真/不记账）或关闭 `defaultDeny` 后，对应不变量在可达状态被具体反例破坏 |
| 机制必要性 | `mechanism_necessity` | `ConfigMatches` 成立但 `MechanismCorrect` 不成立时，完全中介不成立 |
| 配置必要性 | `config_necessity` | 机制正确但关闭 `defaultDeny` 时，失败即拒绝不成立（= `default_deny_discriminates`） |
| 非空虚 | `nonvacuity`、`reference_effect_reachable` | 存在非空初始状态与可达 effect 状态（`referenceMechanism` + `permissiveConfig` 走 check→commit 两步） |
| 参考见证 | `referenceMechanism_correct`、`referenceMechanism_configMatches`、`unsafeMechanism_configMatches`、`unsafeMechanism_not_correct`、`jumpTM_covers`、`jumpTM_reachable` | 可满足性证据与区分力反例的地基 |
| 失败分支可满足性 ×4 | `fail_policy_missing_denies_satisfiable`、`fail_pdp_error_denies_satisfiable`、`fail_observe_mode_admits_satisfiable`、`fail_open_only_by_switch_satisfiable` | 四个开关组合下条目结论成立的具体实例 |
| 失败分支区分力 ×4 | `fail_policy_missing_discriminates`、`fail_pdp_error_discriminates`、`fail_observe_mode_discriminates`、`fail_open_only_by_switch_discriminates` | 去掉 fail-closed 包装或把 observe 改成 enforce 后，对应结论不再成立 |
| 失败分支必要性 | `fail_mode_mechanism_necessity`、`fail_mode_config_necessity`、`fail_mode_nonvacuity` | 没有 fail-closed 包装时策略缺失静默放行；`enforce = false` 时拒绝策略也不拦截 |

`Threats.lean` 提供威胁向量 `threatModel` 与 `threatModel_covers`（对任意 step 成立）、
`covers_nil`。所有伴随定理均列入 `Audit.lean` 的 `#print axioms` 审计。

## 7 引用方式

* 机器可读清单：`SecarchMediation/Pack.lean` 的 `pack : PackMeta`、`premises`、`entries`；
  稳定引用串由 `pack.cite entryId` 生成，例如
  `secarch-mediation@0.1.0#mediation.complete-mediation`。
* 证明入口：`SecarchMediation.lean`（import 全部模块）。
* 公理审计：`Audit.lean`（`lake env lean Audit.lean`）。
* 仓库内按相对路径引用本包：

```lean
import SecarchMediation
open SecarchMediation
-- complete_mediation : ∀ (M cfg tm), MechanismCorrect M cfg → ConfigMatches M cfg →
--   ThreatModelCovers M.step tm → SecarchCore.Invariant (攻击闭包) M.init (CompleteMediation M cfg)
```

## 8 构建与验收

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd packs/theory/secarch-mediation
lake build                      # 期望：Build completed successfully（0 error，0 warning）
lake env lean Audit.lean        # 期望：所有定理仅依赖 propext / Classical.choice / Quot.sound 或无公理
```

仓库检查器：

```bash
python3 packs/scripts/check_packs.py --pack packs/theory/secarch-mediation
```

## 9 Known limits（简化与残余风险）

1. **generation 用自然数**：`gen` 单调递增、撤销时清空全部 token；不建模多版本 token
   的细粒度过期、时钟、并发交错（模型是顺序迁移语义），并发实现仍需额外的线性化证明。
2. **撤销集合单调增长**：`revoked` 只增不减，不建模重新授权/撤销撤销；token 清空是
   撤销生效的主要机制，不建模按主体/资源的细粒度 token 吊销（如 RFC 7009 的单 token 吊销）。
3. **无并发/无真实存储**：`checks`/`effects` 是 ghost 历史投影，模型不对其物理存储、
   审计管道、缓存一致性建模；这些属于 TCB（见 excludes）。
4. **策略语言未建模**：`pdpPolicy` 是抽象函数；不建模策略解析、优先级、冲突消解、
   策略注入；策略语义的正确性由 `A-MECH-mediation`/适配器承担。
5. **主体/动作是 `Nat`**：不建模属性、角色、资源层级与标签；因此本包证明的是
   “判定—执行管线”层面的性质，而非策略表达能力或最小权限。
6. **`ThreatModelCovers` 是前提**：本包用 `threatModel` 提供了 TV-MED-EFFECT /
   TV-MED-REVOKE 两个向量并证明其对任意 step 成立；具体机制的向量集合需由适配器逐条登记。
7. **`MechanismCorrect` 未证**：实现与抽象契约的符合性由适配器以工程证据登记（E2 级），
   本包内只证明参考机制满足契约（`referenceMechanism_correct`）。
8. **反例的构造性**：区分力反例使用 `unsafeMechanism`（step 恒真、不记账）与跳转到
   具体坏状态的威胁向量 `jumpTM`，说明放松前提后性质确实可被破坏；这不是实现层攻击的
   完整刻画，只用于证明“前提非冗余”。
9. **失败分支的开关是可信配置**：`policyLoaded` / `pdpAvailable` / `enforce` 的真实性
   由部署控制面保证（`A-FAIL-mode`），模型不证明探测/超时/开关切换的实现；观察模式是
   显式风险接受，不是"安全等价物"。

## 10 文件清单

```text
packs/theory/secarch-mediation/
├── lakefile.toml                 # name = "SecarchMediation"; require SecarchCore path "../../core"
├── lean-toolchain                # leanprover/lean4:v4.36.0
├── .gitignore
├── README.md                     # 本文件
├── Audit.lean                    # 公理审计入口（#print axioms）
├── SecarchMediation.lean         # 入口：import 全部模块
└── SecarchMediation/
    ├── Standard.lean             # 定理包格式 v1.3 标准别名（复制 SecarchCore.Standard）
    ├── Interface.lean            # Mechanism / Config / MechanismCorrect / ConfigMatches / 不变量定义
    ├── Model.lean                # 参考状态机 referenceMechanism 与契约/不变量证明基础
    ├── Threats.lean              # 威胁向量 threatModel 与覆盖见证
    ├── Theorems/Mediation.lean   # 六条条目定理（三前提形状）
    ├── Companions.lean           # satisfiableBy / discriminates / 必要性 / 非空虚
    ├── Failures.lean             # FailConfig / failClosedDecide / admits + 四条失败分支定理
    ├── FailCompanions.lean       # 失败分支的 satisfiableBy / discriminates / 必要性
    └── Pack.lean                 # pack : PackMeta + premises + entries : List Entry
```
