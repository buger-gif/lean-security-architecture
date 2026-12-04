# k8s-admission · O1 最小改动（Minimal Change）选项卡

## 1. 机制（做什么）

在既有准入控制点（kube-apiserver 的 ValidatingAdmissionPolicy 链）增加一条 strict 静态校验：对 6 条 modeled 向量对应字段（privileged、hostIPC、hostPID、hostNetwork、hostPathRoot、runAsUser=0/runAsNonRoot=false）直接拒绝；不新增组件、不改变信任边界与数据流。12 条 unmodeled 向量不做任何登记或运行期补偿。

改动清单：

1. 新增 ValidatingAdmissionPolicy + Binding，`Deny` 语义，匹配生产命名空间（默认拒绝、命名空间白名单例外）。
2. 策略对象纳入 GitOps 仓库，走既有审批与发布流程。
3. 审计事件沿用既有准入审计，不新增规则与台账。

## 2. 收益

- 覆盖向量：6 条 modeled（k8s-001 至 k8s-006），与资产库模型 `strict_blocks_all_modeled_vectors` 对应（资产库定理，仅清单口径）。
- 相对 O0 的改进：6 条声明式逃逸配置从“事后可见”变为“准入即拒”，且拒绝事件可审计。
- 保留的既有能力：不改变发布路径、不动运行时组件、不引入新故障点。

## 3. 成本

| 项 | 量级 | 说明 |
|---|---|---|
| 工程 | 2–3 人日（估算） | 策略对象与 GitOps 流程 1–2 人日；staging 验证 1 人日 |
| 上线 | 常规变更窗口 | 可随常规发布；无需新组件 |
| 运维 | 低 | 沿用既有告警，无台账负担 |
| 回退 | 低 | 删除/回退策略对象即可；已拒绝工作负载需按新策略改造 |

## 4. 前置条件

| 前置条件 | Owner | 验证方式 | 缺失后果 |
|---|---|---|---|
| 集群版本支持 ValidatingAdmissionPolicy | platform-security | 版本检查 + dry-run | 策略不生效，6 条 modeled 无强制点 |
| 命名空间白名单与 key 值约定 | platform-security | 白名单评审 | 误拒平台关键组件 |
| 策略对象 GitOps 受保护分支 | sre-runtime | 分支权限抽查 | 策略可被静默改写 |

## 5. 证据

- 模型内证明：资产库 `strict_blocks_all_modeled_vectors`、`strict_no_escape`（参考，仅 6 条 modeled；不绑定本集群）。
- 模型外证据：staging 注入 6 条 modeled 请求应全部被拒（计划 E-4，当前 E0）。
- **已知盲区**：只防 6 条声明式配置；对 12 条 unmodeled 完全无登记与补偿；无例外台账，命名空间标签/手工豁免可旁路；运行期漂移（ephemeral container、resize）不覆盖；fail-open 未验证。

## 6. 残余风险

| 风险 | 是否被本方案覆盖 | 说明 |
|---|---|---|
| 12 条 unmodeled（capabilities、seccomp、hostPort、SA token、供应链等） | 否 | 无承担控制登记，无 Owner；实际风险与 O0 相同 |
| 豁免/命名空间标签旁路 | 否 | 无台账、无双签、无到期 |
| fail-open | 否 | 未验证失败语义 |
| 运行期漂移 | 否 | 无运行时不变量校验 |

## 7. Kill criterion（可证伪）

若 staging 注入测试中，12 条 unmodeled 向量里的关键组合（如 `capabilities: SYS_ADMIN` + 镜像 setuid、ephemeral container、hostPort 暴露）在 O1 下至少 2 条能在无承担控制的情况下取得节点级或同等敏感访问，则 O1 覆盖不足，应淘汰作为上线方案。该条件可用 staging 注入 + 审计观测直接证伪。

## 8. 结论

- 适合作为：`pilot`（预演 6 条 modeled 的强制拒绝），不适合作为最终上线方案。
- 何时应升级到 O2：当组织要求 12 条 unmodeled 必须有 Owner/承担控制/台账，或出现任一 unmodeled 向量的生产事件。
- 对应 `meta.json` 中的 decision：`pilot`（条件性）。
