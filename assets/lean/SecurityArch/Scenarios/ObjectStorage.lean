import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 场景四：对象存储（OSS）的易用性 vs 安全

模型边界：桶配置、预签名 URL、ACL 与桶策略的关系。
不建模云厂商控制面、S3 服务端实现、KMS/签名算法实现。
-/

structure BucketConfig where
  publicRead : Bool := false
  publicWrite : Bool := false
  encryption : Bool := true
  versioning : Bool := true
  objectLock : Bool := false
  accessLogging : Bool := true
deriving Repr, DecidableEq

def IsPublic (b : BucketConfig) : Prop :=
  b.publicRead = true ∨ b.publicWrite = true

/-- 安全默认值：私有、加密、版本化、留日志。 -/
def Hardened : BucketConfig := {}

theorem hardened_not_public : ¬ IsPublic Hardened := by
  simp [IsPublic, Hardened]

/-- 只要打开任一公共开关，桶就是公开的（用于反向检查）。 -/
theorem public_read_is_public {b : BucketConfig} (h : b.publicRead = true) :
    IsPublic b := Or.inl h

structure PresignedURL where
  bucket : String
  key : String
  expiresIn : Nat
  method : String
deriving Repr, DecidableEq

/-- 预签名 URL 的作用域：只能指向指定对象，且有效期不超过 15 分钟。 -/
def ScopeOK (u : PresignedURL) (bucket key : String) : Prop :=
  u.bucket = bucket ∧ u.key = key ∧ u.expiresIn ≤ 900

theorem presigned_wrong_bucket {u : PresignedURL} {b k : String}
    (h : u.bucket ≠ b) : ¬ ScopeOK u b k := by
  intro hc
  exact h hc.1

theorem presigned_too_long {u : PresignedURL} {b k : String}
    (h : 900 < u.expiresIn) : ¬ ScopeOK u b k := by
  intro hc
  exact Nat.not_le_of_lt h hc.2.2

/-- ACL 只能授予桶策略已经允许的动作（ACL ⊆ Policy）。 -/
def ACLSubset (acl policy : List String) : Prop :=
  ∀ a, a ∈ acl → a ∈ policy

theorem acl_subset_no_extra {acl policy : List String} {a : String}
    (h : ACLSubset acl policy) (ha : a ∈ acl) : a ∈ policy :=
  h a ha

end SecurityArch
