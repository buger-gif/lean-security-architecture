# k8s-admission · V3 证据线（Evidence Lane）

证据采用“假设账本式”组织：每条证据标明支撑哪条假设/PO、等级（E0–E3）、可复现方式与反证条件。**本 case 当前没有 E2 级集群侧证据**，这是结论停在理论档（理论最高档，未实机验证）与 `conditional` 的主要理由。

## 1. 证据清单

| ID | 支撑的假设/PO | 证据内容 | 等级 | 采集方式（可复现） | 采集时间 | 存放位置 |
|---|---|---|---|---|---|---|
| E-1 | H-3 / H-4 / PO-5 | 向量清单 v0.1.0 与 SHA-256 固定资产 | E2 | `python3 scripts/coverage.py --case examples/k8s-admission` 打印 6/18、版本与哈希 | 2026-12-04 | 本文件 §2 E-1 |
| E-2 | H-3 / H-4 / PO-5 | `coverage.py --check` 输出与本 case 覆盖率匹配 | E2 | `python3 scripts/coverage.py --check`（exit 0） | 2026-12-04 | 本文件 §2 E-2 |
| E-3 | PO-1 参考 | 资产库模型 `assets/lean/Scenarios/K8sAdmission.lean` 存在且包含 6 条 modeled 的构造子与 7 条定理 | E1（资产库 L1，不绑定本集群） | 仓库内文件审阅；资产库自身构建命令见 `assets/lean/README.md`，**不是本 case 证明** | 2026-12-04 | 资产库路径 |
| E-4 | H-1 / H-2 / PO-1 / PO-4 | 准入链覆盖与 fail-closed 配置审计：apiserver 准入插件、VAP binding、`failurePolicy`、静态 Pod 目录巡检 | E0（未采集） | 计划：读取配置 + 抽样审计事件 + staging 故障演练 | 待定（2026-12-18 前） | 计划落 `lanes/evidence.md` §2 E-4 |
| E-5 | H-6 / PO-3 | 例外台账登记表与首轮双签审批样例 | E0（未建立） | 计划：台账模板 + 首批条目 + 到期策略 | 待定（2026-12-18 前） | 计划落 `lanes/governance.md` §5 |
| E-6 | H-5 / PO-2 | 12 条 unmodeled 承担控制现状盘点（配置/扫描/检测规则是否存在） | E0（未采集） | 计划：逐条检查配置与检测规则，记录命令 | 待定（2027-03-31 前） | 计划落 E-8 至 E-12 |
| E-7 | H-8 / 结论表述 | 独立复核记录（非作者）与四方一致核对 | E0（未完成，当前为自证） | 计划：`review.md` 由 security-architecture-review 签署 | 待定（2027-06-30 前） | `review.md`、`lanes/governance.md` §5 |

> 等级：E0 无证据 / E1 单点观察 / E2 可复现测试或构建 / E3 独立复现或形式化。E-4 至 E-7 在关闭 deficit 前不得被引用为“已满足”。

## 2. 每条证据的复现步骤

### E-1 / E-2

```bash
# 在仓库根执行
python3 scripts/coverage.py --case examples/k8s-admission
python3 scripts/coverage.py --check
```

- 期望输出：`coverage: 6/18 (33.3%)`、`vectors: assets/vectors/k8s-escape.yaml (version 0.1.0)`、`vectors_sha256: b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4`；`--check` 输出 `OK: examples/k8s-admission coverage 6/18 matches vectors` 且 exit 0。
- 实际输出摘要：已复跑一致（见 `review.md` §5）；`--case` 与 `--check` 的退出码均为 0。
- 若结果与期望不符：停止引用覆盖数字，按证书 §14 复审；哈希不符说明清单被改动。

### E-3

- 采集方式：审阅 `assets/lean/Scenarios/K8sAdmission.lean`，确认 `EscapeVector` 6 个构造子与 `Pod` 6 个布尔字段；确认 7 条定理名。
- 反证条件：模块被删除、构造子改名、或定理被移除；资产库 `lake build` 失败。
- 边界：该证据只说明“资产库模型存在”，不说明本集群策略生效。

