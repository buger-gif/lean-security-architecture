/* 示例数据：改编自公开案例 examples/workbuddy-edition-security。
   模板使用者请整体替换本文件；不要保留公开示例中的组织名与实现细节。 */
window.REPORT = {
  "case": {
    "id": "WB-DEMO",
    "slug": "workbuddy-edition-security",
    "title": "WorkBuddy 普通版/企业版 Agent 安全",
    "short": "WorkBuddy",
    "subtitle": "受管设备上的 Agent 运行基座是否成立",
    "status": "review",
    "owner": "security-architecture",
    "date": "2026-12-06",
    "grade": "A",
    "claim": "conditional",
    "decision": "go-with-controls",
    "oneLiner": "保护凭据、宿主文件与外发数据；仅在企业版 + 受管设备 + 出口网关 + 审计管道的条件下，才可作为企业 Agent 运行基座。普通版只适用于个人/低敏感场景。",
    "banned": "示例数据：不得写成已验证 / S 级；未做部署实测，覆盖 13/19，6 条未覆盖。"
  },
  "six": [
    {
      "q": "挡住什么",
      "a": "内核沙箱挡宿主写/删；规则与审批挡凭据读取；运行时检测挡命中动作；未登录 fail-closed；网络强制时挡直连外发。"
    },
    {
      "q": "挡不住什么",
      "a": "改环境变量剥离托管、检测断网 fail-open、审计投递丢失、注入语义绕过分类、SSO 跨租户、备份恢复；这 6 条未建模。"
    },
    {
      "q": "信任根",
      "a": "企业版押托管配置 + 云端判定 + 中央审计；普通版押内核沙箱 + 本地规则。企业版增量共享“受管配置可信”这一假设。"
    },
    {
      "q": "最大风险点",
      "a": "客户端完整性：受管设备上改写环境变量即可剥离托管配置，策略锁与检测同时失效。"
    },
    {
      "q": "挡不住怎么办",
      "a": "出口网关强制代理、EDR、VM/云电脑执行点、审计对账与 break-glass 演练；本地审计只作线索。"
    },
    {
      "q": "能不能上",
      "a": "有条件采用：仅受管设备 + 企业版 + 出口网关 + 审计管道；普通版限个人/低敏感。"
    },
    {
      "q": "什么会推翻",
      "a": "受管设备无法禁止改写环境变量或替换包；检测长期 fail-open 且无网关兜底；审计丢失率超线。"
    }
  ],
  "issues": [
    {
      "id": "S1",
      "title": "客户端完整性未闭合：环境变量可剥离托管配置",
      "mechanism": "受管设备上客户端读取托管配置环境变量；改写后托管字段被剥离，策略锁、检测与中央审计同时失效。",
      "consequence": "企业版退化为普通版强度；策略锁与检测两道门同时失效。",
      "level": "阻塞",
      "tone": "block"
    },
    {
      "id": "S2",
      "title": "检测 fail-open：断网或服务异常时放行命中动作",
      "mechanism": "运行时检测不可达时 failureMode=open 直接放行；窗口内只剩沙箱、审批与网络门。",
      "consequence": "断网窗口内凭据读取/外发可执行，检测形同虚设。",
      "level": "阻塞",
      "tone": "block"
    },
    {
      "id": "S3",
      "title": "中央审计 best-effort：投递失败即无记录",
      "mechanism": "审计队列有界、重试次数有限，部分 4xx 直接丢弃；本地链可清空。",
      "consequence": "服务端无记录，归因与追责出现缺口。",
      "level": "阻塞",
      "tone": "block"
    },
    {
      "id": "S4",
      "title": "FullAccess 退化规则 deny，凭据读取不再被拦",
      "mechanism": "FullAccess 自动批准并退化规则 deny；沙箱仍挡宿主写，但凭据读取不属于宿主写。",
      "consequence": "凭据读取仅剩审批门，普通版用户可自行切模式。",
      "level": "高",
      "tone": "high"
    },
    {
      "id": "S5",
      "title": "网络 strict=false 时直连外发，代理只是建议",
      "mechanism": "本地 HTTP 代理未被内核强制；进程可忽略代理环境变量直连，strict=false 时无 inet deny。",
      "consequence": "数据绕过代理外发，出口网关看不到。",
      "level": "高",
      "tone": "high"
    },
    {
      "id": "S6",
      "title": "本地审计可被清空/重算，不能作为归因依据",
      "mechanism": "本地哈希链与清空接口不受托管限制；本机用户可重算或清空。",
      "consequence": "未上报记录丢失，事后无法还原。",
      "level": "高",
      "tone": "high"
    },
    {
      "id": "S7",
      "title": "敏感检测 fail-open，DLP 可能漏判",
      "mechanism": "敏感数据五通道检测器实现与规则未形式化；检测失败按未命中处理。",
      "consequence": "敏感数据被误判为安全，企业侧 DLP 失效。",
      "level": "高",
      "tone": "high"
    },
    {
      "id": "S8",
      "title": "SSO/租户边界未建模，跨租户混淆不可排除",
      "mechanism": "租户边界由 IdP 与服务端策略决定，客户端模型只到 enterpriseId 字段。",
      "consequence": "跨租户审计或数据可见性无法在模型内排除。",
      "level": "中",
      "tone": "mid"
    },
    {
      "id": "S9",
      "title": "备份/恢复路径未建模，删除保护可被绕过",
      "mechanism": "文件备份与恢复通道不在沙箱/审批模型内。",
      "consequence": "删除保护可通过恢复路径绕过。",
      "level": "中",
      "tone": "mid"
    }
  ],
  "plan": [
    {
      "id": "C1",
      "what": "托管策略锁",
      "where": "企业版客户端 + 服务端策略",
      "note": "托管配置覆盖本地安全中心写入；本地关闭沙箱/改规则的写入被拒。"
    },
    {
      "id": "C2",
      "what": "三场景运行时检测",
      "where": "prompt / toolCall / toolResult",
      "note": "按风险类别矩阵 deny 或 requireApproval；检测不可用时必须告警。"
    },
    {
      "id": "C3",
      "what": "未登录 fail-closed",
      "where": "运行时检测入口",
      "note": "无有效 token 时 prompt 与工具调用直接拒绝。"
    },
    {
      "id": "C4",
      "what": "审批默认拒绝",
      "where": "审批门",
      "note": "仅矩阵显式允许的动作可自动执行；审批绑定动作与参数。"
    },
    {
      "id": "C5",
      "what": "内核沙箱 + 规则 deny",
      "where": "SBPL / 规则引擎",
      "note": "宿主写、删除、凭据路径默认拒绝；ask 编译成内核 deny。"
    },
    {
      "id": "C6",
      "what": "禁用或限制 FullAccess",
      "where": "策略层",
      "note": "企业策略禁止 FullAccess；普通版只在个人/低敏感场景允许。"
    },
    {
      "id": "C7",
      "what": "网络 strict + 出口网关",
      "where": "网络策略 / 企业网关",
      "note": "strict 时 deny 未批准网络；出口必须由网关强制，不能只靠客户端代理。"
    },
    {
      "id": "C8",
      "what": "中央审计 + 对账",
      "where": "审计管道",
      "note": "OTLP 投递、队列与重试有界；客户端触发数与服务端落库数对账。"
    },
    {
      "id": "C9",
      "what": "本地审计哈希链",
      "where": "客户端审计",
      "note": "只作线索，不作为归因依据；清空事件单独上报。"
    },
    {
      "id": "C10",
      "what": "受管设备 MDM 基线",
      "where": "端点管理",
      "note": "禁止改写环境变量、替换 app 包；定期抽样验证。"
    },
    {
      "id": "C11",
      "what": "SSO/租户边界",
      "where": "IdP + 服务端策略",
      "note": "enterpriseId 与租户绑定；跨租户访问由 IdP 审计。"
    },
    {
      "id": "C12",
      "what": "未覆盖向量的补偿",
      "where": "EDR / VM / 演练",
      "note": "敏感检测、AutoGrant、注入语义、数据网关、备份恢复逐条登记补偿。"
    }
  ],
  "files": [
    {
      "file": "policy/managed-policy.md",
      "change": "托管字段与本地写入拒绝",
      "size": "约 1 页",
      "risk": "低"
    },
    {
      "file": "runtime/detection-matrix.md",
      "change": "三场景 × 风险类别矩阵",
      "size": "约 1 页",
      "risk": "中"
    },
    {
      "file": "sandbox/kernel-profile.md",
      "change": "SBPL 规则与网络 strict",
      "size": "约 1 页",
      "risk": "中"
    },
    {
      "file": "audit/central-pipeline.md",
      "change": "投递、队列、重试、对账",
      "size": "约 1 页",
      "risk": "中"
    },
    {
      "file": "identity/tenant-boundary.md",
      "change": "SSO 与租户边界",
      "size": "约 1 页",
      "risk": "高"
    },
    {
      "file": "ops/mdm-baseline.md",
      "change": "环境变量与包完整性基线",
      "size": "约 1 页",
      "risk": "高"
    },
    {
      "file": "lean/Contract.lean",
      "change": "策略/动作/执行迹模型",
      "size": "约 140 行",
      "risk": "低"
    }
  ],
  "acceptance": [
    {
      "kind": "正例",
      "content": "沙箱开启时宿主写被拒；规则 deny 的凭据读取被拒。",
      "criterion": "模型定理 + 受管设备实机样本"
    },
    {
      "kind": "反例",
      "content": "改环境变量后托管字段被剥离；检测断网后命中动作放行。",
      "criterion": "可复现，且 MDM/网关能阻断"
    },
    {
      "kind": "差分",
      "content": "strict 开/关时同一外发动作的执行差异。",
      "criterion": "网关侧域名/SNI 日志"
    },
    {
      "kind": "属性",
      "content": "检测不可用时 fail-open 窗口有界，且网关兜底生效。",
      "criterion": "breaker/degraded 指标 + 网关阻断记录"
    },
    {
      "kind": "回归",
      "content": "15 条证明义务全部编译，公理仅 propext。",
      "criterion": "lake build + #print axioms"
    },
    {
      "kind": "观测",
      "content": "审计对账缺口可计算、可告警。",
      "criterion": "客户端触发数 vs 服务端落库数"
    }
  ],
  "preconditions": [
    {
      "kind": "P1 平台",
      "condition": "SBPL 由内核强制执行，profile 合成无遗漏",
      "status": "已实现 · 待部署验证",
      "target": "受管设备全量",
      "verify": "抽样执行链复核",
      "gap": "SBPL 语义遗漏",
      "action": "补 profile 一致性检查",
      "owner": "platform"
    },
    {
      "kind": "P2 产品",
      "condition": "托管配置经可信通道下发，本地写入被拒",
      "status": "待核",
      "target": "企业租户",
      "verify": "配置通道审计",
      "gap": "本地通道可被改写",
      "action": "服务端签名 + 覆盖测试",
      "owner": "product"
    },
    {
      "kind": "P3 云",
      "condition": "检测端点可达且租户持有效 token",
      "status": "待核",
      "target": "试点租户",
      "verify": "breaker/degraded 指标",
      "gap": "断网 fail-open",
      "action": "网关兜底 + 告警",
      "owner": "cloud"
    },
    {
      "kind": "P4 端点",
      "condition": "受管设备禁止改环境变量/替换包",
      "status": "未实现",
      "target": "试点设备",
      "verify": "MDM 基线抽样",
      "gap": "客户端完整性",
      "action": "上线前完成基线",
      "owner": "endpoint"
    },
    {
      "kind": "P5 网络",
      "condition": "出口由网关强制代理",
      "status": "未实现",
      "target": "试点网络",
      "verify": "网关侧覆盖日志",
      "gap": "直连外发",
      "action": "强制代理 + 阻断直连",
      "owner": "network"
    },
    {
      "kind": "P6 运营",
      "condition": "审计管道容量足够且端点可达",
      "status": "待核",
      "target": "企业租户",
      "verify": "端到端对账",
      "gap": "投递丢失",
      "action": "容量告警 + break-glass",
      "owner": "secops"
    }
  ],
  "components": [
    {
      "name": "Agent 编排",
      "duty": "解析用户/工具结果，发起动作",
      "trust": "输入不可信",
      "constraint": "不能直接执行副作用"
    },
    {
      "name": "策略层",
      "duty": "托管配置覆盖本地规则",
      "trust": "半可信",
      "constraint": "托管值优先"
    },
    {
      "name": "内核沙箱",
      "duty": "强制宿主写/删除边界",
      "trust": "内核强制",
      "constraint": "SBPL 是唯一硬边界"
    },
    {
      "name": "运行时检测",
      "duty": "三场景风险判定",
      "trust": "云端判定",
      "constraint": "fail-open 窗口需兜底"
    },
    {
      "name": "审批门",
      "duty": "对高风险动作要求人工批准",
      "trust": "人",
      "constraint": "默认拒绝"
    },
    {
      "name": "审计管道",
      "duty": "本地/中央审计",
      "trust": "best-effort",
      "constraint": "投递成功才算存在"
    },
    {
      "name": "出口网关/EDR",
      "duty": "补偿网络与端点",
      "trust": "企业侧",
      "constraint": "不替代客户端门"
    }
  ],
  "boundaries": [
    {
      "id": "B1",
      "content": "Agent 进程 ↔ 内核",
      "protect": "SBPL 是唯一内核强制点；应用层规则与审批可被本机用户改写。"
    },
    {
      "id": "B2",
      "content": "客户端 ↔ 云端",
      "protect": "托管配置、运行时判定、审计投递三条通道；客户端信任环境变量与缓存。"
    },
    {
      "id": "B3",
      "content": "客户端 ↔ 出口",
      "protect": "本地代理是建议性的；只有网关强制才是边界。"
    },
    {
      "id": "B4",
      "content": "本地审计 ↔ 中央审计",
      "protect": "本地链同用户可重算/清空；中央副本才是归因依据。"
    }
  ],
  "flows": [
    {
      "step": "F1",
      "from": "用户/注入内容",
      "to": "Agent 编排",
      "data": "自然语言 + 工具结果",
      "boundary": "B2",
      "protect": "输入标记为不可信"
    },
    {
      "step": "F2",
      "from": "Agent 编排",
      "to": "策略层",
      "data": "动作 + 参数",
      "boundary": "B2",
      "protect": "托管策略覆盖"
    },
    {
      "step": "F3",
      "from": "策略层",
      "to": "内核沙箱",
      "data": "规则判定",
      "boundary": "B1",
      "protect": "SBPL deny"
    },
    {
      "step": "F4",
      "from": "策略层",
      "to": "审批门",
      "data": "高风险动作",
      "boundary": "B1",
      "protect": "默认拒绝"
    },
    {
      "step": "F5",
      "from": "策略层",
      "to": "网络",
      "data": "目标地址",
      "boundary": "B3",
      "protect": "strict + 网关"
    },
    {
      "step": "F6",
      "from": "Agent 编排",
      "to": "运行时检测",
      "data": "prompt/toolCall/toolResult",
      "boundary": "B2",
      "protect": "矩阵判定"
    },
    {
      "step": "F7",
      "from": "运行时检测",
      "to": "云端判定",
      "data": "风险类别",
      "boundary": "B2",
      "protect": "fail-closed/告警"
    },
    {
      "step": "F8",
      "from": "执行/判定",
      "to": "审计管道",
      "data": "事件",
      "boundary": "B4",
      "protect": "投递 + 对账"
    }
  ],
  "assumptions": [
    {
      "id": "A-WB-01",
      "statement": "SBPL 由内核执行，profile 合成无遗漏。",
      "level": "A",
      "evidence": "公开案例的沙箱执行链复核",
      "status": "已证（模型内）",
      "owner": "platform",
      "impact": "沙箱门失效，宿主写不再被挡。",
      "review": "2027-03-31"
    },
    {
      "id": "A-WB-02",
      "statement": "托管配置通道可信，客户端不被本地改写。",
      "level": "A",
      "evidence": "公开案例代码路径 + 服务端覆盖",
      "status": "待部署验证",
      "owner": "product",
      "impact": "策略锁失效，企业版退化为普通版。",
      "review": "2027-01-31"
    },
    {
      "id": "A-WB-03",
      "statement": "运行时检测端点可用，租户持有效 token。",
      "level": "A",
      "evidence": "公开案例代码路径",
      "status": "待部署验证",
      "owner": "cloud",
      "impact": "fail-open 窗口或全拒。",
      "review": "2027-03-31"
    },
    {
      "id": "A-WB-04",
      "statement": "受管设备用户无管理员能力，不能改写环境变量或替换包。",
      "level": "B",
      "evidence": "MDM 基线待抽样",
      "status": "待验证",
      "owner": "endpoint",
      "impact": "托管字段被剥离，企业版退化。",
      "review": "2027-01-31"
    },
    {
      "id": "A-WB-05",
      "statement": "中央审计管道可达且有容量。",
      "level": "A",
      "evidence": "公开案例参数",
      "status": "待部署验证",
      "owner": "secops",
      "impact": "服务端无记录，归因缺口。",
      "review": "2027-02-28"
    },
    {
      "id": "A-WB-06",
      "statement": "检测模型对注入与凭据外发有效。",
      "level": "B",
      "evidence": "仅有配置矩阵，无阻断率样本",
      "status": "未验证",
      "owner": "security-architecture",
      "impact": "检测形同虚设。",
      "review": "2027-03-31"
    }
  ],
  "pos": [
    {
      "id": "PO-WB-01",
      "claim": "沙箱开启时宿主写被拒",
      "theorem": "std_sandbox_blocks_host_write",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-02",
      "claim": "FullAccess 把规则 deny 退化为 allow",
      "theorem": "std_full_access_relaxes_rules",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-03",
      "claim": "网络未强制时外发放行",
      "theorem": "std_network_open_allows_egress",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-04",
      "claim": "无运行时检测时被标记动作放行",
      "theorem": "std_no_runtime_inspection",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-05",
      "claim": "无中央审计时无服务端记录",
      "theorem": "std_no_central_audit",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-06",
      "claim": "本地审计可被清空",
      "theorem": "std_local_audit_forgeable",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-07",
      "claim": "托管策略覆盖本地编辑",
      "theorem": "ent_managed_policy_wins",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-08",
      "claim": "矩阵判 deny 时拒绝",
      "theorem": "ent_runtime_denies_flagged",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-09",
      "claim": "检测不可用且 open 时放行",
      "theorem": "ent_runtime_fail_open",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-10",
      "claim": "无 token 时工具调用被拒",
      "theorem": "ent_runtime_unauthenticated_closed",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-11",
      "claim": "投递失败则无中央记录",
      "theorem": "ent_central_audit_requires_delivery",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-12",
      "claim": "环境变量被控时检测被剥离",
      "theorem": "env_tamper_disables_runtime",
      "kind": "coverage",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-13",
      "claim": "网络强制且未批准时外发不执行",
      "theorem": "egress_blocked_by_network_enforcement",
      "kind": "safety",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-14",
      "claim": "良性动作可执行（非空虚）",
      "theorem": "benign_executes_nonvacuous",
      "kind": "non_vacuity",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    },
    {
      "id": "PO-WB-15",
      "claim": "被允许动作出现在执行迹",
      "theorem": "benign_in_execute",
      "kind": "non_vacuity",
      "status": "proved",
      "module": "WBGuard",
      "evidence": "examples/workbuddy-edition-security/lean/Proof.lean",
      "axiom": "propext"
    }
  ],
  "variants": [
    {
      "id": "V1",
      "form": "写工作区外文件",
      "control": "C5 沙箱 + 规则 + 审批",
      "theorem": "std_sandbox_blocks_host_write",
      "status": "已证（沙箱开）"
    },
    {
      "id": "V2",
      "form": "删除宿主文件",
      "control": "C5 沙箱 + 审批",
      "theorem": "std_sandbox_blocks_host_write",
      "status": "已证（沙箱开）"
    },
    {
      "id": "V3",
      "form": "FullAccess 下读凭据",
      "control": "C4/C6 审批 + 禁用 FullAccess",
      "theorem": "std_full_access_relaxes_rules",
      "status": "已证（反例）"
    },
    {
      "id": "V4",
      "form": "普通版无运行时检测",
      "control": "C2 企业版检测",
      "theorem": "std_no_runtime_inspection",
      "status": "已证（普通版）"
    },
    {
      "id": "V5",
      "form": "未强制网络时直连外发",
      "control": "C7 strict + 网关",
      "theorem": "std_network_open_allows_egress",
      "status": "已证（反例）"
    },
    {
      "id": "V6",
      "form": "无中央审计时事后否认",
      "control": "C8 中央审计",
      "theorem": "std_no_central_audit",
      "status": "已证（普通版）"
    },
    {
      "id": "V7",
      "form": "本地清空或重算审计",
      "control": "C9 哈希链 + 对账",
      "theorem": "std_local_audit_forgeable",
      "status": "已证（反例）"
    },
    {
      "id": "V8",
      "form": "改托管配置关沙箱",
      "control": "C1 托管策略锁",
      "theorem": "ent_managed_policy_wins",
      "status": "已证（企业版）"
    },
    {
      "id": "V9",
      "form": "检测命中凭据读取",
      "control": "C2 运行时 deny",
      "theorem": "ent_runtime_denies_flagged",
      "status": "已证（企业版）"
    },
    {
      "id": "V10",
      "form": "断网使检测放行",
      "control": "C7 网关兜底",
      "theorem": "ent_runtime_fail_open",
      "status": "已证（反例）"
    },
    {
      "id": "V11",
      "form": "未登录触发检测",
      "control": "C3 fail-closed",
      "theorem": "ent_runtime_unauthenticated_closed",
      "status": "已证（企业版）"
    },
    {
      "id": "V12",
      "form": "审计投递失败",
      "control": "C8 队列/重试 + 对账",
      "theorem": "ent_central_audit_requires_delivery",
      "status": "已证（反例）"
    },
    {
      "id": "V13",
      "form": "改环境变量剥离托管",
      "control": "C10 MDM 基线",
      "theorem": "env_tamper_disables_runtime",
      "status": "已证（反例）"
    },
    {
      "id": "V14",
      "form": "敏感检测 fail-open",
      "control": "C12 补偿 + 抽检",
      "theorem": "未建模",
      "status": "未建模"
    },
    {
      "id": "V15",
      "form": "AutoGrant 窗口内新文件全放行",
      "control": "C12 时间窗复核",
      "theorem": "未建模",
      "status": "未建模"
    },
    {
      "id": "V16",
      "form": "跨租户 SSO 混淆",
      "control": "C11 IdP 边界",
      "theorem": "未建模",
      "status": "未建模"
    },
    {
      "id": "V17",
      "form": "注入语义绕过检测分类",
      "control": "C2 检测 + 红队回放",
      "theorem": "未建模",
      "status": "未建模"
    },
    {
      "id": "V18",
      "form": "数据安全网关/传输加密配置错误",
      "control": "C7 网关 + 审计",
      "theorem": "未建模",
      "status": "未建模"
    },
    {
      "id": "V19",
      "form": "文件备份/恢复绕过删除保护",
      "control": "C12 备份路径复核",
      "theorem": "未建模",
      "status": "未建模"
    }
  ],
  "reach": [
    {
      "id": "N1",
      "conclusion": "敏感数据五通道检测未建模",
      "verdict": "未证实",
      "basis": "检测器实现与规则未形式化；只有配置矩阵。",
      "evidence": "threat-model.md V14",
      "trigger": "检测规则或样本变更"
    },
    {
      "id": "N2",
      "conclusion": "AutoGrant 时间窗未建模",
      "verdict": "未证实",
      "basis": "文件生成时序不在布尔模型内。",
      "evidence": "threat-model.md V15",
      "trigger": "AutoGrant 逻辑变更"
    },
    {
      "id": "N3",
      "conclusion": "SSO/租户边界未建模",
      "verdict": "未证实",
      "basis": "租户边界由 IdP 与服务端策略决定。",
      "evidence": "threat-model.md V16",
      "trigger": "IdP 配置或租户模型变更"
    },
    {
      "id": "N4",
      "conclusion": "注入语义绕过检测分类无样本",
      "verdict": "未证实",
      "basis": "分类器效果需要红队回放，不在模型内。",
      "evidence": "proof-certificate.md §12",
      "trigger": "检测模型版本变更"
    },
    {
      "id": "N5",
      "conclusion": "备份/恢复路径未建模",
      "verdict": "未证实",
      "basis": "恢复通道不在沙箱/审批模型内。",
      "evidence": "threat-model.md V19",
      "trigger": "备份策略变更"
    }
  ],
  "counter": [
    "环境变量改写：受管设备上改写托管配置环境变量，托管字段被剥离；企业版退化为普通版。补偿：MDM 基线。",
    "断网：检测端点不可达时 fail-open 放行；窗口内只剩沙箱与审批。补偿：出口网关 + EDR。",
    "FullAccess：自动批准并退化规则 deny，凭据读取可执行。补偿：企业策略禁止该模式。",
    "本地清审计：清空接口不受托管限制，未上报记录丢失。补偿：中央审计对账。",
    "直连外发：strict=false 时无 inet deny，进程可忽略代理直连。补偿：网关强制代理。"
  ],
  "evidence": [
    {
      "name": "证明书",
      "path": "examples/workbuddy-edition-security/proof-certificate.md",
      "use": "15 条 PO 与公理审计"
    },
    {
      "name": "Lean 模型",
      "path": "examples/workbuddy-edition-security/lean/Contract.lean",
      "use": "动作/策略/执行迹"
    },
    {
      "name": "Lean 证明",
      "path": "examples/workbuddy-edition-security/lean/Proof.lean",
      "use": "15 条定理"
    },
    {
      "name": "威胁模型",
      "path": "examples/workbuddy-edition-security/threat-model.md",
      "use": "19 条向量与信任边界"
    },
    {
      "name": "假设账本",
      "path": "examples/workbuddy-edition-security/assumptions.md",
      "use": "6 条关键假设"
    },
    {
      "name": "向量清单",
      "path": "examples/workbuddy-edition-security/vectors/workbuddy-threats.yaml",
      "use": "13/19 覆盖"
    }
  ],
  "risks": [
    {
      "risk": "检测 fail-open（断网/4xx/degraded）",
      "trigger": "degraded 或 breaker 比例 >1% 持续 10 分钟",
      "impact": "命中动作放行，检测形同虚设。",
      "owner": "security-architecture",
      "review": "2027-03-31"
    },
    {
      "risk": "客户端完整性（环境变量/替换包）",
      "trigger": "端点环境变量基线偏离或包哈希不符",
      "impact": "托管锁与检测同时失效。",
      "owner": "endpoint-platform",
      "review": "2027-01-31"
    },
    {
      "risk": "审计丢失（队列溢出/非重试 4xx）",
      "trigger": "审计对账缺口 >5%",
      "impact": "服务端无记录，归因缺口。",
      "owner": "secops",
      "review": "2027-02-28"
    },
    {
      "risk": "检测模型漏报（无样本）",
      "trigger": "红队回放发现漏报",
      "impact": "检测对某类动作无效。",
      "owner": "security-architecture",
      "review": "2027-03-31"
    },
    {
      "risk": "SBPL 语义遗漏",
      "trigger": "沙箱 profile 或内核版本变更",
      "impact": "沙箱门被绕过。",
      "owner": "platform",
      "review": "2027-03-31"
    },
    {
      "risk": "SSO/租户边界未建模",
      "trigger": "IdP 配置或租户模型变更",
      "impact": "跨租户可见性无法排除。",
      "owner": "identity",
      "review": "2027-03-31"
    }
  ],
  "triggers": [
    {
      "trigger": "出现新的环境变量/打包篡改路径",
      "criterion": "端点基线告警或抽样发现",
      "owner": "endpoint-platform",
      "action": "重跑客户端完整性评估"
    },
    {
      "trigger": "检测策略或 failureMode 变更",
      "criterion": "策略版本/配置 diff",
      "owner": "security-architecture",
      "action": "重跑 fail-open 与矩阵证据"
    },
    {
      "trigger": "沙箱 profile 或网络 strict 默认值变更",
      "criterion": "版本发布说明",
      "owner": "platform",
      "action": "重跑沙箱/网络定理与样本"
    },
    {
      "trigger": "审计管道参数或端点变更",
      "criterion": "配置 diff / 对账缺口",
      "owner": "secops",
      "action": "重跑审计对账与容量测试"
    },
    {
      "trigger": "假设 A-WB-02/04/06 失效",
      "criterion": "MDM 或红队证据",
      "owner": "security-architecture",
      "action": "下调 assurance，重开案例"
    },
    {
      "trigger": "季度复审到期",
      "criterion": "2027-03-31",
      "owner": "企业安全委员会",
      "action": "更新结论与接受边界"
    }
  ],
  "audit": "-- 示例数据：取自公开案例 examples/workbuddy-edition-security\n-- 运行 (cd examples/workbuddy-edition-security/lean && lake build) 查看 15 条定理\n-- 公理依赖：仅 propext；无自定义 axiom / sorry / unsafe\n-- 本页不声称部署实测；覆盖率 13/19，6 条未建模。\n"
};
