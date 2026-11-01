/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * 类型定义 — ArkTS 兼容
 * 源文件: types/harmony.ts
 */

import type { AuthResponse, User } from './auth';

export interface HuaweiAuthRequest {
  authorizationCode: string;
  state?: string;
}

export interface HuaweiAuthResponse extends AuthResponse {
  user: User & { is_new_user?: boolean };
}

export interface HuaweiIapNotifyRequest {
  purchaseData: string;
  purchaseSignature: string;
  signatureAlgorithm?: string;
  expectedProductId?: string;
  expectedAmount?: string;
}

export interface HuaweiIapNotifyResponse {
  result: string;
  message: string;
  order_id?: string;
}

export interface HuaweiIapVerifyRequest {
  purchaseToken: string;
  productId: string;
}

export interface HuaweiIapVerifyResponse {
  verified: boolean;
  message: string;
  hint?: string;
}

export interface HuaweiPushTokenRequest {
  pushToken: string;
}

export interface HuaweiPushRegisterResponse {
  status: string;
  user_id?: string;
}

export interface HuaweiPushSendRequest {
  title?: string;
  body: string;
  category?: string;
  clickData?: Record<string, unknown>;
  testMode?: boolean;
}

export interface HuaweiPushSendResponse {
  success?: boolean;
  status?: string;
  message?: string;
  error?: string;
  data?: Record<string, unknown>;
}

export interface HarmonyCardItem {
  cardId: string;
  type: string;
  data: Record<string, unknown>;
  ttl: number;
  timestamp: number;
}

export interface HarmonyCardBatchRequest {
  cards: Array<{ cardId: string; type?: string }>;
}

