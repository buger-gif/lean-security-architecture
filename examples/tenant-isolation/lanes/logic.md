# V1 逻辑 lane：Lean 模型与排除性证明

> **结论先行**：V1 **通过（仅模型内）**。在 Lean Contract v1.1 模型中，PO-1 至 PO-4 全部由真实存在的定理支撑，`lake build` 与公理审计可复跑（E2）。该 lane 不证明真实系统：模型把租户视为抽象属性，不建模前缀语法、后端语义与读侧信道。

## 1. 结论与范围

- 判定对象：跨租户**写、删、读**的租户一致性判定，拒绝可观测性，模型非空性。
- 判定依据：`assets/lean/Contract.lean`（namespace `SecurityArch.Kit`，Contract v1.1）与 [lean/Proof.lean](../lean/Proof.lean)。
- 不判定：读返回内容、错误码、存在性、大小、时序、侧信道；后端实现；策略发布过程；身份系统伪造。

## 2. PO → 定理对照

| PO | 证明义务 | 定理 | 状态 |
|---|---|---|---|
| PO-1 | 策略良构 + 授权 ⇒ 迁移可执行（安全谓词不空转） | `wellformed_step_authorized` | 通过 |
| PO-2 | 模型 `Step` 与"裸迁移 ∧ 授权"等价（唯一安全谓词） | `step_iff_raw_authorized` | 通过 |
| PO-3 | 跨租户写不可达（含任意可达状态） | `cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 通过 |
| PO-4 | 读只发生在同租户（读隔离） | `read_only_same_tenant`、`cross_tenant_read_impossible` | 通过 |
| 辅助 | 删除对称、拒绝可观测、无权限/空策略拒绝 | `cross_tenant_delete_impossible`、`observes_other_tenant_denied`、`no_cap_no_write`、`empty_policy_denies_all` | 通过 |
| 非空性 | 模型存在可达迁移，且守卫必要 | `demo_step`、`demo_reachable_step`、`raw_unauthorized_possible`、`demo_cross_unauthorized`、`reference_contract` | 通过 |

## 3. 模型与边界

- `State` 由 `subjects`（主体：id、tenant、caps）、`objects`（对象：id、tenant、owner）、`data` 组成；`SameTenant s p r` 比较主体租户与对象租户的抽象属性。
- `Policy` 是"允许列表 + 禁止列表"；`decide` 语义为禁止优先、默认拒绝（`default_deny`、`forbid_overrides`）。
- 迁移 `Step` 定义为"裸迁移 `RawStep` **且** `Authorized`"；`Authorized` 是唯一安全谓词，`call` 永远不授权。
- `Reachable` 是 `Step` 的归纳闭包；读操作无状态（stutter），写/删/grant 有框条件。
- **边界**：模型不包含前缀字符串、不包含后端、不包含内容与错误码；租户身份如何取得、映射如何配置，均为假设 A-COMPLETE-MEDIATION、A-PREFIX-MAP-CONTROLLED、A-IDENTITY-TENANT-TRUSTED 的内容（[assumptions.md](../assumptions.md)）。

## 4. 非空性

模型不是空模型：`demoState` 下存在 `demo_step`（同租户写成功）与 `demo_reachable_step`（存在可达迁移）；同时 `raw_unauthorized_possible` 表明"无授权裸迁移"在模型里可构造，因此 `Authorized` 守卫是必要的，不是装饰。PO-1/PO-2 因此排除了"策略永远拒绝所以安全"的平凡解。

## 5. 模型—系统对应（refinement 意图）

| 模型元素 | 系统对应物 | 假设 |
|---|---|---|
| `SameTenant` | PEP 上"主体租户 vs 对象前缀租户"的一致性判定 | A-COMPLETE-MEDIATION（完全中介）、A-PREFIX-MAP-CONTROLLED 映射唯一 |
| `Policy` | 动作允许列表 + 禁止项 | A-PREFIX-MAP-CONTROLLED 配置受控 |
| `Principal.tenant` | 身份令牌/服务注册中的租户声明 | A-IDENTITY-TENANT-TRUSTED 身份可信 |
| `Object.tenant` | 对象键前缀解析出的租户 | A-PREFIX-MAP-CONTROLLED 映射唯一 |

对应关系是**意图级**的，不是代码级精化证明；真实实现与模型的差距由假设账本与残余风险承担。

## 6. 反例入口

V2 的 4 条模型内反例尝试全部被守卫拒绝，1 条模型外路径（映射漂移）转入残余风险 RR-2。详见 [attack.md](attack.md)。本 lane 不声称"未发现反例"等于"无风险"。

## 7. 复算命令与结果

```bash
cd examples/tenant-isolation/lean && lake build
```

结果（2026-12-04）：**exit 0**，内核检查通过；`Proof.lean` 中每条引用定理均 `#print axioms`，输出只含白名单公理或"不依赖公理"。公理审计与证明入口核对见 [proof-certificate.md](../proof-certificate.md) §8.6–8.7；契约接口清单可用 `#check` 复核。

复跑前置：Lean 工具链固定为 `leanprover/lean4:v4.36.0`（[lean/lean-toolchain](../lean/lean-toolchain)），`lake build` 不访问网络。
