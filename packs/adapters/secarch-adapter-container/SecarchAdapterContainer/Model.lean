import SecarchIsolation.Interface
import SecarchCapability.Interface

/-!
# SecarchAdapterContainer.Model — 容器运行时适配模型（OCI / runc / Linux）

本文件把「容器运行时」这一标准组件定位到 `SecarchIsolation` 与 `SecarchCapability`
两条定理包的接口上：**State / Event 只定义一次**，隔离机制与能力机制是同一套
状态迁移上的两组投影（`isoMechanism` / `capMechanism`），因此两侧定理在同一
执行轨迹上取实例，而不是两个互不相干的玩具模型。

## 公开标准定位（只建模型，不写真实部署）

| 模型元素 | 公开规范 / 配置键 |
| --- | --- |
| `Container` | OCI Runtime Spec `config.json` 的 `process` / `linux.namespaces` / `linux.resources`；Kubernetes `securityContext.*`（`privileged`、`capabilities.drop`、`readOnlyRootFilesystem`、`seccompProfile.type`、`runAsNonRoot`、`hostUsers`） |
| `Process` | OCI `process.user.uid`、`linux.namespaces` 的 pid 命名空间投影 |
| `Mount` | OCI `mounts[]`（`source` / `destination` / `options` / `type`）与 `rootfsPropagation`；Kubernetes `volumeMounts` / `hostPath` |
| `Network` | OCI `linux.namespaces` 的 network 命名空间；Kubernetes `hostNetwork` 与 NetworkPolicy 共享面 |
| capability 集 | Linux capabilities（`capabilities.add` / `capabilities.drop`、OCI `linux.capabilities`），抽象为 `SecarchCapability.Capability` 的 read / write / admin over resource |

## 模型边界

* 只建模「配置 + 运行时事件」层面的访问控制语义：本文件不解析真实 OCI bundle、
  不读 `/proc`、不执行 `runc`；真实部署的检查命令见 `Compat.lean` / `README.md`。
* 不建模 runc/containerd 的实现漏洞、mount 解析、seccomp BPF 指令语义、cgroup
  控制器细节、内核漏洞与并发竞态（见 `README.md`「已知限制」）。
* `MechanismCorrect`（机制契约）是未证的 transfer premise，由前提账本
  `A-MECH-isolation` / `A-MECH-capability` 登记；本文件只定义机制投影与迁移关系，
  不声称它们自动满足契约。

## 两个共享面的建模约定

* 资源（`Resource`）抽象为容器可访问的对象：租户 A 的私有卷 1/3、租户 B 的私有卷 2、
  跨租户只读共享面 4（如共享 ConfigMap）。
* 主体（`SecarchIsolation.Principal`）抽象为容器工作负载：1 属租户 A，2 属租户 B；
  其余 id 视作宿主机/未知主体（租户 0，无域）。
* capability 侧主体直接用 `Nat`（容器 id），与 `SecarchCapability.Principal := Nat` 对齐。
-/

namespace SecarchAdapterContainer

abbrev Cap := SecarchCapability.Capability

/-! ## 1. 租户、资源与授权策略（隔离侧语义投影） -/

/-- 租户 A 的编号。 -/
def tenantA : SecarchIsolation.Tenant := 10

/-- 租户 B 的编号。 -/
def tenantB : SecarchIsolation.Tenant := 20

/-- 主体到租户的静态映射（`principalTenant` 的适配器取值）。 -/
def tenantOfPrincipal (p : SecarchIsolation.Principal) : SecarchIsolation.Tenant :=
  match p.id with
  | 1 => tenantA
  | 2 => tenantB
  | _ => 0

/-- 资源到归属租户的静态映射（`resourceTenant` 的适配器取值）。 -/
def ownerOfResource (r : SecarchIsolation.Resource) : SecarchIsolation.Tenant :=
  match r.id with
  | 1 => tenantA
  | 2 => tenantB
  | 3 => tenantA
  | 4 => 0
  | _ => 0

/-- 资源是否为跨租户共享面：只有资源 4（共享 ConfigMap，只读）。 -/
def resourceShared (r : SecarchIsolation.Resource) : Bool := decide (r.id = 4)

/-- 共享面读放行：资源 4 对租户 A / B 的工作负载只读共享。 -/
def shareAllowed (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource) : Bool :=
  decide (r.id = 4 ∧ (p.id = 1 ∨ p.id = 2))

