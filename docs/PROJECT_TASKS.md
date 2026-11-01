# Looma 鸿蒙元服务开发任务清单

> **项目**: C端 AI 求职（/v1/jobs、简历、Ask）+ B端 HR SaaS（/v1/job-posts、候选人匹配）  
> **⚠️ 产品定位说明**: 本仓鸿蒙产品形态≠ PlanetX Web「人格→舰队→星际匹配→发信号」闯关链。  
> 　 本仓侧重 HR/招聘场景，非 PlanetX 游戏域。PlanetX 跨端对齐参见 [PLATFORM_ALIGNMENT.md](./PLATFORM_ALIGNMENT.md)。  
> **目标**: 鸿蒙元服务适配 + 生态服务商认证  
> **更新时间**: 2026-07-12  
> **状态**: 🚀 开发中

---

## 📊 项目概览

| 指标 | 状态 |
|------|------|
| **项目骨架** | ✅ 已完成 |
| **平台适配层** | ✅ 已完成 |
| **shared-core 同步** | ✅ 已完成（脚本自动同步） |
| **兼容性验证** | ✅ 已完成 |
| **Page 页面** | 🚧 12 页已建，持续迭代 |
| **UI 组件库** | 🚧 待开发 |
| **测试与优化** | ⏳ 待开始 |

---

## ✅ 已完成任务

### 阶段一：项目初始化 (2026-07-07)

- [x] 创建鸿蒙项目骨架
  - [x] 扩展目录结构
  - [x] 创建 shared-core 模块
  - [x] 创建 platform-adapter 模块
  - [x] 创建 common 模块
  - [x] 创建页面目录结构

- [x] 生成平台适配层代码
  - [x] 网络请求适配器 (HarmonyNetworkAdapter)
  - [x] 本地存储适配器 (HarmonyStorageAdapter)
  - [x] 认证适配器 (HarmonyAuthAdapter)
  - [x] 设备信息适配器 (HarmonyDeviceAdapter)
  - [x] 平台适配器工厂 (PlatformFactory)

- [x] 创建 shared-core 核心模块
  - [x] 类型定义 (User, Quiz, Api)
  - [x] 工具函数 (date, validate, common)
  - [x] API 配置和错误处理

- [x] 验证 ArkTS 兼容性
  - [x] 创建兼容性测试类
  - [x] 创建测试页面
  - [x] 更新主页面导航

---

## 🚧 进行中任务

### 阶段二：核心功能开发

#### 2.1 认证模块
- [x] 邮箱密码登录
  - [x] 创建登录页面 UI (LoginPage)
  - [x] 实现表单验证
  - [x] 调用后端登录 API
  - [x] 处理登录状态管理 (HarmonyAuthAdapter)
- [ ] 实现华为账号登录
  - [ ] 配置华为开发者联盟 Client ID
  - [ ] 实现 OAuth 2.0 授权流程
  - [ ] 处理授权码换取 Token
  - [ ] 保存认证状态

#### 2.2 用户模块
- [ ] 用户信息管理
  - [ ] 创建用户中心页面
  - [ ] 实现用户信息展示
  - [ ] 实现用户信息编辑
  - [ ] 实现头像上传

#### 2.3 人格测试模块 (PlanetX Quiz)
- [x] 测试流程实现 (GamePage.ets)
  - [x] 8 道单选题，每选项映射 TraitKey
  - [x] 统计特质计数 → Top2 组合 → 人格类型
  - [x] 调用 profileSync 同步到后端
- [x] 测试结果展示 (GamePage 内联结果页)
  - [x] 人格名称 + Emoji + Tagline + 描述
- [ ] 结果分享（待接入鸿蒙分享 API）

#### 2.4 C 端求职模块
- [x] 首页 (HomePage.ets) — 职位列表入口
- [x] 职位详情 (JobDetailPage.ets)
- [x] AI 对话 (AiChatPage.ets) — Ask API 接入
- [ ] 简历管理页
- [ ] 简历上传/解析

#### 2.5 B 端 HR SaaS
- [x] 职位管理 (JobManagePage.ets)
- [x] 候选人列表 (CandidateListPage.ets)
- [ ] 候选人详情
- [ ] 候选人匹配（招聘域，非 PlanetX match）

---

## ⏳ 待开始任务

### 阶段三：UI 组件库

#### 3.1 基础组件
- [ ] 按钮组件 (LmButton)
- [ ] 输入框组件 (LmInput)
- [ ] 卡片组件 (LmCard)
- [ ] 列表组件 (LmList)
- [ ] 对话框组件 (LmDialog)
- [ ] 加载组件 (LmLoading)

#### 3.2 业务组件
- [ ] 问题卡片组件 (QuizQuestionCard)
- [ ] 结果图表组件 (ResultChart)
- [ ] 用户头像组件 (UserAvatar)
- [ ] 职位卡片组件 (JobCard)

