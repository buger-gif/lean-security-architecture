# O0 现状（直连 + 长寿命 service token）

## 1. 机制

员工 Agent 直接连接各 MCP Server，Server 使用长寿命 service token 或原样转发用户 token，没有统一 Hub 签发与 per-request 绑定。

## 2. 收益

零迁移成本，现有集成不动；排障简单。

## 3. 成本

无直接工程成本，但风险敞口持续存在：confused deputy 与 passthrough 均无结构性阻断。

## 4. 前置条件

无。当前已知 6 个 Server 中仅 3 个经统一网关纳管，另有 3 个 stdio 直连（V9）。

## 5. 证据与残余风险

模型内四类边界条件都没有被强制，`proof-certificate.md` 的 15 条定理在这种形态下没有落地入口；最省力路径成本为设计估算（未实测）。

## 6. 结论

不采用；仅作为回滚终态的参照。
