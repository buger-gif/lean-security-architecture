import SecarchIsolation.Interface
import SecarchCore.Basic
import SecarchCore.Threats

/-!
# SecarchIsolation.Model — 隔离不变量与参考小模型

本文件给出：

1. 五条隔离目标的不变量形状（`NoCrossRead` / `NoCrossWrite` /
   `SharedSurfaceControlled` / `ResourceBounded` / `NoninterferenceTrace`）；
2. 一个参考小模型（2 个主体、2 个业务资源 + 1 个共享面资源）：
   `RefState` / `RefEvent` / `refConfig` / `refMechanism`；
3. 参考模型满足机制契约的证明（`refMechanismCorrect`、`refConfigMatches`）——
   这说明 `MechanismCorrect` / `ConfigMatches` 前提是可满足的、非空洞的；
4. 单步基础引理：任何一步迁移对读/写矩阵的影响只可能是
   「授权加入」「撤销删除」「不变」三种，且新加入的授权一定来自
   事件主体的策略允许条目。所有保持性证明都归约到这里。

参考模型的事件语义（抽象迁移关系）：

* `read p r`：`p` 对 `r` 已有读授权，观察且不改变矩阵；
* `write p r`：`p` 对 `r` 已有写授权，观察且不改变矩阵；
* `grantRead p r`：策略允许时，把 `(p, r)` 加入读矩阵；
* `grantWrite p r`：策略允许时，把 `(p, r)` 加入写矩阵；
* `revoke p r`：删除 `(p, r)` 的读/写授权。

其中 `p` 是事件主体，事件的语义投影（`actor`/`readTarget`/…）在
`refMechanism` 中给出。
-/

namespace SecarchIsolation

/-! ## 1. 隔离目标不变量 -/

/-- 目标 1（`isolation.no-cross-read`）：不存在跨租户读。
若主体 `p` 对资源 `r` 有读授权，则二者同租户，或 `r` 是配置声明的共享面。 -/
def NoCrossRead (M : Mechanism) (cfg : Config) : M.State → Prop :=
  fun s =>
    ∀ p r, M.readAccess s p r = true →
      cfg.tenantOf p = cfg.ownerOf r ∨ cfg.shared r = true

/-- 目标 2（`isolation.no-cross-write`）：不存在跨租户写。
写授权只允许同租户的非共享资源。 -/
def NoCrossWrite (M : Mechanism) (cfg : Config) : M.State → Prop :=
  fun s =>
    ∀ p r, M.writeAccess s p r = true →
      cfg.tenantOf p = cfg.ownerOf r ∧ cfg.shared r = false

/-- 目标 4（`isolation.shared-surface-controlled`）：共享面受控。
跨租户读共享资源必须被逐条显式放行；共享面一律只读。 -/
def SharedSurfaceControlled (M : Mechanism) (cfg : Config) : M.State → Prop :=
  fun s =>
    (∀ p r, cfg.shared r = true → cfg.tenantOf p ≠ cfg.ownerOf r →
      M.readAccess s p r = true → cfg.shareAllow p r = true) ∧
    (∀ p r, cfg.shared r = true → M.writeAccess s p r = false)

/-- 目标 5（`isolation.resource-bounded`）：资源上界。
读/写授权都落在配置允许的有限资源域内。 -/
def ResourceBounded (M : Mechanism) (cfg : Config) : M.State → Prop :=
  fun s =>
    (∀ p r, M.readAccess s p r = true → r ∈ cfg.domain p) ∧
    (∀ p r, M.writeAccess s p r = true → r ∈ cfg.domain p)