#### 3.3 主题系统
- [ ] 定义颜色变量
- [ ] 定义字体样式
- [ ] 定义间距规范
- [ ] 实现主题切换

### 阶段四：页面开发

#### 4.1 认证页面
- [x] 登录页 (LoginPage.ets)
- [ ] 注册页
- [ ] 忘记密码页

#### 4.2 测试页面
- [x] 人格测试页 (GamePage.ets) — 含答题+结果
- [ ] 测试历史页

#### 4.3 用户页面
- [ ] 用户中心页
- [ ] 个人信息页

#### 4.4 C端求职页面
- [x] 首页 (HomePage.ets)
- [x] 职位详情 (JobDetailPage.ets)
- [x] AI对话 (AiChatPage.ets)

#### 4.5 B端HR SaaS页面
- [x] 职位管理 (JobManagePage.ets)
- [x] 候选人列表 (CandidateListPage.ets)

### 阶段五：测试与优化

#### 5.1 单元测试
- [ ] shared-core 模块测试
- [ ] platform-adapter 模块测试
- [ ] 工具函数测试

#### 5.2 集成测试
- [ ] 认证流程测试
- [ ] 测试流程测试
- [ ] API 调用测试

#### 5.3 性能优化
- [ ] 启动时间优化
- [ ] 内存占用优化
- [ ] 网络请求优化
- [ ] UI 渲染优化

### 阶段六：发布准备

#### 6.1 应用配置
- [ ] 配置应用图标
- [ ] 配置启动页
- [ ] 配置应用名称和描述
- [ ] 配置权限声明

#### 6.2 应用市场
- [ ] 准备应用截图
- [ ] 准备应用描述文案
- [ ] 准备隐私政策
- [ ] 提交华为应用市场审核

---

## 🔄 PlanetX 跨端对齐状态（2026-07-12）

> **关键结论**: 本仓 HarmonyOS 产品形态 ≠ Web PlanetX 闯关链，本轮三项改动不需同步。  
> 详细分析见 [PLATFORM_ALIGNMENT.md](./PLATFORM_ALIGNMENT.md)

| 项 | Web (:5173) | 微信小程序 | HarmonyOS | 说明 |
|---|---|---|---|---|
| **identity 持久化** | ✅ 已改 | ❌ 需改 | ⏸️ 不需改 | 鸿蒙 profileSync 传 identity 为可选，不传行为不变 |
| **team XP 双计** | ✅ 已去 | ❌ 需核对 | ⏸️ 不需改 | 鸿蒙无 hub 页调 missionComplete，不存在双计 |
| **match 三分流** | ✅ 已做 | ❌ 需改 | ⏸️ 不需改 | 鸿蒙无 MatchPage.ets，仅 GAME_MATCH 路由已同步 |
| **共识 API** | ✅ 已铺 | ❌ 未接 | ⏸️ 不需改 | 鸿蒙无 listConsensus / acknowledgeConsensus，API 路由也未同步 |

**鸿蒙将来若要接入 PlanetX 闯关链**（P2+）：需新建 MatchPage + store + 同步 endpoints，可参考 PLATFORM_ALIGNMENT.md 的 Checklist。

---

## 📋 监管合规任务（线A）

### A1. ICP 备案
- [ ] 准备备案材料
  - [ ] 营业执照副本
  - [ ] 法人身份证
  - [ ] 域名证书
  - [ ] 网站负责人身份证
- [ ] 阿里云提交备案申请
- [ ] 等待工信部短信核验
- [ ] 等待广东省通信管理局审核
- [ ] 获取备案号

### A2. 微信小程序备案
- [ ] 微信后台提交备案
- [ ] 选择服务类目
- [ ] 等待审核通过

### A3. ICP 许可证 (B25)
- [ ] 确认社保记录充足 (3个月)
- [ ] 准备申请材料
- [ ] 提交广东省通信管理局
- [ ] 等待审核通过

### A4. 人力资源服务许可证
- [ ] 确认场地达标
- [ ] 准备申请材料
- [ ] 提交深圳市人社局
- [ ] 等待实地核查
- [ ] 获取许可证

### A5. 公安网备案
- [ ] ICP 备案通过后提交
- [ ] 等待审核通过

---

## 📋 鸿蒙生态任务（线B）

### B1. 华为开发者联盟
- [x] 注册企业开发者账号
- [x] 完成企业实名认证（对公打款验证已通过，2026-07 确认）
  - [x] 上传营业执照
  - [x] 上传法人身份证
  - [x] 完成对公账户打款验证

### B2. HarmonyOS 开发者认证
- [ ] 团队成员考取基础认证
- [ ] 至少 2 人考取高级认证
  - [ ] 人员 1: _______
  - [ ] 人员 2: _______

