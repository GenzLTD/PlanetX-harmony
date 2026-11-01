/**
 * HarmonyApiClient — bridges-based API 客户端（ArkTS 严格兼容版）
 *
 * ArkTS 约束：
 * - 禁止 indexed signatures → 所有 Map 用 Record<string, string> 等内置类型
 * - 禁止 props-by-index bracket access → 全部改用 method-based access
 * - 禁止 structural typing → 所有对象字面量赋值给明确类型的变量
 * - 禁止 union with undefined in interfaces → 用 ? optional field
 */

import type { HarmonyRequestFn, HarmonyUploadFn, BridgeStorage, BridgeRequestConfig, BridgeHttpMethod } from '../../bridges/BridgeTypes';
import { ApiClientError, ERROR_CODES } from './errors';
import * as endpoints from './endpoints';

// ---- Token 存储键 ----
interface TokenKeySet {
  ACCESS_TOKEN: string;
  REFRESH_TOKEN: string;
  EXPIRES_AT: string;
  USER: string;
}

const KEYS: TokenKeySet = {
  ACCESS_TOKEN: 'looma_token',
  REFRESH_TOKEN: 'looma_refresh_token',
  EXPIRES_AT: 'looma_token_expires_at',
  USER: 'looma_user',
};

// ---- 客户端配置 ----
export interface HarmonyApiClientConfig {
  baseURL: string;
  requestFn: HarmonyRequestFn;
  storage: BridgeStorage;
  uploadFn?: HarmonyUploadFn; // optional (stub for Phase 2.5)
}

// ---- 内部响应类型（支持 dot-access）----
interface AuthApiResponse {
  access_token: string;
  refresh_token: string;
  token_type: string;
  expires_in: number;
  user: Record<string, string>;
  error: string;
  message: string;
}

interface GenericApiResponse {
  error: string;
  message: string;
  resumes: Object[];
  total: number;
  jobs: Object[];
  user: Record<string, string>;
}

// ---- 业务类型 ----
export interface JobItem {
  id: string;
  title: string;
  company: string;
  location: string;
  salary: string;
  tags: string[];
  description: string;
  requirements: string[];
  posted_at: string;
  match_score: number;
}

export interface JobListResponse {
  jobs: JobItem[];
  total: number;
}

export interface LoomaUser {
  id: string;
  email: string;
  name: string;
  avatar: string;
  tier: string;
  provider: string;
  open_id: string;
  union_id: string;
  created_at: string;
  updated_at: string;
}

// ============================================================
// Helpers: bracket-free property access on Record
// ============================================================

function getStr(obj: Record<string, Object>, key: string, fallback: string): string {
  const v: Object | undefined = obj[key];
  return (typeof v === 'string') ? v : fallback;
}

function getNum(obj: Record<string, Object>, key: string, fallback: number): number {
  const v: Object | undefined = obj[key];
  return (typeof v === 'number') ? (v as number) : fallback;
}

function getObj(obj: Record<string, Object>, key: string): Record<string, Object> {
  const v: Object | undefined = obj[key];
  return (v && typeof v === 'object') ? (v as Record<string, Object>) : {};
}

function getBool(obj: Record<string, Object>, key: string): boolean {
  const v: Object | undefined = obj[key];
  return (typeof v === 'boolean') ? (v as boolean) : false;
}

function getList(obj: Record<string, Object>, key: string): Object[] {
  const v: Object | undefined = obj[key];
  return (v && Array.isArray(v)) ? (v as Object[]) : [];
}

// ============================================================
// HarmonyApiClient
// ============================================================

export class HarmonyApiClient {
  private baseURL: string;
  private requestFn: HarmonyRequestFn;
  private storage: BridgeStorage;
  private uploadFn: HarmonyUploadFn | undefined;
  private refreshPromise: Promise<void> | null;

  constructor(config: HarmonyApiClientConfig) {
    this.baseURL = config.baseURL.replace(/\/+$/, '');
    this.requestFn = config.requestFn;
    this.storage = config.storage;
    this.uploadFn = config.uploadFn;
    this.refreshPromise = null;
  }

  // ==================== 初始化 ====================

