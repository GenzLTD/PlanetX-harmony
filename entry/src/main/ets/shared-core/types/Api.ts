/**
 * API 通用类型定义
 */

// API 响应基础结构
export interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: ApiError;
  meta?: ApiMeta;
}

// API 错误
export interface ApiError {
  code: string;
  message: string;
  details?: Record<string, Object>;
}

// API 元数据
export interface ApiMeta {
  timestamp: string;
  requestId: string;
  page?: number;
  pageSize?: number;
  total?: number;
}

// 分页请求
export interface PaginationRequest {
  page: number;
  pageSize: number;
  sortBy?: string;
  sortOrder?: string;
}

// 分页响应
export interface PaginationResponse<T> {
  items: T[];
  page: number;
  pageSize: number;
  total: number;
  hasMore: boolean;
}

// HTTP 方法
export type HttpMethod = 'GET' | 'POST' | 'PUT' | 'DELETE' | 'PATCH';

// 请求配置
export interface RequestConfig {
  method: HttpMethod;
  headers?: Record<string, string>;
  timeout?: number;
  withAuth?: boolean;
}

// 请求选项
export interface RequestOptions extends RequestConfig {
  params?: Record<string, Object>;
  body?: Object;
}
