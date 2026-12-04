# meta.json 字段说明

结论先行：`meta.json` 是 case 的**机器可读状态卡**，只放标识、决策三维度、覆盖计数与产物清单；证据正文、哈希、日志放证书与证据文件。机器校验以 [assets/schemas/meta.schema.json](../assets/schemas/meta.schema.json) 为准，语义校验用 [scripts/check_case.py](../scripts/check_case.py)。

## 1. 校验链

```bash
python3 scripts/check_case.py --case cases/<case-id>          # 18 文件契约 + schema + 一致性（light case：2 文件轻量契约）
python3 scripts/check_case.py --case cases/<case-id> --lean   # 22 文件契约，并要求 lake build
./scripts/check.sh --case cases/<case-id>                     # 集成入口（转调 check_case）
```

`check_case.py` 逐项检查：文件清单齐备、`meta.json` 通过 schema（draft-07 子集，stdlib 实现）、`case_id` 与目录名一致、`lean_proof` 与 `lean/` 目录存在性一致、`modeled ≤ total`、`created_at ≤ updated_at`、`options` 与磁盘 option-card 一致且含 O0、`artifacts` 为相对路径且都存在并覆盖必填文件、无未替换的模板占位符（双花括号包裹、模板变量形如 CASE_ID 被整体替换）、证书 1–14 节齐全且结论卡含 `claim_status`/`decision`/`decision_grade`、`decision.md` 含 `claim_status`/`decision`/`decision_grade`、`lean/` 存在时 `lake build` 通过。`meta.light=true` 的 case 按 2 文件轻量契约校验：不要求 lanes/、证明书与 Lean，但仍要求 `meta.json` 通过 schema、`decision.md` 六个固定二级标题齐全。`decision_grade` 档位与 `deficit` 是否完整属语义项，由评审按 [review-checklist.md](review-checklist.md) 检查。退出码：0 通过 / 1 失败 / 2 调用或工具问题。

## 2. 必填字段（18 项）

### 标识与时间

| 字段 | 类型 | 枚举 / 格式 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `schema_version` | integer | const `1` | 是 | 契约版本；升版需迁移模板与 `check_case` |
| `case_id` | string | `^[a-z0-9][a-z0-9-]{0,63}$`（1–64 字符） | 是 | kebab-case，**必须等于 case 目录名** |
| `title` | string | 1–200 字符 | 是 | 一句话标题，写决策问题而非系统名 |
| `owner` | string | 1–120 字符 | 是 | 决策 owner 的**角色**，不写个人姓名 |
| `created_at` | string | `YYYY-MM-DD` | 是 | 创建日期 |
| `updated_at` | string | `YYYY-MM-DD` | 是 | 最近更新日期；不得早于 `created_at` |

### 轨道与入口

| 字段 | 类型 | 枚举 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `type` | string | `security` / `business` | 是 | 轨道。`business` 见 §6：不跑 Lean、不输出 A–D、证据用 EB0–EB3 |
| `reversibility` | string | `type1` / `type2` | 是 | Type1 不可逆 / 高切换成本（需完整证明链，禁止 light）；Type2 可逆 / 低切换成本（可用轻量模式，`light=true` 时固定 `type2`） |
| `entry` | string | `I1`–`I5` | 是 | 入口类型：I1 新设计 / I2 既有评审 / I3 事件驱动 / I4 选型 / I5 合规取证 |
| `route` | string | `R1`–`R5` | 是 | 路由，见 [workflows.md](workflows.md) |
| `lane_mode` | string | `solo` / `team` / `independent` | 是 | 评审独立性模式：solo 最高 B；team/independent 才可能 A（见 [lanes.md](lanes.md)） |

### 决策三维度

| 字段 | 类型 | 枚举 / 结构 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `claim_status` | string | `proved` / `conditional` / `refuted` / `unknown` | 是 | **真值维度**：主张在模型边界内的真假；`refuted` 时 `decision` 不得为 go |
| `decision` | string | `go` / `go-with-controls` / `pilot` / `no-go` / `defer` | 是 | **决策维度**：现在做什么，不是证据等级 |
| `deficit` | array\<object\> | 每项 `{gap, owner, due, closing_evidence}` | 有缺口时必填（schema 允许缺省，评审按语义检查） | **缺口维度**：还缺什么、谁补、何时补、拿什么关闭 |

### 决策建议档位（不是真值等级）

