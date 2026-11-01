/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-07-11 16:27:42
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * JobPostApi — ArkTS 兼容
 * 源自 createApi.ts → createJobPostApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { JobPostListResponse } from '../types/resume';

export class JobPostApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  list(): Promise<ApiResponse<JobPostListResponse>> {
    return this.client.get<JobPostListResponse>(R.JOB_POSTS);
  }

  create(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  update(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  remove(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  matches(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

}
