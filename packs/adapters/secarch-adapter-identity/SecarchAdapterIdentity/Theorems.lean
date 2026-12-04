import SecarchAdapterIdentity.ConfigMatches

/-!
# SecarchAdapterIdentity.Theorems — 信任边界线四条定理的实例化

`SecarchTrustBoundary` 的四条定理（`auth_binding`、`token_context_bound`、
`replay_impossible`、`confused_deputy_impossible`）都是**三前提**形状：

```
(hMech : MechanismCorrect M cfg)   -- 机制登记前提（本适配器不再证，见 Assumptions）
(hCfg  : ConfigMatches M cfg)      -- 配置匹配前提（本包在 ConfigMatches.lean 证明）
(hCover : ThreatModelCovers M.step tm) -- 威胁模型覆盖前提（由场景给出）
```

本文件把 `M` 取为具体身份模型 `identityMech cfg`、`tm` 保留为场景给出的威胁向量
列表、`hMech` / `hCover` 保留为参数，仅用本包已证的配置匹配引理消去 `hCfg`，
从而得到"模型 + 双算法配置"的四条实例化定理。每条定理保留攻击闭包形状
`fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'`，与理论包逐字一致，
场景包可直接把 `hMech`（机制登记）与 `hCover`（威胁覆盖）接上使用。

覆盖矩阵：RS256 全四条；ES256 至少认证绑定与令牌语境绑定两条
（`packs/SPEC.md` §4.6 要求"至少两种算法配置各证一次"，本包对 RS256 证全四条、
对 ES256 证两条核心不变量）。
-/

namespace SecarchAdapterIdentity

open SecarchTrustBoundary

/-- RS256 基线的认证绑定定理（实例化自 `SecarchTrustBoundary.auth_binding`）。 -/
theorem identity_auth_binding_instantiated_rs256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcRsaBaseline) oidcRsaBaseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcRsaBaseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcRsaBaseline).init
      (AuthBinding (identityMech oidcRsaBaseline) oidcRsaBaseline) :=
  SecarchTrustBoundary.auth_binding (identityMech oidcRsaBaseline) oidcRsaBaseline tm
    hMech oidcRsaBaseline_configMatches hCover

/-- RS256 基线的令牌语境绑定定理（实例化自 `SecarchTrustBoundary.token_context_bound`）。 -/
theorem identity_token_context_bound_instantiated_rs256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcRsaBaseline) oidcRsaBaseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcRsaBaseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcRsaBaseline).init
      (TokenContextBound (identityMech oidcRsaBaseline) oidcRsaBaseline) :=
  SecarchTrustBoundary.token_context_bound (identityMech oidcRsaBaseline) oidcRsaBaseline tm
    hMech oidcRsaBaseline_configMatches hCover

/-- RS256 基线的重放不可能定理（实例化自 `SecarchTrustBoundary.replay_impossible`）。 -/
theorem identity_replay_impossible_instantiated_rs256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcRsaBaseline) oidcRsaBaseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcRsaBaseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcRsaBaseline).init
      (ReplayImpossible (identityMech oidcRsaBaseline) oidcRsaBaseline) :=
  SecarchTrustBoundary.replay_impossible (identityMech oidcRsaBaseline) oidcRsaBaseline tm
    hMech oidcRsaBaseline_configMatches hCover

/-- RS256 基线的混淆代理不可能定理（实例化自
`SecarchTrustBoundary.confused_deputy_impossible`）。 -/
theorem identity_confused_deputy_impossible_instantiated_rs256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcRsaBaseline) oidcRsaBaseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcRsaBaseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcRsaBaseline).init
      (ConfusedDeputyImpossible (identityMech oidcRsaBaseline) oidcRsaBaseline) :=
  SecarchTrustBoundary.confused_deputy_impossible (identityMech oidcRsaBaseline) oidcRsaBaseline tm
    hMech oidcRsaBaseline_configMatches hCover

/-! ## ES256 配置（算法敏捷性：同一机制代码、不同算法配置） -/

/-- ES256 基线的认证绑定定理：与 RS256 版本共用同一 `identityMech` 定义，
仅配置不同；`hCfg` 由 `oidcEs256Baseline_configMatches` 消去。 -/
theorem identity_auth_binding_instantiated_es256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcEs256Baseline) oidcEs256Baseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcEs256Baseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcEs256Baseline).init
      (AuthBinding (identityMech oidcEs256Baseline) oidcEs256Baseline) :=
  SecarchTrustBoundary.auth_binding (identityMech oidcEs256Baseline) oidcEs256Baseline tm
    hMech oidcEs256Baseline_configMatches hCover

/-- ES256 基线的令牌语境绑定定理（`hCfg` 由独立的 ES256 配置匹配证明消去）。 -/
theorem identity_token_context_bound_instantiated_es256
    (tm : List (SecarchCore.ThreatVector State Event))
    (hMech : MechanismCorrect (identityMech oidcEs256Baseline) oidcEs256Baseline)
    (hCover : SecarchCore.ThreatModelCovers (identityMech oidcEs256Baseline).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (identityMech oidcEs256Baseline).init
      (TokenContextBound (identityMech oidcEs256Baseline) oidcEs256Baseline) :=
  SecarchTrustBoundary.token_context_bound (identityMech oidcEs256Baseline) oidcEs256Baseline tm
    hMech oidcEs256Baseline_configMatches hCover

end SecarchAdapterIdentity