  async init(): Promise<void> {
    const token: string | null = await this.storage.get(KEYS.ACCESS_TOKEN);
    if (token === null) {
      return;
    }

    const expiresStr: string | null = await this.storage.get(KEYS.EXPIRES_AT);
    if (expiresStr === null) {
      return;
    }

    const expiry: number = Number(expiresStr);
    if (Date.now() >= expiry * 1000) {
      try {
        await this.refreshAccessToken();
      } catch (err) {
        await this.clearToken();
      }
    }
  }

  // ==================== 认证 API ====================

  async isLoggedIn(): Promise<boolean> {
    const token: string | null = await this.storage.get(KEYS.ACCESS_TOKEN);
    return token !== null && token !== '';
  }

  async register(email: string, password: string, name?: string): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['email'] = email;
    body['password'] = password;
    if (name) {
      body['name'] = name;
    }

    const resp: Record<string, Object> = await this.apiRequest('POST', endpoints.AUTH.REGISTER, body);

    const token: string = getStr(resp, 'access_token', '');
    const refresh: string = getStr(resp, 'refresh_token', '');
    const expiresIn: number = getNum(resp, 'expires_in', 86400);

    if (token !== '') {
      await this.saveToken(token, refresh, expiresIn);
    }

    const userObj: Record<string, Object> = getObj(resp, 'user');
    if (Object.keys(userObj).length > 0) {
      await this.storage.set(KEYS.USER, JSON.stringify(userObj));
    }

