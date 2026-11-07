/**
 * 鸿蒙平台网络适配器
 * 封装 @ohos.net.http API
 */

import http from '@ohos.net.http';
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { ApiResponse, RequestOptions } from '../../shared-core/types';
import { ApiClientError, ERROR_CODES, createError } from '../../shared-core/api/errors';
import type { INetworkAdapter } from '../interfaces';

const DOMAIN = 0x0001;

/**
 * 鸿蒙网络适配器实现
 */
export class HarmonyNetworkAdapter implements INetworkAdapter {
  private baseUrl: string;
  private authToken: string | null = null;
  private timeout: number = 90000;

  constructor(baseUrl: string = 'https://api.genz.ltd') {
    this.baseUrl = baseUrl;
  }

  /**
   * 设置认证 Token
   */
  setAuthToken(token: string): void {
    this.authToken = token;
  }

  /**
   * 清除认证 Token
   */
  clearAuthToken(): void {
    this.authToken = null;
  }

  /**
   * 发起请求
   */
  async request<T>(url: string, options?: RequestOptions): Promise<ApiResponse<T>> {
    const httpRequest = http.createHttp();
    const fullUrl = this.buildFullUrl(url, options?.params);
    const method = options?.method || 'GET';
    hilog.info(DOMAIN, 'HTTP', '%{public}s %{public}s', method, fullUrl);

    try {
      // 构建请求选项
      const httpOptions: http.HttpRequestOptions = {
        method: this.mapMethod(method),
        header: this.buildHeaders(options?.headers),
        connectTimeout: options?.timeout || this.timeout,
        readTimeout: options?.timeout || this.timeout
      };

      // 添加请求体
      if (options?.body && method !== 'GET') {
        httpOptions.extraData = JSON.stringify(options.body) as string | ArrayBuffer;
      }

      // 发起请求
      const response: http.HttpResponse = await new Promise<http.HttpResponse>((resolve, reject) => {
        httpRequest.request(fullUrl, httpOptions, (err: Error, data: http.HttpResponse) => {
          if (err) {
            reject(err);
          } else {
            resolve(data);
          }
        });
      });

      hilog.info(DOMAIN, 'HTTP', '%{public}s %{public}s → %{public}d bodyLen=%{public}d',
        method, fullUrl, response.responseCode,
        typeof response.result === 'string' ? (response.result as string).length : 0);

      // 处理响应
      return this.handleResponse<T>(response);

    } catch (error) {
      hilog.error(DOMAIN, 'HTTP', '%{public}s %{public}s FAILED: %{public}s',
        method, fullUrl, (error as Error).message || 'unknown');
      return this.handleError<T>(error as Error);
    } finally {
      httpRequest.destroy();
    }
  }

  /**
   * GET 请求
   */
  async get<T>(url: string, params?: Record<string, Object>): Promise<ApiResponse<T>> {
    return this.request<T>(url, { method: 'GET', params });
  }

  /**
   * POST 请求
   */
  async post<T>(url: string, data?: Object): Promise<ApiResponse<T>> {
    return this.request<T>(url, { method: 'POST', body: data });
  }

  /**
   * PUT 请求
   */
  async put<T>(url: string, data?: Object): Promise<ApiResponse<T>> {
    return this.request<T>(url, { method: 'PUT', body: data });
  }

  /**
   * DELETE 请求
   */
  async delete<T>(url: string): Promise<ApiResponse<T>> {
    return this.request<T>(url, { method: 'DELETE' });
  }

  /**
   * 文件上传
   */
  async upload<T>(url: string, formData: Object): Promise<ApiResponse<T>> {
    return this.request<T>(url, { method: 'POST', body: formData });
  }

  /**
   * 构建完整 URL
   */
  private buildFullUrl(url: string, params?: Record<string, Object>): string {
    const fullUrl = url.startsWith('http') ? url : `${this.baseUrl}${url}`;

    if (params && Object.keys(params).length > 0) {
      const entries: string[] = Object.keys(params).map((key: string) => {
        const value: Object = params[key];
        return `${encodeURIComponent(key)}=${encodeURIComponent(String(value))}`;
      });
      const queryString: string = entries.join('&');
      return `${fullUrl}?${queryString}`;
    }

    return fullUrl;
  }

  /**
   * 构建请求头
   */
  private buildHeaders(customHeaders?: Record<string, string>): Record<string, string> {
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      'Accept': 'application/json'
    };

    // 手动合并自定义请求头
    if (customHeaders) {
      const customKeys: string[] = Object.keys(customHeaders);
      for (let i = 0; i < customKeys.length; i++) {
        const key: string = customKeys[i];
        headers[key] = customHeaders[key];
      }
    }

    // 添加认证 Token
    if (this.authToken) {
      headers['Authorization'] = `Bearer ${this.authToken}`;
    }

    return headers;
  }

  /**
   * 映射 HTTP 方法
   */
  private mapMethod(method: string): http.RequestMethod {
    switch (method.toUpperCase()) {
      case 'GET':
        return http.RequestMethod.GET;
      case 'POST':
        return http.RequestMethod.POST;
      case 'PUT':
        return http.RequestMethod.PUT;
      case 'DELETE':
        return http.RequestMethod.DELETE;
      default:
        return http.RequestMethod.GET;
    }
  }

  /**
   * 处理响应
   */
  private handleResponse<T>(response: http.HttpResponse): ApiResponse<T> {
    const statusCode: number = response.responseCode;

    // 成功响应
    if (statusCode >= 200 && statusCode < 300) {
      try {
        const data: T | null = response.result ? JSON.parse(response.result as string) as T : null;
        const result: ApiResponse<T> = {
          success: true,
          data: data as T
        };
        return result;
      } catch (e) {
        const result: ApiResponse<T> = {
          success: false,
          error: createError(ERROR_CODES.INTERNAL_ERROR, 'Failed to parse response')
        };
        return result;
      }
    }

    // 错误响应 — Looma 后端格式 {error: "code", message: "msg", ...extra}
    try {
      const parsedError: Record<string, Object> = response.result
        ? JSON.parse(response.result as string) as Record<string, Object>
        : {} as Record<string, Object>;

      // 保留后端附加字段（如 consent_required 的 required_scope / action）供调用方恢复处理
      const extraDetails: Record<string, Object> = {};
      const parsedKeys: string[] = Object.keys(parsedError);
      for (let i = 0; i < parsedKeys.length; i++) {
        const parsedKey: string = parsedKeys[i];
        if (parsedKey !== 'error' && parsedKey !== 'code' && parsedKey !== 'message') {
          extraDetails[parsedKey] = parsedError[parsedKey];
        }
      }

      const result: ApiResponse<T> = {
        success: false,
        error: {
          code: (parsedError['error'] as string) || (parsedError['code'] as string) || 'UNKNOWN_ERROR',
          message: (parsedError['message'] as string) || 'Request failed',
          details: extraDetails
        }
      };
      return result;
    } catch (e) {
      const result: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.INTERNAL_ERROR, 'Request failed')
      };
      return result;
    }
  }

  /**
   * 处理错误
   */
  private handleError<T>(error: Error): ApiResponse<T> {
    const result: ApiResponse<T> = {
      success: false,
      error: {
        code: ERROR_CODES.NETWORK_ERROR,
        message: error.message || 'Network request failed'
      }
    };
    return result;
  }
}
