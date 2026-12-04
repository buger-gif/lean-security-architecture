# V2 攻击 lane：反例尝试与守卫检查

> **结论先行**：**未发现模型内反例**：4 条反例尝试（伪造跨租户声明、跨租户读、无权限写、跨租户删除）全部被模型守卫拒绝；1 条模型外路径（前缀映射漂移）无法在模型中表达，转入残余风险 **RR-2**。本 lane 不声称真实系统无风险：模型外通道与后端实现不在证明范围内。

## 1. 攻击目标

在模型中构造一条 `Reachable` 路径，使跨租户写、删或读成功（即绕过 `SameTenant` 或 `Authorized`）。判定标准：能否给出 `Step` 链，而不是"能否发请求"。

## 2. 反例尝试

| ID | 尝试（模型输入） | 使用的守卫 / 定理 | 模型内结果 | 真实系统结论与前提 |
|---|---|---|---|---|
| EX-1 | 主体租户 A，写对象键解析为租户 B | `SameTenant` 拒绝；`cross_tenant_write_impossible`、`reachable_no_cross_tenant_write` | 无迁移 | 依赖 A-COMPLETE-MEDIATION / A-PREFIX-MAP-CONTROLLED：PEP 是唯一入口且前缀映射唯一 |
| EX-2 | 主体租户 A，读租户 B 的对象（即使持有读能力） | `read_only_same_tenant`、`cross_tenant_read_impossible` | 无迁移 | 依赖 A-COMPLETE-MEDIATION / A-IDENTITY-TENANT-TRUSTED：租户声明不可伪造 |
| EX-3 | 凭据无 `write:` 能力，直接发写请求 | `no_cap_no_write`、`empty_policy_denies_all` | 无迁移 | 依赖策略加载与拒绝默认 |
| EX-4 | 主体租户 A，删除租户 B 的对象 | `cross_tenant_delete_impossible` | 无迁移 | 依赖 A-COMPLETE-MEDIATION / A-PREFIX-MAP-CONTROLLED；删除对称于写 |
| EX-5 | 把 A 的前缀重新映射给 B（配置漂移/回收遗漏） | 模型无前缀概念，**无法表达** | 不可判定 | 转入 RR-2；由映射双人复核与漂移巡检兜底 |

补充：EX-5 的变体"跨租户 grant"（管理员给 A 主体授予写 B 对象的能力）在模型中**可以发生**，但因为读/写/删除时刻仍要求 `SameTenant`，不产生跨租户状态效果；若未来映射变化使其生效，属于 A-PREFIX-MAP-CONTROLLED 失效，同样转 RR-2。

## 3. 旁路检查表

| 编号 | 旁路路径 | 当前结论 | 依据 |
|---|---|---|---|
| C-1 | 直接用后端服务凭据/网络位置连接对象存储 | 模型外，不可排除 | 依赖网络与后端隔离（RR-1）；需 C-4 复核 |
| C-2 | 通过内网横向或 SSRF 代为请求 | 模型外，不可排除 | 属平台边界外；需 E2 渗透/配置复核 |
| C-3 | 读路径的返回内容/错误码泄漏存在性 | 模型外，不可排除 | 转入 RR-3；模型只判 `denied`/`absent`/`value` |
| C-4 | 审计通道被抑制，拒绝事件丢失 | 部分可控 | 模型内拒绝可观测（`observes_other_tenant_denied`）；通道完整性为运行保障 |
| C-5 | 策略配置被恶意修改后重放 | 模型外 | A-PREFIX-MAP-CONTROLLED / B-POLICY-FREEZE；配置双人复核 + 版本化发布 |
| C-6 | 利用响应大小/时序侧信道 | 模型外，不可排除 | 转入 RR-3；需运行期监测 |

## 4. 守卫必要性核验

`raw_unauthorized_possible` 表明"无授权裸迁移"在模型内是可构造的；若去掉 `Authorized` 守卫，跨租户路径即可出现。这验证了 PO-1/PO-2 不是平凡结论，也说明"全量拒绝"不是本模型采用的安全机制（`demo_step` 证明合法迁移可达）。

## 5. 结论与移交

- 模型内：无有效跨租户迁移；4 条反例尝试均闭合在定理上。
- 模型外：EX-5/C-1/C-2/C-3/C-6 无法在模型中判定，全部登记残余风险与补证动作，不写成"已排除"。
- 给 V3 的证据需求：目标环境 PEP 拒绝日志抽样（E2），用于验证 EX-1/EX-2/EX-4 的真实入口是否存在旁路。
