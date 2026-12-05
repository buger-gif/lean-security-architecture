import SecarchIdentityBinding.Standard

/-!
# SecarchIdentityBinding.Pack — 包清单、前提账本与条目索引

本文件是 `secarch-identity-binding` 定理包的机器可读清单（SPEC §9）：

* `pack`：包级元数据（id / 版本 / 分类 / 许可 / 评审日期 / 模型外排除）；
* `premises`：前提账本（v1.3）——观测范围、控制配置、攻击者能力三条前提；
* `entries`：九条身份绑定条目的元数据；`theoremName` 指向真实 Lean 常量，
  `Audit.lean` 会逐条做 `#print axioms`，元数据与证明不允许脱节。

九条定理都是**观测模型**结论：验证器只读取声明的观测视图，定理说明该视图
能区分什么、不能区分什么。它们不声称任何密码学原语的安全性。
-/

namespace SecarchIdentityBinding

/-- 包清单。`categories` 使用 `references/theorem-taxonomy.md` 的已登记 slug：
`identity-auth`（身份、凭据、认证与授权绑定）。 -/
def pack : PackMeta :=
  { id := "secarch-identity-binding"
    title := "SecarchIdentityBinding：静态因素、设备、请求与一次性口令的观测极限理论包"
    version := "0.1.0"
    categories := ["identity-auth"]
    license := "MIT"
    maintainers := ["lean-security-architecture"]
    reviewedAt := "2026-12-05"
    formatVersion := "1.3"
    excludes :=
      [ "密码学原语的强度（哈希/签名/口令算法、密钥长度、随机数质量）不在模型内；凭据与 OTP 只是编号。",
        "凭据/密钥/口令的签发、分发、存储、轮换与撤销的实现不在模型内。",
        "设备证明（attestation）只建模为 Bool；度量链、签名链、TPM/安全区实现不在模型内。",
        "社会工程、钓鱼话术与人员流程不在模型内；模型只覆盖协议层能否区分意图与通道。",
        "会话存储、并发、缓存、时钟同步的实现不在模型内；TTL 比较是抽象时间。",
        "授权与策略判定不在本包；属 secarch-mediation / secarch-capability 的条目。" ] }

/-- 前提账本（v1.3）。`ifFalse` 列出前提失效会破坏的条目 id，供引用闭合校验。 -/
def premises : List Premise :=
  [ { id := "A-OBS-identity"
      kind := .hypothesis
      statement :=
        "观测范围封闭：验证器的放行决定只读取条目声明的观测视图（静态凭据、设备、通道、时间、意图摘要、OTP 状态）；不存在视图之外的旁路放行、人工白名单或隐式信任。"
      owner := "architecture-review"
      evidence :=
        "E2：本包 Model.lean 把每条放行谓词的输入限制为对应 View 结构；定理对任意世界成立，不依赖实现细节。"
      validUntil := "2027-12-05"
      ifFalse := ["identity.static-factor-not-identity", "identity.device-not-identity",
                  "identity.attestation-not-intent", "identity.intent-channel-separates",
                  "identity.connection-level-not-per-request", "identity.ttl-window-replay",
                  "identity.ttl-monotone", "identity.otp-single-use-rejects-replay",
                  "identity.otp-relay-open"] }
    , { id := "A-CFG-identity"
        kind := .config
        statement :=
          "控制配置：被引用的控制（请求摘要绑定、通道绑定、一次性口令的已消费标记、TTL 窗口）按模型生效；未配置的控制不在放行路径上，条目按配置后的谓词陈述。"
        owner := "architecture-review"
        evidence :=
          "E2：本包 Companions.lean 的 satisfiable/discriminates 见证同时覆盖控制开启与控制关闭两种配置。"
        validUntil := "2027-12-05"
        ifFalse := ["identity.static-factor-not-identity", "identity.device-not-identity",
                    "identity.attestation-not-intent", "identity.intent-channel-separates",
                    "identity.connection-level-not-per-request", "identity.ttl-window-replay",
                    "identity.ttl-monotone", "identity.otp-single-use-rejects-replay",
                    "identity.otp-relay-open"] }
    , { id := "A-TM-identity"
        kind := .hypothesis
        statement :=
          "攻击者能力：攻击者可捕获并搬运静态凭据、在 TTL 窗口内重放、实时中继一次性口令、替换设备/通道；不能伪造密码学原语，也不能读取或修改验证器视图之外的信号。"
        owner := "architecture-review"
        evidence :=
          "E2：本包定理以“两个世界共享同一观测”刻画上述能力；不把密码学伪造列为可达攻击。"
        validUntil := "2027-12-05"
        ifFalse := ["identity.static-factor-not-identity", "identity.device-not-identity",
                    "identity.attestation-not-intent", "identity.intent-channel-separates",
                    "identity.connection-level-not-per-request", "identity.ttl-window-replay",
                    "identity.ttl-monotone", "identity.otp-single-use-rejects-replay",
                    "identity.otp-relay-open"] } ]

