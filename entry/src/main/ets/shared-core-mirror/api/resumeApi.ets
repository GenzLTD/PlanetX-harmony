/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * ResumeApi — ArkTS 兼容
 * 源自 createApi.ts → createResumeApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { ResumeUploadResult, ResumeListResponse, ResumeAnalysisResponse } from '../types/resume';

export class ResumeApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Parse resume text into structured data */
  parse(payload: Record<string, Object>): Promise<ApiResponse<{ extracted: ParsedResume }>> {
    return this.client.post<{ extracted: ParsedResume }>(R.RESUME_PARSE, payload);
  }

  /** Upload resume file for AI parsing (PDF/DOCX → structured JSON) */
  upload(params: Record<string, Object>): Promise<ApiResponse<ResumeUploadResult>> {
    // TODO: upload 方法需要 ArkTS 文件上传适配
    return this.client.post<ResumeUploadResult>(R.RESUME_UPLOAD, { 'file_path': filePath });
  }

  /** List all resumes uploaded by current user */
  list(params: Record<string, Object>): Promise<ApiResponse<ResumeListResponse>> {
    return this.client.get<ResumeListResponse>(R.RESUME_LIST, params);
  }

  /** Get AI analysis for a specific resume */
  analysis(resumeId: string): Promise<ApiResponse<ResumeAnalysisResponse>> {
    const params: Record<string, Object> = { 'resume_id': resumeId };
    return this.client.get<ResumeAnalysisResponse>(R.RESUME_ANALYSIS, params);
  }

  /** Delete a resume by ID */
  delete(resumeId: string): Promise<ApiResponse<{ message: string; resume_id: string }>> {
    const url: string = `${R.RESUME_DELETE}/` + resumeId;
    return this.client.delete<{ message: string; resume_id: string }>(url);
  }

}
