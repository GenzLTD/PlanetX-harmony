/**
 * Looma API 客户端
 * 封装 HTTP 请求 + JWT Token 管理 + 401 自动刷新
 * 与 Looma Flask 后端 (:5200) 直接对接
 */
import type { INetworkAdapter, IStorageAdapter } from '../../platform-adapter/interfaces';
import { ApiClientError, ERROR_CODES } from './errors';
import * as endpoints from './endpoints';

// ---- Token 存储键 ----
const KEYS = {
  ACCESS_TOKEN:  'looma_token',
  REFRESH_TOKEN: 'looma_refresh_token',
  EXPIRES_AT:    'looma_token_expires_at',
  USER:          'looma_user',
} as const;

// ---- 后端原始响应类型 ----
interface LoomaAuthResponse {
  access_token?: string;
  refresh_token?: string;
  token_type?: string;
  expires_in?: number;
  user?: Record<string, Object>;
  error?: string;
  message?: string;
}

interface LoomaErrorResponse {
  error: string;
  message: string;
}

// ---- 后端 Job 类型 ----
export interface JobItem {
  id: string;
  title: string;
  company: string;
  location: string;
  salary?: string;
  tags?: string[];
  description?: string;
  requirements?: string[];
  posted_at?: string;
  match_score?: number;
}

export interface JobListResponse {
  jobs: JobItem[];
  total: number;
}

// ---- 后端 User 类型 ----
export interface LoomaUser {
  id: string;
  email?: string;
  name?: string;
  avatar?: string;
  tier: string;
  provider: string;
  open_id?: string;
  union_id?: string;
  created_at?: string;
  updated_at?: string;
}

/**
 * Looma API 客户端
 */
export class ApiClient {
  private network: INetworkAdapter;
  private storage: IStorageAdapter;
  private refreshPromise: Promise<void> | null = null;

  constructor(network: INetworkAdapter, storage: IStorageAdapter) {
    this.network = network;
    this.storage = storage;
  }

  // ==================== 初始化 ====================

  /**
   * 初始化：从存储恢复 Token 并注入到网络层
   */
  async init(): Promise<void> {
    try {
      const token = await this.storage.get<string>(KEYS.ACCESS_TOKEN);
      if (token) {
        this.network.setAuthToken(token);
      }
    } catch (e) {
      // 首次使用，无 token 正常
    }
  }

  // ==================== Token 管理 ====================

  private async saveToken(accessToken: string, refreshToken: string, expiresIn: number): Promise<void> {
    const expiresAt = Date.now() + expiresIn * 1000;
    await this.storage.set(KEYS.ACCESS_TOKEN, accessToken);
    await this.storage.set(KEYS.REFRESH_TOKEN, refreshToken);
    await this.storage.set(KEYS.EXPIRES_AT, String(expiresAt));
    this.network.setAuthToken(accessToken);
  }

  private async clearToken(): Promise<void> {
    await this.storage.remove(KEYS.ACCESS_TOKEN);
    await this.storage.remove(KEYS.REFRESH_TOKEN);
    await this.storage.remove(KEYS.EXPIRES_AT);
    await this.storage.remove(KEYS.USER);
    this.network.clearAuthToken();
  }

  private async getAccessToken(): Promise<string | null> {
    try {
      return await this.storage.get<string>(KEYS.ACCESS_TOKEN);
    } catch {
      return null;
    }
  }

  /**
   * 刷新 Token（防并发）
   */
  private async doRefreshToken(): Promise<void> {
    // 如果已有刷新进行中，等待它完成
    if (this.refreshPromise) {
      await this.refreshPromise;
      return;
    }

    this.refreshPromise = this._refreshToken();
    try {
      await this.refreshPromise;
    } finally {
      this.refreshPromise = null;
    }
  }

  private async _refreshToken(): Promise<void> {
    const refreshToken = await this.storage.get<string>(KEYS.REFRESH_TOKEN);
    if (!refreshToken) {
      await this.clearToken();
      throw new ApiClientError(
        { code: ERROR_CODES.TOKEN_EXPIRED, message: 'No refresh token available' },
        401
      );
    }

    const response = await this.network.post<LoomaAuthResponse>(endpoints.AUTH.REFRESH, {
      'refresh_token': refreshToken
    } as Record<string, Object>);

    if (response.success && response.data && response.data.access_token) {
      const data = response.data;
      await this.saveToken(
        data.access_token!,
        data.refresh_token || refreshToken,
        data.expires_in || 3600
      );
    } else {
      await this.clearToken();
      throw new ApiClientError(
        { code: ERROR_CODES.INVALID_TOKEN, message: 'Token refresh failed' },
        401
      );
    }
  }