/-- 主体可寻址的资源域（`domain` 的适配器取值）。 -/
def principalDomain (p : SecarchIsolation.Principal) : List SecarchIsolation.Resource :=
  match p.id with
  | 1 => [{ id := 1 }, { id := 3 }, { id := 4 }]
  | 2 => [{ id := 2 }, { id := 4 }]
  | _ => []

/-- 资源是否落在主体的域内（实现辅助，`principalDomain` 的成员判定）。 -/
def resourceInDomain (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource) : Bool :=
  (principalDomain p).any (fun d => d.id == r.id)

/-- 读策略：同租户可读，或共享面且共享放行；两者都要求资源在域内。 -/
def readAllowed (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource) : Bool :=
  ((tenantOfPrincipal p == ownerOfResource r) || (resourceShared r && shareAllowed p r)) &&
    resourceInDomain p r

/-- 写策略：只能写同租户、非共享、且在域内的资源。 -/
def writeAllowed (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource) : Bool :=
  (tenantOfPrincipal p == ownerOfResource r) && !(resourceShared r) && resourceInDomain p r

/-! ## 2. 状态与事件（OCI / runc 语义要素） -/

/-- 容器：OCI `config.json` 的进程/命名空间配置 + Kubernetes `securityContext` 投影。 -/
structure Container where
  /-- 容器 id（OCI `annotations` / containerd id 的抽象）。 -/
  id : Nat
  /-- 容器所属租户（命名空间/项目归属）。 -/
  tenant : Nat
  /-- `securityContext.privileged`。 -/
  privileged : Bool
  /-- `securityContext.capabilities.drop` 含 `ALL`。 -/
  capDropAll : Bool
  /-- `securityContext.readOnlyRootFilesystem`。 -/
  readOnlyRootfs : Bool
  /-- `securityContext.seccompProfile.type = RuntimeDefault`。 -/
  runtimeDefaultSeccomp : Bool
  /-- user namespace 映射开启（Kubernetes `hostUsers: false`）。 -/
  userns : Bool
  deriving Repr, DecidableEq

/-- 进程：OCI `process.user.uid` 与 pid 命名空间投影。 -/
structure Process where
  /-- 容器内 pid。 -/
  pid : Nat
  /-- 所属容器 id。 -/
  container : Nat
  /-- `process.user.uid`（非 root 基线为 1000）。 -/
  uid : Nat
  deriving Repr, DecidableEq

/-- 挂载：OCI `mounts[]` 与 `rootfsPropagation` / readonly 选项投影。 -/
structure Mount where
  /-- 挂载 id。 -/
  id : Nat
  /-- 所属容器 id。 -/
  container : Nat
  /-- 是否宿主机路径挂载（Kubernetes `hostPath`，逃逸面）。 -/
  hostPath : Bool
  /-- 是否只读挂载。 -/
  readOnly : Bool
  /-- 挂载资源的归属租户（`ownerOf`）。 -/
  tenant : Nat
  deriving Repr, DecidableEq

/-- 网络：network 命名空间与共享面投影。 -/
structure Network where
  /-- 网络 id。 -/
  id : Nat
  /-- 所属容器 id。 -/
  container : Nat
  /-- 是否 `hostNetwork: true`（共享宿主机网络命名空间）。 -/
  hostNetwork : Bool
  /-- 是否与其他租户共享网络命名空间。 -/
  shared : Bool
  /-- 网络归属租户。 -/
  tenant : Nat
  deriving Repr, DecidableEq

/-- 适配器状态：容器/进程/挂载/网络 + 隔离侧访问矩阵 + capability 侧能力集。 -/
structure State where
  /-- 运行中的容器。 -/
  containers : List Container
  /-- 运行中的进程。 -/
  processes : List Process
  /-- 挂载表。 -/
  mounts : List Mount
  /-- 网络表。 -/
  networks : List Network
  /-- 隔离侧读授权矩阵（`SecarchIsolation.Matrix`）。 -/
  readA : SecarchIsolation.Matrix
  /-- 隔离侧写授权矩阵。 -/
  writeA : SecarchIsolation.Matrix
  /-- capability 侧显式能力集（`SecarchCapability.Mechanism.caps`）。 -/
  caps : Nat → List Cap
  /-- capability 侧 honored 视图（显式能力 + 环境能力）。 -/
  honored : Nat → List Cap
  /-- capability 侧派生审计日志（ghost 视图）。 -/
  derivedLog : List (Cap × Cap)