### B3. HarmonyOS 开发服务商
- [ ] 提交服务商入驻申请
- [ ] 准备公司介绍材料
- [ ] 准备技术案例
- [ ] 等待审核通过

### B4. 应用上架
- [ ] 完成应用开发
- [ ] 提交华为应用市场
- [ ] 通过审核上架

### B5. 激励计划申报
- [ ] 确认在 2026-09-30 前上架
- [ ] 提交激励计划申请
- [ ] 准备申报材料

### 旁路：深创赛
- [x] 材料完备并提交
- [x] 已进入初审环节（2026-07 确认；不阻塞激励主线）

---

## 🎯 关键里程碑

| 里程碑 | 目标日期 | 状态 | 负责人 |
|--------|----------|------|--------|
| M1: 项目骨架完成 | 2026-07-07 | ✅ 完成 | - |
| B1: 华为企业实名（对公打款） | 第 0 周 | ✅ 完成 | - |
| 深创赛材料提交 / 初审 | — | ✅ 已进初审 | - |
| M2: 核心功能可用 | 2026-07-21 | 🚧 进行中（12 页已建） | _______ |
| M3: UI 组件库完成 | 2026-08-04 | ⏳ 待开始 | _______ |
| M4: 所有页面完成 | 2026-08-18 | ⏳ 待开始 | _______ |
| M5: 测试通过 | 2026-09-01 | ⏳ 待开始 | _______ |
| M6: 应用上架 | 2026-09-15 | ⏳ 待开始（激励 P0） | _______ |
| M7: 激励计划申报 | 2026-09-30 | ⏳ 待开始（硬截止） | _______ |

---

## ⚠️ 风险与问题

### 高风险项
1. **9.30 激励计划截止** - 必须在此之前完成应用上架并申报（当前主风险）
2. **可提审包尚未就绪** - 现仅 unsigned HAP，非真元服务配置
3. **华为账号登录集成** - 建议与提审并行，非绝对硬门槛
4. **社保记录不足** - 主要影响人服/ICP 许可等线 A，不直接阻塞激励上架

### 待解决问题
1. 元服务 / 正式 App 提审形态选择与签名配置
2. 华为账号登录的具体实现流程（Account Kit）
3. 隐私政策与上架审核材料

---

## 📝 开发日志

### 2026-07-07
- ✅ 创建项目骨架
- ✅ 实现平台适配层
- ✅ 创建 shared-core 模块
- ✅ 创建兼容性测试
- ✅ 更新主页面

### 2026-07-11
- ✅ LoginPage.ets 邮箱登录完成
- ✅ GamePage.ets 人格测试（8 题 + 结果）
- ✅ HomePage.ets / JobDetailPage.ets / AiChatPage.ets
- ✅ JobManagePage.ets / CandidateListPage.ets
- ✅ HarmonyAuthAdapter / HarmonyNetworkAdapter 联调通过

### 2026-07-17
- ✅ 情绪板视觉统一：Colors / Typography / Spacing 对齐鸿蒙浅色元服务规范
- ✅ `bundleType` → `atomicService`，`installationFree` → true，应用名统一 PlanetX
- ✅ Index / Login / Home / Game 去暗色游戏风，CTA 改为品牌橙
- 📋 详见 [DESIGN_TOKENS.md](./DESIGN_TOKENS.md)

### 2026-07-12
- ✅ shared-core 自动同步脚本执行（01:45）
- ✅ GAME_MATCH 路由、FleetMatchResponse 类型已同步
- ✅ 跨端对齐状态评估完成 → [PLATFORM_ALIGNMENT.md](./PLATFORM_ALIGNMENT.md)
- 📋 结论：本轮 PlanetX 三项（identity / team XP / match 三分流）鸿蒙不需改

---

## 📞 关键联系人

| 角色 | 姓名 | 联系方式 |
|------|------|----------|
| 项目负责人 | _______ | _______ |
| 鸿蒙开发 | _______ | _______ |
| 后端开发 | _______ | _______ |
| UI/UX 设计 | _______ | _______ |
| 测试工程师 | _______ | _______ |

---

## 📚 参考文档

- [鸿蒙元服务适配执行计划](/Users/jason/Desktop/declare/HARMONY_ADAPTATION_EXECUTION_PLAN.md)
- [技术验证清单](/Users/jason/Desktop/declare/HARMONY_TECHNICAL_VALIDATION_CHECKLIST.md)
- [合规资质指南](/Users/jason/Desktop/declare/合规资质_深圳最短路径实操指南.md)
- [鸿蒙生态服务商申报](/Users/jason/Desktop/declare/鸿蒙生态服务商适配申报_行动指导手册.md)
- [跨端对齐状态 (PlanetX)](./PLATFORM_ALIGNMENT.md)