/-- 条目元数据。九条都以观测视图的区分能力为陈述对象。 -/
def entries : List Entry :=
  [ { id := "identity.static-factor-not-identity",
      theoremName := "SecarchIdentityBinding.static_admits_impostor",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "静态凭据不能证明身份：若验证器只读取凭据/设备/通道/时间视图，且放行了某个世界的请求，则同一视图下换一个实际发起者（冒名者）仍被放行。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "凭据捕获与搬运的实现可行性（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.static_satisfiable",
      discriminates := ["SecarchIdentityBinding.static_bound_rejects_impostor"],
      threatModel := ["TV-ID-STATIC"],
      source := "NIST SP 800-63B (2017), Authenticator Assurance Levels；W3C WebAuthn Level 2 (2021), 凭据与用户绑定；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.device-not-identity",
      theoremName := "SecarchIdentityBinding.device_admits_impostor",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "设备绑定不能证明身份：设备标识与凭据都可被搬运或盗用；若验证器只读取凭据/设备/时间视图，同一视图下换一个实际发起者仍被放行。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "设备标识可克隆/可搬运的实现可行性（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.device_satisfiable",
      discriminates := ["SecarchIdentityBinding.device_bound_rejects_impostor"],
      threatModel := ["TV-ID-DEVICE"],
      source := "NIST SP 800-207 (2020), 设备态势与零信任；NIST SP 800-63B (2017), 设备绑定不是用户认证；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.attestation-not-intent",
      theoremName := "SecarchIdentityBinding.attestation_admits_any_intent",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "设备证明不能证明用户意图：证明只说明设备状态（attested = true）；同一证明下换一个意图（intent）仍被放行。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "设备证明链的实现（度量/签名/安全区）在包外"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.attest_satisfiable",
      discriminates := ["SecarchIdentityBinding.attest_intent_rejects_impostor"],
      threatModel := ["TV-ID-INTENT"],
      source := "TCG TPM 2.0 Library (2019), 平台证明的语义边界；NIST SP 800-155 (2011), BIOS 完整性；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.intent-channel-separates",
      theoremName := "SecarchIdentityBinding.intent_mismatch_rejected",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "请求摘要与通道绑定能区分意图：若放行要求凭据、通道、意图三者都等于请求字段，则意图不匹配（或通道不匹配）的请求被拒绝。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "用户确认界面的抗篡改实现（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.intent_satisfiable",
      discriminates := ["SecarchIdentityBinding.intent_static_admits_wrong_action"],
      threatModel := ["TV-ID-INTENT", "TV-ID-CHANNEL"],
      source := "RFC 6749 OAuth 2.0 (2012) §10.12, CSRF 与请求绑定；RFC 6750 Bearer Token (2012) §3, 受众/范围绑定；OWASP ASVS v4.0.3 (2021) V3, 会话与请求绑定；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.connection-level-not-per-request",
      theoremName := "SecarchIdentityBinding.connection_level_admits_distinct",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "连接建立不等于逐请求授权：会话级检查（connected = true）对任意动作的请求都放行；只有逐请求绑定才能区分不同动作。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "会话状态存储与并发（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.connection_satisfiable",
      discriminates := ["SecarchIdentityBinding.connection_per_request_discriminates"],
      threatModel := ["TV-ID-INTENT"],
      source := "Saltzer & Schroeder (1975), complete mediation / least privilege；CWE-384 Session Fixation；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.ttl-window-replay",
      theoremName := "SecarchIdentityBinding.ttl_window_replay",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "短效凭据是时间窗内的 bearer：同一凭据可在有效期内被两个不同发起者在不同时间使用；TTL 只压缩重放窗口，不把凭据变成逐请求证明。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "时钟同步与过期判断的实现（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.ttl_satisfiable",
      discriminates := ["SecarchIdentityBinding.ttl_zero_closes_window"],
      threatModel := ["TV-ID-REPLAY", "TV-ID-WINDOW"],
      source := "RFC 6749 OAuth 2.0 (2012) §1.4, access token 生命周期；NIST SP 800-63B (2017), reauthentication 与时间窗；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.ttl-monotone",
      theoremName := "SecarchIdentityBinding.ttl_shorter_admits_subset",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "缩短 TTL 只会缩小放行集合：更短 TTL 放行的请求集合是更长 TTL 的子集；因此“短效”是可量化的风险收敛，而不是逐请求绑定。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "时钟同步与过期判断的实现（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.ttl_monotone_satisfiable",
      discriminates := ["SecarchIdentityBinding.ttl_longer_adds_request"],
      threatModel := ["TV-ID-WINDOW"],
      source := "NIST SP 800-63B (2017), 认证器生命周期与重认证；RFC 6749 (2012) §1.4；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.otp-single-use-rejects-replay",
      theoremName := "SecarchIdentityBinding.otp_replay_rejected",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "一次性口令关闭重放：口令被标记为已消费后，再次出示同一口令的请求被拒绝。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "消费标记的原子性与存储（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.otp_satisfiable",
      discriminates := ["SecarchIdentityBinding.otp_reuse_when_flag_ignored"],
      threatModel := ["TV-ID-REPLAY"],
      source := "RFC 4226 HOTP (2005) §7.4, 重放防护；RFC 6238 TOTP (2011) §5.2, 一次性使用；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" },
    { id := "identity.otp-relay-open",
      theoremName := "SecarchIdentityBinding.otp_relay_admits",
      layer := "identity-binding",
      category := "identity-auth",
      statement := "一次性口令不关闭实时中继：只校验口令值与未消费时，同一口令可从不同通道被中继放行；“一次一密”约等于单次持有证明，不等于用户在场或用户意图。",
      status := .modelChecked,
      confidence := .verified,
      evidenceSubject := some .model,
      assumptions := ["A-OBS-identity", "A-CFG-identity", "A-TM-identity"],
      tcb := ["Lean 4 内核与观测模型",
              "钓鱼/中继的社会工程可行性（包外）"],
      premises := [{ premiseId := "A-OBS-identity", binder := "view" },
                   { premiseId := "A-CFG-identity", binder := "cfg" },
                   { premiseId := "A-TM-identity", binder := "attacker" }],
      satisfiableBy := some "SecarchIdentityBinding.otp_relay_satisfiable",
      discriminates := ["SecarchIdentityBinding.otp_request_binding_rejects_relay"],
      threatModel := ["TV-ID-RELAY"],
      source := "NIST SP 800-63B (2017) §5.1.3.1, verifier impersonation resistance；W3C WebAuthn Level 2 (2021), 源绑定与用户在场；packs/theory/secarch-identity-binding/SecarchIdentityBinding/Model.lean",
      reviewedAt := "2026-12-05" } ]

/-- 按类别取条目（供消费方渲染）。 -/
def entriesIn (category : String) : List Entry :=
  entries.filter (fun e => e.category == category)

/-- 条目类别索引。 -/
def categoryIndex : List String :=
  entries.map (fun e => e.category) |>.eraseDups

/-- 引用串示例：`pack.cite` 生成稳定的包内引用。 -/
example : pack.cite "identity.static-factor-not-identity" =
    "secarch-identity-binding@0.1.0#identity.static-factor-not-identity" := rfl

end SecarchIdentityBinding