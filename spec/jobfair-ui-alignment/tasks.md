# Tasks: jobfair-ui-alignment（招聘会对标适配）

**Input**: Design documents from `spec/jobfair-ui-alignment/`（spec.md + plan.md）  
**Verification scope**: build + UI 验证（Phase 3 选择已记录）  
**双仓说明**: 鸿蒙端路径相对 `/Applications/ServBay/www/PlanetX-harmony`；后端路径相对 `/Applications/ServBay/www/looma-zervi-dev`

## Format: `[ID] [P?] [Story] Description`

- **[P]**: 可并行（不同文件、无未完成依赖）
- **[Story]**: 对应 spec.md 用户故事（US1-US14）
- 所有任务含具体文件路径

## Path Conventions

- 鸿蒙端（主仓库）：路径相对 `/Applications/ServBay/www/PlanetX-harmony`（如 `entry/src/main/ets/pages/`）
- 后端仓库：路径相对 `/Applications/ServBay/www/looma-zervi-dev`（如 `backend/src/api/routes/`），任务描述中已写绝对路径
- 页面注册：所有新页面统一注册进 `entry/src/main/resources/base/profile/main_pages.json`
- 静态资源：置于 `entry/src/main/resources/base/media/`，不放入 ets 目录

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: 双仓共享基建：文案资源、静态内容、端点常量、后端 schema、媒体资源

- [X] T001 [P] 新增对标页面全部文案 i18n 资源（登录/岗位/企业/简历/确认服务/预约/场馆/政策/我的等，中文基准，沿 `$r('app.string.*)` 体系），文件：entry/src/main/resources/base/element/string.json（及 zh 目录若有）
- [X] T002 [P] 创建静态内容与跳链配置位模块（21 地市人才政策数据、场馆分区标签、跳链目标清单——URL 全部空串占位、职业指导快捷问题文案），文件：entry/src/main/ets/common/JobFairContent.ets
- [X] T003 [P] 扩展端点常量：新增 SMS 登录/企业/收藏/在线简历/评分/预约/服务记录/反馈端点（对照 plan.md 契约表），文件：entry/src/main/ets/shared-core/api/endpoints.ts
- [X] T004 [P] 后端 schema 扩展：新增 8 张表（sms_code_sessions/companies/favorites/online_resumes/appointment_sessions/appointment_records/service_records/feedback，含 UNIQUE 幂等约束与索引），文件：/Applications/ServBay/www/looma-zervi-dev/backend/src/db/product_schema.sql
- [X] T005 [P] 新增静态媒体资源：场馆 1/2 号馆平面图、分区示意、占位二维码（可占位图，后续替换），文件：entry/src/main/resources/base/media/

**Checkpoint**: 基础资源就绪，组件与故事开发可开始

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: 前端共享组件，所有用户故事 UI 的前置依赖

**⚠️ CRITICAL**: 用户故事开发须在本阶段完成后开始

- [X] T006 [P] 创建线上线下参会计数筛选胶囊组件（对标 704/705：两枚计数胶囊互斥切换），文件：entry/src/main/ets/components/FilterChips.ets
- [X] T007 [P] 创建空状态组件（回形针/无收藏/无记录等场景，图标+文案+引导按钮），文件：entry/src/main/ets/components/EmptyState.ets
- [X] T008 [P] 创建跳链确认弹窗组件（对标 702/703：「即将打开“XX”」+ 取消/允许；URL 未配置时提示「链接配置中」；禁止硬编码 URL，读 JobFairContent 配置位），文件：entry/src/main/ets/components/ExternalLinkDialog.ets
- [X] T009 [P] 创建岗位卡片组件（对标 705：职位名/薪资/企业/标签 + 企业位置/收藏/投递简历操作，收藏态与已投递态视觉反馈），文件：entry/src/main/ets/components/JobCard.ets
- [X] T010 [P] 创建企业卡片组件（对标 704：首字图标/企业名/行业城市标签/展位岗位信息/收藏/位置操作），文件：entry/src/main/ets/components/CompanyCard.ets

