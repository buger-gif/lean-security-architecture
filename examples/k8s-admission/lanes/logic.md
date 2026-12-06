# k8s-admission · V1 逻辑线（Logic Lane）

**V1 结论：inconclusive（本 case 无 Lean 证明，不含 `lean/`）**。本 case 是纯文档 case：`meta.lean_proof=false`，18 个契约文件不含 Lean 工程。逻辑线的职责是解释“模型能提供什么、不能提供什么”，而不是把资产库模型冒充成本集群的证明。

## 1. 职责与顺序

1. 从 `threat-model.md` §5 取 6 条 modeled 向量，确认与资产库模型 `assets/lean/Scenarios/K8sAdmission.lean` 的定义一一对应。
2. 在 `proof-certificate.md` §8 写 PO 表：模型内命题以资产库定理为参考，模型外命题明确写“未证明 / 由承担控制负责”。
3. 不新建、也不复制语义不同的模型；本 case 不写 `lean/Proof.lean`。
4. 记录可复跑命令（`coverage.py`），结果回填证书 §9；不把“资产库 `lake build` 通过”写成本 case 的证明。
5. 对每条命题做充分性 / 覆盖性 / 可实现性 / 无害性 / 非空虚五项检查，结论写“inconclusive”或“模型外”。

## 2. PO 表（本文件先记草稿，定稿进证书 §8）

| PO | 义务（必须可判定） | 输入/假设 | 对应定理（资产库，非本 case 入口） | 状态 |
|---|---|---|---|---|
| PO-1 | 在“清单口径 + 模型边界”内，strict 准入拒绝 6 条 modeled 向量对应的 Pod 配置 | 6 个布尔字段的抽象、H-3 映射假设 | `SecurityArch.Scenarios.K8sAdmission.strict_blocks_all_modeled_vectors`、`strict_no_escape` | 模型内已证（资产库），本 case 不重复证明 |
| PO-2 | 12 条 unmodeled 向量逐条有承担控制、Owner、到期复审 | H-5 | 无（模型外） | open：承担控制仅登记，证据 E0/E1 |
| PO-3 | 例外台账封闭：无到期未关闭条目即可上线 | H-6, H-7 | 无（模型外） | open：台账未建立 |
| PO-4 | 失败语义 fail-closed，控制面故障时不放行逃逸 Pod | H-2 | 无（性质不在模型内） | open：待配置审计与故障演练 |
| PO-5 | 覆盖声明可复跑：6/18 与清单版本/哈希一致 | H-3, H-4 | 无（工具测量） | proved（`coverage.py` 可复跑） |

## 3. 模型与边界

- 模型文件（资产库）：`assets/lean/Scenarios/K8sAdmission.lean`，命名空间 `SecurityArch.Scenarios.K8sAdmission`；本 case 未包含该文件的副本。
- 状态定义：`Pod` 结构体 6 个 `Bool`（`privileged`、`hostIPC`、`hostPID`、`hostNetwork`、`hostPathRoot`、`runAsRoot`）；`EscapeVector` 6 个构造子；策略 `Policy.strict | Policy.lax`，`Admits` 为判定谓词。
- 转移关系：本模型没有多步状态机，只有“准 admit / 拒绝”的静态谓词；`strict` 要求 6 个布尔全 false，`lax` 全放行。
- 资产库可引用定理（真实存在，共 7 条）：`strict_no_escape`、`strict_not_enabled`、`strict_blocks_all_modeled_vectors`、`strict_witness`、`lax_admits_escape`、`policies_distinguishable`、`strict_lax_disjoint`。它们只针对 6 条 modeled 向量，不覆盖 12 条 unmodeled，也不绑定本集群策略配置与真实字段映射。
- **明确不建模**：读取返回内容、错误码信息量、时序与侧信道、资源耗尽与 DoS、组织流程与人员行为、运行期逃逸、镜像供应链、内核 CVE、13 条以外的攻击面。
- 模型粒度理由：6 个布尔字段恰好是准入层可判定的“声明式可逃逸配置”，把其余字段抽象掉不改变“这 6 条被拒绝”的结论，但会**扩大**未证明范围，因此必须同时声明 12 条 out_of_scope。
- 与真实系统的映射假设：`Pod.*` 布尔字段对应真实 securityContext / Pod spec 字段（`privileged`、`hostIPC`、`hostPID`、`hostNetwork`、`hostPath` 挂载源、`runAsUser=0`/`runAsNonRoot=false`）；登记为 H-3。

## 4. 命令与结果（逐条记录，不写“已跑通”）

```bash
# 在仓库根执行；本 case 无 lean/ 目录，故不运行 lake build 作为本 case 证据
python3 scripts/coverage.py --case examples/k8s-admission
python3 scripts/coverage.py --check
```

- 结果：`--case` 输出 `coverage: 6/18 (33.3%)`、`vectors: assets/vectors/k8s-escape.yaml (version 0.1.0)`、`vectors_sha256: b9ed6e51ff06a90e885042f0f1b5569d242fe7399a86252702f3d29b85602ab4`；`--check` 输出 `OK: examples/k8s-admission coverage 6/18 matches vectors`（exit 0）。以上为设计期记录，交付时已在验收中复跑（见 `review.md` §5）。
- 公理审计：**本 case 无 Lean 证明，不产生公理审计**；资产库侧的白名单为 `propext`、`Classical.choice`、`Quot.sound`，其 `lake build`/`#print axioms` 属资产库自身证据，不计入本 case。
- `sorry` 扫描：本 case 无 `.lean` 文件，无需扫描；不得以“无 sorry”暗示本 case 有机器检查。

## 5. 非空虚性检查

- 模型内：资产库有 `strict_witness`（存在被 strict 接纳的 Pod）与 `lax_admits_escape`（lax 确实放行可逃逸 Pod），说明谓词非空虚；这是**资产库模型**的性质，不是本集群实测。
- 本集群侧：非空虚性体现为 staging 注入测试——6 条 modeled 向量请求应被拒、合法 Pod 应被接纳。当前未执行（E0），列入 P6 与 E-4；未执行前不得声称“策略有效”。
- 结论：模型内非空虚（参考）；本 case 论证仍为 inconclusive。

## 6. 交给 V2/V3 的东西

- 给 V2：可攻击的边界与假设清单 = H-1 准入链覆盖、H-2 fail-closed、H-6/H-7 台账与 GitOps 锁定、组合字段绕过（capabilities + setuid 镜像）、命名空间标签豁免、kubelet 静态 Pod。
- 给 V3：需要收集的证据项 = E-4 到 E-7（准入链审计、fail-closed 配置、台账、承担控制现状）；目标至少 E1，关键假设 H-1/H-2 需 E2 才能支撑理论档（当前达不到）。
- 给 V5：需要登记的残余风险 = RR-1（准入链绕过）、RR-2（12 条承担控制证据不足）、RR-3（台账腐化）、RR-4（误拒可用性）。

## 7. 完成标志

- [x] PO 表全部有状态（模型内 / open / proved）
- [x] 命令与结果已记录（coverage 两条）
- [x] 五项检查完成并回填证书（结论 inconclusive）
- [x] 未复制模型、未新增公理；已明确本 case 无 Lean 证明入口
