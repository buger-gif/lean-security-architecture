# 证据线（Evidence Lane）

- E2：Lean 工程可复现编译（`lake build`，15 条 `#print axioms` 仅 propext）；0007 沙箱执行链逆向。
- E1：运行时钩子加载、配置校验、fail-open 分支、审计参数、托管写拒绝均为代码路径证据，附字节偏移与函数名。
- E0：企业租户实测、检测阻断率、审计丢失率均无样本；AC-06 以 n=5、k=0 登记，不报百分比。
- 证据强度决定 grade=A：模型内成立、代码可复现，但没有部署级验证，不能升级为 S。
- 复现入口：`lean/` 下 `lake build`；`scripts/check_case.py --case examples/workbuddy-edition-security`。