**Checkpoint**: 共享组件就绪，全部用户故事可并行展开

---

## Phase 3: User Story 1 - 短信验证码登录 (Priority: P1) 🎯 MVP

**Goal**: 手机号验证码登录/注册全流程，大陆/港澳台身份切换，与既有账号体系互通
**Independent Test**: 本地后端开发通道下发验证码，完成「获取验证码→登录→进母舰/引导页」

- [X] T011 [US1] 后端 SMS 认证路由：send-code（60s 限流、30 分钟有效、重取作废旧码、开发通道下发）+ sms-login（验证校验、首验即注册、与既有账号互通签发 JWT），创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/sms_auth_routes.py 并在 /Applications/ServBay/www/looma-zervi-dev/backend/src/app.py 注册 Blueprint（url_prefix="/v1/auth/sms"）
- [X] T012 [US1] LoginPage 新增短信登录模式（默认）：登录方式分段（短信/邮箱）、大陆/港澳台身份切换、手机号+验证码表单、获取验证码 60s 倒计时与防抖、「验证码30分钟有效，重新获取后旧验证码失效」提示、验证码错误/过期提示、登录成功沿用既有跳转逻辑（无星际身份进 OnboardingPage 否则进母舰），文件：entry/src/main/ets/pages/LoginPage.ets

**Checkpoint**: US1 独立可测（MVP 第一切片）

---

## Phase 4: User Story 2 - 岗位匹配列表 (Priority: P1) 🎯 MVP

**Goal**: 星途 Tab 根页重建为对标 705：搜索/线上线下筛选/岗位卡片/收藏/投递
**Independent Test**: 进入星途 Tab 看到岗位列表，搜索、切换筛选、收藏、投递各操作一次

- [X] T013 [US2] 后端岗位列表扩展：/list 与 /search 增加 attendance 筛选参数与线上线下计数返回，条目增加 attendance/boothNo 字段及当前用户 favorite/applied 状态位（未登录返回 false），文件：/Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/jobs_routes.py
- [X] T014 [US2] HomePage 重建为对标 705 岗位匹配列表：顶部搜索（岗位名称/筛选项 + 筛选/匹配按钮）、FilterChips 计数筛选、JobCard 分页列表、收藏（未登录引导登录）、投递（复用 /v1/application，无简历引导、重复投递提示）、企业位置占位入口，保留 AppTabBar（career Tab），文件：entry/src/main/ets/pages/HomePage.ets

**Checkpoint**: US2 独立可测

---

## Phase 5: User Story 3 - 参会企业列表 (Priority: P1) 🎯 MVP

**Goal**: 对标 704 参会企业：名称/展位号搜索、线上线下筛选、收藏、企业→岗位联动
**Independent Test**: 按展位号 A012 搜索命中、切换筛选、收藏、点企业看岗位列表

- [X] T015 [US3] 后端企业路由：GET /v1/companies（keyword 名称/展位号模糊、attendance 筛选、计数、分页）+ GET /v1/companies/{id}/jobs（企业岗位联动），创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/company_routes.py 并在 app.py 注册 Blueprint（url_prefix="/v1/companies"）
- [X] T016 [US3] 创建参会企业列表页：搜索框（「输入企业名称或展位号，如 A012」）、FilterChips、CompanyCard 分页列表、收藏、企业点击进入该企业岗位列表（复用 US2 列表视图带企业过滤），注册进 entry/src/main/resources/base/profile/main_pages.json，文件：entry/src/main/ets/pages/CompanyListPage.ets

**Checkpoint**: US3 独立可测

---

## Phase 6: User Story 4 - 结构化在线简历 (Priority: P1) 🎯 MVP

**Goal**: 对标 697 在线简历：多板块结构化表单、动态增删、AI 润色、预览导出、清空
**Independent Test**: 填写含工作经历的简历并保存，重进回显，AI 润色一次返回结果

