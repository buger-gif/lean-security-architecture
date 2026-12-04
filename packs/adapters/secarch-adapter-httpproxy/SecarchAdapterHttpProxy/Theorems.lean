/-
  Theorems：把 `SecarchCanonicalization` 的六条规范化定理实例化到
  「nginx 反代 + 后端」的严格对齐部署上。

六条实例化定理都保持理论包的定理形状：

```
(tm) (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
     (hCover : ThreatModelCovers M.step tm)
  : SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      M.init (Inv M cfg)
```

其中 `M := deploymentMechanism strictJava`、`cfg := strictJava.toTheory`。
证明体使用 `Model.deploymentMechanism_correct` 提供的机制契约（`hMech`），
并用 `ConfigMatches.strictJavaConfigMatches` 消去 `hCfg`，再调用理论包同名
定理；因此实例化没有引入新的公理或额外假设。
-/
import SecarchAdapterHttpProxy.ConfigMatches
import SecarchCore.Threats
import SecarchCanonicalization.Theorems.Canonicalization
import SecarchMediation

namespace SecarchAdapterHttpProxy

open SecarchCanonicalization

-- `hCfg` 在证明体中被严格对齐快照的 `strictJavaConfigMatches` 消去（见各定理
-- 证明体注释），保留 binder 是为了条目前提 A-CFG 的 binder 映射。
set_option linter.unusedVariables false

/-! ## 1. 严格对齐部署的机制契约 -/

/-- strictJava 部署的机制契约（由 `Model.deploymentMechanism_correct` 消去
两个模式参数得到）。 -/
theorem strictJavaMechanismCorrect :
    MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory :=
  deploymentMechanism_correct strictJava rfl rfl

/-- strictPython 部署的机制契约。 -/
theorem strictPythonMechanismCorrect :
    MechanismCorrect (deploymentMechanism strictPython) strictPython.toTheory :=
  deploymentMechanism_correct strictPython rfl rfl

/-- strictGo 部署的机制契约。 -/
theorem strictGoMechanismCorrect :
    MechanismCorrect (deploymentMechanism strictGo) strictGo.toTheory :=
  deploymentMechanism_correct strictGo rfl rfl

/-! ## 2. 六条规范化定理的实例化 -/

