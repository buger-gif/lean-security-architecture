# 决策矩阵

| 选项 | 安全收益 | 成本 | 交付周期 | 可逆性 | 不做的后果 |
|---|---|---|---|---|---|
| A 现状（O0：直连 + 长寿命 service token） | 无 | 0 | — | — | confused deputy 与 passthrough 完全敞开 |
| B 最小（O1：短期 token + aud 绑定 + 拒 passthrough + 只读默认） | 请求字段层覆盖 audience 绑定与拒转发（PO-03/04/05/06）；**不含 sub 绑定，confused deputy 未阻断** | 2 人月（估算） | 4 周 | 高（配置可回滚） | 深度与 scope 放大仍在 |
| C 目标（O2：per-request capability token + 四道门 + egress 白名单） | 10 条证明义务在模型内全证；覆盖 4/10 向量（V1/V4 部分建模） | 5 人月（估算） | 12 周 | 中（需 grant 目录迁移） | — |

结论：B 先行 pilot、C 为终态待重审。C 才同时满足 I1（无环境权威）与 I3（委托链可验证）；B 只覆盖 PO-03/04/05/06，PO-01/02 缺失意味着 confused deputy 未在请求字段层阻断。净收益未测量，矩阵不给收益数值。
