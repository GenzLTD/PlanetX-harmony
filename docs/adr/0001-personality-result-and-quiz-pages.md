# ADR 0001：人格测评拆成可唤起的页，结果单独成页

- 状态：已接受；①②③ 已实施
- 日期：2026-11-09
- 范围：鸿蒙 `PlanetX-harmony` 为主；iOS `zervi-ios` 只补结果展示。两端统一的是「结果」这个产物，承载方式按平台各自来。
- 决策顺序：① 结果页 → ② 测评页 → ③ 母舰瘦身

## 背景

### 鸿蒙现状

底栏「母舰」指向 `pages/GamePage`（`AppTabBar.ets:13`）。启动页 `pages/Index.ets` 初始化完登录态后 `replaceUrl` 到 `pages/GamePage`，所以 tab 根页就是 `GamePage`，底栏切页也是 `replaceUrl`（`AppTabBar.ets` 顶部注释：「当前页用 `replaceUrl`，避免 Tab 越点越深」）。

`GamePage.ets` 现 941 行，`@State mode = 'hub'`，`build()` 里三分支：`hub` / `quizFinished → buildResult` / 否则 `buildQuiz`。三态同处一页。

历史演进：

| 时间 | 提交 | 形态 |
|---|---|---|
| 11-02 | `c689a36` | 611 行，无 `mode` 字段，`@State step` + `currentQuestion`，只有答题与结果两态，8 题 `QUIZ_QUESTIONS` 写在页面里 |
| 11-08 | `8a9368c` | 加 `mode = 'hub'`，档案卡、舰队、匹配接进来；旧两态留作 `quiz` / `result`。同笔提交新建 `QuizGamePage`（星海答题，走 `POST /v1/game/start`），与这 8 题无关 |
| 11-09 | `25f0c95` | 修「8 题选项不随题目刷新」，改为选项直连子组件 |

文件头注仍写「PlanetX 星际人格测试页」，与实际职责已不符。

结果态本身是完整的：`buildResult` 有 emoji、名字、tagline、特质标签、描述和分享卡，「复制分享文案」+「重新测试」。但它是 `GamePage` 的一个 mode，`pages/GamePage` 这个路由打开时一律落在 `hub`，结果没有自己的地址。

### iOS 现状

`App/HubView.swift`（503 行）。同一套本地题在 `PersonalityQuizSheet` 里，用 `.sheet(isPresented: $showQuiz)` 盖在母舰上。答完第 8 题 `onFinish` → `showQuiz = false`，sheet 直接关掉；随后 `finishPersonality` 写回档案卡（`personalityName/Emoji/Tagline`）并 `section = 2` 切到档案分段。没有结果页。

### 跨入口的实际情况

| 入口 | 现在 | 代价 |
|---|---|---|
| 母舰 CTA / 档案卡「重新测试」 | 页内 `mode = 'quiz'` | 无 |
| `MatchPage.ets:110`、`:262` | `router.replaceUrl({ url: 'pages/GamePage', params: { startQuiz: true } })` | 匹配页被换掉，答完回不到匹配现场 |
| 登录后落地（`LoginPage.ets:48`、`:280`） | `replaceUrl` 到 `pages/GamePage`，不带 `startQuiz` | 无 |
| 舰队（尚未接入） | — | 再接就再加第 4 个 flag |

`GamePage.aboutToAppear` 里读 `params['startQuiz'] === true` 就直接置 `mode = 'quiz'`——跨页唤起测评只能靠「换掉自己 + 传参」。

答题与结果两态都不渲染 `AppTabBar`（只在 `buildHub` 里，`GamePage.ets:459`），进去后只剩返回键。

进度在 `@State`（`traitCounts`、`step`、`selectedIndex` 等），切 tab 或杀进程即丢，无断点续答。

### 判断

按「任意入口唤起、断点续答、结果能单独打开」三条衡量：

- iOS 命中前两条（容器能盖在当前页上、随时可关），缺结果页——答完只留一句 `notice` 文案和卡片上的文字变化。
- 鸿蒙三条都不命中：只能靠换掉当前页唤测评；进度不持久；结果出不去。

元服务少占一条路由有道理，但代价随入口数线性增长，而「结果要给别人打开」是结构问题，改 `mode` 名字解决不了。

## 决定

按 ① → ② → ③ 做。先有能单独打开的结果，再把测评从母舰页抽出去，最后母舰只留档案。每一步可独立发布、可独立回滚。

星海答题 `QuizGamePage` 不动。登录仍 `replaceUrl` 到 `pages/GamePage`。不把测评改成进门必过。