    return userObj;
  }

  async login(email: string, password: string): Promise<Record<string, Object>> {
    const loginBody: Record<string, Object> = {};
    loginBody['email'] = email;
    loginBody['password'] = password;

    const respData: Record<string, Object> = await this.apiRequest('POST', endpoints.AUTH.LOGIN, loginBody);

    const token: string = getStr(respData, 'access_token', '');
    if (token === '') {
      throw new ApiClientError(
        { code: ERROR_CODES.UNAUTHORIZED, message: 'Login failed: no token returned' },
        401
      );
    }

    const refresh: string = getStr(respData, 'refresh_token', '');
    const expiresIn: number = getNum(respData, 'expires_in', 86400);
    await this.saveToken(token, refresh, expiresIn);

    const userData: Record<string, Object> = getObj(respData, 'user');
    if (Object.keys(userData).length > 0) {
      await this.storage.set(KEYS.USER, JSON.stringify(userData));
    }

    return userData;
  }

  async getProfile(): Promise<Record<string, Object>> {
    const respData: Record<string, Object> = await this.apiRequest('GET', endpoints.AUTH.PROFILE);
    const userData: Record<string, Object> = getObj(respData, 'user');
    if (Object.keys(userData).length > 0) {
      return userData;
    }
    return respData;
  }

  async logout(): Promise<void> {
    try {
      await this.apiRequest('POST', '/v1/auth/logout', undefined);
    } catch (err) {
      // 即使后端登出失败也清除本地 token
    }
    await this.clearToken();
  }

  // ==================== Token 管理 ====================

  async getAccessToken(): Promise<string | null> {
    return this.storage.get(KEYS.ACCESS_TOKEN);
  }

  // ==================== 岗位 API ====================

  async getJobs(page: number, size: number): Promise<Record<string, Object>> {
    const params: Record<string, string> = {};
    params['page'] = String(page);
    params['page_size'] = String(size);
    return this.apiRequest('GET', endpoints.JOBS.LIST, undefined, params);
  }

  async searchJobs(query: string, page: number, size: number): Promise<Record<string, Object>> {
    const params: Record<string, string> = {};
    params['q'] = query;
    params['page'] = String(page);
    params['page_size'] = String(size);
    return this.apiRequest('GET', endpoints.JOBS.SEARCH, undefined, params);
  }

  async getJobDetail(jobId: string): Promise<Record<string, Object>> {
    return this.apiRequest('GET', endpoints.JOBS.DETAIL + jobId);
  }

  async getRecommendedJobs(): Promise<Record<string, Object>> {
    return this.apiRequest('GET', endpoints.JOBS.RECOMMEND);
  }

  // ==================== 游戏 API ====================

  async startGame(): Promise<Record<string, Object>> {
    return this.apiRequest('POST', endpoints.GAME.START);
  }

  async submitAnswer(gameId: string, answer: Object): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['game_id'] = gameId;
    body['answer'] = answer;
    return this.apiRequest('POST', endpoints.GAME.ANSWER, body);
  }

  async getGameResult(gameId: string): Promise<Record<string, Object>> {
    return this.apiRequest('GET', endpoints.GAME.RESULT + '?game_id=' + gameId);
  }

  // ==================== 简历 API ====================

  async getResumeList(): Promise<Record<string, Object>> {
    return this.apiRequest('GET', endpoints.RESUME.LIST);
  }

  async deleteResume(resumeId: string): Promise<Record<string, Object>> {
    return this.apiRequest('DELETE', endpoints.RESUME.DELETE + resumeId);
  }

  // ==================== AI 对话 API ====================

  async askQuestion(question: string, context?: Object): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['question'] = question;
    if (context) {
      body['context'] = context;
    }
    return this.apiRequest('POST', endpoints.ASK.QUERY, body);
  }

  // ==================== 征信 API（归一后：企业信用分析） ====================

  async analyzeCredit(text: string): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['text'] = text;
    return this.apiRequest('POST', endpoints.CREDIT.ANALYZE, body);
  }

  async checkCompany(name: string): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['company_name'] = name;
    return this.apiRequest('POST', endpoints.CREDIT.CHECK_COMPANY, body);
  }

  async checkCompanyDetail(name: string): Promise<Record<string, Object>> {
    const body: Record<string, Object> = {};
    body['company_name'] = name;
    return this.apiRequest('POST', endpoints.CREDIT.CHECK_COMPANY_DETAIL, body);
  }

  // ==================== 内部方法 ====================

  /**
   * 核心 API 请求方法 - 使用 BridgeRequestConfig 类型（禁止 Record<string, Object> 作为入参）
   */
  private async apiRequest(
    method: string,
    path: string,
    body?: Object,
    params?: Record<string, string>
  ): Promise<Record<string, Object>> {
    // 构建完整 URL
    let url: string = this.baseURL + path;
    if (params) {
      const keys: string[] = Object.keys(params);
      if (keys.length > 0) {
        url += '?';
        for (let i: number = 0; i < keys.length; i++) {
          const k: string = keys[i];
          if (i > 0) {
            url += '&';
          }
          const v: string = params[k];
          url += encodeURIComponent(k) + '=' + encodeURIComponent(v);
        }
      }
    }

    // 构建请求头
    const headers: Record<string, string> = {};
    const token: string | null = await this.storage.get(KEYS.ACCESS_TOKEN);
    if (token) {
      headers['Authorization'] = 'Bearer ' + token;
    }

    // 构建 BridgeRequestConfig
    const methodTyped: BridgeHttpMethod = method as BridgeHttpMethod;
    const config: BridgeRequestConfig = {
      method: methodTyped,
      url: url,
      headers: headers,
      body: body,
    };

    try {
      const response = await this.requestFn(config);
      return this.parseResponse(response.statusCode, response.data);
    } catch (error) {
      if (error instanceof ApiClientError && error.statusCode === 401) {
        // 401: 尝试刷新 token 并重试
        try {
          await this.refreshAccessToken();
        } catch (refreshErr) {
          const msg: string = (refreshErr instanceof Error) ? refreshErr.message : 'Token refresh failed';
          throw new Error(msg);
        }

        // 用新 token 重试
        const newToken: string | null = await this.storage.get(KEYS.ACCESS_TOKEN);
        const retryHeaders: Record<string, string> = {};
        if (newToken) {
          retryHeaders['Authorization'] = 'Bearer ' + newToken;
        }

        const retryConfig: BridgeRequestConfig = {
          method: methodTyped,
          url: url,
          headers: retryHeaders,
          body: body,
        };

        const retryResp = await this.requestFn(retryConfig);

        if (retryResp.statusCode >= 400) {
          const errData: Record<string, Object> = this.tryParseJSON(retryResp.data);
          const errCode: string = getStr(errData, 'error', ERROR_CODES.INTERNAL_ERROR);
          const errMsg: string = getStr(errData, 'message', 'Request failed after retry');
          throw new ApiClientError({ code: errCode, message: errMsg }, retryResp.statusCode);
        }

        return this.parseResponse(retryResp.statusCode, retryResp.data);
      }
      // 非 401 或非 ApiClientError，确保是 Error 类型再抛出
      if (error instanceof Error) {
        throw error;
      }
      throw new Error('Unknown request error');
    }
  }

  /**
   * 解析响应（bracket-free）
   */
  private parseResponse(statusCode: number, rawData: string): Record<string, Object> {
    const data: Record<string, Object> = this.tryParseJSON(rawData);

    if (statusCode >= 400) {
      const errCode: string = getStr(data, 'error', ERROR_CODES.INTERNAL_ERROR);
      const errMsg: string = getStr(data, 'message', 'Request failed');
      throw new ApiClientError({ code: errCode, message: errMsg }, statusCode);
    }

    const errField: string = getStr(data, 'error', '');
    if (errField !== '') {
      const errMsg: string = getStr(data, 'message', 'Unknown backend error');
      throw new ApiClientError({ code: errField, message: errMsg }, statusCode);
    }

    return data;
  }

  /**
   * 安全 JSON 解析（返回空 Record，不返回 null，避免 null check）
   */
  private tryParseJSON(raw: string): Record<string, Object> {
    if (!raw) {
      return {};
    }
    try {
      return JSON.parse(raw) as Record<string, Object>;
    } catch (err) {
      return {};
    }
  }

  /**
   * 刷新 access token（直接使用 requestFn，避免 apiRequest 的递归 401 问题）
   */
  private async refreshAccessToken(): Promise<void> {
    if (this.refreshPromise) {
      return this.refreshPromise;
    }

    this.refreshPromise = this.doRefreshInternal();
    try {
      await this.refreshPromise;
    } finally {
      this.refreshPromise = null;
    }
  }

  private async doRefreshInternal(): Promise<void> {
    const refreshToken: string | null = await this.storage.get(KEYS.REFRESH_TOKEN);
    if (!refreshToken) {
      await this.clearToken();
      throw new ApiClientError(
        { code: ERROR_CODES.TOKEN_EXPIRED, message: 'No refresh token available' },
        401
      );
    }

    const refreshBody: Record<string, Object> = {};
    refreshBody['refresh_token'] = refreshToken;

    const refreshHeaders: Record<string, string> = {};
    refreshHeaders['Content-Type'] = 'application/json';

    const refreshConfig: BridgeRequestConfig = {
      method: 'POST',
      url: this.baseURL + endpoints.AUTH.REFRESH,
      headers: refreshHeaders,
      body: refreshBody,
    };

    const refreshResp = await this.requestFn(refreshConfig);
    const refreshData: Record<string, Object> = this.tryParseJSON(refreshResp.data);

    const newToken: string = getStr(refreshData, 'access_token', '');
    if (newToken === '') {
      await this.clearToken();
      throw new ApiClientError(
        { code: ERROR_CODES.TOKEN_EXPIRED, message: 'Token refresh failed' },
        401
      );
    }

    const newRefresh: string = getStr(refreshData, 'refresh_token', '');
    const newExpires: number = getNum(refreshData, 'expires_in', 86400);
    await this.saveToken(newToken, newRefresh !== '' ? newRefresh : refreshToken, newExpires);
  }

  private async saveToken(access: string, refresh: string, expiresIn: number): Promise<void> {
    const expiresAt: number = Math.floor(Date.now() / 1000) + expiresIn;
    await this.storage.set(KEYS.ACCESS_TOKEN, access);
    await this.storage.set(KEYS.REFRESH_TOKEN, refresh);
    await this.storage.set(KEYS.EXPIRES_AT, String(expiresAt));
  }

  private async clearToken(): Promise<void> {
    await this.storage.remove(KEYS.ACCESS_TOKEN);
    await this.storage.remove(KEYS.REFRESH_TOKEN);
    await this.storage.remove(KEYS.EXPIRES_AT);
    await this.storage.remove(KEYS.USER);
  }
}
