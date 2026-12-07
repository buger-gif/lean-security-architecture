import SecarchGovernance.Model
import SecarchGovernance.Threats

/-!
# SecarchGovernance.Theorems.Governance — 治理型保证主定理

`bounded_reversible` 把三项前提（机制正确、配置匹配、威胁模型覆盖）合成为一条
治理型保证：攻击闭包内所有可达状态都满足「累计损失有界且可撤销」。
-/

namespace SecarchGovernance

/-- 治理型保证：机制正确、配置匹配、威胁模型覆盖三前提下，攻击闭包内所有可达
状态累计损失不超过累计上限，且可经有限次撤销回到初始零状态。 -/
theorem bounded_reversible (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector State Action))
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    (hCover : SecarchCore.ThreatModelCovers M.step tm) :
    SecarchCore.Invariant
      (fun s a s' => ∃ tv, tv ∈ tm ∧ tv.attack s a s') M.init (Governed M cfg) := by
  exact SecarchCore.attacks_preserve_invariant
    (governed_invariant M cfg hMech hCfg)
    (governed_step M cfg hMech)
    hCover

end SecarchGovernance
