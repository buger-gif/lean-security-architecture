# secarch-isolation — 租户隔离不变量定理包

`secarch-isolation` 是**理论包**（theory pack），在 `packs/core` 的公共语言之上把
「租户隔离」抽象成 5 条可证明的安全性质，并给出参考小模型、威胁模型、
可满足性/区分力/必要性伴随定理。

- 包 id：`secarch-isolation`，版本 `0.1.0`，许可 MIT，评审日期 `2026-12-04`
- 定理包格式：v1.3（类型唯一事实源是 [`packs/core/SecarchCore/Standard.lean`](../../core/SecarchCore/Standard.lean)）
- 条目状态：`modelChecked`（模型检查）/ `verified`（证据主体：`model`）
- 规范：[`packs/SPEC.md`](../../SPEC.md)；公共语言：[`packs/core`](../../core/README.md)

## 1 范围

本包证明：**当机制契约成立、配置快照与机制投影一致、且威胁模型被机制捕获时**，
在攻击闭包（`∃ tv ∈ tm, tv.attack s e s'`）下的每个可达状态都满足：

1. `isolation.no-cross-read` — 不存在跨租户读：读授权要么同租户，要么落在配置声明的共享面；
2. `isolation.no-cross-write` — 不存在跨租户写：写授权只存在于同租户且非共享的资源；
3. `isolation.noninterference-trace` — 跨租户单步非干扰：事件主体与 `p` 不同租户时，
   `p` 观察到的读/写访问矩阵行不变（单步观察等价）；
4. `isolation.shared-surface-controlled` — 共享面受控：跨租户读共享资源必须逐条经
   `shareAllow` 放行，且共享面不可写；
5. `isolation.resource-bounded` — 资源上界：任何读/写授权目标都落在主体的有限资源域内。

抽象模型一句话：状态是两张 `Principal → Resource → Bool` 访问矩阵（读、写），
主体与资源各带租户/归属函数；事件为 `read` / `write` / `grantRead` / `grantWrite` /
`revoke`；机制契约 `MechanismCorrect` 规定每一步的状态变化只可能来自事件声明的效果、
效果在策略允许范围内、且只增删「事件主体 × 事件目标」一条授权；
配置匹配 `ConfigMatches` 是机制投影与配置快照的等式（适配器通常 `rfl` 可证）。

## 2 假设（前提账本）

定理形状固定为三条前提（`packs/SPEC.md` §5.2），`Pack.lean` 的每条 entry 用
`premises` 映射到下列前提 id：

| premise id | binder | 陈述 | 性质 / owner | 失效后果 |
|---|---|---|---|---|
| `A-MECH-secarch-isolation` | `hMech` | `MechanismCorrect M cfg`：机制迁移只产生事件声明的效果，且效果在策略允许范围内（含「读/写只观察不修改」「授权只加一条」「撤销只删一条」「静默事件不改矩阵」「策略只放行隔离一致且域内的访问」） | **未证 transfer premise**，由适配器实现映射与证据（`PremiseKind.mechanism`） | 全部 5 条不变量失去证明基础 |
| `A-CFG-secarch-isolation` | `hCfg` | `ConfigMatches M cfg`：机制投影 `principalTenant` / `resourceTenant` / `policy` / `writePolicy` / `domain` 与配置快照字段一致 | 适配器可证（通常 `rfl`），本包参考模型已证 `refConfigMatches` | 配置与机制语义漂移，隔离边界失真 |
| `A-TM-secarch-isolation` | `hCover` | `ThreatModelCovers M.step tm`：威胁模型中的攻击向量都被机制迁移捕获 | 场景/适配器登记 | 攻击闭包不再包含真实攻击，结论降级为「未建模攻击」 |

`MechanismCorrect` **不在本包内证明**，是公开的未证假设：本包只证明
「若机制契约成立，则隔离不变量成立」。该假设已写入 `PackMeta.excludes`。

## 3 非目标（known limits）

