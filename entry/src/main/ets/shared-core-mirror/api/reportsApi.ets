/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * ReportsApi — ArkTS 兼容
 * 源自 createApi.ts → createReportsApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { Report } from '../types/resume';

export class ReportsApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Generate a daily/weekly/monthly report */
  generate(payload: Record<string, Object>): Promise<ApiResponse<Report>> {
    return this.client.post<Report>(R.REPORTS_GENERATE, payload);
  }

  /** List generated reports */
  list(params: Record<string, Object>): Promise<ApiResponse<{ reports: Report[]; total: number }>> {
    return this.client.get<{ reports: Report[]; total: number }>(R.REPORTS_LIST, params);
  }

}
