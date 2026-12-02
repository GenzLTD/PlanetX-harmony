# Implementation Plan: jobfair-ui-alignment（招聘会对标适配）

**Input**: Feature specification from `spec/jobfair-ui-alignment/spec.md`

## Summary

将「粤聚英才」招聘会服务 17 页对标进 PlanetX-harmony：保留 4Tab（hub=GamePage / ask=AiChatPage / career=HomePage / profile=ProfilePage，由 `components/AppTabBar.ets` 承载），对标页面以子页面挂载进现有 router 体系；布局/文案/交互严格对标截图（识别稿 `dfx-reports/ui-benchmark-analysis/691-707.json`），视觉沿用星际 BrandTokens。技术路径：鸿蒙端增量改造（V1 状态管理体系保留）+ 后端在 `looma-zervi-dev` 仓库按既有 Blueprint 模式新增缺口端点（短信登录、企业展位、收藏、结构化在线简历、预约、服务记录、反馈），优先复用既有端点（投递 `/v1/application`、优化 `/v1/resume/improve`、评分基础 `/v1/resume/analysis`、岗位 `/v1/jobs/*`）；本地网关联调验证后推送 gitee。

## Technical Context

**Language/Version**: ArkTS（API 12 上下文，随项目 `build-profile.json5`）；后端 Python 3.12 + Flask（SQLite，`backend/src/db/manager.py` + schema SQL）
**Primary Dependencies**: 鸿蒙端：@kit.ArkUI（router/AppTabBar 体系）、现有 platform-adapter / shared-core / tokens/BrandTokens / theme；后端：Flask Blueprint、sqlite3、现有 jwt_handler
**State Management**: 增量改造——保留项目现有 State Management V1（@Entry/@Component/@State/@StorageLink），不迁移 V2，不混用
**Storage**: 鸿蒙端：AppStorage/Preferences（沿现有 GatewayConfig、PrivacyStore 模式）；后端：SQLite（schema_loader 加载 `db/*.sql`）
**Testing**: 后端 pytest（`backend/tests/`，含契约测试先例 `test_application_contract.py`）；鸿蒙端 `devecocli build` + 联调走查；本地联调经 `USE_LOCAL_GATEWAY=true` + SettingsPage 运行时网关
**Target Platform**: HarmonyOS App（本仓库）+ 106 云端 api.szbolent.com（部署源 looma-zervi-dev，gitee: szbenyx/looma-zervi）
**Project Type**: 移动 App（ArkTS）+ 后端 Web 服务（Flask）双仓协同
**Performance Goals**: 列表分页流畅滚动；企业/岗位搜索本地响应 <1s（联调环境）；简历长表单编辑无卡顿
**Constraints**: 106 云端未部署新端点期间 App 全降级不崩溃（FR-061）；跳链 URL 禁止硬编码（FR-003）；既有功能零回归（SC-005）
**Scale/Scope**: 鸿蒙端 16 个页面文件（5 改 11 新）+ 组件与 API 层扩展；后端 7 个新路由模块 + schema 扩展；17 张对标截图全覆盖

## Project Structure

### Documentation (this feature)

```text
spec/jobfair-ui-alignment/
├── spec.md              # 需求规格（Phase 1 产物）
├── plan.md              # 本文件
└── tasks.md             # 任务拆解（Phase 3 产物）
```

### Source Code (repository root: /Applications/ServBay/www/PlanetX-harmony)