- **实现层漏洞不在模型内**：容器逃逸、内核提权、RCE、内存破坏、解析器缺陷、TOCTOU
  等实现问题不被建模，也不被本包排除；它们由实现证据/渗透测试/适配器前提负责。
- **非干扰只到单步观察等价**：`isolation.noninterference-trace` 证明的是单步迁移下
  其他租户的行不变，**不是** trace 级等价，也不覆盖时序、缓存、功耗等侧信道。
- **不建模网络、存储、身份认证与密钥管理**；这些属于场景包/适配器。
- **抽象矩阵语义**：读写权限是 `Bool` 矩阵，不建模「能力句柄」「页表」「文件描述符」
  等具体机制，也不建模撤销竞态与并发交错（迁移是抽象关系，非并发语义）。
- **参考模型规模**：2 个主体、2 个业务资源 + 1 个共享面资源 + 1 个域外资源，
  用于证明前提可满足与非空虚，不代表全部生产配置。
- **有限资源域枚举完备性**由适配器负责：`Config.domain` 只作为上界使用，
  本包不证明配置域枚举本身完备。
- 无 Mathlib；不做概率、活性、信息流（lattice）级别的推理。

## 4 文件清单

```text
packs/theory/secarch-isolation/
├── lakefile.toml                  # name "SecarchIsolation"，require SecarchCore path "../../core"
├── lean-toolchain                 # leanprover/lean4:v4.36.0
├── .gitignore
├── SecarchIsolation.lean          # 入口：import 全部模块
├── SecarchIsolation/
│   ├── Standard.lean              # 仅做 SecarchCore.* 别名（SPEC §4）
│   ├── Interface.lean             # Mechanism / Config / MechanismCorrect / ConfigMatches
│   ├── Model.lean                 # 5 条不变量 + 参考小模型 + 单步 delta 引理
│   ├── Threats.lean               # 默认威胁模型（5 个 attack vector）与 Captured 证明
│   ├── Theorems/Isolation.lean    # 5 条安全性质主定理
│   ├── Companions.lean            # satisfiableBy / discriminates / necessity / nonvacuity
│   └── Pack.lean                  # pack : PackMeta + entries : List Entry
├── Audit.lean                     # #check + #print axioms 全量公理审计
├── pack-meta.lock.json            # 包元数据锁（gen_pack_lock.py 生成，可 --check 复验）
└── README.md
```

## 5 条目表（entry id ↔ 定理名 ↔ 前提）

| entry id | 定理名（Lean 全名） | 前提 | 结论（不变量） |
|---|---|---|---|
| `isolation.no-cross-read` | `SecarchIsolation.no_cross_read` | `hMech` + `hCfg` + `hCover` | `NoCrossRead M cfg` |
| `isolation.no-cross-write` | `SecarchIsolation.no_cross_write` | `hMech` + `hCfg` + `hCover` | `NoCrossWrite M cfg` |
| `isolation.noninterference-trace` | `SecarchIsolation.noninterference_trace` | `hMech` + `hCfg` + `hCover` | `NoninterferenceTrace M cfg tm` |
| `isolation.shared-surface-controlled` | `SecarchIsolation.shared_surface_controlled` | `hMech` + `hCfg` + `hCover` | `SharedSurfaceControlled M cfg` |
| `isolation.resource-bounded` | `SecarchIsolation.resource_bounded` | `hMech` + `hCfg` + `hCover` | `ResourceBounded M cfg` |

每条定理的结论都是 `SecarchCore.Invariant` 形式：
`Invariant (fun s e s' => ∃ tv ∈ tm, tv.attack s e s') M.init (X M cfg)`，
即「攻击闭包下所有可达状态满足不变量」。

### 5.1 威胁模型（`Threats.lean`）

