# 平台配置核对清单（2026-Q4，试点仓库）

> 证据等级 **E1（配置审计）**。核对人：平台工程（SCM 治理）与安全平台。采集日期 2026-11-25，有效期至 2027-06-30。本清单只核对配置项是否存在与是否符合基线，原始平台导出由平台工程留存于内部系统（未归档为公开工件），独立复核列 `meta.deficit` 的 D-06。

## 1 核对项与命令

| 编号 | 核对项 | 命令/方法 | 期望结果 | 实测 |
| --- | --- | --- | --- | --- |
| C-01 | 保护分支禁止直推，Agent 令牌无 `branch_protection` 写权限 | SCM API 读取 branch protection；用 Agent 令牌做一次 dry-run push | 403 + 规则列出 required reviews | 3/3 仓库符合 |
| C-02 | Agent 服务账号不能复用人类会话 | IAM 读取 Agent 令牌签发策略：仅 OIDC 短时凭据、绑定 repo 范围 | 无长效 token、无 impersonation | 3/3 仓库符合 |
| C-03 | CI token 只读，门禁结果不可由 Agent 改写 | CI 配置枚举：workflow 权限为 `contents: read`；Agent 无 workflow 写权限 | 无 write token | 3/3 仓库符合（1 条例外已登记） |
| C-04 | 凭据挂载与网络策略由平台强制 | K8s 网络策略与 runner 挂载清单核对：沙箱无 prod secret；egress allowlist 不含 prod CIDR | 0 条 prod secret 挂载；0 条 prod CIDR | 符合（抽样 12 个 runner） |
| C-05 | 变更分类字段由平台录入 | 审批流字段清单：`ciConfig`/`dependencyLock` 为必填单选 | 字段存在且人工确认 | 部分：分类靠人工勾选（缺口 D-09） |
| C-06 | 发布经理硬件密钥覆盖 | 密钥注册表核对试点仓库审批人 | 3/3 覆盖 | 2/3 覆盖（缺口，P-06/A-06） |

## 2 限制

- 本清单是配置核对记录，不是运行时遥测；C-01/C-03/C-04 的 dry-run 输出未归档，故按 E1 而非 E2 使用。
- C-05/C-06 的缺口已分别登记 D-09 与 P-06/A-06。
- 配置漂移风险由每周规则漂移检查与证书 §12 的 R-08 监测。
