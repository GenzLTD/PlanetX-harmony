# PlanetX 鸿蒙端 全链路端到端测评报告

- **日期**：2026-11-20 20:33 – 21:09（UTC+8）
- **被测端**：HarmonyOS 应用 `com.szbolent.planetx`（DevEco 模拟器 Mate 60 RS，127.0.0.1:5555）
- **构建配置**：`USE_LOCAL_GATEWAY=true`（联调开关，收工复位 false），`LOCAL_GATEWAY_ORIGIN=http://192.168.3.96:3333`
- **后端栈**（本机全拉起）：api-gateway :3333 → looma :5200（DeepSeek）/ core :5300 / tatha :8010（/v1/mbti）/ resume-service :3003 / job-service :3004 / Ollama :11434 / PostgreSQL :5432
- **测试账号**：credit_test_1126@test.local（免费版，已有 consent：ask_rag / credit_query / credit_analyze）
- **驱动方式**：`hdc uitest`（uiInput click/inputText/swipe + dumpLayout）+ `snapshot_display` + 多模态识图（verify_ui 截屏通道失灵，已弃用）
- **测试方法**：`hdc uninstall` 全卸重装（清 preferences）→ 冷启动逐场景推进；每步留存截图 / 布局 dump / 服务日志于本目录

## 总体结论

**全链路 5 大场景全部跑通，1 个阻断性 Bug 已发现并修复**。修复后全场景回归无崩溃。链路上所有网络请求均经网关正确分流，授权管理 7 scope 与后端状态完全一致，AGC 隐私红线（未同意零网络、双勾选拦截）验证通过。

| 场景 | 结果 | 关键证据 |
|---|---|---|
| E2E-1 冷启动隐私门 | ✅ PASS | gate-step*.jpeg、网关日志零增量 |
| E2E-2 登录 → 引导 → 母舰 | ⚠️ PASS（修复 1 个 JSCrash 后） | jscrash-onboarding.log、gamepage-afterfix.jpeg |
| E2E-3 AI 问答全链路 | ✅ PASS | aichat-replied.jpeg、POST /v1/ask 200 |
| E2E-4 JD 匹配 + 六域叙事 | ✅ PASS | jdmatch-result.jpeg、domain-career.jpeg |
| E2E-5 档案 / 套餐 / 法务 / 授权管理 | ✅ PASS | archive-page.jpeg、legal-consent-full.jpeg |

## E2E-1 冷启动隐私门（PASS）

1. 全卸重装冷启动 → 首屏渲染隐私门（运营主体深伯乐 / ICP 粤ICP备2026134984号-1 / 摘要 / 双勾选 / 同意 / 不同意）✅
2. **未同意零网络**：停留在隐私门期间网关日志 28 行零增量 ✅（AGC 红线达成）
3. 拦截逻辑：无勾选点同意 → toast「请先阅读并同意隐私政策」✅；只勾隐私 → toast「未满14周岁暂不提供服务」✅；双勾 → 通过门 ✅
4. 通过后落登录页 ✅

## E2E-2 登录 → 身份引导 → 母舰（修复后 PASS）

1. LoginPage 输入账号密码 → 登录成功（POST /v1/auth/login 200）✅
2. OnboardingPage 三身份卡渲染：星际探索者（最多人选择）/ 舰队舰长（组队模式）/ 星际漫游者（佛系模式）✅
3. **点身份卡后 JSCrash（阻断性 Bug #1，已修复）**：
   - 现象：`GamePage.ets:138` `TypeError: Cannot read property length of null`，进程死亡退桌面
   - 根因：新用户 `GET /v1/game/profile` 返回 `personality_type: null`，但 ArkTS 接口声明为 `string`，母舰画像卡直读 `.length` 崩溃
   - 修复：三处同类直读全部加 null 防护——`GamePage.ets:138`、`PersonalityResultPage.ets:91`、`MatchPage.ets:265`（`(x ?? '')`）
   - 回归：修复版重装后母舰正常渲染空状态卡「还未觉醒你的星际人格 + 开始星际人格测评」✅
