import SecarchScenarioParserDifferential.Standard
import SecarchScenarioParserDifferential.TM
import SecarchScenarioParserDifferential.Coverage
import SecarchScenarioParserDifferential.Scenario
import SecarchScenarioParserDifferential.Assumptions
import SecarchScenarioParserDifferential.Pack

/-!
# SecarchScenarioParserDifferential — 入口

场景包：nginx 反向代理 + Java(Tomcat) / Python(WSGI) / Go(net/http) 后端的
URL/HTTP 解析差异场景。模块职责：

* `Standard` — `SecarchCore.Standard` 的本地别名；
* `TM` — 组合场景模型（`ScenarioState` / `ScenarioEvent` / `ScenarioStep`）与
  7 条解析差异威胁向量（`PD-TV-01..07`）；
* `Coverage` — 分量覆盖、桥接与逐向量可达性见证；
* `Scenario` — 端到端定理（授权绕过/路由混淆/缓存投毒/走私/幂等/视图一致）、
  三后端专属结论、聚合定理与见证/反例；
* `Assumptions` — 前提账本（10 条）与自检；
* `Pack` — 包清单（25 条 `Entry`）。

依赖：`SecarchCore`、`SecarchCanonicalization`、`SecarchMediation`、
`SecarchAdapterHttpProxy`。
-/