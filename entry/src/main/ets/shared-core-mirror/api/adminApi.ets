/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * AdminApi — ArkTS 兼容
 * 源自 createApi.ts → createAdminApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { import("../types/admin").AdminStatsResponse, import("../types/admin").AdminFunnelResponse, import("../types/admin").AdminNarrativeResponse, import("../types/admin").AdminHealthResponse } from '../types/resume';

export class AdminApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Full admin dashboard stats (users, activity, system) */
  stats(params: Record<string, Object>): Promise<ApiResponse<import("../types/admin").AdminStatsResponse>> {
    return this.client.get<import("../types/admin").AdminStatsResponse>(R.ADMIN_STATS, params);
  }

  /** Funnel conversion stats */
  funnel(params: Record<string, Object>): Promise<ApiResponse<import("../types/admin").AdminFunnelResponse>> {
    return this.client.get<import("../types/admin").AdminFunnelResponse>(R.ADMIN_FUNNEL, params);
  }

  /** Narrative / Phase 0 metrics */
  narrative(params: Record<string, Object>): Promise<ApiResponse<import("../types/admin").AdminNarrativeResponse>> {
    return this.client.get<import("../types/admin").AdminNarrativeResponse>(R.ADMIN_NARRATIVE, params);
  }

  /** Enhanced system health */
  health(params: Record<string, Object>): Promise<ApiResponse<import("../types/admin").AdminHealthResponse>> {
    return this.client.get<import("../types/admin").AdminHealthResponse>(R.ADMIN_HEALTH, params);
  }

}
