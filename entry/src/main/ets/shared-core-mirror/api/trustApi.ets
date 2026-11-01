/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * TrustApi — ArkTS 兼容
 * 源自 createApi.ts → createTrustApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { TrustVerifyResponse, TrustPublicKeyResponse } from '../types/resume';

export class TrustApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Public — no JWT; authorised via share_code */
  verify(payload: Record<string, Object>): Promise<ApiResponse<TrustVerifyResponse>> {
    return this.client.post<TrustVerifyResponse>(R.TRUST_VERIFY, payload);
  }

  /** Public — Ed25519 PEM for offline signature checks */
  publicKey(params: Record<string, Object>): Promise<ApiResponse<TrustPublicKeyResponse>> {
    return this.client.get<TrustPublicKeyResponse>(R.TRUST_PUBLIC_KEY, params);
  }

}
