/**
 * GatewayConfig — 本地网关地址运行时配置
 *
 * 修复"硬编码局域网 IP"缺陷：LOCAL_GATEWAY_ORIGIN 常量仅作兜底默认值，
 * 实际联调地址存 Preferences（key: local_gateway_origin），可在设置页
 * （SettingsPage）修改，重启应用后生效 —— 换网络不再需要改代码重编。
 *
 * 开关语义（编译期，发布形态待定）：USE_LOCAL_GATEWAY=false → 恒走云端
 * CLOUD_BASE，覆盖值不生效；true → 优先用覆盖值，缺省回落常量。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { USE_LOCAL_GATEWAY, LOCAL_GATEWAY_ORIGIN } from '../shared-core/api/gatewayProfile';
import { CLOUD_BASE } from '../shared-core/api/config';

const TAG = 'GatewayConfig';
const DOMAIN = 0x0003;
const STORE_NAME = 'looma_storage';
const KEY_ORIGIN = 'local_gateway_origin';

export class GatewayConfig {
  /** 启动期解析生效 baseUrl：云端固定；本地联调优先取覆盖值 */
  static async resolveBaseUrl(context: common.Context): Promise<string> {
    if (!USE_LOCAL_GATEWAY) {
      return CLOUD_BASE;
    }
    const override: string | null = await GatewayConfig.getLocalGatewayOrigin(context);
    return override !== null ? override : LOCAL_GATEWAY_ORIGIN;
  }

  /** 读取已保存的本地网关地址覆盖值；未设置返回 null */
  static async getLocalGatewayOrigin(context: common.Context): Promise<string | null> {
    try {
      const prefs: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
      const value: string = await prefs.get(KEY_ORIGIN, '') as string;
      return value === '' ? null : value;
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'get local gateway origin failed: %{public}s', (error as Error).message);
      return null;
    }
  }

  /** 保存本地网关地址覆盖值（立即刷盘；重启应用后生效） */
  static async setLocalGatewayOrigin(context: common.Context, origin: string): Promise<void> {
    const prefs: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await prefs.put(KEY_ORIGIN, origin);
    await prefs.flush();
    hilog.info(DOMAIN, TAG, 'local gateway origin saved: %{public}s', origin);
  }

  /** 清除覆盖值，回落到编译期默认 LOCAL_GATEWAY_ORIGIN */
  static async clearLocalGatewayOrigin(context: common.Context): Promise<void> {
    const prefs: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await prefs.delete(KEY_ORIGIN);
    await prefs.flush();
    hilog.info(DOMAIN, TAG, 'local gateway origin cleared');
  }
}