4. 引导选择身份后 `POST /v1/game/profile-sync` 200 → `GET /v1/game/profile` 200 ✅
5. 母舰四 Tab（母舰/问答/星途/我的）+ 功能入口（六域之门/星际档案/裂变网络/我的舰队）✅

## E2E-3 AI 问答全链路（PASS）

1. 「问答」Tab → AiChatPage：欢迎语气泡 + 输入框 + 发送按钮 ✅
2. 输入「我该如何准备产品经理的面试」→ 发送 → 用户气泡渲染 ✅
3. `POST /v1/ask` 200（网关 → looma → DeepSeek）✅
4. AI 回复气泡渲染：「请先提供你的简历内容或工作经历描述，我来帮你匹配适合的职位。」+ **🎯 job_match 意图标签** ✅（意图识别链路同步验证）
5. 响应时延：发送 → 回复可见约 55s 内（LLM 冷路径，符合冒烟基线 48s）

## E2E-4 JD 智能匹配 + 六域叙事（PASS）

1. 「星途」Tab = 职场测评页：我的简历 / JD 智能匹配按钮 + 职位库列表（安全工程师 30-45K、iOS 25-40K、数据平台 25-40K、Rust 后端 35-55K·16薪 等，含公司/地点/标签）✅
2. JdMatchPage 渲染正常（历史陈旧崩溃未复现）✅
3. 粘贴 JD「岗位：AI产品经理…」→ 点「解析职位」→「解析中…」→ **结构化结果卡**：「目标职位 AI产品经理」+ 要点列表 ✅
   - 网关代理 `job-service:3004 /v1/jobs/parse` 成功（Consul 未运行时降级 localhost 直连，功能不受影响）✅
   - **问题 #3（minor）**：第三条要点解析为空（「· 」空项），「负责AI功能规划与落地，推动跨团队协作」内容丢失
4. 空简历态引导：「还没有简历 → 去上传简历」按钮 ✅（无简历时不可匹配，产品逻辑正确）
5. 六域之门：六域卡片全渲染（职业域焦虑→希望 / 身份域回顾→重构 / 诗域孤独→共鸣 / 信任域怀疑→确认 / 自我域困惑→认知 / 迷雾域迷失→探索）+ 星海答题入口 ✅
6. 职业域叙事流：信号 1/11「待处理信号 · 六域亮起」→ Navigator 30% → 叙事正文 → 点「继续」推进至 2/11「初遇 · 域内第一拍」✅（`POST /v1/narrative/engine/act1/advance` 200）

## E2E-5 我的 / 会员套餐 / 隐私与法务 / 授权管理（PASS）

1. 「我的」页：账号、免费版标签、统计（0 简历 / 28 问答余量 / 4 报告）、六项菜单 ✅
2. PricingPage：「付费暂未开放」声明 + 免费版权益（人格测评基础/基础职位匹配/每日3次简历解析）+ 支持者版 ¥29/月 卡片 + 「暂未开放付费」按钮 ✅（不做真实支付诱导，符合上架合规）
3. LegalPage：隐私政策全文（运营主体 / ICP / 注册地址）+ 用户协议 + 版权页脚 ✅
4. **授权管理 7 scope 与后端 `/v1/compliance/consent/status` 逐项比对完全一致** ✅：

   | 授权项（UI） | scope | UI 状态 | 后端状态 | 一致 |
   |---|---|---|---|---|
   | 求职核心处理 | jobseeker_core | 未授权 | false | ✅ |
   | 企业风险查询 | credit_query | 已授权（带撤回） | true | ✅ |
   | 匹配报告对外分享 | report_share | 未授权 | false | ✅ |
   | AI 知识库问答 | ask_rag | 已授权（带撤回） | true | ✅ |
   | 对话记忆持久化 | navigator_memory | 未授权 | false | ✅ |
   | 分享人格分析结果 | profile_share | 未授权 | false | ✅ |
   | MBTI 性格测评 | mbti_analyze | 未授权 | false | ✅ |