```text
entry/src/main/ets/
├── pages/
│   ├── LoginPage.ets             # 改：新增短信验证码登录模式（默认）+ 大陆/港澳台身份切换，保留邮箱登录
│   ├── GamePage.ets              # 改：母舰新增「招聘会服务」专区入口卡（不动档案/XP/舰队主体）
│   ├── HomePage.ets              # 改：星途 Tab 根页重建为对标705岗位匹配列表（搜索/筛选/卡片/收藏/投递/企业位置）
│   ├── AiChatPage.ets            # 改：新增「职业指导」会话预设 + 快捷问题 chips（复用 /v1/ask 流式链路）
│   ├── ProfilePage.ets           # 改：菜单扩展（在线简历/附件简历/我的收藏/岗位匹配/评分优化/服务记录/意见反馈）
│   ├── CompanyListPage.ets       # 新：参会企业列表（对标704：展位号搜索/线上线下筛选/收藏）
│   ├── OnlineResumePage.ets      # 新：在线简历结构化编辑（对标697：多板块动态增删/AI润色/预览导出/清空）
│   ├── AttachmentResumePage.ets  # 新：附件简历管理（对标698：PDF/DOCX上传/空状态/完善在线简历引导）
│   ├── ConfirmServicePage.ets    # 新：确认服务枢纽（对标696/699/707：来源选择/切换半屏弹层/匹配评分优化分流）
│   ├── ResumeScorePage.ets       # 新：简历评分&优化结果页（对标699 评分/优化分段结果）
│   ├── AppointmentPage.ets       # 新：参会预约表单（对标692：类别/身份学籍字段/场次时段）
│   ├── VenueGuidePage.ets        # 新：场馆导览（对标694/695：1/2号馆切换/缩放全屏/分区标签）
│   ├── TalentPolicyPage.ets      # 新：人才政策21地市列表（对标701：静态数据+二维码弹窗占位）
│   ├── FavoritesPage.ets         # 新：我的收藏（岗位/企业分类）
│   ├── ServiceRecordsPage.ets    # 新：个人服务记录（匹配/评分/预约历史）
│   └── FeedbackPage.ets          # 新：意见反馈
├── components/
│   ├── AppTabBar.ets             # 不动（4Tab 保持）
│   ├── JobCard.ets               # 新：岗位卡片（薪资/标签/收藏/投递/企业位置操作）
│   ├── CompanyCard.ets           # 新：企业卡片（展位/行业标签/收藏）
│   ├── FilterChips.ets           # 新：线上线下参会计数筛选胶囊
│   ├── EmptyState.ets            # 新：空状态组件（回形针/无收藏等场景）
│   └── ExternalLinkDialog.ets    # 新：跳链「取消/允许」确认弹窗（URL 配置位）
├── shared-core/api/
│   └── endpoints.ts              # 改：新增 jobfair 域端点常量（SMS/companies/favorites/online-resume/appointments/service-records/feedback）
├── common/ 或 services/
│   └── JobFairContent.ets        # 新：静态内容与跳链配置位（21地市/场馆分区/跳链目标名，URL 留空）
└── tokens/BrandTokens.ets        # 复用（不新增视觉令牌体系）

entry/src/main/resources/
├── base/profile/main_pages.json  # 改：注册 11 个新页面
├── base/media/                   # 新：场馆平面图/分区图/占位二维码等静态资源
└── base/element/string.json 等   # 改：对标文案 i18n 资源（沿 $r('app.string.*') 体系）
```

### Source Code (backend repo: /Applications/ServBay/www/looma-zervi-dev)

```text
backend/src/
├── app.py                          # 改：注册 7 个新 Blueprint
├── api/routes/
│   ├── sms_auth_routes.py          # 新：短信验证码 send-code / sms-login（开发通道下发）
│   ├── company_routes.py           # 新：参会企业列表/展位号检索/企业岗位联动/线上线下计数
│   ├── favorite_routes.py          # 新：收藏/取消收藏/收藏列表（job|company 多态）
│   ├── online_resume_routes.py     # 新：结构化在线简历 CRUD（多板块 JSON 文档）
│   ├── appointment_routes.py       # 新：预约场次/时段查询 + 报名提交（防重复/容量校验）
│   ├── service_record_routes.py    # 新：服务记录聚合（匹配/评分/预约）
│   └── feedback_routes.py          # 新：意见反馈提交
├── db/
│   ├── product_schema.sql          # 改：新增表（sms_code_sessions/companies/favorites/online_resumes/appointment_sessions/appointment_records/service_records/feedback）
│   └── manager.py                  # 改：新增表访问方法（沿既有 row_to_dict 风格）
├── thomas_core/routes/auth_routes.py  # 不改（SMS 走独立 Blueprint，避免动既有 auth）
└── api/routes/
    ├── application_routes.py       # 复用：投递（POST/GET /v1/application）
    ├── resume_routes.py            # 复用：/improve（优化润色）/analysis（评分基础）/upload/parse/list
    └── jobs_routes.py              # 小改：list/search 增加 attendance 筛选参数透传企业线上线下标志

backend/tests/
└── test_jobfair_contract.py       # 新：新端点契约测试（沿 test_application_contract.py 先例）
```

