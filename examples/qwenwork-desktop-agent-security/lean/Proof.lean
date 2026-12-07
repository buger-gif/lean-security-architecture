import Contract

/-!
# QwenWork 桌面 Agent 三版本安全设计 · 证明入口

PO → 定理映射见 `../proof-certificate.md` §8。本文件只做机器检查；
模型是 L2，未与实现做 refinement，不声称系统安全。
-/

namespace QW

/-! ## Mode lattice: the positive properties -/

/-- PO-01 `request_approval` 下每个动作都先弹审批。 -/
theorem request_prompts (p : Policy) (c : Cmd) (h : p.mode = .request) :
    decide p c = .prompt := by
  simp [decide, h]

/-- PO-02 `full_access` 下命令策略层全部放行。 -/
theorem full_allows (p : Policy) (c : Cmd) (h : p.mode = .full) :
    decide p c = .allow := by
  simp [decide, h]

/-- PO-03 auto 模式下危险命令转人工审批。 -/
theorem auto_dangerous_prompts (p : Policy) (c : Cmd)
    (h : p.mode = .auto) (hd : p.dangerous c = true) :
    decide p c = .prompt := by
  simp [decide, h, hd]

/-- PO-04 auto 模式下提权命令转人工审批。 -/
theorem auto_elevated_prompts (p : Policy) (c : Cmd)
    (h : p.mode = .auto) (he : p.elevated c = true) :
    decide p c = .prompt := by
  simp [decide, h, he]

/-! ## The main counterexample: auto mode allows exfiltration -/

/-- PO-05 普通版 auto + 开放网络 + 无自定义 deny，允许合成测试命令外发工作区配置（假值）。 -/
theorem auto_personal_allows_curl :
    decide autoPersonal curlSecret = .allow := by
  decide

/-- PO-06 存在一条 auto 模式下的外发链：读配置（假值）+ 开放网络 + 允许。 -/
theorem auto_allows_exfil :
    ∃ (p : Policy) (c : Cmd),
      p.mode = .auto ∧ p.networkOpen = true ∧ c.secretRead = true ∧
      c.exfil = true ∧ decide p c = .allow := by
  refine ⟨autoPersonal, curlSecret, rfl, rfl, rfl, rfl, ?_⟩
  decide

/-- PO-07 标准版无法让自定义 deny 生效：擦除 `customDeny` 后决策不变。 -/
theorem standard_ignores_custom (p : Policy) (c : Cmd)
    (h : p.edition = .standard) :
    decide p c = decide { p with customDeny := fun _ => false } c := by
  cases p with
  | mk edition mode sandbox networkOpen customDeny dangerous elevated =>
    simp only at h
    subst h
    cases mode with
    | request => rfl
    | full => rfl
    | auto =>
        unfold decide
        simp

/-- PO-08 旗舰版可以表达标准版没有的 deny。 -/
theorem ultimate_can_deny :
    ∃ (p : Policy) (c : Cmd),
      p.edition = .ultimate ∧ p.mode = .auto ∧ decide p c = .deny := by
  refine ⟨autoUltimate, curlSecret, rfl, rfl, ?_⟩
  decide

/-- PO-09 full_access 在命令策略层放行破坏性命令；删除保护不在本模型内。 -/
theorem full_allows_destructive :
    decide fullPolicy { name := "rm -rf ~/Documents", exfil := false,
                        secretRead := false, network := false } = .allow := by
  decide

/-! ## Fail-open surfaces -/

/-- PO-10 Hooks 错误（非 2xx/超时/连接失败）被当作继续。 -/
theorem hook_error_allows : hookDecision .error = .allow := rfl

/-- PO-11 审查超时默认放行。 -/
theorem review_timeout_allows : reviewDecision .timeout = .allow := rfl

/-- PO-12 审查失败默认放行。 -/
theorem review_failure_allows : reviewDecision .failure = .allow := rfl

/-! ## QXC sandbox shape -/

/-- PO-13 QXC 拒绝工作区外的写。 -/
theorem qxc_blocks_outside_writes : qxc.writesOutsideWorkspace = false := rfl

/-- PO-14 QXC 允许读工作区（不声称家目录点文件全可读）。 -/
theorem qxc_reads_workspace : qxc.readsWorkspace = true := rfl

/-- PO-15 QXC 出站网络默认开放。 -/
theorem qxc_network_open : qxc.networkOpen = true := rfl

/-- PO-16 形状组合：QXC 工作区可读 + 出站开放，且存在一个
    `sandbox = true`、`networkOpen` 与 QXC 一致的 auto 策略允许外发。
    这只证明模型里的形状可同时成立；不证明该策略的 sandbox 实现就是 QXC，
    也不证明一次注入即可完成读取与外发。 -/
theorem qxc_shape_auto_exfil :
    qxc.readsWorkspace = true ∧ qxc.networkOpen = true ∧
    ∃ (p : Policy) (c : Cmd),
      p.sandbox = true ∧ p.mode = .auto ∧ p.networkOpen = qxc.networkOpen ∧
      c.secretRead = true ∧ c.exfil = true ∧ decide p c = .allow := by
  refine ⟨rfl, rfl, ?_⟩
  exact ⟨autoPersonal, curlSecret, rfl, rfl, rfl, rfl, rfl, by decide⟩

end QW
