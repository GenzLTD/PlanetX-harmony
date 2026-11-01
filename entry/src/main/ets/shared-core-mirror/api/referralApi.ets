/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * ReferralApi — ArkTS 兼容
 * 源自 createApi.ts → createReferralApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { import("../types/referral").CreateReferralResponse, import("../types/referral").UseReferralResponse, import("../types/referral").ProfileShareView } from '../types/resume';

export class ReferralApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Create invite or profile share code */
  create(payload: Record<string, Object>): Promise<ApiResponse<import("../types/referral").CreateReferralResponse>> {
    return this.client.post<import("../types/referral").CreateReferralResponse>(R.REFERRAL_CREATE, payload);
  }

  /** Consume a referral invite code (not profile_share) */
  use(payload: Record<string, Object>): Promise<ApiResponse<import("../types/referral").UseReferralResponse>> {
    return this.client.post<import("../types/referral").UseReferralResponse>(R.REFERRAL_USE, payload);
  }

  /** List codes created by current user */
  myCodes(): Promise<ApiResponse<{ codes: import("../types/referral").ReferralCodeEntry[] }>> {
    return this.client.get<{ codes: import("../types/referral").ReferralCodeEntry[] }>(R.REFERRAL_MY_CODES);
  }

  /** Public: view personality profile by share code (no auth required) */
  profileView(id: string): Promise<ApiResponse<import("../types/referral").ProfileShareView>> {
    const url: string = `${R.REFERRAL_PROFILE_VIEW}/${encodeURIComponent(code)}` + id;
    return this.client.get<import("../types/referral").ProfileShareView>(url);
  }

}
