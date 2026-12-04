/-
  SecarchAdapterK8s.Model
  =======================

  Kubernetes 公开模型（**只建模公开 API 文档描述的行为，不建模真实集群**）。

  统一状态/事件
  -------------
  本适配器在**同一个** `K8sState` / `K8sEvent` 上构造两个抽象机制：

  * `isoMechanism : SecarchIsolation.Mechanism`
    —— 隔离面：Namespace 边界 + RBAC 授权 + NetworkPolicy 默认拒绝 + 共享面放行；
  * `medMechanism : SecarchMediation.Mechanism`
    —— 策略执行面：ValidatingAdmissionPolicy（PEP）× Pod Security Admission（PDP）。

  状态字段的公开含义（对应真实 Kubernetes 对象，仅作投影，不存真实集群）：

  * `readAccess p r` / `writeAccess p r`：主体 `p` 对资源 `r` 的**生效**读/写授权，
    由 RBAC RoleBinding 与 NetworkPolicy 的放行结果取交集后投影（见 README「模型外内容」）；
  * `gen`：策略/凭据代数，对应 service account token 的投影代数；
  * `revoked`：被撤销的主体（对应 TokenReview / 绑定删除后的主体集合）；
  * `pepOn`：admission 控制器（webhook/VAP）是否在位；
  * `tokens`：已签发的 admission 许可（检查结论）及代数；
  * `checks`：admission 检查记录（对应 audit 事件中的准入判定）；
  * `effects`：实际生效的 Pod 创建记录（对应 apiserver 已持久化的 Pod）。

  事件：

  * 隔离事件：`grantRead` / `grantWrite` / `revoke` / `readObs` / `writeObs` /
    `enforceNetworkPolicy`（NetworkPolicy 收敛，抽象上不改变授权矩阵，见 README）；
  * 策略事件：`admissionCheck`（PEP 检查并签发/清空许可）、`createPod`
    （PEP 在位 + 持当前代许可 + PDP 允许后生效）、`rotateCredential`
    （推进代数并撤销主体，对应凭据轮换）。

  模型中的标识约定（README「配置样例」节有映射表）：

  * `tenantOfPrincipal p = p.id / 100`：principal id 的百位段是租户；
  * `resourceOwner r = r.id / 100`：resource id 的百位段是归属租户；
  * `r.id = 900` 为共享面资源（跨租户只读，需 `shareAllow` 显式放行）；
  * 有限资源域 `domainOf p`：本租户的两个资源 + 共享面资源。
-/
import SecarchCore.Basic
import SecarchCore.Threats
import SecarchIsolation
import SecarchMediation

namespace SecarchAdapterK8s

open SecarchIsolation
open SecarchMediation

/-! ## 1. 公开对象标识与租户/归属投影 -/

/-- 主体 → 租户：principal id 的百位段（`100..199` 为租户 1，`200..299` 为租户 2）。 -/
def tenantOfPrincipal (p : Principal) : Tenant := p.id / 100

/-- 资源 → 归属租户：resource id 的百位段。 -/
def resourceOwner (r : Resource) : Tenant := r.id / 100

/-- 共享面资源：`r.id = 900`（对应集群级共享 ConfigMap / 服务端点）。 -/
def isSharedResource (r : Resource) : Bool := decide (r.id = 900)

/-- 共享面显式放行：仅租户 1 被显式授权只读共享面（对应一条只读 RoleBinding）。 -/
def shareAllowFor (p : Principal) (r : Resource) : Bool :=
  decide (isSharedResource r = true ∧ tenantOfPrincipal p = 1)

/-- 主体的有限资源域：本租户两个资源 + 共享面资源。 -/
def domainOf (p : Principal) : List Resource :=
  [{ id := tenantOfPrincipal p * 100 + 1 }, { id := tenantOfPrincipal p * 100 + 2 }, { id := 900 }]

/-- 读策略（RBAC + NetworkPolicy 生效投影）：域内，且同租户或共享面显式放行。 -/
def isoPolicy (p : Principal) (r : Resource) : Bool :=
  decide (r ∈ domainOf p) &&
    (decide (tenantOfPrincipal p = resourceOwner r) || shareAllowFor p r)

