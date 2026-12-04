# Lean 资产说明

这个目录是 skill 的**证明内核**：用 Lean 4（`v4.36.0`，见 `lean-toolchain`）把
“安全架构决策”写成可检查的命题。它服务的是“方案设计”这一步，不是生产验证。

> **它证明的是模型内的性质，不是“系统安全”。** 定理成立的前提是：
> `Contract.lean` 的建模假设成立、假设账本（`references/` 与设计证明书的假设表）
> 中的条目真实成立、以及模型边界之外的东西（读返回内容、错误码、时序、侧信道、
> 运行时、镜像、内核、组织流程）由其他证据覆盖。

## 模块地图

| 文件 | 命名空间 | 作用 |
| --- | --- | --- |
| `Contract.lean` | `SecurityArch.Kit` | 架构契约示例：完全中介、租户隔离、默认拒绝、非干扰、非空虚。v1.1 把未授权过滤的 `RawStep` 与授权过滤后的 `Step` 分开，`Step` 是定义而不是“把 `Authorized` 塞进构造子”的归纳族。 |
| `BusinessRules.lean` | `SecurityArch.Business` | 业务判定教学：审批与职责分离、配额、资格/折扣。演示“薄模型 + 反例优先 + 非空虚”，**不是安全证明**。 |
| `Scenarios/K8sAdmission.lean` | `SecurityArch.Scenarios.K8sAdmission` | skill 自带示例：用 6 个可判定的 Pod 字段建模 K8s 准入；`strict` 策略与可逃逸 Pod 互斥，且非空虚。 |
| `SecurityArch.lean` | `SecurityArch` | 场景包入口，import `Basic`、`Props`、`Scenarios` 全部模块。 |
| `SecurityArch/Basic/{Types,Step,Trace}.lean` | `SecurityArch` | 场景包基础：状态/事件、`Step`（构造子带 `Authorized` 与租户前提）、迹与 `Reachable`。 |
| `SecurityArch/Props/{Mediation,Isolation,Authorization,Noninterference}.lean` | `SecurityArch` | 可复用的架构性质：完全中介、隔离、授权、非干扰。 |
| `SecurityArch/Scenarios/Microservice.lean` | `SecurityArch.Scenarios.Microservice` | 微服务多租户：跨租户写不可达、同租户写可见。 |
| `SecurityArch/Scenarios/K8sEscape.lean` | `SecurityArch.Scenarios.K8sEscape` | K8s 准入/逃逸的 7 类逃逸面；`strict` 策略下不可达，`lax` 策略有反例。 |
| `SecurityArch/Scenarios/ZeroTrust.lean` | `SecurityArch.Scenarios.ZeroTrust` | 零信任接入的薄模型。 |
| `SecurityArch/Scenarios/DeviceBoundProof.lean` | `SecurityArch.Scenarios.DeviceBoundProof` | 设备绑定证书：持私钥者可签，不能证明“持钥者即本人”。 |
| `SecurityArch/Scenarios/ObjectStorage.lean` | `SecurityArch.Scenarios.ObjectStorage` | 对象存储基础模型：桶/对象/ACL 语义。 |
| `SecurityArch/Scenarios/OssExposure.lean` | `SecurityArch.Scenarios.OssExposure` | OSS 公网暴露：匿名读/写、签名 URL、桶策略、ACL 与 15 条暴露义务。 |
| `Audit.lean` | — | **自动生成**（`scripts/gen_axiom_audit.py --write`），import 全部模块并对全部定理逐条 `#print axioms`。请勿手改。 |

定理总数：**141 条 theorem/lemma，17 个源模块**（其中 13 个模块含定理；`SecurityArch` 场景包占 6 个模块、68 条。`--check` 会核对数量与名字）。单次 design 专用模型放在对应设计的 `lean/` 目录，不进入本包。
K8s 有两套模型：`Scenarios/K8sAdmission.lean` 是 6/18 的示例，`SecurityArch/Scenarios/K8sEscape.lean`
是 7 类逃逸面模型；两者不要混用。向量清单见
`../vectors/k8s-escape.yaml`（18 条，其中 6 条 modeled）。

## 两套契约的关系

本目录同时存在两套契约，命名空间不同，引用时必须写全名：

* `Contract.lean` 的 `SecurityArch.Kit` 是 v1.1 的通用契约示例，`RawStep`/`Step` 分离；
* 场景包使用 `SecurityArch.Basic.Step`，`Step` 构造子直接带 `Authorized` 前提。
  `SecurityArch.step_authorized` 只是构造子消去器，**不是**“完全中介”定理。

场景包尚未迁移到 `SecurityArch.Kit.Step`。不要把 `SecurityArch.Kit.step_iff_raw_authorized`
的结论套到 `SecurityArch.Basic.Step` 上；两者语义不同。本仓库示例证明书引用的是
`SecurityArch.Scenarios.*`，不是 `SecurityArch.Kit.*`。

## 构建与审计

