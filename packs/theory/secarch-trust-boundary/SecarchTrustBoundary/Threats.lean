import SecarchCore
import SecarchTrustBoundary.Interface
import SecarchTrustBoundary.Model

/-!
# SecarchTrustBoundary.Threats — 威胁向量与覆盖

本包模型化的四类威胁（对应四条条目）：

1. `TV-AUTH-CROSS-CHANNEL`：认证事件把主体绑定到与本凭证通道不一致的通道，
   导致其他通道可以复用该身份（违反 `AuthBinding`）。
2. `TV-TOKEN-CONTEXT-MISMATCH`：调用携带的令牌其 issuer/audience/算法/有效期语境
   与配置不一致，但仍被接受并挂到通道上（违反 `TokenContextBound`）。
3. `TV-REPLAY-EFFECT`：`replay` 事件产生非恒等效果，或同一 nonce 被再次接受
   （违反 `ReplayImpossible`）。
4. `TV-DEPUTY-UNAUTHORIZED`：以他人身份行事但没有显式授权（违反
   `ConfusedDeputyImpossible`）。

每个向量的攻击迁移都显式包含 `M.step s e s'` 作为分量：威胁向量是「系统一步中
违反对应安全目标的那一步」，因此 `Captured` 可证，`ThreatModelCovers` 也成立。
-/

namespace SecarchTrustBoundary

/-- 威胁向量 1：认证绑定到错误通道。 -/
def tvAuthCrossChannel (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-AUTH-CROSS-CHANNEL"
  source := "RFC 8446 §E.1.1 (channel binding), RFC 9266 (tls-exporter), RFC 8705 (mTLS client auth)"
  attack := fun s e s' =>
    M.step s e s' ∧ M.kind e = .authenticate ∧
      ∃ c cred, M.channel e = some c ∧ M.caller e = some cred ∧
        cred.channel ≠ c ∧ M.chanBound s' c = some cred.subject

/-- 威胁向量 2：令牌语境不匹配仍被接受。 -/
def tvTokenContextMismatch (M : Mechanism) (cfg : Config) :
    SecarchCore.ThreatVector M.State M.Event where
  id := "TV-TOKEN-CONTEXT-MISMATCH"
  source := "RFC 7519 §4.1.1/§4.1.3/§4.1.4 (iss/aud/exp), RFC 9068 (AT+JWT), RFC 8705 §3"
  attack := fun s e s' =>
    M.step s e s' ∧ M.kind e = .call ∧
      ∃ c tok, M.channel e = some c ∧ M.token e = some tok ∧
        (tok.issuer ≠ cfg.issuer ∨ tok.audience ≠ cfg.audience ∨
          tok.alg ∉ cfg.allowedAlgs ∨ tok.age > cfg.maxTokenAge) ∧
        M.tokenOn s' c = some tok

/-- 威胁向量 3：重放产生新效果。 -/
def tvReplayEffect (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-REPLAY-EFFECT"
  source := "RFC 7519 §4.1.7 (jti), RFC 9449 (DPoP), RFC 8705 §3.1 (access token replay)"
  attack := fun s e s' => M.step s e s' ∧ M.kind e = .replay ∧ s' ≠ s

/-- 威胁向量 4：无显式授权的代表调用。 -/
def tvDeputyUnauthorized (M : Mechanism) : SecarchCore.ThreatVector M.State M.Event where
  id := "TV-DEPUTY-UNAUTHORIZED"
  source := "RFC 6749 §10.3 (confused deputy), RFC 9700 (OAuth 2.0 security BCP)"
  attack := fun s e s' =>
    M.step s e s' ∧ M.kind e = .delegateCall ∧
      ∃ c cred b act, M.channel e = some c ∧ M.caller e = some cred ∧
        M.onBehalfOf e = some b ∧ M.action e = some act ∧
        cred.subject ≠ b ∧ ¬ M.authorizedFor s cred.subject b act ∧
        M.actedFor s' cred.subject b act

/-- 本包的威胁模型：四个向量。 -/
def threatVectors (M : Mechanism) (cfg : Config) :
    List (SecarchCore.ThreatVector M.State M.Event) :=
  [tvAuthCrossChannel M, tvTokenContextMismatch M cfg, tvReplayEffect M, tvDeputyUnauthorized M]

/-- 威胁模型被系统迁移捕获（每个攻击迁移都是系统一步）。 -/
theorem threatModelCovers (M : Mechanism) (cfg : Config) :
    SecarchCore.ThreatModelCovers M.step (threatVectors M cfg) := by
  intro tv htv
  simp only [threatVectors, List.mem_cons, List.mem_nil_iff, List.not_mem_nil,
    or_false] at htv
  rcases htv with rfl | rfl | rfl | rfl
  · intro s e s' h
    exact h.1
  · intro s e s' h
    exact h.1
  · intro s e s' h
    exact h.1
  · intro s e s' h
    exact h.1

end SecarchTrustBoundary
