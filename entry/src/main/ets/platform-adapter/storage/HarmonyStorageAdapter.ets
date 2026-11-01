/**
 * 鸿蒙平台存储适配器
 * 封装 @ohos.data.preferences API
 */

import preferences from '@ohos.data.preferences';
import type { IStorageAdapter } from '../interfaces';
import { common } from '@kit.AbilityKit';

/**
 * 鸿蒙存储适配器实现
 */
export class HarmonyStorageAdapter implements IStorageAdapter {
  private static readonly STORE_NAME = 'looma_storage';
  private pref: preferences.Preferences | null = null;
  private context: common.Context;

  constructor(context: common.Context) {
    this.context = context;
  }

  /**
   * 初始化存储
   */
  async init(): Promise<void> {
    try {
      this.pref = await preferences.getPreferences(this.context, HarmonyStorageAdapter.STORE_NAME);
    } catch (error) {
      console.error('Failed to initialize storage:', String(error));
      throw new Error('Failed to initialize storage');
    }
  }

  /**
   * 确保已初始化
   */
  private async ensureInitialized(): Promise<void> {
    if (!this.pref) {
      await this.init();
    }
  }

  /**
   * 获取数据
   */
  async get<T>(key: string): Promise<T | null> {
    await this.ensureInitialized();

    try {
      const value = await this.pref?.get(key, null);

      if (value === null || value === undefined) {
        return null;
      }

      // 如果是字符串，尝试解析 JSON
      if (typeof value === 'string') {
        try {
          return JSON.parse(value as string) as T;
        } catch (e) {
          return value as T;
        }
      }

      return value as T;
    } catch (error) {
      console.error(`Failed to get value for key "${key}":`, String(error));
      return null;
    }
  }

  /**
   * 设置数据
   */
  async set<T>(key: string, value: T): Promise<void> {
    await this.ensureInitialized();

    try {
      // 如果是对象，序列化为 JSON；否则转为字符串
      const storageValue: string = typeof value === 'object' ? JSON.stringify(value as Object) : String(value);

      await this.pref?.put(key, storageValue);
      await this.pref?.flush();
    } catch (error) {
      console.error(`Failed to set value for key "${key}":`, String(error));
      throw new Error(`Failed to set value for key "${key}"`);
    }
  }

  /**
   * 删除数据
   */
  async remove(key: string): Promise<void> {
    await this.ensureInitialized();

    try {
      await this.pref?.delete(key);
      await this.pref?.flush();
    } catch (error) {
      console.error(`Failed to remove key "${key}":`, String(error));
      throw new Error(`Failed to remove key "${key}"`);
    }
  }

  /**
   * 清空所有数据
   */
  async clear(): Promise<void> {
    await this.ensureInitialized();

    try {
      await this.pref?.clear();
      await this.pref?.flush();
    } catch (error) {
      console.error('Failed to clear storage:', String(error));
      throw new Error('Failed to clear storage');
    }
  }

  /**
   * 获取所有键
   */
  async getAllKeys(): Promise<string[]> {
    await this.ensureInitialized();

    try {
      // 注意：鸿蒙 Preferences API 可能没有直接获取所有键的方法
      // 这里需要根据实际 API 调整
      return [];
    } catch (error) {
      console.error('Failed to get all keys:', String(error));
      return [];
    }
  }

  /**
   * 检查键是否存在
   */
  async has(key: string): Promise<boolean> {
    await this.ensureInitialized();

    try {
      const value = await this.pref?.get(key, null);
      return value !== null && value !== undefined;
    } catch (error) {
      console.error(`Failed to check key "${key}":`, String(error));
      return false;
    }
  }
}

/**
 * 创建存储适配器实例
 */
export async function createStorageAdapter(context: common.Context): Promise<HarmonyStorageAdapter> {
  const adapter = new HarmonyStorageAdapter(context);
  await adapter.init();
  return adapter;
}
