# 非人身份 OIDC 工作负载信任评审 · 证明证书

## 0 结论层（负信息索引）

### 0.1 结构化机器字段

- claim_status：conditional · decision：go-with-controls · decision_grade：A · deficit：6 项（D-01..D-06）
- coverage：4/11 · manifest vectors/oidc-threats.yaml · 0.1.0 · sha256 94b324f8… · measured：false
- out_of_scope：（V2、V5、V7–V11）· next_step：关闭 deficit 后重建分母与哈希

### 0.2 定理速览（≤5 条）

| 定理 | 命题 | 不证明什么 | 公理 |
|---|---|---|---|
| fork_cannot_get_prod | 收紧策略拒绝 fork PR | 不证云侧已收紧 | propext/choice/quot |
| main_can_get_prod | 收紧策略放行 main job | 不证权限最小化 | propext/choice/quot |
| legacy_wildcard_accepts_pr | 旧通配放行 fork PR | 不证存量规模 | propext/choice/quot |
| tightening_changes_decision | 同 claims 旧放新拒 | 不证无其他绕过 | propext/choice/quot |
| no_cross_exchange | 凭证不换白名单外资源 | 不证白名单正确 | 无 |

### 0.3 NIL 负信息

| 类别 | 计数 / 状态 |
|---|---|
| 证明义务未完成 | 0/21（5 条依赖假设） |
| 模型外未覆盖 | 7 条（§9） |
| 覆盖未测量 | measured=false，4/11 仅是清单登记比例 |
| 关键假设未达门槛 | 5 条未回读估计（§7） |
| 前置条件缺口 | 七项中 5 项未全达（§2） |
| 反例与高残余风险 | 反例 9 行、残余风险 8 条（§10/§12） |

### 0.4 指针

本页为负信息索引；证据在 §8、覆盖在 §9、反例在 §10、风险在 §12、升级清单在 §13.1。

## 1 主张

本证书主张四件事，每件都有证伪条件；不主张“系统整体安全”或“OIDC 可以替代所有凭证治理”。

- **C1（收紧后策略拒绝越权）**：在真实 sub 三编码下（分支 job 只有 ref、environment job 只有 environment、PR 是 pull_request），收紧后的 prodPolicy 拒绝 fork PR 与任意非 main 分支 job，放行 main 分支 job 与 production environment job。
  证伪条件：出现一个 claims 使 prodPolicy 放行 PR/feature 分支，或拒绝 main/production job。
