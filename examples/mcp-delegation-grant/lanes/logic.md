# 逻辑线

## 问题拆解

一次 MCP 工具调用是否放行，取决于四类边界：谁在委托（sub 与 grant 归属）、token 给谁看（aud 与接收方）、是否被转发（delegated）、能做什么与链多深（effect 与 grant、depth 与 maxDepth）。四类都成立才放行，任一不成立必须 Deny。

## 形式化选择

用 `Capability` 五值枚举副作用能力，`Grant` 用五个布尔位逐能力展开（便于 kernel 判定），`Request` 把 token 字段与运行时字段放在同一结构，`check` 用嵌套 if 实现四道门。选择布尔位而非集合，是为了让 `by decide` 能直接检查具体用例。

## 关键推理

1. 门①的拒绝分支与 Allow 的蕴含方向都要证：`subject_binding` 与 `grant_owner_bound`。
2. 门②（audience）与门③（passthrough）各拆成「拒绝分支」与「Allow 蕴含」两条义务，避免把不同失效模式混在一个定理里。
3. 门④的 no_ambient 与 effect_bounded 是同一条件的两侧，另有 delegation_depth 单独证深度上限。
4. allow_of_all 给完备性，防止判定函数出现“应当放行却拒绝”的死分支；共 10 条证明义务，另有 5 条 by decide 回归用例。

## 边界

模型不建模 OAuth 协议、token 签发、工具实现、UI 与日志；`delegated` 是布尔抽象，不区分“Server 主动转发”与“Agent 复用 token”的动机差异。这些边界在 `proof-certificate.md` §6 与本文件之外承担。
