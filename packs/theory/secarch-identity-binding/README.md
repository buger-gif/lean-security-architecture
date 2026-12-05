# secarch-identity-binding —— 身份绑定理论包

`secarch-identity-binding` 是 `lean-security-architecture` 定理包体系中的**身份认证（identity-auth）**
理论包：用 Lean 4 把"凭据/设备/证明/会话/短效凭据/一次性口令能否代表身份与意图"拆成
可独立检查的观测谓词，证明九条**观测极限**结论，并为每条给出可满足见证（satisfiableBy）
与区分力反例（discriminates）。

| 项 | 值 |
|---|---|
| 包 id | `secarch-identity-binding` |
| Lean 包名 / 命名空间 | `SecarchIdentityBinding` |
| 版本 | `0.1.0` |
| 许可 | MIT |
| 格式版本 | 定理包格式 v1.3（`SecarchCore.formatVersion = "1.3"`） |
| 评审日期 | 2026-12-05 |
| 依赖 | `SecarchCore`（`packs/core`），Lean 4.36.0，**不依赖 Mathlib** |
| 入口 | `SecarchIdentityBinding.lean`；公理审计入口 `Audit.lean` |

## 1 范围（证明了什么）

九条都是**观测模型**结论：验证器的放行决定只读取条目声明的观测视图；定理说明该视图
能区分什么、不能区分什么。它们不声称任何密码学原语的安全性，也不声称实现层身份系统
（注册、恢复、会话存储）的正确性。

| # | 条目 id | 定理（`SecarchIdentityBinding.*`） | 结论 |
|---|---|---|---|
| 1 | `identity.static-factor-not-identity` | `static_admits_impostor` | 静态凭据只证明"持有"，同一观测下换一个实际发起者仍被放行 |
| 2 | `identity.device-not-identity` | `device_admits_impostor` | 设备绑定不能区分实际发起者：设备/凭据可搬运或盗用 |
| 3 | `identity.attestation-not-intent` | `attestation_admits_any_intent` | 设备证明只说明设备状态，不说明用户意图 |
| 4 | `identity.intent-channel-separates` | `intent_mismatch_rejected` | 请求摘要与通道绑定能拒绝意图/通道不匹配 |
| 5 | `identity.connection-level-not-per-request` | `connection_level_admits_distinct` | 连接建立不等于逐请求授权 |
| 6 | `identity.ttl-window-replay` | `ttl_window_replay` | 短效凭据是时间窗内的 bearer，窗口内可被不同发起者使用 |
| 7 | `identity.ttl-monotone` | `ttl_shorter_admits_subset` | 更短 TTL 的放行集合是更长 TTL 的子集（风险可量化收敛） |
| 8 | `identity.otp-single-use-rejects-replay` | `otp_replay_rejected` | 一次性口令关闭重放（已消费即拒绝） |
| 9 | `identity.otp-relay-open` | `otp_relay_admits` | 一次性口令不关闭实时中继；"一次一密"约等于单次持有证明 |

第 4 条的 `channel_mismatch_rejected` 是同一条目下的通道侧结论；`ttl_admits_within_window`
与 `otp_request_binding_rejects_other_request` 分别支撑第 6、9 条的边界说明。

## 2 建模（`Model.lean`）

* **Request**：`subject`、`action`、`channel`、`device`、`credential`、`otp`，全部是 `Nat` 编号。
* **World**：实际发起者 `actor`、声称主体、凭据、设备、通道、时间 `now`、意图 `intent`、
  OTP 值/消费标记、签发时间 `mintedAt`、TTL、设备证明 `attested`。`actor` 与 `intent`
  通常不在观测视图内。
* **视图与放行谓词**：
  * `staticView` / `admitsStatic`：凭据匹配即放行；
  * `deviceView` / `admitsDevice`：凭据 + 设备匹配；
  * `attestView` / `admitsAttest`：证明通过即放行，与请求内容无关；
  * `boundView` / `admitsBound`：凭据 + 通道 + 意图摘要都匹配；
  * `admitsSession`：连接建立即放行；
  * `ttlView` / `admitsTtl`：凭据匹配且 `mintedAt ≤ now < mintedAt + ttl`；
  * `otpView` / `admitsOtp`：口令值匹配且未消费；
  * `admitsOtpBound`：口令值 + 未消费 + 请求意图匹配。
* 所有视图函数与谓词都用 `abbrev`，`decide` 可在具体实例上直接计算。

## 3 前提与 TCB（`Pack.lean`）

三条前提（前提账本 v1.3）：

* `A-OBS-identity`（hypothesis）：观测范围封闭，不存在视图外的人工放行/隐式信任；
* `A-CFG-identity`（config）：被引用的控制按模型生效，未配置的控制不在放行路径上；
* `A-TM-identity`（hypothesis）：攻击者可捕获/搬运静态凭据、窗口内重放、实时中继 OTP；
  不能伪造密码学原语，也不能读取/修改视图外信号。

TCB 边界：Lean 4 内核与观测模型；凭据捕获、设备克隆、时钟同步、OTP 消费标记的原子性、
设备证明链等实现可行性均在包外。

## 4 不覆盖（excludes）

* 密码学原语强度（哈希/签名/口令算法、密钥长度、随机数质量）；
* 凭据/密钥/口令的签发、分发、存储、轮换与撤销实现；
* 设备证明（attestation）的度量链/签名链/TPM/安全区实现；
* 社会工程、钓鱼话术与人员流程（只覆盖协议层可区分性）；
* 会话存储、并发、缓存、时钟同步的实现；
* 授权与策略判定（属 `secarch-mediation` / `secarch-capability`）。

## 5 构建与审计

```bash
cd packs/theory/secarch-identity-binding
export PATH="$HOME/.elan/bin:$PATH"
lake build
lake env lean Audit.lean
python3 ../../scripts/check_packs.py --pack secarch-identity-binding
```

`Audit.lean` 对九条条目定理、satisfiableBy、discriminates、必要性与非空虚逐条
`#print axioms`，只允许无公理或 `propext` / `Classical.choice` / `Quot.sound`。

## 6 引用

引用串格式：`secarch-identity-binding@0.1.0#<entry-id>`。引用前按
`references/theorem-pack-guide.md` §6.2 做七核对；本包是**候选理论包**，
尚未达到"≥2 个适配器消费"的发布门槛，对外引用须等包 tag 与消费者登记。

公开参考：NIST SP 800-63B (2017)、NIST SP 800-207 (2020)、W3C WebAuthn Level 2 (2021)、
RFC 4226 (2005)、RFC 6238 (2011)、RFC 6749 (2012)、RFC 6750 (2012)、
TCG TPM 2.0 Library (2019)、OWASP ASVS v4.0.3 (2021)、Saltzer & Schroeder (1975)。
