import SecarchScenarioMultitenantAgent.TM

/-!
# Coverage — 场景威胁模型覆盖性

本文件证明 `SecarchCore.ThreatModelCovers ScenarioStep tm`：场景威胁模型的每条
向量都是 `ScenarioStep` 的迁移子集。

## 与两个适配器 step 的关系

`ScenarioStep` 是两台「单机制迁移」的并（事件只推进所属的那一侧）：

* `.k8s e` 分支是 `SecarchAdapterK8s.isoStep` **或**
  `SecarchAdapterK8s.medStep`，容器侧冻结；
* `.container e` 分支是 `SecarchAdapterContainer.step`，k8s 侧冻结。

因此覆盖性分两层：

1. **分量覆盖**：每个向量在其所属适配器的 step 上被捕获
   （`k8sIsoCoverage` / `k8sMedCoverage` / `containerCoverage` / `capCoverage`）；
2. **提升覆盖**：`liftK8s` / `liftContainer` 把分量向量提升到 `ScenarioState`，
   `captured_lift_*` 引理把分量捕获转成 `ScenarioStep` 捕获。

于是场景覆盖不需要任何新的攻击假设：它只是「分量捕获 + 冻结投影」的组合。

## 逐向量覆盖

见文件末 `coverage_*` 系列定理：10 条向量各有一条实例化覆盖定理；`coverage`
用 `tm` 的字面量结构逐项 `rcases` 归约到这些定理。这一形状与威胁模型的分组
（隔离 3 + 策略 3 + 容器隔离 3 + 能力 1）对应。
-/

namespace SecarchScenarioMultitenantAgent

open SecarchCore

/-! ## 1. 分量覆盖 -/

