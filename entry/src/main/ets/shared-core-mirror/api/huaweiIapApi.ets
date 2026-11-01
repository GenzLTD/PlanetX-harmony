/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * HuaweiIapApi — ArkTS 兼容
 * 源自 createApi.ts → createHuaweiIapApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { HuaweiIapNotifyResponse, HuaweiIapVerifyResponse } from '../types/harmony';

export class HuaweiIapApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Client-side purchase → server RSA verify + deliver */
  notify(payload: Record<string, Object>): Promise<ApiResponse<HuaweiIapNotifyResponse>> {
    return this.client.post<HuaweiIapNotifyResponse>(R.HUAWEI_IAP_NOTIFY, payload);
  }

  /** Server-side order verify (MVP stub → 501) */
  verify(payload: Record<string, Object>): Promise<ApiResponse<HuaweiIapVerifyResponse>> {
    return this.client.post<HuaweiIapVerifyResponse>(R.HUAWEI_IAP_VERIFY, payload);
  }

}