**Structure Decision**: 本计划**遵循两端既有架构，不引入 MVVM 迁移**。鸿蒙端为存量项目增量改造：沿用 pages/ + components/ + shared-core/api/ + platform-adapter/ 的既有分层与 router 导航、V1 状态管理、AppTabBar 4Tab 壳（`AppTabBar.ets` 已定义 hub/ask/career/profile 四 Tab，本特性零改动）；对标页面均为普通 @Entry 页面注册进 main_pages.json，页面内数据调用沿 HomePage 既有模式（networkAdapter.get/post + 响应映射），不新建 viewmodel/ 层——理由：项目无 MVVM 目录先例，页面级状态即可覆盖表单/列表复杂度，遵循「增量工作保留现有架构」规则。后端沿既有 Blueprint + SQLite schema_loader 模式，新路由文件与既有 25 个 routes 文件并列，不动 thomas_core 既有 auth。资源（场馆图、占位二维码、文案）全部置于 `entry/src/main/resources/`，不混入 ets 目录。

## Complexity Tracking

> 无 Constitution 违规项，无需豁免记录。双仓协同（鸿蒙 App + Flask 后端）为本特性固有范围（用户明确要求后端本地适配验证推送），非架构复杂化。

## Research & Decisions

- **Decision**: 星途 Tab 根页（HomePage）直接重建为对标 705 岗位匹配列表，而非新建平行页面。
  **Rationale**: AppTabBar 的 career Tab 已指向 HomePage（职位库），「星途=找岗位」与对标「找岗位」语义一致；重建避免同域双入口分裂。
  **Alternatives considered**: 新建 JobFairJobsPage 再把 Tab 指过去（产生废弃页与路由漂移，弃）。

- **Decision**: 短信登录并入现有 LoginPage（登录方式分段：短信登录默认 / 邮箱登录保留），不新建登录页。
  **Rationale**: 登录后跳转逻辑（无星际身份进 OnboardingPage 否则进母舰）在现有页面已闭环，仅扩登录方式；对标 691 的身份切换（大陆/港澳台）作为短信模式内的子分段实现。
  **Alternatives considered**: 独立 SmsLoginPage（重复进入逻辑，弃）。

- **Decision**: 后端 SMS 走独立 `sms_auth_routes.py` Blueprint（`/v1/auth/sms/*`），开发通道下发（日志/固定测试码），不动 thomas_core 既有 auth_routes。
  **Rationale**: 既有 auth 是多端共用核心（register/wechat/google/huawei），隔离改动面降低回归风险；生产短信服务商接入属 Open Question，不阻塞开发通道验收。
  **Alternatives considered**: 直接改 thomas_core auth_routes（回归面大，弃）。

- **Decision**: 投递复用既有 `/v1/application`（POST/GET），收藏为独立多态 favorites 表（type: job|company）。
  **Rationale**: application_routes.py 已有完整的投递记录 + HR 可见性 + 简历归属校验，前端对齐契约即可；收藏无既有实现，多态表最简。
  **Alternatives considered**: 投递也新建（重复造轮子，弃）；收藏拆两表（过度设计，弃）。

- **Decision**: 评分/优化/AI 润色复用 `/v1/resume/analysis` + `/v1/resume/improve`，前端在 ConfirmServicePage/ResumeScorePage/OnlineResumePage 做产品化包装。
  **Rationale**: 后端已有 AI 分析与改进端点，对标「评分/优化/AI润色」本质是同一能力的不同呈现；结构化在线简历作为新输入源接入这两个端点（online_resume_routes 提供文档存取，analysis/improve 接受 source=online|attachment）。
  **Alternatives considered**: 新建评分/润色端点（能力重复，弃）。

