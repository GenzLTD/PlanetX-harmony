/**
 * 平台适配器类型定义
 * 从 shared-core/types 同步，供 ArkTS .ets 文件使用
 */

// ============ 从 Api.ts 同步 ============

/** API 响应基础结构 */
export interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: ApiError;
  meta?: ApiMeta;
}

/** API 错误 */
export interface ApiError {
  code: string;
  message: string;
  details?: Record<string, Object>;
}

/** API 元数据 */
export interface ApiMeta {
  timestamp: string;
  requestId: string;
  page?: number;
  pageSize?: number;
  total?: number;
}

/** HTTP 方法 */
export type HttpMethod = 'GET' | 'POST' | 'PUT' | 'DELETE' | 'PATCH';

/** 文件上传请求（multipart）——传入 INetworkAdapter.upload 的 formData 形态 */
export interface UploadFileRequest {
  /** 本地文件路径：internal://cache/... 或应用沙箱 cacheDir 内绝对路径 */
  filePath: string;
  /** multipart 文件名（可选，默认 resume.txt） */
  fileName?: string;
}

/** 请求配置 */
export interface RequestConfig {
  method: HttpMethod;
  headers?: Record<string, string>;
  timeout?: number;
  withAuth?: boolean;
}

/** 请求选项 */
export interface RequestOptions extends RequestConfig {
  params?: Record<string, Object>;
  body?: Object;
}

// ============ 从 User.ts 同步 ============

/** 登录提供商 */
export type LoginProvider = 'email' | 'huawei';

/** 用户等级 */
export type UserTier = 'free' | 'premium' | 'enterprise';

/** 用户基本信息 */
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

/** 用户认证信息 */
export interface AuthUser {
  user: Record<string, Object>;
  token: string;
  refreshToken: string;
  expiresAt: number;
}

/** 认证响应 */
export interface AuthResponse {
  success: boolean;
  data?: AuthUser;
  error?: string;
}

/** 短信验证码下发结果（招聘会 US1；devCode 仅开发通道返回） */
export interface SmsSendCodeResult {
  success: boolean;
  devCode?: string;
  retryAfter?: number;
  error?: string;
}