- **C2（旧宽策略风险真实存在）**：历史仓库通配策略（repo:ORG/REPO:*）会放行 fork PR 的 pull_request sub，ref 前缀策略（refs/heads/*）会放行所有分支 job；这些是带具体见证的反例，不是“收紧后策略已挡住”的同义反复。
  证伪条件：在模型中旧宽策略对上述 claims 给出 deny。
- **C3（吊销的本地语义）**：吊销台账为签发与换发的共同真值来源，已吊销 token 的签发与换发都被拒绝；但离线验签路径不查台账是已建模反例，吊销生效依赖部署条件（D-04）。
  证伪条件：台账语义下已吊销 token 仍被签发或换发。
- **C4（短期凭证作用域）**：生产凭证只能兑换声明白名单内的资源，且过期后不再有效。
  证伪条件：模型内能换取白名单外资源，或过期凭证仍被判定有效。

**范围**：只覆盖静态配置可推导的判定逻辑。存量宽策略的**存量规模**（审计估计 128 条中 96 条通配）是 E0 估计、未回读（D-01），不能当作已验证事实；覆盖率是人工选样分母（D-06），不能当作全量。

## 2 前置条件

| 类别 | 前置条件 | 现状 | 目标 | 验证方式 | 缺失后果 | 补齐动作 | Owner |
|---|---|---|---|---|---|---|---|
| P1 组织治理 | 安全委员会决策、平台/基础设施安全负责人验收 | 已指定 | 持续有效 | 决策页签字栏 | 决策无责任人 | D-05 签风险接受书 | 安全委员会 |
| P2 平台版本 | GitHub Actions OIDC 可用，云 STS 支持 AssumeRoleWithWebIdentity | 已具备 | 保持 | 官方文档与云账号配置 | 无法换发短期凭证 | 平台升级计划 | platform-security |
| P3 身份凭证 | issuer/audience 精确配置，sub 按真实三编码绑定 | 未全达（设计目标） | 生产策略全量收紧 | 策略回读 diff | 通配策略留存即冒用面 | D-01 回读与改写 | platform-security |
| P4 网络部署 | CI 出站仅允许 OIDC 端点与云 STS 域名 | 未全达（设计目标） | 出站 DLP 覆盖 | 出口规则审计 | token 可外泄转发 | D-02 检测与出口规则 | secops |
| P5 数据合规 | 日志不得记录原始 token 与完整 claims | 未全达（设计目标） | 日志脱敏上线 | 日志抽样扫描 | 凭证进日志即泄露 | D-02 扫描规则 | secops |
| P6 运维可观测 | 异常换取、吊销、策略变更可告警 | 部分具备 | 全链路告警 | 告警演练 | 检测缺口无法发现 | D-04 演练 | secops |
| P7 人员能力 | 平台团队理解 sub 语义与策略模板 | 未全达（培训中） | 全量掌握 | 变更评审记录 | 误配回退到通配 | 培训与评审清单 | security-architecture |

**缺口计数**：七项前置条件中 5 项未全达（P3/P4/P5/P6/P7），与 §0 的 NIL 计数一致。

## 3 设计图

### 3.0 判定点

- **PEP（策略执行点）**：GitHub Actions OIDC provider 在签发与换取请求处执行 issuer/audience/sub 的格式约束。
- **PDP（策略判定点）**：云 STS 信任策略（AssumeRoleWithWebIdentity 条件）按 issuer、audience、sub 三编码与仓库白名单给出 allow/deny；本证书的“收紧策略”即 PDP 的 prodPolicy。
- **失败路径**：PDP 判定失败必须落到 deny 并记录审计事件，不允许 fail-open；图中以虚线标出每条失败路径。

```mermaid
flowchart LR
  subgraph B1[CI 平台边界]
    PEP[PEP 签发与请求]
    C1[工作流 job]
  end
  subgraph B2[身份判定边界]
    C3[issuer/audience 校验]
    C4[sub 三编码匹配]
    C5[吊销台账]
    PDP[PDP 云 STS 信任策略]
  end
  subgraph B3[云资源边界]
    C6[STS 换取短期凭证]
    C7[生产资源白名单]
  end
  C1 -->|F1 请求 token| PEP
  PEP -->|F2 签发 token| C3
  C3 -->|F3 校验通过| C4
  C4 -->|F4 绑定通过| C5
  C5 -->|F5 未吊销| PDP
  PDP -->|F6 allow| C6
  C6 -->|F7 使用| C7
  C3 -.->|F3' 失败| D1[deny: aud/issuer 不符]
  C4 -.->|F4' 失败| D2[deny: PR/非 main 分支]
  C5 -.->|F5' 失败| D3[deny: 已吊销]
```

**3.1 组件**：C1 工作流 job；PEP 签发与请求点；C3 校验 issuer/audience；C4 sub 三编码匹配；C5 吊销台账；PDP 云 STS 信任策略；C6 云 STS；C7 资源白名单。**失败路径**：F3′/F4′/F5′ 分别对应 aud/issuer 不符、PR 或非 main 分支、已吊销，均须 deny 并记审计。
**3.2 信任边界**：B1 CI 平台 / B2 身份判定 / B3 云资源；B1 与 B2 之间是 token 传递边界（模型外的 V2 外泄面），B2 与 B3 之间是凭证换取边界。
**3.3 数据流**：F1 请求 token、F2 签发、F3 校验、F4 绑定、F5 查吊销台账、F6 换发短期凭证、F7 使用。

> **编号注记**：本节 F1–F7 为数据流编号，F3′/F4′/F5′ 为对应失败路径；与 `threat-model.md` §4.1 的治理失败类 F1–F4 无关，阅读与引用时不混用。

**3.4 图—定理—证据映射**

| 模型元素 | 图中编号 | 定理 | PO | 证据 ID |
|---|---|---|---|---|
| issuer/audience 校验 | C3 / F3、F3′ | foreign_audience_denies / foreign_issuer_denies | PO-04 / PO-05 | EV-01、EV-02 |
| sub 三编码匹配 | C4 / F4、F4′ | fork_cannot_get_prod / main_can_get_prod / env_job_can_get_prod / feature_branch_denies | PO-01 / PO-02 / PO-03 / PO-06 | EV-01、EV-02 |
| 旧宽策略判定 | PDP（历史策略） | legacy_wildcard_accepts_pr / tightening_changes_decision | PO-09 / PO-13 | EV-02 |
| 吊销台账 | C5 / F5、F5′ | revoke_then_deny / offline_path_ignores_revocation | PO-16 / PO-18 | EV-02 |
| 资源白名单与过期 | C7 / F6、F7 | no_cross_exchange / expired_credential_denies | PO-19 / PO-21 | EV-01、EV-02 |

## 4 目标映射

| 目标 | 机制 | 定理/证据 | 未达部分 |
|---|---|---|---|
| 消除 fork PR 冒用生产角色 | 收紧 sub 到精确编码 + 清退存量通配 | PO-01、PO-09、PO-13 | 存量清退未完成（D-01） |
| 消除非 main 分支越权 | ref 精确匹配 main | PO-06、PO-10、PO-11 | 前缀策略清退未完成（D-01） |
| token 泄露后可失效 | 15 分钟 TTL + 吊销台账 | PO-15/16/17/18 | 全路径查账与演练未完成（D-04） |
| 限制换取作用域 | 资源白名单 + 过期判定 | PO-19/20/21 | 白名单正确性依赖回读（D-01） |
| 检测与响应 | 云审计告警 + 日志扫描 | AC-06（asserted） | 未部署实测（D-02） |

## 5 现行条件

| 项目 | 内容 | 来源 | 核查日期 | 有效期 | Owner |
|---|---|---|---|---|---|
| 生产信任角色 | `role/prod-deploy`，issuer `https://token.actions.githubusercontent.com`、audience `sts.amazonaws.com`、repo `acme/app` | 云账号配置 | 2026-12-06（设计稿） | 2027-06-30 | platform-security |
| 存量策略规模 | 审计估计 128 条生产信任策略中 96 条使用仓库通配或 ref 前缀（E0，未回读，D-01） | 迁移前策略清单 | 2026-12-06（未回读） | 2027-01-31 | platform-security |
| 工作流现状 | 分支 job 与 environment job 混用，部分 job 仍依赖长寿命 AK；O1 灰度可先覆盖分支 job | CI 清单 | 2026-12-06（抽样） | 2027-03-31 | security-architecture |
| sub 语法 | 真实三编码；2026-07-15 起 immutable 格式含 owner/repo 数字 ID（A-02） | GitHub 官方文档 | 2026-12-06 | 2027-03-31 | security-architecture |

**口径**：存量规模是**审计估计（E0，未回读）**，只用于说明风险面，不作为已验证结论。回读完成前，任何人不得把“96 条”写成实测。

## 6 模型与边界

**不建模（与覆盖清单 7 条未覆盖项对应）**：

| 未建模项 | 为什么不在模型内 | 承接 |
|---|---|---|
| token 日志/artifact 外泄（V2） | 属传输通道与 DLP，不是身份判定 | D-02 |
| 自托管 runner 被占（V5） | 属主机与 action 供应链完整性 | D-03 |
| provider 缓存与时钟（V7） | 属 provider 运行期行为 | 复审触发器 §14 |
| 信任策略漂移（V8） | 静态模型只证明“给定策略”下的判定 | D-01 回读 + IaC |
| job 级绑定缺失（V9） | 真实 sub 不含调用方 workflow 元组 | A-04 / D-03 |
| pull_request_target 注入（V10） | 属工作流触发与代码检出语义 | D-03 |
| 审批弱化（V11） | 属 environment 审批与分支保护治理 | A-10 / D-04 |

**逐字边界（红队 B6）**：不覆盖：读返回内容、错误码、时序、侧信道。

**G4 覆盖选样披露（红队 R6）**：11 条向量不是 CMDB/IAM 全量导出，而是按五类旁路面对（token 流转 / 信任配置 / 凭证失效 / 换取作用域 / CI 执行面）各取可审计条目的 curated-subset。全量分母需 D-06 用云侧策略导出与 CI 清单重建；在重建前，4/11 只能当作“已审子集内的建模比例”，不能当作覆盖率得分。

**G5 模型抽象**：repo 用字符串表示，不区分数字 ID 后缀；provider 缓存、时钟、审计告警均不建模；String 前缀策略用自定义 `prefixList` 实现（Lean 的 `String.startsWith` 在 `decide` 下不归约），已由 PO-11/PO-12 覆盖。

**主要失败类**：F1 未授权侵入主导（收紧策略在模型内拒绝，故 claim_status=conditional、grade A 成立），F2 不在本层（作用域由白名单 PO-19 限损），F3 欺骗性授权与 F4 非预期次要——账号被接管/审批被欺骗时凭证可能有效、身份可能被冒用，**不得写「防住」**；检测与演练均未部署（D-02/D-04，E0）。若 F3/F4 成为主导场景，按治理型保证规则结论上限降至 B；治理断点见 §12 与 §13.0。

## 7 假设账本

| 编号 | 假设 | 证据等级 | 独立性 | 验证方式 | 失效后果 | 影响 PO | 依赖等级 | Owner | 复审日期 |
|---|---|---|---|---|---|---|---|---|---|
| A-01 | 云 STS 按 issuer+audience+sub 条件校验，不额外放宽 | E1 | I1 | 云文档 + 账号配置抽样 | 绑定失效 | PO-04/05 | 关键 | platform-security | 2027-03-31 |
| A-02 | sub 为真实三编码互斥：分支 job 只有 ref、environment job 只有 environment、PR 是 pull_request；2026-07-15 起 immutable 格式在 repo 后含 owner/repo 数字 ID，模型抽象为 repo 字符串 | E1 | I1 | GitHub 官方文档 + 可复跑核对清单（样本哈希待补） | 策略匹配错位 | PO-01/02/03/09/13 | 关键 | security-architecture | 2027-03-31 |
| A-03 | audience `sts.amazonaws.com` 与云侧配置一致 | E1 | I1 | 云文档 + 配置回读 | 换取被拒或放宽 | PO-04 | 关键 | platform-security | 2027-03-31 |
| A-04 | 不使用 job_workflow_ref 等 job 级绑定字段；调用方 workflow 可信性由分支保护单独保证 | E0 | I0 | 工作流清单审查（未做） | 复用工作流被改写（D-03） | PO-01/09（V9） | 一般 | security-architecture | 2027-06-30 |
| A-05 | 吊销台账对签发与换发路径均被查询 | E1 | I1 | 代码审计 | 吊销不生效 | PO-15/16/18 | 关键 | platform-security | 2027-03-31 |
| A-06 | 15 分钟 TTL 由云 STS 最小会话时长保证 | E1 | I1 | 云配置抽样 | 泄露窗口变长 | PO-21 | 关键 | platform-security | 2027-03-31 |
| A-07 | 资源白名单与部署角色一一对应 | E1 | I1 | 云 IAM 回读 | 跨资源换取 | PO-19/20 | 关键 | platform-security | 2027-03-31 |
| A-08 | 审计日志记录换取事件且保留 180 天 | E1 | I1 | 云审计配置 | 无法检测/取证 | PO-16 | 一般 | secops | 2027-03-31 |
| A-09 | CI job 不向日志/artifact 写原始 token | E0 | I0 | 扫描规则上线（未做） | 凭证泄露（D-02） | V2（D-02） | 一般 | secops | 2027-02-28 |
| A-10 | environment 审批门不被绕过 | E0 | I0 | 审批变更审计（未做） | 生产发布被滥用（D-04） | V11（D-04） | 一般 | secops | 2027-03-31 |
| A-11 | 平台 sub 语法与策略模板在有效期内不变 | E1 | I1 | 官方变更公告订阅 | 模型结论过期 | PO-01..06 | 关键 | security-architecture | 2027-03-31 |
| A-12 | 风险接受限额（单起 150 万、年 400 万）由验收签字人签署，**当前为 E0 提案、尚未签署（D-05）**，未签前不生效 | E0 | I0 | 签字文件 | 无限额接受依据 | —（D-05） | 关键 | 平台/基础设施安全负责人 | 2027-01-31 |
| A-13 | 覆盖分母为人工选样子集（D-06），重建全量前不用于对外覆盖率表述 | E0 | I0 | 全量导出与选样说明 | 覆盖率被高估 | —（D-06） | 关键 | security-architecture | 2027-02-28 |

**承接映射（红队 B6）**：E0 假设与 deficit 一一对应：A-04→D-03、A-09→D-02、A-10→D-04、A-12→D-05、A-13→D-06；A-04/A-10 不再借用不相关的 D-01/D-05 表述。

## 8 证明义务

### 8.0 义务清单

状态标记：**✅ 已证**（模型内判定/反例，公理白名单内）、**⚠️ 已证·依赖假设**（模型内成立，但依赖 A-02/A-05 的外部条件）、**❌ 未证**。当前 21 条 PO：✅ 16 条、⚠️ 5 条、❌ 0 条；另有非空虚补充定理 `live_credential_usable`。

| PO | 命题 | 类型 | 状态 | 公理 | 证据 ID |
|---|---|---|---|---|---|
| PO-01 | 收紧策略拒绝 fork PR | 判定（具体见证） | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-02 | 收紧策略放行 main 分支 job（真实 sub 只有 ref） | 判定（具体见证） | ⚠️ 依赖 A-02 | propext+choice+quot | EV-02 |
| PO-03 | 收紧策略放行 production environment job（真实 sub 只有 environment） | 判定（具体见证） | ⚠️ 依赖 A-02 | propext+choice+quot | EV-02 |
| PO-04 | 拒绝 audience 不符 claims | 判定（具体见证） | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-05 | 拒绝 issuer 仿冒 claims | 判定（具体见证） | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-06 | 拒绝 feature 分支 job | 判定（具体见证） | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-07 | audience 通配放行仿冒 claims | 反例 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-08 | issuer 为空放行仿冒 claims | 反例 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-09 | 旧仓库通配策略放行 fork PR | 反例（头号失败模式） | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-10 | 旧仓库通配策略放行 feature 分支 | 反例 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-11 | ref 前缀策略放行所有分支 job | 反例 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-12 | ref 前缀策略拒绝 PR（说明仓库通配更宽） | 判定 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-13 | 同一 claims 旧策略放行、新策略拒绝 | 复合判据 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-14 | 存在具体 claims 被旧策略放行 | 非空虚见证 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-15 | 已吊销 token 不再签发 | 判定 | ⚠️ 依赖 A-05 | propext+choice+quot | EV-02 |
| PO-16 | 已吊销 token 不再换发 | 判定 | ⚠️ 依赖 A-05 | propext+choice+quot | EV-02 |
| PO-17 | 未吊销 token 正常换发 | 非空虚见证 | ✅ 已证 | propext+choice+quot | EV-02 |
| PO-18 | 离线路径不查台账（已吊销仍放行） | 反例 | ⚠️ 依赖 A-05 | 无 | EV-02 |
| PO-19 | 不能换取白名单外资源 | 判定 | ✅ 已证 | 无 | EV-02 |
| PO-20 | 可换取自己绑定的资源 | 非空虚见证 | ✅ 已证 | 无 | EV-02 |
| PO-21 | 过期凭证不再有效 | 判定 | ✅ 已证 | 无 | EV-02 |

**分类披露（红队 R4）**：PO-13 是唯一同时覆盖“旧策略放行 + 新策略拒绝”的复合判据，门 2 的锚点只挂 PO-09/PO-13；PO-01..PO-06 是带具体见证的判定；PO-12 只用于说明两类旧策略的宽窄差异；PO-19/PO-20/PO-21 有非空虚补充定理。

**过定性披露（红队 N4）**：PO-09 通过不区分 `wideRepoWildcardPolicy` 的 `allowPR` 与 `.anyJob`——`.anyJob` 在 `subOk` 中短路 `allowPR`；变异测试 M11（把 `allowPR` 改成 `false`）不产生定理失败，M5（把策略改成 `.exact`）才使 PO-09 失败。因此 PO-09 是“上层仓库通配存在”的证据，`allowPR` 方向由 PO-10（`.anyJob` 判别见证）承担；不要把 PO-09 解释为“allowPR 单独被证明”。

**公理审计（实数输出）**：`gen_axiom_audit.py --check --dir` 通过；对 22 条 theorem/lemma 逐条 `#print axioms`，17 条依赖 `[propext, Classical.choice, Quot.sound]`，5 条不依赖任何公理（PO-18/PO-19/PO-20/PO-21 与补充定理）：

```text
'Oidc.fork_cannot_get_prod' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.main_can_get_prod' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.env_job_can_get_prod' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.legacy_wildcard_accepts_pr' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.tightening_changes_decision' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.revoke_then_deny' depends on axioms: [propext, Classical.choice, Quot.sound]
'Oidc.offline_path_ignores_revocation' does not depend on any axioms
'Oidc.no_cross_exchange' does not depend on any axioms
'Oidc.scoped_token_allows_own' does not depend on any axioms
'Oidc.expired_credential_denies' does not depend on any axioms
'Oidc.live_credential_usable' does not depend on any axioms
```

（完整 22 行输出可复跑 `lake env lean` 审计文件获得；此处贴出与责任覆盖相关的 11 行，其余 11 条同为 `propext, Classical.choice, Quot.sound`。）

### 8.1 充分性

| 义务 | 结论 | 依据 |
|---|---|---|
| fork PR 路径被拒 | 充分（模型内） | PO-01 + 旧策略反例 PO-09/PO-13 |
| 非 main 分支被拒 | 充分（模型内） | PO-06 + 旧前缀反例 PO-11 |
| audience/issuer 错配被拒 | 充分（模型内） | PO-04/PO-05 + 通配反例 PO-07/PO-08 |
| 吊销失效路径被拒 | 有条件 | PO-15/PO-16（依赖 A-05）；PO-18 披露离线反例 |
| 作用域被限 | 充分（模型内） | PO-19/PO-20/PO-21 |

### 8.2 覆盖性

| 义务 | 结论 | 依据 |
|---|---|---|
| 覆盖全部威胁向量 | 不成立 | 4/11 登记，7 条未建模（§9） |
| 不把清单比例当全量覆盖 | 成立 | measured=false；D-06 重建分母 |

### 8.3 可实现性

| 义务 | 结论 | 依据 |
|---|---|---|
| 模型元素可映射真实配置 | 成立（设计层） | issuer/audience/repo/sub 三编码均在云 STS 条件中可表达（A-01/A-02） |
| 真实部署已完成 | 不成立 | 存量策略未回读（D-01）；A-04/A-09/A-10 未验 |

### 8.4 无害性

| 义务 | 结论 | 依据 |
|---|---|---|
| 收紧策略不误杀合法 job | 成立（模型内） | PO-02（main）、PO-03（production）、PO-17、PO-20 见证 |
| 不隐藏失败路径 | 成立 | §3 失败路径 F3′/F4′/F5′ 均为 deny；PO-18 公开离线反例 |

### 8.5 非空虚

| 义务 | 结论 | 依据 |
|---|---|---|
| allow 与 deny 两侧都有见证 | 成立 | PO-02/PO-03/PO-17/PO-20 与 PO-01/PO-04/PO-06/PO-19 |
| 反例确有具体 claim | 成立 | PO-14（∃ 见证）、PO-07/PO-08/PO-09/PO-11 |

**证明结构**：

```mermaid
flowchart TD
  G[gate: issuer + audience + repo + subOk] --> S{sub 三编码}
  S -->|branch refs/heads/main| A1[allow: main]
  S -->|environment production| A2[allow: env]
  S -->|pull_request| D1[deny: PR]
  S -->|branch feature| D2[deny: feature]
  W[旧通配策略] --> W1[allow: PR 反例]
  P[prodPolicy] --> P1[deny: PR 反例对照]
```

## 9 覆盖性论证

**分母**：`vectors/oidc-threats.yaml` 共 11 条向量，版本 `0.1.0`，SHA-256 `94b324f8da71658af963a4a90b2806012e99085ec2404d982ca582e197561390`；建模 4 条、未建模 7 条，`measured=false`（meta.coverage 同值）。4/11 是“清单登记”比例，不是遥测覆盖率（红队 R7）。

| 向量 ID | 是否 modeled | out-of-scope? | 处理 | Owner（due） |
|---|---|---|---|---|
| V1-fork-pr-prod | true | 否 | PO-01/PO-09/PO-13 | security-architecture（2027-06-30） |
| V2-token-forward-leak | false | 是 | 未建模：DLP + 日志扫描，D-02 | secops（2027-02-28） |
| V3-aud-issuer-misconfig | true | 否 | PO-04/PO-05/PO-07/PO-08 | platform-security（2027-06-30） |
| V4-revocation-not-effective | true | 否 | PO-15/PO-16/PO-17/PO-18 | platform-security（2027-06-30） |
| V5-self-hosted-runner | false | 是 | 未建模：池隔离 + 镜像钉死，D-03 | platform-security（2027-03-31） |
| V6-cross-resource-exchange | true | 否 | PO-19/PO-20/PO-21 | platform-security（2027-06-30） |
| V7-oidc-provider-cache-clock | false | 是 | 未建模：provider 缓存/时钟，§14 触发器 | security-architecture（2027-03-31） |
| V8-trust-policy-drift | false | 是 | 未建模：季度回读 + IaC，D-01 | platform-security（2027-03-31） |
| V9-job-level-binding | false | 是 | 未建模：job_workflow_ref 复用，A-04/D-03 | security-architecture（2027-06-30） |
| V10-pull-request-target-injection | false | 是 | 未建模：触发语义评审，D-03 | security-architecture（2027-03-31） |
| V11-workflow-approval-bypass | false | 是 | 未建模：审批变更审计，A-10/D-04 | secops（2027-03-31） |

**V→PO 映射**：V1 → PO-01/PO-09/PO-13；V3 → PO-04/PO-05/PO-07/PO-08；V4 → PO-15/PO-16/PO-17/PO-18；V6 → PO-19/PO-20/PO-21。
**未覆盖口径**：清单只登记 id/modeled/source/reason，owner/due 由本表与 D-01..D-06 承接（threat-model 与 lanes 不重复登记）。
**复跑命令**：`python3 scripts/coverage.py --check --case examples/nonhuman-identity-oidc`。

## 10 反例尝试

| 类别 | 构造 | 结果 | 说明 |
|---|---|---|---|
| 取反主定理 | fork PR 用 pull_request sub 换取生产角色 | 收紧策略拒绝；旧仓库通配放行 | PO-01 与 PO-09/PO-13；证明“清退存量”是必要条件 |
| 取反主定理 | feature 分支 job 换取生产角色 | 收紧策略拒绝；旧前缀放行 | PO-06 与 PO-11 |
| 取反主定理 | audience 不符 token 换角色 | 收紧策略拒绝；aud=* 放行 | PO-04 与 PO-07 |
| 取反主定理 | 仿冒 issuer 同 sub token | 收紧策略拒绝；issuer 为空放行 | PO-05 与 PO-08 |
| 组合字段绕过 | `repo:*` + pull_request 组合 | 旧策略 allow | PO-09/PO-10；字段组合绕过单字段校验 |
| 组合字段绕过 | `refs/heads/*` + feature 组合 | 旧策略 allow | PO-11；与 PO-06 对照 |
| 失败开放 | 离线验签路径不查吊销台账 | 已吊销 token 仍放行 | PO-18；吊销依赖部署条件（A-05/D-04） |
| 旁路豁免 | 宣称“OIDC 一条路挡住全部” | 不成立 | 11 条中 7 条未建模；任何全称表述须带 7/11 披露 |
| 未尝试 | provider 缓存/时钟、并发吊销、TOCTOU、审批绕过、供应链 | 未执行 | 登记 V7–V11；不得把“未尝试”写成“已挡住” |

**R5 四类必测旁路的分析结论**：provider 缓存/时钟（V7）、策略漂移未审计（V8）、job 级绑定（V9）、pull_request_target 注入（V10）四类均未建模，但都已登记为向量并进入 §14 复审触发器；V8 的检测指标是“回读 diff 条数”，V10 的检测指标是“触发方式变更审计”。

## 11 证据

| ID | 证据 | 位置 | 类型 | 等级 | 独立性 | 日期（valid_until） | SHA-256 / 结果 |
|---|---|---|---|---|---|---|---|
| EV-01 | Lean 契约（真实 sub 三编码 + 旧宽策略） | lean/Contract.lean | 机器检查 | E2 | I1 | 2026-12-06（2027-06-30） | 5a3e6cf3415ebccca8da3d3e34925727271160a816017574e2a6f1015e78ae1d |
| EV-02 | Lean 证明 22 定理（21 PO + 1 补充） | lean/Proof.lean | 机器检查 | E2 | I1 | 2026-12-06（2027-06-30） | 87b6e0a7e24d2ef147d02ec6847ae39275b7662813026831271b6e707b5f32a0 |
| EV-03 | 公理审计（#print axioms，22 条） | gen_axiom_audit --check --dir | 机器检查 | E2 | I1 | 2026-12-06（2027-06-30） | propext/choice/quot；5 条无公理 |
| EV-04 | 覆盖清单（11 条人工选样，D-06） | vectors/oidc-threats.yaml | 机器检查 | E2 | I1 | 2026-12-06（2027-03-31） | 94b324f8da71658af963a4a90b2806012e99085ec2404d982ca582e197561390 |
| EV-05 | sub 真实三编码（ref / environment / pull_request） | GitHub Actions OIDC 文档 | 文档 | E1 | I1 | 2026-12-06（2027-03-31） | — |
| EV-06 | 云 STS 信任策略条件语法 | AWS/GCP 联合身份文档 | 文档 | E1 | I1 | 2026-12-06（2027-03-31） | — |
| EV-07 | 策略基线 128 条 / 96 条通配 | 迁移前策略清单 | 估计 | E0 | I0 | 2026-12-06（2027-01-31） | 未回读（D-01） |
| EV-08 | token 日志扫描 | 未部署 | 估计 | E0 | I0 | —（2027-02-28） | 未采集（D-02） |
| EV-09 | runner 隔离 / action 钉版本 | 未验证 | 估计 | E0 | I0 | —（2027-03-31） | 未采集（D-03） |
| EV-10 | 吊销演练 p90 | 未演练 | 估计 | E0 | I0 | —（2027-03-31） | 未采集（D-04） |
| EV-11 | 风险接受书签署 | 未签署 | 估计 | E0 | I0 | —（2027-01-31） | 未采集（D-05，A-12 为提案） |

**说明**：E0 估计行不附 SHA-256（未回读/未采集），与 E2 机器证据分列，避免把审计估计混进可复跑证据。

## 12 残余风险

| ID | 风险 | 影响 | 等级 | 现状 | 补偿 | 救济（追回/赔付/先例） | Owner | 触发条件 |
|---|---|---|---|---|---|---|---|---|
| RK-01 | 存量 96 条通配策略未清退 | fork PR/资格外分支可换生产角色 | 高 | E0 估计，未回读（EV-07） | 进入生产门拦截（D-01） | 无先例；赔付依赖云合同 SLA，未量化 | platform-security | 回读发现与估计不符或回读逾期 |
| RK-02 | token 经日志/artifact 外泄 | 凭证被转发复用 | 中高 | 未建模，未部署检测（EV-08） | DLP + 扫描（D-02） | 无先例；限额内自留（D-05 未签） | secops | 检测上线 30 天无样本或出现泄漏事件 |
| RK-03 | 自托管 runner 与 action 供应链 | CI 执行边界被占 | 中高 | 未验证隔离（EV-09） | 池隔离 + 镜像钉死（D-03） | 供应商赔付未约定；限额内自留 | platform-security | runner 镜像/进程基线变化 |
| RK-04 | 吊销生效未演练 | 泄露 token 存活超预期 | 中 | 目标 5 分钟，未实测（EV-10） | TTL 15 分钟兜底（D-04） | 不适用（预防/限损缺口） | platform-security | 演练 p90 > 15 分钟 |
| RK-05 | provider 缓存/时钟偏移 | 过期 token 仍被接受 | 中 | 未建模（V7） | 复审触发器 §14 | 供应商 SLA 未核对；未量化 | security-architecture | provider 公告或时钟偏移告警 |
| RK-06 | 策略漂移未审计 | 手工改回通配 | 中 | 未建模（V8） | 季度回读（D-01） | 无先例；限额内自留 | platform-security | 回读 diff 出现通配 |
| RK-07 | 覆盖分母为人工选样 | 覆盖率被高估 | 中 | curated-subset（D-06） | D-06 重建全量 | 不适用（治理缺口） | security-architecture | 全量导出可用或对外报数 |
| RK-08 | 风险接受书未签 | 无限额接受依据 | 中 | E0 提案（EV-11，D-05） | 未签前限额不生效 | **missing**：无赔付来源与限额，救济依据缺失 | 平台/基础设施安全负责人 | 2027-01-31 前未签署 |

## 13 结论

| 维度 | 值 | 说明 |
|---|---|---|
| claim_status | conditional | 模型内成立 + 未覆盖/未回读依赖 |
| decision | go-with-controls | O2 目标形态，先 O1 灰度 |
| decision_grade | A | 不满足 S 档（见 §13.1） |
| deficit | D-01..D-06 | 6 项未关闭 |
| 信任根 | GitHub OIDC issuer + 云 STS audience + sub 三编码 | 不依赖共享密钥 |
| 声明 | 不宣称系统整体安全 | 未覆盖 7/11 与 E0 假设如实披露 |

### 13.0 制度信任根与七环（治理型保证）

| 制度四问 | 回答 | 证据 / 状态 |
|---|---|---|
| 规则可执行？ | 信任策略按 issuer+aud+sub 三编码判定，由云 STS 执行；收紧后 prodPolicy 在模型内拒绝越权 | PO-01/PO-04/PO-05/PO-06；A-01/A-02 E1 |
| 证据可采信？ | 模型有 Lean 机器检查；策略现状是审计估计（E0，未回读），检测/演练未部署 | EV-01..EV-06（E2/E1）；EV-07..EV-11（E0） |
| 处置可落地？ | 撤销/轮换目标 5/30 分钟，吊销演练未做 | D-04；EV-10（E0） |
| 损失可承担？ | 单起 ¥150 万、年 ¥400 万（E0 提案，D-05 未签，签前不生效） | A-12；`meta.acceptance` |

**七环状态（F1 主导；F3/F4 次要）**：预防/准入=OIDC 三编码绑定（模型内成立）；限损=15 分钟 TTL＋资源白名单（PO-19）；发现=云审计异常换取告警（D-02 未部署，**missing**）；归因=云审计事件＋sub 关联（A-08 E1，覆盖率未演）；处置=吊销台账＋回滚（D-04 未演练，partial）；救济=风险接受书未签（D-05，**missing**）；改进=季度回读与复审（D-01/D-06）。F3/F4 的钓鱼/接管场景不在本层阻断，只靠发现与吊销兜底，不得写「不会被骗/不会误操作」；发现与救济两环断开，故决策只能「可灰度、不可进生产」。

### 13.1 A→S 升级验收清单

| 项 | 验收条件 | 当前状态 | 证据指针 / 复跑命令 | Owner | due | closing evidence |
|---|---|---|---|---|---|---|
| S1 | claim_status=proved | 未满足（conditional） | decision 机器行 | 安全委员会 | 2027-06-30 | 关闭 D-01..D-06 后重评 |
| S2 | decision_grade=S | 未满足（A） | meta.decision_grade | 安全委员会 | 2027-06-30 | S3–S9 全部满足 |
| S3 | Lean 全量 + statements.lock | 部分（子项目不要求 lock） | `gen_axiom_audit --check --dir` | security-architecture | 2027-06-30 | 升级为仓库级 Lean 资产 |
| S4 | coverage.measured=true 且 modeled==total | 未满足（measured=false） | `coverage.py --check --case` | security-architecture | 2027-06-30 | D-06 重建分母 |
| S5 | out_of_scope 为空 | 未满足（7 条） | meta.coverage.out_of_scope | security-architecture | 2027-06-30 | V2/V5/V7–V11 升格建模 |
| S6 | E0 假设清零 | 未满足（5 条） | §7 证据等级列 | secops / platform-security | 2027-06-30 | EV-08..EV-11 采集 |
| S7 | 独立评审 I≥I2 | 未满足（I1） | review.md §1 | 安全委员会 | 2027-06-30 | 非作者评审 + COI 复核 |
| S8 | 回读实测替代审计估计 | 未满足（未回读） | EV-07 | platform-security | 2027-01-31 | 128/96 实测清单 |
| S9 | 吊销演练实测 | 未满足（未演练） | EV-10 | platform-security | 2027-03-31 | p90 ≤ 15 分钟记录 |

### 13.2 净收益与目标达成

| 原始威胁路径 | 不做（现状） | 本方案（O2） | 净收益判定 |
|---|---|---|---|
| fork PR 冒用生产角色 | 旧通配策略可放行（PO-09） | 收紧后拒绝（PO-01/PO-13） | 正 |
| 非 main 分支冒用 | 旧前缀策略可放行（PO-11） | 拒绝（PO-06） | 正 |
| aud/issuer 放宽 | 通配/空 issuer 可放行（PO-07/PO-08） | 拒绝（PO-04/PO-05） | 正 |
| 跨资源换取 | 白名单过宽可换 | 白名单拒绝（PO-19） | 正 |
| 吊销失效 | 离线路径不查账（PO-18） | 台账 + 全路径查账（PO-16，依赖 A-05） | 正（依赖 D-04） |

| 目标 | 达成状态 | 依赖 |
|---|---|---|
| fork PR 冒用被挡 | 模型内达成 | PO-01/PO-09/PO-13；存量清退 D-01 |
| 非 main 分支被挡 | 模型内达成 | PO-06/PO-11；前缀清退 D-01 |
| aud/issuer 放宽被挡 | 模型内达成 | PO-04/PO-05 |
| 吊销即失效 | 部分达成 | PO-16 + D-04 演练、A-05 |
| 作用域受限 | 模型内达成 | PO-19/PO-20/PO-21 + D-01 回读 |

| 结构性不可达 | 说明 | 承接 |
|---|---|---|
| token 外泄 | OIDC 不消除凭证在传输通道被读走 | D-02（DLP + 扫描） |
| runner 被占 | 属主机与 action 供应链完整性 | D-03（池隔离 + 钉版本） |
| 策略漂移 | 静态模型只证明“给定策略”的判定 | D-01（季度回读 + IaC） |
| 覆盖不足 | 4/11 是人工选样子集 | D-06（重建分母） |

## 14 复审条件

- 回读出现 aud 通配、空 issuer 或通配 sub 与 §5 估计不符 → 立即复评并回退 O1。
- 季度吊销演练披露吊销生效 p90 超过 15 分钟 → TTL 下调到 5 分钟并重跑演练。
- GitHub sub 格式/云 STS 条件语法变更，或 A-02 的 immutable 格式变化 → 重验 A-01/A-02/A-03。
- token 泄漏检测上线 30 天无真实样本 → 检测视为未部署，不得计入缓解。
- provider 缓存/时钟（V7）、策略漂移（V8）、job 级绑定（V9）、pull_request_target 注入（V10）、审批弱化（V11）任一出现真实事件或配置变更 → 重新评估是否升格建模。
- 覆盖分母重建（D-06）完成或 A-12 风险接受书（D-05）签署 → 重新计算覆盖率/限额并复审本证书。
