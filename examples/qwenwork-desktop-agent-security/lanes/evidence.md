# 证据线

## 证据分级

| 证据 | 等级 | 说明 |
|---|---|---|
| Lean 16 条定理，`lake build` 通过，公理仅 propext | E2 | 可复现的模型内机器检查 |
| 权限模式默认值/策略 schema/QXC 编译 | E1 | 公开客户端代码阅读 |
| 标准版 `.strip()` 自定义 rules | E1 | schema 代码路径 |
| 企业 profile 无签名、计划签名是 SHA-256 | E1 | 代码路径 + 字符串搜索 |
| Hooks/审查失败语义 | E1 | 客户端代码 + 公开文档 |
| AI 日志保留 180 天/1 小时/元数据 | E1 | 公开文档 |
| 企业租户实测 | E0 | 未做 |

## 为什么不是 E3

没有在真实企业租户回放 18 条向量，也没有做网络抓包/端点遥测；因此不能声称「部署中成立」。证书给 A 而不是 S，正是缺部署实测与 100% 覆盖。

## 可复现命令

```bash
(cd examples/qwenwork-desktop-agent-security/lean && lake build)
python3 scripts/check_case.py --case examples/qwenwork-desktop-agent-security
python3 scripts/coverage.py --case examples/qwenwork-desktop-agent-security
```

## 证据缺口

- V15 敏感检测只有规则条数，没有独立绕过样本。
- V16 策略完整性只有「未发现验签」的阴性证据。
- V17 工具面未建模，无法给出绕过概率。
- V18 审计内容级还原依赖 SIEM/网关，未对账。

## 结论

证据足以支持「客户端策略不是硬边界」这一否定性结论；不足以支持「旗舰版能挡住某类攻击」的肯定性结论。报告中所有肯定表述都带条件。
