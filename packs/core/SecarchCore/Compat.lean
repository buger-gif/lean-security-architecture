import SecarchCore.Standard

/-!
# SecarchCore.Compat — 版本门槛的公共语言

适配器用 `Capability` 记录「某能力依赖某组件的最低版本」，并可给出降级/阻断语义。
真实版本比较（语义化版本/发行版内核水位）不在 Lean 内做字符串比较：
消费方传入布尔探测结果 `ok`（由 `Compat.lean` 的 `check` 命令或版本矩阵查表得到），
Lean 只负责把探测结果映射为三态裁决并保证单调性。

- `applicable`：门槛满足，条目可引用；
- `degraded`：门槛不满足但有公开文档支持的降级路径（能力缺失时结论不成立/需替代假设）；
- `noGo`：门槛不满足且无替代路径，必须阻断。
-/

namespace SecarchCore

/-- 能力：一个可探测的组件特性 + 最低版本 + 检查命令 + 降级/阻断策略。 -/
structure Capability where
  /-- 能力 id，如 `linux.ebpf`、`linux.bpf-lsm`、`k8s.networkpolicy`。 -/
  id : String
  /-- 组件名，如 `linux`、`kubernetes`、`envoy`。 -/
  component : String
  /-- 最低版本（语义按组件，如内核 `5.8`、K8s `1.25`）；必须来自公开上游文档。 -/
  minVersion : String
  /-- 可执行的探测命令（真实命令，不得编造）。 -/
  check : String
  /-- 门槛不满足时的降级路径；无降级写「none」。 -/
  fallback : String := "none"
  /-- 门槛不满足时是否必须阻断引用。 -/
  blocked : Bool := false
  /-- 说明/来源 URL（公开）。 -/
  note : String := ""
  deriving Repr

/-- 三态裁决。 -/
inductive Verdict where
  | applicable
  | degraded
  | noGo
  deriving Repr, DecidableEq

/-- 能力是否满足：`ok` 由外部探测/矩阵查表给出，不在 Lean 内做版本字符串比较。 -/
def Capability.verdict (c : Capability) (ok : Bool) : Verdict :=
  if ok then .applicable else if c.blocked then .noGo else .degraded

/-- 多个能力的整体裁决：任一 `noGo` 即 `noGo`；否则任一 `degraded` 即 `degraded`。 -/
def Verdict.and : Verdict → Verdict → Verdict
  | .noGo, _ => .noGo
  | _, .noGo => .noGo
  | .degraded, _ => .degraded
  | _, .degraded => .degraded
  | .applicable, .applicable => .applicable

/-- 能力表整体裁决。 -/
def overall : List Capability → (String → Bool) → Verdict
  | [], _ => .applicable
  | c :: cs, ok => (c.verdict (ok c.id)).and (overall cs ok)

/-- `and` 的左单位：`applicable ∧ v = v`。 -/
theorem applicable_and (v : Verdict) : Verdict.and .applicable v = v := by
  cases v <;> rfl

/-- 单项能力裁决与整体裁决的单调性：任一能力 `noGo` ⇒ 整体 `noGo`。 -/
theorem noGo_of_mem {caps : List Capability} {ok : String → Bool} {c : Capability}
    (hmem : c ∈ caps) (h : c.verdict (ok c.id) = .noGo) :
    overall caps ok = .noGo := by
  induction caps with
  | nil => exact absurd hmem (by simp)
  | cons d ds ih =>
    have hstep : overall (d :: ds) ok =
        Verdict.and (d.verdict (ok d.id)) (overall ds ok) := rfl
    rw [hstep]
    rcases List.mem_cons.mp hmem with hd | hds
    · subst hd
      rw [h]
      rfl
    · have hds' : overall ds ok = .noGo := ih hds
      rw [hds']
      cases hdv : d.verdict (ok d.id) <;> rfl

end SecarchCore