/-- 适配器事件：命名空间访问、capability 授予/使用/派生、容器生命周期。 -/
inductive Event where
  /-- 读事件（`readTarget`）。 -/
  | read (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource)
  /-- 写事件（`writeTarget`）。 -/
  | write (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource)
  /-- 读授权事件（`grantReadTarget`）。 -/
  | grantRead (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource)
  /-- 写授权事件（`grantWriteTarget`）。 -/
  | grantWrite (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource)
  /-- 撤销事件（`revokeTarget`）。 -/
  | revoke (p : SecarchIsolation.Principal) (r : SecarchIsolation.Resource)
  /-- capability 使用事件（`EventKind.use`）。 -/
  | useCap (p : Nat) (caps : List Cap)
  /-- capability 授予事件（`EventKind.grant`）。 -/
  | grantCap (grantor to : Nat) (caps : List Cap)
  /-- capability 撤销事件（`EventKind.revoke`）。 -/
  | revokeCap (grantor to : Nat) (caps : List Cap)
  /-- capability 派生事件（`EventKind.derive`）。 -/
  | deriveCap (p : Nat) (child parent : Cap)
  /-- 启动容器（生命周期，不改变访问矩阵）。 -/
  | startContainer (id tenant : Nat)
  /-- 停止容器（生命周期，不改变访问矩阵）。 -/
  | stopContainer (id : Nat)
  /-- 挂载卷（生命周期，不改变访问矩阵）。 -/
  | mountVolume (container : Nat) (mount : Mount)
  /-- 接入网络（生命周期，不改变访问矩阵）。 -/
  | attachNetwork (container : Nat) (network : Network)

/-! ## 3. 机制投影（`SecarchIsolation.Mechanism` 的字段来源） -/

/-- 事件主体（隔离侧 `actor` 投影）。 -/
def eventActor : Event → SecarchIsolation.Principal
  | .read p _ => p
  | .write p _ => p
  | .grantRead p _ => p
  | .grantWrite p _ => p
  | .revoke p _ => p
  | _ => ⟨0⟩

/-- 读事件目标（`readTarget`）。 -/
def readTarget : Event → Option SecarchIsolation.Resource
  | .read _ r => some r
  | _ => none

/-- 写事件目标（`writeTarget`）。 -/
def writeTarget : Event → Option SecarchIsolation.Resource
  | .write _ r => some r
  | _ => none

/-- 读授权事件目标（`grantReadTarget`）。 -/
def grantReadTarget : Event → Option SecarchIsolation.Resource
  | .grantRead _ r => some r
  | _ => none

/-- 写授权事件目标（`grantWriteTarget`）。 -/
def grantWriteTarget : Event → Option SecarchIsolation.Resource
  | .grantWrite _ r => some r
  | _ => none

/-- 撤销事件目标（`revokeTarget`）。 -/
def revokeTarget : Event → Option SecarchIsolation.Resource
  | .revoke _ r => some r
  | _ => none

/-! ## 4. 机制投影（`SecarchCapability.Mechanism` 的字段来源） -/

/-- 事件分类（`kind`）：只有 capability 事件进入 use/grant/revoke/derive 分支。 -/
def eventKind : Event → SecarchCapability.EventKind
  | .useCap _ _ => .use
  | .grantCap _ _ _ => .grant
  | .revokeCap _ _ _ => .revoke
  | .deriveCap _ _ _ => .derive
  | _ => .other

/-- capability 侧事件主体（`actor`）。 -/
def capActor : Event → Nat
  | .useCap p _ => p
  | .grantCap g _ _ => g
  | .revokeCap g _ _ => g
  | .deriveCap p _ _ => p
  | _ => 0

/-- capability 侧事件目标（`target`）。 -/
def capTarget : Event → Nat
  | .useCap p _ => p
  | .grantCap _ t _ => t
  | .revokeCap _ t _ => t
  | .deriveCap p _ _ => p
  | _ => 0

/-- 事件使用的能力（`usedCaps`）。 -/
def eventUsedCaps : Event → List Cap
  | .useCap _ caps => caps
  | _ => []

/-- 事件授予/回收的能力（`grantedCaps`）。 -/
def eventGrantedCaps : Event → List Cap
  | .grantCap _ _ caps => caps
  | .revokeCap _ _ caps => caps
  | _ => []

/-- 事件派生对（`derivedPair`）。 -/
def eventDerivedPair : Event → Option (Cap × Cap)
  | .deriveCap _ child parent => some (child, parent)
  | _ => none

/-! ## 5. 初始状态与迁移关系 -/

/-- 全假访问矩阵。 -/
def emptyMatrix : SecarchIsolation.Matrix := fun _ _ => false

