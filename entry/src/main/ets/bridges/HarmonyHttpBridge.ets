/**
 * HarmonyHttpBridge
 * 将 @ohos.net.http 封装为 HarmonyRequestFn / HarmonyUploadFn
 *
 * 关键设计决策：
 * - 每次请求独立 http 实例：createHttp() / destroy() 避免连接状态污染
 * - PATCH 兼容：自动降级为 POST + X-HTTP-Method-Override: PATCH
 * - uploadFn 为 stub：上传需要 @ohos.request + UIAbilityContext，标记为 Phase 2.5
 */

import http from '@ohos.net.http';
import request from '@ohos.request';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { BridgeUploadConfig } from './BridgeTypes';
import type {
  HarmonyRequestFn,
  HarmonyUploadFn,
  BridgeRequestConfig,
  BridgeResponse,
} from './BridgeTypes';

const TAG = 'HarmonyHttpBridge';
const DOMAIN = 0x0002;

/** 默认超时（ms）—— 海外 AI 对话可能 >30s */
const DEFAULT_TIMEOUT = 90000;

/**
 * 创建基于 @ohos.net.http 的 requestFn
 * 注入到 HarmonyApiClient 构造函数
 *
 * @example
 *   const client = new HarmonyApiClient({
 *     baseURL: 'https://api.looma.com',
 *     requestFn: createOhosRequestFn(),
 *     storage,
 *   });
 */
export function createOhosRequestFn(): HarmonyRequestFn {
  return async (config: BridgeRequestConfig): Promise<BridgeResponse> => {
    const httpRequest = http.createHttp();
    const effectiveMethod = normalizeMethod(config.method);

    hilog.info(DOMAIN, TAG, '%{public}s %{public}s', effectiveMethod, config.url);

    try {
      // PATCH 降级：PATCH → POST + X-HTTP-Method-Override
      const isPatch = config.method === 'PATCH';
      const actualMethod: http.RequestMethod = isPatch
        ? http.RequestMethod.POST
        : mapToOhosMethod(effectiveMethod);

      // 构建请求头
      const headers = buildRequestHeaders(config.headers, isPatch);

      // 构建 HTTP 选项
      const httpOptions: http.HttpRequestOptions = {
        method: actualMethod,
        header: headers,
        connectTimeout: config.timeout ?? DEFAULT_TIMEOUT,
        readTimeout: config.timeout ?? DEFAULT_TIMEOUT,
      };

      // 添加请求体（非 GET 方法）
      if (effectiveMethod !== 'GET' && config.body !== undefined) {
        const bodyStr = typeof config.body === 'string'
          ? config.body
          : JSON.stringify(config.body);
        httpOptions.extraData = bodyStr as string | ArrayBuffer;
      }

      // 发起请求（回调式 API）
      const response: http.HttpResponse = await new Promise<http.HttpResponse>(
        (resolve, reject) => {
          httpRequest.request(config.url, httpOptions, (err: Error, data: http.HttpResponse) => {
            if (err) {
              reject(err);
            } else {
              resolve(data);
            }
          });
        }
      );

      hilog.info(DOMAIN, TAG,
        '%{public}s %{public}s → %{public}d',
        effectiveMethod, config.url, response.responseCode);

      // 提取响应头
      const responseHeaders = extractHeaders(response.header as string);

      return {
        statusCode: response.responseCode,
        headers: responseHeaders,
        data: (response.result as string) || '',
      };

    } catch (error) {
      const errMsg = (error as Error).message || 'Network request failed';
      hilog.error(DOMAIN, TAG,
        '%{public}s %{public}s FAILED: %{public}s',
        effectiveMethod, config.url, errMsg);

      throw new Error(`[${TAG}] ${errMsg}`);

    } finally {
      httpRequest.destroy();
    }
  };
}

/**
 * 创建 uploadFn（Phase 2.5 完成）
 *
 * 使用 @ohos.request.uploadFile + UIAbilityContext 实现文件上传，
 * 支持进度回调、Bearer token 透传。
 *
 * @param context - UIAbilityContext（由 EntryAbility 注入）
 *
 * @example
 *   const client = new HarmonyApiClient({
 *     baseURL: 'https://api.looma.com',
 *     requestFn: createOhosRequestFn(),
 *     uploadFn: createOhosUploadFn(this.getUIContext().getHostContext()),
 *     storage,
 *   });
 */