/-- k8s 隔离面向量的覆盖。 -/
theorem k8sIsoCoverage :
    ThreatModelCovers SecarchAdapterK8s.isoStep k8sIsoThreats := by
  intro tv htv
  simp only [k8sIsoThreats, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl
  · exact capturedK8sCrossTenantRead
  · exact capturedK8sCrossTenantWrite
  · exact capturedK8sNetworkPolicyBypass

/-- k8s 策略执行面向量的覆盖。 -/
theorem k8sMedCoverage :
    ThreatModelCovers SecarchAdapterK8s.medStep k8sMedThreats := by
  intro tv htv
  simp only [k8sMedThreats, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl
  · exact capturedK8sAdmissionBypass
  · exact capturedK8sPepBypass
  · exact capturedK8sResourceUnbounded

/-- 容器隔离面向量的覆盖。 -/
theorem containerCoverage :
    ThreatModelCovers SecarchAdapterContainer.step containerIsoThreats := by
  intro tv htv
  simp only [containerIsoThreats, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl
  · exact capturedContainerHostPathEscape
  · exact capturedContainerNetworkLateral
  · exact capturedContainerResourceUnbounded

/-- 能力面向量的覆盖。 -/
theorem capCoverage :
    ThreatModelCovers SecarchAdapterContainer.step capThreats := by
  intro tv htv
  simp only [capThreats, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl
  exact capturedCapabilityAmplification

/-! ## 2. 与两个适配器 step 的桥接 -/

/-- k8s 隔离机制的 step 正是适配器的 `isoStep`。 -/
theorem k8s_iso_mechanism_coverage :
    ThreatModelCovers SecarchAdapterK8s.isoMechanism.step k8sIsoThreats :=
  k8sIsoCoverage

/-- k8s 策略执行机制的 step 正是适配器的 `medStep`。 -/
theorem k8s_med_mechanism_coverage :
    ThreatModelCovers SecarchAdapterK8s.medMechanism.step k8sMedThreats :=
  k8sMedCoverage

/-- 容器隔离机制的 step 正是适配器的 `step`。 -/
theorem container_iso_mechanism_coverage :
    ThreatModelCovers SecarchAdapterContainer.isoMechanism.step containerIsoThreats :=
  containerCoverage

/-- 容器能力机制的 step 正是适配器的 `step`。 -/
theorem container_cap_mechanism_coverage :
    ThreatModelCovers SecarchAdapterContainer.capMechanism.step capThreats :=
  capCoverage

/-! ## 3. 提升覆盖：由分量列表推出提升后列表的覆盖 -/

/-- 分量列表经 `liftK8s` 后仍被 `ScenarioStep` 捕获（隔离面）。 -/
theorem lifted_k8sIsoCoverage :
    ThreatModelCovers ScenarioStep (k8sIsoThreats.map liftK8s) := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨tv0, hmem, rfl⟩ := htv
  exact captured_lift_k8s_iso tv0 (k8sIsoCoverage tv0 hmem)

/-- 分量列表经 `liftK8s` 后仍被 `ScenarioStep` 捕获（策略执行面）。 -/
theorem lifted_k8sMedCoverage :
    ThreatModelCovers ScenarioStep (k8sMedThreats.map liftK8s) := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨tv0, hmem, rfl⟩ := htv
  exact captured_lift_k8s_med tv0 (k8sMedCoverage tv0 hmem)

/-- 分量列表经 `liftContainer` 后仍被 `ScenarioStep` 捕获（容器隔离面）。 -/
theorem lifted_containerCoverage :
    ThreatModelCovers ScenarioStep (containerIsoThreats.map liftContainer) := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨tv0, hmem, rfl⟩ := htv
  exact captured_lift_container tv0 (containerCoverage tv0 hmem)

/-- 分量列表经 `liftContainer` 后仍被 `ScenarioStep` 捕获（能力面）。 -/
theorem lifted_capCoverage :
    ThreatModelCovers ScenarioStep (capThreats.map liftContainer) := by
  intro tv htv
  simp only [List.mem_map] at htv
  obtain ⟨tv0, hmem, rfl⟩ := htv
  exact captured_lift_container tv0 (capCoverage tv0 hmem)

/-- `tm` 的分解：四条提升分量列表的拼接。 -/
theorem tm_decomposition :
    tm = k8sIsoThreats.map liftK8s ++ k8sMedThreats.map liftK8s ++
      containerIsoThreats.map liftContainer ++ capThreats.map liftContainer :=
  rfl

/-! ## 4. 场景覆盖：主定理 -/

/-- **主覆盖定理**：场景威胁模型 `tm` 被 `ScenarioStep` 覆盖。 -/
theorem coverage : ThreatModelCovers ScenarioStep tm := by
  intro tv htv
  simp only [tm, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact captured_lift_k8s_iso _ capturedK8sCrossTenantRead
  · exact captured_lift_k8s_iso _ capturedK8sCrossTenantWrite
  · exact captured_lift_k8s_iso _ capturedK8sNetworkPolicyBypass
  · exact captured_lift_k8s_med _ capturedK8sAdmissionBypass
  · exact captured_lift_k8s_med _ capturedK8sPepBypass
  · exact captured_lift_k8s_med _ capturedK8sResourceUnbounded
  · exact captured_lift_container _ capturedContainerHostPathEscape
  · exact captured_lift_container _ capturedContainerNetworkLateral
  · exact captured_lift_container _ capturedContainerResourceUnbounded
  · exact captured_lift_container _ capturedCapabilityAmplification

/-- 覆盖性 ⇒ 攻击闭包是 `ScenarioStep` 的子集。 -/
theorem attack_closure_subset_step {s : ScenarioState} {e : ScenarioEvent}
    {s' : ScenarioState} (h : ∃ tv, tv ∈ tm ∧ tv.attack s e s') :
    ScenarioStep s e s' := by
  obtain ⟨tv, hmem, hatk⟩ := h
  exact coverage tv hmem s e s' hatk

/-! ## 5. 逐向量覆盖定理 -/

/-- 向量 1（跨租户读）覆盖。 -/
theorem coverage_k8sCrossTenantRead :
    Captured ScenarioStep (liftK8s k8sCrossTenantReadVector) :=
  captured_lift_k8s_iso _ capturedK8sCrossTenantRead

/-- 向量 2（跨租户写）覆盖。 -/
theorem coverage_k8sCrossTenantWrite :
    Captured ScenarioStep (liftK8s k8sCrossTenantWriteVector) :=
  captured_lift_k8s_iso _ capturedK8sCrossTenantWrite

/-- 向量 3（网络策略绕过）覆盖。 -/
theorem coverage_k8sNetworkPolicyBypass :
    Captured ScenarioStep (liftK8s k8sNetworkPolicyBypassVector) :=
  captured_lift_k8s_iso _ capturedK8sNetworkPolicyBypass

/-- 向量 4（admission 绕过）覆盖。 -/
theorem coverage_k8sAdmissionBypass :
    Captured ScenarioStep (liftK8s k8sAdmissionBypassVector) :=
  captured_lift_k8s_med _ capturedK8sAdmissionBypass

/-- 向量 5（PEP 旁路）覆盖。 -/
theorem coverage_k8sPepBypass :
    Captured ScenarioStep (liftK8s k8sPepBypassVector) :=
  captured_lift_k8s_med _ capturedK8sPepBypass

/-- 向量 6（资源上界突破）覆盖。 -/
theorem coverage_k8sResourceUnbounded :
    Captured ScenarioStep (liftK8s k8sResourceUnboundedVector) :=
  captured_lift_k8s_med _ capturedK8sResourceUnbounded

/-- 向量 7（hostPath 逃逸）覆盖。 -/
theorem coverage_containerHostPathEscape :
    Captured ScenarioStep (liftContainer containerHostPathEscapeVector) :=
  captured_lift_container _ capturedContainerHostPathEscape

/-- 向量 8（网络横向）覆盖。 -/
theorem coverage_containerNetworkLateral :
    Captured ScenarioStep (liftContainer containerNetworkLateralVector) :=
  captured_lift_container _ capturedContainerNetworkLateral

/-- 向量 9（容器资源上界）覆盖。 -/
theorem coverage_containerResourceUnbounded :
    Captured ScenarioStep (liftContainer containerResourceUnboundedVector) :=
  captured_lift_container _ capturedContainerResourceUnbounded

/-- 向量 10（能力放大）覆盖。 -/
theorem coverage_capabilityAmplification :
    Captured ScenarioStep (liftContainer capabilityAmplificationVector) :=
  captured_lift_container _ capturedCapabilityAmplification

/-! ## 6. 非空洞性：至少一条攻击在初始状态上可触发 -/

/-- 场景初始状态 + 一次「启动容器」攻击后的状态（用于非空洞见证）。 -/
def resourceUnboundedTarget : ScenarioState :=
  { scenarioInitState with
    container :=
      SecarchAdapterContainer.stateStartContainer scenarioInitState.container 2 20 }

/-- 攻击闭包非空：跨租户资源上界向量在场景初始状态上确有可触发的迁移。 -/
theorem tm_nonvacuous :
    ∃ (e : ScenarioEvent) (s' : ScenarioState),
      ∃ tv, tv ∈ tm ∧ tv.attack scenarioInitState e s' := by
  refine ⟨.container (.startContainer 2 20), resourceUnboundedTarget,
    liftContainer containerResourceUnboundedVector, ?_, ?_⟩
  · simp [tm]
  · refine ⟨.startContainer 2 20, rfl, ?_, rfl⟩
    exact ⟨rfl, ⟨2, 20, rfl⟩⟩

end SecarchScenarioMultitenantAgent