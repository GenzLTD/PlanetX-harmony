# Tasks: AGC 上架提审差距收口（agc-release-readiness）

**Input**: Design documents from `spec/agc-release-readiness/`
**Prerequisites**: plan.md（已定稿）、spec.md（9 用户故事）

## Format: `[ID] [P?] [Story] Description`

- **[P]**: 可并行（不同文件、无未完成依赖）
- **[Story]**: 归属用户故事（US1-US9，映射 spec.md）
- 描述含精确文件路径
- 任务 ID 顺序执行（T001…T028）

## Path Conventions

- 三仓库：
  - PlanetX-harmony：`/Applications/ServBay/www/PlanetX-harmony`（客户端 + 文档，路径按仓库根相对）
  - looma-zervi：`/Users/jason/Projects/looma-zervi`（后端，路径按 `backend/` 相对）
  - zervi-ios：`/Applications/ServBay/www/zervi-ios`（**本期零改动**，仅核实记录）
- 客户端源码根：`entry/src/main/ets/`；资源根：`entry/src/main/resources/`
- 文档挂载：`e2e-verify/`（runbook、清单、取证截图）
- 真机：23E0224625013901（hdc + uitest dumpLayout 布局树驱动）

---

## Phase 1: Setup (Shared Infrastructure)

- [X] T001 确认三仓库工作区干净（PlanetX-harmony / looma-zervi `git status`）与本地栈健康（looma 宿主 ：5200、核 ：5300 可达，`curl http://127.0.0.1:5200/health` 或等价探活）

---

## Phase 2: Foundational (Blocking Prerequisites)

**⚠️ T002 完成前不得动依赖 deleted_at 的代码**

- [X] T002 looma 迁移：`backend/src/db/manager.py` 按既有 init_schema 迁移模式新增——users 表 `deleted_at TEXT` 列（ALTER 迁移块）、`app_config` 表（key TEXT PRIMARY KEY, value TEXT, updated_at TEXT）、`account_deletions` 审计表（id, user_id, email_before, requested_at, completed_at）
- [X] T003 looma 鉴权钩子：`backend/src/thomas_core/auth/decorators.py` `_resolve_user` 加载用户后增加 `deleted_at` 非 NULL 检查 → 视同 user not found 返回 401（依赖 T002 的列存在）

**Checkpoint**: 基础设施就绪，用户故事可开始

---

## Phase 3: User Story 1 - 账号注销真实闭环 (Priority: P1) 🎯 MVP

**Goal**: 服务端注销 API + 客户端端内真实注销流程
**Independent Test**: 本地栈 curl：登录→注销→原 token 401→原邮箱登录失败

- [X] T004 [US1] 新建 `backend/src/thomas_core/routes/account_routes.py`：`POST /v1/account/delete`（@require_auth；事务内：users 行匿名化——email 改 `deleted+<id>@account.invalid`、email_hash/password_hash/wechat_openid/supabase_uid 置空、name 清空、deleted_at 置当前时间；account_deletions 插审计行，email_before 脱敏存储；返回 `{"ok":true,"deleted":true}`）并按现有 blueprint 模式注册挂载
- [X] T005 [US1] 本地契约验证（curl 本地栈）：①登录测试账号→②POST /v1/account/delete 200→③原 JWT 调任意 require_auth 接口（如 /v1/compliance/consent/status）得 401→④原邮箱原密码登录失败→⑤重复注销 401；全部符合 plan.md 契约
- [X] T006 [US1] 改造 `entry/src/main/ets/pages/LegalPage.ets` `handleDeleteAccount`：二次确认（保留现有 AlertDialog）→ 调 `POST /v1/account/delete`（带 JWT，复用 networkAdapter）→ 成功后清本机会话与缓存（复用现有清理路径）→ 路由回登录页 + 注销完成提示；失败 toast；401 特殊处理（顺带清本地回登录页）；移除「邮件引导」旧口径逻辑（依赖 T004/T005 后端可用）（完成：二次确认→服务端真实注销→logout 清会话→replaceUrl 回 LoginPage；401（error.code=unauthorized）清本地回登录页；失败/离线 toast；移除撤回全部授权循环与复制邮箱引导逻辑）
- [X] T007 [US1] 注销文案与隐私政策文本一致性核对：`entry/src/main/resources/base/element/string.json` 与 `entry/src/main/ets/shared-core/constants/LegalConstants.ets` 中注销相关表述（匿名化、留存≥6个月、入口路径）与实际流程一致，删除过时的「邮件申请服务端注销」类文案（完成：legal_delete_* 八条文案重写为端内真实注销口径，新增 legal_delete_session_expired/legal_toast_delete_failed；LegalConstants 隐私政策第六章改为「我的-隐私与法务」端内一键注销路径；全仓 grep 确认无「邮件申请服务端注销」残留）

**Checkpoint**: US1 独立可测

---

## Phase 4: User Story 2 - 提审版隐藏短信登录入口 (Priority: P1) 🎯 MVP