- [X] T017 [US4] 后端在线简历路由：GET/PUT /v1/resume/online（结构化 JSON 文档存取、每用户主简历、last_saved_at），创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/online_resume_routes.py 并在 app.py 注册（挂入既有 resume_bp 或独立 Blueprint，路径 /v1/resume/online）
- [X] T018 [US4] 创建在线简历编辑页：功能标签（评分/优化/匹配/预览导出）、基本信息表单（姓名/手机/邮箱/性别/出生年份/所在城市/最高学历）、工作/项目/教育/证书荣誉四板块动态增删（「+ 添加一段…」）、自我评价等多行文本区、每文本区「AI 润色」（调 /v1/resume/improve，结果确认后替换）、「预览导出」预览视图、「清空全部内容」二次确认、必填校验定位提示，注册进 main_pages.json，文件：entry/src/main/ets/pages/OnlineResumePage.ets

**Checkpoint**: US4 独立可测

---

## Phase 7: User Story 5 - 附件简历 (Priority: P1) 🎯 MVP

**Goal**: 对标 698 附件简历：空状态、PDF/DOCX 上传、列表管理、完善在线简历引导
**Independent Test**: 上传一份 PDF 成功显示记录，删除回到空状态

- [X] T019 [US5] 创建附件简历管理页：空状态（回形针图标+「还没有附件简历」+格式说明）、「上传简历」（复用 /v1/resume/upload，PDF/DOCX 类型与大小校验）、已上传列表（解析状态/查看/删除二次确认/替换）、「完善在线简历」按钮跳转 OnlineResumePage，注册进 main_pages.json，文件：entry/src/main/ets/pages/AttachmentResumePage.ets

**Checkpoint**: US5 独立可测

---

## Phase 8: User Story 6 - 确认服务枢纽 (Priority: P1) 🎯 MVP

**Goal**: 对标 696/699/707：简历来源选择、切换半屏弹层、匹配/评分分流确认
**Independent Test**: 分别发起匹配与评分，各完成一次「选来源→确认开始」

- [X] T020 [US6] 创建确认服务页：标题按服务类型切换（「匹配岗位 · 在线简历」/「简历评分 · 在线简历」）、简历来源卡片（输入来源/状态如「未填写 · 最近保存 —」/切换按钮）、「确认并开始匹配 / 确认并开始评分」主按钮、辅助按钮「查看在线简历 / 查看附件简历」、「切换」弹出底部「选择简历」半屏弹层（bindSheet，含「还没有上传附件简历，可先在「附件简历」中上传」提示）、空简历拦截引导，接受服务类型参数（match|score），注册进 main_pages.json，文件：entry/src/main/ets/pages/ConfirmServicePage.ets

**Checkpoint**: US6 独立可测

---

## Phase 9: User Story 14 - 母舰招聘会服务专区 (Priority: P1) 🎯 MVP

**Goal**: 对标首页功能宫格的入口枢纽：母舰新增「招聘会服务」专区入口卡
**Independent Test**: 母舰可见专区卡且原有布局不变，每个入口直达对应页

- [X] T021 [US14] GamePage 新增「招聘会服务」专区入口卡（参会预约/场馆导览/人才政策/岗位匹配/参会企业直达，未就绪入口占位或隐藏），不改动星际档案/XP/舰队/既有功能入口布局，跳转入口统一预留 ExternalLinkDialog 接入点，文件：entry/src/main/ets/pages/GamePage.ets

**Checkpoint**: P1 全部完成，MVP 达成（SC-003）

---

## Phase 10: User Story 7 - 参会预约 (Priority: P2)

**Goal**: 对标 692 预约系统：类别/身份学籍字段/场次时段/防重复
**Independent Test**: 求职者完整提交一次预约，重进可见已预约态

