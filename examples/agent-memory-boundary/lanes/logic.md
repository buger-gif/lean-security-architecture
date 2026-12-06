# Lane：逻辑与定理（logic）

## 1 模型

`lean/Contract.lean` 建模记忆库最小语义：条目带 `owner`（租户）、`source`（user/external/system）、
`level`（scratch/longTerm）、`deleted` 标记；库带 `tombstones`。关键执行点：
`recallFrom`（owner + 墓碑 + 长期层过滤）、`purge`/`delete`（写墓碑 + 标记 deleted）、
`write`（先查墓碑、再查来源策略）。

## 2 定理与证明义务

| PO | 定理 | 说明 |
| --- | --- | --- |
| PO-01 召回隔离 | `recall_mem_visible`、`no_cross_owner`、`witness_own_recall`、`owner_filter_necessary`、`scratch_not_recalled` | 成员必满足可见性；跨租户不可见；本租户长期层可见（非空虚）；去掉 owner 过滤会泄漏（反例）；草稿层不可进入长期召回 |
| PO-02 删除终态 | `deleted_not_recalled`、`write_rejected_after_delete`、`tombstone_monotone`、`tombstone_necessity` | 删除后不可召回；删除后写入被拒；墓碑只增；不做墓碑则删除被复活（反例） |
| PO-03 写入来源 | `untrusted_not_promoted`、`user_item_promoted` | 外部来源不能写长期层；用户来源可写（非空虚） |
| PO-04 不误伤 | `others_survive_delete` | 删除一个 id 不影响同库其他 id |

12 条定理全部 `#print axioms` 审计通过，公理依赖仅 `propext` / `Classical.choice` / `Quot.sound`；
无 `sorry` / `axiom` / `constant` / `unsafe`。（`lake build` 与 `gen_axiom_audit.py --check` 结果见 review.md）

## 3 模型边界（模型内 ≠ 实现）

- 模型是**终态函数**：只回答「传播完成后是否可见」，不建模删除传播时延、缓存 TTL、索引重建窗口；
- 模型假定三路副本共用同一墓碑过滤点（A-02），不证明实现确实只有一个执行点（PO-05 未完成）；
- 外部来源标签（`source`）的可信度是前提 A-01/P3，模型不校验摘要器是否保留标签；
- 模型不覆盖近似召回（M5）、备份/导出（M6）、影子记忆（M7）、多模态（M8）、第三方同步（M9）；
- 模型不建模草稿层→长期层的审批流实现（UI 默认策略、摘要器是否保留来源标签），只建模 `writable`/`write`
  的来源门禁；该实现前提由 P3 与投毒抽检（6 次 0 绕过，上限 39%）承接，不声明为已证。

## 4 反例与强度

- `owner_filter_necessary`：去掉 owner 过滤后构造出他租户条目进入召回集 → I1 非平凡；
- `tombstone_necessity`：写入不查墓碑时，删除后同 id 写入会复活条目 → I2 写入侧非平凡；
- 强度等级：L2（模型级 + 机器检查），不宣称 L3（形式-实现等价）。升 S 档需补实现绑定与独立复测。