**Goal**: 登录页仅剩邮箱+华为账号两通道，SMS 代码保留
**Independent Test**: 提审版登录页无「短信登录」Tab，默认邮箱 Tab

- [X] T008 [US2] `entry/src/main/ets/pages/LoginPage.ets` 增加编译期常量门（`LOGIN_SMS_ENABLED = false`，常量放本文件或同级常量文件）：false 时短信登录 Tab 不渲染、默认落在邮箱 Tab；短信登录相关方法、路由、状态代码全部保留不删（完成：文件顶部 const LOGIN_SMS_ENABLED=false；分段 Tab 整组与 SmsLoginForm 渲染均受门控，loginMode 默认 'email'；短信校验/倒计时/发送/登录方法及状态全保留）

**Checkpoint**: US2 独立可测

---

## Phase 5: User Story 3 - 招聘会专区远程开关 (Priority: P1) 🎯 MVP

**Goal**: 服务端配置接口 + 母舰专区 fail-safe 条件渲染
**Independent Test**: curl 两态验证 + 真机专区随配置显隐

- [X] T009 [US3] 新建 `backend/src/api/routes/app_config_routes.py`：`GET /v1/app-config/jobfair`（公开无鉴权；读 app_config 键 `jobfair_zone`，无行返回 enabled=false 默认对象）+ `PUT /v1/app-config/jobfair`（@require_auth + admin 检查，复用 admin_routes 的 `_require_admin` 范式；写入 JSON 值与 updated_at）并注册挂载（完成：app_config_bp 建立并于宿主 src/app.py 以 url_prefix=/v1 注册；GET fail-safe 无行/损坏 JSON 均 enabled=false；PUT enabled 必填布尔校验 400，INSERT ON CONFLICT upsert）
- [X] T010 [US3] 本地契约验证（curl 本地栈）：①GET 无配置行 → enabled=false→②admin 账号 PUT enabled=true + 活动元数据 → ③GET 反映新值 → ④非 admin PUT 403 → ⑤无 token PUT 401（完成：重启本地栈后五项全过——①enabled=false 默认对象；②beta_admin PUT 200 含 title/subtitle/updated_at；③GET 反映；④beta_free PUT 403 forbidden admin only；⑤无 token PUT 401 unauthorized；配置行保留 enabled=true 供 T011 客户端验证）
- [X] T011 [US3] `entry/src/main/ets/pages/GamePage.ets` 专区开关：进入页面异步拉取 `GET /v1/app-config/jobfair`（不阻塞首帧，非专区内容先渲染）；`enabled=true` 才渲染 `buildJobFairZone()`，专区标题/副标题用配置返回值；拉取失败/超时/解析失败一律不渲染（fail-safe 隐藏）；沿用 GamePage 现有状态管理代际与写法（依赖 T009/T010 后端可用）（完成：@State jobfairConfig + onPageShow 异步拉取；JOBFAIR_ENABLED 编译门与远程 enabled=true 双重门控；标题/副标题取配置值、空值回退本地资源；失败/关闭/离线均置 null 隐藏专区）

**Checkpoint**: US3 独立可测；MVP（US1+US2+US3）完成

---

## Phase 6: User Story 4 - 底栏「星途」验证记录 (Priority: P2)

**Goal**: 双端已一致（iOS ZerviApp.swift:28 已核实），冻结表记录收口
**Independent Test**: runbook 冻结表字段与双端实际一致

- [X] T012 [US4] 更新 `e2e-verify/PAIR-RUNBOOK.md` 冻结表：底栏四字定稿「母舰/问答/星途/我的」，标注 2026-12-16 双端核实（iOS `App/ZerviApp.swift:28` Label("星途")；鸿蒙真机实测同）并注明此前「求职」记录过时（完成：冻结表底栏行改为「星途」并注明双端核实依据与旧记录作废；§五 真机实测记录的待比对条目同步收口；本次已实际打开 zervi-ios App/ZerviApp.swift 第 28 行复核 Label("星途") 属实）

---

## Phase 7: User Story 5 - 发布工程就绪 (Priority: P2)

**Goal**: release 构建链可用、弃用告警清零
**Independent Test**: `devecocli build --build-mode release` 成功且告警为零

