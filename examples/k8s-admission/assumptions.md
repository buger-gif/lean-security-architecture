# k8s-admission · 假设账本（Assumption Ledger）

## 0. 使用说明

- 不在 Lean 中证明的内容，一律进本账本；没有登记的“隐含假设”视为缺陷。
- 依赖等级：`关键` = 结论直接依赖，缺失即不成立；`一般` = 弱依赖，影响成本或残余风险。依赖等级与证据等级独立评定。
- 证据门槛：`关键假设`——S 档要求 ≥E2 且至少一项由 I≥I2 独立验证；A 档要求 ≥E1（E0 关键假设必须进 `deficit`，`claim_status` 降为 `conditional`）；`一般假设` ≥E1。
- 证据等级：`E0` 无证据 / `E1` 单点观察 / `E2` 可复现测试或构建 / `E3` 独立复现或形式化。
- 独立性：`独立` = Owner 之外的复现；`自证` = 同一作者自评。自证不得用于 S 档关键假设的独立复现；A 档不设独立评审门槛，自证允许但须如实披露 I1/I0 与 COI。
- 本 case 无 `lean/` 证明入口；资产库模型见 `assets/lean/Scenarios/K8sAdmission.lean`，其定理只覆盖 6 条 modeled 向量，**不绑定**本集群配置、不覆盖 12 条 unmodeled 向量。
- 本文件对应结论为 **A 档（理论最高档，未实机验证）**；关键假设 H-2/H-5/H-6 仅 E0，已按规则进 `deficit` 且 `claim_status=conditional`；S 档门槛（关键假设 ≥E2 且至少一项 I≥I2、非作者评审 I≥I2）未满足，见 `proof-certificate.md` §13.1。

## 1. 账本

| ID | 假设 | 影响 PO | 依赖等级 | 证据等级 | 独立性 | 验证方式 | Owner | 失效后果 | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| H-1（`A-ADMISSION-ENFORCED`） | 所有 Pod 创建/更新路径都经过 kube-apiserver 准入链；不存在 kubelet 静态 Pod、启动参数关闭、聚合层或直接 etcd 写入等绕过路径 | PO-1, PO-3 | 关键 | E1 | 自证 | 审计 apiserver 启动参数与准入插件链（`--enable-admission-plugins`）、静态 Pod 目录巡检、`kubectl get --raw` 抽查等价物；结果未采集，E0→E1 待补 | platform-security | PO-1 不再成立；6/18 的“被阻止”结论失效，触发 kill criteria，回到 O0 | 2027-03-31 |
| H-2 | 准入失败语义为 fail-closed：webhook/VAP 不可用时请求被拒绝（`failurePolicy=Fail`），且策略对象由 GitOps 锁定 | PO-4 | 关键 | E0 | 自证 | 读取策略对象与 webhook 配置并核对 `failurePolicy`；断网演练验证请求被拒；未执行 | platform-security | 可产生逃逸 Pod 且无审计阻断，PO-4 失效；fail-open 被证实时相关主张 `refuted`，决策进入 C 档（被排除） | 2026-12-18 |
| H-3 | 资产库模型的 6 个布尔字段与本清单 6 条 modeled 向量一一映射（`EscapeVector.privileged` 等），且清单版本冻结在 v0.1.0 | PO-1 | 关键 | E2 | 自证 | `assets/vectors/k8s-escape.yaml` 的 `modeled_by` 与 `assets/lean/Scenarios/K8sAdmission.lean` 的定义对照；`coverage.py` 可复跑 | platform-security | 映射错位，PO-1 与 §9 覆盖声明同时失效 | 2027-03-31 |
| H-4 | 向量清单版本与 SHA-256 锁定：`v0.1.0` / `b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4` | PO-5 | 关键 | E2 | 独立 | `python3 scripts/coverage.py --case examples/k8s-admission` 打印哈希并与证据链比对 | platform-security | 覆盖数字与哈希不再对应，需按证书 §14 复审 | 2027-03-31 |
| H-5 | 12 条 unmodeled 向量的承担控制存在且 Owner 接受：运行时检测（sre-runtime）、NetworkPolicy（network-security）、镜像签名（supply-chain）、SA 令牌（identity-security）、节点基线（sre-runtime）、审计（platform-security） | PO-2 | 关键 | E0 | 自证 | 逐条采集配置与测试证据；当前仅设计登记，未采集，故 E0（已进 deficit ②） | sre-runtime | PO-2 部分失效；12 条无兜底，`claim_status` 降 `unknown`，决策降为 B 档（unavailable），不得升 S | 2027-03-31 |
| H-6 | 例外台账在上线前建立：每条例外含 Owner、到期日（≤90 天）、补偿控制、双签人与审计链接 | PO-3 | 关键 | E0 | 自证 | 台账登记表与首轮审批样例；未建立，故 E0（已进 deficit ①） | platform-security | HC1 不满足，不得上线；`decision` 打回 pilot | 2026-12-18 |
| H-7 | 策略对象与例外变更只经 GitOps 受保护分支，人工 `kubectl edit` 会被配置漂移检测告警并回滚 | PO-3 | 一般 | E0 | 自证 | 漂移检测规则与告警演练；未执行（低于一般假设 ≥E1 门槛） | sre-runtime | 例外可被静默扩大，残余风险 RR-3 升级 | 2027-03-31 |
| H-8 | 本 case 结论仅作“清单口径 + 模型边界”内的参考，不把资产库定理当作本集群的证明，也不用作 S 档依据 | PO-1, PO-5 | 关键 | E2 | 自证 | 证书 §6 / §8.7 与 `lanes/logic.md` 的措辞一致性检查 | security-architecture-review | 若被误用为“已证明安全”，属于结论越级，必须撤回表述 | 2027-06-30 |

