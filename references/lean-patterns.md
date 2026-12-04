# Lean 模式库

结论先行：本文件给 8 个可复制的建模/验证模式，解决"证明写不出来、写出来是同义反复、写出来是空的、工程建不起来"四类问题。所有代码以 [assets/lean/Contract.lean](../assets/lean/Contract.lean)（v1.1）和 [assets/lean/Scenarios/K8sAdmission.lean](../assets/lean/Scenarios/K8sAdmission.lean) 为准；定理名可在仓库复跑，不是示意。

每个模式统一写：**用途 / 最小代码骨架 / 常见错误 / 验证命令**。

## 1. 授权 guard 与 RawStep 分离

**用途**：让"每一步都经过授权"成为可陈述、可反驳的定理，而不是建模时被写死的同义反复。

**最小代码骨架**：

```lean
inductive Event where
  | read (p : Principal) (r : Resource)
  | write (p : Principal) (r : Resource) (v : String)
  | delete (p : Principal) (r : Resource)
  | grant (p : Principal) (target : Principal) (cap : Capability)
  | call (p : Principal) (svc : Resource)

-- 状态迁移：只描述"发生了什么"，不含授权判断
inductive RawStep : State → Event → State → Prop where
  | read (s p r) : RawStep s (.read p r) s
  | write (s p r v) : RawStep s (.write p r v) (s.setData r (some v))
  | delete (s p r) : RawStep s (.delete p r) (s.setData r none)
  | grant (s p target cap) : RawStep s (.grant p target cap) (s.addCap target cap)
  | call (s p svc) : RawStep s (.call p svc) s

-- 系统的一步 = 原始迁移 ∧ 授权判定
def Step (s : State) (e : Event) (s' : State) : Prop :=
  RawStep s e s' ∧ Authorized s e

theorem step_iff_raw_authorized {s e s'} :
    Step s e s' ↔ RawStep s e s' ∧ Authorized s e := Iff.rfl

-- 可陈述的命题：这一步若成立，那么它经过了授权
theorem wellformed_step_authorized {s s' e} (h : Step s e s') :
    Authorized s e := h.2

theorem unauthorized_no_step {s e} (h : ¬ Authorized s e) :
    ¬ ∃ s', Step s e s' := by
  rintro ⟨s', hs⟩
  exact h hs.2
```

**常见错误**：

- 把 `Authorized` 写进 `RawStep` 的构造子，再证 "step 授权"→同义反复，评审直接退回。
- 把 `wellformed_step_authorized` 当成"真实系统完全中介"——它只是 `Step` 定义的投影（`h.2`）；完全中介是假设 `A-COMPLETE-MEDIATION`（见 [assets/lean/README.md](../assets/lean/README.md)），必须进假设账本。
- 只证明"授权事件不会越权"，不证明"未授权事件不可达"——两者都要有（本库：`unauthorized_no_step`）。

**验证命令**：`cd assets/lean && lake build`；`grep -n "theorem step_iff_raw_authorized\|theorem wellformed_step_authorized" Contract.lean`；评审时读 `#print axioms` 输出，确认没有 `sorryAx`。

## 2. 非空虚 witness 与区分 witness

**用途**：证明"前提可满足、结论非空"，以及"防御真的起作用（去掉它就出反例）"，防止把空模型/不可达前提当安全。

**最小代码骨架**：

```lean
-- 非空虚：strict 策略确实能接纳某个合规 Pod（否则"strict 阻止所有逃逸"是空话）
theorem strict_witness : ∃ p, Admits .strict p :=
  ⟨safePod, rfl, rfl, rfl, rfl, rfl, rfl⟩

-- 区分：lax 策略确实存在可逃逸的 Pod，说明两条策略不是同一个谓词
theorem lax_admits_escape : ∃ p, Admits .lax p ∧ Escapable p :=
  ⟨podOfVector .privileged, trivial, Or.inl rfl⟩

-- 突变 witness（写在测试侧）：删掉 denial 分支后，构造反例证明属性失败
-- theorem mutant_no_deny_counterexample : ∃ s e, ¬ Authorized s e := by ...
-- （本仓库用 tests/negative/ 的注入负例完成同类验证，见模式 6）
```

**常见错误**：

- 只证 `∀ s, P s → Q s`，从不证明存在满足 `P` 的 `s`——空真（vacuity）。
- `witness` 用 `by trivial` 或 `simp` 糊过去，实际构造子不可达；评审要求能读出具体实例。
- 反例测试只测"没有异常抛出"，不测"结论确实变为 False"。

**验证命令**：`lake build`；`grep -n "witness\|counterexample" Proof.lean`；负例测试见模式 6；证书 §8.5 必须逐条引用 witness 定理名。