```bash
cd assets/lean
lake build                 # 编译 Contract / BusinessRules / Scenarios.K8sAdmission / SecurityArch
lake env lean Audit.lean   # 逐条打印 #print axioms（需要先 lake build）
```

在仓库根执行（`scripts/check.sh` 也调用它）：

```bash
python3 scripts/gen_axiom_audit.py --check      # 0 = 通过；1 = 失败（源码违规或 Audit.lean 过期）
python3 scripts/gen_axiom_audit.py --write      # 修改定理后重新生成 Audit.lean
python3 scripts/gen_axiom_audit.py --write-lock # 重新生成 statements.lock（审计通过后）
```

**公理白名单**：`propext`、`Classical.choice`、`Quot.sound`（每个定理的依赖集合必须是
它的子集；不依赖任何公理也合格）。`sorryAx` 表示证明未闭合。生成脚本同时对源码做
静态扫描，命中 `axiom`、`unsafe`、`implemented_by`、`@extern`、`partial`、
`native_decide`、`sorry` 任一即失败（跳过注释与字符串）。

CI 建议（`make check` / `scripts/check.sh` 已覆盖）：先 `lake build`，再
`lake env lean Audit.lean` 并解析公理集合，最后跑 `tests/negative/` 的两个反例，
确保“引入 `axiom` 或 `sorry` 会让检查失败”这条防线本身有效。

> 生成器的声明正则支持含 `?`/`!` 的定理名（例如 `allow?_eq_core`）；新增这类名字后
> 必须重新 `--write` 与 `--write-lock`，否则 `--check` 会因锁文件过期而失败。

## Contract v1.1：为什么要 `RawStep` 与 `Step` 分开

v1.0 的 `Step` 归纳关系把 `Authorized` 写进了每个构造子，于是
`step_authorized : Step s e s' → Authorized s e` 只是归纳类型的消去器——
“完全中介”从构造子的形状里“免费”得到了，没有证明任何东西（method-redteam C01）。

v1.1 改成：

```lean
inductive RawStep (s : State) : Event → State → Prop   -- 未做授权过滤的过近似迁移
def Step (s : State) (e : Event) (s' : State) : Prop :=
  RawStep s e s' ∧ Authorized s e                     -- 定义即“中介”的显式化
```

* `step_iff_raw_authorized` 是定义展开（`Iff.rfl`）；
* `wellformed_step_authorized`（旧名 `step_authorized`，保留别名）是模型良构性消去，
  **不是**安全定理；
* `raw_unauthorized_possible` 给出一个 `RawStep` 成立但 `Authorized` 不成立的 witness，
  说明授权过滤确实有内容（若 `RawStep` 已排除越权迁移，过滤就是多余的）；
* 未授权步骤的不存在性由 `unauthorized_no_step : ¬ Authorized s e → ¬ ∃ s', Step s e s'` 给出。

**“真实系统的所有安全相关事件都经过 PEP”无法在模型内证明**，它是信任基（TCB）假设：
假设账本条目 `A-COMPLETE-MEDIATION`，owner：架构/平台负责人，证据：PEP 接入方式与
准入控制器配置审计，有效期：每次架构变更后复审。`Contract.mediation` 字段只是模型
良构性；把它读成“系统已完全中介”是过度解读。

### 读隔离与模型边界

v1.1 还修了 C02：`read` 事件的 `Authorized` 要求 `SameTenant`，因此
`read_only_same_tenant` / `cross_tenant_read_impossible` 可证，`read_stutter` 说明读不改状态。
但**读的返回值、错误码、资源存在性、时序与大小等侧信道不在模型内**：`Obs` 只有
`absent` / `denied` / `value v` 三个粗粒度结果，`LowEq` 只覆盖状态与观察值。
`other_tenant_change_invisible` 等非干扰定理必须按这个边界引用，不能外推成
“跨租户不可观察”。

## `BusinessRules.lean` 的定位

业务判定（审批、配额、折扣）可以复用同一套方法：薄模型、非空虚、反例优先。
它证明的是“业务规则在模型里没有被违反”，不是安全性质，也不能替代数据/流程证据。

## 模型边界与“不是安全证明”声明（摘要）

* 读操作语义（返回内容、错误码、存在性、时序/大小侧信道）不建模；
* 运行时行为、镜像内容、内核漏洞、供应链、RBAC/网络策略的实际配置不在模型内；
* K8s 场景只覆盖可判定的 Pod 字段；`K8sAdmission` 覆盖 6/18 条向量，
  `K8sEscape` 覆盖 7 类逃逸面，其余在 `../vectors/k8s-escape.yaml` 中标注为 unmodeled，
  reason 写明模型边界；
* 真实生效依赖组织/平台/身份/网络/数据/运维/人员七类前置条件（见设计证明书）；
* 任何“已证明安全”的对外表述都超出本目录能提供的证据等级；结论必须与
  结论档位（S/A/B/C）和 `claim_status`（proved / conditional / refuted / unknown）匹配。
