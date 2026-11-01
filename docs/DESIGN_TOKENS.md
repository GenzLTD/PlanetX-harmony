# PlanetX 元服务 · 视觉统一规范

> 更新：2026-08-07 · 对齐 `HARMONY_TOKEN_CONSTRAINT_DIFF`（looma-zervi）  
> 对照：H1 系统卡片入口 / H2 免安装答题

## 产品形态

- `bundleType`: `atomicService`
- `installationFree`: `true`
- 应用名：`PlanetX`

## Token 真源

| 文件 | 内容 |
|------|------|
| `ets/theme/Colors.ets` | 鸿蒙蓝 `#007DFF`、品牌橙 `#FF7B32`、紫 `#875DEF`、页底 `#F1F3F5`、表面 `#F7F8FA`、T1/T2/T3 |
| `ets/tokens/BrandTokens.ets` | 组件级封装（CTA/选项/搜索/阴影），**别名指向 Colors** |
| `ets/theme/Typography.ets` | 18/16/14/12/11 阶梯 |
| `ets/theme/Spacing.ets` | 卡片 16–24、胶囊 ≥22 |
| `resources/.../color.json` | 资源层同色值 |

上游分析文档（Web monorepo）：  
`/Users/jason/Projects/looma-zervi/docs/HARMONY_TOKEN_CONSTRAINT_DIFF.md`

## 使用规则

1. **页面底** `Colors.BgPage`，**白卡片** `Colors.BgCard`，次级条 `Colors.BgSurface`
2. **主 CTA** 用 `Colors.HarmonyBlue` / `BrandTokens.BtnEnabledBg`（系统服务感）
3. **选中态 / 小标签 / 图标点缀** 用 `Colors.Brand` 橙、`Colors.Purple`
4. 禁止暗色底、强发光、游戏霓虹；禁止页面内散落第二套 hex
5. 新页面一律从 `theme` / `BrandTokens` 引入

## 本轮已落地

- Token：Colors / BrandTokens / color.json / float.json
- 组件：`LmButton` primary、`PrimaryCTA`、`OptionItem`、`QuizProgressBar`、`PlanetHero`
- 页面：`ServiceEntry`（立即测试→蓝）、`GamePage` 答题/结果主 CTA、`LoginPage` 主按钮

## 仍待统一（下一轮）

- `ResumePage` / `Job*` / `Partner*` / `CandidateListPage` 仍有 Tailwind 紫 `#4F46E5` 硬编码
- 正式图标与提审材料
