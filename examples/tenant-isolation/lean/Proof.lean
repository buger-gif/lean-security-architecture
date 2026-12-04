/-
  tenant-isolation 的 V1 证明入口（R1）。
  模型：assets/lean/Contract.lean 中的 `SecurityArch.Kit`（Contract v1.1）。

  评审者只读本文件即可看到该设计的全部推导入口：
  PO → 定理对照表在前，随后逐条 `#check` 与 `#print axioms`。
  定理只来自 Contract.lean（本文件不新增任何公理、不引入 sorry）。

  PO-1 可执行性/安全谓词充分性：wellformed_step_authorized
  PO-2 模型与安全契约等价：      step_iff_raw_authorized
  PO-3 跨租户写不可达：          cross_tenant_write_impossible
                                 reachable_no_cross_tenant_write
  PO-4 读隔离：                  read_only_same_tenant
                                 cross_tenant_read_impossible
  辅助：删除对称/拒绝可观测/无能力拒绝/空策略拒绝：
                                 cross_tenant_delete_impossible
                                 observes_other_tenant_denied
                                 no_cap_no_write
                                 empty_policy_denies_all
  非空性：                       demo_step
                                 demo_reachable_step
                                 raw_unauthorized_possible
                                 demo_cross_unauthorized
  架构契约汇总：                 reference_contract
-/
import Contract

namespace SecurityArch.Kit

/-! ## PO-1：策略良构 + 授权 ⇒ 迁移可执行 -/

#check wellformed_step_authorized
#print axioms wellformed_step_authorized

/-! ## PO-2：`Step` 与"裸迁移 ∧ 授权"等价 -/

#check step_iff_raw_authorized
#print axioms step_iff_raw_authorized

/-! ## PO-3：跨租户写不可达（单步与任意可达状态） -/

#check cross_tenant_write_impossible
#print axioms cross_tenant_write_impossible
#check reachable_no_cross_tenant_write
#print axioms reachable_no_cross_tenant_write

/-! ## PO-4：读隔离 -/

#check read_only_same_tenant
#print axioms read_only_same_tenant
#check cross_tenant_read_impossible
#print axioms cross_tenant_read_impossible

/-! ## 辅助义务：删除对称、拒绝可观测、无能力拒绝、空策略拒绝 -/

#check cross_tenant_delete_impossible
#print axioms cross_tenant_delete_impossible
#check observes_other_tenant_denied
#print axioms observes_other_tenant_denied
#check no_cap_no_write
#print axioms no_cap_no_write
#check empty_policy_denies_all
#print axioms empty_policy_denies_all

/-! ## 非空性：模型存在可达迁移，且守卫必要 -/

#check demo_step
#print axioms demo_step
#check demo_reachable_step
#print axioms demo_reachable_step
#check raw_unauthorized_possible
#print axioms raw_unauthorized_possible
#check demo_cross_unauthorized
#print axioms demo_cross_unauthorized

/-! ## 架构契约汇总（五类不变量 + 非空性 + 守卫必要性） -/

#check reference_contract
#print axioms reference_contract

/-! ## 非空性 witness 的入口复核

`demoState` 是规范给出的同租户样例；下面的定义与事实直接引用模型中的
`demoState`、`demo_write_changes_observation`，用于确认本入口确实在检查
"同租户写入会改变本租户观察"，而不是在空模型上做断言。 -/

#check demoState
#check demoCrossState

example : Observes "t1" demoState "doc" = .value "v0" := by decide

example : ¬ LowEq "t1" (setData demoState "doc" (some "v1")) demoState :=
  demo_write_changes_observation

end SecurityArch.Kit