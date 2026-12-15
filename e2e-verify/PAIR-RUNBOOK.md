# 鸿蒙 × iOS 本地对拍 Runbook（本地轮）

三层口径：**契约层**（同账号同网关比接口结果）、**壳层**（源码标明的能力差，冻成「必须同 / 允许不同」表）、**画面层**（只跑「必须同」的屏，按账号画出的结果判，不做像素对齐）。

## 本轮钉

| 项 | 值 |
|---|---|
| 网关 | Mac 本机 `zervi-rust` api-gateway `:3333`，`ZERVI_DEV_AUTH=1`，`ZERVI_DEV_BYPASS_CONSENT=1` |
| 对拍账号 | `pairtest@looma.test` / `pairtest123`（free，jobseeker_core 已授，ask_rag 未授，已有简历 id=3470） |
| user.id | `243f7abc-e8e2-4bdd-8eca-4d4e17fc0ffb`（两端打印必须都是它） |
| 钉职位 | `nanyue-20261212-3409` 营销（新基建）校招生 · 平安国际融资租赁（职位库共 3416 条） |
| iOS 接入 | 模拟器直连 `http://127.0.0.1:3333`（Config.xcconfig 已改），钉 ac5bca4 |
| 鸿蒙接入 | 模拟器 `10.0.2.2:3333` / 真机改走 Mac 局域网 `http://192.168.3.96:3333`（「我的 → 设置」运行时覆盖，或重编译注入），钉 c7b9636 |

**前置门**：Cursor looma-106 远程窗口（`:5200` 生产隧道）必须关掉。开着它跑出来的结果不算本地对拍——szpeter 走 :5200 会拿到生产签发的 token，本地 `resume-service` 验签必 401。
关掉后 iOS 母舰任务板不受影响：`game_profile.rs` 与本地 auth 共用 `dev_auth_enabled()` 开关，`ZERVI_DEV_AUTH=1` 时 `/v1/game/profile` 读本地 `game_profiles` 表，不再转 :5200。

## 一、契约层

两端各跑一次探针（本目录 `pair_contract_probe.py`），diff 输出（GATEWAY 行除外）为空即过：

```
python3 e2e-verify/pair_contract_probe.py --base http://127.0.0.1:3333   # iOS 侧
python3 e2e-verify/pair_contract_probe.py --base http://192.168.3.96:3333 # 鸿蒙真机侧
```

已验证两条路径输出一致。基线（2026-12-15，简历 1 份后）：

```
USER_ID=243f7abc-e8e2-4bdd-8eca-4d4e17fc0ffb
TIER=free
PROFILE_ID_MATCH=true
JOBSEEKER_CORE=true / ASK_RAG=false
RESUME_COUNT=1
JOB_COUNT=3416 / PINNED_JOB_PRESENT=true
```

**`/v1/jobs/match` 双形态（已修齐 422）**：iOS「对标此岗」（`APIClient.matchResumeToJob`）与鸿蒙 `JdMatchPage` 同发 `{resume_id, job_description}`、读 `matches[0].scores`。本地 job-service 现按载荷分发：有 `job_description` → 单岗对标（同步等本机 Ollama ≤45s，超时回落词面重合并转后台精修；响应 `matches[0].scores.{overall(0-100), summary, fit_bullets, gap_analysis[{skill,gap,suggestion}], improvement_plan}`，落库 `doc_type='jd_match'`）；只有 `resume_text` → 库内检索（原路径不动）。

**配额（联调会耗尽，测试轮前清）**：free 档 JobMatch 5 次/日、ResumeParse 3 次/日。两端联调+冒烟共享同一账号当日配额，开跑前重置：

```sql
DELETE FROM quota_records WHERE user_id='243f7abc-e8e2-4bdd-8eca-4d4e17fc0ffb';
```

判据：`USER_ID` 不同就停；tier、简历条数、jobseeker_core、职位条数与基线一致（画面层跑完后重跑探针，简历条数两端同增）。

## 二、壳层（冻结表，与 zervi-ios/docs/多端一致性审计-Win验证.md §3 一致）

**必须同：**

| 能力 | 判据 |
|---|---|
| 底栏 | 四个字：母舰 / 问答 / 求职 / 我的 |
| 邮箱登录 | `/v1/auth/login` 同账号同 user.id |
| 「我的」 | 邮箱、免费版、简历条数 |
| 简历列表条数 | `/v1/resume/list` total |
| 职位库条数 | `/v1/jobs/list` 条数 |
| 免费档看合伙人面 | `/v1/job-posts` 403（Requires tier 'supporter'） |
| 投递 | 均不实现（对拍剔除项） |

**允许不同：**

| 能力 | iOS | 鸿蒙 |
|---|---|---|
| 母舰 | 任务板（/v1/game/profile，本地轮读本地表） | 测评页（不读 /v1/game/profile） |
| 问答 | /v1/ask 先要 ask_rag | /v1/ask 无授权门 |
| 合伙人 | 只读看板 | 有发岗页 |
| 匹配入口 | 求职页内分段（解析简历 / 匹配岗位） | 岗位卡「匹配」直达（/v1/jobs/match） |

