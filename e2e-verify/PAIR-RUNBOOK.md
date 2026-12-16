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
| 底栏 | 四个字：母舰 / 问答 / 星途 / 我的（2026-12-16 双端核实定稿：iOS `App/ZerviApp.swift:28` `Label("星途")`；鸿蒙真机实测同为「星途」。此前冻结表写「求职」系过时记录，作废——见 §五 真机实测记录） |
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
- 底栏实际四字为 **母舰 / 问答 / 星途 / 我的**：已于 2026-12-16 双端核实收口——iOS `App/ZerviApp.swift:28` 即 `Label("星途")`，鸿蒙真机实测同；冻结表已更新为「星途」，此前「求职」记录过时作废。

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

## 八、T019 七项授权闭环实测（2026-12-16，模拟器 + 云端 api.szbolent.com）

release 包（混淆规则修复后）装模拟器，beta_admin@looma.test 走 App 端闭环；云端 API 复验用一次性账号 t016shapetest@looma.test（用后全 scope 撤回清理）。App hilog 链当场观测（buffer 噪音大已轮转，结论以截图+当场记录为准）。

**逐项结果（7/7）**：

| Scope | App 端闭环 | 云端 API 复验 | 取证 |
|---|---|---|---|
| jobseeker_core | ✅ 撤回(二次确认)→行变未授权→上传 403→授权弹窗「求职核心处理」→允许→grant 200→重试 422（门禁先于解析）→行恢复已授权 | T018 已全量 | shots/t019-jobseeker-*.png、t019-legal-baseline.png |
| ask_rag | ✅ 问答 403→弹窗「AI 知识库问答」→同意→回答；再撤回→再问 403（门禁重新生效）→再授→回答 | T018 已循环 | shots/t019-askrag-*.png |
| credit_query | ⚠️ App 入口不可达：招聘会专区被 app-config 404 fail-safe 隐藏→JobDetailPage「查企业」无法触达（设计如此，非缺陷） | ✅ grant→check-company 200（QCC 全量数据）；revoke→403 consent_required | curl 记录（当场） |
| report_share | N/A：后端有门禁（match-reports/<id>/share）但 App 无调用方（能力预留） | ✅ revoke→share 403 consent_required；grant→同一请求过门禁进业务校验 400 | curl 记录（当场） |
| navigator_memory | N/A：声明式授权，后端无 require_consent 门禁、App 无授权流程 | ✅ grant→status granted→revoke→status revoked（状态一致） | curl 记录（当场） |
| profile_share | 同上 | ✅ 同上 | curl 记录（当场） |
| mbti_analyze | 同上 | ✅ 同上 | curl 记录（当场） |

**终态**（shots/t019-legal-final-state.png）：jobseeker_core 已授权、ask_rag 已授权（两项 App 端实测后恢复），其余 5 项未授权——与基线一致，无脏数据。授权管理行规则核实：已授权行显示「已授权+撤回」，未授权行仅显示「未授权」（无撤回按钮）；LegalPage 无重授入口，重授只能走各功能页 consent 弹窗（上传/问答/查企业），符合「主动触发才授权」的设计。

**测试后清理**：corrupt_resume.pdf 已从 Download/浏览器/ 删除且最近删除清空；一次性账号 13 条 consent 记录全部 revoked。

## 九、T020 定位降级实测 + JD 匹配云端断点（2026-12-16，模拟器 + 云端）

**定位降级（T020 本体）——PASS**：
- 权限状态核实（atm dump -t -b）：ohos.permission.LOCATION / APPROXIMATELY_LOCATION 均 grantStatus=-1（拒绝/未授权），满足「关闭定位权限」前置条件。
- 星途 tab → HomePage「JD 智能匹配」→ JdMatchPage：页面正常渲染（第一步粘贴 JD + 解析职位 + 第二步选简历 + 开始匹配），无崩溃、无报错弹窗、无权限弹窗。取证：shots/t020-jdmatch-initial-location-denied.png。
- 全流程实测：粘贴 JD（ArkTS 前端岗）→ 解析 200（目标职位卡回显：深圳/面议/ArkTS/ArkUI）→ 选 cloud_test_resume.txt → 开始匹配 → 云端 400 → 友好 toast，页面持续可交互不崩溃。hilog：shots/t020-jdmatch-hilog.txt；事后状态：shots/t020-jdmatch-post-attempt.png。
- **定位流程实况**：JdMatchPage 的深度匹配（钱多事少离家近）+ LocationKit 定位 + 手动城市兜底整段为**不可达死代码**——acd0993（12-13）退役幻影端点 /v1/jobs/jd-deep-match 时把 buildDeepMatchSection 挂空（build() 不再调用 + lastMatchId 无赋值点），定位请求在当前构建中**从不发生**。因此「定位权限拒绝」对 JdMatchPage 零影响（终极形态的优雅降级：无定位依赖）；「提供手动选择城市降级路径」验收项按 N/A 记录（功能已退役，非降级缺陷）。
- 遗留风险（交 T021/T023 分级）：module.json5 仍声明 LOCATION + APPROXIMATELY_LOCATION（含 reason），但无可达代码请求——AGC 审核可能质疑「申请权限与业务功能不匹配」；建议提审前决策：删除权限声明+死代码段，或保留待深度匹配复活。

