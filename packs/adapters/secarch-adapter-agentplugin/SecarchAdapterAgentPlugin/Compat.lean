import SecarchCore.Compat

/-!
# SecarchAdapterAgentPlugin.Compat — 版本门槛与三态裁决

本文件把「agent 插件 / 工具运行时」依赖的外部组件能力登记为
`SecarchCore.Capability`（SPEC §8）：每条能力带最低版本、**真实可执行的检查命令**、
降级 / 阻断策略与公开来源说明。

来源核实状态（不编造 URL）：

* 全部条目标 **draft**：最低版本按公开上游文档与发行版内核版本记录整理，
  **未在本环境联网核实**；
* `check` 命令是本机可直接跑的命令；`minVersion` 的解释须结合 README 的
  「版本适用性表」使用；
* draft 行不得被 `modelChecked` 条目直接引用（SPEC §8）；本包 `Pack.lean` 中
  `modelChecked` 条目只引用模型定理，**不**引用本文件的版本门槛。

三态裁决示例：`overall` 把各能力的探测结果映射成 `applicable` / `degraded` /
`noGo`，并保证「任一 noGo 即整体 noGo」。
-/

namespace SecarchAdapterAgentPlugin

/-- 适配器依赖的外部组件能力清单（全部 draft，见文件头说明）。

每条 `check` 都是真实命令；`fallback` 是门槛不满足时公开文档支持的降级路径；
`blocked = true` 表示无降级路径、必须阻断。 -/
def capabilities : List SecarchCore.Capability :=
  [ { id := "linux.ebpf"
      component := "linux"
      minVersion := "5.8"
      check := "uname -r && bpftool feature probe kernel 2>/dev/null | head -n 1"
      fallback := "degraded: 退回用户态 seccomp 中介，hook 覆盖面收窄到 fs/proc"
      note := "eBPF 自 Linux 3.18；CO-RE/libbpf 稳定需 5.4+；draft（未联网核实）" },
    { id := "linux.seccomp-notify"
      component := "linux"
      minVersion := "5.0"
      check := "uname -r && grep -E '^CONFIG_SECCOMP' /boot/config-$(uname -r)"
      fallback := "degraded: 退回 ptrace 监督，性能与覆盖下降"
      note := "seccomp user notification 自 Linux 5.0；draft（未联网核实）" },
    { id := "wasm.wasi"
      component := "wasmtime"
      minVersion := "20.0.0"
      check := "wasmtime --version"
      fallback := "no-go: 禁用 wasm 插件（无等价降级）"
      blocked := true
      note := "WASI Preview 1；wasmtime 20+ 对 preview1 ABI 稳定；draft（未联网核实）" },
    { id := "mcp.tools-list"
      component := "mcp-host"
      minVersion := "2024-11-05"
      check := "grep -R '\"tools/list\"' \"$MCP_HOST_HOME\"/protocol/*.json"
      fallback := "degraded: 仅允许内置工具，外部工具不枚举"
      note := "MCP 规范 2024-11-05 修订版 tools/list 语义；draft（未联网核实）" },
    { id := "agent.plugin-allowlist"
      component := "agentplugin-runtime"
      minVersion := "0.1.0"
      check := "agentplugin --version"
      fallback := "no-go: 无 allowlist 能力的运行时不得装载第三方插件"
      blocked := true
      note := "本适配器自身的插件 allowlist 能力；draft（无公开版本矩阵，按本包版本 0.1.0 记）" } ]

/-- 全部能力探测通过时整体裁决为 `applicable`。 -/
theorem baselineVerdict :
    SecarchCore.overall capabilities (fun _ => true) = SecarchCore.Verdict.applicable :=
  rfl

/-- eBPF 探测失败（无降级阻断）时整体裁决为 `degraded`。 -/
theorem degradedVerdict :
    SecarchCore.overall capabilities (fun id => id ≠ "linux.ebpf") =
      SecarchCore.Verdict.degraded := by
  decide

/-- wasm 运行时探测失败且该能力 `blocked` ⇒ 整体裁决为 `noGo`。 -/
theorem blockedVerdict :
    SecarchCore.overall capabilities (fun id => id ≠ "wasm.wasi") =
      SecarchCore.Verdict.noGo := by
  decide

/-- 任一能力 noGo ⇒ 整体 noGo（核心 `noGo_of_mem` 的适配器用法示例）。 -/
theorem plugin_noGo_of_blocked
    (c : SecarchCore.Capability) (ok : String → Bool)
    (hmem : c ∈ capabilities) (hblocked : c.blocked = true) (hok : ok c.id = false) :
    SecarchCore.overall capabilities ok = SecarchCore.Verdict.noGo := by
  have hv : c.verdict (ok c.id) = SecarchCore.Verdict.noGo := by
    simp [SecarchCore.Capability.verdict, hblocked, hok]
  exact SecarchCore.noGo_of_mem hmem hv

end SecarchAdapterAgentPlugin