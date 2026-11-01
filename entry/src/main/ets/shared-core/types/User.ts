/**
 * 用户相关类型定义
 * 纯 TypeScript，可在多平台复用
 */

// 登录提供商
export type LoginProvider = 'email' | 'huawei';

// 用户等级
export type UserTier = 'free' | 'premium' | 'enterprise';

// 用户基本信息（兼容华为登录：email 可选，新增 openId/unionId）
export interface User {
  id: string;
  email?: string;
  name?: string;
  avatar?: string;
  tier: UserTier;
  provider: LoginProvider;
  openId?: string;
  unionId?: string;
  createdAt: string;
  updatedAt: string;
}

// 用户认证信息
export interface AuthUser {
  user: User;
  token: string;
  refreshToken: string;
  expiresAt: number;
}

// 邮箱登录请求
export interface LoginRequest {
  email: string;
  password: string;
}

// 注册请求
export interface RegisterRequest {
  email: string;
  password: string;
  name?: string;
}

// 华为账号登录请求
export interface HuaweiLoginRequest {
  authorizationCode: string;
}

// 认证响应
export interface AuthResponse {
  success: boolean;
  data?: AuthUser;
  error?: string;
}
