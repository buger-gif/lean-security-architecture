# QwenWork 普通版 / 企业标准版 / 企业旗舰版 Agent 安全设计（可复跑）

本示例对 QwenWork 桌面 Agent 2.4.4 的三套安全设计做 model-level 评审：普通版（本地开关 + 内置规则）、企业标准版（后台策略 + 强制沙箱 + 三类日志）、企业旗舰版（自定义 Starlark、敏感规则、可信设备、Hooks、AI 日志），回答「能否作为企业桌面 Agent 基座、边界在哪」。

**HTML 工作台**：[reports/qwenwork-desktop-agent-security.html](../../reports/qwenwork-desktop-agent-security.html) · 决策 / 权衡 / 旁路 / 治理 / 证据 / 原文 六条阅读路径，由 `decision.md`、`tradeoff.md`、`decision-matrix.md`、`threat-model.md`、`lanes/*.md` 与 `meta.json` 生成（`scripts/render_case_report.py`），GitHub Pages 直接可看；源文件仍是唯一事实来源，HTML 仅做排版与汇编。

## 来源与声明

- 观察对象：QwenWork 桌面客户端 2.4.4（build 26120201，macOS arm64 公开分发包），结论来自对 `app.asar`、内嵌 Qwen Code runtime、策略 schema 与公开文档的静态阅读。
- 公开文档：[docs.qwenwork.cn](https://docs.qwenwork.cn)（隐私与安全、电脑操控、企业安全中心、日志审计等；访问 2026-12-06）。
- 与本项目/厂商无隶属或背书关系；不包含厂商内部资料、密钥、租户数据或个人数据。
- 这是设计评审，不是渗透测试、代码审计或认证结论；模型未与代码绑定（无 refinement），等级上限 L2。

## 复跑

```bash
(cd examples/qwenwork-desktop-agent-security/lean && lake build)
./scripts/check.sh --case examples/qwenwork-desktop-agent-security
python3 scripts/coverage.py --case examples/qwenwork-desktop-agent-security   # 14/18 与清单 SHA-256
python3 scripts/report_metrics.py --budget examples/qwenwork-desktop-agent-security/decision.md
```

## 读法

先读 `decision.md`（一页决策 + 安全六问），再看 `proof-certificate.md` 的 16 条证明义务与反例；`threat-model.md` 给出信任边界与 18 条攻击路径，`assumptions.md` 是假设账本，`lanes/` 是五线记录。

> **格式注记（迁移窗口）**：本案例为旧格式——`decision.md` 无 §0 表，结论状态见 `decision.md:9`；新口径 ⑬–⑱ 不适用（迁移），复核见 `references/review-checklist.md` 迁移注记。

## 关键边界

三版共用同一个本地客户端执行策略；企业版增加的是治理、日志、设备与 Hooks，不是把执行面搬出用户电脑。auto 模式的 QXC 限制「工作区外写」，但允许读工作区、出站网络默认开放；内置命令规则只有 2 条（危险命令/提权）。标准版 schema 把自定义 `rules` 擦除，因此「后台配了禁止外发」不等于客户端执行。旗舰版可自定义规则，但 Hooks/审查 fail-open、profile 无签名、AI 日志只到元数据。

因此案例给 `go-with-controls`，不是「旗舰版更安全」：中敏场景需要受管设备 + 出口网关 + 终端补偿；高敏场景需要 VM/云电脑 + 出站白名单 + DLP。

## 文件

| 文件 | 内容 |
|---|---|
| `decision.md` | 一页决策：结论、六问、选项、条件、旁路面、挑战日志 |
| `proof-certificate.md` | 16 条 PO、假设、覆盖、反例、结论卡 |
| `threat-model.md` | 资产、信任边界、18 条向量 |
| `vectors/qwenwork-threats.yaml` | 覆盖清单（带版本与 SHA-256） |
| `assumptions.md` | 假设账本与失效代价 |
| `lanes/` | 逻辑/攻击/证据/运维/治理五线 |
| `lean/` | Contract + Proof，`lake build` 可复跑 |

## 限制

- 未在真实企业租户回放 18 条向量；标准版 `.strip()` 需租户实测确认。
- 未做网络抓包、端点遥测、红队；响应数字是目标值，不是实测值。
- 未评估审查模型效果、Hooks 真实可用性、敏感检测器绕过率。
- 结论有效至 2027-06-30；产品版本/策略 schema/网络默认值变更即重评。