| 字段 | 类型 | 枚举 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `decision_grade` | string \| null | `A` / `B` / `C` / `D` / `null` | 是 | **决策建议档位 A–D**，由证据完备度决定，不能替代 `claim_status`：A=模型内已证+五项义务齐全+覆盖实测 100%（`coverage.measured=true`、`modeled==total>0`、`out_of_scope` 为空）+A 级假设 ≥E2 且至少一项非作者独立验证+评审非作者且披露 COI+无 open defeater；B=模型内已证但覆盖（含任何 out-of-scope 项）、假设或独立性有一项不足；C=模型不完整/无证明/证据缺失（≠已被反驳）；D=refuted 或关键假设被证据反驳，不得上线；`null`=未评级 |

`schema` 里的 `description` 是简写，语义以上表与 [certificate-template.md](certificate-template.md) 的"结论等级速查"为准。派生规则（评审与 `check_case` 之外的语义校验）：`refuted` → D；证据 `unavailable` → 最高 C 且不得判 D；任何 `out_of_scope` 非空 → 最高 B；自评 A 无效（A 需 I≥I2 非作者评审 + COI 披露）；solo 最高 B；`light=true` 的 case 不得 `proved`、不得 A（有可复用定理/证据可 B，否则 C）。

### 覆盖与产物

| 字段 | 类型 | 约束 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `coverage` | object | `{modeled:int≥0, total:int≥0, vectors:string\|null, out_of_scope:string[]}` | 是 | 覆盖计数。`total=0` 表示**未测量**，不得展示为 100%；`modeled ≤ total`；`vectors` 是清单相对路径（当前为 `assets/vectors/k8s-escape.yaml`）；`out_of_scope` 列未建模向量 id |
| `options` | array\<string\> | minItems 3 | 是 | 磁盘上的 `options/<O*>/option-card.md` 相对路径；必须含 O0 基线；与磁盘实际 option-card 完全一致 |
| `artifacts` | array\<string\> | minItems 18 | 是 | case 目录内相对路径清单；必须包含 18 个契约文件（`--lean` 时 22 个），且每一项都真实存在；不得绝对路径或含 `..` |
| `lean_proof` | boolean | true / false | 是 | 是否有 Lean 证明工程；必须与 `lean/` 目录是否存在一致；`true` 时跑 `lake build` |

**关于哈希/版本**：`meta.coverage` 不存 manifest 哈希（避免自指与过期）。清单的版本与 SHA-256 记在清单文件头（`assets/vectors/k8s-escape.yaml` 的 `version`）与证书 §9（版本 + `sha256sum` 输出），由 `coverage.py` 打印供引用。任务卡若提到 `manifest`/`hash`，对应 `coverage.vectors` + 证书 §9，不新增 meta 字段（schema `additionalProperties:false` 会拒绝）。

## 3. 可选字段

| 字段 | 类型 | 含义 |
|---|---|---|
| `light` | boolean | `true` = 轻量（Type2）case：2 文件契约（`meta.json` + `decision.md`），不要求 lanes/、证明书与 Lean；必须同时 `reversibility=type2`、`lean_proof=null`（未生成 Lean 工程）；等级上限 B（需可复用定理/证据支撑），不得 A、不得 `proved` |
| `deficit` | array\<object\> | 缺口台账：每项 `{gap, owner, due, closing_evidence}`；有缺口时必填（三维度之一；`claim_status=proved` 且无缺口时才可省略） |
| `notes` | string | 自由备注，不承载证据 |

## 4. 最小示例（安全轨道，片段）

```json
{
  "schema_version": 1,
  "case_id": "example-tenant-isolation",
  "title": "多租户对象存储前缀隔离是否阻止跨租户写入",
  "owner": "架构评审组",
  "created_at": "2026-01-01",
  "updated_at": "2026-01-01",
  "type": "security",
  "reversibility": "type1",
  "entry": "I1",
  "route": "R1",
  "lane_mode": "independent",
  "claim_status": "conditional",
  "decision": "go-with-controls",
  "decision_grade": "B",
  "coverage": {
    "modeled": 0,
    "total": 0,
    "vectors": null,
    "out_of_scope": []
  },
  "options": [
    "options/O0-status-quo/option-card.md",
    "options/O1-minimal/option-card.md",
    "options/O2-target/option-card.md"
  ],
  "artifacts": ["meta.json", "decision-brief.md", "threat-model.md", "assumptions.md", "decision-matrix.md", "tradeoff.md", "adr.md", "lanes/logic.md", "lanes/attack.md", "lanes/evidence.md", "lanes/ops.md", "lanes/governance.md", "options/O0-status-quo/option-card.md", "options/O1-minimal/option-card.md", "options/O2-target/option-card.md", "proof-certificate.md", "review.md", "decision.md"],
  "lean_proof": true
}
```