## 3. 读 / 观察建模（SameTenant + 三态 Obs）

**用途**：给"跨租户读不到 / 看不到"一个**明确的、有限**的可观察模型，同时把不建模的部分写死，防止"无侧信道"式过度声明。

**最小代码骨架**：

```lean
-- 三态：不存在 / 无权观察 / 有值。不要用 Option String 两态，否则 absent 与 denied 混淆
inductive Obs where
  | absent
  | denied
  | value (v : String)
  deriving Repr, DecidableEq

def Observes (t : Tenant) (s : State) (r : Resource) : Obs :=
  match s.findObject r with
  | none => .absent
  | some o => if o.tenant = t then
      match s.data r with
      | some v => .value v
      | none => .absent
    else .denied

def LowEq (t : Tenant) (s₁ s₂ : State) : Prop :=
  ∀ r, Observes t s₁ r = Observes t s₂ r

theorem read_only_same_tenant {s s' p r} (h : Step s (.read p r) s') :
    SameTenant s p r := by
  have ha : Authorized s (.read p r) := h.2
  cases ha with
  | read _ hsame => exact hsame
```

**模型边界（必须原样写进证书 §6）**：Obs 只覆盖"槽位级"观察（存在/无权/值），不建模读返回内容、错误码细节、存在性时序与大小、缓存/日志/侧信道；`LowEq` 是单步状态等价，不是 trace 非干扰。**不得**由本模式推出"无侧信道""不可观察"。

**常见错误**：

- 用 `Option String` 当观察值，`none` 同时表示"不存在"和"他租户"——区分性丢失。
- 用单步非干扰替代 trace 非干扰（需要 unwinding/自组合，本仓库 L2 不做）。
- 把"模型里看不到"写成"攻击者看不到"。

**验证命令**：`lake build`；`grep -n "inductive Obs\|def LowEq\|theorem read_only_same_tenant" Contract.lean`；证书 §6 检查模型边界段落是否存在。

## 4. 案例工程骨架（lakefile / lean-toolchain / import Contract）

**用途**：让 `--lean` case 独立可编译，解决 `import Contract` 报 `unknown module prefix 'Contract'`。

**最小代码骨架**（目录与文件）：

```text
examples/tenant-isolation/
  meta.json
  lean/
    lakefile.toml
    lean-toolchain        # leanprover/lean4:v4.36.0
    Contract.lean         # 从 assets/lean/ 复制并注明版本
    Proof.lean            # 证明入口：import Contract
```

```toml
# lean/lakefile.toml —— 顶层 name 是包名，不是模块名
name = "case_tenant_isolation"
version = "0.1.0"
defaultTargets = ["Proof"]

[[lean_lib]]
name = "Contract"

[[lean_lib]]
name = "Proof"
```

```lean
-- lean/Proof.lean
import Contract

open SecurityArch.Kit

-- 每条 PO 对应一条定理；文件末尾对每条定理 #print axioms
```

**常见错误**：

- 只写 `name = "case_..."`、不声明 `[[lean_lib]]`，`Proof.lean` 里 `import Contract` 报 unknown module prefix。
- 把子目录模块写成 `import Contract` 而非 `import Scenarios.K8sAdmission`（模块名 = 文件路径的点号形式）。
- `lean-toolchain` 版本与 `assets/lean` 不一致，`lake build` 拉错工具链。
- `defaultTargets` 不写 `Proof`，`lake build` 只建库不建证明入口。

**验证命令**：`cd examples/tenant-isolation/lean && lake build`；`lake env lean Proof.lean`；根目录 `./scripts/check.sh --case examples/tenant-isolation`（已支持 `--case`，转调 `check_case.py`）。

## 5. 公理审计

**用途**：证明没有偷偷用 `sorry`/`axiom`/`native_decide`，并把允许的公理集固定为白名单。

**最小代码骨架**：

```lean
-- assets/lean/Audit.lean（由脚本生成，勿手改）
import BusinessRules
import Contract
import Scenarios.K8sAdmission

#print axioms SecurityArch.Kit.step_iff_raw_authorized
#print axioms SecurityArch.Kit.cross_tenant_write_impossible
#print axioms SecurityArch.Kit.read_only_same_tenant
-- ... 每个 publicly claimed theorem 一条
```

白名单：`propext`、`Classical.choice`、`Quot.sound`。禁止 token：`axiom` 声明、`unsafe`、`implemented_by`、`@extern`、`partial`、`native_decide`、`sorry`（注释与文档字符串除外）。

**常见错误**：

- 只跑 `lake build` 不看 axioms；`sorry` 在依赖里不会报错，`#print axioms` 会显示 `sorryAx`。
- 手工维护 Audit.lean，新定理漏审；必须用 `--write` 生成、`--check` 校验。
- 用 `native_decide` 绕过证明，被 token 扫描抓到。

