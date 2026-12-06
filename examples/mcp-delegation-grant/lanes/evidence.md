# 证据线

## 证据分级

E2：机器检查，可复现（`lake build`、`#print axioms`、`gen_axiom_audit.py`、`coverage.py --check`、`report_metrics.py --budget`）。E1：代码/配置/公开文档阅读（MCP 2025-06-18 规范、参考实现）。E0：未测、未验证（流量回放、真实 Server 兼容性、运营假设）。

## 为什么不是 E3

E3 需要生产流量与真实攻击样本的实测拦截率；本 case 没有可用流量回放数据（measured=false），也没有实现级 refinement，因此最高只到 E2，结论等级为 B、decision 只能 pilot。

## 可复现命令

- `cd examples/mcp-delegation-grant/lean && lake build`（15 条定理编译通过）。
- `python3 scripts/gen_axiom_audit.py --check --dir examples/mcp-delegation-grant/lean`（静态扫描与审计）。
- `python3 scripts/coverage.py --check --case examples/mcp-delegation-grant`（覆盖一致性，4/10）。
- `python3 scripts/report_metrics.py --budget examples/mcp-delegation-grant/decision.md examples/mcp-delegation-grant/proof-certificate.md`（文档预算）。

## 证据缺口

E0 项共 8 条（A-01–A-08，对应 D-01–D-08）；另有 D-09 净收益未测量。红队 payload 回放（计划 50 条）与误拦率测量未做；Server 侧 aud 校验实现只做了抽样阅读，没有逐家核查；无独立评审与具名接受人签署。

## 结论

模型内证据为 E2，模型外证据以 E0 为主；不把任何 E0 写入已证明范围，这是 claim_status=conditional、grade=B、decision=pilot 的原因。