| vector id | attack 谓词 | Captured 证明 |
|---|---|---|
| `TV-SECARCH-READ` | `M.step s e s' ∧ M.readTarget e ≠ none` | `readThreat_captured` |
| `TV-SECARCH-WRITE` | `M.step s e s' ∧ M.writeTarget e ≠ none` | `writeThreat_captured` |
| `TV-SECARCH-GRANT-READ` | `M.step s e s' ∧ M.grantReadTarget e ≠ none` | `grantReadThreat_captured` |
| `TV-SECARCH-GRANT-WRITE` | `M.step s e s' ∧ M.grantWriteTarget e ≠ none` | `grantWriteThreat_captured` |
| `TV-SECARCH-REVOKE` | `M.step s e s' ∧ M.revokeTarget e ≠ none` | `revokeThreat_captured` |

`defaultThreats M` 是上述 5 个向量的默认集合，`defaultThreats_covered` 证明
`ThreatModelCovers M.step (defaultThreats M)` 对任意机制成立（攻击谓词由构造包含
`M.step`，即威胁模型不超出机制迁移）。

### 5.2 伴随定理（`Companions.lean`，全部进 `Audit.lean`）

| 类别 | 定理 |
|---|---|
| satisfiableBy（每条 entry 一个） | `satisfiable_no_cross_read`、`satisfiable_no_cross_write`、`satisfiable_noninterference_trace`、`satisfiable_shared_surface_controlled`、`satisfiable_resource_bounded` |
| discriminates（每条 entry 一个） | `discriminates_no_cross_read`（配置放松）、`discriminates_no_cross_write`（配置放松）、`discriminates_noninterference_trace`（机制放松：读授权广播）、`discriminates_shared_surface_controlled`（机制放松：去掉读授权门控）、`discriminates_resource_bounded`（机制放松：去掉读授权门控） |
| 机制必要性 | `mechanism_necessity`（`MechanismCorrect` 假 ⇒ 跨租户读不变量破） |
| 配置必要性 | `config_necessity`、`config_necessity_write`（`ConfigMatches` 假 ⇒ 跨租户读/写不变量破） |
| 非空虚性 | `nonvacuity`（初始状态存在 + 攻击闭包可达的非初态存在且 4 条不变量同时成立） |

参考模型另证 `refMechanismCorrect` / `refConfigMatches`，用于证明三条前提可同时满足。

## 6 引用方式

- 引用串：`secarch-isolation@0.1.0#<entry-id>`，例如
  `secarch-isolation@0.1.0#isolation.no-cross-read`；机器可读清单位于
  [`SecarchIsolation/Pack.lean`](SecarchIsolation/Pack.lean)。
- Lake 依赖：在适配器/场景包的 `lakefile.toml` 中
  `require SecarchIsolation from "../../theory/secarch-isolation"`（按实际相对路径）。
- Lean 使用：`import SecarchIsolation`，然后

  ```lean
  theorem my_iso (M : SecarchIsolation.Mechanism) (cfg : SecarchIsolation.Config)
      (tm : List (SecarchCore.ThreatVector M.State M.Event))
      (hMech : SecarchIsolation.MechanismCorrect M cfg)
      (hCfg : SecarchIsolation.ConfigMatches M cfg)
      (hCover : SecarchCore.ThreatModelCovers M.step tm) :
      SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
        M.init (SecarchIsolation.NoCrossRead M cfg) :=
    SecarchIsolation.no_cross_read M cfg tm hMech hCfg hCover
  ```

- 适配器需要提供：`Mechanism` 的 16 个字段（状态/事件/迁移/语义投影/策略）、
  `Config` 快照、`MechanismCorrect` 的实现映射证据、`ConfigMatches` 的 `rfl` 证明。

## 7 验证

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd packs/theory/secarch-isolation
lake build                      # 0 error
lake env lean Audit.lean        # 公理审计：#print axioms 仅 propext / Quot.sound 或零公理
python3 ../../scripts/check_packs.py --pack packs/theory/secarch-isolation   # P0/P1/P2 检查（含未完成证明标记静态扫描）
```

构建产物在 `.lake/`（已 gitignore）；`Audit.lean` 覆盖 `Pack.lean` 的 5 个
`theoremName`、全部伴随定理与放松引理，并逐条 `#check` 锁定陈述。
