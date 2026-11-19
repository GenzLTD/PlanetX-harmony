/**
 * 鸿蒙平台网络适配器
 * 封装 @ohos.net.http API
 */

import http from '@ohos.net.http';
import request from '@ohos.request';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { ApiResponse, RequestOptions } from '../../shared-core/types';
import { ApiClientError, ERROR_CODES, createError } from '../../shared-core/api/errors';
import type { INetworkAdapter } from '../interfaces';
import type { UploadFileRequest } from '../platform-types';

const DOMAIN = 0x0001;

/**
 * 鸿蒙平台网络适配器实现
 */
export class HarmonyNetworkAdapter implements INetworkAdapter {
  private baseUrl: string;
  private authToken: string | null = null;
  private context: common.Context | undefined;
  private timeout: number = 90000;

  constructor(baseUrl: string = 'https://api.szbolent.com', context?: common.Context) {
    this.baseUrl = baseUrl;
    this.context = context;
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
   * - formData 为 UploadFileRequest（含 filePath）时：走 @ohos.request.uploadFile 真实 multipart 上传
   * - 其他形态：维持 JSON POST 兼容旧行为
   */
  async upload<T>(url: string, formData: Object): Promise<ApiResponse<T>> {
    const fileReq: UploadFileRequest | null = asUploadFileRequest(formData);
    if (fileReq !== null) {
      return this.uploadMultipart<T>(url, fileReq);
    }
    return this.request<T>(url, { method: 'POST', body: formData });
  }

  /**
   * multipart 文件上传（@ohos.request.uploadFile）
   * 目标服务端契约：multipart 字段名 file（resume-service :3003 /v1/resume/upload 等）
   */
  private async uploadMultipart<T>(url: string, fileReq: UploadFileRequest): Promise<ApiResponse<T>> {
    if (!this.context) {
      const noCtx: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.NETWORK_ERROR, 'Upload unavailable: context not initialized')
      };
      return noCtx;
    }

    const fullUrl: string = url.startsWith('http') ? url : `${this.baseUrl}${url}`;
    const fileName: string = fileReq.fileName && fileReq.fileName.length > 0 ? fileReq.fileName : 'resume.txt';

    // uri 规则：internal:// 原样；沙箱 cacheDir 绝对路径转 internal://cache/ 相对路径
    let fileUri: string = fileReq.filePath;
    if (!fileUri.startsWith('internal://')) {
      const cacheDir: string = this.context.cacheDir;
      if (fileUri.startsWith(cacheDir + '/')) {
        fileUri = 'internal://cache/' + fileUri.substring(cacheDir.length + 1);
      } else {
        fileUri = 'internal://cache/' + fileUri.substring(fileUri.lastIndexOf('/') + 1);
      }
    }

    // 请求头：Bearer 透传（Content-Type 由平台自动设为 multipart/form-data + boundary）
    const header: Record<string, string> = {};
    if (this.authToken) {
      header['Authorization'] = `Bearer ${this.authToken}`;
    }

    const uploadConfig: request.UploadConfig = {
      url: fullUrl,
      header: header,
      method: 'POST',
      files: [{
        filename: fileName,
        name: 'file',
        uri: fileUri,
        type: 'application/octet-stream'
      }],
      data: []
    };

    hilog.info(DOMAIN, 'HTTP', 'UPLOAD %{public}s → %{public}s (%{public}s)', fileName, fullUrl, fileUri);

    try {
      const taskStates: Array<request.TaskState> = await new Promise<Array<request.TaskState>>(
        (resolve, reject) => {
          request.uploadFile(this.context!, uploadConfig).then((uploadTask: request.UploadTask) => {
            uploadTask.on('complete', (states: Array<request.TaskState>) => {
              resolve(states);
            });
            uploadTask.on('fail', (states: Array<request.TaskState>) => {
              reject(new UploadTaskFailError(states));
            });
          }).catch((err: Error) => {
            reject(err);
          });
        }
      );

      // complete：message 为服务端响应体
      const state: request.TaskState = taskStates.length > 0
        ? taskStates[0]
        : { path: '', responseCode: 0, message: '' };
      return parseBodyResponse<T>(200, state.message || '');
    } catch (error) {
      if (error instanceof UploadTaskFailError) {
        // fail：message 通常为服务端错误响应体（如 {"error":"convert_failed",...}），按错误状态解析
        const msg: string = error.taskStates.length > 0 ? (error.taskStates[0].message || '') : '';
        return parseBodyResponse<T>(400, msg);
      }
      const errMsg: string = (error as Error).message || 'Upload failed';
      hilog.error(DOMAIN, 'HTTP', 'UPLOAD FAILED: %{public}s', errMsg);
      const result: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.NETWORK_ERROR, errMsg)
      };
      return result;
    }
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
    return parseBodyResponse<T>(response.responseCode, (response.result as string) || '');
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

// ============================================================
// 文件级工具
// ============================================================

/** upload 任务 fail 事件包装（携带 TaskState 列表以便读取服务端错误体） */
class UploadTaskFailError extends Error {
  readonly taskStates: Array<request.TaskState>;

  constructor(states: Array<request.TaskState>) {
    super('upload task failed');
    this.taskStates = states;
  }
}

/** 识别 formData 是否为文件上传请求（UploadFileRequest 形态） */
function asUploadFileRequest(formData: Object): UploadFileRequest | null {
  const candidate: UploadFileRequest = formData as UploadFileRequest;
  if (typeof candidate.filePath === 'string' && candidate.filePath.length > 0) {
    return candidate;
  }
  return null;
}

/**
 * 解析 HTTP 响应体 → ApiResponse
 * - 2xx：JSON.parse 为 data
 * - 非 2xx：Looma {error, message, ...extra} 优先，降级 FastAPI {"detail": {...}} / {"detail": "msg"}
 */
function parseBodyResponse<T>(statusCode: number, bodyStr: string): ApiResponse<T> {
  // 成功响应
  if (statusCode >= 200 && statusCode < 300) {
    try {
      const data: T | null = bodyStr.length > 0 ? JSON.parse(bodyStr) as T : null;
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
    const parsedError: Record<string, Object> = bodyStr.length > 0
      ? JSON.parse(bodyStr) as Record<string, Object>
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

    // Looma 错误码优先；缺失时降级解析 FastAPI 封套 {"detail": {"code", "message"}} 或 {"detail": "msg"}
    // （新架构网关透传 Tatha 429 quota_exceeded 等即为此格式）
    let errCode: string = (parsedError['error'] as string) || (parsedError['code'] as string) || '';
    let errMsg: string = (parsedError['message'] as string) || '';
    if (errCode.length === 0 && errMsg.length === 0) {
      const detailField: Object | undefined = parsedError['detail'];
      if (typeof detailField === 'string') {
        errMsg = detailField;
      } else if (detailField !== undefined) {
        const detailObj: Record<string, Object> = detailField as Record<string, Object>;
        errCode = (detailObj['code'] as string) || '';
        errMsg = (detailObj['message'] as string) || '';
      }
    }

    const result: ApiResponse<T> = {
      success: false,
      error: {
        code: errCode.length > 0 ? errCode : 'UNKNOWN_ERROR',
        message: errMsg.length > 0 ? errMsg : 'Request failed',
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
