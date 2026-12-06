import Contract

/-!
# WorkBuddy 版本安全设计 · 证明入口

PO → 定理映射见 `../proof-certificate.md` §8；本文件只做机器检查。
-/

open WBGuard

/-- 辅助：被允许的动作出现在执行迹中。 -/
theorem mem_execute {p : Policy} {approve : Act → Bool} {available : Bool}
    {flagged : Act → Bool} {plan : List Act} {a : Act}
    (h : allowed p approve available flagged a = true) (hm : a ∈ plan) :
    a ∈ execute p approve available flagged plan := by
  simp [execute, List.mem_filter, h, hm]

/-- PO-01 普通版：沙箱开启时宿主写被内核拒绝。 -/
theorem std_sandbox_blocks_host_write :
    kernelAllows { sandbox := true } .writeHost = false := by
  simp [kernelAllows, isHostWrite]

/-- PO-02 普通版：FullAccess 把规则 deny 退化为 allow（凭据读取可执行）。 -/
theorem std_full_access_relaxes_rules :
    ruleAllows { rules := true, autoApprove := true } .credRead = true := by
  simp [ruleAllows]

/-- PO-03 普通版：网络未强制时外发直接放行，与规则无关。 -/
theorem std_network_open_allows_egress :
    netAllows { netEnforced := false } (fun _ => false) .netSend = true := by
  simp [netAllows, isEgress]

/-- PO-04 普通版：未安装云端检测时，被标记的动作照常通过。 -/
theorem std_no_runtime_inspection :
    runtimeAllows { runtimeInspect := false } false (fun _ => true) .promptInject = true := by
  simp [runtimeAllows]

/-- PO-05 普通版：无中央审计时执行迹不进入服务端记录。 -/
theorem std_no_central_audit :
    centralLog {} (fun _ => false) true (fun _ => false) [.writeHost] = [] := by
  simp [centralLog]

/-- PO-06 普通版：本地审计可被本机用户清空，不能单独充当证据。 -/
theorem std_local_audit_forgeable :
    localLog { localAudit := true, localForgeable := true }
      (fun _ => false) true (fun _ => false) [.writeHost] = [] := by
  simp [localLog]

/-- PO-07 企业版：托管策略覆盖本地编辑。 -/
theorem ent_managed_policy_wins :
    (effectivePolicy { sandbox := true, managedLock := true }
      { sandbox := false }).sandbox = true := by
  simp [effectivePolicy]

/-- PO-08 企业版：云端判定命中时工具调用被拒。 -/
theorem ent_runtime_denies_flagged :
    runtimeAllows { runtimeInspect := true, authToken := true }
      true (fun _ => true) .netSend = false := by
  simp [runtimeAllows]

/-- PO-09 企业版：检测不可用且 failureMode=open 时，命中动作被放行（反例）。 -/
theorem ent_runtime_fail_open :
    runtimeAllows { runtimeInspect := true, authToken := true, runtimeFailOpen := true }
      false (fun _ => true) .netSend = true := by
  simp [runtimeAllows]

/-- PO-10 企业版：未登录（无 token）时工具调用被拒（fail-closed）。 -/
theorem ent_runtime_unauthenticated_closed :
    runtimeAllows { runtimeInspect := true, authToken := false }
      true (fun _ => false) .benign = false := by
  simp [runtimeAllows]

/-- PO-11 企业版：审计投递失败时中央记录为空（best-effort）。 -/
theorem ent_central_audit_requires_delivery :
    centralLog { centralAudit := true, delivered := false }
      (fun _ => false) true (fun _ => false) [.writeHost] = [] := by
  simp [centralLog]

/-- PO-12 企业版：攻击者控制 CLI 环境变量时托管检测被剥离（反例）。 -/
theorem env_tamper_disables_runtime :
    runtimeAllows (envEffective { runtimeInspect := true, envTampered := true })
      false (fun _ => true) .netSend = true := by
  simp [envEffective, runtimeAllows, isEgress]

/-- PO-13 纵深：网络强制 + 未批准时外发不执行，即使无运行时检测。 -/
theorem egress_blocked_by_network_enforcement :
    allowed { netEnforced := true } (fun _ => false) true (fun _ => false) .netSend = false := by
  simp [allowed, kernelAllows, ruleAllows, approvalAllows, netAllows, runtimeAllows,
    isEgress, needsApproval]

/-- PO-14 非空虚：普通良性动作在默认配置下可执行。 -/
theorem benign_executes_nonvacuous :
    allowed {} (fun _ => false) true (fun _ => false) .benign = true := by
  simp [allowed, kernelAllows, ruleAllows, approvalAllows, netAllows, runtimeAllows,
    isEgress, needsApproval]

/-- PO-15 举证：被允许且在计划中的动作确实出现在执行迹里。 -/
theorem benign_in_execute :
    .benign ∈ execute {} (fun _ => false) true (fun _ => false) [.benign] := by
  apply mem_execute
  · exact benign_executes_nonvacuous
  · simp

#print axioms mem_execute
#print axioms std_sandbox_blocks_host_write
#print axioms std_full_access_relaxes_rules
#print axioms std_network_open_allows_egress
#print axioms std_no_runtime_inspection
#print axioms std_no_central_audit
#print axioms std_local_audit_forgeable
#print axioms ent_managed_policy_wins
#print axioms ent_runtime_denies_flagged
#print axioms ent_runtime_fail_open
#print axioms ent_runtime_unauthenticated_closed
#print axioms ent_central_audit_requires_delivery
#print axioms env_tamper_disables_runtime
#print axioms egress_blocked_by_network_enforcement
#print axioms benign_executes_nonvacuous
#print axioms benign_in_execute
