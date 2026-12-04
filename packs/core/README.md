# secarch-core — 核心定理包

`secarch-core` 是所有安全定理包共用的公共语言层，不含任何具体机制：

- `SecarchCore/Standard.lean`：定理包格式 v1.3 的元数据结构（包清单、条目、前提账本、版本约束）；
- `SecarchCore/Basic.lean`：迁移系统 `Reachable` / `Invariant` 与归纳规则；
- `SecarchCore/Threats.lean`：威胁向量 `ThreatVector` / `Captured` / `ThreatModelCovers` 与攻击闭包定理；
- `SecarchCore/Companions.lean`：非空虚与区分力 witness；
- `SecarchCore/Pack.lean`：本包条目清单。

## 三条上层包如何使用 core

```lean
-- 理论包：定义机制契约与不变量
import SecarchCore
namespace SecarchIsolation
-- Mechanism / Config / MechanismCorrect / ConfigMatches
-- 条目定理形状：
--   (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
--   (hCover : ThreatModelCovers M.step tm) ⇒ Invariant ...
end SecarchIsolation
```

- 理论包（`packs/theory/*`）只依赖 core；
- 适配器（`packs/adapters/*`）依赖 core + 对应理论包，绑定真实组件版本/配置；
- 场景包（`packs/scenarios/*`）依赖 core + 理论包 + 适配器，组合出端到端结论。

## 定理形状与边界

- 所有安全结论都是条件式：`MechanismCorrect ∧ ConfigMatches ∧ ThreatModelCovers ⇒ Invariant`；
- `MechanismCorrect` 不被证明，是适配器登记的 transfer premise（带 owner、证据、失效后果、有效期）；
- 实现层 RCE/内存破坏/解析器漏洞不在模型内；证明书必须写明；
- 密码学原语按基础假设（`primitiveAssumption`）登记；唯一硬要求是算法可更换。

## 构建

```bash
export PATH="$HOME/.elan/bin:$PATH"
lake build
lake env lean Audit.lean
```

`Audit.lean` 逐条 `#print axioms`；core 定理不依赖任何公理（或仅白名单公理）。

## 引用

```lean
-- 消费方 Lake 依赖：
[[require]]
name = "SecarchCore"
path = "../../packs/core"

-- 引用串：<pack-id>@<version>#<entry-id>
def example : String := "secarch-core@0.1.0#core.invariant-rule"
```

## 状态

- 版本 0.1.0（draft），2026-12-04；
- 条目 6 条（`Pack.lean`），全部 `formalSemantics`，机器检查、无公理；
- 下一步：与理论包/适配器联调，进入 `check_packs.py --all` 全量门禁。
