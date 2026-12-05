/-
  SecarchMediation —— 中介（PEP/PDP）判定与执行一致性的 Lean 4 理论包。

  入口文件：按 SPEC §6 顺序 import 各模块；证明与公理审计见 `Audit.lean`。
-/

import SecarchMediation.Standard
import SecarchMediation.Interface
import SecarchMediation.Model
import SecarchMediation.Threats
import SecarchMediation.Theorems.Mediation
import SecarchMediation.Companions
import SecarchMediation.Failures
import SecarchMediation.FailCompanions
import SecarchMediation.Pack