/-- 严格基线初始能力集：`capabilities.drop = ["ALL"]` 且无 add，显式能力为空。 -/
def strictInitialCaps : Nat → List Cap := fun _ => []

/-- 严格基线允许被授予的能力全域：只允许资源 1 上的 read/write/admin（有界域）。 -/
def defaultCapUniverse : List Cap :=
  [SecarchCapability.Capability.read 1,
   SecarchCapability.Capability.write 1,
   SecarchCapability.Capability.admin 1]

/-- 严格基线的允许能力域成员判定：`grantUniverse` 恰好是资源 1 的三种能力。 -/
theorem mem_defaultCapUniverse {c : Cap} :
    c ∈ defaultCapUniverse ↔ c.resource = 1 := by
  cases c <;> simp [defaultCapUniverse, SecarchCapability.Capability.resource]

/-- 严格基线的初始谓词：无任何访问授权、显式能力为空、无派生记录。 -/
def initState (s : State) : Prop :=
  s.readA = emptyMatrix ∧ s.writeA = emptyMatrix ∧
    s.caps = strictInitialCaps ∧ s.derivedLog = []

/-- 能力列表是否包含某能力（实现辅助，用 `decide` 避开 `BEq` 依赖）。 -/
def capMem (c : Cap) (cs : List Cap) : Bool := cs.any (fun d => decide (d = c))

/-- 能力列表子集判定（实现辅助）。 -/
def capSubset (xs ys : List Cap) : Bool := xs.all (fun c => capMem c ys)

/-- 读授权后的状态。 -/
def stateGrantRead (s : State) (p : SecarchIsolation.Principal)
    (r : SecarchIsolation.Resource) : State :=
  { s with readA := SecarchIsolation.grantEntry s.readA p r }

/-- 写授权后的状态。 -/
def stateGrantWrite (s : State) (p : SecarchIsolation.Principal)
    (r : SecarchIsolation.Resource) : State :=
  { s with writeA := SecarchIsolation.grantEntry s.writeA p r }

/-- 撤销授权后的状态（读、写矩阵同时撤销）。 -/
def stateRevoke (s : State) (p : SecarchIsolation.Principal)
    (r : SecarchIsolation.Resource) : State :=
  { s with readA := SecarchIsolation.revokeEntry s.readA p r,
           writeA := SecarchIsolation.revokeEntry s.writeA p r }

/-- 追加能力后的状态（caps 与 honored 同步更新）。 -/
def stateAddCaps (s : State) (target : Nat) (caps : List Cap) : State :=
  { s with caps := fun p => if p = target then s.caps target ++ caps else s.caps p,
           honored := fun p => if p = target then s.honored target ++ caps else s.honored p }

/-- 回收能力后的状态（caps 与 honored 同步过滤）。 -/
def stateRemoveCaps (s : State) (target : Nat) (caps : List Cap) : State :=
  { s with caps := fun p => if p = target then (s.caps target).filter (fun c => !(capMem c caps))
                      else s.caps p,
           honored := fun p => if p = target then (s.honored target).filter (fun c => !(capMem c caps))
                      else s.honored p }

/-- 派生能力后的状态：主体获得子能力，审计日志追加（子能力, 父能力）。 -/
def stateDerive (s : State) (p : Nat) (child parent : Cap) : State :=
  { s with caps := fun q => if q = p then child :: s.caps p else s.caps q,
           honored := fun q => if q = p then child :: s.honored p else s.honored q,
           derivedLog := (child, parent) :: s.derivedLog }

/-- 启动容器：加入容器表与一个非 root 进程（uid 1000）。 -/
def stateStartContainer (s : State) (id tenant : Nat) : State :=
  { s with
    containers :=
      { id := id, tenant := tenant, privileged := false, capDropAll := true
        readOnlyRootfs := true, runtimeDefaultSeccomp := true, userns := true } :: s.containers
    processes := { pid := id, container := id, uid := 1000 } :: s.processes }

/-- 停止容器：从容器表与进程表移除该容器。 -/
def stateStopContainer (s : State) (id : Nat) : State :=
  { s with
    containers := s.containers.filter (fun c => c.id != id)
    processes := s.processes.filter (fun pr => pr.container != id) }

/-- 挂载卷：只改变挂载表。 -/
def stateMountVolume (s : State) (mount : Mount) : State :=
  { s with mounts := mount :: s.mounts }

