# Implementation Plan: AGC 上架提审差距收口（agc-release-readiness）

**Input**: Feature specification from `spec/agc-release-readiness/spec.md`

## Summary

把上架差距收口为可提审版本：服务端新增账号注销（匿名化）与招聘会专区远程开关两个能力（looma-zervi），客户端接入注销闭环、隐藏 SMS 登录入口、母舰专区按远程配置显隐（PlanetX-harmony），iOS 底栏核实已一致仅需验证记录（zervi-ios 零改动），补齐 release 构建链、版本规则与上架行动清单文档，并以真机验证（授权开关闭环、定位降级、PDF 上传、四 Tab 走查）收尾。

## Technical Context

**Language/Version**: ArkTS（API 23 / SDK 6.1.0(23)）、Python 3（Flask，looma-zervi backend）、SwiftUI（zervi-ios，本期零改动）
**Primary Dependencies**: ArkUI（V1/V2 混用，增量改动沿用各文件现有状态代际）、Flask Blueprint + SQLite（DatabaseManager）、HVigor 构建（buildModeSet: debug/release）
**State Management**: 增量改动——各页面沿用其现有 V1/V2 状态管理，不迁移不混代
**Storage**: looma.db（SQLite，users/consents 等）；客户端 preferences/storage 沿用现有 IStorageAdapter
**Testing**: 本地栈（looma 宿主 :5200 + 核 :5300）curl 契约验证；真机（23E0224625013901）布局树驱动验证（uitest dumpLayout + uiInput）；构建验证 `devecocli build`（debug）与 `devecocli build --build-mode release`
**Target Platform**: HarmonyOS 真机（提审目标 AppGallery 中国区）；服务端部署目标为云端生产栈（api.szbolent.com）
**Project Type**: 跨三仓库收口——移动客户端（PlanetX-harmony）+ 后端（looma-zervi）+ 文档；iOS 仓库仅核实零改动
**Performance Goals**: 注销接口 p95 < 500ms；配置接口冷启动拉取不阻塞母舰首帧（异步拉取，专区后挂）
**Constraints**: 提审包不得包含观感级新改动（US9 约束）；配置拉取失败专区必须隐藏（fail-safe）；审计日志留存 ≥6 个月
**Scale/Scope**: 客户端改动约 6-8 个文件（3 个页面级改动 + 1 个常量文件 + 文档）；服务端新增 2 个路由文件 + 1 处迁移 + 1 处鉴权钩子

## Project Structure

### Documentation (this feature)

```text
spec/agc-release-readiness/
├── spec.md               # 需求（9 故事 / 20 FR / 9 SC）
├── plan.md               # 本文件
└── tasks.md              # Phase 3 产出
```

### Source Code (repository root: /Applications/ServBay/www/PlanetX-harmony)

```text
entry/src/main/ets/
├── pages/
│   ├── LegalPage.ets            # US1 注销闭环改造：邮件引导 → 真实注销 API 调用
│   ├── LoginPage.ets            # US2 隐藏 SMS Tab（编译期常量门，代码保留）
│   └── GamePage.ets             # US3 母舰专区按远程配置条件渲染（fail-safe 隐藏）
├── shared-core/constants/
│   └── LegalConstants.ets       # （引用处）授权 scope 清单已有；不动
├── common/
│   └── （US3 配置模型放 common/ 或页面内联，见 Contracts）
e2e-verify/
├── PAIR-RUNBOOK.md              # US4/US9 记录更新（冻结表底栏定稿、走查清单挂载点）
└── RELEASE-CHECKLIST.md         # US6 新建：上架行动清单（备案/软著/AGC/材料/版本规则）
```

### Backend (repository root: /Users/jason/Projects/looma-zervi)