### ① 结果页

新路由 `pages/PersonalityResultPage`。

**进入方式：**

- 答完 8 题后 `pushUrl` 进入，参数 `type` 为人格显示名（`personality_type` 已存的 6 个名字之一，如 `星云艺术家`），`source` 见表。
- 母舰档案卡已有人格时 `pushUrl` 进入，`source=hub`。不带 `type` 时页面自己读 `GET /v1/game/profile`。

> **为什么 ① 用 `pushUrl` 而不是 `replaceUrl`**：`GamePage` 是 router 栈里的 tab 根页（`Index` → `replaceUrl` → `GamePage`，底栏切页同为 `replaceUrl`）。从它 `replaceUrl` 到结果页，等于把 tab 根页从栈里换掉，结果页返回时栈内已无母舰，底栏的语义也断了。① 阶段测评仍在 `GamePage` 内，所以必须 `pushUrl`，返回即回母舰。`replaceUrl` 留到 ② 之后用，那时测评本身是 push 进来的独立页，替换它才能不在栈上留残页。

**答完后的顺序**（`finishQuiz` 内）：

1. `computePersonality(traitCounts)` 得到结果
2. `syncPersonality` 成功（`personality_type` = 显示名，`personality_detail` = `tagline + ' | ' + desc`，见 `GamePage.ets:368-369`）
3. `completeMission('personality')`
4. 清空进度键
5. **`this.mode = 'hub'` 复位**，再 `pushUrl` 到结果页

第 5 步的复位不能省：`pushUrl` 只是压栈，`GamePage` 仍在下面且仍停在 `quiz`/`result` 态；不复位的话用户从结果页返回会看到半截答题界面。

**页面内容**从现在的 `buildResult` 搬过来：emoji、名字、tagline、特质标签、描述、分享卡。文案按显示名查本地人格表（`GamePage.ets:118` 起，6 条），不解析 `personality_detail`——鸿蒙存的是 `tagline | desc` 拼接串，iOS 存的是 JSON，两边格式本来就不同。

**「复制分享文案」必须真的写入剪贴板。** 现在的 `copyShareText()`（`GamePage.ets:401-403`）只 `promptAction.showToast`，没写任何东西。`getShareText()`（`:397-399`）的文案是齐的。仓内已有可直接照抄的用法：`FleetPage.ets:194-195` 的 `pasteboard.createData(MIMETYPE_TEXT_PLAIN, ...)` + `getSystemPasteboard().setData(...)`。

**主按钮按 `source` 决定文案，动作一律 `router.back()`：**

| source | 按钮文案 |
|---|---|
| `match` | 回到匹配 |
| `fleet` | 回到舰队 |
| `hub`、`retake` | 回到母舰 |

**「重新测试」在 ① 阶段**：`router.back()` 回母舰，同时置 `AppStorage.px_personality_retake = true`；`GamePage.onPageShow` 读到该标记就清空进度并走现有 `startPersonalityQuiz()`，然后清标记。这样 ① 不新增路由跳转，按钮语义也不丢。② 之后改为 `replaceUrl` 到测评页，并沿用进入结果页时的 `source`（`hub` / `match` / `fleet`）。不要改写成 `retake`，否则按钮写成「回到母舰」，`back()` 却回到匹配或舰队。

**这一步要删掉 `GamePage` 的结果态**：`buildResult`、`resultName/Emoji/Tagline/Desc/Traits` 以及只为它服务的状态一并移除。`GamePage` 不再有任何结果 UI。

**iOS 同批做，仍用 sheet，不加 tab。** 第 8 题之后先在 sheet 内展示同一套结果（emoji、名字、tagline、特质、复制），用户关闭 sheet 才回到母舰；档案卡照旧更新，`section = 2` 保留，但不再用它代替结果。分享文案与鸿蒙保持一致（同一句，同一 emoji）。

### ② 测评页

新路由 `pages/PersonalityQuizPage`。

题库、人格表、`computePersonality` 从 `GamePage.ets` 挪到 `entry/src/main/ets/personality/quizBank.ets`，两页共用。页面只持有当前题号、已选下标、特质计数。

**选项组件直接绑当前题**，不要「父级持有数组再逐层下发」——`25f0c95` 那个 bug 的根因是页面同时持有题库、计数、选中态、档案、加载态五类状态，重建路径太深；拆页时顺手把这类问题消灭掉。

唤起一律 `pushUrl`，不再换掉调用方：