**围坐会场（2026-12-15 起两端同壳，内核仅云端）：**
- 壳：我的 → 🎪 围坐会场 → 已登录 JWT 经 `POST /v1/auth/bridge {target:"circle"}` 换 `circle_token`（三段 HS256 格式校验，同 iOS）→ Web 组件开 `{CLOUD_BASE}/circle/`，document-start 注入 `sessionStorage.gfcc_circle_token`（ArkWeb `ScriptItem`，`domStorageAccess(true)` 必须，票不进 URL）。
- origin 钉死 `CLOUD_BASE`（https://api.szbolent.com，决策记录）：本地 JWT 到云端换票被拒 → 「还进不了会场」+ 服务端 message，属预期。
- 剔除项：attest/晋升/解散/嵌套圈/鸿蒙内核实现/Rust 实现——内核全在云端会场（GFCC 围坐会场 HTML 实测 200/29KB）。
- 真机已验（2026-12-15，设备 23E0224625013901）：入口在位、失败态完整——`还进不了会场 / Invalid token: token failed looma and supabase verification`（云端真实拒绝消息）。
- **成功态已验**（2026-12-15，同设备，生产账号 beta_admin@looma.test）：云端契约三连全通——`POST /v1/auth/login` 200（user_id 40fe2ca2-…-de9bd2edbe6f，free）→ `POST /v1/auth/bridge {target:"circle"}` 200（circle_token 三段 HS256，expires_in 2592000）→ 真机云模式构建（USE_LOCAL_GATEWAY=false）登录后 我的 → 🎪 围坐会场 → 会场完整渲染：`已入场：40fe2ca2-3c1…`（beta_admin 前缀）、「2 席位」、建圈/入座/旁观按钮、GFCC 页脚，无失败文案。取证 `e2e-verify/shots/realdevice-circlevenue-cloud.jpeg`。
- 环境注意：Mac `/etc/hosts:17` 把 `api.szbolent.com` 钉到 127.0.0.1（历史遗留）——Mac 侧探云端须 `curl --resolve api.szbolent.com:443:106.52.73.17`，模拟器同样受影响；真机自带 DNS 不受影响。
- 成功态自动化经验：云模式构建后真机须先 `bm clean -n com.szbolent.planetx -d` 清掉旧本地 token，再走 隐私协议双勾选 → 邮箱登录 tab → `uitest uiInput inputText` 填账号密码 → 新用户引导角色三选一（无跳过）；**ArkWeb 页面内容会进 dumpLayout**（heading/button 等语义节点），Web 内自动化无需截图，纯布局树可驱。

## 三、画面层（5 步短脚本，两端各跑，同一 Tab 截图）

账号 `pairtest@looma.test`。每步写死期望，失败即停：

1. **冷启动登录**：进入「我的」，出现 `pairtest@looma.test` + 免费版。
   取证：截图；网关 log `POST /v1/auth/login`。
2. **求职页**：简历 0 条 → 「这里还没有简历」；职位列表可见钉住的职位（营销（新基建）校招生）。
   取证：截图；`GET /v1/resume/list`、`GET /v1/jobs/list` in log。
3. **职位详情**：点开钉住职位，标题/公司与列表一致。
   取证：截图。
4. **解析**：上传一份 PDF，两端出同一份解析结果（字段集合一致，非逐字节）。
   pairtest 已授 jobseeker_core，跳过弹窗，只查解析 200。
   弹窗路径用全新账号单测（本地网关无 consent revoke 路由，pairtest 回不去未授权态）：未授权先出授权弹窗 → 同意 → `consent/status` jobseeker_core=true → 再解析 200。
   取证：截图；PG `documents`、`consents` 表；`resume-service` log。
5. **匹配（两种形态各测一次）**：
   - 库内检索：「匹配岗位」分段（resume_text）→ `matches` 列表（iOS `LibraryMatchResult`）。
   - 单岗对标：「对标此岗」（{resume_id: 3470, job_description: 钉住职位 JD}）→ `matches[0].scores.overall`（0-100 环形分）+ 差距/建议三列表。pairtest 已有简历，按钮不再是灰的。
   iOS 切分段时真的点一下，确认打的是 `POST /v1/jobs/match` 而不是又走解析。
   取证：截图；`job-service` log 的 match 请求；LLM 非确定性（qwen2.5:7b, temp 0.2）允许字段值差，比字段集合。

跑完 5 步后两端重跑探针：`RESUME_COUNT` 两端同值（各 +1）即画面层闭环。

## 四、iOS XCUITest 建议（模拟器，锁两件事）

- **T1 401 文案**：过期 token 请求被拒 → 断言「先登录才能看」出现（StateView.swift:302 映射）。防 401 画成空态/报错的回归。
- **T2 分段真切换**：CareerView 按钮文案随 mode 变（`解析简历` ↔ `匹配岗位`，CareerView.swift:58）；点「匹配」后断言按钮文案已切换，且网关 log 有 `POST /v1/jobs/match`。防「点了匹配又走了一遍解析」。