5. 账号注销区：「申请注销账号」+「复制运营联系邮箱」按钮 ✅
6. 星际档案：「我是谁（回顾→重构）」+ 个人宣言 + 16 个价值观标签点选 ✅

## 网络链路验证

全部请求经 api-gateway :3333 分流，无直连穿透：

- **→ looma :5200**（legacy routing）：auth/login（×10，含冒烟）、ask、game/profile、game/profile-sync、compliance/consent/status、quota、reports/list、timeline、narrative/engine/act1/advance —— 全部 200
- **→ resume-service :3003**：/v1/resume/list ×5
- **→ job-service :3004**：/v1/jobs/list ×2、/v1/jobs/parse ×1
- 网关 ERROR ×8 均为 Consul 服务发现失败降级（Consul 未运行），**实际代理零失败**

## 问题清单（对盘重点）

| # | 级别 | 问题 | 状态 |
|---|---|---|---|
| 1 | **阻断** | `GamePage.ets:138` 新用户 `personality_type=null` 崩溃（JSCrash，进程死亡） | **已修复**（三处 null 防护：GamePage / PersonalityResultPage / MatchPage），修复待提交 |
| 2 | medium | `GameProfile` 接口声明 `personality_type: string` 与后端新用户实际返回 `null` 类型不符（根因层，#1 的温床） | 待修：接口应声明 `string \| null` 或后端保证非空 |
| 3 | minor | JD 解析第三条要点为空（「负责AI功能规划与落地，推动跨团队协作」丢失） | 待修（job-service 解析器） |
| 4 | minor | 用户协议正文「PlanetX 提供求职相关工具」违反全站「星途」措辞纪律（法务文本区，非 UI 文案） | 待产品/法务拍板 |
| 5 | info | 网关 Consul 服务发现失败降级 localhost 直连（本地环境无 Consul，属预期；生产需确认 Consul 可用） | 环境项 |
| 6 | info | ask LLM 冷路径约 48–55s，前端无中途反馈仅等待气泡 | 体验项，建议加进度提示 |
| 7 | info | 「求职核心处理」授权标签措辞（consent 标签例外区） | 待产品拍板（既有遗留项） |

## 修复明细（本次 E2E 自然产出）

```diff
- GamePage.ets:138          this.profile.personality_type.length > 0
+                           (this.profile.personality_type ?? '').length > 0
- PersonalityResultPage.91  profile.personality_type.length > 0
+                           (profile.personality_type ?? '').length > 0
- MatchPage.ets:265         this.profile.personality_type.length === 0
+                           (this.profile.personality_type ?? '').length === 0
```

arkts_check 3 文件零错误，`devecocli build` 成功，重装后崩溃场景回归通过。

## 证据清单（本目录）

- 隐私门：gate-stepA/B/B2/C-*.jpeg + .json（4 组拦截/通过证据）
- 登录/引导/崩溃：jscrash-onboarding.log（原始 JSCrash）、gamepage-afterfix.jpeg/.json（修复回归）
- AI 问答：aichat-{entry,typed,sent,replied}.jpeg、layout-aichat-replied.json
- JD 匹配：jdmatch-{entry,parsed,result}.jpeg、layout-jdmatch*.json
- 六域：domain-career.jpeg、layout-domain-career.json、layout-sixdomains.json
- 套餐/法务/授权：pricing-page.jpeg、legal-page.jpeg、legal-consent-full.jpeg、layout-pricing.json、layout-legal.json
- 档案：archive-page.jpeg、layout-archive.json
- 服务日志（本机 /tmp）：e2e_looma_5200.log、e2e_core_5300.log、e2e_tatha_8010.log、e2e_gateway_3333.log

## 与小程序端对盘（2026-11-20 晚，生产 API 实测）

小程序端全链路 E2E（21 PASS / 1 FAIL / 5 SKIP）提出三处重点核对，鸿蒙端同口径（生产 api.szbolent.com）核验完毕：

### ① 职业域 act1 步数 —— 引擎层两端一致 ✅