| 调用方 | 现在 | 改后 |
|---|---|---|
| 母舰 CTA、档案卡「重新测试」 | `mode = 'quiz'` | `pushUrl`，`source=hub` |
| `MatchPage.ets:110`、`:262` | `replaceUrl` + `startQuiz` | `pushUrl`，`source=match` |
| 结果页「重新测试」 | 见 ① 的 back+flag | `replaceUrl` 到测评页，沿用当前 `source` |
| 舰队（尚未接入） | — | 同一契约，`source=fleet` |

`GamePage` 的 `startQuiz` 参数与 `aboutToAppear` 里那段读取一并删除。

**答完**：`profile-sync` → `completeMission('personality')` → 清进度 → `replaceUrl` 到结果页。栈上不留测评页，调用方还在下面，结果页 `back()` 一次即回到匹配 / 母舰 / 舰队。

**`MatchPage` 改为 `onPageShow` 重新 `loadGuard()`**：现在只有 `aboutToAppear`（`:38`、`:45`；`:176` 是任务提交后重载），从测评返回不会重跑，匹配前置卡会仍显示「去测评」。

### 进度要活过杀进程

`AppStorage` 随进程结束清空，光靠它做不到断点续答。在 `EntryAbility.onCreate`（`entryability/EntryAbility.ets:11`，现已存在，本次只在末尾加两行 `persistProp`）用 `PersistentStorage` 把两个键挂到 `AppStorage` 上，页面用 `@StorageLink` 读写：

| 键 | 类型 | 默认 | 含义 |
|---|---|---|---|
| `px_personality_step` | number | `0` | 下一题下标，0–7 |
| `px_personality_counts` | string | `'{}'` | 特质计数的 JSON 串 |

```ts
PersistentStorage.persistProp('px_personality_step', 0);
PersistentStorage.persistProp('px_personality_counts', '{}');
```

不存当前选项（`selectedIndex`）——它只在一题的作答瞬间有意义，存了反而会出现「题目回来了、高亮也回来了」的错位。`step` 越界，或 `counts` JSON 解析失败，两个键一起重置为默认。同步成功、或用户确认重新测试时清空。

### 不挂底栏

测评页和结果页都不放 `AppTabBar`。它们是被 push 进来的页，和 `FleetPage`、`MatchPage` 一样只保留返回；底栏只挂在母舰根页上。这与现状一致（现在 quiz/result 态本来也没有底栏），不是新增约定。

### ③ 母舰瘦身

`GamePage` 只保留：档案卡、三个入口（星海答题、舰队、星域匹配）、人格结果摘要（已有人格时可点进结果页）。

删除 `mode`、`QUIZ_QUESTIONS`、`buildQuiz`、`buildResult` 及只为这三态服务的状态与 `import`。头注改为母舰页。

`main_pages.json` 在 ①、② 分别增加一行，其余（`QuizGamePage`、`FleetPage`、`MatchPage`）不动：

```json
"pages/PersonalityResultPage",
"pages/PersonalityQuizPage"
```

## 路由表与栈

| 场景 | 栈 |
|---|---|
| 匹配 → 测评 → 结果 | `MatchPage → PersonalityQuizPage` →（答完 `replaceUrl`）`MatchPage → PersonalityResultPage` →（back）`MatchPage` |
| 母舰 → 测评 → 结果 | `GamePage → PersonalityQuizPage` →（`replaceUrl`）`GamePage → PersonalityResultPage` →（back）`GamePage` |
| 母舰看已有结果 | `GamePage → PersonalityResultPage` →（back）`GamePage` |
| ①阶段（测评还在 GamePage 内） | `GamePage`（quiz 态）→（`pushUrl`）`GamePage → PersonalityResultPage` →（back）`GamePage`（hub 态） |

## 明确不做

- **不合并三份题库。** 现状三份：鸿蒙 `GamePage.ets` 内 `QUIZ_QUESTIONS`、iOS `App/HubView.swift` 内 `PlanetQuiz`、小程序 `planetx-miniprogram/packages/shared-core/src/constants/quiz.ts`（3056 B，2026-11-02）。② 只把鸿蒙那份挪到 `quizBank.ets`，仍靠人工对齐，合并另开任务。
- **不改星海答题，不动 `/v1/game/start`。**
- **不做公网结果 URL。** 这次可打开的是应用内路由 + 已存的 `personality_type`；域名与备案未就绪，分享先给剪贴板文案。
- **不给 iOS 加母舰 tab** 来「和鸿蒙长得一样」。iOS 继续 sheet 唤起。
- **不把测评做成进门必过**，也不在登录后强制插入。

