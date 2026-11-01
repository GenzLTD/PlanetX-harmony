# sync-shared-core 自动同步质量评估 & 待改进清单

> **评估时间**：2026-07-12
> **评估结论**：当前自动同步约 47% 的文件可直接使用，每次同步后基本必然需要手动修复 4–10 个文件。

---

## 一、整体质量概览

| 质量等级 | 文件数 | 占比 |
|---------|--------|------|
| ✅ 良好（可直接使用） | 8 | 47% |
| ⚠️ 小问题（需少量修复） | 3 | 18% |
| ❌ 严重（不可编译） | 7 | 41% |

---

## 二、逐文件问题清单

### ✅ 良好（8 个）

| 文件 | 备注 |
|------|------|
| `apiRoutes.ets` | 173 条路由全部正确 |
| `types/game.ets` | 接口完整 |
| `types/resume.ets` | 接口完整（但非 resume 的类型也被塞入） |
| `api/gameApi.ets` | 所有方法正确（含 match, profileSync 等）。⚠️ listConsensus / acknowledgeConsensus 未出现在 shared-core 源，因此未同步 |
| `api/resumeApi.ets` | 所有方法正确 |
| `api/authApi.ets` | 所有方法正确 |
| `api/enterpriseApi.ets` | 所有方法正确 |

### ⚠️ 小问题（3 个）

| 文件 | 问题 | 脚本位置 |
|------|------|----------|
| `api/jobsApi.ets` | `upload()` 方法体引用 `filePath` 变量但参数名为 `params` | `buildMethodBody()` L537 |
| `api/creditApi.ets` | `analyze()` 返回类型中的 `CreditAnalysis` 未导入 | `isValidTypeName()` 无法识别嵌套类型 |
| `api/chatApi.ets` | `askStream()` SSE 流式调用模式解析失败，生成 `get<Object>()` 缺少 URL | `parseClientCall()` 不支持回调式 API |

### ❌ 严重（7 个）

| 文件 | 问题 | 脚本位置 |
|------|------|----------|
| `api/referralApi.ets` | `import("../types/referral").CreateReferralResponse` 非法 ArkTS 语法；`code` 变量名推测错误 | `parseClientCall()` L312–348 |
| `api/narrativeApi.ets` | `import("../types/resume").NarrativeStartResponse` 非法语法 | 同上 |
| `api/paymentApi.ets` | `import("../types/payment").PlansResponse` 非法语法 | 同上 |
| `api/act1Api.ets` | `import("../types/narrative").Act1SessionState` 非法语法 | 同上 |
| `api/complianceApi.ets` | `grant/grantBatch/revoke/getStatus/listConsents` 5 个方法路由全为空 `R.)` | `parseClientCall()` 回退逻辑 L276–287 |
| `api/analyticsApi.ets` | `logEvents/funnel/microFeedback` 3 个方法路由为空 `R.)` | 同上 |
| `api/jobPostApi.ets` | `create/update/delete/listDrafts` 4 个方法路由为空 `R.)` | 同上 |

---

## 三、待改进项（按优先级排序）

### 🔴 P0 — 块状修复，投入产出比高

#### 1. 修复 `import()` 类型表达式透传

**影响文件**：referralApi、narrativeApi、paymentApi、act1Api（4 个）
**脚本位置**：`parseClientCall()` 或 `writeApiClass()` 的类型收集阶段

源 TypeScript 使用了合法的动态类型引用：
```ts
// 源文件
const res = await client.post<import("../types/payment").PlansResponse>(...)
```

脚本直接透传到 ArkTS，生成非法语法：
```ts
// 生成（错误）
return this.client.post<import("../types/payment").PlansResponse>(R.PAYMENT_PLANS);
```

**目标效果**：
```ts
// 期望
import type { PlansResponse } from '../types/payment';

// 方法签名
return this.client.post<PlansResponse>(R.PAYMENT_PLANS);
```

**实现思路**：
1. 在 `parseClientCall()` 中匹配 `import\("\.\./types/(\w+)"\)\.(\w+)` 模式
2. 提取模块名 `payment` 和类型名 `PlansResponse`
3. 存入方法元数据的 `importedTypes` 集合
4. 在 `writeApiClass()` 中写出对应的 `import type` 声明

---

#### 2. 修复空路由引用 `R.)`

**影响文件**：complianceApi、analyticsApi、jobPostApi（3 个，共 12 个方法）
**脚本位置**：`parseClientCall()` L260–287 回退逻辑

**根因**：
- `extractRouteConstants()` 对非标准 client 调用模式解析失败
- 回退时设置了 `routeRef: ''`
- `buildMethodBody()` 无防御性检查，直接生成 `R.)`

**目标效果**：
```ts
// 期望（防御性）
private logEvents(payload: Record<string, Object>): Promise<ApiResponse<Object>> {
  // TODO: 路由常量未解析 — 请手动修复
  return this.client.post<Object>('', payload);
}
```

**实现思路**：
1. 在 `buildMethodBody()` 中检查 `routeRef` 是否为空
2. 为空时生成占位字符串 `''` + `// TODO:` 注释，而非 `R.)`
3. 保留回退时捕获的原始 client 调用信息（方法名、参数），写入注释中以辅助手动修复

