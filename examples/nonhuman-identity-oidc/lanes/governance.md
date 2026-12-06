# 非人身份 OIDC 工作负载信任评审 · V5 治理线（Governance Lane）

## 1 归属与签字

| 项 | 内容 |
|---|---|
| 决策人 | 安全委员会（带控制评审通过，条件见 decision 页 §5） |
| 验收/签字人 | 平台/基础设施安全负责人：签风险接受限额（A-12，**E0 提案，尚未签署，D-05**）；security-architecture：证书与策略口径 |
| 执行 Owner | platform-security（策略回读/改写、runner 隔离）、secops（检测、演练） |
| 复核 | 季度复审 2027-03-31；证书有效期 2027-06-30 |
| 评审独立性 | 自评审 I1（AI 辅助已披露）；非作者独立评审未执行（A 档不设门槛） |

## 2 风险接受限额

- 单起损失 ≤ ¥150 万；年累计 ≤ ¥400 万（E0 提案，随保险与业务规模复核；**未签署前不生效**，D-05）。
- 超出限额：立即暂停 O2 迁移、回到 O1 + 人工冻结角色，并提交安全委员会重新评估。
- 接受项：平台侧信任策略不透明、0-day、紧急热修通道由云审计与出口 DLP 补偿监测（写进证书 §12 与 meta.adaptive.acceptance）。

## 3 例外与变更流程

1. 任何信任策略变更走 PR + 安全评审；新增 `*` 通配需安全架构书面例外并登记到期日。
2. 新增依赖方（新 audience）须更新白名单、加回读校验，并在证书 §14 复审条件中追加。
3. 决策变更（如从 go-with-controls 退回 pilot）追加新 ADR，不改写历史。
4. 覆盖分母（人工选样 11 条，D-06）在对外引用覆盖率或升 S 前必须按 CMDB/IAM/CI/网关清单重建。
5. 覆盖清单变化（新增/关闭向量）须同步 `vectors/oidc-threats.yaml`、`meta.json` 覆盖数字与证书 §9，并复跑 `coverage.py --check`。

## 4 四方一致性（签字前逐项核对）

| 维度 | meta.json | 证书结论卡与 §13 维度表 | decision.md 机器行 | 本文件 |
|---|---|---|---|---|
| claim_status | conditional | conditional | claim_status = conditional | §1/§2 一致 |
| decision | go-with-controls | go-with-controls | decision = go-with-controls | §2 一致 |
| decision_grade | A | A | decision_grade = A | §1 一致 |
| 覆盖 | 4/11，未覆盖 7 条 | 4/11，未覆盖 7 条 | 未覆盖 7/11（点名对象） | §3 一致 |
| 到期 | deficit due ≤2027-03-31；acceptance expiry 2027-06-30 | 有效期 2027-06-30 | 有效至 2027-06-30 | §1/§2 一致 |
| 未覆盖清单 | V2/V5/V7/V8/V9/V10/V11 | 同左 | 同左 | 同左 |

## 5 审计卡口

- 云审计：换取事件元数据保留 ≥180 天（A-08），季度对账。
- 策略回读：季度回读 128 条策略并 diff，输出存档。
- 演练记录：吊销、禁用策略、回滚三段计时存档（D-04）。
- 缺陷闭环：deficit D-01–D-06 关闭证据必须可复跑；关闭后复审档位——升 S 需 modeled==total＞0、out_of_scope 为空、coverage 实测、独立评审（I≥I2），缺一不可。

## 6 结论表述底线

对外表述为「在声明的模型、条件与版本下通过检查与验证」，禁止写成「系统整体安全」或「部署后无法被绕开」；模型外风险按 [../proof-certificate.md](../proof-certificate.md) §12 接受。决策页与证书冲突时以证书 §13 与 meta.json 为准并即时修正。