/-- 接入网络：只改变网络表。 -/
def stateAttachNetwork (s : State) (network : Network) : State :=
  { s with networks := network :: s.networks }

/-- 迁移关系：`exec` 给出的事件解释。 -/
def exec : State → Event → Option State
  | s, .read p r => if s.readA p r then some s else none
  | s, .write p r => if s.writeA p r then some s else none
  | s, .grantRead p r => if readAllowed p r then some (stateGrantRead s p r) else none
  | s, .grantWrite p r => if writeAllowed p r then some (stateGrantWrite s p r) else none
  | s, .revoke p r => some (stateRevoke s p r)
  | s, .useCap p caps => if capSubset caps (s.honored p) then some s else none
  | s, .grantCap _ to caps =>
      if capSubset caps defaultCapUniverse then some (stateAddCaps s to caps) else none
  | s, .revokeCap _ to caps => some (stateRemoveCaps s to caps)
  | s, .deriveCap p child parent =>
      if decide (child.resource = parent.resource ∧ child.strength ≤ parent.strength) &&
          capMem parent (s.caps p) then
        some (stateDerive s p child parent)
      else none
  | s, .startContainer id tenant => some (stateStartContainer s id tenant)
  | s, .stopContainer id => some (stateStopContainer s id)
  | s, .mountVolume container mount =>
      if s.containers.any (fun c => c.id == container) then some (stateMountVolume s mount)
      else none
  | s, .attachNetwork container network =>
      if s.containers.any (fun c => c.id == container) then some (stateAttachNetwork s network)
      else none

/-- 单步迁移：`exec` 成功即迁移成立。 -/
def step (s : State) (e : Event) (s' : State) : Prop := exec s e = some s'

/-! ## 6. 两个机制投影（同一 State / Event） -/

/-- 隔离机制：同一 `State` / `Event` 上的 `SecarchIsolation.Mechanism` 实例。 -/
def isoMechanism : SecarchIsolation.Mechanism where
  State := State
  Event := Event
  init := initState
  step := step
  actor := eventActor
  readTarget := readTarget
  writeTarget := writeTarget
  grantReadTarget := grantReadTarget
  grantWriteTarget := grantWriteTarget
  revokeTarget := revokeTarget
  readAccess := fun s => s.readA
  writeAccess := fun s => s.writeA
  principalTenant := tenantOfPrincipal
  resourceTenant := ownerOfResource
  domain := principalDomain
  policy := readAllowed
  writePolicy := writeAllowed

/-- 能力机制：同一 `State` / `Event` 上的 `SecarchCapability.Mechanism` 实例。 -/
def capMechanism : SecarchCapability.Mechanism where
  State := State
  Event := Event
  init := initState
  step := step
  caps := fun s => s.caps
  honored := fun s => s.honored
  actor := capActor
  target := capTarget
  kind := eventKind
  usedCaps := eventUsedCaps
  grantedCaps := eventGrantedCaps
  derivedPair := eventDerivedPair
  derivedLog := fun s => s.derivedLog
  derivation := SecarchCapability.NoStronger

/-! ## 7. 初态见证 -/

/-- 空状态：无容器，矩阵全假，无能力，无派生记录。 -/
def emptyState : State where
  containers := []
  processes := []
  mounts := []
  networks := []
  readA := emptyMatrix
  writeA := emptyMatrix
  caps := strictInitialCaps
  honored := strictInitialCaps
  derivedLog := []

/-- 含一个严格基线容器的初态（矩阵仍全假，初态只约束授权与能力，不约束清单）。 -/
def initializedState : State where
  containers :=
    [{ id := 1, tenant := tenantA, privileged := false, capDropAll := true
       readOnlyRootfs := true, runtimeDefaultSeccomp := true, userns := true }]
  processes := [{ pid := 1, container := 1, uid := 1000 }]
  mounts := [{ id := 1, container := 1, hostPath := false, readOnly := true, tenant := tenantA }]
  networks := [{ id := 1, container := 1, hostNetwork := false, shared := false, tenant := tenantA }]
  readA := emptyMatrix
  writeA := emptyMatrix
  caps := strictInitialCaps
  honored := strictInitialCaps
  derivedLog := []

/-- 空状态满足初始谓词。 -/
theorem emptyState_init : initState emptyState := ⟨rfl, rfl, rfl, rfl⟩

/-- 含一个严格基线容器的初态满足初始谓词（初态不是「只能全空」）。 -/
theorem initializedState_init : initState initializedState := ⟨rfl, rfl, rfl, rfl⟩

end SecarchAdapterContainer