- [X] T022 [US7] 后端预约路由：GET /v1/appointments/sessions（场次/时段/容量/剩余/截止）+ POST /v1/appointments（报名，UNIQUE 防重复、容量/截止校验、可识别错误码）+ GET /v1/appointments/mine，创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/appointment_routes.py 并在 app.py 注册（url_prefix="/v1/appointments"）
- [X] T023 [US7] 创建参会预约页：参会人员类别单选（求职者/工作人员，字段动态切换）、手机号/姓名/证件类型/证件号码/居住城市/高校名称/学历/专业表单（必填 * 标注、格式校验定位）、场次/时段选择器（满员/截止不可选）、提交成功与已预约态展示，注册进 main_pages.json，文件：entry/src/main/ets/pages/AppointmentPage.ets

**Checkpoint**: US7 独立可测

---

## Phase 11: User Story 8 - 简历评分 & AI 优化 (Priority: P2)

**Goal**: 对标 699：评分/优化分段、基于所选简历来源返回结果
**Independent Test**: 用已填写在线简历完成一次评分并查看结果页

- [X] T024 [US8] 后端评分端点：POST /v1/resume/score（source: online|attachment，返回 score/dimensions[]/suggestions[]，空简历返回可识别错误），文件：/Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/online_resume_routes.py（或挂入 resume_routes.py，与 T017 同模块）
- [X] T025 [US8] 创建评分/优化结果页：评分/优化分段切换、评分结果（分值/维度/建议）、优化内容展示（调 /v1/resume/improve）、空简历引导，接受 source 参数，注册进 main_pages.json，文件：entry/src/main/ets/pages/ResumeScorePage.ets

**Checkpoint**: US8 独立可测

---

## Phase 12: User Story 9 - 我的（收藏/记录/反馈聚合） (Priority: P2)

**Goal**: 对标 706：收藏、服务记录、反馈、菜单聚合
**Independent Test**: 收藏过的岗位/企业在我的收藏可见，服务记录与服务反馈各走通一次

- [X] T026 [US9] 后端收藏路由：POST /v1/favorites（幂等切换）+ GET /v1/favorites（fav_type 过滤），创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/favorite_routes.py 并在 app.py 注册（url_prefix="/v1/favorites"）
- [X] T027 [US9] 后端服务记录与反馈路由：GET /v1/service-records（type 过滤、倒序）+ POST /v1/feedback，创建文件 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/service_record_routes.py 与 /Applications/ServBay/www/looma-zervi-dev/backend/src/api/routes/feedback_routes.py 并在 app.py 注册
- [X] T028 [US9] [P] 创建我的收藏页：岗位/企业分类 Tab、列表、取消收藏、跳转详情、空状态，注册进 main_pages.json，文件：entry/src/main/ets/pages/FavoritesPage.ets
- [X] T029 [US9] [P] 创建个人服务记录页：匹配/评分/优化/预约记录倒序列表 + 空状态，注册进 main_pages.json，文件：entry/src/main/ets/pages/ServiceRecordsPage.ets
- [X] T030 [US9] [P] 创建意见反馈页：文本输入（长度校验）+ 提交成功提示 + 空内容拦截，注册进 main_pages.json，文件：entry/src/main/ets/pages/FeedbackPage.ets
- [X] T031 [US9] ProfilePage 菜单扩展：手机号展示与退出登录（二次确认）、新增菜单项（在线简历/附件简历/我的收藏/岗位匹配/简历评分&优化/个人服务记录/意见反馈/隐私政策），文件：entry/src/main/ets/pages/ProfilePage.ets

**Checkpoint**: US9 独立可测

---

## Phase 13: User Story 10 - AI 职业指导 (Priority: P2)

**Goal**: 对标 700：问答 Tab 职业指导会话（开场白/快捷问题/流式回复）
**Independent Test**: 点快捷问题收到流式回复，自由提问一次

- [X] T032 [US10] AiChatPage 新增「职业指导 · AI 职业顾问」会话预设：开场白气泡、快捷问题按钮组（读 JobFairContent，至少 4 个）、点击即发送并流式返回（复用既有 /v1/ask 链路），文件：entry/src/main/ets/pages/AiChatPage.ets

