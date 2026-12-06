# 决策简报

**问题**：企业统一 MCP Hub 让员工经 Agent 调用 GitHub、数据库、工单三类 MCP Server，Server 代表员工向外部 API 做事。若 token 只携带“员工身份”，而没有绑定“委托给谁、给谁看、能做什么、链多深”，被诱导的 Agent 或恶意 Server 就能完成 confused deputy、token passthrough 与能力放大。

**结论**：批准最小形态（O1）试点（decision = pilot），目标形态（O2）待实测与治理闭合后重审；claim_status = conditional，decision_grade = B。不声称净收益为正。

**三个理由**：

1. 判定模型内 10 条证明义务、15 条定理成立，公理仅 propext；但模型不覆盖 Server 自身权限、参数到 effect 映射与部署拓扑。
2. MCP 2025-06-18 的 OAuth 2.1 授权要求 audience 绑定、禁止 token 转发，最小形态与标准同向，改造成本约 2 人月（估算）。
3. 净收益未测量（无真实流量拒绝率、误拦率与延迟），按 method §1.6.1 只增加攻击成本不算正收益，因此最高 B 档、只能 pilot。

**建议动作**：先接 3 个已纳管 Server 试点最小形态（4 周）；同步把 grant 目录接入四眼、工具目录接入版本 diff、kill switch 演练；覆盖实测达到 S1/S6 后再审目标形态。全部成本数字为设计估算（未实测）。

**批准条件**：D-01–D-09 在 2027-03-31 前关闭（8 条 E0 假设 + 净收益实测）；token TTL 与 egress 白名单进入配置基线；kill switch 演练通过；试点误拦率低于 2%（实测）。

**复审**：2027-03-31（证书有效期同日到期自动失效）。
