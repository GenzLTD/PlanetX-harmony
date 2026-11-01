/**
 * ResumeApi — 从 shared-core-mirror 迁入
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { ResumeUploadResult, ResumeListResponse, ResumeAnalysisResponse, ParsedResume, ResumeParseResponse, ResumeDeleteResponse } from '../types/resume';

export class ResumeApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Parse resume text into structured data */
  parse(payload: Record<string, Object>): Promise<ApiResponse<ResumeParseResponse>> {
    return this.client.post<ResumeParseResponse>(R.RESUME_PARSE, payload);
  }

  /** Upload resume file (uses uploadFn) */
  upload(formData: Object): Promise<ApiResponse<ResumeUploadResult>> {
    return this.client.upload<ResumeUploadResult>(R.RESUME_UPLOAD, formData);
  }

  /** Improve resume content */
  improve(payload: Record<string, Object>): Promise<ApiResponse<ParsedResume>> {
    return this.client.post<ParsedResume>(R.RESUME_IMPROVE, payload);
  }

  /** Get resume list */
  list(): Promise<ApiResponse<ResumeListResponse>> {
    return this.client.get<ResumeListResponse>(R.RESUME_LIST);
  }

  /** Analyze resume quality */
  analyze(payload: Record<string, Object>): Promise<ApiResponse<ResumeAnalysisResponse>> {
    return this.client.post<ResumeAnalysisResponse>(R.RESUME_ANALYSIS, payload);
  }

  /** Delete a resume */
  delete(resumeId: string): Promise<ApiResponse<ResumeDeleteResponse>> {
    return this.client.delete<ResumeDeleteResponse>(`${R.RESUME_DELETE}/${resumeId}`);
  }
}
