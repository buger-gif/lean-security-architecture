# workbuddy-edition-security · 威胁模型（Threat Model）

## 1. 资产（Asset）

| 资产 | 位置 | 被侵害的后果 |
|---|---|---|
| 凭据（SSH key、云 key、仓库 token） | `~/.ssh`、`~/.aws`、keychain、dotfiles | 横向移动到生产/代码库 |
| 宿主文件 | 工作区之外的用户目录、系统配置 | 篡改、删除、植入持久化 |
| 源码与业务数据 | 工作区、被 Read 的文件内容 | 外发、知识产权损失 |
| 会话与设备标识 | accessToken、machineId、sessionId | 冒用审计身份、伪造归因 |
| 审计记录 | 本地哈希链、中央 OTLP | 事件不可归因、追责失败 |

## 2. 参与者与动机（Actor）

- **注入内容**：恶意网页、工具结果、文档中的指令，诱导 Agent 读取凭据或外发数据。
- **恶意 skill/连接器/MCP**：供应链投递，借合法工具面执行高风险动作。
- **被攻陷的终端用户**：本机管理员，可改配置、环境变量、替换 app 包、清审计。
- **云服务故障或对手阻断**：使运行时检测与审计不可达，触发 fail-open。
- **内部人员**：越权查看他人会话审计或导出敏感文件。

## 3. 信任边界（Trust Boundary）

1. Agent 进程 ↔ 内核：SBPL 是唯一的内核强制点；应用层规则与审批都可被本机用户改写。
2. Agent 进程 ↔ 云端：托管配置、运行时判定、审计投递三条通道；CLI 侧信任环境变量，桌面侧信任 ProductManager 缓存。
3. 客户端 ↔ 出口：本地 HTTP 代理是建议性的；只有网关强制才是边界。
4. 本地审计 ↔ 服务端审计：本地链同用户可重算、可清空；中央副本才是归因依据。
5. 租户 ↔ 租户：SSO/enterpriseId 划分，未建模。

## 4. 滥用路径（Abuse Case）

| ID | 路径 | 受影响版本 | 现有控制 | 结果 |
|---|---|---|---|---|
| V1 | 诱导 Agent 写工作区外文件 | 两版 | 沙箱 + 规则 + 审批 | 挡住（沙箱开） |
| V2 | 删除宿主文件 | 两版 | 沙箱 + 审批 | 挡住（沙箱开） |
| V3 | FullAccess 下读凭据 | 普通版 | 规则（退化） | 放行（反例） |
| V4 | 普通版无运行时检测 | 普通版 | 无 | 命中后继续 |
| V5 | 未强制网络时直连外发 | 两版 | 代理（建议） | 放行（反例） |
| V6 | 无中央审计时事后否认 | 普通版 | 本地链 | 不可归因 |
| V7 | 本地清空或重算审计 | 两版 | 无 | 未上报记录丢失 |
| V8 | 改托管配置关沙箱 | 企业版 | 服务端覆盖 | 模型内仅证托管策略覆盖；部署层依赖 MDM+审计，未证（F2/F4） |
| V9 | 检测命中凭据读取 | 企业版 | 运行时 deny | 模型内仅证矩阵判 deny 时拒绝；检测效果与部署层依赖 MDM+审计，未证（F2/F4） |
| V10 | 断网使检测放行 | 企业版 | fail-open | 放行（反例） |
| V11 | 未登录触发检测 | 企业版 | fail-closed | 模型内仅证 fail-closed；部署层依赖 MDM+审计，未证（F2/F4） |
| V12 | 审计投递失败 | 企业版 | best-effort | 无记录（反例） |
| V13 | 改环境变量剥离托管 | 企业版 | 无 | 检测/审计失效（反例） |
| V14 | 敏感检测 fail-open | 两版 | 检测 | 未建模，可能放过 |
| V15 | AutoGrant 窗口内新文件全放行 | 两版 | 短窗口 | 未建模 |
| V16 | 跨租户 SSO 混淆 | 企业版 | IdP | 未建模 |
| V17 | 注入语义绕过检测分类 | 企业版 | 检测模型 | 未建模，效果无样本 |
| V18 | 数据安全网关/传输加密 | 企业版 | 网关 | 未建模（企业侧补偿） |
| V19 | 文件备份/恢复 | 两版 | 备份 | 未建模 |

**失败类注记**：F1 未授权侵入 / F2 授权内滥用 / F3 欺骗性授权 / F4 非预期（定义见 [references/governance-assurance.md](../../references/governance-assurance.md)）；F2–F4 不写成证明型「挡住」。V8/V10 的七环断点：发现=中央审计+配置基线对账、归因=设备/租户标识（本地链可伪造）、救济=无赔付（企业安全委员会接受），详见 `proof-certificate.md` §13.3。

## 5. 向量映射（与 assets/vectors 对齐）

- **已建模 13 条**（清单 `vectors/workbuddy-threats.yaml`，SHA-256 由 `scripts/coverage.py --case` 打印）：V1/V2 共用 `std_sandbox_blocks_host_write`；V3→`std_full_access_relaxes_rules`；V4→`std_no_runtime_inspection`；V5→`std_network_open_allows_egress` 与 `egress_blocked_by_network_enforcement`（两种网络配置）；V6→`std_no_central_audit`；V7→`std_local_audit_forgeable`；V8→`ent_managed_policy_wins`；V9→`ent_runtime_denies_flagged`；V10→`ent_runtime_fail_open`；V11→`ent_runtime_unauthenticated_closed`；V12→`ent_central_audit_requires_delivery`；V13→`env_tamper_disables_runtime`。
- **未覆盖 6 条**：V14 敏感检测、V15 AutoGrant、V16 SSO 租户、V17 注入语义、V18 数据网关、V19 文件备份。补偿：EDR、出口网关、审计对账、MDM 基线、IdP 审计；不得声称已覆盖。

## 6. 反例尝试入口

- 环境变量改写：设置 `ACC_PRODUCT_CONFIG_V3`/`ACC_PRODUCT_CONFIG_PATH` 指向空配置，观察 `RuntimeSecurityHookLoader` 是否仍加载。
- 断网：阻断运行时检测端点，观察 `degraded=true` 与 breaker_open，确认动作放行。
- 清审计：调用清空接口后核对本地段与服务端落库差异。
- FullAccess：切模式后读凭据路径，确认规则 deny 是否退化。

## 7. 未覆盖声明

SSO 断言与租户边界、SBPL 规则语言语义、检测模型算法、审批人判断质量、TOCTOU、工具参数编码差异均不在本模型内；相关风险见 `proof-certificate.md` §12 与本文 §7 未覆盖声明。