/-- 写策略：域内、同租户、且非共享面。 -/
def isoWritePolicy (p : Principal) (r : Resource) : Bool :=
  decide (r ∈ domainOf p) && decide (tenantOfPrincipal p = resourceOwner r) &&
    decide (isSharedResource r = false)

/-- 策略语义（读）：`isoPolicy` 放行 ⇒ 同租户或共享面显式放行，且落在有限资源域内。 -/
theorem isoPolicy_read_sound (p : Principal) (r : Resource) (h : isoPolicy p r = true) :
    (tenantOfPrincipal p = resourceOwner r ∨
      (isSharedResource r = true ∧ shareAllowFor p r = true))
    ∧ r ∈ domainOf p := by
  unfold isoPolicy at h
  rw [Bool.and_eq_true, Bool.or_eq_true] at h
  obtain ⟨hdom, hsame | hshare⟩ := h
  · exact ⟨Or.inl (of_decide_eq_true hsame), of_decide_eq_true hdom⟩
  · exact ⟨Or.inr ⟨(of_decide_eq_true hshare).1, hshare⟩, of_decide_eq_true hdom⟩

/-- 策略语义（写）：`isoWritePolicy` 放行 ⇒ 同租户、非共享面，且落在有限资源域内。 -/
theorem isoPolicy_write_sound (p : Principal) (r : Resource) (h : isoWritePolicy p r = true) :
    tenantOfPrincipal p = resourceOwner r ∧ isSharedResource r = false ∧ r ∈ domainOf p := by
  unfold isoWritePolicy at h
  rw [Bool.and_eq_true, Bool.and_eq_true] at h
  obtain ⟨⟨hdom, hsame⟩, hnot⟩ := h
  exact ⟨of_decide_eq_true hsame, of_decide_eq_true hnot, of_decide_eq_true hdom⟩

/-! ## 2. 公开准入策略语义（PDP） -/

/-- 准入策略语义（ValidatingAdmissionPolicy + PSA restricted 的抽象）：

* `action = 0`：普通 Pod 创建，允许；
* `action = 1`：privileged / allowPrivilegeEscalation，`denyPrivileged` 时拒绝；
* `action = 2`：hostPath 卷，`denyHostPath` 时拒绝；
* `action = 3`：hostNetwork，`denyHostNetwork` 时拒绝；
* 其余 action：`defaultFailClosed` 时返回 deny（fail-closed），否则交给 `defaultDeny`。
-/
def admissionPolicy (denyPrivileged denyHostPath denyHostNetwork defaultFailClosed : Bool) :
    Request → Option Decision
  | r =>
    match r.action with
    | 0 => some .allow
    | 1 => if denyPrivileged then some .deny else some .allow
    | 2 => if denyHostPath then some .deny else some .allow
    | 3 => if denyHostNetwork then some .deny else some .allow
    | _ => if defaultFailClosed then some .deny else none

/-- 策略执行面的规范配置投影（`restrictedBaseline` 的抽象视图）：
PDP 拒绝 privileged / hostPath / hostNetwork，默认拒绝，PEP 在位。 -/
def canonicalMediationConfig : SecarchMediation.Config where
  pdpPolicy := admissionPolicy true true true true
  defaultDeny := true
  pepEnabled := true

/-! ## 3. 统一状态与事件 -/

/-- Kubernetes 公开模型状态（两个机制共用）。 -/
structure K8sState where
  /-- 生效读授权矩阵（RBAC ∩ NetworkPolicy 投影）。 -/
  readAccess : Matrix
  /-- 生效写授权矩阵。 -/
  writeAccess : Matrix
  /-- 策略/凭据代数（service account token 代数投影）。 -/
  gen : Nat
  /-- 被撤销的主体（绑定删除 / TokenReview 失效后的主体集合）。 -/
  revoked : List Subject
  /-- admission 控制器（PEP）是否在位。 -/
  pepOn : Bool
  /-- 已签发的 admission 许可（请求 × 代数）。 -/
  tokens : List (Request × Nat)
  /-- admission 检查记录（audit 事件投影）。 -/
  checks : List CheckRecord
  /-- 实际生效的 Pod 创建记录。 -/
  effects : List EffectRecord

