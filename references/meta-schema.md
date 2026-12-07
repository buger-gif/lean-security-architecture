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
| `type` | string | `security` / `business` | 是 | 轨道。`business` 见 §6：不跑 Lean、不输出 S–C 等级、证据用 EB0–EB3 |
| `reversibility` | string | `type1` / `type2` | 是 | Type1 不可逆 / 高切换成本（需完整证明链，禁止 light）；Type2 可逆 / 低切换成本（可用轻量模式，`light=true` 时固定 `type2`） |
| `entry` | string | `I1`–`I5` | 是 | 入口类型：I1 新设计 / I2 既有评审 / I3 事件驱动 / I4 选型 / I5 合规取证 |
| `route` | string | `R1`–`R5` | 是 | 路由，见 [workflows.md](workflows.md) |
| `lane_mode` | string | `solo` / `team` / `independent` | 是 | 评审独立性模式：solo 自评最高 A；team/independent 才可能 S（见 [lanes.md](lanes.md)） |

### 决策三维度

| 字段 | 类型 | 枚举 / 结构 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `claim_status` | string | `proved` / `conditional` / `refuted` / `unknown` | 是 | **真值维度**：主张在模型边界内的真假；`refuted` 时 `decision` 不得为 go |
| `decision` | string | `go` / `go-with-controls` / `pilot` / `no-go` / `defer` | 是 | **决策维度**：现在做什么，不是证据等级 |
| `deficit` | array\<object\> | 每项 `{gap, owner, due, closing_evidence}` | 有缺口时必填（schema 允许缺省，评审按语义检查） | **缺口维度**：还缺什么、谁补、何时补、拿什么关闭 |

### 决策建议档位（不是真值等级）

| 字段 | 类型 | 枚举 | 必填 | 含义与校验 |
|---|---|---|---|---|
| `decision_grade` | string \| null | `S` / `A` / `B` / `C` / `null` | 是 | **决策建议档位 S–C**（S 最高，C 为被排除），由最弱的必要条件决定，不做加权平均，不能替代 `claim_status`：S=实际验证通过（模型内已证且关键 PO 全 proved/非空虚且有区分 witness、公理干净、覆盖实测 100%〔`coverage.measured=true`、`modeled==total>0`、`out_of_scope` 为空〕、关键假设 ≥E2 且至少一项由 I≥I2 独立验证、非作者评审 I≥I2 + COI 披露、净收益为正、无 open defeater、有实现级验证证据、`decision=go`）；A=理论最高档（模型内已证或条件成立、机器检查齐全、关键假设 ≥E1、理论缺口全部登记、净收益不为零或负、允许已登记覆盖缺口、不要求独立评审（solo/自证须披露；I≥I2 非作者评审只在 S 档要求），但不得当"已验证可用"）；B=未验证/仅论证参考（`claim_status=unknown`、关键证据 `unavailable`、无可审计证明或模型不完整、净收益未证或为零、覆盖不可测）；C=被排除（`refuted`、硬约束失败、净收益为负且无补偿、主威胁路径仍可达却对外声称挡住）；`null`=未评级。等级与 `decision` 必须相容：只有 S 可 `go`；A 只能 `go-with-controls`/`pilot`；B 只能 `pilot`/`defer`；C 必须 `no-go` |

`schema` 里的 `description` 是简写，语义以上表与 [certificate-template.md](certificate-template.md) 的"结论等级速查"及 [method.md](method.md) §1.3 / §1.6 为准。派生规则（评审与 `check_case` 之外的语义校验）：`refuted` → C；证据 `unavailable` → 封顶 B；任何 `out_of_scope` 非空或覆盖 <100% → 封顶 A；自评 S 无效（S 需 I≥I2 非作者评审 + COI 披露，AI 复核最多 I1）；solo/AI 自评最高 A；没有模型（无 Lean/无证明）→ 最高 B；`light=true` 的 case 不得 `proved`、不得 S（有可复用定理/证据可 A，否则 B；`null` 允许）；证据过期不得支撑 S（结论降为 A 档）。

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
| `light` | boolean | `true` = 轻量（Type2）case：2 文件契约（`meta.json` + `decision.md`），不要求 lanes/、证明书与 Lean；必须同时 `reversibility=type2`、`lean_proof=null`（未生成 Lean 工程）；档位最高 A（理论最高档，需可复用定理/证据支撑），不得 S、不得 `proved` |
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
  "decision_grade": "A",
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

## 4.1 `adaptive`（可选，对抗与治理保证台账）

证明型结论之外的控制（设备信号、检测、响应、接受）写在这里；治理型控制（F2–F4）按 `control_class=empirical` 或 `hybrid` 登记，非 12 类威胁场景的 `threat_scenarios` 写 `other`，细节进人读字段（见 [governance-assurance.md](governance-assurance.md) §6）；`required=false` 时不检查，`required=true` 时 `check_case` 强制下列字段。

```json
"adaptive": {
  "required": false,
  "threat_scenarios": ["browser-malicious-site"],
  "claims": [{
    "id": "AC-1",
    "statement": "设备指纹作为风险信号，不作为认证因子",
    "control_class": "empirical",
    "assurance_state": "evidenced",
    "evidence": "telemetry/report-2026-12.json#p3",
    "bypass_cost": {"floor": "$50–数百/分钟级", "slope": "换变体不增加", "half_life": "2 周"},
    "denominator": {"scope_hash": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", "n": 180, "k": 42},
    "valid_until": "2027-06-30",
    "owner": "security"
  }],
  "response": {"mttd_p90": "15m", "mttc_p90": "1h", "rollback_p90": "10m", "kill_switch_tested_at": "2026-12-01"},
  "acceptance": {"owner": "CISO", "limit": "单次 ≤ ¥X；组合 ≤ ¥Y", "expiry": "2027-03-31", "compensating": "检测 + 限速", "insurance_net": "免赔 ¥A；净回收 ≤ ¥B"}
}
```

