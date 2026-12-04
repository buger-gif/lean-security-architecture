import SecarchCapability

/-!
# 公理审计（secarch-capability 定理包）

构建后运行：

```bash
lake env lean Audit.lean
```

期望：每条定理只依赖 `propext`、`Classical.choice`、`Quot.sound`（或更少）；
出现未闭合公理（如 `sorryAx`）会被 `#print axioms` 直接暴露，必须修掉后才能发布。

覆盖范围（SPEC §11）：
1. `Pack.lean` 中 `entries` 的每个 `theoremName`（四条安全性质定理）；
2. `Companions.lean` 的全部伴随定理（可满足性 / 判别力 / 必要性 / 非空虚）；
3. 参考实例、威胁向量覆盖与内部引理一并审计，确保元数据与 Lean 不脱节。
-/

-- 条目层：四条安全性质定理（Pack.entries 的 theoremName）
#print axioms SecarchCapability.access_subset_granted
#print axioms SecarchCapability.no_amplification
#print axioms SecarchCapability.unforgeable
#print axioms SecarchCapability.no_ambient_authority

-- 条目层：可满足性见证（satisfiableBy）
#print axioms SecarchCapability.access_subset_granted_satisfiable
#print axioms SecarchCapability.no_amplification_satisfiable
#print axioms SecarchCapability.unforgeable_satisfiable
#print axioms SecarchCapability.no_ambient_authority_satisfiable

-- 条目层：判别力反例（discriminates）
#print axioms SecarchCapability.access_subset_granted_discriminates
#print axioms SecarchCapability.no_amplification_discriminates
#print axioms SecarchCapability.unforgeable_discriminates
#print axioms SecarchCapability.no_ambient_authority_discriminates

-- 非空虚性与机制/配置必要性反例
#print axioms SecarchCapability.reference_nonvacuous
#print axioms SecarchCapability.unclosedDeriveMechanismCorrect
#print axioms SecarchCapability.unclosedConfig_not_matches
#print axioms SecarchCapability.ambientRootMechanismCorrect
#print axioms SecarchCapability.ambientRootConfig_not_matches
#print axioms SecarchCapability.unclosedDerive_reachable_true
#print axioms SecarchCapability.derives_read_write

-- 参考迁移系统与参考实例的契约证明（Model.lean）
#print axioms SecarchCapability.referenceMechanismCorrect
#print axioms SecarchCapability.referenceConfigMatches
#print axioms SecarchCapability.reference_init
#print axioms SecarchCapability.derives_iff_noStronger
#print axioms SecarchCapability.mem_referenceUniverse
#print axioms SecarchCapability.filter_ne_subset

-- 不变量的初态/单步保持引理（Theorems/Capability.lean）
#print axioms SecarchCapability.access_subset_granted_base
#print axioms SecarchCapability.access_subset_granted_step
#print axioms SecarchCapability.no_amplification_base
#print axioms SecarchCapability.no_amplification_step
#print axioms SecarchCapability.unforgeable_base
#print axioms SecarchCapability.unforgeable_step
#print axioms SecarchCapability.no_ambient_authority_base
#print axioms SecarchCapability.no_ambient_authority_step

-- 威胁向量覆盖（Threats.lean）
#print axioms SecarchCapability.capabilityThreats_captured