- **Decision**: 场馆导览用静态图片 + 手势（捏合缩放/拖拽/全屏模式）实现，不引入地图 SDK 或 Web 组件。
  **Rationale**: 对标 694/695 本质是平面图查看器（缩放比例指示/分区标签），静态图+手势零外部依赖、离线可用；分区标签用图上定位或列表高亮。
  **Alternatives considered**: Web 组件嵌 H5 地图（重依赖+网络要求，弃）。

- **Decision**: 人才政策（21 地市）与跳链目标以应用内静态配置承载（`JobFairContent.ets`），跳链 URL 全部留空、弹窗提示「链接配置中」。
  **Rationale**: P3 内容展示型功能，数据变更频率低；FR-003 禁止硬编码 URL，配置位集中一处便于后续运营替换。
  **Alternatives considered**: 后端内容端点（增加部署依赖，P3 不值得，弃）。

- **Decision**: 降级策略统一为「端点未就绪 → 友好提示 + 保留既有数据」，以响应错误码/404 区分「功能未上线」与「网络异常」。
  **Rationale**: FR-061 要求 106 云端未部署窗口期不崩溃；App 云端源与本地源共用同一客户端，按响应特征降级可零配置切换。
  **Alternatives considered**: 编译期开关控制新功能可见性（云端窗口期不可控，弃）。

- **Decision**: 联调验证走现有本地网关体系（`USE_LOCAL_GATEWAY=true` + SettingsPage 运行时改源 + 后端本地起服务），收工复位 false。
  **Rationale**: 项目已有成熟联调纪律（E2E 报告先例），双端同机验证成本最低；后端契约测试（pytest）先行锁定接口形状。
  **Alternatives considered**: 直接对 106 云端联调（新端点未部署，不可行，弃）。

## Data Model

### 前端模型（ArkTS interface，shared-core 风格）

- **SmsLoginSession**: phone、region（cn|hmt_overseas）、code、countdown 状态；60s 防抖、30 分钟有效提示。
- **JobItem**（扩展既有）: id、title、salary、companyName、tags[]（学历/企业所在地）、attendance（online_offline|online_only）、boothNo、companyLocation、favorite 状态、applied 状态。
- **CompanyItem**: id、name、boothNo、industry、city、attendance、jobCount、favorite 状态。
- **OnlineResume**: basics（name/phone/email/gender/birthYear/city/education）+ intents + workExperiences[] + projectExperiences[] + educations[] + certificates[] + summary；各板块条目动态增删；lastSavedAt。
- **AttachmentResume**: 既有文件型简历元数据（id、fileName、fileType、size、parseStatus、uploadedAt）。
- **ResumeSource**: type（online|attachment）、状态描述（「未填写 · 最近保存 —」）。
- **MatchScoreResult**: score、dimensions[]、suggestions[]、source。
- **AppointmentSession**: id、venue、date、timeSlot、capacity、remaining、deadline。
- **AppointmentRecord**: id、role（candidate|staff）、身份/学籍字段、sessionId、submittedAt。
- **FavoriteRecord**: type（job|company）、targetId、createdAt。
- **ServiceRecord**: type（match|score|appointment|feedback）、summary、createdAt。
- **FeedbackPayload**: content、submittedAt。
- **TalentPolicyCity**: cityName、qrResource（占位）。
- **ExternalLinkTarget**: key、displayName、url（空串占位）。

### 后端表（SQLite，product_schema.sql 扩展）

- **sms_code_sessions**: id、phone、region、code_hash、expires_at（+30min）、sent_at、used；重取作废旧码；60s 发送间隔。
- **companies**: id、name、booth_no、industry、city、attendance（online_offline|online_only）、job_count 缓存列；booth_no 索引。
- **favorites**: id、user_id、fav_type（job|company）、target_id、created_at；UNIQUE(user_id, fav_type, target_id) 幂等。
- **online_resumes**: id、user_id、doc（结构化 JSON 文档：basics/work/project/education/certificate/summary）、last_saved_at；每用户一份主简历。
- **appointment_sessions**: id、venue、date、time_slot、capacity、booked_count、deadline、status。
- **appointment_records**: id、user_id、role、identity 字段集（phone/name/id_type/id_number/city/university/education/major）、session_id、submitted_at；UNIQUE(user_id, session_id) 防重复。
- **service_records**: id、user_id、record_type、summary、ref_id、created_at。
- **feedback**: id、user_id、content、created_at。