  // ==================== 底层请求 ====================

  /**
   * 发起 API 请求（自动 Token 注入 + 401 刷新重试）
   */
  private async apiRequest<T>(
    method: string,
    url: string,
    body?: Object,
    params?: Record<string, Object>
  ): Promise<T> {
    // 构建请求选项
    const options: Record<string, Object> = {
      'method': method,
    };
    if (body) {
      options['body'] = body;
    }
    if (params) {
      options['params'] = params;
    }

    let response = await this.network.request<T>(url, options as Record<string, Object>);

    // 401 自动刷新重试
    if (!response.success && response.error && response.error.code === ERROR_CODES.UNAUTHORIZED) {
      try {
        await this.doRefreshToken();
        // 刷新成功后重试
        response = await this.network.request<T>(url, options as Record<string, Object>);
      } catch (refreshErr) {
        throw refreshErr;
      }
    }

    if (!response.success) {
      throw new ApiClientError(
        response.error || { code: ERROR_CODES.INTERNAL_ERROR, message: 'Unknown error' },
        500
      );
    }

    // 后端返回的原始数据在 response.data 中
    const rawData = response.data as Record<string, Object> | undefined;

    // 检查后端 error 字段
    if (rawData && rawData['error']) {
      throw new ApiClientError(
        {
          code: rawData['error'] as string,
          message: rawData['message'] as string || 'Unknown backend error'
        },
        400
      );
    }

    return rawData as T;
  }

  // ==================== 认证 API ====================

  /**
   * 邮箱注册
   */
  async register(email: string, password: string, name?: string): Promise<{ user: LoomaUser }> {
    const body: Record<string, Object> = {
      'email': email,
      'password': password
    };
    if (name) {
      body['name'] = name;
    }

    const data = await this.apiRequest<LoomaAuthResponse>('POST', endpoints.AUTH.REGISTER, body);

    if (data.access_token) {
      await this.saveToken(data.access_token, data.refresh_token || '', data.expires_in || 86400);
    }
    if (data.user) {
      await this.storage.set(KEYS.USER, JSON.stringify(data.user) as string);
    }

    return { user: data.user as LoomaUser };
  }

  /**
   * 邮箱登录
   */
  async login(email: string, password: string): Promise<{ user: LoomaUser; token: string }> {
    const body: Record<string, Object> = {
      'email': email,
      'password': password
    };

    const data = await this.apiRequest<LoomaAuthResponse>('POST', endpoints.AUTH.LOGIN, body);

    if (!data.access_token) {
      throw new ApiClientError(
        { code: ERROR_CODES.UNAUTHORIZED, message: 'Login failed: no token returned' },
        401
      );
    }

    await this.saveToken(data.access_token, data.refresh_token || '', data.expires_in || 86400);
    if (data.user) {
      await this.storage.set(KEYS.USER, JSON.stringify(data.user) as string);
    }

    return {
      user: data.user as LoomaUser,
      token: data.access_token
    };
  }

  /**
   * 华为账号桥接登录
   */
  async loginWithHuawei(credential: string): Promise<{ user: LoomaUser; token: string }> {
    const body: Record<string, Object> = {
      'authorizationCode': credential
    };

    const data = await this.apiRequest<LoomaAuthResponse>('POST', endpoints.AUTH.HUAWEI, body);

    if (!data.access_token) {
      throw new ApiClientError(
        { code: ERROR_CODES.UNAUTHORIZED, message: 'Huawei login failed' },
        401
      );
    }

    await this.saveToken(data.access_token, data.refresh_token || '', data.expires_in || 86400);
    if (data.user) {
      await this.storage.set(KEYS.USER, JSON.stringify(data.user) as string);
    }

    return {
      user: data.user as LoomaUser,
      token: data.access_token
    };
  }

