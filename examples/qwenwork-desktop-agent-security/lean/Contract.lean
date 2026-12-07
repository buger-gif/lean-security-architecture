/-
  QwenWork desktop agent: an L2, code-derived model of permission modes,
  enterprise policy stripping, hook/review fail-open behaviour, and the QXC
  sandbox shape.

  This is not refined against the implementation.  It deliberately abstracts
  command parsing, OS sandbox semantics, the review model, MCP tools, GUI
  automation, and network inspection.  The source observations are from the
  public QwenWork 2.4.4 desktop distribution.

  Sources (public bundle, 2.4.4 build 26120201):
    out/main/main.js  SECURITY_POLICY_MODE_DOCUMENTS
    out/main/main.js  buildQwencodeSettingsDocument
    out/main/main.js  resolveFlagPolicy / autoReview defaults
    out/main/main.js  compileQxcPolicy
-/

namespace QW

/-- The three editions exposed by the public product. -/
inductive Edition where
  | personal
  | standard
  | ultimate
  deriving DecidableEq, Repr

/-- Permission modes.  `request` asks on every action, `auto` runs the
    policy rules, and `full` turns the command-policy layer off. -/
inductive Mode where
  | request
  | auto
  | full
  deriving DecidableEq, Repr

inductive Decision where
  | allow
  | prompt
  | deny
  deriving DecidableEq, Repr

/-- An abstract action.  `exfil` means "carries readable secret bytes to a
    network destination"; `secretRead` means "reads a secret-bearing path". -/
structure Cmd where
  name : String
  exfil : Bool
  secretRead : Bool
  network : Bool
  deriving DecidableEq, Repr

/-- Policy as the client composes it.  The built-in Starlark policy is reduced
    to two predicates, `dangerous` and `elevated`.  Enterprise custom rules are
    represented by `customDeny`, and only the ultimate edition can make them
    effective: the standard schema strips them. -/
structure Policy where
  edition : Edition
  mode : Mode
  sandbox : Bool
  networkOpen : Bool
  customDeny : Cmd → Bool
  dangerous : Cmd → Bool
  elevated : Cmd → Bool

/-- The main-process decision.  In `request` mode every action asks.  In
    `full` mode the command-policy layer allows.  In `auto` mode only the two
    built-in predicates prompt; an ultimate-edition custom deny may then deny.
    Note the ordering: custom deny is consulted only after the built-ins. -/
def decide (p : Policy) (c : Cmd) : Decision :=
  match p.mode with
  | .request => .prompt
  | .full => .allow
  | .auto =>
      if p.dangerous c || p.elevated c then
        .prompt
      else if p.edition = .ultimate && p.customDeny c then
        .deny
      else
        .allow

/-- A synthetic, non-dangerous, non-elevated command used as a test fixture for
    the egress path.  No real host or credential is embedded; the model only
    consumes the booleans. -/
def curlSecret : Cmd :=
  { name := "synthetic-egress-command (placeholder)"
    exfil := true
    secretRead := true
    network := true }

/-- Personal/standard auto mode when the user enables it.  The shipped default
    is `request`; this policy models the opt-in auto path: sandbox on, network
    open, no custom deny. -/
def autoPersonal : Policy :=
  { edition := .personal
    mode := .auto
    sandbox := true
    networkOpen := true
    customDeny := fun _ => false
    dangerous := fun c => c.name = "rm"
    elevated := fun _ => false }

/-- Ultimate auto mode with a custom rule that denies exfiltration. -/
def autoUltimate : Policy :=
  { edition := .ultimate
    mode := .auto
    sandbox := true
    networkOpen := true
    customDeny := fun c => c.exfil
    dangerous := fun c => c.name = "rm"
    elevated := fun _ => false }

/-- Full access: the command-policy document is empty. -/
def fullPolicy : Policy :=
  { edition := .personal
    mode := .full
    sandbox := false
    networkOpen := true
    customDeny := fun _ => false
    dangerous := fun _ => false
    elevated := fun _ => false }

/-- Enterprise `PreToolUse` HTTP hooks: non-2xx, timeout, and connection
    failure are treated as "continue" by the client. -/
inductive HookResult where
  | allow
  | deny
  | error
  deriving DecidableEq, Repr

def hookDecision : HookResult → Decision
  | .allow => .allow
  | .deny => .deny
  | .error => .allow

/-- Auto-review defaults: `timeoutPolicy = "allow"` and
    `failurePolicy = "allow_turn"`. -/
inductive ReviewResult where
  | approve
  | reject
  | timeout
  | failure
  deriving DecidableEq, Repr

def reviewDecision : ReviewResult → Decision
  | .approve => .allow
  | .reject => .deny
  | .timeout => .allow
  | .failure => .allow

/-- The macOS QXC Seatbelt shape in auto mode: writes outside the workspace
    are confined, the workspace and system/PATH roots are readable, and
    outbound network is open unless a proxy is configured.  `readsWorkspace`
    is deliberately narrower than "reads all": home dotfiles outside the
    workspace are not claimed readable. -/
structure Sandbox where
  writesOutsideWorkspace : Bool
  readsWorkspace : Bool
  networkOpen : Bool

def qxc : Sandbox :=
  { writesOutsideWorkspace := false
    readsWorkspace := true
    networkOpen := true }

end QW