import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景一：微服务隔离

模型边界：只建模"服务身份 + 允许的调用边 + mTLS"。
Cilium/Istio 的实现、内核网络栈、DNS 都在模型之外（见假设账本）。
-/

structure Service where
  name : String
  tenant : Tenant
  identity : String
deriving Repr, DecidableEq

structure Call where
  caller : String
  callee : String
  mtls : Bool
deriving Repr, DecidableEq

/-- 允许的调用：必须在白名单边上，且启用 mTLS。 -/
def AllowedCall (edges : List (String × String)) (c : Call) : Prop :=
  (c.caller, c.callee) ∈ edges ∧ c.mtls = true

theorem no_edge_no_call {edges : List (String × String)} {c : Call}
    (h : (c.caller, c.callee) ∉ edges) : ¬ AllowedCall edges c := by
  intro hc
  exact h hc.1

theorem no_mtls_no_call {edges : List (String × String)} {c : Call}
    (h : c.mtls = false) : ¬ AllowedCall edges c := by
  intro hc
  exact Bool.noConfusion (hc.2.symm.trans h)

/-- 默认拒绝：空白名单上没有任何调用被允许。 -/
theorem empty_edges_deny_all (c : Call) : ¬ AllowedCall [] c := by
  simp [AllowedCall]

end SecurityArch
