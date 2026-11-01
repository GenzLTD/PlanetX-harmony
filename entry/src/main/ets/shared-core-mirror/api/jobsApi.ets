/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * JobsApi — ArkTS 兼容
 * 源自 createApi.ts → createJobsApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { JobUploadResult, JobMatchResponse } from '../types/resume';

export class JobsApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** List available jobs (persisted + mock fallback) */
  list(params: Record<string, Object>): Promise<ApiResponse<{ jobs: Job[]; total: number }>> {
    return this.client.get<{ jobs: Job[]; total: number }>(R.JOBS_LIST, params);
  }

  /** List jobs via root alias (HarmonyOS) */
  listAll(params: Record<string, Object>): Promise<ApiResponse<{ jobs: Job[]; total: number }>> {
    return this.client.get<{ jobs: Job[]; total: number }>(R.JOBS_ROOT, params);
  }

  /** Search jobs by keyword and/or location */
  search(params: Record<string, Object>): Promise<ApiResponse<{ jobs: Job[]; total: number }>> {
    return this.client.get<{ jobs: Job[]; total: number }>(R.JOBS_SEARCH, params);
  }

  /** Get job detail by ID */
  detail(jobId: string): Promise<ApiResponse<{ job: Job }>> {
    const url: string = `${R.JOBS_DETAIL}/` + jobId;
    return this.client.get<{ job: Job }>(url);
  }

  /** Get AI-recommended jobs for current user (requires auth) */
  recommend(params: Record<string, Object>): Promise<ApiResponse<{ jobs: (Job & { match_score: number })[]; total: number }>> {
    return this.client.get<{ jobs: (Job & { match_score: number })[]; total: number }>(R.JOBS_RECOMMEND, params);
  }

  /** Upload JD file for AI parsing (PDF/DOCX → structured JSON) */
  upload(params: Record<string, Object>): Promise<ApiResponse<JobUploadResult>> {
    // TODO: upload 方法需要 ArkTS 文件上传适配
    return this.client.post<JobUploadResult>(R.JOBS_UPLOAD, { 'file_path': filePath });
  }

  /** Parse plain JD text into structured data */
  parse(payload: Record<string, Object>): Promise<ApiResponse<{ parsed: ParsedJob }>> {
    return this.client.post<{ parsed: ParsedJob }>(R.JOBS_PARSE, payload);
  }

  /** Match resume to job listings (with optional job_id filter) */
  match(payload: Record<string, Object>): Promise<ApiResponse<JobMatchResponse>> {
    return this.client.post<JobMatchResponse>(R.JOBS_MATCH, payload);
  }

}
