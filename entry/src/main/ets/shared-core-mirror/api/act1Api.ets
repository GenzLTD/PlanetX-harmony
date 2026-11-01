/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * Act1Api — ArkTS 兼容
 * 源自 createApi.ts → createAct1Api()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { import("../types/narrative").Act1SessionState, import("../types/narrative").Act1AdvanceResponse, import("../types/narrative").Act1ChoiceResponse, import("../types/narrative").Act1ContentResponse } from '../types/resume';

export class Act1Api {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Initialize Act 1 session with a domain */
  init(payload: Record<string, Object>): Promise<ApiResponse<import("../types/narrative").Act1SessionState>> {
    return this.client.post<import("../types/narrative").Act1SessionState>(R.ACT1_INIT, payload);
  }

  /** Get current Act 1 state */
  state(id: string): Promise<ApiResponse<import("../types/narrative").Act1SessionState>> {
    const url: string = `${R.ACT1_STATE}?session_id=${encodeURIComponent(sessionId)}` + id;
    return this.client.get<import("../types/narrative").Act1SessionState>(url);
  }

  /** Advance to next step */
  advance(payload: Record<string, Object>): Promise<ApiResponse<import("../types/narrative").Act1AdvanceResponse>> {
    return this.client.post<import("../types/narrative").Act1AdvanceResponse>(R.ACT1_ADVANCE, payload);
  }

  /** Make a choice at step 3 */
  choice(payload: Record<string, Object>): Promise<ApiResponse<import("../types/narrative").Act1ChoiceResponse>> {
    return this.client.post<import("../types/narrative").Act1ChoiceResponse>(R.ACT1_CHOICE, payload);
  }

  /** Reset session (hard=true clears domain) */
  reset(payload: Record<string, Object>): Promise<ApiResponse<{ ok: boolean }>> {
    return this.client.post<{ ok: boolean }>(R.ACT1_RESET, payload);
  }

  /** Get Act 1 content library */
  content(id: string): Promise<ApiResponse<import("../types/narrative").Act1ContentResponse>> {
    const url: string = domain ? `${R.ACT1_CONTENT}?domain=${encodeURIComponent(domain)}` : R.ACT1_CONTENT + id;
    return this.client.get<import("../types/narrative").Act1ContentResponse>(url);
  }

}
