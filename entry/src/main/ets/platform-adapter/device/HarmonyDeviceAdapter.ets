/**
 * 鸿蒙平台设备适配器
 * 获取设备信息、网络状态等
 */

import deviceInfo from '@ohos.deviceInfo';
import network from '@ohos.net.connection';
import display from '@ohos.display';
import type { IDeviceAdapter, DeviceInfo, NetworkStatus, ScreenInfo } from '../interfaces';

/**
 * 网络连接数据接口
 */
interface NetConnectionData {
  netHandle?: NetHandleInfo;
}

/**
 * 网络句柄信息
 */
interface NetHandleInfo {
  netType: number;
}

/**
 * 鸿蒙设备适配器实现
 */
export class HarmonyDeviceAdapter implements IDeviceAdapter {
  /**
   * 获取设备信息
   */
  async getDeviceInfo(): Promise<DeviceInfo> {
    try {
      const result: DeviceInfo = {
        brand: deviceInfo.brand || 'Unknown',
        model: deviceInfo.productModel || 'Unknown',
        systemVersion: deviceInfo.osFullName || 'Unknown',
        apiVersion: deviceInfo.sdkApiVersion || 0,
        deviceId: 'Unknown'
      };
      return result;
    } catch (error) {
      console.error('Failed to get device info:', String(error));
      const fallback: DeviceInfo = {
        brand: 'Unknown',
        model: 'Unknown',
        systemVersion: 'Unknown',
        apiVersion: 0,
        deviceId: 'Unknown'
      };
      return fallback;
    }
  }

  /**
   * 获取网络状态
   * 注意：atomic service 中不支持 @ohos.net.connection API，
   * 降级为返回默认状态
   */
  async getNetworkStatus(): Promise<NetworkStatus> {
    try {
      // 尝试使用网络连接 API
      const netConnection = network.createNetConnection();

      return new Promise<NetworkStatus>((resolve) => {
        netConnection.on('netAvailable', (data: Object) => {
          const netData = data as NetConnectionData;
          const type = this.mapNetworkType(netData);
          const result: NetworkStatus = {
            connected: true,
            type: type
          };
          resolve(result);
        });

        netConnection.on('netUnavailable', () => {
          const result: NetworkStatus = {
            connected: false,
            type: 'none'
          };
          resolve(result);
        });

        // 设置超时
        setTimeout(() => {
          const result: NetworkStatus = {
            connected: false,
            type: 'unknown'
          };
          resolve(result);
        }, 5000);
      });
    } catch (error) {
      console.error('Failed to get network status:', String(error));
      const fallback: NetworkStatus = {
        connected: false,
        type: 'unknown'
      };
      return fallback;
    }
  }

  /**
   * 获取屏幕信息
   */
  async getScreenInfo(): Promise<ScreenInfo> {
    try {
      const defaultDisplay = display.getDefaultDisplaySync();

      const result: ScreenInfo = {
        width: defaultDisplay.width,
        height: defaultDisplay.height,
        density: defaultDisplay.densityDPI,
        scale: defaultDisplay.scaledDensity
      };
      return result;
    } catch (error) {
      console.error('Failed to get screen info:', String(error));
      const fallback: ScreenInfo = {
        width: 1080,
        height: 1920,
        density: 480,
        scale: 3
      };
      return fallback;
    }
  }

  /**
   * 映射网络类型
   */
  private mapNetworkType(data: NetConnectionData): 'wifi' | 'cellular' | 'ethernet' | 'unknown' | 'none' {
    // 根据实际返回的数据结构映射网络类型
    if (!data || !data.netHandle) {
      return 'unknown';
    }

    const netType: number = data.netHandle.netType;

    switch (netType) {
      case 1: // WiFi
        return 'wifi';
      case 0: // Cellular
        return 'cellular';
      case 3: // Ethernet
        return 'ethernet';
      default:
        return 'unknown';
    }
  }
}

/**
 * 创建设备适配器实例
 */
export function createDeviceAdapter(): HarmonyDeviceAdapter {
  return new HarmonyDeviceAdapter();
}
