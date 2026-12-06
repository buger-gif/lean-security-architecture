# 假设账本

| ID | 假设 | 证据等级 | 谁保证 | 失效后果 | Owner |
|---|---|---|---|---|---|
| A-01 | Hub 按 sub 签发 per-request token，aud 绑定真实接收方 | E0（设计走读，无配置 hash/代码路径） | AI 平台负责人 | 门①②退化为字段自报 | AI 平台负责人 |
| A-02 | 各下游 Server 校验 aud 并与 MCP 规范一致 | E0（抽样阅读参考实现，未逐家核查） | 各 Server Owner | 门②失效，token 可跨 Server 重放 | 各 Server Owner |
| A-03 | grant 目录由安全团队四眼维护，subject→grant 映射可审计 | E0（未落地，D-03） | 安全运营负责人 | grant 被篡改或放大，门①无意义 | 安全运营负责人 |
| A-04 | 各 Server 拒绝 `delegated = true`，token TTL ≤15 分钟且不可续期 | E0（参考实现阅读，未逐家核查） | 各 Server Owner | 门③失效，重放窗口放大 | 各 Server Owner |
| A-05 | 工具清单按固定版本枚举，变更受管控 | E0（未建立快照与 diff，D-05） | 平台团队负责人 | 新工具绕过 scope 枚举 | 平台团队负责人 |
| A-06 | 人类确认不可被自动化或代批 | E0（未落地，D-06） | 各业务线负责人 | 社工代批绕过确认 | 各业务线负责人 |
| A-07 | 签发与调用日志进 SIEM 并保留 ≥180 天 | E0（仅部分核查，D-07） | 安全运营负责人 | 检测与取证不可行 | 安全运营负责人 |
| A-08 | 第三方 Server 上架前有安全评审 | E0（政策草案，未执行，D-08） | 采购负责人 | 供应链投毒 | 采购负责人 |

**E0 项**：A-01–A-08 共 8 条未达 E1，均在 meta.json 的 deficit（D-01–D-08）登记，due 统一为 2027-03-31；另有 D-09 记录净收益未测量。这是 claim_status = conditional 的直接原因。

**降级规则**：A-01 或 A-02 失效 → 立即 no-go 并 24 小时内复审；A-03 失效 → claim-1 降为 asserted，decision 降为 defer；A-04 失效 → claim-3 降为 asserted；A-05/A-06/A-08 失效 → 对应残余风险升级、生产推进冻结；A-07 失效 → MTTD 改为未定值，暂停 pilot 扩展。
