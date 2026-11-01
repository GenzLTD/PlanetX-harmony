/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * 类型定义 — ArkTS 兼容
 * 源文件: types/auth.ts
 */

export interface User {
  id: string;
  email: string  | null;
  name: string;
  tier: string;
  role: string;
}

export interface UserProfile extends User {
  is_early_adopter: boolean;
  created_at: string;
}

export interface AuthResponse {
  access_token: string;
  token_type: string;
  expires_in: number;
  user: User;
}

export interface LoginResponse extends AuthResponse {}

export interface RegisterResponse extends AuthResponse {}

export interface WechatLoginResponse extends AuthResponse {}

export interface LoginRequest {
  email: string;
  password: string;
}

export interface RegisterRequest {
  email: string;
  password: string;
  name?: string;
}

export interface WechatAuthRequest {
  code: string;
}

export interface WechatAuthResponse extends AuthResponse {}

export interface GoogleAuthRequest {
  id_token: string;
}

export interface GoogleAuthResponse extends AuthResponse {}

export interface QuotaRecord {
  resource: string;
  daily_limit: number;
  used: number;
}

export interface QuotaResponse {
  tier: string;
  records: QuotaRecord[];
}

export interface TokenPayload {
  sub: string; // looma user_id
  iat: number; // issued at (unix timestamp)
  exp: number; // expiry (unix timestamp)
  iss: string;
  tier?: string;
  email?: string;
}

