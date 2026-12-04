import SecarchCapability.Model
import SecarchCore.Threats

/-!
# SecarchCapability.Threats — 能力机制的威胁向量

`capabilityThreats M` 给出能力机制面对的四个威胁向量。每个向量是一个「攻击者
可以触发的迁移关系」，用来表达安全定理覆盖的威胁：

| 向量 | 攻击迁移 | 对应安全定理 |
| --- | --- | --- |
| `TV-CAP-UNAUTHORIZED-USE` | 任意 `use` 步骤 | `access_subset_granted` |
| `TV-CAP-DERIVE-AMPLIFICATION` | 任意 `derive` 步骤 | `no_amplification` |
| `TV-CAP-FORGED-GRANT` | 任意 `grant` 步骤 | `unforgeable` |
| `TV-CAP-AMBIENT-AUTHORITY` | 任意 `other` 步骤 | `no_ambient_authority` |

四个向量的攻击关系都显式包含 `M.step s e s'`，因此被 `ThreatModelCovers` 捕获；
`capabilityThreats_captured` 证明这一点。这样安全定理的结论通过
`SecarchCore.attacks_preserve_invariant` 覆盖到威胁闭包。
-/

namespace SecarchCapability

/-- 能力机制的威胁向量列表。 -/
def capabilityThreats (M : Mechanism) :
    List (SecarchCore.ThreatVector M.State M.Event) :=
  [ { id := "TV-CAP-UNAUTHORIZED-USE"
      source := "capability.model/access-control"
      attack := fun s e s' => M.step s e s' ∧ M.kind e = .use },
    { id := "TV-CAP-DERIVE-AMPLIFICATION"
      source := "capability.model/least-privilege"
      attack := fun s e s' => M.step s e s' ∧ M.kind e = .derive },
    { id := "TV-CAP-FORGED-GRANT"
      source := "capability.model/authorization"
      attack := fun s e s' => M.step s e s' ∧ M.kind e = .grant },
    { id := "TV-CAP-AMBIENT-AUTHORITY"
      source := "capability.model/implicit-authority"
      attack := fun s e s' => M.step s e s' ∧ M.kind e = .other } ]

/-- 威胁向量被机制捕获：每个攻击迁移都是机制的一步。 -/
theorem capabilityThreats_captured (M : Mechanism) :
    SecarchCore.ThreatModelCovers M.step (capabilityThreats M) := by
  intro tv hmem
  have hcases :
      tv = { id := "TV-CAP-UNAUTHORIZED-USE"
             source := "capability.model/access-control"
             attack := fun s e s' => M.step s e s' ∧ M.kind e = .use } ∨
      tv = { id := "TV-CAP-DERIVE-AMPLIFICATION"
             source := "capability.model/least-privilege"
             attack := fun s e s' => M.step s e s' ∧ M.kind e = .derive } ∨
      tv = { id := "TV-CAP-FORGED-GRANT"
             source := "capability.model/authorization"
             attack := fun s e s' => M.step s e s' ∧ M.kind e = .grant } ∨
      tv = { id := "TV-CAP-AMBIENT-AUTHORITY"
             source := "capability.model/implicit-authority"
             attack := fun s e s' => M.step s e s' ∧ M.kind e = .other } := by
    simpa [capabilityThreats] using hmem
  rcases hcases with h | h | h | h <;>
    · subst h
      intro s e s' hatt
      exact hatt.1

end SecarchCapability