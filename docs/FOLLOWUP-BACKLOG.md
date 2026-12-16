# 后续版本优化清单（Backlog）

> 来源：agc-release-readiness T021 四 Tab 走查（2026-12-16，详见 `e2e-verify/T021-WALKTHROUGH-FRICTION-LIST.md`）。
> 本清单条目**均未进入当前提审包**——提审包仅含 T022 阻塞级处置（TrustGraphPage 错误降级 + module.json5 位置权限声明移除），观感级/信息级全部归档于此，留待后续版本。
> 阻塞级 B1/B3（云端后端部署对齐）为运维项，不在本清单——见摩擦点清单 §五。

## 观感级

### C1 测评报告入口为「敬请期待」占位
- **位置**: 我的 Tab · ProfilePage 菜单「📊 测评报告」
- **现象**: 点击仅 toast「敬请期待」1.5s（`route: ''` 占位，ProfilePage.ets:67/:318），无独立报告页。
- **影响**: 用户可感知的功能占位；非死链不崩溃。
- **建议**: 后续版本补独立测评报告页（聚合 GameApi 报告数据），或临时移除入口。

### C2 设置页暴露本地联调工具 UI
- **位置**: 我的 Tab · SettingsPage
- **现象**: release 包设置页显示 API 源（编译期 `USE_LOCAL_GATEWAY` 恒云端）+ 本地网关地址输入框（联调工具残留，release 下无实际作用）。
- **影响**: AGC 审核可能问询「本地网关地址」用途；非拒审项。
- **建议**: 后续版本评估：release 构建隐藏本地网关区块（`USE_LOCAL_GATEWAY=false` 时不渲染输入 UI），或整块移至开发者模式入口。

### C3 我的页简历计数器偶发瞬态旧值
- **位置**: 我的 Tab · ProfilePage 简历计数
- **现象**: 上传简历后返回我的页，计数器偶发短暂显示旧值（onPageShow refreshStats 完成拉取后 @State 重渲染延迟），再次进入正确（T016 观察，出现率低）。
- **建议**: 后续版本排查 onPageShow 刷新与 @State 渲染时序；非阻断。

### C4-residual JdMatchPage 深度匹配死代码清理
- **位置**: 星途 Tab · JdMatchPage（:334-459 深度匹配段）
- **现象**: acd0993 退役幻影端点时 `buildDeepMatchSection` 挂空（build() 不调用）、`lastMatchId` 无赋值、`ensureResidentLocation`/`geoLocationManager` 导入不可达。**权限声明已随 T022 从 module.json5 移除**（AGC 审核风险已处置），本项仅剩源码整洁度。
- **建议**: 后续版本整段删除死代码（含 `@kit.LocationKit` 导入、`location_reason` 字符串资源）；若产品计划恢复「钱多事少离家近」深度匹配，则保留并重建后端 `jd-deep-match` 端点后重新挂载。

## 信息级（产品/运维决策输入）

### I1 问答会话不跨实例持久化
- AiChatPage 每次进入为新会话，历史不保留——需产品确认是否预期（职业指导页同）。

### I2 /v1/jobs/parse 将粘贴 JD 持久化进全局职位池
- 「解析即发布」语义：用户粘贴的 JD 会成为职位库条目（无 DELETE 端点）。需产品确认；服务器维护时可清理走查遗留测试条目（doc `9b11d385-54a0-411c-b190-1e0f64171c74`，内容无害）。

### I3 职位池数据治理
- 50 条窗口 + 营销/融资租赁等重复岗位占池，影响职位库浏览体验；建议服务端数据治理与去重。

### I4 无网异常态真机补充验证
- 模拟器无法断网（详见摩擦点清单 §三）；真机可用时以飞行模式补充验证各页面离线降级表现（架构上与 HTTP 错误共用统一降级路径，风险低）。