自动化先不上跨端 UI 框架；契约层用探针，画面层真机手测 + 截图 + log 取证。

## 五、鸿蒙真机注意

- 真机无法用 `10.0.2.2`（宿主别名）：「我的 → 设置」覆盖网关为 `http://192.168.3.96:3333`（存 Preferences，`USE_LOCAL_GATEWAY=true` 时允许），或以局域网 IP 重编译注入。
- Mac 局域网 IP 若变（DHCP），以当次 `ipconfig getifaddr en0` 为准，两端同步更新。
- 模拟器（Mate 60 RS）已装当前构建，走 `10.0.2.2:3333`，可先跑通 5 步预演。

### 真机实测记录（2026-12-15，设备 23E0224625013901，5/5 通过）

以 `local-gateway.env`（USE_LOCAL_GATEWAY=true + 192.168.3.96:3333）重编译注入后真机跑通：
1. 冷启动邮箱登录 pairtest 成功；2. 「我的」pairtest@looma.test + 免费版 + 简历 1；
3. 职位库见钉住职位；4. 详情标题/公司与列表一致；5. 「对标此岗」→ 解析职位 → 点选简历(✓) → 开始匹配 → **85%**（差距/建议齐全，取证 `e2e-verify/shots/realdevice-jdmatch-85.jpeg`）。
母舰页读出 🪐 INTJ · Lv.1 · 10 XP——星舰链（looma.db）真机端亦通。

**真机自动化经验（重要）：**
- verify_ui（截图驱动）在密码框场景失效：真机系统「安全键盘」+「密码保险箱」属安全窗，截屏被强制渲染全黑。跑前先关：设置 → 安全和隐私 → 密码保险箱（保存提示）；安全键盘无法关闭。
- 可靠替代：`hdc shell uitest dumpLayout`（布局树含 text/bounds，不受安全窗遮蔽）+ `uitest uiInput click x y` 坐标盲驱。密码提交后即不再涉及安全窗，后续页面可正常截屏取证。
- JD 匹配页交互顺序：解析职位 → **点选简历卡片出 ✓**（`selectedResumeId` 空则 startMatch 静默返回）→ 开始匹配；按钮 y 坐标随解析内容变长而下移，每次点击前以最新 dumpLayout 为准。
- 底栏实际四字为 **母舰 / 问答 / 星途 / 我的**（冻结表写的是「求职」）：待与 iOS 当前端底栏比对——若 iOS 仍为「求职」则为必须同项失配，需两端统一命名或更新冻结表。

## 六、审计取证点

- PG（genzltd，ServBay :5432）：`documents`、`consents`、`quota_records`
- 服务 log：`zervi-rust/.tmp-pg/*.log`（gateway / resume / job）
- 契约探针输出 + 两端截图（同一 Tab）

## 七、looma 本体接管 ：5200（星舰/问答已真实，stub 退役）

2026-12-15 起 `:5200` 不再是 `legacy_stub_v2.py`，而是本机 looma Flask（`/Applications/ServBay/www/looma-zervi-dev`，即 `/Users/jason/Projects/looma-zervi` 软链）：

- **宿主** `run.py` :5200 + **核** `run_core.py` :5300（`THOMAS_CORE_MODE=http`，auth/ask/compliance 三核在核进程，DeepSeek 已配）。用 `backend/.venv`（python3.12 + requirements.txt，本机无现成解释器同时满足 3.10+ 语法和 flask）。
- `backend/.env` 的 `FLASK_PORT=5200` 已注释（`load_dotenv(override=True)` 会把 run_core 的 5300 默认也压成 5200）。
- **网关侧**新增 `ZERVI_DEV_LOCAL_GAME=0`（zervi-rust/.env + api-gateway `dev_local_game_enabled()`）：本地 game/referral 模块退位，`game/profile|profile-sync|mission-complete|fleet/*|match|narrative|referral` 整体归 looma.db——否则画像写在本地 PG、匹配读 looma.db，`game/match` 永远报「请先完成星际人格测试」。
- **对拍账号须在 looma.db 补行**（JWT 密钥一致可直接过签，但宿主 `require_auth` 查它自己的 users 表）：`users` 插 pairtest/pairtest2；核的 ask 门查 `consents` 表，补 `ask_rag` 一行。
- 已验证：`/v1/ask` 真实 DeepSeek answer（200 带 answer/sources/intent）；`fleet/create` 201、`fleet/join` 200、`game/match` 200（matched=true，`match` 单数键：PairTest2 · ENTP · 58 分 · 舰队共鸣）；`narrative/start` 201（session_id）；`game/profile`/`profile-sync`/`mission-complete` 走 looma.db（level/人格/XP 一体）。

**已知劈裂（不进 5 步，记录在案）**：
- consent 的 grant 走网关（本地 PG），revoke 落 looma 核（looma.db）——撤回同意与授权不同库。
- `/api/v1/user/profile` 401（user-service 不认网关 JWT），未迁移面。
- 新账号首次走星舰/问答，须同样在 looma.db 补 users 行（+ ask_rag），否则 401/403。