export function createOhosUploadFn(context: common.Context): HarmonyUploadFn {
  return async (config: BridgeUploadConfig): Promise<BridgeResponse> => {
    const uploadUrl: string = config.url;
    const fileUri: string = resolveFileUriForUpload(context, config.filePath);

    hilog.info(DOMAIN, TAG, 'Upload: %{public}s → %{public}s', fileUri, uploadUrl);

    // 构建请求头（Content-Type 由平台自动设为 multipart/form-data）
    const header: Record<string, string> = {};
    if (config.headers) {
      const headerKeys: string[] = Object.keys(config.headers);
      for (let i: number = 0; i < headerKeys.length; i++) {
        const hk: string = headerKeys[i];
        const hv: string | undefined = config.headers[hk];
        if (hv !== undefined) {
          header[hk] = hv;
        }
      }
    }

    const uploadConfig: request.UploadConfig = {
      url: uploadUrl,
      header: header,
      method: 'POST',
      files: [
        {
          filename: config.fileName,
          name: 'file',
          uri: fileUri,
          type: 'application/octet-stream',
        }
      ],
      data: [],
    };

    return new Promise<BridgeResponse>((resolve, reject) => {
      request.uploadFile(context, uploadConfig).then((uploadTask: request.UploadTask) => {
        // 进度回调
        if (config.onProgress) {
          uploadTask.on('progress', (uploadedSize: number, totalSize: number) => {
            config.onProgress!(uploadedSize, totalSize);
          });
        }

        uploadTask.on('complete', (taskStates: Array<request.TaskState>) => {
          if (taskStates.length > 0) {
            const state: request.TaskState = taskStates[0];
            // responseCode 可能不存在于某些版本，默认 200
            const statusCode: number = typeof state.responseCode === 'number' ? state.responseCode : 200;
            resolve({
              statusCode: statusCode,
              data: state.message ?? '',
              headers: {},
            });
          } else {
            resolve({
              statusCode: 200,
              data: '',
              headers: {},
            });
          }
          hilog.info(DOMAIN, TAG, 'Upload complete for %{public}s', config.fileName);
        });

        uploadTask.on('fail', (taskStates: Array<request.TaskState>) => {
          const errorMsg: string = taskStates.length > 0
            ? (taskStates[0].message ?? 'Upload task failed')
            : 'Upload task failed';
          hilog.error(DOMAIN, TAG, 'Upload failed: %{public}s', errorMsg);
          reject(new Error(errorMsg));
        });
      }).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Upload init failed: %{public}s', err.message);
        reject(new Error('[' + TAG + '] Upload initialization failed: ' + err.message));
      });
    });
  };
}

/**
 * 将 config.filePath 转换为 request.uploadFile 可识别的沙箱 URI
 *
 * 规则：
 * - 已有 internal:// 前缀 → 直接使用
 * - 其他 → 从文件名构造 internal://cache/<filename>
 */
function resolveFileUriForUpload(context: common.Context, filePath: string): string {
  if (filePath.startsWith('internal://')) {
    return filePath;
  }
  const baseName: string = filePath.substring(filePath.lastIndexOf('/') + 1);
  return 'internal://cache/' + baseName;
}

// ---- 内部工具函数 ----

/**
 * 标准化 HTTP 方法名，PATCH 在内部降级
 */
function normalizeMethod(method: string): string {
  return method.toUpperCase();
}

/**
 * 映射到 @ohos.net.http.RequestMethod 枚举
 */
function mapToOhosMethod(method: string): http.RequestMethod {
  switch (method) {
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
 * 构建请求头
 * - 自动添加 Content-Type / Accept
 * - 合并自定义 headers
 * - PATCH 请求追加 X-HTTP-Method-Override
 */
function buildRequestHeaders(
  customHeaders: Record<string, string> | undefined,
  isPatch: boolean
): Record<string, string> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  if (customHeaders) {
    const keys = Object.keys(customHeaders);
    for (let i = 0; i < keys.length; i++) {
      headers[keys[i]] = customHeaders[keys[i]];
    }
  }

  if (isPatch) {
    headers['X-HTTP-Method-Override'] = 'PATCH';
  }

  return headers;
}

/**
 * 解析 HTTP 响应头原始字符串 → Record
 * @ohos.net.http 的 response.header 可能是字符串或对象
 */
function extractHeaders(headerRaw: string | Object): Record<string, string> {
  const result: Record<string, string> = {};

  if (!headerRaw) {
    return result;
  }

  // 如果是字符串，按行解析 "Key: Value"
  if (typeof headerRaw === 'string') {
    const lines = headerRaw.split('\n');
    for (const line of lines) {
      const colonIdx = line.indexOf(':');
      if (colonIdx > 0) {
        const key = line.substring(0, colonIdx).trim();
        const value = line.substring(colonIdx + 1).trim();
        result[key] = value;
      }
    }
    return result;
  }

  // 如果已经是对象，直接转换
  if (typeof headerRaw === 'object') {
    const keys = Object.keys(headerRaw as Record<string, Object>);
    for (const key of keys) {
      result[key] = String((headerRaw as Record<string, Object>)[key]);
    }
  }

  return result;
}
