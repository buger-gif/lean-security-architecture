# 非人身份 OIDC 工作负载信任评审 · V3 证据线（Evidence Lane）

## 1 证据等级口径

- **E2**：机器检查，可复跑（`lake build`、`gen_axiom_audit.py --check`、`coverage.py --check`）。
- **E1**：公开文档或配置语义，可抽样回读。
- **E0**：未实测、未回读，必须进入 deficit 并使主张保持 conditional。
- **独立性**：I0 作者自评；I1 AI 辅助且披露；I2 非作者评审或独立复跑。本 case 全部为 I0/I1，无非作者独立评审。

## 2 证据台账

| 证据 | 等级 | 独立性 | 采集命令 / 位置 | 日期 | valid_until | SHA-256 |
|---|---|---|---|---|---|---|
| Lean 模型（真实 sub 三编码 + 旧宽策略） | E2 | I1 | `lean/Contract.lean`；`lake build` | 2026-12-06 | 2027-06-30 | `5a3e6cf3415ebccca8da3d3e34925727271160a816017574e2a6f1015e78ae1d` |
| Lean 证明 22 定理（21 PO + 1 补充） | E2 | I1 | `lean/Proof.lean`；`lake build` | 2026-12-06 | 2027-06-30 | `87b6e0a7e24d2ef147d02ec6847ae39275b7662813026831271b6e707b5f32a0` |
| 公理审计 | E2 | I1 | `python3 scripts/gen_axiom_audit.py --check --dir examples/nonhuman-identity-oidc/lean` | 2026-12-06 | 2027-06-30 | 运行时生成 |
| 覆盖分母（11 条人工选样子集，D-06） | E2 | I1 | `python3 scripts/coverage.py --check --case examples/nonhuman-identity-oidc` | 2026-12-06 | 2027-03-31 | `94b324f8da71658af963a4a90b2806012e99085ec2404d982ca582e197561390` |
| OIDC sub 真实三编码（ref / environment / pull_request） | E1 | I1 | GitHub Actions OIDC 公开文档 + 可复跑核对清单（样本哈希待补）；访问 2026-12-06 | 2026-12-06 | 2027-03-31 | — |
| 云 STS 信任策略条件 | E1 | I1 | AWS/GCP workload identity federation 公开文档；访问 2026-12-06 | 2026-12-06 | 2027-03-31 | — |
| 策略基线 128 条 / 96 条通配 | E0 | I0 | 迁移前策略清单（未回读） | 2026-12-06 | 2027-01-31 | 未采集 |
| token 日志扫描 | E0 | I0 | 未部署（D-02） | — | — | — |
| runner 隔离 / action 钉版本 | E0 | I0 | 未验证（D-03） | — | — | — |
| 吊销演练 p90 | E0 | I0 | 未演练（D-04；目标 5 分钟，与 MTTC 60 分钟=检测 15+处置 45 分开统计） | — | — | — |
| 风险接受书签署 | E0 | I0 | 未签署（D-05，A-12 为提案） | — | — | — |

## 3 复跑

```bash
cd examples/nonhuman-identity-oidc/lean && lake build && cd ../../..
python3 scripts/gen_axiom_audit.py --check --dir examples/nonhuman-identity-oidc/lean
python3 scripts/coverage.py --check --case examples/nonhuman-identity-oidc
python3 scripts/report_metrics.py --budget examples/nonhuman-identity-oidc/decision.md \
  examples/nonhuman-identity-oidc/proof-certificate.md
```

期望输出：`Build completed successfully (6 jobs)`、`axiom audit: OK`（22 条 theorem/lemma）、`OK: coverage --check (0 measured, 1 unmeasured)`（measured=false，故不做 measured 匹配；4/11 与清单一致性由 check.sh 与人工核对）、`budget check passed: 2 file(s)`。

## 4 缺口

E0 证据全部登记在 `meta.json` 的 deficit（D-01–D-06）与证书 §12；证据过期（valid_until 2027-03-31 之后的条目）须在复审前刷新，否则支撑结论的 E1 降级、主张保持 conditional。覆盖 4/11 中未覆盖 7 条（V2/V5/V7/V8/V9/V10/V11）是证据缺口而不是已证事实。详见 [../proof-certificate.md](../proof-certificate.md) §9/§11。