**阻塞级发现（交 T021 走查清单 → T022 修复）：云端 /v1/jobs/match 不支持 resume_id，JD 匹配主流程对云端 400**：
- App 侧 startMatch 只持 resume_id（acd0993 设计：/v1/resume/list 仅回 extracted 摘要，全文在 documents.metadata.markdown，客户端拿不到全文）。
- 后端修复已存在：9aad0f3（/v1/jobs/match 支持 resume_id，已在 origin/main，12-13 17:11 推送），但**云端未部署**——curl 实证：{resume_id, job_description} → 400 "resume_text required"；{resume_text, ...} → 200 全量匹配结果。
- 时间线还原：12-13 云端曾热修（.bak-20261213-jdmatch）并实机验证 200（28% 环形分全渲染）；后续云端重新部署（走 repo 代码）把热修冲掉 → 端上复现 400。
- 修复路径选项（T022 决策）：① 按发布流程把含 9aad0f3 的 origin/main 部署到 106 云端（注意本地仓库落后 origin/main 7 commit 且有本特性未提交变更，部署须走 CI/deploy-looma-106.sh 钉版流程，不可从本地工作树直推）；② 服务器端重新热修（短期，但再次部署仍会冲掉）；③ 端侧兼容改造（无全文来源，不可行）。
- 影响面：星途 tab JD 匹配主链路（核心功能）对云端用户全断——**提审前必须解决**。

## 十、agc-release-readiness 收口汇总（T024，2026-12-16）

提审前四策略/两记录/一挂载，逐项如下。

### 1. SMS 隐藏策略（双层门，均已核实）
- **客户端（编译期门）**：`LoginPage.ets` 顶部常量 `LOGIN_SMS_ENABLED = false`（T008）——false 时短信登录 Tab 整组不渲染、默认落邮箱 Tab；短信校验/倒计时/发送/登录方法与状态**全部保留不删**（提审版隐藏入口，代码留待后续版本恢复）。release 包已核实无 SMS Tab。
- **服务端（FLASK_ENV 门，零改动核实）**：`sms_auth_routes.py` `_is_dev_channel()`——`dev_code` 仅在 `FLASK_ENV ∈ {development, testing}` 或 `TESTING=true` 时随下发响应回带；生产环境响应不带 `dev_code`（仅脱敏日志）。本特性对该文件零改动。

### 2. 招聘会专区远程开关策略（fail-safe 隐藏）
- **后端**：`GET /v1/app-config/jobfair`（公开无鉴权）读 `app_config` 键 `jobfair_zone`；**无行 / 损坏 JSON 一律返回 enabled=false**（T009）；`PUT` 需 admin。
- **客户端**：`GamePage.ets`（T011）`JOBFAIR_ENABLED` 编译门 + 远程 `enabled=true` **双重门控**；异步拉取不阻塞首帧；拉取失败/超时/解析失败/关闭/离线均不渲染专区。
- **云端现状**：`app_config` 无行 → 专区隐藏（T019/T021 实测 fail-safe 生效，设计如此非缺陷）。上线专区 = 云端部署含 app_config_routes 的后端后 `PUT enabled=true`。

### 3. 注销闭环记录（US1，本地全通，云端待部署）
- **后端**：`POST /v1/account/delete` + `users.deleted_at` 软删迁移 + `account_deletions` 审计表（T002/T004，looma-zervi）。
- **本地契约验证 PASS**（T005）：登录 → 注销 200 → 原 JWT 调 `/v1/compliance/consent/status` 得 401 → 原邮箱原密码登录失败 → 重复注销 401。
- **客户端**（T006/T007）：LegalPage「注销账号」二次确认 → 服务端真实注销 → 清本机会话 → 回登录页；401 顺带清本地；文案八条重写为端内注销口径、无「邮件申请」残留。
- **云端门禁**：注销 API **未部署**——RELEASE-CHECKLIST ⑧ 明确：注销 API 与配置接口随 looma 云端上线后才能提审验证（与 §九 B1/B3 同一次部署解决）。

### 4. consent 本地劈裂记录（开发态，不影响提审）
- **本地栈**：grant/revoke 劈裂（本地网关 vs looma 两套存储，开发态）——按 T018 任务口径**仅记录不修**；release 包走云端，与本地劈裂无关。
- **云端**（T018 一次性账号全量核实）：**无劈裂**——grant/revoke/status 三接口同一存储、jobseeker_core 级联撤回 6 子 scope、门禁先于解析（403 consent_required）、re-grant 恢复；测试后已恢复基线。

### 5. 走查清单挂载
- **四 Tab 走查分级摩擦点清单**：`e2e-verify/T021-WALKTHROUGH-FRICTION-LIST.md`（覆盖矩阵 + 阻塞 B1-B3 / 观感 C1-C4 / 信息 I1-I4 + 无网限制说明 + §五 T022 修复与复测结果）。
- **后续版本清单**：`docs/FOLLOWUP-BACKLOG.md`（观感级 4 项 + 信息级 4 项归档；确认提审包仅含 T022 阻塞级处置两处改动、无观感级新改动）。
- 关联取证：`shots/t019-*`（授权闭环）、`shots/t020-*`（定位降级+JD 匹配断点）、`shots/t021-*`（走查）、`shots/t022-trustgraph-degraded.jpeg`（裂变网络降级复测）。