### E-4（计划）

- 采集方式：`kubectl -n kube-system get pods -o wide` 抽查静态 Pod；读取 apiserver 准入插件配置；核对 VAP binding 与 webhook 的 `failurePolicy`；staging 注入 6 条 modeled 请求验证全部被拒。
- 反证条件：存在绕过路径；6 条中有任一条请求成功创建。

### E-5 / E-6 / E-7（计划）

- E-5：台账须含 Owner、到期日（≤90 天）、补偿控制、双签人；反证条件为到期未关闭条目 >0。
- E-6：逐条采集 12 条承担控制（E-8 至 E-12），至少 E1，关键项目标 E2。
- E-7：非作者复核并签署；反证条件为复核人同时参与方案设计且未声明 COI。

## 3. 证据与结论的映射

| 结论要素 | 需要的证据等级 | 现有证据 | 是否足够 |
|---|---|---|---|
| 覆盖 6/18 可复跑 | E2 | E-1、E-2（E2） | 是 |
| PO-1 模型内主张（仅清单口径） | 资产库 L1 参考 | E-3（L1 参考） | 部分：可作背景，不构成本集群证明 |
| H-1 准入链不可绕过 | 关键假设：实现级验证需 ≥E2 且至少一项 I≥I2（H-1 现 E1，达理论档门槛、未达实现级验证门槛） | E-4（E0） | 否 → deficit，`claim_status` 不得 proved |
| H-2 fail-closed | 关键假设：实现级验证需 ≥E2 且至少一项 I≥I2（H-2 现 E0，已进 deficit） | E-4（E0） | 否 → PO-4 open，转 deficit |
| H-5 12 条承担控制 | 关键假设：实现级验证需 ≥E2 且至少一项 I≥I2（H-5 现 E0，已进 deficit） | E-6（E0） | 否 → 保持 out_of_scope + deficit |
| H-6 例外台账 | 关键假设：实现级验证需 ≥E2 且至少一项 I≥I2（H-6 现 E0，已进 deficit） | E-5（E0） | 否 → HC1 未满足 |
|理论档决策 | 关键假设 ≥E1 + 理论缺口登记 + 净收益为正 | 模型级检查（资产库定理）+ 覆盖/假设/前置条件登记 | 是 →理论档成立（未满足项均为实现级验证：E2+I≥I2、覆盖 100%、非作者评审、实现级验证） |

## 4. 缺口（deficit，与 meta.json 同步）

| 缺口 | Owner | 截止 | 补齐证据 |
|---|---|---|---|
| 例外台账未建立（H-6/P1/HC1） | platform-security | 2026-12-18 | E-5：台账模板 + 首批双签条目 + 到期清理规则；同步证书 §2 P1 |
| 12 条承担控制仅 E0/E1（H-5/PO-2） | sre-runtime | 2027-03-31 | E-8 至 E-12：逐条可复跑命令与输出；证书 §11 等级更新 |
| 无 I≥I2 非作者评审（H-8/S6 独立性） | security-architecture-review | 2027-06-30 | E-7：非作者签署 + COI 声明 + 四方一致记录 |

## 5. 证据卫生

- [x] 无本地绝对路径（证据内路径均为相对路径）
- [x] 无真实凭据、令牌、内网地址、组织信息（示例主机名统一用 `example.com`）
- [x] 无个人信息（姓名、邮箱、工号）
- [x] 截图/日志已脱敏，且保留原始采集命令
- [x] 过期证据已标注失效日期（E-4 至 E-7 全部标注“未采集/未建立”）

## 6. 完成标志

- [x] 每条证据有等级与可复现方式
- [x] 缺口已同步到 meta 与证书（`meta.json.deficit` 三条）
- [x] 证据卫生检查通过
- [ ] E-4 至 E-7 采集完成（未完成 → 关键假设不得升实现级验证所需 E2、结论不得声称实现级验证通过）
