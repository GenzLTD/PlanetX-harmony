/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * AuthApi — ArkTS 兼容
 * 源自 createApi.ts → createAuthApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { AuthResponse, WechatAuthResponse, GoogleAuthResponse, UserProfile, QuotaResponse } from '../types/auth';
import type { HuaweiAuthResponse } from '../types/harmony';

export class AuthApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Web email/password registration */
  register(payload: Record<string, Object>): Promise<ApiResponse<AuthResponse>> {
    return this.client.post<AuthResponse>(R.AUTH_REGISTER, payload);
  }

  /** Web email/password login */
  login(payload: Record<string, Object>): Promise<ApiResponse<AuthResponse>> {
    return this.client.post<AuthResponse>(R.AUTH_LOGIN, payload);
  }

  /** WeChat miniprogram login (wx.login code -> looma JWT) */
  wechat(payload: Record<string, Object>): Promise<ApiResponse<WechatAuthResponse>> {
    return this.client.post<WechatAuthResponse>(R.AUTH_WECHAT, payload);
  }

  /** Google OAuth login (overseas ID token -> looma JWT) */
  google(payload: Record<string, Object>): Promise<ApiResponse<GoogleAuthResponse>> {
    return this.client.post<GoogleAuthResponse>(R.AUTH_GOOGLE, payload);
  }

  /** Huawei Account Kit login (authorizationCode -> looma JWT) */
  huawei(payload: Record<string, Object>): Promise<ApiResponse<HuaweiAuthResponse>> {
    return this.client.post<HuaweiAuthResponse>(R.AUTH_HUAWEI, payload);
  }

  /** Bind WeChat account to existing email user */
  bind(payload: Record<string, Object>): Promise<ApiResponse<{ message: string }>> {
    return this.client.post<{ message: string }>(R.AUTH_BIND, payload);
  }

  /** Get current user profile */
  profile(params: Record<string, Object>): Promise<ApiResponse<UserProfile>> {
    return this.client.get<UserProfile>(R.AUTH_PROFILE, params);
  }

  /** Refresh JWT token */
  refresh(payload: Record<string, Object>): Promise<ApiResponse<{ access_token: string; token_type: "bearer"; expires_in: number }>> {
    return this.client.post<{ access_token: string; token_type: "bearer"; expires_in: number }>(R.AUTH_REFRESH, payload);
  }

  /** Bridge endpoint (MVP returns 501; no Supabase dependency) */
  bridge(payload: Record<string, Object>): Promise<ApiResponse<{ error: string; message: string }>> {
    return this.client.post<{ error: string; message: string }>(R.AUTH_BRIDGE, payload);
  }

  /** Get current quota usage */
  quota(params: Record<string, Object>): Promise<ApiResponse<QuotaResponse>> {
    return this.client.get<QuotaResponse>(R.QUOTA, params);
  }

}
