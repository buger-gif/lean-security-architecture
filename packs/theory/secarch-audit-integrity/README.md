# secarch-audit-integrity —— 审计日志完整性理论包

`secarch-audit-integrity` 用 Lean 4 区分审计日志的两种"一致"：**本地自洽**
（日志与本地锚点相等）与**外部锚定**（日志与锚点都等于包外发布的 `published`）。
它证明本地自洽单独使用时不保完整性，外部锚定能检出"日志与本地锚点一起被改写"。

| 项 | 值 |
|---|---|
| 包 id | `secarch-audit-integrity` |
| Lean 包名 / 命名空间 | `SecarchAuditIntegrity` |
| 版本 | `0.1.0` |
| 许可 | MIT |
| 格式版本 | 定理包格式 v1.3（`SecarchCore.formatVersion = "1.3"`） |
| 评审日期 | 2026-12-05 |
| 依赖 | `SecarchCore`（`packs/core`），Lean 4.36.0，**不依赖 Mathlib** |
| 入口 | `SecarchAuditIntegrity.lean`；公理审计入口 `Audit.lean` |

## 1 范围（证明了什么）

| # | 条目 id | 定理（`SecarchAuditIntegrity.*`） | 结论 |
|---|---|---|---|
| 1 | `audit.local-self-consistent` | `local_self_consistent` | 任意日志与其自身锚点满足本地一致性 |
| 2 | `audit.local-rewrite-undetected` | `local_rewrite_undetected_wrong` | 日志与本地锚点一起改写后，本地校验仍通过而内容已变 |
| 3 | `audit.external-anchor-detects-rewrite` | `external_anchor_detects_rewrite` | 本地自洽且日志 ≠ published ⇒ 锚点 ≠ published，外部锚定可检出 |

第 2 条的 `co_located_anchor_rewrite_undetected` 说明"同处一地的锚点"没有区分力；
`audit_anchor_only_discriminates` 说明只比较锚点、不比较日志仍不够。

## 2 建模（`Model.lean`）

* `LogEntry := Nat`（真实实现里是事件摘要）；`Log := List LogEntry`。
* `Store{entries : Log, anchor : Log}`：本地日志 + 本地锚点（链头/摘要）。
* `storeOk s := s.entries = s.anchor`：本地一致性。
* `localRewrite s es := {entries := es, anchor := es}`：攻击者同时改写日志与本地锚点。
* `externallyAnchored s published := s.entries = published ∧ s.anchor = published`：
  外部锚定要求两个观测点都对齐包外发布值。

## 3 前提与 TCB

* `A-LOG-model`（hypothesis）：Store 只有有限日志与本地锚点；本地校验只比较两者。
* `A-LOG-cfg`（config）：`published` 由包外可信通道发布，验证者读取的 `published`
  未被本地攻击者改写；外部锚定同时比较 entries 与 anchor。
* `A-LOG-tm`（hypothesis）：攻击者可重写本地日志与本地锚点，不能重写 `published`。

TCB：Lean 4 内核、观测模型、`published` 的发布通道与读取路径。**不建模**哈希函数、
签名、Merkle 树、日志存储介质与并发；因此本包不声称密码学意义上的防篡改，
只声称"外部锚定相对本地自洽多检出了什么"。

## 4 不覆盖（excludes）

* 哈希/签名/Merkle 树等原语的强度、实现与密钥管理；
* 日志存储介质、写入原子性、崩溃恢复、并发；
* 锚点发布通道的可信度、可用性、时钟同步；
* 日志内容语义、保留周期与合规要求；
* 审计告警、取证与响应流程。

## 5 构建与审计

```bash
cd packs/theory/secarch-audit-integrity
export PATH="$HOME/.elan/bin:$PATH"
lake build
lake env lean Audit.lean
python3 ../../scripts/check_packs.py --pack packs/theory/secarch-audit-integrity
```

## 6 引用

引用串：`secarch-audit-integrity@0.1.0#<entry-id>`。本包是**候选理论包**，尚未达到
"≥2 个适配器消费"的发布门槛，对外引用须等包 tag 与消费者登记。

公开参考：RFC 6962 (2013) Certificate Transparency；NIST SP 800-92 (2006)
Guide to Computer Security Log Management；ISO/IEC 27001:2022 A.8.15；
OWASP Logging Cheat Sheet (2021)。
