/**
 * MbtiApi — T 空间画像（叙事化 MBTI）
 *
 * 对接端点：
 *   POST /v1/mbti                                  → tatha 文本测评（三态，不鉴权，经网关 3333 → 8010）
 *   GET  /v1/narrative/engine/emergent-strategies  → looma 涌现策略（拒绝者回声卡数据源）
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { MbtiAnalysis, EmergentStrategiesResponse } from '../types/mbti';

export class MbtiApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** 自述文本 → 三态画像（ok/partial/insufficient） */
  analyze(text: string): Promise<ApiResponse<MbtiAnalysis>> {
    const payload: Record<string, Object> = { 'text': text };
    return this.client.post<MbtiAnalysis>(R.MBTI_ANALYZE, payload);
  }

  /** 当前用户 DB 持久化的涌现策略（mbti_rejector 等） */
  emergentStrategies(): Promise<ApiResponse<EmergentStrategiesResponse>> {
    return this.client.get<EmergentStrategiesResponse>(R.NARRATIVE_EMERGENT_STRATEGIES);
  }
}