/-- 单步观察等价：主体 `p` 看到的读/写两行矩阵都相同。 -/
def ObsEq (M : Mechanism) (p : Principal) (s s' : M.State) : Prop :=
  (∀ r, M.readAccess s' p r = M.readAccess s p r) ∧
  (∀ r, M.writeAccess s' p r = M.writeAccess s p r)

/-- 目标 3（`isolation.noninterference-trace`）：跨租户单步非干扰。
对威胁模型 `tm` 中的任何攻击步骤，若事件主体与 `p` 不同租户，
则 `p` 的单步观察不变。

注意：这是**单步**非干扰性质，不是 trace 级侧信道结论；
`tm` 里的事件才是被建模的攻击面，其余事件不在结论范围内。 -/
def NoninterferenceTrace (M : Mechanism) (cfg : Config)
    (tm : List (SecarchCore.ThreatVector M.State M.Event)) : M.State → Prop :=
  fun s =>
    ∀ (p : Principal) (tv : SecarchCore.ThreatVector M.State M.Event)
      (e : M.Event) (s' : M.State),
      tv ∈ tm → tv.attack s e s' →
      cfg.tenantOf (M.actor e) ≠ cfg.tenantOf p →
      ObsEq M p s s'

/-! ## 2. 参考小模型 -/

/-- 参考状态：两张访问矩阵。 -/
structure RefState where
  /-- 读访问矩阵。 -/
  readA : Matrix
  /-- 写访问矩阵。 -/
  writeA : Matrix

/-- 参考事件。 -/
inductive RefEvent where
  /-- 观察读：要求已有读授权，不改变矩阵。 -/
  | read (p : Principal) (r : Resource)
  /-- 观察写：要求已有写授权，不改变矩阵。 -/
  | write (p : Principal) (r : Resource)
  /-- 读授权：策略允许时把 `(p, r)` 加入读矩阵。 -/
  | grantRead (p : Principal) (r : Resource)
  /-- 写授权：策略允许时把 `(p, r)` 加入写矩阵。 -/
  | grantWrite (p : Principal) (r : Resource)
  /-- 撤销：删除 `(p, r)` 的读/写授权。 -/
  | revoke (p : Principal) (r : Resource)

/-- 参考模型的初始状态谓词：两张矩阵全空。 -/
def refInit (s : RefState) : Prop :=
  ∀ p r, s.readA p r = false ∧ s.writeA p r = false

/-- 主体 → 租户（参考配置）：主体标识即租户。 -/
def refPrincipalTenant (p : Principal) : Tenant := p.id

/-- 资源 → 归属租户（参考配置）：资源标识即租户。 -/
def refResourceTenant (r : Resource) : Tenant := r.id

/-- 参考配置的有限资源域：每个主体可触达「自己的资源」与「共享面资源」。 -/
def refDomain (p : Principal) : List Resource :=
  [{ id := p.id }, { id := 2 }]

/-- 参考配置：租户 2 的资源是共享面；共享面跨租户只读需显式放行；
写策略只允许写自己的非共享资源。 -/
def refConfig : Config where
  tenantOf := refPrincipalTenant
  ownerOf := refResourceTenant
  shared := fun r => decide (r.id = 2)
  shareAllow := fun _ r => decide (r.id = 2)
  allowRead := fun p r => decide (r.id = p.id ∨ (r.id = 2 ∧ p.id ≠ 2))
  allowWrite := fun p r => decide (r.id = p.id ∧ r.id ≠ 2)
  domain := refDomain

/-- 参考迁移关系。 -/
def refStep : RefState → RefEvent → RefState → Prop
  | s, .read p r, s' =>
      s.readA p r = true ∧ s' = s
  | s, .write p r, s' =>
      s.writeA p r = true ∧ s' = s
  | s, .grantRead p r, s' =>
      refConfig.allowRead p r = true ∧
      (∀ p' r', s'.readA p' r' = grantEntry s.readA p r p' r') ∧
      (∀ p' r', s'.writeA p' r' = s.writeA p' r')
  | s, .grantWrite p r, s' =>
      refConfig.allowWrite p r = true ∧
      (∀ p' r', s'.writeA p' r' = grantEntry s.writeA p r p' r') ∧
      (∀ p' r', s'.readA p' r' = s.readA p' r')
  | s, .revoke p r, s' =>
      (∀ p' r', s'.readA p' r' = revokeEntry s.readA p r p' r') ∧
      (∀ p' r', s'.writeA p' r' = revokeEntry s.writeA p r p' r')

/-- 事件主体投影。 -/
def refActor : RefEvent → Principal
  | .read p _ => p
  | .write p _ => p
  | .grantRead p _ => p
  | .grantWrite p _ => p
  | .revoke p _ => p

/-- 读目标投影。 -/
def refReadTarget : RefEvent → Option Resource
  | .read _ r => some r
  | .write _ _ => none
  | .grantRead _ _ => none
  | .grantWrite _ _ => none
  | .revoke _ _ => none

/-- 写目标投影。 -/
def refWriteTarget : RefEvent → Option Resource
  | .read _ _ => none
  | .write _ r => some r
  | .grantRead _ _ => none
  | .grantWrite _ _ => none
  | .revoke _ _ => none

/-- 读授权目标投影。 -/
def refGrantReadTarget : RefEvent → Option Resource
  | .read _ _ => none
  | .write _ _ => none
  | .grantRead _ r => some r
  | .grantWrite _ _ => none
  | .revoke _ _ => none

/-- 写授权目标投影。 -/
def refGrantWriteTarget : RefEvent → Option Resource
  | .read _ _ => none
  | .write _ _ => none
  | .grantRead _ _ => none
  | .grantWrite _ r => some r
  | .revoke _ _ => none

/-- 撤销目标投影。 -/
def refRevokeTarget : RefEvent → Option Resource
  | .read _ _ => none
  | .write _ _ => none
  | .grantRead _ _ => none
  | .grantWrite _ _ => none
  | .revoke _ r => some r

/-- 状态上的读访问矩阵投影。 -/
def refReadAccess (s : RefState) (p : Principal) (r : Resource) : Bool :=
  s.readA p r

/-- 状态上的写访问矩阵投影。 -/
def refWriteAccess (s : RefState) (p : Principal) (r : Resource) : Bool :=
  s.writeA p r

/-- 参考机制：把上述抽象迁移关系与语义投影打包成 `Mechanism`。 -/
def refMechanism : Mechanism where
  State := RefState
  Event := RefEvent
  init := refInit
  step := refStep
  actor := refActor
  readTarget := refReadTarget
  writeTarget := refWriteTarget
  grantReadTarget := refGrantReadTarget
  grantWriteTarget := refGrantWriteTarget
  revokeTarget := refRevokeTarget
  readAccess := refReadAccess
  writeAccess := refWriteAccess
  principalTenant := refPrincipalTenant
  resourceTenant := refResourceTenant
  domain := refDomain
  policy := refConfig.allowRead
  writePolicy := refConfig.allowWrite

/-- 参考模型的全空初始状态。 -/
def emptyState : RefState where
  readA := fun _ _ => false
  writeA := fun _ _ => false

/-! ## 3. 参考模型的策略语义与机制契约 -/

/-- 参考配置的读策略只放行隔离一致的访问，且目标在有限资源域内。 -/
theorem refConfig_policy_read (p : Principal) (r : Resource)
    (h : refConfig.allowRead p r = true) :
    (refPrincipalTenant p = refResourceTenant r ∨
      (refConfig.shared r = true ∧ refConfig.shareAllow p r = true)) ∧
    r ∈ refDomain p := by
  have hp : r.id = p.id ∨ (r.id = 2 ∧ p.id ≠ 2) := of_decide_eq_true h
  refine ⟨?_, ?_⟩
  · rcases hp with hsame | ⟨h2, _⟩
    · exact Or.inl hsame.symm
    · exact Or.inr ⟨decide_eq_true_iff.mpr h2, decide_eq_true_iff.mpr h2⟩
  · rcases hp with hsame | ⟨h2, _⟩
    · cases r with
      | mk rid =>
        have h' : rid = p.id := hsame
        rw [h']
        exact List.mem_cons_self
    · cases r with
      | mk rid =>
        have h' : rid = 2 := h2
        rw [h']
        exact List.mem_cons_of_mem _ List.mem_cons_self

/-- 参考配置的写策略只放行同租户非共享资源，且目标在有限资源域内。 -/
theorem refConfig_policy_write (p : Principal) (r : Resource)
    (h : refConfig.allowWrite p r = true) :
    refPrincipalTenant p = refResourceTenant r ∧
    refConfig.shared r = false ∧ r ∈ refDomain p := by
  have hp : r.id = p.id ∧ r.id ≠ 2 := of_decide_eq_true h
  rcases hp with ⟨hsame, hne⟩
  refine ⟨hsame.symm, ?_, ?_⟩
  · exact decide_eq_false_iff_not.mpr hne
  · cases r with
    | mk rid =>
      have h' : rid = p.id := hsame
      rw [h']
      exact List.mem_cons_self

/-- 参考模型满足机制契约（契约可满足、非空洞）。 -/
theorem refMechanismCorrect : MechanismCorrect refMechanism refConfig := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- 1) 初始状态无任何授权
    intro s hs p r
    exact hs p r
  · -- 2) 读事件：已有读授权，矩阵不变
    intro s e s' r hstep hrt
    simp only [refMechanism] at hstep hrt ⊢
    cases e with
    | read p r0 =>
      simp only [refStep, refReadTarget, refActor, refReadAccess, refWriteAccess] at hstep hrt ⊢
      injection hrt with hr
      rw [hr] at hstep
      refine ⟨hstep.1, ?_, ?_⟩
      · intro p' r'; rw [hstep.2]
      · intro p' r'; rw [hstep.2]
    | write p r0 =>
      simp only [refReadTarget] at hrt
      cases hrt
    | grantRead p r0 =>
      simp only [refReadTarget] at hrt
      cases hrt
    | grantWrite p r0 =>
      simp only [refReadTarget] at hrt
      cases hrt
    | revoke p r0 =>
      simp only [refReadTarget] at hrt
      cases hrt
  · -- 3) 写事件：已有写授权，矩阵不变
    intro s e s' r hstep hwt
    simp only [refMechanism] at hstep hwt ⊢
    cases e with
    | read p r0 =>
      simp only [refWriteTarget] at hwt
      cases hwt
    | write p r0 =>
      simp only [refStep, refWriteTarget, refActor, refReadAccess, refWriteAccess] at hstep hwt ⊢
      injection hwt with hr
      rw [hr] at hstep
      refine ⟨hstep.1, ?_, ?_⟩
      · intro p' r'; rw [hstep.2]
      · intro p' r'; rw [hstep.2]
    | grantRead p r0 =>
      simp only [refWriteTarget] at hwt
      cases hwt
    | grantWrite p r0 =>
      simp only [refWriteTarget] at hwt
      cases hwt
    | revoke p r0 =>
      simp only [refWriteTarget] at hwt
      cases hwt
  · -- 4) 读授权事件：策略允许，且唯一变化是加入 (actor, r)
    intro s e s' r hstep hgr
    simp only [refMechanism] at hstep hgr ⊢
    cases e with
    | read p r0 =>
      simp only [refGrantReadTarget] at hgr
      cases hgr
    | write p r0 =>
      simp only [refGrantReadTarget] at hgr
      cases hgr
    | grantRead p r0 =>
      simp only [refStep, refGrantReadTarget, refActor, refReadAccess, refWriteAccess] at hstep hgr ⊢
      injection hgr with hr
      rw [hr] at hstep
      exact hstep
    | grantWrite p r0 =>
      simp only [refGrantReadTarget] at hgr
      cases hgr
    | revoke p r0 =>
      simp only [refGrantReadTarget] at hgr
      cases hgr
  · -- 5) 写授权事件：策略允许，且唯一变化是加入 (actor, r)
    intro s e s' r hstep hgw
    simp only [refMechanism] at hstep hgw ⊢
    cases e with
    | read p r0 =>
      simp only [refGrantWriteTarget] at hgw
      cases hgw
    | write p r0 =>
      simp only [refGrantWriteTarget] at hgw
      cases hgw
    | grantRead p r0 =>
      simp only [refGrantWriteTarget] at hgw
      cases hgw
    | grantWrite p r0 =>
      simp only [refStep, refGrantWriteTarget, refActor, refReadAccess, refWriteAccess] at hstep hgw ⊢
      injection hgw with hr
      rw [hr] at hstep
      exact hstep
    | revoke p r0 =>
      simp only [refGrantWriteTarget] at hgw
      cases hgw
  · -- 6) 撤销事件：唯一变化是删除 (actor, r)
    intro s e s' r hstep hrv
    simp only [refMechanism] at hstep hrv ⊢
    cases e with
    | read p r0 =>
      simp only [refRevokeTarget] at hrv
      cases hrv
    | write p r0 =>
      simp only [refRevokeTarget] at hrv
      cases hrv
    | grantRead p r0 =>
      simp only [refRevokeTarget] at hrv
      cases hrv
    | grantWrite p r0 =>
      simp only [refRevokeTarget] at hrv
      cases hrv
    | revoke p r0 =>
      simp only [refStep, refRevokeTarget, refActor, refReadAccess, refWriteAccess] at hstep hrv ⊢
      injection hrv with hr
      rw [hr] at hstep
      exact hstep
  · -- 7) 静默事件：五类目标全 none ⇒ 矩阵不变
    intro s e s' hstep hrt hwt hgr hgw hrv
    simp only [refMechanism] at hstep hrt hwt hgr hgw hrv ⊢
    cases e with
    | read p r0 =>
      simp only [refReadTarget] at hrt
      cases hrt
    | write p r0 =>
      simp only [refWriteTarget] at hwt
      cases hwt
    | grantRead p r0 =>
      simp only [refGrantReadTarget] at hgr
      cases hgr
    | grantWrite p r0 =>
      simp only [refGrantWriteTarget] at hgw
      cases hgw
    | revoke p r0 =>
      simp only [refRevokeTarget] at hrv
      cases hrv
  · -- 8) 策略语义
    refine ⟨?_, ?_⟩
    · intro p r hp
      simp only [refMechanism] at hp ⊢
      exact refConfig_policy_read p r hp
    · intro p r hp
      simp only [refMechanism] at hp ⊢
      exact refConfig_policy_write p r hp

/-- 参考配置匹配参考机制（适配器可 `rfl` 证明的形态）。 -/
theorem refConfigMatches : ConfigMatches refMechanism refConfig := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p; rfl
  · intro r; rfl
  · intro p r; rfl
  · intro p r; rfl
  · intro p r; exact Iff.rfl

/-! ## 4. 单步基础引理 -/

/-- 读矩阵单步变化：只可能是「读授权加入」「撤销删除」「不变」。 -/
theorem read_step_delta {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s') :
    (∃ r, M.grantReadTarget e = some r ∧ M.policy (M.actor e) r = true ∧
      (∀ p r', M.readAccess s' p r' = grantEntry (M.readAccess s) (M.actor e) r p r'))
    ∨ (∃ r, M.revokeTarget e = some r ∧
      (∀ p r', M.readAccess s' p r' = revokeEntry (M.readAccess s) (M.actor e) r p r'))
    ∨ (∀ p r', M.readAccess s' p r' = M.readAccess s p r') := by
  obtain ⟨_, hReadObs, hWriteObs, hGrantRead, hGrantWrite, hRevoke, hInert, _, _⟩ := hMech
  cases hgr : M.grantReadTarget e with
  | some r =>
    have hres := hGrantRead s e s' r hstep hgr
    exact Or.inl ⟨r, rfl, hres.1, hres.2.1⟩
  | none =>
    cases hgw : M.grantWriteTarget e with
    | some r =>
      have hres := hGrantWrite s e s' r hstep hgw
      exact Or.inr (Or.inr hres.2.2)
    | none =>
      cases hrv : M.revokeTarget e with
      | some r =>
        have hres := hRevoke s e s' r hstep hrv
        exact Or.inr (Or.inl ⟨r, rfl, hres.1⟩)
      | none =>
        cases hrt : M.readTarget e with
        | some r =>
          have hres := hReadObs s e s' r hstep hrt
          exact Or.inr (Or.inr hres.2.1)
        | none =>
          cases hwt : M.writeTarget e with
          | some r =>
            have hres := hWriteObs s e s' r hstep hwt
            exact Or.inr (Or.inr hres.2.1)
          | none =>
            exact Or.inr (Or.inr (hInert s e s' hstep hrt hwt hgr hgw hrv).1)

/-- 写矩阵单步变化：只可能是「写授权加入」「撤销删除」「不变」。 -/
theorem write_step_delta {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s') :
    (∃ r, M.grantWriteTarget e = some r ∧ M.writePolicy (M.actor e) r = true ∧
      (∀ p r', M.writeAccess s' p r' = grantEntry (M.writeAccess s) (M.actor e) r p r'))
    ∨ (∃ r, M.revokeTarget e = some r ∧
      (∀ p r', M.writeAccess s' p r' = revokeEntry (M.writeAccess s) (M.actor e) r p r'))
    ∨ (∀ p r', M.writeAccess s' p r' = M.writeAccess s p r') := by
  obtain ⟨_, hReadObs, hWriteObs, hGrantRead, hGrantWrite, hRevoke, hInert, _, _⟩ := hMech
  cases hgr : M.grantReadTarget e with
  | some r =>
    have hres := hGrantRead s e s' r hstep hgr
    exact Or.inr (Or.inr hres.2.2)
  | none =>
    cases hgw : M.grantWriteTarget e with
    | some r =>
      have hres := hGrantWrite s e s' r hstep hgw
      exact Or.inl ⟨r, rfl, hres.1, hres.2.1⟩
    | none =>
      cases hrv : M.revokeTarget e with
      | some r =>
        have hres := hRevoke s e s' r hstep hrv
        exact Or.inr (Or.inl ⟨r, rfl, hres.2⟩)
      | none =>
        cases hrt : M.readTarget e with
        | some r =>
          have hres := hReadObs s e s' r hstep hrt
          exact Or.inr (Or.inr hres.2.2)
        | none =>
          cases hwt : M.writeTarget e with
          | some r =>
            have hres := hWriteObs s e s' r hstep hwt
            exact Or.inr (Or.inr hres.2.2)
          | none =>
            exact Or.inr (Or.inr (hInert s e s' hstep hrt hwt hgr hgw hrv).2)

/-- 一步之后新出现的读授权，要么旧状态已有，要么是事件主体刚获得的、
策略允许的授权。 -/
theorem read_entry_cases {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s')
    {p : Principal} {r : Resource} (haccess : M.readAccess s' p r = true) :
    M.readAccess s p r = true ∨
      (p = M.actor e ∧ M.grantReadTarget e = some r ∧ M.policy (M.actor e) r = true) := by
  rcases read_step_delta hMech hstep with ⟨r0, hgr, hpol, hdelta⟩
    | ⟨r0, _, hdelta⟩ | hdelta
  · rw [hdelta p r] at haccess
    rcases (grantEntry_true_iff (M.readAccess s) (M.actor e) r0 p r).mp haccess with
      hold | ⟨hp, hr⟩
    · exact Or.inl hold
    · rw [← hr] at hgr hpol
      exact Or.inr ⟨hp, hgr, hpol⟩
  · rw [hdelta p r] at haccess
    exact Or.inl (revokeEntry_sound _ _ _ _ _ haccess)
  · exact Or.inl ((hdelta p r).symm.trans haccess)

/-- 一步之后新出现的写授权，要么旧状态已有，要么是事件主体刚获得的、
策略允许的授权。 -/
theorem write_entry_cases {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s')
    {p : Principal} {r : Resource} (haccess : M.writeAccess s' p r = true) :
    M.writeAccess s p r = true ∨
      (p = M.actor e ∧ M.grantWriteTarget e = some r ∧ M.writePolicy (M.actor e) r = true) := by
  rcases write_step_delta hMech hstep with ⟨r0, hgw, hpol, hdelta⟩
    | ⟨r0, _, hdelta⟩ | hdelta
  · rw [hdelta p r] at haccess
    rcases (grantEntry_true_iff (M.writeAccess s) (M.actor e) r0 p r).mp haccess with
      hold | ⟨hp, hr⟩
    · exact Or.inl hold
    · rw [← hr] at hgw hpol
      exact Or.inr ⟨hp, hgw, hpol⟩
  · rw [hdelta p r] at haccess
    exact Or.inl (revokeEntry_sound _ _ _ _ _ haccess)
  · exact Or.inl ((hdelta p r).symm.trans haccess)

/-- 非事件主体的读矩阵行在一步之后不变。 -/
theorem read_row_unchanged {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s')
    {p : Principal} (hp : p ≠ M.actor e) :
    ∀ r, M.readAccess s' p r = M.readAccess s p r := by
  rcases read_step_delta hMech hstep with ⟨r0, _, _, hdelta⟩ | ⟨r0, _, hdelta⟩ | hdelta
  · intro r
    rw [hdelta p r, grantEntry_of_ne _ _ _ _ _ hp]
  · intro r
    rw [hdelta p r, revokeEntry_of_ne _ _ _ _ _ hp]
  · intro r
    exact hdelta p r

/-- 非事件主体的写矩阵行在一步之后不变。 -/
theorem write_row_unchanged {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg)
    {s : M.State} {e : M.Event} {s' : M.State} (hstep : M.step s e s')
    {p : Principal} (hp : p ≠ M.actor e) :
    ∀ r, M.writeAccess s' p r = M.writeAccess s p r := by
  rcases write_step_delta hMech hstep with ⟨r0, _, _, hdelta⟩ | ⟨r0, _, hdelta⟩ | hdelta
  · intro r
    rw [hdelta p r, grantEntry_of_ne _ _ _ _ _ hp]
  · intro r
    rw [hdelta p r, revokeEntry_of_ne _ _ _ _ _ hp]
  · intro r
    exact hdelta p r

/-! ## 5. 不变量的初态与保持性 -/

/-- 初态满足 `NoCrossRead`。 -/
theorem no_cross_read_init {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → NoCrossRead M cfg s := by
  intro s hs p r haccess
  obtain ⟨hEmpty, _⟩ := hMech
  have hf : M.readAccess s p r = false := (hEmpty s hs p r).1
  rw [hf] at haccess
  cases haccess

/-- 初态满足 `NoCrossWrite`。 -/
theorem no_cross_write_init {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → NoCrossWrite M cfg s := by
  intro s hs p r haccess
  obtain ⟨hEmpty, _⟩ := hMech
  have hf : M.writeAccess s p r = false := (hEmpty s hs p r).2
  rw [hf] at haccess
  cases haccess

/-- 初态满足 `SharedSurfaceControlled`。 -/
theorem shared_surface_controlled_init {M : Mechanism} {cfg : Config}
    (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → SharedSurfaceControlled M cfg s := by
  intro s hs
  obtain ⟨hEmpty, _⟩ := hMech
  have hread : ∀ p r, M.readAccess s p r = false := fun p r => (hEmpty s hs p r).1
  have hwrite : ∀ p r, M.writeAccess s p r = false := fun p r => (hEmpty s hs p r).2
  refine ⟨?_, ?_⟩
  · intro p r _ _ haccess
    rw [hread p r] at haccess
    cases haccess
  · intro p r _
    rw [hwrite p r]

/-- 初态满足 `ResourceBounded`。 -/
theorem resource_bounded_init {M : Mechanism} {cfg : Config} (hMech : MechanismCorrect M cfg) :
    ∀ s, M.init s → ResourceBounded M cfg s := by
  intro s hs
  obtain ⟨hEmpty, _⟩ := hMech
  have hread : ∀ p r, M.readAccess s p r = false := fun p r => (hEmpty s hs p r).1
  have hwrite : ∀ p r, M.writeAccess s p r = false := fun p r => (hEmpty s hs p r).2
  refine ⟨?_, ?_⟩
  · intro p r haccess
    rw [hread p r] at haccess
    cases haccess
  · intro p r haccess
    rw [hwrite p r] at haccess
    cases haccess

/-- `NoCrossRead` 在单步下保持。 -/
theorem no_cross_read_step {M : Mechanism} {cfg : Config}
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    {s : M.State} {e : M.Event} {s' : M.State}
    (hI : NoCrossRead M cfg s) (hstep : M.step s e s') :
    NoCrossRead M cfg s' := by
  rcases hCfg with ⟨hTenP, hTenR, _, _, _⟩
  intro p r haccess
  rcases read_entry_cases hMech hstep haccess with hold | ⟨hp, _, hpol⟩
  · exact hI p r hold
  · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
    obtain ⟨hPolRead, _⟩ := hPol
    rcases (hPolRead (M.actor e) r hpol).1 with hsame | ⟨hshared, _⟩
    · rw [hp]
      exact Or.inl (((hTenP (M.actor e)).symm.trans hsame).trans (hTenR r))
    · rw [hp]
      exact Or.inr hshared

/-- `NoCrossWrite` 在单步下保持。 -/
theorem no_cross_write_step {M : Mechanism} {cfg : Config}
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    {s : M.State} {e : M.Event} {s' : M.State}
    (hI : NoCrossWrite M cfg s) (hstep : M.step s e s') :
    NoCrossWrite M cfg s' := by
  rcases hCfg with ⟨hTenP, hTenR, _, _, _⟩
  intro p r haccess
  rcases write_entry_cases hMech hstep haccess with hold | ⟨hp, _, hpol⟩
  · exact hI p r hold
  · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
    obtain ⟨_, hPolWrite⟩ := hPol
    rcases hPolWrite (M.actor e) r hpol with ⟨hsame, hshared, _⟩
    rw [hp]
    exact ⟨((hTenP (M.actor e)).symm.trans hsame).trans (hTenR r), hshared⟩

/-- `SharedSurfaceControlled` 在单步下保持。 -/
theorem shared_surface_controlled_step {M : Mechanism} {cfg : Config}
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    {s : M.State} {e : M.Event} {s' : M.State}
    (hI : SharedSurfaceControlled M cfg s) (hstep : M.step s e s') :
    SharedSurfaceControlled M cfg s' := by
  rcases hI with ⟨hIread, hIwrite⟩
  rcases hCfg with ⟨hTenP, hTenR, _, _, _⟩
  constructor
  · intro p r hShared hCross haccess
    rcases read_entry_cases hMech hstep haccess with hold | ⟨hp, _, hpol⟩
    · exact hIread p r hShared hCross hold
    · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
      obtain ⟨hPolRead, _⟩ := hPol
      rcases (hPolRead (M.actor e) r hpol).1 with hsame | ⟨_, hshare⟩
      · rw [hp] at hCross
        exact absurd (((hTenP (M.actor e)).symm.trans hsame).trans (hTenR r)) hCross
      · rw [hp]
        exact hshare
  · intro p r hShared
    cases hacc : M.writeAccess s' p r with
    | false => rfl
    | true =>
      rcases write_entry_cases hMech hstep hacc with hold | ⟨_, _, hpol⟩
      · rw [hIwrite p r hShared] at hold
        cases hold
      · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
        obtain ⟨_, hPolWrite⟩ := hPol
        rcases hPolWrite (M.actor e) r hpol with ⟨_, hshared, _⟩
        rw [hShared] at hshared
        cases hshared

/-- `ResourceBounded` 在单步下保持。 -/
theorem resource_bounded_step {M : Mechanism} {cfg : Config}
    (hMech : MechanismCorrect M cfg) (hCfg : ConfigMatches M cfg)
    {s : M.State} {e : M.Event} {s' : M.State}
    (hI : ResourceBounded M cfg s) (hstep : M.step s e s') :
    ResourceBounded M cfg s' := by
  rcases hI with ⟨hIread, hIwrite⟩
  rcases hCfg with ⟨_, _, _, _, hDom⟩
  constructor
  · intro p r haccess
    rcases read_entry_cases hMech hstep haccess with hold | ⟨hp, _, hpol⟩
    · exact hIread p r hold
    · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
      obtain ⟨hPolRead, _⟩ := hPol
      have hmem : r ∈ M.domain (M.actor e) := (hPolRead (M.actor e) r hpol).2
      rw [hp]
      exact (hDom (M.actor e) r).mp hmem
  · intro p r haccess
    rcases write_entry_cases hMech hstep haccess with hold | ⟨hp, _, hpol⟩
    · exact hIwrite p r hold
    · obtain ⟨_, _, _, _, _, _, _, hPol⟩ := hMech
      obtain ⟨_, hPolWrite⟩ := hPol
      have hmem : r ∈ M.domain (M.actor e) := (hPolWrite (M.actor e) r hpol).2.2
      rw [hp]
      exact (hDom (M.actor e) r).mp hmem

/-- 跨租户单步非干扰：威胁模型中的攻击步骤若不改变事件的租户边界，
则主体 `p` 的单步观察不变。 -/
theorem noninterference_step {M : Mechanism} {cfg : Config}
    {s : M.State} {e : M.Event} {s' : M.State} (hMech : MechanismCorrect M cfg)
    (hstep : M.step s e s') {p : Principal}
    (hcross : cfg.tenantOf (M.actor e) ≠ cfg.tenantOf p) :
    ObsEq M p s s' := by
  have hp : p ≠ M.actor e := by
    intro hpe
    exact hcross (congrArg cfg.tenantOf hpe).symm
  exact ⟨read_row_unchanged hMech hstep hp, write_row_unchanged hMech hstep hp⟩

end SecarchIsolation