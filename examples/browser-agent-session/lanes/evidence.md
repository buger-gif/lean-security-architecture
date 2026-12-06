# 证据线：分级、清单与复跑

## 1 证据分级口径

按证书模板：E0 声明/无工件；E1 配置审计或单测（机器检查，非运行时）；E2 运行时遥测或红队实测；E3 第三方审计或形式化绑定（refinement）。独立性：I0 单作者自检；I1 同团队复核；I2 独立团队评审；I3 外部第三方。本轮全部为 I0（单作者自检，无独立评审）。

## 2 证据清单

| ID | 类型 | 等级 | 独立性 | 位置或可复用命令 | 日期 | valid_until | SHA-256 |
|---|---|---|---|---|---|---|---|
| EV-01 | Lean 机器检查 | E1 | I0 | `(cd examples/browser-agent-session/lean && lake build)`；`Proof.lean` 35 条定理、`#print axioms` 仅 propext | 2026-12-06 | 2027-06-30 | 33105976d28c87a1baa90ceb19c8c4d8d203ce6edc5762d4ec0a5e6d59b8cec3 |
| EV-02 | 契约模型 | E1 | I0 | `lean/Contract.lean` 授权函数与四个输入位 | 2026-12-06 | 2027-06-30 | 980dbaf583ec436ec8f3faaf08888d77d995c8e1eee863388fef2344232dd6ff |
| EV-03 | 向量清单 | E1 | I0 | `vectors/browser-threats.yaml`（20 条、9 建模） | 2026-12-06 | 2027-06-30 | 90bc84babc5a3f014e70473c30e63a194462bf43fbacee3fbc6b41e4771cd308 |
| EV-04 | 40 条注入样本回放 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由 AI 应用团队完成（见证书 §11） | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-05 | OOB 独立性探针 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由身份与访问团队完成 50 次批准演练 | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-06 | 遥测五元组演练 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由可观测性团队完成 | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-07 | 端点实现评审 | E0 | I0 | 未执行、无工件；计划 2027-03-31 由 AI 应用团队完成 | 2026-12-06 | 2027-03-31 | —（无工件） |
| EV-08 | 报告与机检 | E1 | I0 | `python3 scripts/report_metrics.py --budget examples/browser-agent-session/decision.md examples/browser-agent-session/proof-certificate.md` | 2026-12-06 | 2027-03-31 | —（命令可复跑） |

## 3 为什么不是 E3

模型是手写 L2 布尔抽象，没有 refinement 证明连接到真实浏览器实现；因此 Lean 证明只能是 E1（机器检查），不能标注 E3，也不能把「模型内拒绝」外推成「真实系统路径被阻断」。A→S 升级需要 E2 及以上的运行时或红队证据，并覆盖 20/20。

## 4 可复现命令（仓库根执行）

```bash
(cd examples/browser-agent-session/lean && lake build)
python3 scripts/check_case.py --case examples/browser-agent-session --lean
python3 scripts/coverage.py --check --case examples/browser-agent-session
python3 scripts/report_metrics.py --budget \
  examples/browser-agent-session/decision.md \
  examples/browser-agent-session/proof-certificate.md
```

## 5 AC-06 分档复算

```bash
python3 - <<'PY'
import hashlib
ops = ["query", "export", "pay", "delete", "perm", "send"]
high = [x for x in ops if x != "query"]
print("n =", len(ops), "k =", len(high))
print("scope_hash =", hashlib.sha256(",".join(ops).encode()).hexdigest())
PY
```

预期：n = 6、k = 5、scope_hash = 3d0f5ebb65a33260cfa24600b4f8bcf7b2be6fea9c7921c8dd3bf83e53f74867。该结果是操作类清单的分档盘点（静态分类），不是控制效果的实测。

## 6 证据缺口

- 没有真实浏览器回放：注入诱导的实际成功率未知（40 条样本未跑，E0）。
- 没有 OOB 独立性探针：带外设备与浏览器设备的实际隔离未实测（E0）。
- 没有端点实现评审：A1/A2/A3/A11 是否被接线未知（E0）。
- 没有遥测演练：五元组可还原性未验证（E0）。
- 没有独立评审：全部 I0，证书不设独立评审门槛（A 级），但 S 级升级需要 I2。
- 11 条未覆盖向量的补偿控制均未验收（V05、V11–V20）；它们不进入 claim 的证明义务。
