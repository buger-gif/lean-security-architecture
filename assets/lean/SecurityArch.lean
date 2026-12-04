import SecurityArch.Basic.Types
import SecurityArch.Basic.Step
import SecurityArch.Basic.Trace
import SecurityArch.Props.Mediation
import SecurityArch.Props.Isolation
import SecurityArch.Props.Authorization
import SecurityArch.Props.Noninterference
import SecurityArch.Scenarios.Microservice
import SecurityArch.Scenarios.K8sEscape
import SecurityArch.Scenarios.ZeroTrust
import SecurityArch.Scenarios.DeviceBoundProof
import SecurityArch.Scenarios.ObjectStorage
import SecurityArch.Scenarios.OssExposure

/-!
# SecurityArch

安全架构建模的最小骨架。场景模块各自独立，横向属性在 `Props/`。
新增场景时：先写 `Scenarios/Xxx.lean` 的模型与定理，再把证明义务登记到
案例的 `meta.json` 与证明书中。
-/
