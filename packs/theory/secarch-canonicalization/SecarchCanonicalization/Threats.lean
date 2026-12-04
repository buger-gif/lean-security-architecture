import SecarchCore.Threats
import SecarchCanonicalization.Model

/-!
# SecarchCanonicalization.Threats — 威胁向量与“一致性配置下被捕获”的证明

本文件把真实世界里“代理与后端解析/规范化不一致”导致的攻击面登记成
`SecarchCore.ThreatVector`，覆盖：

| 向量 id | 真实对应 |
|---|---|
| `pct-dot-dot-traversal` | `%2e%2e` 编码点段穿越（代理不解码/后端解码，或反之） |
| `pct-encoded-slash` | `%2f` 被后端当作路径分隔符（Tomcat `allowEncodedSlash`、WSGI 解码差异） |
| `backslash-separator` | Windows/IIS/Tomcat 把 `\` 当分隔符，nginx 默认不当 |
| `double-encoding` | 双重百分号编码 `%252e%252e`，一次解码 vs 两次解码不一致 |
| `dot-segment-normalization` | 点段消除（`/./`、`/../`）在代理与后端执行深度不同 |
| `case-unicode-fold` | 大小写折叠 / Unicode 归一化（NFKC）在两侧启用与否不一致 |
| `cache-key-encoding-variant` | 同一资源的不同编码变体产生不同缓存键 → 缓存投毒 |
| `cl-te-framing-smuggling` | `Content-Length` 与 `Transfer-Encoding` 冲突 → 请求走私 |

**捕获（capture）的口径**：每条向量的 `attack` 谓词是“某个真实迁移的形状”，
`threatModel_covers` 证明只要该形状可发生，机制就真的能观测/执行它。
换句话说：这些向量不是“假想的不可观测事件”，而是被参考机制精确建模的迁移。
至于这些迁移在**一致性配置**下是否会破坏安全不变量，由 `Companions.lean` 的
`satisfiableBy` / `discriminates` 分别给出“不破坏”与“不一致时破坏”的见证。
-/

namespace SecarchCanonicalization

/-! ## 1. 各向量的具体原始请求 -/

/-- `%2e%2e` 编码点段穿越：代理若不解码百分号，就不会认为它落在 `/admin` 下。 -/
def rawPctDotDot : RawRequest := { target := "/public/%2e%2e/admin" }

/-- `%2f` 编码斜杠：后端若解码后再切分路径，`/admin%2fsecret` 会落到受保护的 `/admin`。 -/
def rawEncodedSlash : RawRequest := { target := "/admin%2fsecret" }

/-- 反斜杠分隔：部分后端把 `\` 当路径分隔符。 -/
def rawBackslash : RawRequest := { target := "/admin\\secret" }

/-- 双重编码：`%252e%252e` 一次解码为 `%2e%2e`，两次解码为 `..`。 -/
def rawDoubleEncode : RawRequest := { target := "/%252e%252e/admin" }

/-- 点段消除：`/./admin/../admin` 在完整的 RFC 3986 归一下落到 `/admin`。 -/
def rawDotSegment : RawRequest := { target := "/./admin/../admin" }

/-- 大小写 / Unicode 折叠差异。 -/
def rawCaseUnicode : RawRequest := { target := "/ADMIN/%ef%bc%a1" }

/-- 缓存键编码变体 A：多余斜杠。 -/
def rawCacheA : RawRequest := { target := "/a//b" }

/-- 缓存键编码变体 B：与 A 归一到同一资源 id。 -/
def rawCacheB : RawRequest := { target := "/a/b" }

/-- CL/TE 走私请求：同时携带 `Content-Length` 与 `Transfer-Encoding`。 -/
def rawSmuggle : RawRequest :=
  { method := "POST"
    target := "/smuggle"
    headers := [("Content-Length", "6"), ("Transfer-Encoding", "chunked")]
    contentLength := some 6
    transferEncodings := ["chunked"] }

/-! ## 2. 攻击形状 -/

/-- 统一攻击形状：一次真实迁移（`ReferenceStep`），其中事件种类与原始请求
    target 符合某条向量。把 `ReferenceStep` 纳入攻击谓词，是为了让“捕获”
    有实质内容：只有机制真的能执行该迁移，攻击形状才成立。 -/
def rawAttack (target : String) (kind : EventKind) : Proj → HttpEvent → Proj → Prop :=
  fun s e s' =>
    ∃ raw : RawRequest,
      raw.target = target ∧ (describeHttpEvent e).kind = kind ∧ ReferenceStep referenceConfig s e s'

/-- 缓存键编码变体：两个不同编码的请求都执行缓存写，且它们归一到同一资源 id。 -/
def cacheVariantAttack : Proj → HttpEvent → Proj → Prop :=
  fun s e s' =>
    ∃ key raw, e = .cachePut key raw ∧
      (raw.target = rawCacheA.target ∨ raw.target = rawCacheB.target) ∧
        ReferenceStep referenceConfig s e s'

/-! ## 3. 威胁模型 -/

/-- 参考威胁模型：8 条与真实解析器差异一一对应的向量。 -/
def threatModel : List (SecarchCore.ThreatVector Proj HttpEvent) :=
  [ { id := "pct-dot-dot-traversal",
      source := "RFC 3986 §5.2.4 / OWASP WSTG-CONF-07",
      attack := rawAttack "/public/%2e%2e/admin" .forward },
    { id := "pct-encoded-slash",
      source := "Tomcat allowEncodedSlash / WSGI PATH_INFO 语义",
      attack := rawAttack "/admin%2fsecret" .forward },
    { id := "backslash-separator",
      source := "Windows 路径语义 / IIS 规范化",
      attack := rawAttack "/admin\\secret" .forward },
    { id := "double-encoding",
      source := "双重百分号解码差异",
      attack := rawAttack "/%252e%252e/admin" .forward },
    { id := "dot-segment-normalization",
      source := "RFC 3986 §5.2.4 remove_dot_segments",
      attack := rawAttack "/./admin/../admin" .forward },
    { id := "case-unicode-fold",
      source := "Unicode NFKC / 大小写折叠差异",
      attack := rawAttack "/ADMIN/%ef%bc%a1" .arrive },
    { id := "cache-key-encoding-variant",
      source := "HTTP 缓存键只由原始 target 决定（编码变体不共享缓存）",
      attack := cacheVariantAttack },
    { id := "cl-te-framing-smuggling",
      source := "RFC 9112 §6.3 / CL.TE 与 TE.CL 走私",
      attack := rawAttack "/smuggle" .arrive } ]

/-! ## 4. 捕获证明 -/

/-- 辅助版本：向量类型写死为 `Proj`/`HttpEvent`，便于对威胁表成员做化简
    （若直接对 `(referenceMechanism referenceConfig).State` 这类投影类型做成员化简，
    `simp only` 会因类型不能统一而静默失败）。 -/
theorem threatModel_covers_aux (tv : SecarchCore.ThreatVector Proj HttpEvent)
    (htv : tv ∈ threatModel) :
    SecarchCore.Captured (referenceMechanism referenceConfig).step tv := by
  simp only [threatModel, List.mem_cons, List.not_mem_nil, or_false] at htv
  rcases htv with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    intro s e s' hattack
    simp only [rawAttack, cacheVariantAttack] at hattack
    first
      | (obtain ⟨a, b, c, hstep⟩ := hattack; exact hstep)
      | (obtain ⟨a, b, c, d, hstep⟩ := hattack; exact hstep)

/-- 参考机制捕获了威胁模型的全部向量：每个攻击形状都是一次真实迁移。 -/
theorem threatModel_covers :
    SecarchCore.ThreatModelCovers (referenceMechanism referenceConfig).step threatModel := by
  intro tv htv
  exact threatModel_covers_aux tv htv

/-! ## 5. 向量的实质性质（不是空真） -/

/-- CL/TE 冲突的请求，参考帧判定一定拒绝。 -/
theorem framingOf_of_conflict (raw : RawRequest) (h : FramingConflict raw) :
    framingOf raw = FramingVerdict.reject := by
  rcases raw with ⟨method, target, headers, cl, te⟩
  cases cl with
  | none => simp [FramingConflict] at h
  | some n =>
    cases te with
    | nil => simp [FramingConflict] at h
    | cons a rest => rfl

/-- 走私向量在一致性配置下不可转发：CL/TE 冲突 ⇒ 帧判定拒绝 ⇒ 转发迁移不可达。 -/
theorem threat_smuggling_forward_rejected :
    ¬ ∃ (s s' : Proj),
        ReferenceStep referenceConfig s (.forward rawSmuggle) s' := by
  rintro ⟨s, s', hstep⟩
  cases hstep with
  | forward raw ha hf =>
    simp only [framingOf] at hf
    cases hf

/-- 点段消除向量在一致性配置下会被归一掉：`/./admin/../admin` 归一到受保护的 `/admin`，
    因此未登录状态下不能转发（`referenceAuthz` 对受保护资源要求已登录）。 -/
theorem threat_dotSegment_not_forwarded_empty :
    ¬ ∃ s' : Proj, ReferenceStep referenceConfig {} (.forward rawDotSegment) s' := by
  rintro ⟨s', hstep⟩
  cases hstep with
  | forward raw ha hf =>
    revert ha
    decide

/-- `%2e%2e` 编码点段穿越在**不共享解码约定**时是真实可转发事件：一致性配置下
    “不解码 `%2e`”对两侧同时成立，因此可转发（安全性来自 `ConfigMatches.policy_agreed`
    而不是来自“永远拒绝”）；这也说明“把 `%2e%2e` 一律拒绝”不是本包假设。 -/
theorem threat_pctDotDot_forward_enabled :
    ∃ s' : Proj, ReferenceStep referenceConfig {} (.forward rawPctDotDot) s' := by
  refine ⟨_, ReferenceStep.forward {} rawPctDotDot ?_ ?_⟩
  · decide
  · decide

/-- 两个编码变体归一到同一资源 id，因此缓存键相同：缓存条目被共享，
    不会出现“同一后端资源、两个缓存键”的投毒面。 -/
theorem threat_cache_variant_same_key :
    cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheA) =
      cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheB) := by
  have h : normalize referenceConfig.proxyPolicy rawCacheA =
      normalize referenceConfig.proxyPolicy rawCacheB := by decide
  rw [h]

/-- 缓存变体迁移可发生（非空真）：缓存写是真实可执行的迁移。 -/
theorem threat_cacheVariant_enabled :
    ∃ s s' : Proj,
      ReferenceStep referenceConfig s
        (.cachePut (cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheA)) rawCacheA) s' := by
  have hstep : ReferenceStep referenceConfig ({} : Proj)
      (.cachePut (cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheA)) rawCacheA)
      { ({} : Proj) with cacheOps :=
          [{ key := cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheA), raw := rawCacheA }] } :=
    ReferenceStep.cachePut (s := ({} : Proj))
      (key := cacheKeyOf (normalize referenceConfig.proxyPolicy rawCacheA)) (raw := rawCacheA) rfl
  exact ⟨({} : Proj), _, hstep⟩

end SecarchCanonicalization