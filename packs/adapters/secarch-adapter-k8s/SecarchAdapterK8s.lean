/-
  SecarchAdapterK8s
  =================

  Kubernetes 适配器包入口。

  本包把 `secarch-isolation` 与 `secarch-mediation` 两个理论包的抽象模型
  实例化到 Kubernetes 的公开隔离/策略执行面上：

  * 隔离面：Namespace / NetworkPolicy（默认拒绝）/ RBAC / PSA / Seccomp；
  * 策略执行面：ValidatingAdmissionPolicy（PEP）× Pod Security Admission
    （PDP）/ RBAC 授权。

  本包只建模公开 API 文档描述的行为，不建模真实集群实现，也不声称
  任何真实集群已通过测试。见 README 的假设账本与已知限制。
-/
import SecarchAdapterK8s.Standard
import SecarchAdapterK8s.Model
import SecarchAdapterK8s.Snapshot
import SecarchAdapterK8s.ConfigMatches
import SecarchAdapterK8s.Assumptions
import SecarchAdapterK8s.Compat
import SecarchAdapterK8s.Theorems
import SecarchAdapterK8s.Companions
import SecarchAdapterK8s.Pack