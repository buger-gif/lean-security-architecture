# 选项卡 O1：最小闭环（既有网关 PEP + 前缀↔租户绑定校验）

> **结论先行**：**选择该选项**。在既有对象网关 PEP 上增加"前缀↔租户"一致性判定（`SameTenant`），复用受控映射配置与现有审计；模型内隔离主张可机器检查，改动面与回退成本可控。代价是隔离强度低于 O2，且结论口径为理论档（理论最高档，未实机验证；E2 证据与覆盖测量补齐后才能声称实现级验证通过）。

## 1. 机制

- 请求进入网关 PEP 时，从受信身份声明取**主体租户**，从对象键前缀经**受控映射配置**取**对象租户**，执行 `SameTenant` 判定；不满足则拒绝并写审计事件。
- 读/写/删除三类动作都经过同一判定点；策略允许列表（`Policy`）决定"是否允许该动作"，两者同时成立才放行（模型中的 `Step` 即"裸迁移 + `Authorized`"）。
- 映射配置版本化发布，变更双人复核；网关不新增直连后端的旁路。

## 2. 安全收益（模型内可检查）

PO-1 至 PO-4 均有定理支撑：`wellformed_step_authorized`（策略良构 + 授权可执行）、`step_iff_raw_authorized`（唯一安全谓词）、`cross_tenant_write_impossible` 与 `reachable_no_cross_tenant_write`（跨租户写不可达）、`read_only_same_tenant` 与 `cross_tenant_read_impossible`（读隔离）、`cross_tenant_delete_impossible`（删除对称）、`observes_other_tenant_denied`（拒绝可观测）、`no_cap_no_write` / `empty_policy_denies_all`（无权限/空策略拒绝）。

## 3. 成本（E0 估算）

| 成本项 | 量级 | 说明 |
|---|---|---|
| 网关校验逻辑 | 中 | 单点改动，复用既有鉴权/解析链路 |
| 映射配置与发布 | 中 | 需要唯一性、回收、双人复核规则 |
| 审计与告警 | 低到中 | 复用日志管道，新增跨租户拒绝告警 |
| 验证 | 中 | 模型复算 + 入口核验（E2 待采） |

## 4. 前置条件

A-COMPLETE-MEDIATION（PEP 是唯一入口）、A-PREFIX-MAP-CONTROLLED（映射唯一受控）、A-IDENTITY-TENANT-TRUSTED（租户身份来自受信来源）、B-POLICY-FREEZE（验证期策略冻结）；B-BACKEND-ISOLATION（后端隔离）为模型外条件（不决定 claim_status，但影响残余风险）。详见 [assumptions.md](../../assumptions.md)。

## 5. 证据

- 模型内：E-1（`lake build` + `#print axioms` 可复跑，E2）。
- 模型外：E-2 设计评审单点观察（E1）；E-3 运行时日志抽样（pending）；E-4 后端隔离（E0）。
- 覆盖：未测量（0/0，null），不得渲染百分比；补证动作见 [meta.json](../../meta.json) deficit。

## 6. 残余风险

RR-1 后端隔离未模型化；RR-2 映射漂移；RR-3 读内容/错误码/时序/侧信道；RR-4 PEP 性能与单点；RR-5 公开证据不能替代目标环境证据。均登记 owner 与触发条件（见证明书 §12）。

## 7. 结论

**采用（go-with-controls）**。以 O1 推进，同时用补偿控制（拒绝告警、配置双人复核、日审）兜底；若 S1 权重上调至 0.35、出现后端越权事件，或 O1 试点达标，则重开 O1/O2 对比。
