/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * ChatApi — ArkTS 兼容
 * 源自 createApi.ts → createChatApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { AskResponse, LastQueryResponse } from '../types/resume';

export class ChatApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Non-streaming RAG question */
  ask(payload: Record<string, Object>): Promise<ApiResponse<AskResponse>> {
    return this.client.post<AskResponse>(R.ASK, payload);
  }

  /** SSE streaming RAG question with callbacks */
  askStream(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>();
  }

  /** Rate a previous query */
  rate(payload: Record<string, Object>): Promise<ApiResponse<{ ok: boolean; query_id: number; rating: number }>> {
    return this.client.post<{ ok: boolean; query_id: number; rating: number }>(R.FEEDBACK_RATE, payload);
  }

  /** Get user's last query ID */
  lastQuery(params: Record<string, Object>): Promise<ApiResponse<LastQueryResponse>> {
    return this.client.get<LastQueryResponse>(R.FEEDBACK_LAST_QUERY, params);
  }

}
