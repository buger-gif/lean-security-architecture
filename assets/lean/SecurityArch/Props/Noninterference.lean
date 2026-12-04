import SecurityArch.Basic.Types

namespace SecurityArch

/-!
# 非干扰（骨架）

授权安全只说明"没有越权操作"，不说明"不可观察"。
Nyxis 的 409/201 反例就是前者成立、后者失败。
这里先给出"低层可观察量"的定义与最基本的一致性定理，
后续按场景补充"两条轨迹比较"的超属性。
-/

/-- 租户 t 能观察到的内容：属于它的对象及其数据。 -/
def lowObs (t : Tenant) (s : State) : List (Resource × Option String) :=
  (s.objects.filter (fun o => o.tenant == t)).map (fun o => (o.id, s.data o.id))

/-- 两个状态在租户 t 看来不可区分。 -/
def LowEq (t : Tenant) (s1 s2 : State) : Prop :=
  lowObs t s1 = lowObs t s2

theorem lowEq_refl (t : Tenant) (s : State) : LowEq t s s := rfl

/-- 若数据与对象表都相同，则任何租户的观察都相同。 -/
theorem lowObs_congr {t : Tenant} {s1 s2 : State}
    (hdata : ∀ r, s1.data r = s2.data r) (hobj : s1.objects = s2.objects) :
    lowObs t s1 = lowObs t s2 := by
  simp [lowObs, hobj, hdata]

end SecurityArch
