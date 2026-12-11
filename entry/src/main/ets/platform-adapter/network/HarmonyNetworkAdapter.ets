/**
 * 鸿蒙平台网络适配器
 * 封装 @ohos.net.http API
 */

import http from '@ohos.net.http';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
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
   * - formData 为 UploadFileRequest（含 filePath）时：用 @ohos.net.http 一次送完 multipart
   * - 其他形态：维持 JSON POST 兼容旧行为
   *
   * 不用 @ohos.request.uploadFile。那条链路对本地 HTTP 会在正文传完前以结果码 14
   *（Request failed）失败，网关又会无超时地等剩余正文。
   */
  async upload<T>(url: string, formData: Object): Promise<ApiResponse<T>> {
    const fileReq: UploadFileRequest | null = asUploadFileRequest(formData);
    if (fileReq !== null) {
      return this.uploadMultipart<T>(url, fileReq);
    }
    return this.request<T>(url, { method: 'POST', body: formData });
  }

  /**
   * multipart 文件上传。字段名 file，与 resume-service /v1/resume/upload 一致。
   * 正文带 Content-Length，一次写完，不再走 uploadFile。
   */
  private async uploadMultipart<T>(url: string, fileReq: UploadFileRequest): Promise<ApiResponse<T>> {
    const fullUrl: string = url.startsWith('http') ? url : `${this.baseUrl}${url}`;
    const fileName: string = fileReq.fileName && fileReq.fileName.length > 0 ? fileReq.fileName : 'resume.txt';
    const absPath: string = this.resolveCachePath(fileReq.filePath);
    if (absPath.length === 0) {
      const missing: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.NETWORK_ERROR, 'Upload unavailable: cannot resolve file path')
      };
      return missing;
    }

    let packed: MultipartPayload;
    try {
      packed = readFileAsMultipart(absPath, fileName);
    } catch (error) {
      const errMsg: string = (error as Error).message || 'Failed to read file';
      hilog.error(DOMAIN, 'HTTP', 'UPLOAD READ FAILED: %{public}s', errMsg);
      const readFail: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.NETWORK_ERROR, errMsg)
      };
      return readFail;
    }

    const httpRequest = http.createHttp();
    hilog.info(DOMAIN, 'HTTP', 'UPLOAD %{public}s → %{public}s (%{public}d bytes)',
      fileName, fullUrl, packed.body.byteLength);
    try {
      const headers: Record<string, string> = this.buildHeaders({
        'Content-Type': `multipart/form-data; boundary=${packed.boundary}`
      });
      const httpOptions: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: packed.body,
        connectTimeout: this.timeout,
        readTimeout: this.timeout
      };
      const response: http.HttpResponse = await new Promise<http.HttpResponse>((resolve, reject) => {
        httpRequest.request(fullUrl, httpOptions, (err: Error, data: http.HttpResponse) => {
          if (err) {
            reject(err);
          } else {
            resolve(data);
          }
        });
      });
      hilog.info(DOMAIN, 'HTTP', 'UPLOAD %{public}s → %{public}d', fullUrl, response.responseCode);
      return parseBodyResponse<T>(response.responseCode, (response.result as string) || '');
    } catch (error) {
      const errMsg: string = (error as Error).message || 'Upload failed';
      hilog.error(DOMAIN, 'HTTP', 'UPLOAD FAILED: %{public}s', errMsg);
      const result: ApiResponse<T> = {
        success: false,
        error: createError(ERROR_CODES.NETWORK_ERROR, errMsg)
      };
      return result;
    } finally {
      httpRequest.destroy();
    }
  }

  /** internal://cache/ 相对名还原到本应用沙箱；绝对路径原样使用。 */
  private resolveCachePath(filePath: string): string {
    const cachePrefix: string = 'internal://cache/';
    if (filePath.startsWith(cachePrefix)) {
      if (this.context === undefined) {
        return '';
      }
      return `${this.context.cacheDir}/${filePath.substring(cachePrefix.length)}`;
    }
    if (filePath.startsWith('internal://')) {
      return '';
    }
    return filePath;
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
    const plain: string = bodyStr.trim();
    const shown: string = plain.length > 0 ? plain.substring(0, 180) : 'Request failed';
    const result: ApiResponse<T> = {
      success: false,
      error: createError(ERROR_CODES.INTERNAL_ERROR, shown)
    };
    return result;
  }
}

interface MultipartPayload {
  boundary: string;
  body: ArrayBuffer;
}

function sanitizeUploadFileName(name: string): string {
  let out: string = '';
  for (let i = 0; i < name.length; i++) {
    const ch: string = name.charAt(i);
    if (ch === '"' || ch === '\r' || ch === '\n' || ch === '\\') {
      out += '_';
    } else {
      out += ch;
    }
  }
  return out.length > 0 ? out : 'resume.txt';
}

/** 把沙箱文件包成一段带 Content-Length 的 multipart，字段名为 file。 */
function readFileAsMultipart(absPath: string, fileName: string): MultipartPayload {
  const file: fs.File = fs.openSync(absPath, fs.OpenMode.READ_ONLY);
  try {
    const stat: fs.Stat = fs.statSync(absPath);
    const fileBytes: ArrayBuffer = new ArrayBuffer(stat.size);
    if (stat.size > 0) {
      fs.readSync(file.fd, fileBytes);
    }
    const boundary: string = `LoomaResume${Date.now().toString(16)}`;
    const safeName: string = sanitizeUploadFileName(fileName);
    const encoder: util.TextEncoder = new util.TextEncoder();
    const head: Uint8Array = encoder.encodeInto(
      `--${boundary}\r\nContent-Disposition: form-data; name="file"; filename="${safeName}"\r\nContent-Type: application/octet-stream\r\n\r\n`
    );
    const tail: Uint8Array = encoder.encodeInto(`\r\n--${boundary}--\r\n`);
    const fileView: Uint8Array = new Uint8Array(fileBytes);
    const bodyBuf: ArrayBuffer = new ArrayBuffer(head.byteLength + fileView.byteLength + tail.byteLength);
    const body: Uint8Array = new Uint8Array(bodyBuf);
    body.set(head, 0);
    body.set(fileView, head.byteLength);
    body.set(tail, head.byteLength + fileView.byteLength);
    const payload: MultipartPayload = {
      boundary: boundary,
      body: bodyBuf
    };
    return payload;
  } finally {
    fs.closeSync(file);
  }
}