/-- 统一事件：前 6 个是隔离面事件，后 3 个是策略执行面事件。 -/
inductive K8sEvent where
  /-- 新增一条 RBAC 授权（读）。 -/
  | grantRead (p : Principal) (r : Resource)
  /-- 新增一条 RBAC 授权（写）。 -/
  | grantWrite (p : Principal) (r : Resource)
  /-- 撤销一条授权（读+写，对应 RoleBinding 删除）。 -/
  | revoke (p : Principal) (r : Resource)
  /-- 主体读取一个资源（Workload 读取面）。 -/
  | readObs (p : Principal) (r : Resource)
  /-- 主体写一个资源（Workload 写入面）。 -/
  | writeObs (p : Principal) (r : Resource)
  /-- NetworkPolicy 收敛：抽象上不改变授权矩阵（数据面执行在模型外）。 -/
  | enforceNetworkPolicy
  /-- admission 检查（PEP 调用 PDP 并签发/清空许可）。 -/
  | admissionCheck (req : Request)
  /-- Pod 创建生效（PEP 在位 + 持当前代许可 + PDP 允许）。 -/
  | createPod (req : Request)
  /-- 凭据轮换 / 主体撤销：推进代数并清空全部旧许可。 -/
  | rotateCredential (subj : Subject)

/-- 两个机制共用的初始状态谓词：矩阵全空、无历史、PEP 在位。 -/
def k8sInit (s : K8sState) : Prop :=
  (∀ p r, s.readAccess p r = false ∧ s.writeAccess p r = false) ∧
  s.gen = 0 ∧ s.revoked = [] ∧ s.pepOn = true ∧ s.tokens = [] ∧
  s.checks = [] ∧ s.effects = []

/-- 空初始状态。 -/
def emptyK8sState : K8sState where
  readAccess := fun _ _ => false
  writeAccess := fun _ _ => false
  gen := 0
  revoked := []
  pepOn := true
  tokens := []
  checks := []
  effects := []

/-- 初始状态可满足（非空洞性基础）。 -/
theorem emptyK8sState_init : k8sInit emptyK8sState :=
  ⟨fun _ _ => ⟨rfl, rfl⟩, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-! ## 4. 隔离面：`SecarchIsolation.Mechanism` 实例化 -/

