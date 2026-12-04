import SecarchHook.Standard
import SecarchHook.Interface
import SecarchHook.Model
import SecarchHook.Threats
import SecarchHook.Theorems.Hook
import SecarchHook.Companions
import SecarchHook.Pack

/-!
# SecarchHook —— hook 安全架构理论包（Lean 4 模型）

本包为「hook 机制」抽象模型提供 Lean 形式化的安全定理：
只要 hook 完备、且每个带效果的事件都经过 hook 决策，则不存在绕过 hook 的效果、
不存在效果面逃逸，并且所有效果都限定在配置允许的效果面集合内。

## 模块结构

| 模块 | 内容 |
|------|------|
| `SecarchHook.Standard` | 定理包格式 v1.3 元数据别名 |
| `SecarchHook.Interface` | mechanism / 配置抽象接口与前提（`MechanismCorrect`、`ConfigMatches`） |
| `SecarchHook.Model` | 状态不变量（`HookComplete`、`NoUnmediatedEffect`、`NoEscape`、`EffectBounded`）与不变式引理 |
| `SecarchHook.Threats` | 抽象威胁向量（未中介效果 / 效果面逃逸 / 决策绕过） |
| `SecarchHook.Theorems.Hook` | 四条包级安全定理（本包对外定理） |
| `SecarchHook.Companions` | 可满足性、判别性与必要性伴随定理 |
| `SecarchHook.Pack` | 定理包元数据（`pack` / `entries`） |

## 证明边界

- 本包是**抽象机制模型**：不声称任何具体实现满足 `MechanismCorrect`；
  实现符合性属于假设账本（A-MECH-hook），不在 Lean 内证明。
- 四条定理都以 SPEC §5.2 的三前提形状给出：
  `hMech : MechanismCorrect M cfg`、`hCfg : ConfigMatches M cfg`、
  `hCover : ThreatModelCovers M.step tm`，结论为攻击闭包下的不变式。

## 引用

`import SecarchHook.Theorems.Hook` 后使用 `SecarchHook.hook_completeness` 等定理；
条目与前提映射见 `SecarchHook.Pack`。
-/

namespace SecarchHook

end SecarchHook