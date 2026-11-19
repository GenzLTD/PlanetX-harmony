/**
 * ReferralApi — 裂变码（/v1/referral）
 *
 * 对接后端端点（looma host:5200，经网关 fallback）:
 *   POST /v1/referral/create    → 新建邀请码（purpose: referral | profile_share）
 *   GET  /v1/referral/my-codes  → 当前用户的邀请码列表（复用「同一张裂变码」）
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { ReferralCodeResponse, ReferralCodesResponse, ReferralGraphResponse } from '../types/referral';

export class ReferralApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** 新建邀请码 */
  createCode(purpose: string): Promise<ApiResponse<ReferralCodeResponse>> {
    const payload: Record<string, Object> = { 'purpose': purpose };
    return this.client.post<ReferralCodeResponse>(R.REFERRAL_CREATE, payload);
  }

  /** 当前用户的邀请码列表 */
  myCodes(): Promise<ApiResponse<ReferralCodesResponse>> {
    return this.client.get<ReferralCodesResponse>(R.REFERRAL_MY_CODES);
  }

  /** 裂变网络看板（六度分隔 · 诚实可视化：BFS ≤3 度 + 漏斗 + hub） */
  graph(): Promise<ApiResponse<ReferralGraphResponse>> {
    return this.client.get<ReferralGraphResponse>(R.REFERRAL_GRAPH);
  }
}
