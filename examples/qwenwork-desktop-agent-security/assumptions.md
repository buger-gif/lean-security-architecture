# 假设账本

| ID | 假设 | 证据等级 | 谁保证 | 失效后果 | Owner |
|---|---|---|---|---|---|
| A-01 | macOS QXC/Seatbelt 由内核强制执行，profile 由客户端正确合成 | E1（OS 文档 + 代码） | platform | 工作区外写隔离失效，QXC 只剩「读/网」形状 | platform |
| A-02 | 企业 profile 经 TLS 通道下发，客户端按托管值覆盖本地设置 | E1（代码） | product | 策略门失效，企业版退化为本地配置 | product |
| A-03 | 受管设备用户不能改本地模式、环境变量或替换 app 包 | E1（MDM 基线，待部署确认） | endpoint | 用户切 auto/full 或改 profile，企业控制失效 | endpoint |
| A-04 | auto-review 模型能识别注入/凭据外发 | E0（无独立样本） | security-architecture | 审查放行，auto 只剩 2 条内置规则 | security-architecture |
| A-05 | 敏感检测 347 条规则对编码/分段/图片外发有效 | E0（无绕过样本） | security-architecture | DLP 误判为安全 | security-architecture |
| A-06 | 旗舰版 Hooks 服务可达且配置正确 | E1（代码/文档） | secops | 阻断退化为 fail-open | secops |
| A-07 | 出口由网关强制，不只依赖客户端可信网络/代理白名单 | E1（配置语义） | network-platform | 进程可直连外发 | network-platform |
| A-08 | AI 日志已开启且 1 小时延迟可被运营接受 | E1（文档） | secops | 归因缺口，事件无法还原 | secops |

**E0 项**：A-04、A-05 已登记为 `deficit`，是 `conditional` 的直接来源；未完成前不得把 auto-review 或敏感检测写成「已解决」。

**降级规则**：A-01 失效 → 结论降为「普通版」；A-02/A-03 失效 → 企业版控制不成立；A-04/A-05 失效 → 只剩网关/审批；A-07 失效 → 外发链成立（`qxc_shape_auto_exfil`）。
