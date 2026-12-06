# O1 最小改动（短期 token + aud 绑定 + 拒 passthrough + 只读默认）

## 1. 机制

Hub 下发 15 分钟短期 token 并绑定 aud；Server 拒绝 delegated=true 的请求；写操作默认关闭，按 Server 白名单开启。**不做 sub→grant 归属绑定**，因此不覆盖用户绑定门。

## 2. 收益

请求字段层覆盖 audience 绑定与拒转发（PO-03/04/05/06）；4 周可交付（估算 2 人月）。confused deputy（Server 自身权限、不看 sub）**未阻断**。

## 3. 成本

约 2 人月（估算）：Hub 签发改造、三类 Server 的 aud 校验、只读默认开关。

## 4. 前置条件

token TTL 配置基线（A-04）、Server 侧 aud 校验实现核查（P2/P3）、审计日志接入（A-07）。

## 5. 证据与残余风险

覆盖 PO-03/04/05/06；PO-01/02（sub 绑定）缺失，scope 放大与深度链仍无结构性阻断，依赖工具参数白名单与检测。成本与误拦率均未实测。

## 6. 结论

作为本次 pilot 采用的形态；满足 I3 的最低可交付版本，不满足 I1。