> 行数按需增删；`影响 PO` 必须能在 `proof-certificate.md` §8 的 PO 表中找到对应编号；H-1 即威胁模型中的 `A-ADMISSION-ENFORCED`。
>
> 依赖等级判定说明：H-1/H-2/H-5/H-6 原账本已标注“关键假设”，迁移后保持 `关键`；H-3/H-4/H-8 在原账本中即已满足关键假设的证据门槛（结论直接依赖且 ≥E2），迁移后同为 `关键`；H-7 为弱依赖，迁移后为 `一般`。假设 ID 一律不变，`A-ADMISSION-ENFORCED` 只是 ID，不是等级。

## 2. 证据明细

### H-1

- 证据方式：`kubectl -n kube-system get pods -o wide` 抽查静态 Pod；读取 apiserver 准入插件配置与启动参数；抽样审计事件确认创建路径都经过准入。命令与输出尚未采集（E0），采集后写入 `lanes/evidence.md` E-4。
- 采集时间：待定（目标 2026-12-18 前）
- 采集人角色：platform-security
- 原始证据位置：`lanes/evidence.md`
- 反证条件：发现任一生产 Pod 创建路径绕过准入链且持续存在，即判定 H-1 失效。

### H-2

- 证据方式：读取 ValidatingAdmissionPolicyBinding 与 webhook 配置的 `failurePolicy`；在 staging 注入故障验证请求被拒。
- 反证条件：控制面故障时仍有 Pod 成功创建，或存在 `failurePolicy=Ignore` 的等价配置。
- 说明：该假设仅 E0，已进 `deficit`，`claim_status` 因之保持 `conditional`；S 档要求证据 ≥E2，采集后见 `lanes/evidence.md` E-8 至 E-12。

### H-3 / H-4

- 证据方式：`python3 scripts/coverage.py --case examples/k8s-admission` 输出 6/18、版本、SHA-256；对照 `modeled_by` 与 Lean 定义。
- 反证条件：清单版本/哈希变化；`modeled_by` 指向不存在的定义。

### H-5

- 证据方式：逐条采集 12 条承担控制的配置与测试记录（E0/E1 → E2），登记为 E-8 至 E-12，并由 I≥I2 复核复跑。
- 反证条件：某条 unmodeled 向量既无强制阻断也无运行期检测，或 Owner 拒绝承担。

## 3. 失效与复审

| 假设 | 失效触发条件 | 发现方式 | 处置动作 |
|---|---|---|---|
| H-1 | 发现绕过准入链的生产路径 | 审计/巡检/渗透测试 | `claim_status` 降 unknown，决策降为 B 档，暂停上线、重新建模 |
| H-2 | 存在 fail-open 配置或故障演练失败 | 配置审计 + 故障演练 | 相关主张 `refuted` → decision_grade 降为 C（被排除），先修配置再评估 |
| H-3 / H-4 | 清单版本或映射变化 | `coverage.py` 输出变化 | 覆盖声明失效，按 §14 复审 |
| H-5 | 承担控制缺失或 Owner 未接受 | 证据采集 | `claim_status` 降 unknown；12 条进 out_of_scope 但无承担层，不得上线 |
| H-6 | 台账未建立或过期例外未清理 | 台账巡检 | 不得上线，`decision` 打回 pilot |
| H-7 | 出现漂移未被检测 | 漂移告警演练 | 残余风险升级，补检测（H-7 为一般假设，未达门槛已计入 RR-3） |
| H-8 | 结论被越级表述 | 评审/复核 | 撤回表述并修正 meta 与 decision |

## 4. 与结论的对应关系

- 关键假设 H-3/H-4/H-8 已达 E2；关键假设 H-1 为 E1（满足 A 档 ≥E1 门槛）；关键假设 H-2/H-5/H-6 仅 E0，已按规则进 `deficit` 且 `claim_status=conditional`（A 档成立条件）。
- 一般假设 H-7 仅 E0，低于“一般假设 ≥E1”门槛，计入残余风险 RR-3，不支撑结论。
- 若 H-1 失效：`claim_status` 由 `conditional` 降为 `unknown`，决策降为 B 档，并更新 `proof-certificate.md` §13；若 H-2 被证实 fail-open：相关主张 `refuted`，决策进入 C 档（被排除），`decision=no-go`。
- 若 H-5/H-6 在 2026-12-18 前未补齐：`decision` 由 `go-with-controls` 打回 `pilot`。
- 更正本账本后必须同步：`meta.json`（claim_status / decision_grade / deficit）、`proof-certificate.md` §7 与 §13、`decision.md`。
