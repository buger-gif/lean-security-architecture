import SecarchCore
import SecarchTrustBoundary.Interface
import SecarchTrustBoundary.Model

/-!
# SecarchTrustBoundary.Theorems.TrustBoundary — 信任边界安全定理

本文件给出理论的四条条目定理，全部按 SPEC §5.2 的三前提形状：

- `hMech : MechanismCorrect M cfg` —— 机制语义契约（**未证**的 transfer premise，
  由适配器把真实机制绑定到模型时登记）；
- `hCfg : ConfigMatches M cfg` —— 配置与模型前提一致；
- `hCover : ThreatModelCovers M.step tm` —— 威胁向量都被系统迁移捕获。

证明只组合 core 的归纳规则 (`SecarchCore.invariant_of_init_and_step`) 与威胁闭包
(`SecarchCore.attacks_preserve_invariant`)：先证不变式在系统迁移下保持，再把
「威胁模型内攻击」当成系统一步，从而结论对攻击闭包成立。

条目 ↔ 定理：

| 条目 id | 定理 | 不变量 |
| --- | --- | --- |
| `trust-boundary.auth-binding` | `auth_binding` | `AuthBinding M cfg` |
| `trust-boundary.token-context-bound` | `token_context_bound` | `TokenContextBound M cfg` |
| `trust-boundary.replay-impossible` | `replay_impossible` | `ReplayImpossible M cfg` |
| `trust-boundary.confused-deputy-impossible` | `confused_deputy_impossible` | `ConfusedDeputyImpossible M cfg` |
-/

namespace SecarchTrustBoundary

/-- 条目 `trust-boundary.auth-binding`：认证之后，被认证身份绑定到该通道/会话；
其他通道的调用不能复用该身份（跨通道复用会被 `BindFrame` 与事件的通道一致性排除）。 -/
theorem auth_binding (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (AuthBinding M cfg) := by
  have _hcfg := hCfg
  exact SecarchCore.attacks_preserve_invariant
    (SecarchCore.invariant_of_init_and_step
      (auth_binding_init M cfg hMech) (auth_binding_step M cfg hMech))
    (auth_binding_step M cfg hMech) hCover

/-- 条目 `trust-boundary.token-context-bound`：被接受的令牌其 issuer/audience/算法/有效期
语境与配置一致，并且其主体绑定在该通道已认证的身份上（`hCfg` 把 `checkToken` 的真值
等式化为四项语境检查，`hMech` 的 `TokenAcceptStep` 要求校验通过才接受）。 -/
theorem token_context_bound (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (TokenContextBound M cfg) := by
  exact SecarchCore.attacks_preserve_invariant
    (SecarchCore.invariant_of_init_and_step
      (token_context_bound_init M cfg hMech)
      (token_context_bound_step M cfg hMech hCfg))
    (token_context_bound_step M cfg hMech hCfg) hCover

/-- 条目 `trust-boundary.replay-impossible`：一次性 nonce 与序号单调保证同一令牌
不会被接受两次，且 `replay` 事件是恒等迁移，不产生任何新效果。 -/
theorem replay_impossible (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (ReplayImpossible M cfg) := by
  have _hcfg := hCfg
  exact SecarchCore.attacks_preserve_invariant
    (SecarchCore.invariant_of_init_and_step
      (replay_impossible_init M cfg hMech) (replay_impossible_step M cfg hMech))
    (replay_impossible_step M cfg hMech) hCover

/-- 条目 `trust-boundary.confused-deputy-impossible`：以他人身份行事（`actedFor`）必须
要么代表自己，要么持有显式授权（`authorizedFor`）；代表调用不会借用调用方自身权限，
因为 `DelegateStep` 只检查调用方是否被授权代表目标，并把日志精确追加。 -/
theorem confused_deputy_impossible (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s') M.init
      (ConfusedDeputyImpossible M cfg) := by
  have _hcfg := hCfg
  exact SecarchCore.attacks_preserve_invariant
    (SecarchCore.invariant_of_init_and_step
      (confused_deputy_impossible_init M cfg hMech)
      (confused_deputy_impossible_step M cfg hMech))
    (confused_deputy_impossible_step M cfg hMech) hCover

end SecarchTrustBoundary
