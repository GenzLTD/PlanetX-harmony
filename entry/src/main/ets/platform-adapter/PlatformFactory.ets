/**
 * 平台适配器工厂
 * 统一创建和管理平台适配器实例
 */

import { HarmonyNetworkAdapter } from './network/HarmonyNetworkAdapter';
import { HarmonyStorageAdapter, createStorageAdapter } from './storage/HarmonyStorageAdapter';
import { HarmonyAuthAdapter } from './auth/HarmonyAuthAdapter';
import { HarmonyDeviceAdapter, createDeviceAdapter } from './device/HarmonyDeviceAdapter';
import type { INetworkAdapter, IStorageAdapter, IAuthAdapter, IDeviceAdapter } from './interfaces';
import { common } from '@kit.AbilityKit';

/**
 * 平台适配器集合
 */
export interface PlatformAdapters {
  network: INetworkAdapter;
  storage: IStorageAdapter;
  auth: IAuthAdapter;
  device: IDeviceAdapter;
}

/**
 * 平台适配器工厂类
 */
export class PlatformAdapterFactory {
  private static instance: PlatformAdapters | null = null;

  /**
   * 初始化所有适配器
   */
  static async initialize(context: common.Context, baseUrl?: string): Promise<PlatformAdapters> {
    if (PlatformAdapterFactory.instance) {
      return PlatformAdapterFactory.instance;
    }

    // 创建网络适配器（context 供 multipart 上传 request.uploadFile 使用）
    const network = new HarmonyNetworkAdapter(baseUrl, context);

    // 创建存储适配器
    const storage = await createStorageAdapter(context);

    // 创建认证适配器
    const auth = new HarmonyAuthAdapter(network, storage);

    // 创建设备适配器
    const device = createDeviceAdapter();

    PlatformAdapterFactory.instance = {
      network,
      storage,
      auth,
      device
    };

    return PlatformAdapterFactory.instance;
  }

  /**
   * 获取适配器实例
   */
  static getAdapters(): PlatformAdapters {
    if (!PlatformAdapterFactory.instance) {
      throw new Error('Platform adapters not initialized. Call initialize() first.');
    }
    return PlatformAdapterFactory.instance;
  }

  /**
   * 获取网络适配器
   */
  static getNetwork(): INetworkAdapter {
    return PlatformAdapterFactory.getAdapters().network;
  }

  /**
   * 获取存储适配器
   */
  static getStorage(): IStorageAdapter {
    return PlatformAdapterFactory.getAdapters().storage;
  }

  /**
   * 获取认证适配器
   */
  static getAuth(): IAuthAdapter {
    return PlatformAdapterFactory.getAdapters().auth;
  }

  /**
   * 获取设备适配器
   */
  static getDevice(): IDeviceAdapter {
    return PlatformAdapterFactory.getAdapters().device;
  }

  /**
   * 重置适配器（用于测试或重新初始化）
   */
  static reset(): void {
    PlatformAdapterFactory.instance = null;
  }
}

/**
 * 便捷方法：初始化平台适配器
 */
export async function initPlatform(context: common.Context, baseUrl?: string): Promise<PlatformAdapters> {
  return PlatformAdapterFactory.initialize(context, baseUrl);
}

/**
 * 便捷方法：获取适配器
 */
export function getPlatform(): PlatformAdapters {
  return PlatformAdapterFactory.getAdapters();
}
