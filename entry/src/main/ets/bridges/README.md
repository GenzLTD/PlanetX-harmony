# Bridges 层 — DevEco Studio 集成指南

## 概述

Bridges 层是 **shared-core（HarmonyApiClient）** 与 **HarmonyOS 原生 API** 之间的适配层。  
通过函数注入模式，将 `@ohos.net.http`、`@ohos.data.preferences` 等平台能力封装为与 shared-core 完全解耦的函数签名。

## 目录结构

```
bridges/
├── BridgeTypes.ets              # 类型契约（与 shared-core 接口精确对齐）
├── HarmonyHttpBridge.ets        # @ohos.net.http → HarmonyRequestFn
├── HarmonyStorageAdapter.ets    # @ohos.data.preferences → BridgeStorage
├── index.ets                    # 统一导出
└── README.md                    # 本文件
```

## 三个核心桥接

| 文件 | 导出函数 | 用途 |
|------|----------|------|
| `HarmonyHttpBridge.ets` | `createOhosRequestFn()` | 注入到 `HarmonyApiClient` 的 `requestFn` |
| `HarmonyHttpBridge.ets` | `createOhosUploadFn()` | 注入到 `HarmonyApiClient` 的 `uploadFn`（**stub, Phase 2.5**） |
| `HarmonyStorageAdapter.ets` | `createPreferencesStorage(prefs)` | 注入到 `HarmonyApiClient` 的 `storage` |
| `HarmonyStorageAdapter.ets` | `createStorageFromContext(ctx)` | 从 Context 一站式创建 BridgeStorage |

## 在 DevEco Studio 中集成

### 1. 权限配置（`module.json5`）

```json5
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.INTERNET"
      }
    ]
  }
}
```

### 2. 在 EntryAbility 中初始化

```typescript
import { createOhosRequestFn, createStorageFromContext } from '../bridges';
import { HarmonyApiClient } from '../shared-core';

export default class EntryAbility extends UIAbility {
  private client: HarmonyApiClient;

  async onCreate(): Promise<void> {
    // 1. 创建存储适配器（自动获取 Preferences + flush）
    const storage = await createStorageFromContext(this.context);

    // 2. 创建 API 客户端
    this.client = new HarmonyApiClient({
      baseURL: 'https://api.looma.com',
      requestFn: createOhosRequestFn(),
      storage,
    });
  }
}
```

## 关键设计决策

### PATCH 兼容
- 低版本 API 不支持 PATCH 方法
- Bridge 层自动降级：`PATCH` → `POST + X-HTTP-Method-Override: PATCH`
- 对 HarmonyApiClient 完全透明

### 每次请求独立 http 实例
- `createHttp()` 发起请求 → `destroy()` 释放
- 避免连接状态污染（Cookie、超时重试累积）

### 存储立即刷盘
- 每次 `set()` / `remove()` 后调用 `preferences.flush()`
- 确保 JWT Token 写入不因应用崩溃丢失

### uploadFn 为 Stub
- 文件上传需要 `@ohos.request` + `UIAbilityContext`
- 当前抛出明确错误，标记为 **Phase 2.5**

## 下一步

- **Phase 2.5**：实现 `createOhosUploadFn(ctx)` 真实上传
- **Phase 3**：在 DevEco Studio 中创建元服务 UI 页面（Login / Quiz / Resume）
