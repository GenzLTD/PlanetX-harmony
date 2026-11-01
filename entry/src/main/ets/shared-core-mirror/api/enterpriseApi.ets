/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * EnterpriseApi — ArkTS 兼容
 * 源自 createApi.ts → createEnterpriseApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { EnterpriseProfile, CandidateListResponse, AddCandidateResponse, Candidate, ContactSalesResponse } from '../types/resume';

export class EnterpriseApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Create a new enterprise */
  create(payload: Record<string, Object>): Promise<ApiResponse<{ id: string; name: string; domain: string; role: string }>> {
    return this.client.post<{ id: string; name: string; domain: string; role: string }>(R.ENTERPRISE_CREATE, payload);
  }

  /** Join an existing enterprise */
  join(payload: Record<string, Object>): Promise<ApiResponse<{ enterprise_id: string; role: string }>> {
    return this.client.post<{ enterprise_id: string; role: string }>(R.ENTERPRISE_JOIN, payload);
  }

  /** Get current user's enterprise profile */
  profile(params: Record<string, Object>): Promise<ApiResponse<EnterpriseProfile>> {
    return this.client.get<EnterpriseProfile>(R.ENTERPRISE_PROFILE, params);
  }

  /** List candidates for the enterprise */
  candidates(params: Record<string, Object>): Promise<ApiResponse<CandidateListResponse>> {
    return this.client.get<CandidateListResponse>(R.ENTERPRISE_CANDIDATES, params);
  }

  /** Add a candidate to the enterprise */
  addCandidate(payload: Record<string, Object>): Promise<ApiResponse<AddCandidateResponse>> {
    return this.client.post<AddCandidateResponse>(R.ENTERPRISE_CANDIDATES_ADD, payload);
  }

  /** Get candidate detail by ID */
  getCandidate(candidateId: string): Promise<ApiResponse<Candidate>> {
    const url: string = `${R.ENTERPRISE_CANDIDATE}/` + candidateId;
    return this.client.get<Candidate>(url);
  }

  /** Import candidate from PlanetX profile share code */
  importFromShare(payload: Record<string, Object>): Promise<ApiResponse<Candidate>> {
    return this.client.post<Candidate>(R.ENTERPRISE_CANDIDATES_IMPORT_SHARE, payload);
  }

  /** Submit enterprise sales inquiry */
  contactSales(payload: Record<string, Object>): Promise<ApiResponse<ContactSalesResponse>> {
    return this.client.post<ContactSalesResponse>(R.ENTERPRISE_CONTACT_SALES, payload);
  }

}