**验证命令**：`python3 scripts/gen_axiom_audit.py --check`（0 通过 / 1 不一致或违规 / 2 环境错误，脚本见 [scripts/gen_axiom_audit.py](../scripts/gen_axiom_audit.py)）；`./scripts/check.sh` 已包含该步。

## 6. 突变 / 负例测试

**用途**：证明检查器本身有效——注入 `axiom`、`sorry`、弱化模型后必须被抓到；否则"检查通过"没有意义。

**最小代码骨架**：

```text
tests/negative/
  cheat_axiom.lean           # axiom cheat : False，应被 token 扫描/公理审计抓到
  cheat_sorry.lean           # theorem ... := by sorry，应因 sorryAx 失败
  weaken_model.lean          # 删防御后属性应不成立（区分 witness 反例）
```

```bash
./scripts/check.sh --full        # 期望在 cheat_axiom / cheat_sorry 上失败
```

**常见错误**：

- 负例目录没接进 CI，"注入 attack 不会被发现"。
- 负例本身含无关编译错误，失败原因不是预期的 axiom/sorry 检测。
- 弱化模型后属性仍成立（说明属性是空的），要据此改写属性或补区分 witness。

**验证命令**：`./scripts/check.sh --full`（内部调用 `tests/run_negative.py`）；每个负例记录"期望失败原因 + 实际输出摘要"。

## 7. 状态机最小化

**用途**：只保留与目标性质相关的字段，降低证明成本，同时把被省略的字段写进模型边界。

**最小代码骨架**：

```lean
-- K8s 准入：6 个 Bool 就够证明"strict 不收 modeled 逃逸向量"
structure Pod where
  privileged    : Bool
  hostIPC       : Bool
  hostPID       : Bool
  hostNetwork   : Bool
  hostPathRoot  : Bool
  runAsRoot     : Bool

def Escapable (p : Pod) : Prop :=
  p.privileged = true ∨ p.hostIPC = true ∨ p.hostPID = true ∨
  p.hostNetwork = true ∨ p.hostPathRoot = true ∨ p.runAsRoot = true
```

**常见错误**：

- 追着真实 API 把所有字段都建模（镜像、标签、容器列表……），证明写不动、维护成本爆炸。
- 省字段省到性质变空（比如删掉 `hostPathRoot` 还声称覆盖 hostPath 逃逸）——每省一个字段必须对应一条"未建模向量"。
- 模型字段与 threat-model 向量清单对不上。

**验证命令**：`lake build`；对照 `assets/vectors/k8s-escape.yaml` 的 modeled/unmodeled 计数（示例 B 为 6/18）；证书 §9 检查分子/分母来源。

## 8. 模型边界声明模板

**用途**：把"证明覆盖什么、不覆盖什么、能写什么、不能写什么"固定成必填段落，防止用证明给系统安全背书。

**最小代码骨架**（复制进证书 §6）：

```markdown
## 模型边界

- 模型 M：`<模块路径>`；证明入口：`<Proof.lean>`；工具链：leanprover/lean4:v4.36.0。
- 覆盖：<状态迁移、授权判定、租户隔离（状态 + 观察槽位）……>
- 不覆盖：真实 API/策略引擎实现、读返回内容与错误码、时序/大小/缓存/日志侧信道、
  策略下发与配置漂移、人的流程、内核 0day、供应链。
- 依赖假设：`A-COMPLETE-MEDIATION`（所有外部操作都经过 PEP）；假设等级与证据见 §7。
- 允许表述：在模型 M 与假设 A 下，命题 P 已机器检查；覆盖 k/n，结论 B（条件性）。
- 禁止表述：系统安全、无侧信道、可认证、数学证明系统 X 安全。
```

**常见错误**：

- 把 "模型即系统"：只写模型不写不覆盖项。
- 把 `A-COMPLETE-MEDIATION` 当定理引用，不登记假设。
- 边界照抄模板不落到本 case 的具体向量/实现。

**验证命令**：评审 checklist 模型边界项；`grep -n "不覆盖" references/certificate-template.md`；证书 §6 与 §1"主张不包含"是否一致。

## 附：模式与验证线对应

| 模式 | 主要验证线 | 证书落点 |
|---|---|---|
| 8 模型边界 | V1 / V5 | §1、§6 |
| 1 授权分离、3 Obs、7 最小化 | V1 | §6、§8 |
| 2 witness、6 突变 | V1 / V2 | §8.5、§10 |
| 4 工程骨架 | V1 / V4 | §5、§8 |
| 5 公理审计 | V1 | §8 公理审计块 |
