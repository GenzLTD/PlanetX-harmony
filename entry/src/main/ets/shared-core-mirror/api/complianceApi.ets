/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-07-11 16:27:42
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * ComplianceApi — ArkTS 兼容
 * 源自 createApi.ts → createComplianceApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';

export class ComplianceApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  grant(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  grantBatch(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  revoke(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  status(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

  required(): Promise<ApiResponse<Object>> {
    return this.client.get<Object>(R.);
  }

}