  /**
   * 获取当前用户信息
   */
  async getProfile(): Promise<LoomaUser> {
    const data = await this.apiRequest<Record<string, Object>>('GET', endpoints.AUTH.PROFILE);
    return (data['user'] || data) as LoomaUser;
  }

  /**
   * 登出
   */
  async logout(): Promise<void> {
    await this.clearToken();
  }

  /**
   * 是否已登录
   */
  async isLoggedIn(): Promise<boolean> {
    const token = await this.getAccessToken();
    return token !== null && token.length > 0;
  }

  // ==================== 岗位 API ====================

  /**
   * 获取岗位列表
   */
  async getJobs(page: number = 1, size: number = 20): Promise<JobListResponse> {
    const params: Record<string, Object> = {
      'page': page,
      'size': size
    };
    const data = await this.apiRequest<JobListResponse>('GET', endpoints.JOBS.LIST, undefined, params);
    return data;
  }

  /**
   * 搜索岗位
   */
  async searchJobs(query: string, page: number = 1, size: number = 20): Promise<JobListResponse> {
    const params: Record<string, Object> = {
      'q': query,
      'page': page,
      'size': size
    };
    const data = await this.apiRequest<JobListResponse>('GET', endpoints.JOBS.SEARCH, undefined, params);
    return data;
  }

  /**
   * 获取岗位详情
   */
  async getJobDetail(jobId: string): Promise<JobItem> {
    const data = await this.apiRequest<JobItem>('GET', endpoints.JOBS.DETAIL + jobId);
    return data;
  }

  /**
   * 推荐岗位
   */
  async getRecommendedJobs(): Promise<JobListResponse> {
    const data = await this.apiRequest<JobListResponse>('GET', endpoints.JOBS.RECOMMEND);
    return data;
  }

  // ==================== 游戏 API ====================

  async startGame(): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.GAME.START);
  }

  async submitAnswer(gameId: string, answer: Object): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.GAME.ANSWER, {
      'game_id': gameId,
      'answer': answer
    } as Record<string, Object>);
  }

  // ==================== 征信 API（归一后：企业信用分析） ====================

  async analyzeCredit(text: string): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.CREDIT.ANALYZE, {
      'text': text
    } as Record<string, Object>);
  }

  async checkCompany(name: string): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.CREDIT.CHECK_COMPANY, {
      'company_name': name
    } as Record<string, Object>);
  }

  async checkCompanyDetail(name: string): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.CREDIT.CHECK_COMPANY_DETAIL, {
      'company_name': name
    } as Record<string, Object>);
  }

  // ==================== AI 问答 API ====================

  async askQuestion(question: string): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.ASK.QUERY, {
      'question': question
    } as Record<string, Object>);
  }

  // ==================== 报告 API ====================

  async getReports(page: number = 1, size: number = 10): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('GET', endpoints.REPORTS.LIST, undefined, {
      'page': page,
      'size': size
    } as Record<string, Object>);
  }

  // ==================== Job合伙人 — /v1/job-posts API ====================

  /** 合伙人 — 我发布的职位列表 */
  async getJobPosts(page: number = 1, size: number = 20): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('GET', endpoints.JOB_POSTS.LIST, undefined, {
      'page': page,
      'size': size
    } as Record<string, Object>);
  }

  /** 合伙人 — 发布新职位 */
  async createJobPost(data: Record<string, Object>): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('POST', endpoints.JOB_POSTS.LIST, data);
  }

  /** 合伙人 — 编辑职位 */
  async updateJobPost(jobId: string, data: Record<string, Object>): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('PUT', endpoints.JOB_POSTS.DETAIL + jobId, data);
  }

  /** 合伙人 — 删除/下线职位 */
  async deleteJobPost(jobId: string): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('DELETE', endpoints.JOB_POSTS.DETAIL + jobId);
  }

  /** 合伙人 — 查看某个职位的匹配候选人 */
  async getJobPostMatches(jobId: string, page: number = 1, size: number = 20): Promise<Record<string, Object>> {
    return this.apiRequest<Record<string, Object>>('GET', endpoints.JOB_POSTS.DETAIL + jobId + '/matches', undefined, {
      'page': page,
      'size': size
    } as Record<string, Object>);
  }
}
