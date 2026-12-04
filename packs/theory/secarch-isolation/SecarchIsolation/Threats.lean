import SecarchIsolation.Interface
import SecarchCore.Threats

/-!
# SecarchIsolation.Threats — 隔离威胁模型

隔离线的威胁模型把「攻击面」定义为机制暴露的五类事件：读、写、
读授权、写授权、撤销。每类事件都是攻击者可以尝试触发的迁移，
因此威胁向量形如 `M.step s e s' ∧ <该类事件的目标 ≠ none>`：

* `TV-SECARCH-READ` —— 越权读探测（跨租户读取尝试）；
* `TV-SECARCH-WRITE` —— 越权写尝试；
* `TV-SECARCH-GRANT-READ` —— 读权限提升尝试；
* `TV-SECARCH-GRANT-WRITE` —— 写权限提升尝试；
* `TV-SECARCH-REVOKE` —— 撤销操作（撤销本身不产生权限，但会改变观察）。

`defaultThreats` 是上述五类事件的完整威胁模型；它的覆盖性
（`defaultThreats_covered`）由构造直接得到：每个向量的攻击迁移都带
`M.step` 合取项。安全定理对**任意**威胁模型成立，参考小模型只是用
`defaultThreats` 做非空虚/区分 witness。

注意：威胁模型的「覆盖」只说明攻击迁移是机制迁移的子集，不说明
攻击必然成功；隔离定理说的正是「即使攻击者触发这些迁移，隔离不变量
仍然保持」。
-/

namespace SecarchIsolation

/-- 越权读探测：触发读事件。 -/
def readThreat (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-SECARCH-READ"
  source := "隔离威胁表 §2.1：跨租户读取面（攻击者触发读事件）"
  attack := fun s e s' => M.step s e s' ∧ M.readTarget e ≠ none

/-- 越权写尝试：触发写事件。 -/
def writeThreat (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-SECARCH-WRITE"
  source := "隔离威胁表 §2.2：跨租户写入面（攻击者触发写事件）"
  attack := fun s e s' => M.step s e s' ∧ M.writeTarget e ≠ none

/-- 读权限提升尝试：触发读授权事件。 -/
def grantReadThreat (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-SECARCH-GRANT-READ"
  source := "隔离威胁表 §2.3：读授权提升面（攻击者尝试获得读授权）"
  attack := fun s e s' => M.step s e s' ∧ M.grantReadTarget e ≠ none

/-- 写权限提升尝试：触发写授权事件。 -/
def grantWriteThreat (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-SECARCH-GRANT-WRITE"
  source := "隔离威胁表 §2.4：写授权提升面（攻击者尝试获得写授权）"
  attack := fun s e s' => M.step s e s' ∧ M.grantWriteTarget e ≠ none

/-- 撤销操作：触发撤销事件（撤销不产生权限，但改变状态）。 -/
def revokeThreat (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-SECARCH-REVOKE"
  source := "隔离威胁表 §2.5：撤销面（攻击者尝试撤销授权）"
  attack := fun s e s' => M.step s e s' ∧ M.revokeTarget e ≠ none

/-- 默认威胁模型：覆盖机制的完整事件面。 -/
def defaultThreats (M : Mechanism) : List (SecarchCore.ThreatVector M.State M.Event) :=
  [readThreat M, writeThreat M, grantReadThreat M, grantWriteThreat M, revokeThreat M]

/-- 攻击步：威胁模型中某个向量的攻击迁移。 -/
abbrev attackStep (M : Mechanism) (tm : List (SecarchCore.ThreatVector M.State M.Event)) :
    M.State → M.Event → M.State → Prop :=
  fun s e s' => ∃ tv, tv ∈ tm ∧ tv.attack s e s'

theorem readThreat_captured (M : Mechanism) :
    SecarchCore.Captured M.step (readThreat M) := by
  intro s e s' h
  exact h.1

theorem writeThreat_captured (M : Mechanism) :
    SecarchCore.Captured M.step (writeThreat M) := by
  intro s e s' h
  exact h.1

theorem grantReadThreat_captured (M : Mechanism) :
    SecarchCore.Captured M.step (grantReadThreat M) := by
  intro s e s' h
  exact h.1

theorem grantWriteThreat_captured (M : Mechanism) :
    SecarchCore.Captured M.step (grantWriteThreat M) := by
  intro s e s' h
  exact h.1

theorem revokeThreat_captured (M : Mechanism) :
    SecarchCore.Captured M.step (revokeThreat M) := by
  intro s e s' h
  exact h.1

/-- 默认威胁模型被机制的迁移关系覆盖。 -/
theorem defaultThreats_covered (M : Mechanism) :
    SecarchCore.ThreatModelCovers M.step (defaultThreats M) := by
  intro tv hmem
  simp only [defaultThreats, List.mem_cons, List.not_mem_nil, or_false] at hmem
  obtain rfl | rfl | rfl | rfl | rfl := hmem
  · exact readThreat_captured M
  · exact writeThreat_captured M
  · exact grantReadThreat_captured M
  · exact grantWriteThreat_captured M
  · exact revokeThreat_captured M

/-- 默认威胁模型包含读授权向量（witness 可达性用）。 -/
theorem grantReadThreat_mem_default (M : Mechanism) :
    grantReadThreat M ∈ defaultThreats M := by
  simp [defaultThreats]

/-- 默认威胁模型包含写授权向量（witness 可达性用）。 -/
theorem grantWriteThreat_mem_default (M : Mechanism) :
    grantWriteThreat M ∈ defaultThreats M := by
  simp [defaultThreats]

end SecarchIsolation