```text
backend/src/
├── db/manager.py                          # 迁移：users.deleted_at、app_config 表、account_deletions 表
├── thomas_core/auth/decorators.py         # US1：_resolve_user 增加 deleted_at 检查（注销后 token 全失效）
├── thomas_core/routes/account_routes.py   # US1 新建：POST /v1/account/delete（auth，匿名化+幂等）
└── api/routes/app_config_routes.py        # US3 新建：GET /v1/app-config/jobfair（公开）、PUT（admin）
```

### iOS (repository root: /Applications/ServBay/www/zervi-ios)

```text
App/ZerviApp.swift   # 核实零改动：Tab 第三 Label 已是「星途」（2026-12-16 核实）
```

**Structure Decision**: 三仓库全部沿用各自现有架构与目录约定（客户端不引入 MVVM 迁移、服务端沿用 Flask Blueprint 分路由、SQLite 迁移沿用 init_schema 既有 ALTER 模式）；不新建分层。客户端改动集中在 3 个既有页面 + 1 个新文档，服务端新增 2 个路由文件与 1 处装饰器钩子，文件数与改动面成正比，无需再拆。

## Complexity Tracking

> 无 Constitution 违例需豁免。

## Research & Decisions

- **Decision**: US4 底栏统一缩为「验证+记录」，iOS 零改动。
  **Rationale**: 2026-12-16 核实 zervi-ios `App/ZerviApp.swift:28` 第三 Tab Label 已是「星途」，两端实际已一致；此前「iOS 为求职」的信息过时。spec US4 已同步修正。
  **Alternatives considered**: 仍按改名实施（否——无码可改）；冻结表维持「求职」旧记录（否——与实际不符）。

- **Decision**: 注销采用 `users.deleted_at` 软删 + 字段匿名化，而非物理 DELETE。
  **Rationale**: 隐私政策承诺「匿名化+审计日志留存≥6个月」；`require_auth` 每请求经 `_resolve_user` 从 DB 加载用户（已核实 decorators.py:62-70），加 `deleted_at IS NULL` 检查后存量 JWT 自动全失效（无需 token 黑名单）；匿名化保留行可承载审计关联。UNIQUE 约束处理：email 改写为按 id 唯一的占位值，email_hash/password_hash/name/wechat_openid/supabase_uid 置空（列均可空）。
  **Alternatives considered**: 物理删除 users 行（否——审计关联断链、与政策文本矛盾）；JWT 黑名单表（否——过度设计，per-request DB 加载已天然支持失效）。

- **Decision**: 注销幂等语义 = 重复注销返回 401。
  **Rationale**: 首次注销后 token 即失效（deleted_at 检查），再持旧 token 调注销在鉴权层被拒，天然幂等；客户端对 401 按「会话已失效」处理并引导回登录页，不产生新数据。
  **Alternatives considered**: 专门的 410 Gone 语义（否——徒增客户端分支，401 已足够且通用）。

- **Decision**: 招聘会配置存储用新建 `app_config` 键值表（key TEXT PRIMARY KEY, value TEXT(JSON), updated_at），默认无行 = 隐藏。
  **Rationale**: looma.db 无通用配置表（已核实 manager.py 全部 CREATE TABLE）；键值表最小侵入，后续其他运营配置可复用；「无行=隐藏」使新库/云端部署即默认满足 v1 隐藏要求，运营显式开启才显示，与 fail-safe 一致。
  **Alternatives considered**: 环境变量（否——改配置需重启进程，不满足「免发版/免重启切换」）；独立业务表（否——字段少，键值表足够）。

- **Decision**: 配置读取接口公开（无鉴权）、写入接口走既有 `_require_admin` 模式（api/routes/admin_routes.py 已有 role=admin 检查范式）。
  **Rationale**: 配置为非敏感运营元数据（布尔+活动名+日期），登录前母舰也要拉取（首屏体验）；写入面收窄到 admin，运营用 admin 账号或 SQL 直改均可。
  **Alternatives considered**: 读取也加鉴权（否——母舰未登录态可见性需求冲突）。