---

### 🟡 P1 — 逐个击破

#### 3. 修复 upload 方法参数命名硬编码

**影响文件**：jobsApi、resumeApi（2 个）
**脚本位置**：`buildMethodBody()` L536–538

```js
// 当前硬编码（错误）
methodStr = methodStr.replace('${BODY}', "{ 'file_path': filePath }");
```

**目标效果**：从方法元数据 `bodyParam` 推断变量名，或统一使用 `params` 参数

**实现思路**：
- 读取 `method.bodyParam`（即 `buildParamList` 中定义的参数名）
- 将 `{ 'file_path': filePath }` 改为 `{ 'file_path': ${bodyParam} }` 或直接传 `${bodyParam}`

---

#### 4. 修复嵌套类型引用遗漏

**影响文件**：creditApi（1 个）
**脚本位置**：`writeApiClass()` 类型收集逻辑

**根因**：`isValidTypeName()` 只能识别顶层类型名，对 `{ extracted: CreditAnalysis }` 这种内联对象类型中的嵌套类型名会遗漏。

**实现思路**：
- 在类型收集阶段增加对内联对象字面量的正则解析
- 提取 `{ \w+: SomeType }` 中 `SomeType` 并加入 import 列表

---

#### 5. 修复 chatApi SSE 流式调用

**影响文件**：chatApi（1 个）
**脚本位置**：`parseClientCall()`

**根因**：`askStream` 使用回调式 / SSE 流式调用模式，与标准 `client.get/post` 模式完全不同。

**目标效果**：
```ts
// 期望 — 无法自动生成时保留原始代码为注释
/*
 * ⚠️ 以下方法使用 SSE 流式调用，无法自动转译。原始代码：
 * const res = await client.askStream(url, payload, onChunk, onDone);
 */
private askStream(...): Promise<ApiResponse<Object>> {
  // TODO: 手动实现 SSE 流式调用
  return this.client.get<Object>('');
}
```

---

### 🟢 P2 — 长期优化

#### 6. 扩展类型文件覆盖范围

**现状**：脚本 L66 仅处理 `['game', 'resume']` 两个类型文件，payment/narrative/referral 等的类型被全部塞入 `resume.ets`。

**目标**：自动发现 `types/` 目录下所有 `.ts` 文件，为每个模块生成独立的 `.ets` 类型文件。

---

#### 7. 自动编译验证

**目标**：同步完成后自动运行 `hvigorw assembleHap`（或 IDE 编译），输出失败文件列表。

**实现思路**：在脚本末尾增加 `execSync('hvigorw assembleHap --no-daemon', { stdio: 'pipe' })` 并解析错误输出。

---

#### 8. 从正则方案升级到 AST 方案（长期）

**动机**：当前基于正则的解析方案在以下场景均无法可靠工作：
- 非标准 client 调用模式（`grant()`、`logEvents()`、`askStream()` 等）
- 多行函数签名
- 模板字面量类型的复杂组合
- 泛型约束和嵌套泛型

**建议方案**：使用 TypeScript Compiler API 解析源文件的 AST，从中可靠提取：
- 函数签名和参数类型
- 调用表达式的路由常量和请求/响应类型
- 类型别名和接口定义

---

## 四、执行记录

| 日期 | 处理项 | 状态 |
|------|--------|------|
| 2026-07-12 | 首次评估 & 文档记录 | ✅ 完成 |
| 2026-07-12 | PlanetX 跨端对齐 — 结论：鸿蒙不需同步 consensus/acknowledge API | ✅ 确认（见 PLATFORM_ALIGNMENT.md） |
| — | P0-1: 修复 import() 类型透传 | ⬜ 待处理 |
| — | P0-2: 修复空路由引用 | ⬜ 待处理 |
| — | P1-3: 修复 upload 参数命名 | ⬜ 待处理 |
| — | P1-4: 修复嵌套类型引用 | ⬜ 待处理 |
| — | P1-5: 修复 chatApi SSE | ⬜ 待处理 |
| — | P2-6: 扩展类型文件覆盖 | ⬜ 待处理 |
| — | P2-7: 自动编译验证 | ⬜ 待处理 |
| — | P2-8: AST 方案升级 | ⬜ 待处理 |

---

## 五、快速参考：同步后的手动修复 Checklist

每次执行 `npm run sync-shared-core` 后：

- [ ] 检查 `api/` 下是否有 `import(` 关键字 → 手动转静态 import
- [ ] 检查 `api/` 下是否有 `R.)` 空路由 → 手动补全路由常量
- [ ] 检查 `api/jobsApi.ets`、`api/resumeApi.ets` 的 upload 方法 → 修复 `filePath` 变量
- [ ] 检查 `api/creditApi.ets` → 补充 `CreditAnalysis` 导入
- [ ] 检查 `api/chatApi.ets` → 手动适配 SSE 流式调用
- [ ] 检查新增类型是否仅在 `resume.ets` → 考虑拆分为独立类型文件
- [ ] 编译验证 `hvigorw assembleHap`
