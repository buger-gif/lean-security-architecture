import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 事件与迁移关系

`Event` 是所有跨信任边界的动作。`Step` 是"一次被允许的迁移"，
它把授权前提与租户约束写进构造子——这样"没有授权就不能走这一步"
是定义出来的，而不是事后补的。
-/

inductive Event where
  | read   (p : Principal) (r : Resource)
  | write  (p : Principal) (r : Resource) (v : String)
  | delete (p : Principal) (r : Resource)
  | grant  (p : Principal) (target : Principal) (cap : Capability)
  | call   (p : Principal) (svc : Resource)
deriving Repr, DecidableEq

/-- 授权谓词：读/写/删/调用需要对应能力；授权操作需要 admin。 -/
inductive Authorized (s : State) : Event → Prop
  | read {p r} : HasCap s p ("read:" ++ r) → Authorized s (.read p r)
  | write {p r v} : HasCap s p ("write:" ++ r) → Authorized s (.write p r v)
  | delete {p r} : HasCap s p ("delete:" ++ r) → Authorized s (.delete p r)
  | call {p svc} : HasCap s p ("call:" ++ svc) → Authorized s (.call p svc)
  | grant {p t c} : HasCap s p "admin" → Authorized s (.grant p t c)

def setData (s : State) (r : Resource) (v : Option String) : State :=
  { s with data := fun x => if x = r then v else s.data x }

def addCap (s : State) (p : Principal) (c : Capability) : State :=
  { s with subjects := s.subjects.map (fun x => if x.id = p then { x with caps := c :: x.caps } else x) }

/-- 一次迁移。注意 write/delete 额外要求同租户。 -/
inductive Step (s : State) : Event → State → Prop
  | read {p r} (h : Authorized s (.read p r)) :
      Step s (.read p r) s
  | write {p r v} (h : Authorized s (.write p r v)) (ht : SameTenant s p r) :
      Step s (.write p r v) (setData s r (some v))
  | delete {p r} (h : Authorized s (.delete p r)) (ht : SameTenant s p r) :
      Step s (.delete p r) (setData s r none)
  | call {p svc} (h : Authorized s (.call p svc)) :
      Step s (.call p svc) s
  | grant {p t c} (h : Authorized s (.grant p t c)) :
      Step s (.grant p t c) (addCap s t c)

end SecurityArch
