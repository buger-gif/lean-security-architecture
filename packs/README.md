# packs/ — 标准安全定理包

本目录按 `SPEC.md` 编制可复用的安全分析定理包：定理统一为

```text
MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers ⇒ Invariant
```

实现层 RCE/内存破坏/解析器漏洞不在模型内（`MechanismCorrect` 是适配器登记的未证前提）；
密码学原语按基础假设处理，唯一硬要求是算法可更换。

## 分区

| 目录 | 内容 |
|---|---|
| `core/` | 公共语言：迁移系统、威胁模型、witness 与组合定理 |
| `theory/` | 理论包：机制契约 + 不变量（`secarch-isolation`、`secarch-mediation`、`secarch-capability`、`secarch-trust-boundary`、`secarch-hook`、`secarch-canonicalization`、`secarch-identity-binding`、`secarch-audit-integrity`） |
| `adapters/` | 适配器：真实组件 + 版本门槛 + 配置匹配 + 前提登记（container / k8s / gateway / identity / agentplugin） |
| `scenarios/` | 场景包：具体威胁向量 + 覆盖定理 + 端到端结论 |
| `scripts/` | 检查器与生成器（`check_packs.py`、`gen_pack_lock.py` 等） |

## 快速验证

```bash
export PATH="$HOME/.elan/bin:$PATH"
python3 packs/scripts/check_packs.py --pack packs/core
python3 packs/scripts/check_packs.py --all
```

或根目录 `python3 packs/scripts/check_packs.py --all`。

## 公开边界

`packs/` 随公开 skill 发布，只包含公开开源项目与标准；内部真实部署的组件版本、
配置快照与威胁表不随本目录发布。

## 状态

- 格式版本 v1.3；
- `packs/core` 已完成并入 CI；
- 理论/适配器/场景包按波次并行编制，完成后登记到 `references/theorem-pack-catalog.md`。
