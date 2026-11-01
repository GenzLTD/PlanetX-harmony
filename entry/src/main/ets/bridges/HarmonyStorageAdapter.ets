/**
 * HarmonyStorageAdapter（Bridge 层 - ArkTS 兼容版）
 *
 * 关键设计决策：
 * - 存储立即刷盘：每次 set / remove 后调用 flush()，确保 token 写入不因崩溃丢失
 * - 字符串透明传递：不在此层做 JSON 序列化/反序列化
 * - ArkTS 兼容：使用 class 实现 BridgeStorage，禁止 object literal
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { BridgeStorage } from './BridgeTypes';

const TAG = 'HarmonyStorageAdapter';
const DOMAIN = 0x0002;
const STORE_NAME = 'looma_storage';

// ---- Class-based implementation (ArkTS requires class for object literal compliance) ----

class PreferencesBridgeStorage implements BridgeStorage {
  private prefs: preferences.Preferences;

  constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  async get(key: string): Promise<string | null> {
    return getString(this.prefs, key);
  }

  async set(key: string, value: string): Promise<void> {
    return setAndFlush(this.prefs, key, value);
  }

  async remove(key: string): Promise<void> {
    return removeAndFlush(this.prefs, key);
  }
}

// ---- Factory functions ----

/**
 * 基于已有 preferences.Preferences 实例创建 BridgeStorage
 */
export function createPreferencesStorage(prefs: preferences.Preferences): PreferencesBridgeStorage {
  return new PreferencesBridgeStorage(prefs);
}

/**
 * 从 Context 一站式创建 BridgeStorage
 */
export async function createStorageFromContext(context: common.Context): Promise<PreferencesBridgeStorage> {
  try {
    const prefs: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    hilog.info(DOMAIN, TAG, 'Storage initialized: %{public}s', STORE_NAME);
    return new PreferencesBridgeStorage(prefs);
  } catch (error) {
    hilog.error(DOMAIN, TAG, 'Failed to init storage: %{public}s', (error as Error).message);
    throw new Error('[' + TAG + '] Failed to initialize storage');
  }
}

// ---- 内部工具函数 ----

async function getString(prefs: preferences.Preferences, key: string): Promise<string | null> {
  try {
    const value: string = await prefs.get(key, '') as string;
    return value === '' ? null : value;
  } catch (error) {
    hilog.warn(DOMAIN, TAG, 'get(%{public}s) failed: %{public}s', key, (error as Error).message);
    return null;
  }
}

async function setAndFlush(prefs: preferences.Preferences, key: string, value: string): Promise<void> {
  await prefs.put(key, value);
  await doFlush(prefs);
}

async function removeAndFlush(prefs: preferences.Preferences, key: string): Promise<void> {
  await prefs.delete(key);
  await doFlush(prefs);
}

function doFlush(prefs: preferences.Preferences): Promise<void> {
  return new Promise<void>((resolve: Function, reject: Function) => {
    prefs.flush((err: Error) => {
      if (err) {
        hilog.error(DOMAIN, TAG, 'flush failed: %{public}s', err.message);
        reject(err);
      } else {
        resolve();
      }
    });
  });
}
