import SecarchAdapterAgentPlugin.Standard

/-!
# SecarchAdapterAgentPlugin.Assumptions — 前提账本

本文件登记本包**未在 Lean 中证明**、但结论成立所依赖的前提（SPEC §6/§9，
`AGENTS.md` R3）。每条前提含：owner（谁负责在现实中维持它）、evidence（证据等级
与核对方式）、validUntil（复评日期）、ifFalse（被破坏时失效的条目 id）。

核对清单（与 README「前提账本摘要」一致）：

* `A-MECH-*`：运行时确实在 hook / 授权点执行策略。属 E2 工程证据（配置审查 +
  运行时观测），不是形式证明；Lean 内的 `MechanismCorrect` 是**模型断言**，
  由 `Model.lean` 的 `hookMechanismCorrect` / `capMechanismCorrect` 在模型上给出，
  但「运行时代码等价于该模型」仍是假设。
* `A-CFG-*`：生产配置快照与 `Snapshot.lean` 的基线快照一致（由配置导出脚本核对）。
* `A-VER-*`：运行环境的最低版本门槛（公开文档整理，标 draft，未经本环境联网核实）。
* `A-TCB-*`：信任的基：Lean 4.36.0 内核 / 工具链与宿主运行时。
* `A-TM-*`：威胁模型覆盖范围（模型内的攻击向量清单）。
-/

namespace SecarchAdapterAgentPlugin

/-- 前提账本：本适配器包的全部非形式化假设。 -/
def premises : List Premise :=
  [ { id := "A-MECH-hook"
      kind := .mechanism
      statement :=
        "插件运行时在工具调用路径上真实执行 hook 中介：效果事件必须经过已注册钩子点，\
         未注册钩子点的事件被拒绝；模型 hookMechanism 的 step 与运行时代码路径一致。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：插件运行时在 hook 点执行策略；见 README 核对清单（配置审查 + \
         单元测试 + 运行时观测），非形式证明。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.plugin-hook-completeness"
        , "adapter.plugin-no-unmediated-effect"
        , "adapter.plugin-escape-impossible"
        , "adapter.plugin-effect-bounded" ] },
    { id := "A-MECH-capability"
      kind := .mechanism
      statement :=
        "插件运行时在工具执行前做能力检查：工具声明使用的权限必须由调用主体显式持有；\
         模型 capMechanism 的 Authorized 与运行时代码路径一致。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：插件运行时在授权点执行能力检查；见 README 核对清单，非形式证明。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.plugin-access-subset-granted"
        , "adapter.plugin-no-ambient-authority" ] },
    { id := "A-CFG-agentplugin"
      kind := .config
      statement :=
        "生产部署的插件运行时配置快照与 Snapshot.lean 的严格基线 \
         （strictHookConfig / minimalCapabilityConfig）逐字段一致：\
         hook.surfaces = [fs,proc,ipc]、plugin.allowlist = [fs,proc,ipc]、\
         hook.unknown_decision = deny、plugin.fail_closed = true、\
         capability.grant_universe 为资源 0/1 读写、capability.ambient_caps = []、\
         capability.max_caps = 4。配置导出脚本与快照比对通过时本前提成立。"
      owner := "platform-security"
      evidence :=
        "E2 工程证据：配置快照由运行时配置导出脚本生成并与 Snapshot.lean 比对；\
         见 README「配置快照清单」。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.plugin-config-matches"
        , "adapter.plugin-hook-completeness"
        , "adapter.plugin-no-unmediated-effect"
        , "adapter.plugin-escape-impossible"
        , "adapter.plugin-effect-bounded"
        , "adapter.plugin-access-subset-granted"
        , "adapter.plugin-no-ambient-authority" ] },
    { id := "A-VER-linux-ebpf"
      kind := .version
      statement :=
        "若用 eBPF 做系统调用级中介，要求 Linux 内核 ≥ 5.8（eBPF 自 3.18、\
         seccomp user notification 自 5.0、CO-RE/libbpf 稳定需 5.4+）；\
         具体门槛与检查命令见 Compat.lean 的 linux.ebpf / linux.seccomp-notify 行，\
         来源与核实状态见 README「版本适用性表」（draft，未联网核实）。"
      owner := "platform-security"
      evidence := "E2 draft：按公开内核文档的版本记录整理，未在目标机核实。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.plugin-hook-completeness"
        , "adapter.plugin-no-unmediated-effect"
        , "adapter.plugin-escape-impossible"
        , "adapter.plugin-effect-bounded" ]
      component :=
        some { name := "linux"
               spec := "Linux kernel（eBPF / seccomp user notification）"
               upstream := "https://www.kernel.org/"
               version := "5.8"
               commit := ""
               license := "GPL-2.0-only" } },
    { id := "A-TCB-runtime"
      kind := .tcb
      statement :=
        "信任的基：Lean 4.36.0 内核与工具链正确检查证明（不产生错误证明）；\
         信任本包模型的语义与运行时代码的对应关系；信任比较/序列化/日志等库实现。\
         TCB 之外的实现漏洞（参数注入、解析器漏洞、插件供应链、并发竞态）不在模型内。"
      owner := "lean-core"
      evidence :=
        "E3 工具链证据：Lean 内核为小可信基；`lake build` 与 `Audit.lean` 公理审计见构建日志。"
      validUntil := "2027-12-04"
      ifFalse :=
        [ "adapter.plugin-config-matches"
        , "adapter.plugin-hook-completeness"
        , "adapter.plugin-no-unmediated-effect"
        , "adapter.plugin-escape-impossible"
        , "adapter.plugin-effect-bounded"
        , "adapter.plugin-access-subset-granted"
        , "adapter.plugin-no-ambient-authority" ] },
    { id := "A-TM-agentplugin"
      kind := .hypothesis
      statement :=
        "威胁模型覆盖：本包威胁模型包含模型内可表达的插件工具攻击向量（越权工具调用、\
         未中介效果、逃逸、权限放大）；不含参数注入、TOCTOU、供应链与宿主内核漏洞，\
         这些见 README「已知限制」与前提 A-TCB-runtime。"
      owner := "threat-model-review"
      evidence :=
        "E2 工程证据：威胁建模评审记录（STRIDE + 攻击树），见 README「威胁模型覆盖」。"
      validUntil := "2027-06-04"
      ifFalse :=
        [ "adapter.plugin-hook-completeness"
        , "adapter.plugin-no-unmediated-effect"
        , "adapter.plugin-escape-impossible"
        , "adapter.plugin-effect-bounded"
        , "adapter.plugin-access-subset-granted"
        , "adapter.plugin-no-ambient-authority" ] } ]

end SecarchAdapterAgentPlugin