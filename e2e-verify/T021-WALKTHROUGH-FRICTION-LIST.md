# T021 四 Tab 用户旅程走查 · 分级摩擦点清单

- **日期**: 2026-12-16
- **环境**: 模拟器 Mate 60 RS（127.0.0.1:5555，API 23），混淆 release 包（entry-default-signed.hap，`-enable-export-obfuscation` 已移除）
- **偏差声明**: 真机 23E0224625013901 未连接，按既定偏差以模拟器替代（同 T016/T017/T019/T020）。
- **账号/模式**: beta_admin@looma.test · 云端网关（USE_LOCAL_GATEWAY=false 编译期）
- **驱动方式**: hdc + uitest uiInput（click/swipe/keyEvent）+ dumpLayout 布局树断言
- **取证**: `e2e-verify/shots/t021-*.png/jpeg`（系统设置无网探索、走查终态）

---

## 一、走查覆盖矩阵

| Tab | 页面/入口 | 走查路径与状态 | 结论 |
|---|---|---|---|
| 登录后首屏 | GamePage（母舰） | 登录 → 首屏渲染（测评 CTA + 五 zone 列表） | ✅ 正常 |
| 母舰 | 开始星际人格测评 → PersonalityQuizPage | CTA → 第 1/8 题（进度 13%、四选项、下一题/返回） | ✅ 正常 |
| 母舰 | 六域之门 → DomainGatePage | 六域卡 + 星海答题入口 | ✅ 正常 |
| 母舰 | 星际档案 | identity/values 成长档案页 | ✅ 正常 |
| 母舰 | 裂变网络 → TrustGraphPage | zone → graph 请求 → **云端 404** | ❌ B2 |
| 母舰 | 我的舰队 → FleetPage | 创建/加入舰队（fleet/create 云端可达，400 为参数校验） | ✅ 正常 |
| 母舰 | 星域匹配 → MatchPage | 未完成测评 → 「先完成星际人格测评」门禁空态 | ✅ 正常（空态优雅） |
| 问答 | AiChatPage | T019 七项授权闭环已覆盖：门禁弹窗→允许→问答→撤回→再门禁 | ✅ 正常 |
| 星途 | 我的简历 → ResumePage | T016/T017 覆盖：PDF 上传/解析/详情/附件下载 | ✅ 正常 |
| 星途 | JD 智能匹配 → JdMatchPage | T020 覆盖：粘贴→解析 200→选简历→**开始匹配 400** | ❌ B1 |
| 星途 | 职位库（HomePage 职位卡流） | 50 条窗口职位卡列表、滚动、点入 | ✅ 正常 |
| 星途 | 岗位详情 → JobDetailPage | 详情渲染 + 收藏/对标此岗按钮 | ✅ 正常 |
| 我的 | 我的简历 | 同星途入口（T016 覆盖） | ✅ 正常 |
| 我的 | 会员套餐 | 套餐列表（付费暂未开放，AGC 安全） | ✅ 正常 |
| 我的 | 测评报告 | 点击 → 「敬请期待」toast 1.5s（route:'' 占位） | ⚠️ C1 |
| 我的 | AI 助手 → 职业指导页 | 独立 AI 职业顾问会话页 + 四条建议问题 + 发送框 | ✅ 正常 |
| 我的 | 围坐会场 → CircleVenuePage | 已入场态、建圈/入座/旁观三路、GFCC 令牌说明 | ✅ 正常 |
| 我的 | 隐私与法务 → LegalPage | T019 覆盖：七 scope 授权状态列表 + 撤回 | ✅ 正常 |
| 我的 | 设置 → SettingsPage | API 源显示（云端）、本地网关地址输入残留 | ⚠️ C2 |
| 跨 Tab | 四 Tab 往返 | 母舰↔问答↔星途↔我的 多轮切换 | ✅ 无状态丢失、无崩溃 |

**异常态覆盖**:
- **未授权**: T019 七项授权闭环（jobseeker_core/ask_rag 设备端全闭环；credit_query/report_share/navigator_memory/profile_share/mbti_analyze 云端 curl 复验）。
- **空数据**: 星域匹配未测评门禁、舰队空态、一次性账号简历空列表、问答新会话空态——均优雅渲染，无空白页。
- **无网**: 见 §三 限制说明。

---

## 二、分级摩擦点清单

> 格式：编号【级别】Tab · 页面 — 现象 → 处置

### 阻塞级（提审前必须解决，交 T022）

