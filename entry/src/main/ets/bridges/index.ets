/**
 * Bridges 层统一导出
 *
 * 用法：
 *   import { createOhosRequestFn, createStorageFromContext } from '../bridges';
 *
 *   const storage = await createStorageFromContext(this.getUIContext().getHostContext());
 *   const client = new HarmonyApiClient({
 *     baseURL: 'https://api.looma.com',
 *     requestFn: createOhosRequestFn(),
 *     storage,
 *   });
 */

// ---- 类型契约 ----
export type {
  BridgeHttpMethod,
  BridgeRequestConfig,
  BridgeResponse,
  BridgeUploadConfig,
  HarmonyRequestFn,
  HarmonyUploadFn,
  BridgeStorage,
} from './BridgeTypes';

// ---- HTTP 桥接 ----
export {
  createOhosRequestFn,
  createOhosUploadFn,
} from './HarmonyHttpBridge';

// ---- 存储桥接 ----
export {
  createPreferencesStorage,
  createStorageFromContext,
} from './HarmonyStorageAdapter';