## 备选方案与未采纳理由

| 方案 | 为什么不 |
|---|---|
| 只把 `mode` 改个名字 / 拆成子组件，仍留在一页 | 解决不了「结果要被别人打开」和「任意入口唤起」；入口每加一个就多一个 flag |
| ①②③一次做完 | 三步都会动 `main_pages.json` 与 `GamePage`，一次合入出问题难定位；① 单独就能上线，先拿增长收益 |
| 鸿蒙也用「盖在当前页上」的模态 | 鸿蒙侧跨页传参、返回栈没有 iOS `.sheet` 那套原生语义，硬做成本高于独立页；且结果仍需独立路由，模态解决不了分享 |
| 进度只用 `AppStorage` | 进程结束即丢，等于没有断点续答；`PersistentStorage` 是把这个能力补齐的最小改动 |
| 用 `personality_detail` 反解文案 | 两端格式不同（鸿蒙 `tagline \| desc` 拼接，iOS JSON），反解必然分叉；改按显示名查本地表 |

## 后果

**正面**

- 结果第一次有了地址，能深链、能回到调用方，裂变入口才成立。
- 测评对任意入口开放，`replaceUrl` 换掉调用方那类丢上下文的问题消失。
- 杀进程不再丢进度。
- `GamePage` 从 941 行降到「档案 + 入口」，`25f0c95` 那类状态 bug 的土壤被移除。

**负面 / 需盯的点**

- 多两条路由，元服务包体与路由表各增一点；换来的是结果可寻址，值得。
- `pushUrl` 后 `GamePage` 仍在栈内且持有 quiz 状态，必须显式复位 `mode`，这是本次最容易漏的一处。
- 新增两个持久化键，升级时要考虑旧版本残留（键不存在按默认处理即可，不需要迁移）。
- iOS 与鸿蒙的结果展示会短暂分叉（iOS 在 sheet 内、鸿蒙在独立页），文案必须同源，否则「同一个结果两副面孔」。

## 验收

**①** 答完落到结果页，能看到 emoji、名字、tagline、特质、描述；母舰卡片能打开同一页；复制后剪贴板真有内容（黏贴出来对一下）；从母舰打开再返回仍在母舰；返回时母舰停在档案态而不是答题态；`GamePage` 不再有任何结果 UI。

**②** 从匹配进入测评，匹配页还在栈里，答完返回落回匹配且前置卡已刷新；答到一半杀掉进程，重开落在未完成的那一题，已计数保留；切走再回来不重置；选项跟着当前题走（对 `25f0c95` 做回归）；母舰、匹配、结果页三个入口都能唤起，`source` 正确。

**③** `GamePage` 里搜不到 `QUIZ_QUESTIONS`、`mode`、`buildQuiz`、`buildResult`、`startQuiz`；头注描述的是母舰。

## 实施记录（①）

改动文件：

| 文件 | 变化 |
|---|---|
| `pages/PersonalityResultPage.ets` | 新增，340 行。结果 UI 从 `buildResult` 迁入；`type`+`source` 参数；复制改真写剪贴板；主按钮按 `source` 定文案、动作 `router.back()`；`重新测试` 置 `px_personality_retake` 后 `back()` |
| `personality/personalityBank.ets` | 新增。人格表 6 条 + `computePersonality` + `findPersonalityByName` + `getPersonalityEmoji` + `buildShareText`，母舰页与结果页共用 |
| `pages/GamePage.ets` | 941 → 724 行。删 `buildResult`、5 个结果态、`getShareText`/`copyShareText`、`quizFinished`、本地人格表与 emoji 方法；`finishQuiz` 改为「同步 → 任务奖励 → 清进度 → 复位 hub → `pushUrl`」；新增 `onPageShow` 接 `px_personality_retake`；档案卡加「查看结果 ›」入口 |
| `entryability/EntryAbility.ets` | `onCreate` 加两行 `PersistentStorage.persistProp`（`px_personality_step` / `px_personality_counts`） |
| `resources/base/profile/main_pages.json` | 加 `pages/PersonalityResultPage` |

两处与上文措辞的偏差，按实现修正：

1. **人格表落在 `personality/personalityBank.ets`，不是等 ② 一起进 `quizBank.ets`。** 结果页要按显示名查文案，若把表留在 `GamePage` 就得从页面 import 页面，或复制出第 4 份；按「表 / 题库」拆两个文件更清楚。② 只需把 `QUIZ_QUESTIONS` 挪进 `quizBank.ets` 并 import 本文件的 `computePersonality`。
2. **`syncPersonality` 改为带 `onDone` 回调，成功与失败都继续跳转。** 上文写「同步成功后再跳」，实现上若网络失败就把用户卡在最后一题；改为落地即跳，`submitLoading` 遮罩盖住等待过程。