**B1【阻塞·流程断裂】星途 · JdMatchPage — JD 匹配主流程对云端 400**
- 路径: 星途 → JD 智能匹配 → 粘贴 JD → 解析成功 → 选简历 → 开始匹配
- 现象: 云端 `/v1/jobs/match` 返回 400 `resume_text required`——App 按设计（acd0993）只持 `resume_id`，云端缺 9aad0f3 补丁（12-13 热修被后续部署冲掉）。星途核心功能对云端用户全断。
- 处置: **部署含 9aad0f3 的 origin/main 到云端**（CI/deploy-looma-106.sh 钉版流程；不可本地直推——本地仓库落后 origin/main 7 commit 且含本特性未提交变更）。App 侧无可修。部署后按原路径复测：粘贴→解析→选简历→匹配 200→结果卡渲染。
- 定性: 部署运维项，非代码缺陷；**不部署则提审不可发版**（核心功能断裂）。

**B2【阻塞·误导文案+死端点】母舰 · TrustGraphPage — 裂变网络直出后端原始错误文案**
- 路径: 母舰 → 裂变网络
- 现象: 云端 `/v1/referral/graph` 404（11350a0 未部署），页面错误态直出后端原始文案「Endpoint /v1/referral/graph not found. See GET /v1/endpoints...」——技术信息泄露 + 功能不可用。
- 处置: ①根因=部署含 11350a0 的后端（与 B1 同一次部署解决）；②**App 侧防御修复（T022 执行）**: TrustGraphPage 错误态不直出 `resp.error.message`，统一降级为资源文案（tg_error），杜绝任何后端技术文案泄露——无论部署时序如何均不误导用户。
- 定性: App 侧修复属功能修复（误导文案清理），非观感改动，可入提审包。

**B3【阻塞·同根因汇总】云端后端整体滞后（pre-2026-12-07）**
- 现象: 一次部署对齐 origin/main 可同时解决 B1（jobs/match resume_id）、B2（referral/graph）、`/v1/mbti` 404（母舰→六域之门→叙事域深路径 TSquarePortraitPage 受影响）。`/v1/app-config/jobfair` 404 为 fail-safe 隐藏招聘会专区——**设计如此，非缺陷**。
- 处置: 同 B1 部署；部署后逐项复测（含 mbti 深路径：母舰→六域之门→完成叙事域→T 空间画像渲染）。

### 观感级（归档后续版本，交 T023；提审包不含这些新改动）

**C1【观感】我的 · ProfilePage — 测评报告为「敬请期待」占位**
- 现象: 菜单点击仅 toast「敬请期待」1.5s（route:'' 占位），非死链不崩溃。
- 处置: 归档后续版本（补独立报告页或移除入口）。

**C2【观感】我的 · SettingsPage — release 包暴露本地联调工具 UI**
- 现象: 设置页显示 API 源（编译期已恒云端）+ 本地网关地址输入框（联调工具残留）。
- 处置: 归档后续版本评估隐藏（AGC 审核可能问询但非拒审项）。

**C3【观感】我的页 — 简历计数器上传后偶发瞬态旧值**
- 现象: T016 观察：上传后返回我的页，计数器偶发短暂显示旧值（onPageShow 刷新后 @State 渲染延迟），再次进入正确。
- 处置: 归档后续版本。

**C4【观感→提审前决策项】module.json5 — 声明 LOCATION/APPROXIMATELY_LOCATION 但无可达请求代码**
- 现象: T020 核实：深度匹配段（buildDeepMatchSection 挂空 + lastMatchId 无赋值）为不可达死代码，定位请求在当前构建从不发生；权限声明成为无业务对应的残留，AGC 审核或质疑权限与业务不匹配。
- 处置: **T022 决策执行**——移除 module.json5 两行权限声明（零功能影响：无可达代码请求；属合规风险处置非观感改动）。死代码清理归档 T023（无审核可见性）。

### 信息级（记录备查，无需处置或为产品/运维决策输入）

**I1** AiChatPage 会话不跨实例持久化（每次进入新会话）——产品语义需产品确认。
**I2** `/v1/jobs/parse` 将用户粘贴 JD 持久化进全局职位池（无 DELETE 端点；本次走查测试 JD 已入池 doc `9b11d385-54a0-411c-b190-1e0f64171c74`，内容无害；「解析即发布」语义需产品确认；服务器维护时可清）。
**I3** 职位池 50 条窗口 + 重复/营销岗位占池——数据治理项，非本特性范围。
**I4** 无网异常态不可模拟（见 §三），以统一错误路径证据覆盖。

---

## 三、无网异常态测试限制说明

