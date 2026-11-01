/**
 * Bridge 类型契约
 * 与 shared-core 中 HarmonyApiClient 的构造函数签名精确对齐
 * 所有 Bridge 实现必须严格遵循此类型契约
 */

// ---- HTTP 请求配置（注入到 HarmonyApiClient 的 requestFn 入参）----

/** 支持的 HTTP 方法（PATCH 由 Bridge 层自动降级为 POST + X-HTTP-Method-Override） */
export type BridgeHttpMethod = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';

/** 传递给 requestFn 的请求配置 */
export interface BridgeRequestConfig {
  /** HTTP 方法 */
  method: BridgeHttpMethod;
  /** 完整 URL（已拼接 baseURL + path） */
  url: string;
  /** 请求头（不含 Content-Type，由 Bridge 层自动添加） */
  headers?: Record<string, string>;
  /** 请求体：字符串直接作为 body；Object 自动 JSON.stringify */
  body?: string | Object;
  /** 超时时间（ms），默认 90000 */
  timeout?: number;
}

/** requestFn 的返回类型 —— 原始响应，由 HarmonyApiClient 解析 */
export interface BridgeResponse {
  /** HTTP 状态码 */
  statusCode: number;
  /** 响应头 */
  headers: Record<string, string>;
  /** 响应体原始字符串 */
  data: string;
}

/** requestFn 函数签名 */
export type HarmonyRequestFn = (config: BridgeRequestConfig) => Promise<BridgeResponse>;

// ---- 文件上传（Phase 2.5）----

/** 上传请求配置 */
export interface BridgeUploadConfig {
  /** 上传目标 URL */
  url: string;
  /** 本地文件路径（沙箱路径） */
  filePath: string;
  /** 文件名 */
  fileName: string;
  /** 额外请求头 */
  headers?: Record<string, string>;
  /** 上传进度回调 */
  onProgress?: (uploaded: number, total: number) => void;
}

/** uploadFn 函数签名（stub for Phase 2.5） */
export type HarmonyUploadFn = (config: BridgeUploadConfig) => Promise<BridgeResponse>;

// ---- 存储适配器（注入到 HarmonyApiClient 的 storage 入参）----

/** Bridge 层存储接口 —— 与 @ohos.data.preferences 解耦 */
export interface BridgeStorage {
  /** 读取字符串值，key 不存在返回 null */
  get(key: string): Promise<string | null>;
  /** 写入字符串值 */
  set(key: string, value: string): Promise<void>;
  /** 删除 key */
  remove(key: string): Promise<void>;
}
