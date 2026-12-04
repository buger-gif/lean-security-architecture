/-
  SecarchCanonicalization —— 解析器差异/规范化不一致导致鉴权绕过、路由混淆、
  缓存投毒与请求走私的 Lean 4 理论包。

  入口文件：按 SPEC §6 顺序 import 各模块；证明与公理审计见 `Audit.lean`。
-/

import SecarchCanonicalization.Standard
import SecarchCanonicalization.Interface
import SecarchCanonicalization.Model
import SecarchCanonicalization.Threats
import SecarchCanonicalization.Theorems.Canonicalization
import SecarchCanonicalization.Companions
import SecarchCanonicalization.Pack