- **Decision**: SMS 隐藏用客户端编译期常量门（如 `LOGIN_SMS_ENABLED = false`），条件渲染 Tab；服务端 sms_auth_routes.py 不动（dev_code 已有 FLASK_ENV 门，已核实 sms_auth_routes.py:55-62）。
  **Rationale**: 用户决策「提审版隐藏」；编译期门最简单、零后端改动、代码全保留；后续接服务商时翻常量重编译即可。
  **Alternatives considered**: 服务端下发开关（否——用户仅对招聘会专区选了远程开关，SMS 无此要求，且登录页应在无网时也稳定）。

- **Decision**: release 构建链用 `devecocli build --build-mode release`（buildModeSet 已含 release，entry 混淆已在 entry/build-profile.json5 配置）；签名保持现有 debug 默认，AGC 发布证书步骤写入 RELEASE-CHECKLIST.md（含证书/profile 放置路径与 build-profile.json5 对应字段说明），不在仓库里预置用户的证书材料。
  **Rationale**: 发布证书只能由用户从 AGC 申请，属于商务/后台动作（US6 清单项）；仓库侧保证「材料到位→替换即可出包」。
  **Alternatives considered**: 在 build-profile.json5 预置 release signingConfig 占位（保留——以注释/说明形式写入清单，避免改动当前可用签名配置）。

- **Decision**: 四 Tab 走查（US9）由主会话在真机执行（布局树驱动），产出清单挂 e2e-verify/ 下，阻塞项修复委托实现子任务，观感项列清单。
  **Rationale**: 走查是验证行为不是编码行为；结果驱动的「修阻塞项」天然分两步：先走查出清单，再按清单开修复任务。
  **Alternatives considered**: 预先臆测痛点直接修（否——用户明确「按走查结果定」）。

- **Decision**: US8 授权开关闭环验证以云端生产栈为准（compliance grant/revoke/status 三路由均在 looma thomas_core，云端天然同库）；本地栈已知 grant/revoke 劈裂是本地网关（zervi-rust）与 looma 的开发态劈裂，不影响提审，仅在 runbook 记录。
  **Rationale**: 已核实 thomas_core/routes/compliance_routes.py:21-92 三路由同源；提审包指向云端。
  **Alternatives considered**: 修本地网关劈裂（否——不影响提审目标，扩大改动面）。

## Data Model

### 服务端（looma.db，迁移走 init_schema 既有模式：新表 CREATE IF NOT EXISTS + 旧表 ALTER ADD COLUMN）

- **users（既有表，新增列）**: `deleted_at TEXT`（NULL=正常；非 NULL=已注销匿名化时间）。注销写入时同步：`email = 'deleted+' || id || '@account.invalid'`（保唯一）、`email_hash = NULL`、`password_hash = NULL`、`name = ''`、`wechat_openid = NULL`、`supabase_uid = NULL`。
- **app_config（新表）**: `key TEXT PRIMARY KEY`、`value TEXT`（JSON 字符串）、`updated_at TEXT`。首条键：`jobfair_zone`，value 形如 `{"enabled":false,"title":"百万英才汇南粤","subtitle":"2026年秋季大型综合招聘会","start_date":null,"end_date":null}`。无行时读取接口返回 enabled=false 的默认对象（不自动建行）。
- **account_deletions（新表，审计）**: `id TEXT PRIMARY KEY`、`user_id TEXT`、`email_before TEXT`（脱敏后存：保留首字符与域名）、`requested_at TEXT`、`completed_at TEXT`。留存 ≥6 个月由「不物理清除」保证。

### 客户端（内存态，无新持久化）

- **注销流程态**: LegalPage 既有 loading/error 态复用，新增「注销完成」终态（清会话后跳登录页）。
- **专区配置态**: GamePage 新增本地状态：配置对象或 null（null=未拉到→隐藏）。
- **SMS 门**: 编译期常量，布尔，不进运行时存储。

## Contracts & Interfaces

### 服务端新接口