/-- 隔离迁移关系。授权事件按策略判定后更新矩阵；观察事件要求已有授权且不改矩阵；
`enforceNetworkPolicy` 与策略执行面事件在隔离投影下是静默事件（不改变授权矩阵）。 -/
def isoStep : K8sState → K8sEvent → K8sState → Prop
  | s, .grantRead p r, s' =>
      isoPolicy p r = true ∧
      (∀ p' r', s'.readAccess p' r' = grantEntry s.readAccess p r p' r') ∧
      (∀ p' r', s'.writeAccess p' r' = s.writeAccess p' r')
  | s, .grantWrite p r, s' =>
      isoWritePolicy p r = true ∧
      (∀ p' r', s'.writeAccess p' r' = grantEntry s.writeAccess p r p' r') ∧
      (∀ p' r', s'.readAccess p' r' = s.readAccess p' r')
  | s, .revoke p r, s' =>
      (∀ p' r', s'.readAccess p' r' = revokeEntry s.readAccess p r p' r') ∧
      (∀ p' r', s'.writeAccess p' r' = revokeEntry s.writeAccess p r p' r')
  | s, .readObs p r, s' => s.readAccess p r = true ∧ s' = s
  | s, .writeObs p r, s' => s.writeAccess p r = true ∧ s' = s
  | s, .enforceNetworkPolicy, s' => s' = s
  | s, .admissionCheck _, s' => s' = s
  | s, .createPod _, s' => s' = s
  | s, .rotateCredential _, s' => s' = s

/-- 隔离事件主体投影（策略执行面事件在隔离投影下无主体，取保留值 `⟨0⟩`）。 -/
def isoActor : K8sEvent → Principal
  | .grantRead p _ => p
  | .grantWrite p _ => p
  | .revoke p _ => p
  | .readObs p _ => p
  | .writeObs p _ => p
  | .enforceNetworkPolicy => { id := 0 }
  | .admissionCheck _ => { id := 0 }
  | .createPod _ => { id := 0 }
  | .rotateCredential _ => { id := 0 }

/-- 读目标投影。 -/
def isoReadTarget : K8sEvent → Option Resource
  | .readObs _ r => some r
  | _ => none

/-- 写目标投影。 -/
def isoWriteTarget : K8sEvent → Option Resource
  | .writeObs _ r => some r
  | _ => none

/-- 读授权目标投影。 -/
def isoGrantReadTarget : K8sEvent → Option Resource
  | .grantRead _ r => some r
  | _ => none

/-- 写授权目标投影。 -/
def isoGrantWriteTarget : K8sEvent → Option Resource
  | .grantWrite _ r => some r
  | _ => none

/-- 撤销目标投影。 -/
def isoRevokeTarget : K8sEvent → Option Resource
  | .revoke _ r => some r
  | _ => none

/-- 状态上的读矩阵投影。 -/
def isoReadAccess (s : K8sState) (p : Principal) (r : Resource) : Bool := s.readAccess p r

/-- 状态上的写矩阵投影。 -/
def isoWriteAccess (s : K8sState) (p : Principal) (r : Resource) : Bool := s.writeAccess p r

/-- 隔离机制实例：同一 `K8sState` / `K8sEvent` 上的 `SecarchIsolation.Mechanism`。 -/
def isoMechanism : SecarchIsolation.Mechanism where
  State := K8sState
  Event := K8sEvent
  init := k8sInit
  step := isoStep
  actor := isoActor
  readTarget := isoReadTarget
  writeTarget := isoWriteTarget
  grantReadTarget := isoGrantReadTarget
  grantWriteTarget := isoGrantWriteTarget
  revokeTarget := isoRevokeTarget
  readAccess := isoReadAccess
  writeAccess := isoWriteAccess
  principalTenant := tenantOfPrincipal
  resourceTenant := resourceOwner
  domain := domainOf
  policy := isoPolicy
  writePolicy := isoWritePolicy

/-- 隔离机制的规范配置投影（`restrictedBaseline` 的抽象视图）。 -/
def canonicalIsolationConfig : SecarchIsolation.Config where
  tenantOf := tenantOfPrincipal
  ownerOf := resourceOwner
  shared := isSharedResource
  shareAllow := shareAllowFor
  allowRead := isoPolicy
  allowWrite := isoWritePolicy
  domain := domainOf

/-- 机制契约（隔离面）：证明**模型**落在抽象契约内（真实集群是否如此是假设 A-MECH-isolation）。

除共享面语义（`shared` / `shareAllow`）外，契约只依赖机制自身的策略投影，
因此该引理对满足共享面一致性的任意配置成立，供伴随定理构造「配置失配」反例。 -/
theorem isoMechanismCorrect_of (cfg : SecarchIsolation.Config)
    (hShared : ∀ r, cfg.shared r = isSharedResource r)
    (hShareAllow : ∀ p r, cfg.shareAllow p r = shareAllowFor p r) :
    SecarchIsolation.MechanismCorrect isoMechanism cfg := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- 1) 初始状态无授权
    intro s hs p r
    exact hs.1 p r
  · -- 2) 读事件：已有读授权、矩阵不变
    intro s e s' r hstep hrt
    simp only [isoMechanism] at hstep hrt ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | grantWrite p r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | revoke p r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | readObs p r0 =>
        simp only [isoStep, isoReadTarget, isoActor, isoReadAccess, isoWriteAccess] at hstep hrt ⊢
        injection hrt with hr
        rw [hr] at hstep
        refine ⟨hstep.1, ?_, ?_⟩
        · intro p' r'; rw [hstep.2]
        · intro p' r'; rw [hstep.2]
    | writeObs p r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | enforceNetworkPolicy =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | admissionCheck r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | createPod r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | rotateCredential subj =>
        simp only [isoReadTarget] at hrt
        cases hrt
  · -- 3) 写事件：已有写授权、矩阵不变
    intro s e s' r hstep hwt
    simp only [isoMechanism] at hstep hwt ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | grantWrite p r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | revoke p r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | readObs p r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | writeObs p r0 =>
        simp only [isoStep, isoWriteTarget, isoActor, isoReadAccess, isoWriteAccess] at hstep hwt ⊢
        injection hwt with hr
        rw [hr] at hstep
        refine ⟨hstep.1, ?_, ?_⟩
        · intro p' r'; rw [hstep.2]
        · intro p' r'; rw [hstep.2]
    | enforceNetworkPolicy =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | admissionCheck r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | createPod r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | rotateCredential subj =>
        simp only [isoWriteTarget] at hwt
        cases hwt
  · -- 4) 读授权事件：策略允许，唯一变化是加入 (actor, r) 的读授权
    intro s e s' r hstep hgr
    simp only [isoMechanism] at hstep hgr ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoStep, isoGrantReadTarget, isoActor, isoReadAccess, isoWriteAccess] at hstep hgr ⊢
        injection hgr with hr
        rw [hr] at hstep
        exact hstep
    | grantWrite p r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | revoke p r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | readObs p r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | writeObs p r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | enforceNetworkPolicy =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | admissionCheck r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | createPod r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | rotateCredential subj =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
  · -- 5) 写授权事件
    intro s e s' r hstep hgw
    simp only [isoMechanism] at hstep hgw ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | grantWrite p r0 =>
        simp only [isoStep, isoGrantWriteTarget, isoActor, isoReadAccess, isoWriteAccess] at hstep hgw ⊢
        injection hgw with hr
        rw [hr] at hstep
        exact hstep
    | revoke p r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | readObs p r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | writeObs p r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | enforceNetworkPolicy =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | admissionCheck r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | createPod r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | rotateCredential subj =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
  · -- 6) 撤销事件：唯一变化是删除 (actor, r) 的读/写授权
    intro s e s' r hstep hrv
    simp only [isoMechanism] at hstep hrv ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | grantWrite p r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | revoke p r0 =>
        simp only [isoStep, isoRevokeTarget, isoActor, isoReadAccess, isoWriteAccess] at hstep hrv ⊢
        injection hrv with hr
        rw [hr] at hstep
        exact hstep
    | readObs p r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | writeObs p r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | enforceNetworkPolicy =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | admissionCheck r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | createPod r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | rotateCredential subj =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
  · -- 7) 静默事件：五类目标全 none ⇒ 矩阵不变
    intro s e s' hstep hrt hwt hgr hgw hrv
    simp only [isoMechanism] at hstep hrt hwt hgr hgw hrv ⊢
    cases e with
    | grantRead p r0 =>
        simp only [isoGrantReadTarget] at hgr
        cases hgr
    | grantWrite p r0 =>
        simp only [isoGrantWriteTarget] at hgw
        cases hgw
    | revoke p r0 =>
        simp only [isoRevokeTarget] at hrv
        cases hrv
    | readObs p r0 =>
        simp only [isoReadTarget] at hrt
        cases hrt
    | writeObs p r0 =>
        simp only [isoWriteTarget] at hwt
        cases hwt
    | enforceNetworkPolicy =>
        simp only [isoStep] at hstep
        have hm : ∀ p r, s'.readAccess p r = s.readAccess p r := by intro p r; rw [hstep]
        have hn : ∀ p r, s'.writeAccess p r = s.writeAccess p r := by intro p r; rw [hstep]
        exact ⟨hm, hn⟩
    | admissionCheck r0 =>
        simp only [isoStep] at hstep
        have hm : ∀ p r, s'.readAccess p r = s.readAccess p r := by intro p r; rw [hstep]
        have hn : ∀ p r, s'.writeAccess p r = s.writeAccess p r := by intro p r; rw [hstep]
        exact ⟨hm, hn⟩
    | createPod r0 =>
        simp only [isoStep] at hstep
        have hm : ∀ p r, s'.readAccess p r = s.readAccess p r := by intro p r; rw [hstep]
        have hn : ∀ p r, s'.writeAccess p r = s.writeAccess p r := by intro p r; rw [hstep]
        exact ⟨hm, hn⟩
    | rotateCredential subj =>
        simp only [isoStep] at hstep
        have hm : ∀ p r, s'.readAccess p r = s.readAccess p r := by intro p r; rw [hstep]
        have hn : ∀ p r, s'.writeAccess p r = s.writeAccess p r := by intro p r; rw [hstep]
        exact ⟨hm, hn⟩
  · -- 8) 策略语义
    refine ⟨?_, ?_⟩
    · intro p r hp
      simp only [isoMechanism] at hp ⊢
      obtain ⟨hsep, hdom⟩ := isoPolicy_read_sound p r hp
      refine ⟨?_, hdom⟩
      rcases hsep with h | ⟨hs, hsa⟩
      · exact Or.inl h
      · exact Or.inr ⟨by rw [hShared r]; exact hs, by rw [hShareAllow p r]; exact hsa⟩
    · intro p r hp
      simp only [isoMechanism] at hp ⊢
      obtain ⟨hsame, hnot, hdom⟩ := isoPolicy_write_sound p r hp
      exact ⟨hsame, by rw [hShared r]; exact hnot, hdom⟩