**Checkpoint**: US10 独立可测

---

## Phase 14: User Story 11 - 场馆导览 (Priority: P3)

**Goal**: 对标 694/695：1/2 号馆切换、平面图缩放/全屏、分区标签
**Independent Test**: 切换 2 号馆、双指缩放、进全屏退全屏各一次

- [X] T033 [US11] 创建场馆导览页：1号馆/2号馆切换卡、平面图（静态资源 + 捏合缩放/拖拽手势、缩放比例指示如 100%、全屏模式与「关闭全屏」）、分区标签区（各地市招聘展区/产业专区，点击高亮定位）、企业位置定位占位入口，注册进 main_pages.json，文件：entry/src/main/ets/pages/VenueGuidePage.ets

**Checkpoint**: US11 独立可测

---

## Phase 15: User Story 12 - 人才政策 (Priority: P3)

**Goal**: 对标 701：21 地市政策列表 + 二维码弹窗
**Independent Test**: 列出 21 地市，点击任一城市弹出二维码弹窗

- [X] T034 [US12] 创建人才政策页：头部（TALENT POLICY/广东21个地市人才政策/统计文案）、21 地市列表（左「码」图标/城市名/二维码标识/箭头）、点击弹窗展示该地市二维码（占位资源）、页脚提示，数据读 JobFairContent，注册进 main_pages.json，文件：entry/src/main/ets/pages/TalentPolicyPage.ets

**Checkpoint**: US12 独立可测

---

## Phase 16: User Story 13 - 跳链确认弹窗接入 (Priority: P3)

**Goal**: 对标 702/703：外部跳转确认弹窗在各预留入口生效
**Independent Test**: 任一预留入口触发弹窗，取消不跳转，允许提示「链接配置中」

- [X] T035 [US13] ExternalLinkDialog 接入各预留跳转入口（母舰专区卡、人才政策页、场馆导览相关入口），统一走 JobFairContent 跳链配置位（URL 空串→「链接配置中」提示），涉及文件：entry/src/main/ets/pages/GamePage.ets、entry/src/main/ets/pages/TalentPolicyPage.ets

**Checkpoint**: US13 独立可测，全部 14 个用户故事完成

---

## Phase 17: Polish & Cross-Cutting Concerns

**Purpose**: 跨故事收尾：契约测试、降级体验、文案核对、双仓交付

- [X] T036 后端契约测试：覆盖 plan.md 全部 17 条 REST 契约（含幂等/限流/错误码断言），pytest 全绿，文件：/Applications/ServBay/www/looma-zervi-dev/backend/tests/test_jobfair_contract.py
- [X] T037 降级体验统一检查：全部新页面在新端点 404/未就绪时呈现友好降级态（不白屏不崩溃，FR-061），涉及 Phase 3-16 全部新页面文件
- [X] T038 对标文案与布局核对：对照 dfx-reports/ui-benchmark-analysis/691-707.json 识别稿核对 17 页关键文案与布局元素（SC-001），修正偏差
- [X] T039 联调开关复位与鸿蒙仓收尾：确认 USE_LOCAL_GATEWAY=false、无局域网地址残留，鸿蒙仓库工作区整洁，文件：entry/src/main/ets/shared-core/api/config.ts
- [X] T040 后端仓库提交推送：looma-zervi-dev 本地契约测试绿后 git commit 并 push 远端（gitee，FR-060），仓库：/Applications/ServBay/www/looma-zervi-dev

---

## Phase 18: Verification

<!-- verification_scope: build+ui -->

**Purpose**: 构建、部署与 UI 验证（对标截图逐页比对）

- [x] T041 构建鸿蒙工程并修复全部编译错误（`devecocli build`，迭代修复直至绿），工作目录：/Applications/ServBay/www/PlanetX-harmony
- [x] T042 部署应用到设备/模拟器（`devecocli run --skip-build`）
- [x] T043 运行 UI 验证（verify_ui）：对 14 个用户故事逐页截图比对对标效果（对照 dfx-reports/ui-benchmark-analysis/ 识别稿），记录差异并修复

