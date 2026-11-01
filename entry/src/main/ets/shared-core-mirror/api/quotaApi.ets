/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * QuotaApi — ArkTS 兼容
 * 源自 createApi.ts → createQuotaApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { QuotaResponse } from '../types/auth';

export class QuotaApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Get current quota usage (new path /v1/quota) */
  get(params: Record<string, Object>): Promise<ApiResponse<QuotaResponse>> {
    return this.client.get<QuotaResponse>(R.QUOTA, params);
  }

}