/-- 规范配置下隔离机制满足契约（前提语义可行、模型非空洞）。 -/
theorem isoMechanismCorrect :
    SecarchIsolation.MechanismCorrect isoMechanism canonicalIsolationConfig :=
  isoMechanismCorrect_of canonicalIsolationConfig (fun _ => rfl) (fun _ _ => rfl)

/-- 规范配置与隔离机制投影一致。 -/
theorem isoConfigMatches_canonical :
    SecarchIsolation.ConfigMatches isoMechanism canonicalIsolationConfig := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p; rfl
  · intro r; rfl
  · intro p r; rfl
  · intro p r; rfl
  · intro p r; exact Iff.rfl

/-! ## 5. 策略执行面：`SecarchMediation.Mechanism` 实例化 -/

/-- 策略执行面迁移关系（admission PEP/PDP 语义，对应 `ReferenceStep` 结构）：

* `admissionCheck`：PEP 调用 PDP 记录 `CheckRecord`；allow 时签发同代许可；
* `createPod`：要求 PEP 在位、持当前代许可、PDP allow，然后记录 `EffectRecord`；
* `rotateCredential`：推进代数、登记撤销主体、清空全部旧许可。

隔离面事件在策略执行投影下没有迁移（`Inductive` 无对应构造子）。 -/
inductive medStep : K8sState → K8sEvent → K8sState → Prop where
  /-- admission 检查步。 -/
  | check (s : K8sState) (r : Request) :
      medStep s (.admissionCheck r)
        { s with
            checks :=
              s.checks ++
                [{ req := r, dec := pdpDecide canonicalMediationConfig s.revoked r, gen := s.gen }]
            tokens :=
              if pdpDecide canonicalMediationConfig s.revoked r = .allow then
                (r, s.gen) :: s.tokens
              else s.tokens }
  /-- Pod 创建生效步。 -/
  | commit (s : K8sState) (r : Request)
      (_hpep : s.pepOn = true)
      (_htok : (r, s.gen) ∈ s.tokens)
      (_hdec : pdpDecide canonicalMediationConfig s.revoked r = .allow) :
      medStep s (.createPod r)
        { s with
            effects :=
              s.effects ++
                [{ req := r
                   pepDec := pdpDecide canonicalMediationConfig s.revoked r
                   pdpDec := pdpDecide canonicalMediationConfig s.revoked r
                   checkGen := s.gen
                   useGen := s.gen
                   pepOn := s.pepOn }] }
  /-- 凭据轮换 / 撤销步。 -/
  | rotate (s : K8sState) (subj : Subject) :
      medStep s (.rotateCredential subj)
        { s with
            gen := s.gen + 1
            revoked := subj :: s.revoked
            tokens := [] }