/-- **规范化幂等**实例化：nginx 与后端共同使用的策略在部署视图上幂等。 -/
theorem canonicalization_idempotent_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (NormalizeIdempotent (deploymentMechanism strictJava) strictJava.toTheory) :=
  -- `hCfg` 由严格对齐快照的 `strictJavaConfigMatches` 消去；
  -- `hMech` / `hCover` 直接传给理论包定理。
  canonicalization_idempotent (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-- **视图一致**实例化：受保护的代理视图与后端视图具有同一资源 id。 -/
theorem canonicalization_canonical_agreement_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (CanonicalAgreement (deploymentMechanism strictJava) strictJava.toTheory) :=
  canonicalization_canonical_agreement (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-- **无差分包绕过**实例化：后端认为受保护的请求，在代理侧也必然受保护且
资源 id 相同。 -/
theorem canonicalization_no_differential_bypass_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (NoDifferentialBypass (deploymentMechanism strictJava) strictJava.toTheory) :=
  canonicalization_no_differential_bypass (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-- **无路由混淆**实例化：路由记录的后端视图与代理视图资源 id 相同。 -/
theorem canonicalization_no_route_confusion_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (NoRouteConfusion (deploymentMechanism strictJava) strictJava.toTheory) :=
  canonicalization_no_route_confusion (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-- **无缓存混淆**实例化：后端落到同一资源的两个请求，缓存键相同。 -/
theorem canonicalization_no_cache_confusion_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (NoCacheConfusion (deploymentMechanism strictJava) strictJava.toTheory) :=
  canonicalization_no_cache_confusion (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-- **无请求走私**实例化：被转发的请求都不含 CL+TE 冲突。 -/
theorem canonicalization_no_smuggling_instantiated
    (tm : List (SecarchCore.ThreatVector (deploymentMechanism strictJava).State
        (deploymentMechanism strictJava).Event))
    (hMech : MechanismCorrect (deploymentMechanism strictJava) strictJava.toTheory)
    (hCfg : ConfigMatches (deploymentMechanism strictJava) strictJava.toTheory)
    (hCover : SecarchCore.ThreatModelCovers (deploymentMechanism strictJava).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (deploymentMechanism strictJava).init
      (NoSmuggling (deploymentMechanism strictJava) strictJava.toTheory) :=
  canonicalization_no_smuggling (deploymentMechanism strictJava) strictJava.toTheory tm
    hMech strictJavaConfigMatches hCover

/-! ## 3. 泛化版本（任意对齐部署） -/

/-- 任意两侧同策略、策略幂等、保护前缀良构的部署都满足六条定理的前提。

本引理把「严格对齐部署」的结论推广到 Python / Go 快照：只要
`configMatches_of_aligned` 的前提成立，六条实例化定理就可以直接复用。 -/
theorem aligned_deployment_mechanism_correct (d : Deployment)
    (hframe : d.proxyFramingMode = .rejectConflict)
    (hcache : d.cacheKeyMode = .proxyView) :
    MechanismCorrect (deploymentMechanism d) d.toTheory :=
  deploymentMechanism_correct d hframe hcache

/-! ## 4. config-matches 条目的可满足性见证 -/

/-- strictJava 的 `ConfigMatches` 可满足（见证：机制契约 + 配置匹配同时成立）。 -/
theorem strictJava_config_matches_satisfiable :
    ∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg :=
  ⟨deploymentMechanism strictJava, strictJava.toTheory, strictJavaMechanismCorrect,
    strictJavaConfigMatches⟩

/-- strictPython 的 `ConfigMatches` 可满足。 -/
theorem strictPython_config_matches_satisfiable :
    ∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg :=
  ⟨deploymentMechanism strictPython, strictPython.toTheory, strictPythonMechanismCorrect,
    strictPythonConfigMatches⟩

/-- strictGo 的 `ConfigMatches` 可满足。 -/
theorem strictGo_config_matches_satisfiable :
    ∃ (M : Mechanism) (cfg : Config), MechanismCorrect M cfg ∧ ConfigMatches M cfg :=
  ⟨deploymentMechanism strictGo, strictGo.toTheory, strictGoMechanismCorrect,
    strictGoConfigMatches⟩

/-! ## 5. `SecarchMediation` 鉴权链的两条实例化（可选扩展）

`SecarchMediation` 理论包给出 `complete_mediation` / `no_bypass` 等中介契约定理，
它们对任意满足 `MechanismCorrect` + `ConfigMatches` 的机制成立。本包用其参考机制
`SecarchMediation.referenceMechanism cfg` 直接实例化：说明「nginx 反代 + 后端」
的部署路径规划可以挂到同一套「完整中介 / 不绕过」契约下（配置 `cfg` 为中介包的
PDP/PEP 配置，`defaultDeny` 与 `pepEnabled` 是 `ConfigMatches` 的两个显式前提）。 -/

/-- `complete_mediation` 的适配器侧实例化：所有被允许效果都必须经过一次 allow 检查。 -/
theorem complete_mediation_instantiated
    (cfg : SecarchMediation.Config)
    (hd : cfg.defaultDeny = true) (hp : cfg.pepEnabled = true)
    (tm : List (SecarchCore.ThreatVector
      (SecarchMediation.referenceMechanism cfg).State
      (SecarchMediation.referenceMechanism cfg).Event))
    (hCover : SecarchCore.ThreatModelCovers
      (SecarchMediation.referenceMechanism cfg).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (SecarchMediation.referenceMechanism cfg).init
      (SecarchMediation.CompleteMediation (SecarchMediation.referenceMechanism cfg) cfg) :=
  SecarchMediation.complete_mediation (SecarchMediation.referenceMechanism cfg) cfg tm
    (SecarchMediation.referenceMechanism_correct cfg)
    (SecarchMediation.referenceMechanism_configMatches cfg hd hp) hCover

/-- `no_bypass` 的适配器侧实例化：PEP 不允许被关闭（所有效果均经 PEP）。 -/
theorem no_bypass_instantiated
    (cfg : SecarchMediation.Config)
    (hd : cfg.defaultDeny = true) (hp : cfg.pepEnabled = true)
    (tm : List (SecarchCore.ThreatVector
      (SecarchMediation.referenceMechanism cfg).State
      (SecarchMediation.referenceMechanism cfg).Event))
    (hCover : SecarchCore.ThreatModelCovers
      (SecarchMediation.referenceMechanism cfg).step tm) :
    SecarchCore.Invariant (fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s')
      (SecarchMediation.referenceMechanism cfg).init
      (SecarchMediation.NoBypass (SecarchMediation.referenceMechanism cfg) cfg) :=
  SecarchMediation.no_bypass (SecarchMediation.referenceMechanism cfg) cfg tm
    (SecarchMediation.referenceMechanism_correct cfg)
    (SecarchMediation.referenceMechanism_configMatches cfg hd hp) hCover

end SecarchAdapterHttpProxy