- `control_class`：`formal`（有 Lean/机器证明）、`empirical`（实测/遥测）、`hybrid`（两者都有）；经验型不得冒充 `proved`。
- `denominator`：`n` 为分母、`k` 为已验数；`0 <= k <= n`，`n >= 5`，`scope_hash` 为 64 位十六进制。`k=0` 表示未测，允许，但不得写检出率。
- `valid_until`：ISO 日期，必须晚于今天且不超过 5 年。
- `assurance_state`：`asserted → evidenced → independently_verified → certified`；四档是“证据来源 + 独立性”，不是强度阶梯；`certified` 只用于 empirical/hybrid 的第三方认证，必须带 `certificate_id` 与范围；`valid_until` 过期自动降级。
- `bypass_cost`：`floor/slope/half_life` 三个字符串；`auth_factor` 取 `yes/no/step-up`；`auth_factor="yes"` 时若主张里出现 fingerprint/device_id/设备 ID/指纹，`check_case` 直接失败；`step-up` 只表示升档，不套证明型限制。
- `denominator`：经验型必须给 `n/k`；`scope_hash` 绑定分母版本，防止“没测到就改小 N”。
- `decision=go` 时所有 claim 不得停在 `asserted`，且 `response` 四字段齐全；`required=true` 时 `acceptance` 的 owner/limit/expiry/compensating 必填、expiry ≤ 366 天。

## 5. 常见错误

| 错误 | 后果 | 改法 |
|---|---|---|
| `coverage.total=0` 却在结论书写"覆盖 100%" | 无来源数字，评审退回 | 未测量写"未测量"；有清单才填分子/分母 |
| `decision_grade=S` 但 `lane_mode=solo` | 自评 S 无效 | 降 A，或补 I≥I2 非作者评审与 COI 披露 |
| `artifacts` 漏列文件或列了不存在的文件 | `check_case` 失败 | 用 `new_case.py` 生成，改文件后同步清单 |
| `options` 只有 2 项或没有 O0 | 选项门失败 | 至少 3 个机制不同选项，O0 必选 |
| `case_id` 与目录名不一致 | 校验失败 | 二者统一为 kebab-case |
| `type=business` 却填 `decision_grade=A` | 业务轨道不产出 S–C 等级 | 填 `null`，证据用 EB0–EB3（见 [business-constraints.md](business-constraints.md)） |
| 把 `updated_at` 当天填成未来日期 | 有效期/复审计算混乱 | 只填实际日期 `YYYY-MM-DD` |
| `light=true` 却填 `reversibility=type1` 或 `lean_proof=true` | 轻量契约自相矛盾 | light 固定 Type2；需要 Lean 就走完整契约 |
| `light=true` 却写 `claim_status=proved` 或 `decision_grade=S` | 轻量 case 无证明书/lanes/Lean，档位最高 A（理论最高档） | 有可复用定理/证据支撑可 A，否则 B |
| `decision` 与 `claim_status` 互相冒充（用 `go` 顶替 `proved`） | 三维度被合并，结论不可审 | 三维度分开写；档位只写 `decision_grade` |
| `adaptive.required=true` 但缺 `bypass_cost`/`response`/`acceptance` | 对抗控制被当证明，`go` 无依据 | 补 floor/slope/half_life、p90 三数、owner/限额/到期；否则改 `required=false` 或降“试点” |

## 6. 两条轨道的字段差异

| 字段 | 安全轨道 `type=security` | 业务轨道 `type=business` | schema 是否强制 |
|---|---|---|---|
| `claim_status` | 四值均可 | 通常只 `unknown` / `conditional` | 否（约定，评审检查） |
| `decision_grade` | S–C 或 null | `null` | 否（约定） |
| `lean_proof` | 模型内结论默认 `true` | 通常 `false` | 是（与 `lean/` 目录一致） |
| `coverage` | 清单 + 分子/分母 | 不看覆盖；`modeled=0,total=0` | 是（字段结构） |
| 证据等级 | E0–E3（[method.md](method.md)） | EB0–EB3（[business-constraints.md](business-constraints.md)） | 否（证据文件内） |
| 主产物 | `proof-certificate.md` 14 节 | business decision record（decision.md） | 是（文件清单一致） |

约定项由评审执行；`check_case` 校验结构、枚举与 `adaptive` 语义（成本三数、分母、认证状态、响应/接受字段），不判断业务/安全结论是否成立。`light=true` 的 case 只适用于安全轨道的 Type2 轻量路径；业务轨道不走 light（用 `type=business` 的 decision record）。

## 7. 索引

- Schema：[../assets/schemas/meta.schema.json](../assets/schemas/meta.schema.json)
- 校验器：[../scripts/check_case.py](../scripts/check_case.py)、[../scripts/check.sh](../scripts/check.sh)
- 模板：`assets/templates/case/meta.json`
- 门槛与退回：G0–G4 见 [review-checklist.md](review-checklist.md)
- 业务轨道：[business-constraints.md](business-constraints.md)
- 独立性与 lane_mode：[lanes.md](lanes.md)