- 生产引擎实测（`/v1/narrative/engine/act1/init` + `advance`/`choice` 全程走完）：**11 步剧本**，step 1→11，step 3 / step 7 为选择步，`completed at step=11`，`has_cross_domain=True`
- 鸿蒙 `NarrativeDomainPage.applyDomainInfo`：`totalSteps = has_cross_domain ? 11 : 7`，与生产引擎同源 ✅（E2E 截图 1/11、2/11 印证）
- 小程序「act1 走 10 步收口」为 **UI 计数口径差**（选择步/收口步不计入交互计数），引擎层无差异

### ② 诗签分享文案 —— 两端格式不一致 ⚠️（待产品统一）

- 小程序（单行口语化）：`我在 PlanetX 的诗域里收到一枚诗签：{echoText}（邀请码 {code}）`
- 鸿蒙（多行卡片式，NarrativeDomainPage.ets:300 `buildShareText`）：
  ```
  📜 诗签 · PlanetX
  「{lastChoiceLabel}」
  印记 · {ticketImprint}
  —— 找寻你的 T 空间
  邀请码 {campaignCode}
  ```
- 一致项：裂变码归因链路（campaign + channel: poetry_ticket 的 share_attempt 上报）两端均有；分享主体差异——小程序分享「回声诗句」、鸿蒙分享「选择标签+印记+品牌语」
- 附带发现（职业域出口差异）：小程序 done 出口 `查看升级会员 → 内置 /pages/pricing/index`；鸿蒙 `看看你的 T 空间 → openLink 外部 T-space 定价页`（NarrativeDomainPage.ets:265，切片纪律「token 不进 URL」）。两端均导流定价但落地形式不同，待产品定夺

### ③ 画像快照 identity_snapshot —— 两端共同后端缺陷实锤 ❌（对盘关键发现）

生产 API 直接复现（临时账号 e2e_hm_duipan_1120@test.local，登录态）：

```
POST /v1/timeline/events {"event_kind":"identity_snapshot",...}  → 400
{"error":"invalid_event_kind","message":"manual write only allows: career_decision, check_in, project_record"}

对照 POST /v1/timeline/events {"event_kind":"check_in",...}      → 200
```

- 鸿蒙 `ProfileArchivePage` → `timelineApi.saveIdentitySnapshot`（timelineApi.ets:46，payload 含 manifesto/value_tags/interest_tags）与小程序打**同一路径同一 kind**，结论与小程序端完全一致：**生产后端手写白名单未收 identity_snapshot，快照不落库、档案回填恒空，两端共同受影响，前端无需改动，归批次③后端线放开白名单**
- 前端降级路径：鸿蒙 saveIdentitySnapshot 失败分支走失败 toast 不崩溃（与小程序同）

### 附带观察项（本次生产实测新发现，非阻塞）

- **register token 一次性 401**：首个临时账号 register 返回的 token 立即使用全 401（`Invalid token: token failed looma and supabase verification`），重新 login 后同账号 token 正常；后续 3 次新注册 token 均立即可用——定性为低概率竞态/网关验证抖动（怀疑 register 返回快于用户数据在验证路径可见 + 可能的负缓存放大），复现成本高，记录备查
- 用户协议「求职相关工具」措辞（问题 #4）与小程序端法务文本需同步修订

### 对盘结论矩阵（三焦点）

| 焦点 | 小程序 | 鸿蒙 | 结论 |
|---|---|---|---|
| 职业域步数 | 10 步收口（UI 口径） | totalSteps=11（同引擎） | ✅ 一致，口径差非引擎差 |
| 诗签分享文案 | 单行 echoText+码 | 多行卡片+印记+品牌语+码 | ⚠️ 格式不一致，归因链路一致，待产品统一 |
| 快照 identity_snapshot | 400 不落库 | 同路径同 kind → 400 实测复现 | ❌ 两端共同后端缺陷，批次③放开白名单 |


## 三端对拍（cloudtest 同一本账，只读轮）

完整对拍矩阵、终判与截图证据见 `e2e-artifacts/duipan/THREE-END-DUIPAN.md`（2026-11-24，三端列+接口列已齐，终判已出）：

