# PlanetX 跨端对齐状态

> **评估时间**: 2026-07-12  
> **评估范围**: PlanetX 本轮三项改动（identity 持久化 / team XP 双计修复 / match 三分流）在三端的对齐状态  
> **核心结论**: HarmonyOS（MyApplication）产品形态 ≠ PlanetX Web 闯关链，本轮不需改

---

## 一、三端对照总览

| 项 | PlanetX Web (:5173) | 微信小程序 | HarmonyOS（MyApplication） | 说明 |
|---|---|---|---|---|
| **identity 持久化** | ✅ 调 profile-sync 写库 | ❌ 仅 wx.storage，syncProfile 未传 identity | ⏸️ 不需改 | 鸿蒙 profileSync payload 为 `Record<string, object>`，不传 identity 行为不变 |
| **登录后路由** | ✅ resolvePostAuthScreen | ❌ 无「老用户跳过 onboarding」逻辑 | ⏸️ 不需改 | 鸿蒙无 PlanetX onboarding 页 |
| **team XP** | ✅ 已去掉双计 | ❌ 需核对 hub/index.ts | ⏸️ 不需改 | 鸿蒙无 hub 页，不存在 addXP + completeMission 双计 |
| **match 三分流** | ✅ MatchScreen 三分流 + 传播面板 | ❌ 仍是「有结果就能确认」 | ⏸️ 不需改 | 鸿蒙无 MatchPage.ets |
| **共识 API** | ✅ listConsensus / acknowledgeConsensus 已铺 | ❌ 未接 | ⏸️ 不需改 | 鸿蒙 apiRoutes.ets 中无这两条路由 |
| **deriveMatchUiState** | ✅ 从 shared-core 引入 | ❌ 需引入或复制 | ⏸️ 不需改 | 鸿蒙无 Match 页面，不调用 |

---

## 二、HarmonyOS 端详细分析

### 2.1 产品定位

HarmonyOS（MyApplication）当前产品形态：

```
C 端：求职（/v1/jobs、简历、Ask）
B 端：合伙人（/v1/job-posts、候选人匹配）← 招聘匹配，非 PlanetX match
```

**不是** PlanetX「人格 → 舰队 → 星际匹配 → 发信号」闯关链。

现有页面（全部在 `entry/src/main/ets/pages/`）：

| 文件 | 产品域 | 状态 |
|------|--------|------|
| `GamePage.ets` | 人格测试 | 本地答题 + profileSync，非闯关 |
| `HomePage.ets` | 求职首页 | 已建 |
| `JobDetailPage.ets` | 职位详情 | 已建 |
| `AiChatPage.ets` | Ask 对话 | 已建 |
| `LoginPage.ets` | 登录 | 已建 |
| `JobManagePage.ets` | HR 职位管理 | 已建 |
| `CandidateListPage.ets` | 候选人列表 | 已建 |

### 2.2 API 同步状态

| API 路由 | 鸿蒙是否已同步 | 备注 |
|----------|--------------|------|
| `GAME_PROFILE_SYNC` (`/v1/game/profile-sync`) | ✅ | GameApi.profileSync() 已同步 |
| `GAME_MATCH` (`/v1/game/match`) | ✅ | GameApi.match() 已同步，但无页调用 |
| `GAME_MISSION_COMPLETE` (`/v1/game/mission-complete`) | ✅ | 已同步，无页调用 |
| `GAME_FLEET_*` | ✅ | 已同步 |
| `listConsensus` | ❌ | 未在 shared-core 中定义，或脚本未同步 |
| `acknowledgeConsensus` | ❌ | 同上 |

同步脚本：`scripts/sync-shared-core.mjs`（最后执行 2026-07-12 01:45）

### 2.3 identity 字段说明

后端 `/v1/game/profile-sync` 的 `identity` 为可选字段：
- 鸿蒙若不传 → 行为不变，无影响
- 将来若在鸿蒙做 PlanetX 身份选择 → 届时在 GamePage（或新页面）payload 中加 identity 即可

---

## 三、将来鸿蒙接入 PlanetX 的 Checklist（P2+）

若决定在鸿蒙做完整 PlanetX 闯关链，需要：

| # | 场景 | 工作项 |
|---|------|--------|
| 1 | 新建 Match 页 | 创建 `MatchPage.ets`，调 `GameApi.match()` |
| 2 | 同步共识 API | 确保 shared-core 含 listConsensus/acknowledgeConsensus，自动同步到鸿蒙 |
| 3 | store 层 | 建立 match store（状态管理、deriveMatchUiState） |
| 4 | identity | profileSync 传 identity 字段 |
| 5 | 路由 | main_pages.json 注册 MatchPage |

---

## 四、跨端同步维护机制

| 端 | shared-core 同步方式 | 频率 |
|----|---------------------|------|
| Web (frontend/packages/planetx) | pnpm workspace 直接引用 | 实时 |
| 微信小程序 (frontend/packages/miniprogram) | pnpm workspace 直接引用 | 实时 |
| HarmonyOS (MyApplication) | `scripts/sync-shared-core.mjs` 脚本复制 | 手动执行 |

**注意**: 鸿蒙是通过脚本“镜像”shared-core 的，不是 pnpm workspace。类型/路由的变更会自动跟随，但页面逻辑需手动对齐。

---

## 五、本轮结论

```
PlanetX 三项（identity / team XP / match 三分流）
  ├── Web :5173        ✅ 已完成
  ├── 微信小程序        ❌ 需单独改（pages/match + store + api）
  └── HarmonyOS         ⏸️ 不改
                        （非 PlanetX 闯关域，无 MatchPage，无共识 API）
                        （shared-core 类型/路由变更会通过脚本自动感知）
```
