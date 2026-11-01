/**
 * API 错误处理
 */

import type { ApiError } from '../types';

/**
 * API 错误类
 */
export class ApiClientError extends Error {
  public code: string;
  public statusCode: number;
  public details?: Record<string, Object>;

  constructor(error: ApiError, statusCode: number = 500) {
    super(error.message);
    this.name = 'ApiClientError';
    this.code = error.code;
    this.statusCode = statusCode;
    this.details = error.details;
  }
}

/**
 * 错误代码常量接口
 */
interface ErrorCodes {
  NETWORK_ERROR: string;
  TIMEOUT: string;
  CONNECTION_REFUSED: string;
  UNAUTHORIZED: string;
  TOKEN_EXPIRED: string;
  INVALID_TOKEN: string;
  VALIDATION_ERROR: string;
  NOT_FOUND: string;
  DUPLICATE_ENTRY: string;
  RATE_LIMIT: string;
  INTERNAL_ERROR: string;
  SERVICE_UNAVAILABLE: string;
}

/**
 * 错误代码定义
 */
export const ERROR_CODES: ErrorCodes = {
  // 网络错误
  NETWORK_ERROR: 'NETWORK_ERROR',
  TIMEOUT: 'TIMEOUT',
  CONNECTION_REFUSED: 'CONNECTION_REFUSED',

  // 认证错误
  UNAUTHORIZED: 'UNAUTHORIZED',
  TOKEN_EXPIRED: 'TOKEN_EXPIRED',
  INVALID_TOKEN: 'INVALID_TOKEN',

  // 业务错误
  VALIDATION_ERROR: 'VALIDATION_ERROR',
  NOT_FOUND: 'NOT_FOUND',
  DUPLICATE_ENTRY: 'DUPLICATE_ENTRY',
  RATE_LIMIT: 'RATE_LIMIT',

  // 服务器错误
  INTERNAL_ERROR: 'INTERNAL_ERROR',
  SERVICE_UNAVAILABLE: 'SERVICE_UNAVAILABLE'
};

/**
 * 创建错误对象
 */
export function createError(
  code: string,
  message: string,
  details?: Record<string, Object>
): ApiError {
  return { code, message, details };
}

/**
 * 判断是否为可重试错误
 */
export function isRetryableError(error: ApiClientError): boolean {
  const retryableCodes: string[] = [
    ERROR_CODES.NETWORK_ERROR,
    ERROR_CODES.TIMEOUT,
    ERROR_CODES.SERVICE_UNAVAILABLE
  ];

  return retryableCodes.indexOf(error.code) !== -1 ||
         (error.statusCode >= 500 && error.statusCode < 600);
}

/**
 * 判断是否为认证错误
 */
export function isAuthError(error: ApiClientError): boolean {
  return error.statusCode === 401 ||
         error.code === ERROR_CODES.UNAUTHORIZED ||
         error.code === ERROR_CODES.TOKEN_EXPIRED;
}