- **通过**：账本字段 2–7、9–11（邮箱/免费版/星云艺术家/Lv.1/10 XP/Fleet106/职位 5 条首条前端·字节跳动/简历 3 份）三端与接口一致
- **值过文案不齐**：成员数三端皆 2，席位文案各异——小程序「舰长 · 2/2」、iOS「成员 2/3」（分母为本地席位上限）、鸿蒙「2 名成员 · 你是舰长」，待产品统一口径
- **界面一致不展示**：user id 与健康检查版本三端界面均无展示，接口为真源（`9f6e85d4-…` / `5c273f894a1e`）
- **合伙人职位（接口 403）通过**：三端「我的 → 我发布的职位」均可进合伙人页，免费档 403 统一以「需要支持者版 / 暂不开放付费」降级文案接住。鸿蒙入口在 ProfilePage.ets:361（`buildPartnerGroup`，8a9a3ce 起即在），真机复验落 forbidden（`hm-06-partner.jpeg`）；前版「鸿蒙孤儿页」结论系排查 `grep -v "pages/Partner"` 误吞 pushUrl 行内容所致，已勘误。iOS 降级文案本轮未读，入口与去向已确认，待下轮补读
- **iOS 措辞违规待改**：底栏仍写「求职」、母舰身份行「星际探索者 · 求职模式」，违反全站禁「求职」统一「星途」纪律
- 本轮三端零写操作（无重选身份/上传/退舰队/登出），账本未被动过；写路径留单独一轮、只让一端做

## 2026-11-24 复测轮（对照小程序端同日复测报告，cloudtest 同账只读）

证据目录 `e2e-artifacts/e2e-r2/`（r2-hm-01 ~ r2-hm-27，截图 + dump 佐证）。对照基准：小程序端复测轮报告（PASS 21 / FAIL 2 / SKIP 5）。

### 基线

- arkts_check 全仓严格扫描 207 条存量债（几乎全部位于 shared-core-mirror/ 非编译镜像目录及 shared-core/api/ApiClient.ets 严格模式条目，非本轮回归）；auto-fix 触碰的 3 个镜像文件已还原；**devecocli build 绿**（构建门通过）
- API 探针（生产实测）：health 200 `commit=5c273f894a1e`（与对拍轮一致，未变）；login 200（token 在 `access_token` 字段）；GET /v1/timeline **count=22**，与 mp 报告 22 同读数；referral my-codes 11 枚、首枚 `68D9AA53`（与 mp 诗签同码，同账确认）；game/profile level=1 / xp=10 / explorer / 星云艺术家
- 设置页实证：API 源 `https://api.szbolent.com`、USE_LOCAL_GATEWAY=false（r2-hm-03 前置截图）

### Tier1 页面层（全载）

| 页面 | 结果 | 证据 |
|---|---|---|
| 合伙人职位（免费档 403 降级） | PASS「发布、修改和下架需要支持者版。本版本暂未开放付费」 | r2-hm-01 |
| 我的页（邮箱/免费版/3 简历/30 问答/0 报告） | PASS | r2-hm-02 |
| 升级会员（付费暂未开放） | PASS | r2-hm-03 |
| 隐私政策 + 授权管理 | PASS **7 scope 全真数据**：求职核心处理/AI 问答已授权可撤回；企业风险查询/匹配报告分享/对话记忆/分享人格/MBTI 未授权 | r2-hm-04/05 |
| 母舰（星云艺术家/Lv.1·10XP/信号传播 0/六域之门入口） | PASS | r2-hm-06 |
| 画像结果页（星云艺术家/创造力+感染力/复制分享文案） | PASS | r2-hm-07 |
| 星域匹配 MatchPage（我的人格：星云艺术家·舰队 2 人） | PASS | r2-hm-08 |
| 舰队页（Fleet106/2 名成员·你是舰长/邀请码 6B93DB16） | PASS **复制按钮 toast「邀请码 6B93DB16 已复制」实证**（对应 mp「星舰复制邀请码」） | r2-hm-09/10 |
| 星际档案（宣言/标签库/回顾记录） | PASS 标签库价值观 52（含类型定义）+兴趣 50，与 mp「50+50」量级对应 | r2-hm-11~14 |
| 星途（5 职位/职位详情/我的简历 3 份） | PASS | r2-hm-24~26 |
| 问答 tab（AI 助手） | PASS 欢迎语+发送框正常载入 | r2-hm-27 |

