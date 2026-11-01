# Figma 工程文件适配要求清单

> 目标平台：HarmonyOS ArkUI  
> 设计基准：375 × 812（iPhone X，对应 `750vp` 设计宽度）  
> 使用方法：逐条验收，✅ 通过 / ❌ 不通过

---

## P0 — 必须满足

### 1. 画板尺寸
- [ ] 所有页面 Frame 宽度统一为 **375px**
- [ ] 高度按内容实际需要，推荐 812 / 1624（含可滚动区域）

### 2. Auto Layout 覆盖
- [ ] 所有 UI 区域使用 **Auto Layout**（垂直/水平/Wrap），禁止裸 Frame 手动定位
- [ ] 绝对定位元素使用 **Absolute Position** 置于 Auto Layout Frame 内

### 3. 颜色 & 文本 Styles 绑定
- [ ] 所有颜色绑定为 **Figma Color Variables**，不裸写 `#hex`
- [ ] 所有文本绑定为 **Figma Text Styles**，字体/字重/字号/行高在同一 Style 中定义

---

## P1 — 强烈建议

### 4. 组件状态（Variants）
- [ ] 每个可交互组件至少包含四个 Variant：
  - [ ] `default` — 默认态
  - [ ] `pressed` — 按下态
  - [ ] `disabled` — 禁用态
  - [ ] `loading` — 加载态（涉及网络请求的组件）

### 5. 页面状态覆盖
- [ ] 每个列表页/详情页至少包含四种状态：
  - [ ] 正常态（列表有数据）
  - [ ] 空数据态（Empty State，含插图和提示文案）
  - [ ] 加载中态（Skeleton Screen 骨架屏）
  - [ ] 网络错误态（含重试按钮）

### 6. 设计 Token 体系
- [ ] 间距阶梯：`xs=4 / sm=8 / md=16 / lg=24 / xl=32 / xxl=48`
- [ ] 圆角阶梯：`sm=4 / md=8 / lg=12 / xl=16 / full=9999`
- [ ] 字体阶梯：标题 / 正文 / 辅助文字，明确字号+行高

---

## P2 — 按需提供

### 7. 图标资产
- [ ] 图标全部为 **可导出组件**（右侧 Export 面板添加 SVG）
- [ ] 不嵌入画布，独立为 Frame 或 Component
- [ ] 统一 24×24 或 32×32 画板，四周留 2px 安全边距

### 8. 暗黑模式（如有）
- [ ] 颜色使用**语义化 Token 命名**：`bg-primary` / `text-primary` / `border` 等
- [ ] 或提供独立的 Dark Mode 变量集合

### 9. 页面层级标注
- [ ] 每个页面 Frame 内按结构分组并命名，示例：

```
JobDetailPage
├── NavBar（固定顶部，h=44vp）
├── ScrollContent（flex:1 可滚动）
│   ├── CompanyCard
│   ├── JobInfoSection
│   └── DescriptionSection
└── BottomBar（固定底部，h=56vp）
```

---

## 交付物清单

| 文件 | 要求 | 验收 |
|------|------|:--:|
| `looma-harmonyos.fig` | Figma 主工程文件 | [ ] |
| `design-tokens.json` | Figma Variables 导出的 Token 文件 | [ ] |
| `icons/*.svg` | 全部图标的 SVG 导出包 | [ ] |
| `README.md` | 设计说明：字体阶梯、栅格系统、交互规范 | [ ] |
| `changelog.md` | 版本变更记录 | [ ] |

---

## ArkUI 不支持的特性（提前告知设计师）

| Figma 特性 | 替代方案 |
|-----------|---------|
| 高斯模糊 `background-blur` | ⚠️ 仅支持 `backdropBlur`，效果有限 |
| 混合模式 `multiply/overlay` | ❌ 不支持，用透明度叠加近似 |
| 复杂多锚点渐变 | ⚠️ 仅支持 `.linearGradient` 两点渐变 |
| 自定义字体 | ⚠️ 需额外 `.ttf` 引入，否则退化为系统字体 HarmonyOS Sans |
| 复杂阴影（多层）| ⚠️ 单层 `shadow` 可用，多层需图片模拟 |

---

> **给设计师的一句话：**  
> **所有布局用 Auto Layout，颜色/文本全部绑定 Variables/Styles，每个组件配齐 default/pressed/disabled/loading，图标独立导出 SVG。**
