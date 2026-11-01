/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-07-11 16:27:42
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * AnalyticsApi — ArkTS 兼容
 * 源自 createApi.ts → createAnalyticsApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';

export class AnalyticsApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  logEvents(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  funnel(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  microFeedback(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

}