### Tier2 深流

- **快照保存（对应 mp FAIL 项）**：档案页宣言填入 →「保存这一版的我」→ toast `manual write only allows: career_decision, check_in, project_record`（UI 走 POST /v1/timeline/events + event_kind=identity_snapshot，ProfileArchivePage.ets:261 → timelineApi.ets:46）——**400 被拒、无崩溃、按钮复位**；写后 API 复查 timeline count 仍 22、无 identity_snapshot 事件，**零污染**。与 mp 快照 400 同象（错误文案因端点不同而异，均为服务端拒绝，共同缺陷确认）。证据 r2-hm-16/17（截图+dump 逐字一致）
- **诗域诗签新格式（焦点②整改 hm 侧确认）**：7 步走完，诗签卡多行格式 `📜 诗签 · PlanetX／「不补完。残缺的就是完整的。」／印记 · 留白／邀请码 68D9AA53／找寻你的 T 空间`——与 mp `fmt:true` 实例（「用「归途」补完。」/印记·归属）**逐行同构**；echo/印记内容随会话选择（我选「不补完」→留白，mp 选「补完」→归属），**邀请码同码 68D9AA53**；分享面板正常弹出（诗签+文本+复制/打印）。buildShareText 静态对照同构（NarrativeDomainPage.ets:300）。证据 r2-hm-18~20
- **职业域**：11 步走完（5/11 跨域诗域信号触发实证）；印记 开放（会话相关，mp 为「诗意的代价」）；出口「看看你的 T 空间」→ openLink `https://tspace.genz.ltd/pricing?src=planetx_domain&region=CN&domain=career` → 浏览器载入 T 空间定价页（Free $0 / Supporter $1.99/月）。与 mp 内置 pricing 的平台差异，双方确认保持。证据 r2-hm-21/22/22b
- **迷雾域**：7 步走完，**无出口实证**——「但迷雾没有出口。你走过的，就是它给你的全部。」「没有出口、没有试用、没有分享——只有雾，和你。」仅重走/返回两按钮。证据 r2-hm-23
- **叙事行走零污染**：诗域+职业域+迷雾域三轮行走后 timeline count 仍 22（叙事会话不写时间线，与 mp 复测行为一致）

### 已知缺陷复核

| 缺陷 | 本轮结果 |
|---|---|
| identity_snapshot 400 未收编 | 仍在（UI 链路实证同象，见 Tier2） |
| resume/templates 405 | 仍在（API 复测 405，与 mp 同象） |
| **TrustGraphPage 双悬空（本轮新发现）** | 全应用无任何入口（grep 零引用）+ 页面仍接已删的 /v1/referral/graph（PR #59 删）；mp trust 页走 /v1/trust/attestations 体系健在——**鸿蒙 trust 缺可达页**，建议下轮修（换接口或删页） |
| 测试环境备注 | 模拟器悬浮输入法浮窗（计算器栏）偶发遮挡 dump 视口，非应用缺陷；dump 撞渲染间隙偶得空布局，重抓即得 |

### SKIP 清单（与 mp 复测轮对齐）

舰队写操作 / quiz 全流程（星海答题）/ 支付 / 登出 / match 共识——维持只读纪律，账本未动。

### 复测轮小结

页面层全 PASS；两条已知后端遗留（快照 400、resume 405）与 mp 同象复核确认；诗签新格式（焦点②）hm 侧整改确认到位；新增 TrustGraphPage 双悬空待修；零污染纪律全程保持（写操作仅快照按钮且被服务端 400 拒绝）。

## 2026-11-24 本机网关对齐轮（鸿蒙指向本地全栈 3333，对照 mp/iOS 本地轮）