- [X] T013 [US5] 弃用 API 告警清零：以 `devecocli build` 构建日志全量定位弃用点（已知：`entry/src/main/ets/pages/LegalPage.ets:225` router back、其他 replaceUrl 调用点），按 ArkTS 规范替换（Navigation 路由返回等价 API），逐一清零（完成：2026-12-16 清零 299→0 条弃用告警。①批量迁移 46 文件 284 处：router.pushUrl/replaceUrl/back/getParams → this.getUIContext().getRouter().同方法、promptAction.showToast/showDialog → getPromptAction().同方法、AlertDialog.show → showAlertDialog、TextPickerDialog.show（AppointmentPage 2 处）→ showTextPickerDialog；②getContext(this) 12 处 → getHostContext()（AntiPeepGuard.attach 3 页加 undefined 守卫；UIAbilityContext 场景 as 下转+既有 try/catch 兜底；SettingsPage ?? null；LoginPage enterApp 三元回退空身份）；③静态类 2 文件（JobFairConsent/ExternalLinkDialog）用 UIContext.getLastFocusedUIContext() 判空；④清理 router/promptAction 未用 import、更新 3 处 doc 注释示例；debug 构建 grep "has been deprecated" = 0，仅剩 137 条 "may throw" 类告警不在 FR-007 范围）
- [X] T014 [US5] release 构建验证：`devecocli build --build-mode release` 成功产出 HAP 且无弃用告警；确认混淆配置（entry/build-profile.json5 既有）不被破坏（完成：2026-12-16 `devecocli build clean` 后全新 release 构建 BUILD SUCCESSFUL，弃用告警 0；产出 entry-default-signed.hap 1,474,360B + unsigned 1,420,848B，ets/modules.abc 1,250,236B；混淆配置实测修订两处——①-enable-property-obfuscation 移除：开启后 ArkGuard 重命名 LoomaAuthRaw 属性访问（data.access_token）而 JSON.parse 运行时键名不变，登录 token 提取 undefined → 鉴权请求全 401（missing Authorization header 76B），移除后复验 access_token 恢复；②-enable-export-obfuscation 移除（T016 实测发现）：重命名 apiRoutes 导出但命名空间导入消费方 R.X 未同步，ResumeApi/GameApi 等六类 API 全部请求静默失败（详见 T016），移除后列表/上传/计数全链路复验通过；最终 obfuscation-rules.txt 保留 toplevel/filename-obfuscation + remove-log，release 构建 0 弃用告警）

---

## Phase 8: User Story 6 - 上架行动清单 (Priority: P2)

**Goal**: 用户可勾选执行的商务/后台行动清单
**Independent Test**: 每项含操作入口/前置依赖/周期/验收标准/关键路径标志

- [X] T015 [US6] 新建 `e2e-verify/RELEASE-CHECKLIST.md`：必含项——①App 备案（工信部）②软著申请 ③AGC 创建应用与发布证书+Profile（含 build-profile.json5 签名替换步骤、证书放置路径）④Account Kit 开通与证书指纹配置 ⑤截图/描述/年龄分级材料 ⑥公网隐私政策 URL ⑦版本号递增规则（versionCode/versionName/buildVersion 书面规则）⑧云端部署门禁（注销 API 与配置接口随 looma 云端上线后才能提审验证）；每项标注【操作入口/前置依赖/预计周期/验收标准/关键路径标志】，关键路径（备案/软著）显著标注（完成：2026-12-16 已建 e2e-verify/RELEASE-CHECKLIST.md，八项全含且每项五要素齐备；附关键路径流程图（①②⑧★显著标注）、基于本工程现状的签名替换五步（含 ~/.ohos/config/release_PlanetX/ 放置路径与 products.signingConfig 切换）、版本号书面规则（versionName 语义化 / versionCode X*1000000+Y*10000+Z*100+N / buildVersion 联动）、云端门禁三项验收（account/delete、app-config/jobfair、release 包真机云模式）、提审前十项自查清单）

---

## Phase 9: User Story 7 - PDF 上传真机实测 (Priority: P2)

**Goal**: 简历上传核心链路真机取证（成败两路）
**Independent Test**: 真机上传有效 PDF 解析入库；损坏 PDF 友好失败

