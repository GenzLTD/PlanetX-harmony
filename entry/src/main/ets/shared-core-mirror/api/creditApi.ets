/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * CreditApi — ArkTS 兼容
 * 源自 createApi.ts → createCreditApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { CheckCompanyResponse } from '../types/resume';

export class CreditApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Parse raw credit report text via LLM */
  analyze(payload: Record<string, Object>): Promise<ApiResponse<{ extracted: CreditAnalysis }>> {
    return this.client.post<{ extracted: CreditAnalysis }>(R.CREDIT_ANALYZE, payload);
  }

  /** Evaluate a company by name (post-match flow) — powered by QCC official data */
  checkCompany(payload: Record<string, Object>): Promise<ApiResponse<CheckCompanyResponse>> {
    return this.client.post<CheckCompanyResponse>(R.CREDIT_CHECK_COMPANY, payload);
  }

  /** Full detailed credit check with all QCC categories */
  checkCompanyDetail(payload: Record<string, Object>): Promise<ApiResponse<CheckCompanyResponse>> {
    return this.client.post<CheckCompanyResponse>(R.CREDIT_CHECK_COMPANY_DETAIL, payload);
  }

}
