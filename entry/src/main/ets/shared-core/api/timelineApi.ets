/**
 * TimelineApi — 职业时间线（/v1/timeline）
 *
 * 对接后端端点（looma host:5200 /v1/timeline，经网关 fallback）:
 *   GET  /v1/timeline         → 当前用户时间线（kind/limit 筛选，新→旧）
 *   POST /v1/timeline/events  → 手写事件（project_record / check_in / career_decision / identity_snapshot）
 *
 * 身份域 Layer 0（宣言+标签）以 identity_snapshot 事件入流：多次重构留痕可回看。
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { TimelineEvent, TimelineListResponse, IdentitySnapshotPayload } from '../types/timeline';

export class TimelineApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** 当前用户时间线（可选 kind 筛选；kind=identity_snapshot 取身份快照历史） */
  list(kind?: string, limit?: number): Promise<ApiResponse<TimelineListResponse>> {
    const params: Record<string, Object> = {};
    if (kind) {
      params['kind'] = kind;
    }
    if (limit && limit > 0) {
      params['limit'] = limit;
    }
    return this.client.get<TimelineListResponse>(R.TIMELINE, params);
  }

  /** 手写成长记录（project_record / check_in / career_decision） */
  createEvent(eventKind: string, title: string, summary: string): Promise<ApiResponse<TimelineEvent>> {
    const payload: Record<string, Object> = {
      'event_kind': eventKind,
      'title': title,
      'summary': summary
    };
    return this.client.post<TimelineEvent>(R.TIMELINE_EVENTS, payload);
  }

  /** 身份域 Layer 0 快照：宣言+价值观标签+兴趣标签（多次重构各留一版） */
  saveIdentitySnapshot(manifesto: string, valueTags: string[], interestTags: string[]): Promise<ApiResponse<TimelineEvent>> {
    const layer0: IdentitySnapshotPayload = {
      manifesto: manifesto,
      value_tags: valueTags,
      interest_tags: interestTags
    };
    const payload: Record<string, Object> = {
      'event_kind': 'identity_snapshot',
      'title': '身份重构',
      'summary': manifesto,
      'payload': layer0
    };
    return this.client.post<TimelineEvent>(R.TIMELINE_EVENTS, payload);
  }
}