- `POST /v1/account/delete`（require_auth）
  - 成功: `200 {"ok": true, "deleted": true}`
  - 未认证/已注销旧 token: `401 {"error": "unauthorized", ...}`
  - 语义：立即匿名化；重复调用因 token 已失效必然 401（幂等）；不返回用户数据。
- `GET /v1/app-config/jobfair`（公开，无鉴权）
  - 成功: `200 {"enabled": <bool>, "title": <str>, "subtitle": <str>, "start_date": <str|null>, "end_date": <str|null>}`
  - 无配置行: 同上，enabled=false，title/subtitle 为空串，日期 null。
  - 异常路径：DB 不可用 → `503`；客户端任何失败一律按隐藏处理（fail-safe 在客户端兜底）。
- `PUT /v1/app-config/jobfair`（require_auth + admin）
  - 请求体同 GET 返回形状；成功 `200 {"ok": true}`；非 admin `403`。
  - 运营切换示例：admin token + PUT `{"enabled": true, ...}`。

### 客户端行为契约

- **LegalPage（注销）**: 二次确认（保留现有 AlertDialog）→ `POST /v1/account/delete`（带当前 JWT）→ 成功后清本机会话/缓存（复用现有清理路径）→ 路由回登录页并提示注销完成；失败（含 401）→ toast 提示 + 若 401 顺带清本地会话回登录页；取消路径零副作用。
- **LoginPage（SMS 门）**: 常量为 false 时短信 Tab 不渲染、默认落在邮箱 Tab；短信登录相关方法与路由代码全部保留；常量翻 true 后恢复原行为（编译期验证）。
- **GamePage（专区门）**: 进入页面异步拉取 `GET /v1/app-config/jobfair`；`enabled=true` 才渲染 `buildJobFairZone()`，活动名/副标题用返回值（专区标题区内文案跟随配置）；拉取失败/超时/解析失败一律不渲染；拉取不阻塞页面其余内容（首帧先渲染非专区内容）。
- **母舰专区配置缓存**: 本期内存态即可（每次进入页面拉取），不落盘缓存——冷启动拉取为准（spec Edge Case 决策）。

### 鉴权钩子契约（decorators.py）

- `_resolve_user` 在加载用户后增加检查：用户行 `deleted_at` 非 NULL → 视同 user not found → 401。该检查覆盖所有 require_auth 接口，实现「注销后存量 token 全失效」。

### 文档契约（US6/US8/US9 交付物）

- `e2e-verify/RELEASE-CHECKLIST.md`: 行动清单，每项含【操作入口 / 前置依赖 / 预计周期 / 验收标准 / 关键路径标志】；必含：App 备案、软著、AGC 创建应用与发布证书+Profile、Account Kit 开通与证书指纹配置、截图与描述与年龄分级、公网隐私政策 URL、release 签名替换步骤（build-profile.json5 字段与证书放置路径）、版本号递增规则（versionCode/versionName/buildVersion）。
- 四 Tab 走查清单（US9）: 挂 `e2e-verify/` 下（独立文档或 runbook 小节），每条含【Tab+页面+路径 / 现象 / 级别（阻塞/观感） / 处置】。
- runbook 更新: 底栏冻结表定稿「母舰/问答/星途/我的」（标注 2026-12-16 双端核实）、SMS 隐藏策略、招聘会专区开关策略、consent 本地劈裂记录（开发态、不影响提审）。

### 跨仓库部署契约

- 本地开发调试: looma 本地栈（宿主 :5200 + 核 :5300）先行；客户端可用 local-gateway.env 指本地或直连云端验证。
- 云端上线: 注销 API 与配置接口随 looma 云端部署（部署动作属 US6 清单门禁，非本期代码任务）；提审验证以云端为准。

## Changelog

- 2026-12-16 初版：依据 spec v3（9 故事）生成；研究阶段核实 iOS 星途已就位（US4 缩为验证+记录）、dev_code 已有 FLASK_ENV 门（服务端 SMS 零改动）、looma 无通用配置表（新建 app_config 键值表）。
