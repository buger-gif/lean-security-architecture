import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景三：客户端零信任

模型边界：设备姿态、会话、scope。
不建模终端 OS 完整性、MDM 实现、IdP 实现、钓鱼/社工。
-/

structure Device where
  attested : Bool := false
  managed : Bool := false
  diskEncrypted : Bool := false
deriving Repr, DecidableEq

structure Session where
  principal : String
  device : Device
  scopes : List String
deriving Repr, DecidableEq

/-- 访问成立的必要条件：已认证 + 设备已证明 + 已纳管 + scope 命中。 -/
def AccessGranted (s : Session) (resource : String) : Prop :=
  s.device.attested = true ∧ s.device.managed = true ∧ resource ∈ s.scopes

theorem unattested_no_access {s : Session} {resource : String}
    (h : s.device.attested = false) : ¬ AccessGranted s resource := by
  intro hg
  exact Bool.noConfusion (hg.1.symm.trans h)

theorem unmanaged_no_access {s : Session} {resource : String}
    (h : s.device.managed = false) : ¬ AccessGranted s resource := by
  intro hg
  exact Bool.noConfusion (hg.2.1.symm.trans h)

theorem missing_scope_no_access {s : Session} {resource : String}
    (h : resource ∉ s.scopes) : ¬ AccessGranted s resource := by
  intro hg
  exact h hg.2.2

/-- scope 收缩后，原来被拒绝的访问仍然被拒绝（单调性）。 -/
def shrink (s : Session) (keep : String) : Session :=
  { s with scopes := s.scopes.filter (fun x => x == keep) }

theorem shrink_subset {s : Session} {keep r : String} (h : r ∈ (shrink s keep).scopes) :
    r ∈ s.scopes := by
  simp [shrink] at h
  exact h.1

end SecurityArch