/-- 策略执行面事件请求投影。 -/
def medRequest : K8sEvent → Option Request
  | .admissionCheck r => some r
  | .createPod r => some r
  | _ => none

/-- 策略执行面事件效果投影。 -/
def medEffect : K8sEvent → Option Effect
  | .createPod r => some { req := r }
  | _ => none

/-- 策略执行面决策投影（PDP 判定，`revoked` 优先拒绝）。 -/
def medDecision (s : K8sState) (r : Request) : Decision :=
  pdpDecide canonicalMediationConfig s.revoked r

/-- 策略执行机制实例：同一 `K8sState` / `K8sEvent` 上的 `SecarchMediation.Mechanism`。
admission 控制器是 PEP，PSA / ValidatingAdmissionPolicy 是 PDP。 -/
def medMechanism : SecarchMediation.Mechanism where
  State := K8sState
  Event := K8sEvent
  init := k8sInit
  step := medStep
  request := medRequest
  decision := medDecision
  effect := medEffect
  gen := fun s => s.gen
  revoked := fun s => s.revoked
  pepOn := fun s => s.pepOn
  tokens := fun s => s.tokens
  checks := fun s => s.checks
  effects := fun s => s.effects

/-- 策略执行面检查步语义（帮助引理，假设直接落在事件投影上）。 -/
theorem medStep_check_sound (s s' : K8sState) (e : K8sEvent) (r : Request)
    (hstep : medStep s e s') (hreq : medRequest e = some r) (heff : medEffect e = none) :
    s'.checks = s.checks ++ [{ req := r, dec := medDecision s r, gen := s.gen }]
    ∧ s'.tokens = (if medDecision s r = .allow then (r, s.gen) :: s.tokens else s.tokens)
    ∧ s'.gen = s.gen
    ∧ s'.revoked = s.revoked
    ∧ s'.pepOn = s.pepOn
    ∧ s'.effects = s.effects := by
  cases hstep with
  | check r0 =>
      simp only [medRequest, Option.some.injEq] at hreq
      subst hreq
      simp only [medEffect] at heff
      exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
  | commit r0 hpep htok hdec =>
      simp only [medEffect] at heff
      cases heff
  | rotate subj =>
      simp only [medRequest] at hreq
      cases hreq

/-- 策略执行面执行步语义（帮助引理）。 -/
theorem medStep_effect_sound (s s' : K8sState) (e : K8sEvent) (ef : Effect)
    (hstep : medStep s e s') (heff : medEffect e = some ef) :
    medRequest e = some ef.req
    ∧ s.pepOn = true
    ∧ (ef.req, s.gen) ∈ s.tokens
    ∧ medDecision s ef.req = .allow
    ∧ s'.effects = s.effects ++
        [{ req := ef.req
           pepDec := medDecision s ef.req
           pdpDec := pdpDecide canonicalMediationConfig s.revoked ef.req
           checkGen := s.gen
           useGen := s.gen
           pepOn := s.pepOn }]
    ∧ s'.gen = s.gen
    ∧ s'.revoked = s.revoked
    ∧ s'.pepOn = s.pepOn
    ∧ s'.checks = s.checks
    ∧ s'.tokens = s.tokens := by
  cases hstep with
  | check r0 =>
      simp only [medEffect] at heff
      cases heff
  | commit r0 hpep htok hdec =>
      simp only [medEffect, Option.some.injEq] at heff
      subst heff
      exact ⟨rfl, hpep, htok, hdec, rfl, rfl, rfl, rfl, rfl, rfl⟩
  | rotate subj =>
      simp only [medEffect] at heff
      cases heff

/-- 策略执行面管理步语义（帮助引理）。 -/
theorem medStep_admin_sound (s s' : K8sState) (e : K8sEvent)
    (hstep : medStep s e s') (hreq : medRequest e = none) (heff : medEffect e = none) :
    s'.gen = s.gen + 1
    ∧ (∀ x : Subject, x ∈ s.revoked → x ∈ s'.revoked)
    ∧ s'.tokens = []
    ∧ s'.checks = s.checks
    ∧ s'.effects = s.effects
    ∧ s'.pepOn = s.pepOn := by
  cases hstep with
  | check r0 =>
      simp only [medRequest] at hreq
      cases hreq
  | commit r0 hpep htok hdec =>
      simp only [medRequest] at hreq
      cases hreq
  | rotate subj =>
      simp only [medRequest] at hreq
      simp only [medEffect] at heff
      exact ⟨rfl, by intro x hx; exact List.mem_cons_of_mem _ hx, rfl, rfl, rfl, rfl⟩

/-- 策略执行机制满足契约（决策一致、检查/执行/管理步语义）。 -/
theorem medMechanismCorrect :
    SecarchMediation.MechanismCorrect medMechanism canonicalMediationConfig :=
  ⟨fun _ _ => rfl,
   fun s e s' r hstep hreq heff => medStep_check_sound s s' e r hstep hreq heff,
   fun s e s' ef hstep heff => medStep_effect_sound s s' e ef hstep heff,
   fun s e s' hstep hreq heff => medStep_admin_sound s s' e hstep hreq heff⟩

/-- 规范配置下策略执行机制满足配置契约。 -/
theorem medConfigMatches_canonical :
    SecarchMediation.ConfigMatches medMechanism canonicalMediationConfig := by
  refine ⟨rfl, rfl, ?_⟩
  intro s hs
  rcases hs with ⟨_, hgen, hrev, hpep, htok, hchk, heff⟩
  exact ⟨hgen, hrev, htok, hchk, heff, hpep⟩

end SecarchAdapterK8s