---

## 📊 Dependency Graph

```mermaid
graph TD
    T001[T001 i18n 资源] --> T012
    T002[T002 JobFairContent] --> T008
    T002 --> T032
    T002 --> T034
    T002 --> T035
    T003[T003 endpoints] --> T012
    T003 --> T014
    T003 --> T016
    T003 --> T018
    T003 --> T020
    T003 --> T023
    T003 --> T025
    T003 --> T028
    T003 --> T029
    T003 --> T030
    T004[T004 后端 schema] --> T011
    T004 --> T015
    T004 --> T017
    T004 --> T022
    T004 --> T026
    T004 --> T027
    T005[T005 媒体资源] --> T033
    T005 --> T034
    T006[T006 FilterChips] --> T014
    T006 --> T016
    T007[T007 EmptyState] --> T019
    T007 --> T028
    T007 --> T029
    T008[T008 ExternalLinkDialog] --> T035
    T009[T009 JobCard] --> T014
    T010[T010 CompanyCard] --> T016
    T011[T011 后端SMS] --> T012
    T013[T013 后端岗位扩展] --> T014
    T015[T015 后端企业] --> T016
    T017[T017 后端在线简历] --> T018
    T017 --> T024
    T024[T024 后端评分] --> T025
    T022[T022 后端预约] --> T023
    T026[T026 后端收藏] --> T028
    T027[T027 后端记录反馈] --> T029
    T027 --> T030
    T018[T018 在线简历页] --> T020
    T019[T019 附件简历页] --> T020
    T020[T020 确认服务页] --> T025
    T014[T014 岗位列表页] --> T021
    T023 --> T021
    T033 --> T021
    T034 --> T021
    T021[T021 母舰专区] --> T035
    T036[T036 契约测试] --> T040
    T037 --> T041
    T038 --> T041
    T039 --> T041
    T041[T041 构建] --> T042[T042 部署]
    T042 --> T043[T043 UI 验证]
```

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: 无依赖，立即开始（T001-T005 全部可并行）
- **Foundational (Phase 2)**: 依赖 Setup；阻塞全部用户故事（T002 → T008）
- **User Stories (Phase 3-16)**: 依赖 Foundational；后端任务依赖 T004 schema；前端页依赖对应组件与端点常量
- **Polish (Phase 17)**: 依赖全部用户故事（T036 依赖全部后端路由；T040 依赖 T036）
- **Verification (Phase 18)**: 依赖 Polish（T041→T042→T043 严格串行）

### User Story Dependencies

- **P1 故事（US1/2/3/4/5/6/14）**: Foundational 后可并行；US6（确认服务）依赖 US4/US5 页面存在；US14 依赖各功能页可跳转
- **P2 故事（US7/8/9/10）**: 各自独立；US8 依赖 US4 的在线简历数据；US9 依赖 US2/US3 的收藏入口与各服务记录写入
- **P3 故事（US11/12/13）**: 各自独立；US13（跳链接入）依赖 US14/US12 页面完成

### Within Each User Story

- 后端路由先行（供前端联调），前端页随后
- 同页面的注册（main_pages.json）随页面任务一起提交，避免集中冲突

## Parallel Example: Phase 1 Setup

```bash
# 以下任务可同时进行（不同文件、零依赖）：
Task: "新增对标页面全部文案 i18n 资源"        # T001 → string.json
Task: "创建静态内容与跳链配置位模块"          # T002 → JobFairContent.ets
Task: "扩展端点常量"                         # T003 → endpoints.ts
Task: "后端 schema 扩展"                     # T004 → product_schema.sql
Task: "新增静态媒体资源"                     # T005 → base/media/

# 后端路由模块并行示例（不同 routes 文件；app.py 注册行需串行合并）：
Task: "后端 SMS 认证路由"                    # T011 → sms_auth_routes.py
Task: "后端企业路由"                         # T015 → company_routes.py
Task: "后端在线简历路由"                     # T017 → online_resume_routes.py
```