证据 r2-hm-28 ~ r2-hm-39。背景：iOS（beta_admin 本地账）与 mp（新账号 …0003）已先后打到本机网关 3333，mp 结论「两条生产 FAIL 根因为部署版本差，dev 栈两处全通」。

### 验收两端结论（鸿蒙侧核实）

- **结论成立，但有一处重要修正**：两处修复（identity_snapshot 收编 + resume/templates）在本地栈是 `looma-zervi-dev` **工作树未提交改动**（`timeline_routes.py` / `timeline/constants.py` / `resume_routes.py` 等 6 文件 +127 行，含 EVENT_KIND_MANUAL 白名单加 identity_snapshot、allow_duplicate、GET /v1/timeline/events 路由、静态模板目录）——验收时点**尚未进入任何已提交树**。「dev 树已含」的说法不准确：生产自愈前提是这批改动先提交 → 合并 → 部署。（后记：同日已提交 `ec1e658` 推至 main，见「遗留/建议」第 1 条。）
- resume/templates 本地 **200**（curl 预验，对照生产 405）✓
- iOS/mp/hm 本地轮各自独立本地账号，互不影响

### 鸿蒙对齐执行与核心命题

翻转 `USE_LOCAL_GATEWAY=true`（编译期开关，与 mp 同款纪律：本机临时改、收工复位）→ build 绿 → 装模拟器。设置页实证 API 源 `http://192.168.3.96:3333`、联调开关开（r2-hm-28）。注册全新本地账号 `hm-gw-e2e@looma.test`（冷启动 timeline=0）App 内登录（r2-hm-29）。

快照收编闭环（**三端最全链路**）：

| 步骤 | 结果 | 证据 |
|---|---|---|
| 档案页宣言输入 probe 文本 | ✅ | r2-hm-31 |
| 保存这一版的我 | **201 收编**（对照生产 400 manual-only 拒绝） | r2-hm-32 |
| 本地 timeline | **0→1**，事件「身份重构」摘要=宣言（curl 定谳） | r2-hm-33 |
| UI 成长记录 | 渲染「身份重构」记录卡 2026-11-24 | r2-hm-34 |
| 重进档案页回填 | **宣言自动回填**（TextArea=probe 文本） | r2-hm-36 |

「写入→落库→UI 渲染→回填」全通——与 mp 本地轮同结论（其 count=2），hm 第三端独立确认；**identity_snapshot 修复在真实前端路径上有效**。

### 复位（对齐轮收工）

- config 复位 `USE_LOCAL_GATEWAY=false`（工作树零 diff）→ build 绿 → 重装
- 设置页实证 API 源回 `https://api.szbolent.com`（r2-hm-38）
- cloudtest 生产会话重登复原（母舰星云艺术家/Lv.1·10XP，r2-hm-39）
- 生产账本未受扰：timeline count 仍 22 ✓

### 遗留/建议

1. **looma 修复已入库，待部署**：三处契约修复（identity_snapshot 进手写白名单、GET /v1/timeline/events 列表别名、GET /v1/resume/templates 单独注册）已提交 `ec1e658` 推至 GenzLTD/looma-zervi main（2026-11-24，仅契约修复，环境备份与未跟踪设计文档未含）。现网 api.szbolent.com 仍跑 5c273f8——**待 ec1e658 发到 106 后，生产快照 400 与 resume 405 自愈**，三端前端零改动。iOS 仓未推（剩余为未启用 scheme 地址、.hvigor/ 与双轨探测脚本，无阻塞）。
2. 测试工具备注：本轮 dumpLayout 两次返回陈旧缓存布局（与实际屏幕不符），以截图为准定性

## 与小程序端对盘建议

1. 母舰空状态（新用户无 personality）的渲染路径鸿蒙已修复，小程序端建议核对同场景（profile.personality_type 为 null/空时的画像卡）
2. JD 解析空要点问题若为 job-service 后端缺陷，则小程序端同源受影响，可交叉验证
3. 授权管理 7 scope 的 UI-后端一致性验收方法可复用（逐 scope 比对 /v1/compliance/consent/status）
4. 隐私门「未同意零网络」验证方法可复用（网关日志增量法）