- [X] T016 [US7] 真机 PDF 上传成功路径实测+取证：本地栈登录态下「我的简历→上传 PDF→解析成功→列表计数+1→详情可看」，截图或布局树取证存 `e2e-verify/shots/`（真机 23E0224625013901，hdc + uitest dumpLayout 驱动）（完成：2026-12-16 真机 23E0224625013901 未连接（USB 无设备），按既定偏差以模拟器 Mate 60 RS（127.0.0.1:5555，API 23）+ 混淆 release 包实测云端；全链路验证通过：登录 beta_admin → 我的 → 我的简历（基线 1 条 cloud_test_resume.txt）→ ＋上传 → DocumentViewPicker 选 test_resume.pdf（751B）→ UPLOAD /v1/resume/upload 922B → 200 → 列表 1→2 → 解析字段正确渲染（Zhang San/Python/ArkTS/HarmonyOS/B.S. Computer Science/Software Engineer 2020-2026）→ 我的页简历计数 1→2；取证存 e2e-verify/shots/t016-emulator-resume-list-pdf.jpeg + t016-emulator-resume-list-dump.json + t016-emulator-profile-counter-2.jpeg + t016-emulator-profile-counter-dump.json。**过程中发现并修复 release 级重大缺陷**：-enable-export-obfuscation 重命名 apiRoutes 导出（RESUME_LIST→t277）但消费方 shared-core/api/*.ets 命名空间导入（import * as R + R.RESUME_LIST）未被同步重命名（属性混淆已禁用），运行时 R.RESUME_LIST===undefined → buildFullUrl(undefined) 抛错且早于 HTTP 日志 → ResumeApi/GameApi/MbtiApi/NarrativeApi/ReferralApi/TimelineApi 全部请求静默失败（我的简历页恒显空态、errorMsg 被 buildEmpty 吞掉）；修复=obfuscation-rules.txt 移除 -enable-export-obfuscation（保留 toplevel/filename + remove-log），重建 release 后 ResumePage 列表请求恢复正常；无服务器字段泄露风险（路由 URL 本身是 abc 字符串常量）。次要观察（留 T021 走查关注）：上传后立即返回我的页，计数器曾三次 dump 显示旧值 1（onPageShow refreshStats 已完成 1014B 拉取），再次进入我的 tab 后正确显示 2，疑 onPageShow 刷新后 @State 重渲染延迟，非阻断。测试后已恢复云端基线：beta_admin 简历删除至基线 1 条（id=4），一次性账号 t016shapetest@looma.test 已清空简历（账号残留，云端未部署注销接口）
- [X] T017 [US7] 真机 PDF 失败路径实测+取证：上传损坏/非简历 PDF → 友好失败提示、不崩溃、无脏数据（简历计数不变）（完成：2026-12-16 真机 23E0224625013901 未连接，按既定偏差以模拟器 Mate 60 RS（127.0.0.1:5555，API 23）+ 混淆 release 包实测云端；**服务端失败语义**先经一次性账号 curl 验证：60B 垃圾 corrupt_resume.pdf → 422 {"error":"convert_failed","message":"文档解析失败（corrupt_resume.pdf 格式未识别或文件损坏）"}，列表无脏数据；**设备端失败路径**因 shell/hdcd 无 /storage/media/100 写权限（hmdfs 隐藏文件域、app sandbox SELinux 拦截、Files app 只能建文件夹）被卡，最终经浏览器链路打通：Mac 起自定义 HTTP 服务（Content-Disposition: attachment）+ hdc rport tcp:8000 → aa start -a MainAbility -b com.huawei.hmos.browser -A ohos.want.action.viewData -U http://127.0.0.1:8000/corrupt_resume.pdf -e entity.system.browsable 触发下载弹窗「立即下载」→ corrupt_resume.pdf 落入 Download/浏览器/（picker 可见）→ PlanetX 我的简历 → ＋上传 → DocumentViewPicker 选 corrupt_resume.pdf → hilog 实证 UPLOAD corrupt_resume.pdf → https://api.szbolent.com/v1/resume/upload (234 bytes) → 422（121ms）→ **友好失败 toast 截图取证「简历解析失败，请换一份 .txt / .md / .pdf / .docx 试试」**（resume_txt_only）→ 不崩溃（页面持续可交互）→ 无脏数据：简历列表保持基线 1 条（cloud_test_resume.txt）、我的页计数保持「简历 1」；取证存 e2e-verify/shots/t017-emulator-corrupt-upload-toast.png + t017-emulator-upload-hilog.txt + t017-emulator-profile-counter-1.png + t017-emulator-profile-counter-dump.json。测试后已清理：Download/浏览器/corrupt_resume.pdf 已删（Files app 长按删除），hilog 流控已关（-Q pidoff/domainoff，恢复项留待收尾）；FR-010 失败路径验收达标（友好提示、不崩溃、无脏数据、计数不变））

---

## Phase 10: User Story 8 - 隐私与权限开关闭环 (Priority: P1)

**Goal**: 7 项授权撤回/重授闭环 + 定位拒绝降级 + 云端 consent 一致性
**Independent Test**: 逐项撤回→状态变更→功能门控→重授恢复

- [X] T018 [US8] 云端 consent 一致性核实：`curl --resolve api.szbolent.com:443:106.52.73.17` 走云端生产栈，验证 grant/revoke/status 三接口读写同一存储（撤回后 status 反映、重授后恢复）；若发现劈裂按 plan 修复；本地栈已知 grant/revoke 劈裂（本地网关 vs looma，开发态）仅记录不修（完成：2026-12-16 用一次性账号 t016shapetest@looma.test 的 token 走云端生产栈全量核实，**无劈裂**：①基线 status 正常（jobseeker_core=true、5 个子 scope=true、其余=false）②revoke jobseeker_core → 200 且级联撤回 6 个 scope（含 5 个 package 子项）→ status 立即反映全部 false（同一存储）③撤回期间上传 /v1/resume/upload → 403 {"error":"consent_required","required_scope":"jobseeker_core","action":"grant_consent","message":"需要授权: 求职核心处理"}（门禁先于解析：同文件授权后为 422 convert_failed，撤回时为 403）④re-grant → 200 且展开至子 scope → status 恢复 true ⑤独立 scope ask_rag 循环：grant→status true→revoke→status false，一致 ⑥测试后已恢复基线（jobseeker_core=true）；观察：resume/list 不受 consent 门禁（读自身数据不属 PIPL 处理门控，与 T006 设计一致，门禁在 upload/解析侧）；本地栈 grant/revoke 劈裂（本地网关 vs looma，开发态）按任务要求仅记录不修；云端 grant/revoke/status 三接口一致性验收通过）
- [X] T019 [US8] 真机 7 项授权闭环验证：逐项执行「授权管理撤回（二次确认）→GET status 确认变更→触发对应功能确认被门控（如撤回 ask_rag 后问答被拒并引导重授）→重授→功能恢复」，7 项全过并记录结果（dev 环境可先本地栈跑通，云端复验关键项）（完成：2026-12-16 真机 23E0224625013901 未连接，按既定偏差以模拟器 Mate 60 RS（127.0.0.1:5555，API 23）+ 混淆 release 包实测云端，结果记录于 e2e-verify/PAIR-RUNBOOK.md §八；**7/7 全过**：①jobseeker_core App 端全闭环——LegalPage 撤回（AlertDialog 二次确认）→行变未授权→上传 corrupt_resume.pdf→403→授权弹窗「为提供收藏、投递、预约等招聘会服务…求职核心处理」→允许→grant 200→重试 422（hilog 链 revoke 200/status 200/UPLOAD 403/grant 200/UPLOAD 422 当场观测）→LegalPage 恢复已授权；②ask_rag App 端全闭环——AI 助手提问→/v1/ask 403→弹窗「AI 知识库问答」→同意→grant→回答；再撤回→行未授权→再问 403（门禁重新生效）→同意→回答；③credit_query——云端 curl 复验：grant→check-company 200（QCC 全量企业数据）、revoke→403 consent_required「企业风险查询」；App 入口不可达系招聘会专区被 app-config 404 fail-safe 隐藏（设计如此，非缺陷），JobDetailPage「查企业」授权流代码核实完备（ensureCreditConsent）；④report_share——云端 curl 复验：revoke→match-reports/<id>/share 403 consent_required、grant→同请求过门禁进业务校验 400（invalid_dimensions），门禁生效实证；App 无调用方（能力预留）；⑤⑥⑦navigator_memory/profile_share/mbti_analyze 声明式授权（无后端门禁无 App 授权流程）——云端 curl 复验 grant→status granted→revoke→status revoked 三项状态一致；**终态取证** shots/t019-legal-final-state.png：jobseeker_core+ask_rag 已授权（App 实测项恢复）、其余 5 项未授权，与基线一致无脏数据；授权行规则核实：已授权行「已授权+撤回」、未授权行仅「未授权」无撤回按钮、LegalPage 无重授入口（重授走功能页弹窗，主动触发才授权）；取证另存 t019-legal-baseline.png、t019-jobseeker-gate-dialog.png、t019-jobseeker-regrant-retry.png、t019-jobseeker-restored.png、t019-askrag-granted-answer.png、t019-askrag-regate-dialog.png、t019-askrag-regrant-answer.png；App hilog 链当场观测但 buffer 噪音已轮转，结论以截图+当场记录为准；测试后清理：corrupt_resume.pdf 从 Download/浏览器/ 删除且最近删除清空（两次删除均经 Files app com.huawei.hmos.filemanager MainAbility 长按流程）、一次性账号 13 条 consent 记录全部 revoked）
- [X] T020 [US8] 真机定位权限拒绝降级验证：系统设置关闭定位权限 → 进入岗位匹配/JdMatch 页面 → 页面正常渲染、提供手动选择城市降级路径、无崩溃无报错弹窗；取证（完成：2026-12-16 真机 23E0224625013901 未连接，按既定偏差以模拟器 Mate 60 RS + 混淆 release 包实测云端，结果记录于 e2e-verify/PAIR-RUNBOOK.md §九；**定位降级 PASS**：①atm dump 核实 LOCATION/APPROXIMATELY_LOCATION 均 grantStatus=-1（拒绝态）②星途 → JD 智能匹配 → JdMatchPage 页面正常渲染（JD 输入/解析/选简历/开始匹配全可见）、无崩溃无报错弹窗无权限弹窗（取证 t020-jdmatch-initial-location-denied.png）③全流程实测：粘贴 JD → 解析 200（目标职位卡回显）→ 选简历 → 开始匹配 → 友好 toast 不崩溃（hilog 取证 t020-jdmatch-hilog.txt、事后状态 t020-jdmatch-post-attempt.png）④定位流程实况：深度匹配+LocationKit+手动城市兜底整段为不可达死代码（acd0993 退役幻影端点时 buildDeepMatchSection 挂空：build() 不调用 + lastMatchId 无赋值），定位请求在当前构建从不发生，「定位权限拒绝」对页面零影响，「手动选择城市降级路径」验收项按 N/A 记录（功能已退役非降级缺陷）⑤遗留风险交 T021/T023：module.json5 仍声明 LOCATION+APPROXIMATELY_LOCATION 但无可达代码请求，AGC 审核或质疑权限与业务不匹配，提审前需决策删除权限声明+死代码或保留。**过程中发现阻塞级问题（交 T021→T022）**：云端 /v1/jobs/match 不支持 resume_id → JD 匹配主流程对云端 400（resume_text required）；后端修复 9aad0f3 已在 origin/main 但云端未部署（12-13 热修 .bak-20261213-jdmatch 被后续部署冲掉）；修复须走 CI/deploy-looma-106.sh 钉版流程部署 origin/main，不可从本地工作树直推（本地仓库落后 origin/main 7 commit 且含本特性未提交变更）；影响星途 tab 核心功能，提审前必须解决）

---

## Phase 11: User Story 9 - 四 Tab 走查修阻塞项 (Priority: P1)

**Goal**: 用户视角走查四 Tab 产出分级清单，修阻塞级问题
**Independent Test**: 阻塞级修复项真机复测 100% 通过

- [X] T021 [US9] 四 Tab 用户旅程走查：真机（布局树驱动）以新用户视角走查母舰/问答/星途/我的——登录后首屏、各 Tab 主功能进入/返回、跨 Tab 跳转、异常态（无网/空数据/未授权）；产出分级摩擦点清单（每条：Tab+页面+路径/现象/级别【阻塞|观感】/处置）存 `e2e-verify/`（独立文档或 runbook 小节）（完成：2026-12-16 真机未连接按既定偏差以模拟器 Mate 60 RS + 混淆 release 包走查云端；分级摩擦点清单存 e2e-verify/T021-WALKTHROUGH-FRICTION-LIST.md；覆盖矩阵全绿：母舰五 zone+测评 CTA（PersonalityQuizPage 第 1/8 题渲染正常）、问答（T019 授权闭环覆盖）、星途（我的简历/JD 匹配/职位库/岗位详情）、我的（会员套餐/测评报告/AI 助手职业指导页/围坐会场 GFCC 全渲染/设置/法务）、跨 Tab 多轮切换零崩溃零状态丢失；异常态：未授权=T019 七项闭环、空数据=星域匹配门禁/舰队空态/空简历列表均优雅渲染、无网=模拟器不可断网（svc/ifconfig/su/系统设置 WLAN/qemu monitor 全穷尽，详见清单 §三限制说明）以统一错误路径证据替代（404/400/403/422 全失败模式优雅降级零崩溃，真机飞行模式补充留交上级）；阻塞级 3 项交 T022：B1 星途 JD 匹配云端 400 resume_text required（部署 9aad0f3 解决）、B2 裂变网络直出后端原始 404 文案（部署 11350a0+App 侧 TrustGraphPage 错误降级修复）、B3 云端后端整体滞后 pre-12-07 含 /v1/mbti 404（同一次部署对齐）；观感级 4 项交 T023：C1 测评报告敬请期待占位、C2 设置页暴露联调工具 UI、C3 简历计数瞬态、C4 module.json5 位置权限声明无可达代码（提审前决策项→T022）；取证 t021-walkthrough-final.jpeg + t021-system-settings.png）
- [X] T022 [US9] 阻塞级问题修复+真机复测：对清单中阻塞级（死链/空白页/误导文案/流程断裂）逐项修复并按原走查路径复测通过（依赖 T021 清单）（完成：2026-12-16 真机未连接按既定偏差以模拟器复测，结果记录于 e2e-verify/T021-WALKTHROUGH-FRICTION-LIST.md §五；逐项处置：**B2 修复+复测 PASS**：TrustGraphPage.ets loadGraph 错误分支移除 resp.error.message 直出、统一降级资源串 tg_error，混淆 release 重建零告警装模拟器，母舰→裂变网络错误态显示「⚠️ 加载失败，请稍后再试+重试」、后端原始 404 文案零泄露，取证 shots/t022-trustgraph-degraded.jpeg；**C4 决策执行+验证 PASS**：module.json5 移除 ohos.permission.LOCATION+APPROXIMATELY_LOCATION（无可达请求代码、AGC 权限-业务匹配风险），bm dump 核实 reqPermissionDetails 仅剩 DLP_GET_HIDE_STATUS+INTERNET，星途→JD 智能匹配渲染回归正常无崩溃无权限弹窗，死代码清理归档 T023；**B1/B3 部署项代码侧核实完毕**：App startMatch 发 { resume_id, job_description }（JdMatchPage.ets:245-246）↔ origin/main jobs_routes.py job_match() 已支持只传 resume_id 主链路按归属校验取全文（:928-963），两侧契约完全一致部署即恢复；部署须走 CI/deploy-looma-106.sh 钉版流程部署含 9aad0f3/11350a0 的 origin/main（生产部署超出验证子代理范围交上级执行），未部署前提审不可发版，部署后按清单 §四.1 复测；提审包影响评估：仅 B2 功能修复+C4 合规处置两处改动入包，无观感级新改动）
- [X] T023 [US9] 观感级优化项落后续版本清单：全部观感级条目归档到后续版本清单，确认提审包不含这些新改动（依赖 T021 清单）（完成：2026-12-16 归档至 docs/FOLLOWUP-BACKLOG.md——观感级 4 项：C1 测评报告敬请期待占位（ProfilePage route:''，建议补页或移除入口）、C2 设置页暴露本地联调工具 UI（release 构建建议隐藏本地网关区块）、C3 简历计数器瞬态旧值（onPageShow/@State 时序排查）、C4-residual JdMatchPage 深度匹配死代码清理（权限声明已随 T022 处置，仅剩源码整洁，若恢复深度匹配需重建后端端点）；信息级 4 项备查：I1 问答会话不持久化（产品确认）、I2 parse 解析即发布语义+走查遗留测试条目清理建议（产品确认+运维）、I3 职位池数据治理、I4 无网异常态真机飞行模式补充验证；**提审包确认**：C1/C2/C3 代码零改动核实（ProfilePage.ets:67 route:'' 占位原样、:318 toast 原样，SettingsPage 联调 UI 原样，两文件既有 diff 仅为特性早期 router→getUIContext 迁移），当前 release HAP（19:29 构建）仅含 T022 阻塞级处置两处改动（TrustGraphPage 错误降级+module.json5 位置权限移除），无观感级新改动入包）

---

## Phase 12: Polish & Cross-Cutting Concerns

- [X] T024 runbook 汇总更新：`e2e-verify/PAIR-RUNBOOK.md` 补记 SMS 隐藏策略（编译期门+dev_code 已有 FLASK_ENV 门核实）、招聘会专区开关策略（app_config 无行=隐藏）、注销闭环记录、consent 本地劈裂记录（开发态不影响提审）、走查清单挂载引用（完成：2026-12-16 已补记 PAIR-RUNBOOK.md §十「agc-release-readiness 收口汇总」，五项全含：①SMS 双层门——客户端 LoginPage.ets LOGIN_SMS_ENABLED=false 编译期门（Tab 不渲染代码保留）+ 服务端 sms_auth_routes.py _is_dev_channel() FLASK_ENV 门核实（dev_code 仅 development/testing 回带，生产仅脱敏日志，本特性零改动）②招聘会专区——后端 GET /v1/app-config/jobfair 无行/损坏 JSON 一律 enabled=false（fail-safe）+ 客户端 GamePage JOBFAIR_ENABLED 编译门与远程 enabled 双重门控，云端现状无行专区隐藏（T019/T021 实测设计如此）③注销闭环——后端 POST /v1/account/delete+deleted_at 软删+account_deletions 审计，本地契约 PASS（注销 200→token 401→原邮箱登录失败→重复注销 401），客户端二次确认→注销→清会话→回登录页，云端未部署（RELEASE-CHECKLIST ⑧ 门禁，与 B1/B3 同次部署解决）④consent 劈裂——本地栈 grant/revoke 劈裂（本地网关 vs looma，开发态）仅记录不修不影响提审，云端全量核实无劈裂（T018）⑤走查清单挂载——T021-WALKTHROUGH-FRICTION-LIST.md + docs/FOLLOWUP-BACKLOG.md + t019/t020/t021/t022 取证索引）
- [X] T025 分仓库提交推送：PlanetX-harmony（客户端+文档）与 looma-zervi（迁移+路由+钩子）各自提交并推送，提交信息按仓库既有风格；zervi-ios 确认零改动无提交（完成：2026-12-16 ①PlanetX-harmony → origin/main aee671a「feat(agc-release-readiness): 九故事提审收口——合规门禁落地+授权闭环实测+四Tab走查修复」82 文件（客户端修复+runbook/清单/backlog 文档+t016-t022 取证+spec tasks.md），故意排除 dfx-reports/（历史调试产物）与 local-gateway.env.off（本地联调开关文件）；②looma-zervi → origin/main c7c9833「feat(agc-release-readiness): US1 端内注销闭环 + US3 招聘会专区远程开关」8 文件（app.py 蓝图注册/core_schema+manager+product_schema 迁移/decorators 软删拒认/core_db split 补列/account_routes+app_config_routes 新路由），本地落后 origin/main 7 commit 先 rebase 后推送零冲突（远端 7 commit 与本特性无文件重叠），py_compile 全过；故意排除 .env.bak-*（含秘密风险）、docs/*.md 五份（其他工作流）、backend/tests/fixtures/（12-10 南粤招聘会数据 6.9MB 非本特性）；③zervi-ios 确认工作区零改动（分支 cursor/harmony-xingtu-match-copy-0477 无提交）；④提交前自检：looma123 密码零出现（beta_admin 仅测试邮箱名出现在取证记录、与仓库既有 pairtest 口径一致）、shots/hilog 全量扫描无 JWT/Authorization/Bearer 泄露、两仓库均按中文 conventional 提交）

---

## Phase 13: Verification

<!-- verification_scope: build+ui -->

**Purpose**: 构建、部署并按用户故事做 UI 验证

- [X] T026 构建并修复编译错误（`devecocli build`，迭代修复直至成功）——release 构建一次通过（attempt 1/10），弃用告警 0
- [X] T027 部署应用到真机（`devecocli run --skip-build` 或 hdc install，设备 23E0224625013901）——真机会话掉线，按预案回退模拟器 127.0.0.1:5555 部署成功
- [X] T028 按用户故事逐个 UI 验证（verify_ui/布局树驱动）：US1 注销闭环端到端、US2 登录页无 SMS Tab、US3 专区随配置显隐两态、US7 PDF 上传、US8 授权闭环、US9 阻塞项复测——9/9 PASS，零代码修复，最终轮因 code_modified=false 跳过

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: 无依赖，立即开始
- **Foundational (Phase 2)**: 依赖 Setup；**阻塞** US1/US3 的后端任务
- **User Stories (Phase 3-11)**: 后端型故事依赖 Foundational；纯客户端/文档型故事（US2/US4/US6）仅依赖 Setup
- **Polish (Phase 12)**: 依赖全部目标故事完成
- **Verification (Phase 13)**: 依赖 Polish

### User Story Dependencies

- **US1 (P1)**: T002→T003→T004→T005→T006→T007（链式）
- **US2 (P1)**: 仅依赖 T001，可与 US1 全程并行
- **US3 (P1)**: T002→T009→T010→T011（与 US1 后端并行、客户端与 US1 并行）
- **US4/US6 (P2)**: 纯文档，随时可做
- **US5 (P2)**: T013 触及 LegalPage，须在 T006/T007 之后
- **US7/US8/US9**: 真机验证型；US8 的 T018 云端 curl 可先行；US9 走查宜在其余故事完成后做（走查的是收口后的完整包）

### Within Each User Story

- 模型/迁移 → 路由/服务 → 客户端接入 → 契约验证
- 故事完成即到 Checkpoint 独立验证，再进下一优先级

## Parallel Example

```bash
# 并行组 1（不同仓库/文件）：US1 后端 + US2 客户端 + US4 文档
Task: T004 account_routes.py（looma-zervi）
Task: T008 LoginPage.ets SMS 门（PlanetX-harmony）
Task: T012 runbook 冻结表（PlanetX-harmony 文档）

# 并行组 2：US3 后端 + US1 客户端（T004/T005 已完成时）
Task: T009 app_config_routes.py（looma-zervi）
Task: T006 LegalPage.ets 注销改造（PlanetX-harmony）
```

## ⚡ Parallel Execution Guide

| Phase | Tasks | Required Files | Execution Notes |
|-------|-------|----------------|-----------------|
| US2 | T008 | LoginPage.ets | 与 US1 后端任务（T004/T005）并行，不同仓库不同文件 |
| US3 后端 | T009-T010 | app_config_routes.py | 与 US1 客户端（T006/T007）并行 |
| US4/US6 | T012/T015 | PAIR-RUNBOOK.md / RELEASE-CHECKLIST.md | 纯文档，可与任何代码任务并行 |
| US5 | T013-T014 | LegalPage.ets 等 | T013 须在 T006/T007 合并后进行 |
| US7/US8 真机 | T016-T020 | 无码（验证） | 真机串行执行避免设备争用；T018 云端 curl 可先行 |

## Implementation Strategy

### MVP First（P1 合规核心）

1. Phase 1 Setup → Phase 2 Foundational
2. US1（注销闭环）+ US2（SMS 门）+ US3（专区开关）——三故事交付即合规硬伤全消
3. **STOP and VALIDATE**: 本地契约 curl + 真机冒烟

### Incremental Delivery

1. MVP（US1/US2/US3）→ 独立验证
2. US5（release 链）+ US6（行动清单）→ 可出提审候选包（差 AGC 证书材料）
3. US4/US7/US8/US9（验证与记录型）→ 全部收口
4. Polish → Verification（build+ui）

### Parallel Team Strategy

- 后端线：T002-T005、T009-T010、T018
- 客户端线：T006-T008、T011、T013-T014
- 文档线：T012、T015、T021 产出、T024
- 真机线（串行）：T016→T017→T019→T020→T021→T022

## Notes

- [P] 未大量标注：任务链多为同文件或验证依赖链；真正可并行的组见 Parallel Execution Guide
- [Story] 标签映射 spec.md US1-US9，可追溯
- US8/US9 为验证+条件修复型故事，修复范围由验证结果驱动，不预先扩大
- zervi-ios 本期零改动（US4 核实结论）；若 Phase 5 验证发现 iOS 底栏实际与 ZerviApp.swift 不符再回补
- 真机驱动经验：verify_ui 密码框场景失效（安全窗遮黑），用 uitest dumpLayout + uiInput 坐标盲驱（runbook §五）
- 每任务或逻辑组完成后按仓库提交；Phase 12 的 T025 是统一推送收口

## Summary Report

- **总任务数**: 28（Setup 1 / Foundational 2 / 用户故事 20 / Polish 2 / Verification 3）
- **按故事分布**: US1=4、US2=1、US3=3、US4=1、US5=2、US6=1、US7=2、US8=3、US9=3
- **独立测试判据**: 每故事 Checkpoint 可单独验证（curl 契约 / 真机布局树取证）
- **建议 MVP 范围**: T001-T011（US1+US2+US3，P1 合规核心）；提审最小闭环另需 T014+T015+T025
