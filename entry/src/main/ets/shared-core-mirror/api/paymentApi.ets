/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * PaymentApi — ArkTS 兼容
 * 源自 createApi.ts → createPaymentApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { import("../types/payment").PlansResponse, import("../types/payment").PaymentStatus, import("../types/payment").UpgradeResponse, import("../types/payment").WechatOrderResponse, import("../types/payment").ProvidersResponse, import("../types/payment").CheckoutResponse } from '../types/resume';

export class PaymentApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** List available pricing plans (?region=CN|US) */
  plans(query: string): Promise<ApiResponse<import("../types/payment").PlansResponse>> {
    const url: string = `${R.PAYMENT_PLANS}` + query;
    return this.client.get<import("../types/payment").PlansResponse>(url);
  }

  /** Get current user subscription status */
  status(params: Record<string, Object>): Promise<ApiResponse<import("../types/payment").PaymentStatus>> {
    return this.client.get<import("../types/payment").PaymentStatus>(R.PAYMENT_STATUS, params);
  }

  /** Upgrade tier (stub mode only; blocked in production → use checkout instead) */
  upgrade(payload: Record<string, Object>): Promise<ApiResponse<import("../types/payment").UpgradeResponse>> {
    return this.client.post<import("../types/payment").UpgradeResponse>(R.PAYMENT_UPGRADE, payload);
  }

  /** Create WeChat Pay order (production mode) */
  wechatOrder(payload: Record<string, Object>): Promise<ApiResponse<import("../types/payment").WechatOrderResponse>> {
    return this.client.post<import("../types/payment").WechatOrderResponse>(R.PAYMENT_WECHAT_ORDER, payload);
  }

  /** List configured overseas payment providers */
  providers(query: string): Promise<ApiResponse<import("../types/payment").ProvidersResponse>> {
    const url: string = `${R.PAYMENT_PROVIDERS}` + query;
    return this.client.get<import("../types/payment").ProvidersResponse>(url);
  }

  /** Create unified checkout session (Stripe / PayPal / Airwallex) */
  checkout(payload: Record<string, Object>): Promise<ApiResponse<import("../types/payment").CheckoutResponse>> {
    return this.client.post<import("../types/payment").CheckoutResponse>(R.PAYMENT_CHECKOUT, payload);
  }

}
