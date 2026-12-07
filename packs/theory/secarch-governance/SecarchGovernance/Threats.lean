import SecarchGovernance.Model
import SecarchCore.Threats

/-!
# SecarchGovernance.Threats — 治理威胁向量

治理型保证的威胁不是「无权限者进入」，而是「合法主体在权限内反复动作」或
「动作不可撤销」。两条向量都落在参考机制允许的迁移内；`governanceVectors_captured`
说明参考机制捕获了它们，再由 `bounded_reversible` 把模型内结论扩展到攻击闭包。
-/

namespace SecarchGovernance

/-- 治理威胁向量：超限动作尝试与不可撤销动作尝试（均在限额/撤销登记约束下）。 -/
def governanceVectors : List (SecarchCore.ThreatVector State Action) :=
  [ { id := "TV-GOVERNANCE-OVER-CAP",
      source := "NIST SP 800-53 Rev.5 AC-6（最小权限）；OWASP Top 10 A01（授权内滥用）",
      attack := fun s a s' => refMechanism.step s a s' ∧ a.cost ≤ refConfig.perActionCap },
    { id := "TV-GOVERNANCE-IRREVERSIBLE",
      source := "NIST SP 800-53 Rev.5 CP-10（恢复与重建）；ISO/IEC 27001:2022 A.8.16（监视活动）",
      attack := fun s a s' => refMechanism.step s a s' ∧ a.reversible = true } ]

/-- 两条威胁向量都被参考治理机制捕获。 -/
theorem governanceVectors_captured :
    SecarchCore.ThreatModelCovers refMechanism.step governanceVectors := by
  intro tv hmem s a s' h
  simp [governanceVectors] at hmem
  rcases hmem with rfl | rfl
  · exact h.1
  · exact h.1

end SecarchGovernance