完整 18/22 文件清单见 `assets/templates/case/`；新建 case 用 `python3 scripts/new_case.py --id <case-id> --title "<标题>" --owner <角色> --out ./cases`（加 `--lean` 生成 22 文件工程），不要手抄。Type2 且不需要 Lean 时用 `--light`：只生成 `meta.json` + `decision.md` 两个文件（`meta.light=true`、`reversibility=type2`、`lean_proof=null`），校验用 `./scripts/check.sh --case cases/<id> --no-lean` 或 `python3 scripts/check_case.py --case cases/<id>`，详见 [workflows.md](workflows.md) §4。

## 5. 常见错误

| 错误 | 后果 | 改法 |
|---|---|---|
| `coverage.total=0` 却在结论书写"覆盖 100%" | 无来源数字，评审退回 | 未测量写"未测量"；有清单才填分子/分母 |
| `decision_grade=A` 但 `lane_mode=solo` | 自评 A 无效 | 降 B，或补 I≥I2 非作者评审与 COI 披露 |
| `artifacts` 漏列文件或列了不存在的文件 | `check_case` 失败 | 用 `new_case.py` 生成，改文件后同步清单 |
| `options` 只有 2 项或没有 O0 | 选项门失败 | 至少 3 个机制不同选项，O0 必选 |
| `case_id` 与目录名不一致 | 校验失败 | 二者统一为 kebab-case |
| `type=business` 却填 `decision_grade=A` | 业务轨道不适用 A–D | 填 `null`，证据用 EB0–EB3（见 [business-constraints.md](business-constraints.md)） |
| 把 `updated_at` 当天填成未来日期 | 有效期/复审计算混乱 | 只填实际日期 `YYYY-MM-DD` |
| `light=true` 却填 `reversibility=type1` 或 `lean_proof=true` | 轻量契约自相矛盾 | light 固定 Type2；需要 Lean 就走完整契约 |
| `light=true` 却写 `claim_status=proved` 或 `decision_grade=A` | 轻量 case 无证明书/lanes/Lean，等级上限 B | 有可复用定理/证据支撑可 B，否则 C |
| `decision` 与 `claim_status` 互相冒充（用 `go` 顶替 `proved`） | 三维度被合并，结论不可审 | 三维度分开写；档位只写 `decision_grade` |

## 6. 两条轨道的字段差异

| 字段 | 安全轨道 `type=security` | 业务轨道 `type=business` | schema 是否强制 |
|---|---|---|---|
| `claim_status` | 四值均可 | 通常只 `unknown` / `conditional` | 否（约定，评审检查） |
| `decision_grade` | A–D 或 null | `null` | 否（约定） |
| `lean_proof` | 模型内结论默认 `true` | 通常 `false` | 是（与 `lean/` 目录一致） |
| `coverage` | 清单 + 分子/分母 | 不看覆盖；`modeled=0,total=0` | 是（字段结构） |
| 证据等级 | E0–E3（[method.md](method.md)） | EB0–EB3（[business-constraints.md](business-constraints.md)） | 否（证据文件内） |
| 主产物 | `proof-certificate.md` 14 节 | business decision record（decision.md） | 是（文件清单一致） |

约定项由评审执行；`check_case` 目前只校验结构与枚举，不判断业务/安全语义是否匹配。`light=true` 的 case 只适用于安全轨道的 Type2 轻量路径；业务轨道不走 light（用 `type=business` 的 decision record）。

## 7. 索引

- Schema：[../assets/schemas/meta.schema.json](../assets/schemas/meta.schema.json)
- 校验器：[../scripts/check_case.py](../scripts/check_case.py)、[../scripts/check.sh](../scripts/check.sh)
- 模板：`assets/templates/case/meta.json`
- 门槛与退回：G0–G4 见 [review-checklist.md](review-checklist.md)
- 业务轨道：[business-constraints.md](business-constraints.md)
- 独立性与 lane_mode：[lanes.md](lanes.md)