`GamePage` 行号已随 ① 变动，下方事实索引记录的是 ① 之前的位置，仅作为决策依据留档。

## 实施记录（②③）

② 把测评抽成独立页，③ 的母舰删除跟着做完：答题态已经没有留下的理由，`mode` 再留着就是第二套测评。

| 文件 | 变化 |
|---|---|
| `personality/quizBank.ets` | 新增。8 题从 `GamePage` 原样迁入。人格表仍在 `personalityBank.ets`，本页 `computePersonality` 从那里引 |
| `pages/PersonalityQuizPage.ets` | 新增。只持有题号、选中下标、特质计数；选项直连当前题。进度用已挂上的 `px_personality_step` / `px_personality_counts`。`step` 越界或计数 JSON 解析失败时两个键一起重置。不存 `selectedIndex`。答完：同步 → 任务奖励 → 清进度 → `replaceUrl` 到结果页，并带上进入时的 `source`。同步失败也跳转，与 ① 一致，同时清进度，避免已算完的题再被续答 |
| `pages/GamePage.ets` | 只留档案卡、三个入口、人格摘要。删 `mode`、`buildQuiz`、`startQuiz`。空档案「开始测评」`pushUrl` 且不清理进度；档案卡「重新测试」先清进度再 `pushUrl`，`source=hub`。`onPageShow` 刷新档案，从结果页回来看得到新人格。头注改为母舰页 |
| `pages/PersonalityResultPage.ets` | 「重新测试」清进度后 `replaceUrl` 到测评页，`source` 沿用进入结果页时的调用方（hub / match / fleet），不再写成 `retake`。不再写 `px_personality_retake` |
| `pages/MatchPage.ets` | 两处唤测评改为 `pushUrl`，`source=match`。`loadGuard()` 改到 `onPageShow`，从测评返回会刷新前置卡 |
| `main_pages.json` | 加 `pages/PersonalityQuizPage` |

舰队入口仍未接。`source=fleet` 测评页已认，等舰队页接上同一契约。

## 实施记录（iOS 结果）

`HubView` 的 sheet 在第 8 题后先展示 emoji、名字、标语、特质、描述和复制，不再答完即关。复制和「发送星际信号」都用 `PlanetQuiz.shareText`，与鸿蒙 `buildShareText` 同一句、同一 emoji。用户关闭 sheet 之后才写档案并切到档案分段。

小程序结果页本来就有这套展示。`hydratePersonality` 改为六种显示名只查本地表：iOS 的残缺 JSON 和鸿蒙的「标语 | 描述」都不再覆盖特质和描述。四字母试用仍读本端 JSON。复制文案与两端同一句，末尾另附邀请路径；好友卡片和朋友圈标题都用「名字 + 标语」。

## 附：事实索引

| 断言 | 位置 |
|---|---|
| 底栏指向母舰、切页用 `replaceUrl` | `components/AppTabBar.ets:13`、文件头注 |
| 启动页 `replaceUrl` 到 `GamePage` | `pages/Index.ets:35`（离线兜底分支）及登录成功分支 |
| 三态同页 | `pages/GamePage.ets:409-416`（`build()`） |
| 结果态无底栏 | `pages/GamePage.ets:459`（`AppTabBar` 仅在 `buildHub`） |
| 同步 payload | `pages/GamePage.ets:363-369` |
| 分享文案与只弹 toast | `pages/GamePage.ets:395-403` |
| 剪贴板正确写法 | `pages/FleetPage.ets:194-195` |
| 匹配页 `replaceUrl` 唤测评 | `pages/MatchPage.ets:110`、`:262` |
| 匹配页只在 `aboutToAppear` 刷新 | `pages/MatchPage.ets:38`、`:45` |
| `startQuiz` 读取 | `pages/GamePage.ets:268-271` |
| `EntryAbility.onCreate` 已存在 | `entryability/EntryAbility.ets:11` |
| iOS sheet 与答完即关 | `App/HubView.swift:83`（`.sheet`）、`:405-411`（`choose`，第 8 题直接 `onFinish`，`:408`） |
| iOS 写回档案并切段 | `App/HubView.swift:280-296`（`finishPersonality`，`section = 2` 在 `:295`） |
| 小程序题库 | `planetx-miniprogram/packages/shared-core/src/constants/quiz.ts` |
