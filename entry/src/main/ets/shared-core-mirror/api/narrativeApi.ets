/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * NarrativeApi — ArkTS 兼容
 * 源自 createApi.ts → createNarrativeApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { import("../types/narrative").NarrativeStartResponse, import("../types/narrative").NarrativeStats } from '../types/resume';

export class NarrativeApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Start a new narrative session */
  start(payload: Record<string, Object>): Promise<ApiResponse<import("../types/narrative").NarrativeStartResponse>> {
    return this.client.post<import("../types/narrative").NarrativeStartResponse>(R.NARRATIVE_START, payload);
  }

  /** Log a narrative event */
  event(payload: Record<string, Object>): Promise<ApiResponse<{ ok: boolean }>> {
    return this.client.post<{ ok: boolean }>(R.NARRATIVE_EVENT, payload);
  }

  /** Mark session complete or abandoned */
  end(payload: Record<string, Object>): Promise<ApiResponse<{ ok: boolean }>> {
    return this.client.post<{ ok: boolean }>(R.NARRATIVE_END, payload);
  }

  /** Submit convergence-point qualitative feedback */
  feedback(payload: Record<string, Object>): Promise<ApiResponse<{ ok: boolean }>> {
    return this.client.post<{ ok: boolean }>(R.NARRATIVE_FEEDBACK, payload);
  }

  /** Admin: get aggregated Phase 0 metrics */
  stats(params: Record<string, Object>): Promise<ApiResponse<import("../types/narrative").NarrativeStats>> {
    return this.client.get<import("../types/narrative").NarrativeStats>(R.NARRATIVE_STATS, params);
  }

}
