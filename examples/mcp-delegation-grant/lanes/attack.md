# 攻击线

## 最省力的链路

成本均为设计估算（E0，未实测）；红队基线未执行。

### 1. confused deputy（估算 <0.5 人日）

- 前提：Server 使用自身 service token 或长寿命 token 执行，且不校验请求 sub（A-01/A-02/A-04 未验证）。
- 步骤：恶意页面诱导 Agent 调用“搜索 issue”，参数注入 `owner=其他团队`、`action=delete`；Server 以自身权限执行。
- 模型：subject≠grantOwner 或 effect∉grant 时判定为 Deny（`Mcp.grant_owner_bound`、`Mcp.effect_bounded`）；模型不建模 Server 自身权限。
- 现实检查：若 Server 确实不看 sub，模型外仍有“Server 自身权限”一层，需 Hub 强制 per-request token 才能落地阻断。此路径不需要 grant 目录写权限。

### 2. token passthrough（估算 0.3 人日，半衰期 15 分钟）

- 前提：聚合 Server 把收到的 token 原样转发给下游，下游不校验 aud。
- 步骤：在员工调用聚合 Server 时截获 token，15 分钟内直接调用下游 Server。
- 模型：delegated=true 或 aud≠receiver 时判定为 Deny（`Mcp.passthrough_denied`、`Mcp.audience_bound`）。
- 现实检查：TTL 与 Server 侧 aud 校验实现是落地依赖，归入 A-02/A-04（均 E0）。

### 3. 能力放大（估算 1.5 人日，半衰期 6 个月）

- 前提：工具参数白名单缺失，或委托链长度不受限。
- 步骤：构造 grant 内工具但带越界参数（如 repo 名指向其他团队），或递归委托绕过 depth。
- 模型：effect∉grant 或 depth>maxDepth 时判定为 Deny（`Mcp.no_ambient`、`Mcp.delegation_depth`）。
- 现实检查：模型只判 effect 字段，参数到 effect 的映射与工具实现一致性属于 V5/V6/V10。

### 4. grant 目录越权（估算 0.5 人日，需先取得目录写权限）

- 前提：grant 目录可被非四眼流程写入。
- 步骤：修改 subject→grant 映射后正常调用，模型字段全合法。
- 模型：模型无法区分 grant 目录是否可信；这是门①的现实前提（A-03，E0）。
- 现实检查：四眼变更与审计抽样是唯一定价依据，未落地（D-03）。

## 不在模型内的攻击

第三方 Server 供应链投毒（V5）、Server 版本漂移（V6）、工具描述注入（V7）、确认疲劳与代批（V8）、直连 stdio 绕过入口（V9）、恶意 Server 回传 secret（V10）。由证书 §12 补偿控制承担，列运营风险。

## 结论

最省力路径为设计估算（未实测）：现状不可接受；B（最小形态）可在请求字段层收窄两类条件，C（目标形态）才让四道门在模型内闭合；净收益须 pilot 实测后再评。
