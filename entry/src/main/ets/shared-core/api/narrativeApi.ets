/**
 * NarrativeApi — 六域叙事引擎（Act 1）
 *
 * 对接后端端点（looma host:5200 /v1/narrative，经网关 fallback）:
 *   POST /v1/narrative/start              → 创建叙事会话（需登录）
 *   POST /v1/narrative/engine/act1/init   → 初始化 Act 1 会话并选域
 *   POST /v1/narrative/engine/act1/advance→ 推进到下一拍
 *   POST /v1/narrative/engine/act1/choice → 选择步落子（step 3 域内 / step 7 诗域）
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { NarrativeStartResponse, Act1SessionState, Act1StepResponse, Act1ChoiceResponse, NarrativeEndResponse, NarrativeEventResponse } from '../types/narrative';

export class NarrativeApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** 创建叙事会话 */
  start(domain: string): Promise<ApiResponse<NarrativeStartResponse>> {
    const payload: Record<string, Object> = { 'domain': domain };
    return this.client.post<NarrativeStartResponse>(R.NARRATIVE_START, payload);
  }

  /** 初始化 Act 1 会话并进入指定域 */
  act1Init(sessionId: string, domain: string): Promise<ApiResponse<Act1SessionState>> {
    const payload: Record<string, Object> = { 'session_id': sessionId, 'domain': domain };
    return this.client.post<Act1SessionState>(R.ACT1_INIT, payload);
  }

  /** 推进到下一拍 */
  act1Advance(sessionId: string): Promise<ApiResponse<Act1StepResponse>> {
    const payload: Record<string, Object> = { 'session_id': sessionId };
    return this.client.post<Act1StepResponse>(R.ACT1_ADVANCE, payload);
  }

  /** 选择步落子（step 3 域内 / step 7 诗域跨选） */
  act1Choice(sessionId: string, choiceIndex: number): Promise<ApiResponse<Act1ChoiceResponse>> {
    const payload: Record<string, Object> = { 'session_id': sessionId, 'choice_index': choiceIndex };
    return this.client.post<Act1ChoiceResponse>(R.ACT1_CHOICE, payload);
  }

  /** 重置会话到 step 0（保留域，重走用） */
  act1Reset(sessionId: string): Promise<ApiResponse<Act1StepResponse>> {
    const payload: Record<string, Object> = { 'session_id': sessionId };
    return this.client.post<Act1StepResponse>(R.ACT1_RESET, payload);
  }

  /** 走完/中断时收口会话（completed=true → completed；false → abandoned） */
  end(sessionId: string, completed: boolean, durationSeconds: number): Promise<ApiResponse<NarrativeEndResponse>> {
    const payload: Record<string, Object> = {
      'session_id': sessionId,
      'completed': completed,
      'duration_seconds': durationSeconds
    };
    return this.client.post<NarrativeEndResponse>(R.NARRATIVE_END, payload);
  }

  /** 记录叙事事件（share_attempt 等；metadata 携带 campaign 归因） */
  logEvent(sessionId: string, eventType: string, domain: string, choice: string, metadata: Record<string, Object>): Promise<ApiResponse<NarrativeEventResponse>> {
    const payload: Record<string, Object> = {
      'session_id': sessionId,
      'event_type': eventType,
      'domain': domain,
      'choice': choice,
      'metadata': metadata
    };
    return this.client.post<NarrativeEventResponse>(R.NARRATIVE_EVENT, payload);
  }
}