## Parallel Execution Guide

| Phase | Tasks | Required Files | Execution Notes |
|-------|-------|----------------|-----------------|
| Setup | T001-T005 | 各自独立文件 | 全部可并行 |
| Foundational | T006-T010 | 各自独立组件文件 | 全部可并行 |
| P1 故事（后端） | T011/T013/T015/T017 | 不同 routes 文件 | 可并行，app.py 注册行串行合并 |
| P1 故事（前端页） | T012/T014/T016/T018/T019/T020 | 不同页面文件 | 组件就绪后并行；T020 依赖 T018/T019 |
| P2 故事 | T022-T032 | 不同文件 | T026/T027 后端可并行（app.py 除外）；T028/T029/T030 前端可并行 |
| P3 故事 | T033-T035 | 不同页面文件 | T035 依赖 T021/T034 完成后接入 |
| Polish | T036-T039 | 测试文件/跨页面 | T036 依赖全部后端故事 |
| Verification | T041-T043 | 构建/部署/UI | 严格串行 |

## Implementation Strategy

### MVP First（P1 七故事）

1. 完成 Phase 1: Setup（T001-T005）
2. 完成 Phase 2: Foundational（T006-T010）
3. 依次完成 Phase 3-9: US1 → US2 → US3 → US4 → US5 → US6 → US14
4. **STOP and VALIDATE**: 逐故事按 Independent Test 验收；SC-003 MVP 达成，可演示
5. 后端 MVP 端点（T011/T013/T015/T017）本地可跑

### Incremental Delivery

1. Setup + Foundational → 基础就绪
2. P1 七故事 → MVP（登录→看岗看企业→备简历→匹配核心链走通）
3. P2 四故事（预约/评分优化/我的/职业指导）→ engagement 闭环
4. P3 三故事（场馆/政策/跳链）→ 现场服务增强
5. Polish（契约测试→降级→文案→双仓提交）→ Verification（构建→部署→UI 验证）

### Parallel Team Strategy

- 后端开发：T004 → 后端路由任务（T011/T013/T015/T017/T022/T024/T026/T027）→ T036 契约测试 → T040 推送
- 前端开发 A：US1/US2/US3（登录与列表线）
- 前端开发 B：US4/US5/US6（简历线）
- 前端开发 C：US9/US11/US12/US13（我的与 P3 线）

## Notes

- [P] 任务 = 不同文件、无未完成依赖；app.py 与 main_pages.json 为共享注册点，并行任务需串行合并注册行
- [USx] 标签映射 spec.md 用户故事，保证故事级独立验收
- 每个用户故事完成后按 Independent Test 独立验证，任意 Checkpoint 可暂停交付
- 后端任务先于同故事前端页完成（本地联调需要）；若后端被阻塞，前端页可按契约先行动对接 mock 响应形状（plan.md 契约表为准）
- 跳链 URL 本期全部留空（FR-003）；场馆/二维码等资源可占位（Assumptions）
- 收工纪律：USE_LOCAL_GATEWAY 复位 false（T039）；后端推送前契约测试必须全绿（T040）

## Summary Report

- **总任务数**: 43（T001-T043）
- **按故事分布**: US1=2, US2=2, US3=2, US4=2, US5=1, US6=1, US7=2, US8=2, US9=6, US10=1, US11=1, US12=1, US13=1, US14=1；Setup=5, Foundational=5, Polish=5, Verification=3
- **并行机会**: Setup 5 任务、Foundational 5 任务、后端路由模块跨故事并行（app.py 注册串行）、前端页面跨故事并行
- **独立测试标准**: 每个用户故事 Phase 含「Independent Test」描述，完成后可单独验收
- **建议 MVP 范围**: Phase 1-9（T001-T021，P1 七故事），达成 SC-003 后即可演示
- **后端交付里程碑**: 全部后端路由完成且 T036 契约测试绿 → T040 提交推送 gitee（FR-060）
