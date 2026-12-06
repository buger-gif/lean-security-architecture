/-
  Nonhuman identity: OIDC workload identity for CI/CD.

  本文件是 L2 配置推导模型：从公开配置来源（GitHub Actions OIDC 文档、云 STS 信任策略、
  工作流文件）抽取抽象结构，把身份判定化为 issuer / audience / repo / sub 四元匹配，
  把吊销化为本地凭证台账，把跨域换取化为云侧资源白名单。模型只覆盖可静态推导的判定逻辑，
  不覆盖 OIDC provider 缓存与时钟、策略在云侧的漂移、runner 隔离等运行期因素（见证书 §6）。

  真实 sub 编码（GitHub Actions OIDC，2026-12 官方文档“About security hardening with
  OpenID Connect”与“Configuring OpenID Connect in Amazon Web Services”）：
    · branch job（未声明 environment）  repo:ORG/REPO:ref:refs/heads/BRANCH
    · environment job（声明 environment）repo:ORG/REPO:environment:ENV
    · pull_request job                  repo:ORG/REPO:pull_request
  三者互斥：同一 sub 不会同时携带 ref 与 environment。旧版模型把 ref 与 environment
  写成同时必填，导致 main_can_get_prod 的见证在真实 token 形态下不可达（红队 R2），
  本文件按真实编码重建；2026-07-15 起新仓库/immutable 格式的 sub 在 ORG/REPO 后附
  owner/repo 数字 ID（repo:ORG@ID/REPO@ID:...），模型抽象为 repo 字符串（假设 A-02）。

  旧宽策略为何必须建模（红队 R1）：审计估计有 96 条信任策略/权限规则用仓库通配
  （repo:ORG/REPO:*）或 ref 前缀（refs/heads/*）授权。只证明“收紧后的 prodPolicy 拒绝
  fork PR”并不能证明收紧前的宽策略挡住了风险——那正是头号失败模式。所以模型保留
  legacy 宽策略，并给出它们确实会放行冒用的反例定理（PO-09 / PO-10 / PO-11）。
-/
namespace Oidc

/-- 真实 GitHub OIDC sub 的三种互斥编码（见文件头）。 -/
inductive Sub where
  | branch (ref : String)
  | environment (env : String)
  | pullRequest
  deriving DecidableEq, Repr

/-- 一条 OIDC token 的可见 claims。`sub` 是互斥编码，不要求 ref 与 environment 同时出现。 -/
structure Claims where
  iss : String
  aud : String
  repo : String
  sub : Sub
  deriving DecidableEq, Repr

/-- 自定义字符列前缀判断：String.startsWith 在归约时卡在 memcmp 原语上，`decide` 无法
    归约；这里用 List Char 逐字符比较，保证反例定理能被内核判定（红队实验结论）。 -/
def prefixList : List Char → List Char → Bool
  | [], _ => true
  | _ :: _, [] => false
  | x :: xs, y :: ys => (x == y) && prefixList xs ys

/-- `prefixOf p s`：`p` 是否为 `s` 的前缀。 -/
def prefixOf (pfx s : String) : Bool := prefixList pfx.toList s.toList

/-- 策略的 sub 匹配模式。`anyJob` 对应审计里 `repo:ORG/REPO:*` 一类仓库通配；
    `refPrefix` 对应 `refs/heads/*` 一类 ref 前缀；`exact` 是收紧后按真实编码精确匹配。 -/
inductive SubMatch where
  | anyJob
  | refPrefix (pfx : String)
  | exact
  deriving DecidableEq, Repr

/-- 一条信任策略（云 STS AssumeRoleWithWebIdentity 的 Condition / GitHub 侧仓库限制的抽象）。
    `issuer = ""` 表示未校验 issuer，`audience = "*"` 表示 audience 通配：
    两者都是放宽分支，单独由反例定理 PO-07 / PO-08 覆盖。 -/
structure TrustPolicy where
  issuer : String
  audience : String
  repo : String
  subMatch : SubMatch
  allowPR : Bool
  allowedRef : String
  allowedEnv : String
  deriving DecidableEq, Repr

/-- 判定结果。 -/
inductive Decision where
  | allow
  | deny
  deriving DecidableEq, Repr

/-- sub 匹配：`anyJob` 接受仓库内任意 job（含 PR）；`refPrefix` 只接受 ref 以给定前缀
    开头的 branch job；`exact` 按真实编码分三种——PR 需 allowPR、environment job 需精确
    env、branch job 需精确 ref。 -/
def subOk (p : TrustPolicy) (s : Sub) : Bool :=
  match p.subMatch with
  | .anyJob => true
  | .refPrefix pfx =>
    match s with
    | .branch r => prefixOf pfx r
    | .environment _ => false
    | .pullRequest => false
  | .exact =>
    match s with
    | .branch r => decide (r = p.allowedRef)
    | .environment e => decide (e = p.allowedEnv)
    | .pullRequest => p.allowPR

/-- 门：issuer、audience、repo、sub 四项全部满足才放行。 -/
def gate (p : TrustPolicy) (c : Claims) : Bool :=
  decide (p.issuer = "" ∨ c.iss = p.issuer) &&
  decide (p.audience = "*" ∨ c.aud = p.audience) &&
  decide (c.repo = p.repo) &&
  subOk p c.sub

/-- 谓词化封装：`Bound p c` 表示 claims `c` 满足策略 `p`。 -/
def Bound (p : TrustPolicy) (c : Claims) : Prop := gate p c = true

instance boundDecidable (p : TrustPolicy) (c : Claims) : Decidable (Bound p c) :=
  inferInstanceAs (Decidable (gate p c = true))

/-- 换取判定：满足策略则放行，否则拒绝。 -/
def exchange (p : TrustPolicy) (c : Claims) : Decision :=
  if Bound p c then Decision.allow else Decision.deny

/-- GitHub Actions OIDC issuer（2026-12 官方文档值）。 -/
def githubIssuer : String := "https://token.actions.githubusercontent.com"

/-- 云侧 audience（示例：AWS STS 的 audience 为 sts.amazonaws.com）。 -/
def stsAudience : String := "sts.amazonaws.com"

/-- 审计发现的历史宽策略之一：仓库通配 `repo:ORG/REPO:*`，接受仓库内所有 job 与所有分支。 -/
def wideRepoWildcardPolicy : TrustPolicy :=
  { issuer := githubIssuer
    audience := stsAudience
    repo := "acme/app"
    subMatch := .anyJob
    allowPR := true
    allowedRef := ""
    allowedEnv := "" }

/-- 审计发现的历史宽策略之二：ref 前缀 `refs/heads/*`，接受所有分支但不容忍 PR/环境。 -/
def widePrefixPolicy : TrustPolicy :=
  { issuer := githubIssuer
    audience := stsAudience
    repo := "acme/app"
    subMatch := .refPrefix "refs/heads/"
    allowPR := false
    allowedRef := ""
    allowedEnv := "" }

/-- 收紧后的生产角色策略：只接受 main 分支 job 或 production environment job。 -/
def prodPolicy : TrustPolicy :=
  { issuer := githubIssuer
    audience := stsAudience
    repo := "acme/app"
    subMatch := .exact
    allowPR := false
    allowedRef := "refs/heads/main"
    allowedEnv := "production" }

/-- 反例用：audience 通配 `*`。 -/
def starAudiencePolicy : TrustPolicy :=
  { issuer := githubIssuer
    audience := "*"
    repo := "acme/app"
    subMatch := .exact
    allowPR := false
    allowedRef := "refs/heads/main"
    allowedEnv := "production" }

/-- 反例用：未校验 issuer（issuer 放宽为空串）。 -/
def uncheckedIssuerPolicy : TrustPolicy :=
  { issuer := ""
    audience := stsAudience
    repo := "acme/app"
    subMatch := .exact
    allowPR := false
    allowedRef := "refs/heads/main"
    allowedEnv := "production" }

/-- 真实形态的 main 分支 job：sub 只有 ref，没有 environment。 -/
def mainBranchClaims : Claims :=
  { iss := githubIssuer
    aud := stsAudience
    repo := "acme/app"
    sub := .branch "refs/heads/main" }

/-- 真实形态的 production environment job：sub 只有 environment，没有 ref。 -/
def envProductionClaims : Claims :=
  { iss := githubIssuer
    aud := stsAudience
    repo := "acme/app"
    sub := .environment "production" }

/-- fork PR 触发的 job：sub 是 `pull_request`，既无 ref 也无 environment。 -/
def forkPrClaims : Claims :=
  { iss := githubIssuer
    aud := stsAudience
    repo := "acme/app"
    sub := .pullRequest }

/-- 非 main 分支（feature）job：ref 不在生产策略允许列表内。 -/
def featureBranchClaims : Claims :=
  { iss := githubIssuer
    aud := stsAudience
    repo := "acme/app"
    sub := .branch "refs/heads/feature/x" }

/-- audience 不符的 claims（模拟其它云/工作负载的 token 被拿来换本角色）。 -/
def foreignAudienceClaims : Claims :=
  { iss := githubIssuer
    aud := "sts.amazonaws.com.other"
    repo := "acme/app"
    sub := .branch "refs/heads/main" }

/-- issuer 仿冒的 claims（模拟自建 OIDC provider 签发同 sub 的 token）。 -/
def foreignIssuerClaims : Claims :=
  { iss := "https://evil.example/oidc"
    aud := stsAudience
    repo := "acme/app"
    sub := .branch "refs/heads/main" }

/-! ## 凭证台账（吊销） -/

/-- 台账：已记录并吊销的 token 指纹列表（本地可撤销记录，T4/T8 假设见证书 §7）。 -/
structure Ledger where
  revoked : List String
  deriving DecidableEq, Repr

/-- `l.revoked? id`：该 token 是否已吊销。 -/
def Ledger.revoked? (l : Ledger) (id : String) : Bool := id ∈ l.revoked

/-- 空台账。 -/
def Ledger.empty : Ledger :=
  { revoked := [] }

/-- 签发：已吊销的 token 不再签发。 -/
def Ledger.issue (l : Ledger) (id : String) : Option String :=
  if l.revoked? id then none else some id

/-- 换发（redeem）：已吊销的 token 不再换发。 -/
def Ledger.redeem (l : Ledger) (id : String) : Option String :=
  if l.revoked? id then none else some id

/-- 吊销。 -/
def Ledger.revoke (l : Ledger) (id : String) : Ledger :=
  { revoked := id :: l.revoked }

/-- 离线路径：不查台账直接放行（PO-18 反例，用于说明“台账不是不可绕过的全局开关”）。 -/
def Ledger.redeemOffline (_l : Ledger) (id : String) : Option String := some id

/-! ## 跨域换取（云侧资源白名单） -/

/-- 短期云凭证：绑定的资源与过期时间。 -/
structure CloudToken where
  resource : String
  exp : Nat
  deriving DecidableEq, Repr

/-- 换取：只有请求资源与白名单一致才给出凭证（PO-19 无非白名单）。 -/
def CloudToken.exchangeTo (t : CloudToken) (resource : String) : Option CloudToken :=
  if t.resource = resource then some t else none

/-- 凭证有效期判定：`now < exp` 才算未过期。 -/
def CloudToken.validAt (t : CloudToken) (now : Nat) : Prop := now < t.exp

/-- 生产部署凭证：只能用于 `role/prod-deploy`，过期时间固定。 -/
def deployToken : CloudToken :=
  { resource := "role/prod-deploy", exp := 1000 }

end Oidc