模拟器环境穷尽以下手段均无法断网:
- `svc wifi/data disable`：模拟器 toybox 无 `svc` 命令。
- `ifconfig eth0 down`：ioctl 8914 Permission denied（shell uid=2000，无 root）。
- `su`：系统无 su；hdc shell 无提权路径。
- 系统设置 app（com.huawei.hmos.settings）：可启动，WLAN 开关仅控 WiFi（模拟器 WiFi 本就 not connected，网络实走 qemu NAT eth0 10.0.2.15/24），关 WLAN 不影响连通。
- guest `/etc/hosts`：不存在该文件；guest DNS 10.0.2.3 为 qemu 内置，Mac 侧 hosts 不可达。
- 无 sudo、无 qemu monitor 端口暴露。

**替代证据**: App 的 ApiClient 对请求失败走统一错误路径——本走查实测 404（referral/graph、mbti）、400（jobs/match、fleet 参数校验）、403（consent_required、jobfair app-config fail-safe 隐藏）、422（grants 幂等）等全部失败模式，页面均优雅降级（错误横幅/友好 toast/fail-safe 隐藏/门禁空态），**零崩溃、零空白页**。网络层失败与 HTTP 错误共用同一 catch→errorMsg 渲染路径，行为一致性由架构保证。真机补充验证（飞行模式）留交上级在真机可用时执行，不阻塞本清单产出。

---

## 四、T022 复测指引（修复后按原路径回归）

1. **B1/B3（部署后）**: 星途 → JD 智能匹配 → 粘贴 JD → 解析 → 选简历 → 开始匹配 → 200 + 结果卡渲染；母舰 → 裂变网络 → 图谱渲染；母舰 → 六域之门 → 叙事域 → T 空间画像。
2. **B2（App 侧修复后）**: 断言 TrustGraphPage 错误态文案 = 资源串 tg_error（不含 "Endpoint"/"not found" 等后端字样），错误横幅 + 重试按钮可见。
3. **C4（决策执行后）**: `atm dump` 核实 LOCATION/APPROXIMATELY_LOCATION 不再出现在权限列表；App 全功能回归无权限弹窗。

---

## 五、T022 修复与复测结果（2026-12-16）

| 项 | 处置 | 复测 | 结论 |
|---|---|---|---|
| **B2** | App 侧修复：`TrustGraphPage.ets` loadGraph 错误分支移除 `resp.error.message` 直出，统一降级资源串 `tg_error`（加载失败，请稍后再试） | 混淆 release 重建（`devecocli build --build-mode release`，零告警）→ 装模拟器 → 母舰 → 裂变网络 → 错误态显示「⚠️ 加载失败，请稍后再试 + 重试」按钮，后端原始文案零泄露。取证 `shots/t022-trustgraph-degraded.jpeg` | ✅ PASS（部署后此页将直接出图谱；当前 404 期降级文案已防误导） |
| **C4** | 决策执行：`module.json5` 移除 `ohos.permission.LOCATION` + `ohos.permission.APPROXIMATELY_LOCATION`（无可达请求代码，AGC 权限-业务匹配风险） | `bm dump -n com.szbolent.planetx` 核实 reqPermissionDetails 仅剩 `DLP_GET_HIDE_STATUS` + `INTERNET`；星途 → JD 智能匹配页面渲染回归正常（JD 输入/解析/选简历/开始匹配全可见、无崩溃无权限弹窗）。死代码清理归档 T023 | ✅ PASS |
| **B1** | 代码级契约核实（部署前能做的全部）：App `startMatch` 发 `{ resume_id, job_description }`（JdMatchPage.ets:245-246）↔ origin/main `jobs_routes.py` `job_match()` 已支持「HarmonyOS 主链路：允许只传 resume_id，服务端按归属校验后取简历全文」（:928-963），job_description 在场即单岗匹配（非 fair mode）——**两侧契约完全一致，部署即恢复** | 待部署后按 §四.1 复测 | ⏸ 部署项：须走 CI/deploy-looma-106.sh 钉版流程部署含 9aad0f3 的 origin/main（生产部署超出本仓库/验证子代理范围，交上级执行）。**未部署前提审不可发版** |
| **B3** | 同 B1 一次部署对齐（referral/graph=11350a0、mbti、jobs/match=9aad0f3 全在 origin/main） | 待部署后按 §四.1 复测 | ⏸ 同 B1 |

**提审包影响评估**: 本轮仅两处改动入包——①TrustGraphPage 错误文案降级（B2 功能修复，误导文案清理）②module.json5 移除两行无用位置权限声明（C4 合规风险处置）。均为阻塞级处置决策，无观感级新改动入包（观感级全部归档 T023）。
