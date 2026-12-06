# ADR：MCP 委托授权采用 per-request capability token（先 pilot 最小形态）

## 背景

企业 MCP Hub 让员工经 Agent 调用 GitHub、数据库、工单三类 Server。现状是长寿命 service token 或直接转发用户 token，没有 per-request 的 sub/aud/scope/depth 绑定，confused deputy 与 token passthrough 都没有结构性阻断。

## 决策

目标形态采用 O2：Hub 按请求签发 15 分钟有效、绑定 sub/aud/scope/depth 的 capability token；下游 Server 校验四道门（用户绑定、audience 绑定、拒绝 passthrough、能力与深度边界）。**本次决策为 pilot**：先以 O1 最小形态试点，O2 待 D-01–D-09 关闭与覆盖/净收益实测后重审。

## 理由

1. 判定逻辑可形式化：`lean/Contract.lean` 的 `Mcp.check` 覆盖四类门，10 条证明义务 + 5 条回归共 15 条定理在模型内验证，公理仅 propext。
2. 与 MCP 2025-06-18 的 OAuth 2.1 授权要求同向，Server 侧改动可复用参考实现。
3. O1 可在 4 周内交付（估算），先在请求字段层收窄 audience 与转发两类条件，再补治理与实测。

## 后果

正面：audience 绑定与 token 转发在模型内可拒；负面：每请求一次签发与校验开销，grant 目录需要四眼流程，长任务需分段请求。模型外风险（供应链、版本漂移、直连、代批、参数回传）由证书 §12 承担；净收益未测量，结论等级 B、decision 只能 pilot。

## 备选方案

- 直接做 O2：证据链（覆盖实测、净收益、kill switch）未就绪，按 method 规则不能 go，否决。
- 只做 O1 并维持：scope 放大与深度链无结构性阻断，不满足 I3，仅作过渡。
- 在 Server 侧各自做校验（不统一签发）：实现碎片化，aud 语义难以一致，否决。
- 不做、维持现状：最省力路径成本为设计估算（未实测，估算 <0.5 人日），不可接受。
