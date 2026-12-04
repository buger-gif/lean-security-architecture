namespace SecurityArch

/-!
# 基础类型

把架构中的"主体 / 资源 / 租户 / 能力"显式化。
这一层故意保持最小：不依赖 Mathlib，保证任何机器 `lake build` 都能过。
后续需要集合/关系代数时，再按需引入 Mathlib。
-/

abbrev Principal := String
abbrev Resource := String
abbrev Tenant := String
abbrev Capability := String

structure Subject where
  id : Principal
  tenant : Tenant
  caps : List Capability
deriving Repr, DecidableEq

structure Object where
  id : Resource
  tenant : Tenant
  owner : Principal
deriving Repr, DecidableEq

structure State where
  subjects : List Subject
  objects : List Object
  data : Resource → Option String

def State.findSubject (s : State) (p : Principal) : Option Subject :=
  s.subjects.find? (fun x => x.id == p)

def State.findObject (s : State) (r : Resource) : Option Object :=
  s.objects.find? (fun x => x.id == r)

/-- 主体 p 在状态 s 中持有能力 c。 -/
def HasCap (s : State) (p : Principal) (c : Capability) : Prop :=
  ∃ subj, s.findSubject p = some subj ∧ c ∈ subj.caps

/-- p 与 r 属于同一租户（用于跨租户访问的判定）。 -/
def SameTenant (s : State) (p : Principal) (r : Resource) : Prop :=
  ∃ subj obj, s.findSubject p = some subj ∧ s.findObject r = some obj ∧
    subj.tenant = obj.tenant

end SecurityArch