## Contracts & Interfaces

### REST 契约（新增/扩展；鉴权沿既有 JWT Bearer 体系，个人数据端点需登录）

| Method | Path | 说明 | 请求要点 | 响应要点 |
|---|---|---|---|---|
| POST | /v1/auth/sms/send-code | 下发验证码 | phone、region（cn\|hmt_overseas） | ok；开发通道返回下发凭证（如 dev_code，仅开发模式）；60s 限流、30 分钟有效、重取作废 |
| POST | /v1/auth/sms/login | 验证码登录/注册 | phone、region、code | token + user（沿 /v1/auth/login 响应形状）；首验即注册；与既有账号体系互通（FR-013） |
| GET | /v1/companies | 企业列表 | keyword（名称/展位号）、attendance、page、page_size | companies[]、counts{online_offline, online_only}、total |
| GET | /v1/companies/{id}/jobs | 企业岗位联动 | 分页 | jobs[]（沿 /v1/jobs 条目形状） |
| GET | /v1/jobs/list、/v1/jobs/search | 扩展：attendance 筛选 | 新增 attendance 参数 | 条目含 attendance、boothNo、favorite/applied 状态位 |
| POST | /v1/favorites | 收藏/取消（幂等切换） | fav_type（job\|company）、target_id | favorited 布尔结果 |
| GET | /v1/favorites | 收藏列表 | fav_type 可选 | favorites[] |
| GET/PUT | /v1/resume/online | 在线简历读取/保存 | PUT 为全量文档 | doc、last_saved_at；未创建时 GET 返回空文档引导 |
| POST | /v1/resume/score | 简历评分 | source（online\|attachment） | score、dimensions[]、suggestions[]；空简历报可识别错误 |
| POST | /v1/resume/improve | 复用：AI 优化/润色 | source、target_section 可选 | 改进内容 |
| POST/GET | /v1/application | 复用：投递/我的投递 | 沿既有契约 | 沿既有契约；幂等（FR-044） |
| GET | /v1/appointments/sessions | 场次/时段列表 | — | sessions[]（capacity/remaining/deadline） |
| POST | /v1/appointments | 报名 | role、身份学籍字段、session_id | 记录；重复/满员/截止返回可识别错误码 |
| GET | /v1/appointments/mine | 我的预约 | — | record 或 404 语义 |
| GET | /v1/service-records | 服务记录 | type 过滤可选 | records[] 倒序 |
| POST | /v1/feedback | 意见反馈 | content | ok |

### 前端内部契约

- **导航**：全部新页面注册进 `main_pages.json`，经 `router.pushUrl` 跳转；ConfirmServicePage 接受服务类型参数（match|score）与来源预选；ResumeScorePage 接受 source 参数。
- **网络层**：沿 `platform-adapter/network/HarmonyNetworkAdapter` 的 get/post 与统一响应包装（success/data/error）；新端点常量进 `shared-core/api/endpoints.ts`；404/特定错误码 → 「功能未就绪」降级文案（FR-061）。
- **降级契约**：新端点调用失败且错误特征为「端点不存在」时，UI 呈现预留占位态而非错误堆栈；既有端点失败沿现行错误提示。
- **i18n**：对标文案全部走 `$r('app.string.*)` 资源体系，中文为基准语言。

### 后端交付约束（沿 FR-060）

- 新 Blueprint 在 app.py 注册；schema 变更进 product_schema.sql 由 schema_loader 加载；契约测试进 `backend/tests/test_jobfair_contract.py`。
- 验证顺序：本地起服务 → 契约测试绿 → 鸿蒙端本地网关联调 → 提交推送 gitee（looma-zervi-dev 仓库）。
