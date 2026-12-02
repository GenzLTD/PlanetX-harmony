/**
 * 鸿蒙平台认证适配器
 * 对接 Looma 后端 JWT 认证 (Flask → /v1/auth/*)
 */
import type { AuthUser, AuthResponse, SmsSendCodeResult } from '../platform-types';
import type { IAuthAdapter, INetworkAdapter, IStorageAdapter } from '../interfaces';

// ---- 请求体类型 ----
interface LoginBody { email: string; password: string; }
interface RegisterBody { email: string; password: string; name?: string; }
interface HuaweiBody {
  authorizationCode: string;
  email?: string;
  password?: string;
}
interface SmsLoginBody { phone: string; code: string; region?: string; }
interface RefreshBody { refresh_token: string; }

// ---- 存储键 ----
interface AuthKeySet {
  USER: string;
  TOKEN: string;
  REFRESH_TOKEN: string;
  EXPIRES_AT: string;
}

const AUTH_KEYS: AuthKeySet = {
  USER: 'auth_user',
  TOKEN: 'looma_token',
  REFRESH_TOKEN: 'auth_refresh_token',
  EXPIRES_AT: 'auth_expires_at'
};

// ---- 后端原始响应 ----
interface LoomaAuthRaw {
  access_token: string;
  token_type: string;
  expires_in: number;
  refresh_token?: string;
  user: Record<string, Object>;
  error?: string;
  message?: string;
}

export class HarmonyAuthAdapter implements IAuthAdapter {
  private network: INetworkAdapter;
  private storage: IStorageAdapter;

  constructor(network: INetworkAdapter, storage: IStorageAdapter) {
    this.network = network;
    this.storage = storage;
  }

  // ============== 邮箱登录 ==============
  loginWithEmail(email: string, password: string): Promise<AuthResponse> {
    const body: LoginBody = { email: email, password: password };
    return this.doAuth('/v1/auth/login', body, 'Login failed');
  }

  // ============== 邮箱注册 ==============
  register(email: string, password: string, name?: string): Promise<AuthResponse> {
    const body: RegisterBody = { email: email, password: password };
    if (name) { body.name = name; }
    return this.doAuth('/v1/auth/register', body, 'Registration failed');
  }

  // ============== 华为登录 ==============
  loginWithHuawei(authorizationCode: string, email?: string, password?: string): Promise<AuthResponse> {
    const body: HuaweiBody = { authorizationCode: authorizationCode };
    const mailbox = (email || '').trim();
    if (mailbox.length > 0) {
      body.email = mailbox;
      body.password = password || '';
    }
    return this.doAuth('/v1/auth/huawei', body, 'Huawei login failed');
  }

  loginWithHuaweiAccount(credential: string): Promise<AuthResponse> {
    return this.loginWithHuawei(credential);
  }

  // ============== 短信验证码登录（招聘会 US1） ==============
  loginWithSms(phone: string, code: string, region?: string): Promise<AuthResponse> {
    const body: SmsLoginBody = { phone: phone, code: code, region: region || 'cn' };
    return this.doAuth('/v1/auth/sms/login', body, 'SMS login failed');
  }

  async sendSmsCode(phone: string, region?: string): Promise<SmsSendCodeResult> {
    interface LoomaSmsSendRaw {
      ok?: boolean;
      expires_in?: number;
      interval?: number;
      dev_code?: string;
    }

    const body: SmsLoginBody = { phone: phone, code: '', region: region || 'cn' };
    const resp = await this.network.post<LoomaSmsSendRaw>('/v1/auth/sms/send-code', body);
    if (resp.success && resp.data) {
      const result: SmsSendCodeResult = { success: true, devCode: resp.data.dev_code || '' };
      return result;
    }
    const fail: SmsSendCodeResult = {
      success: false,
      error: resp.error?.message || 'send failed'
    };
    return fail;
  }

  // ============== Token 刷新 ==============
  async refreshToken(): Promise<AuthResponse> {
    const refreshToken: string | null = await this.storage.get<string>(AUTH_KEYS.REFRESH_TOKEN);
    if (!refreshToken) {
      const noTokenResp: AuthResponse = { success: false, error: 'No refresh token' };
      return noTokenResp;
    }
    const body: RefreshBody = { refresh_token: refreshToken };
    return this.doAuth('/v1/auth/refresh', body, 'Token refresh failed');
  }

  // ============== 用户状态 ==============
  async getCurrentUser(): Promise<AuthUser | null> {
    const token: string | null = await this.storage.get<string>(AUTH_KEYS.TOKEN);
    const expiresRaw: string | number | null = await this.storage.get<string | number>(AUTH_KEYS.EXPIRES_AT);
    const expiresNum: number = typeof expiresRaw === 'number' ? expiresRaw : (expiresRaw ? parseInt(expiresRaw) : 0);
    if (!token) { return null; }
    if (expiresNum > 0 && Date.now() >= expiresNum) { return null; }

    // 🔑 冷启动恢复：将存储的 token 注入网络适配器，确保后续 API 请求携带 Authorization 头
    this.network.setAuthToken(token);

    // 用户信息可能是 JSON 字符串，也可能是历史版本遗留的已解析对象，均需兼容
    const userVal: Record<string, Object> | string | null = await this.storage.get<Record<string, Object>>(AUTH_KEYS.USER);
    const refresh: string | null = await this.storage.get<string>(AUTH_KEYS.REFRESH_TOKEN);
    const result: AuthUser = {
      user: this.parseStoredUser(userVal),
      token: token,
      refreshToken: refresh || '',
      expiresAt: expiresNum
    };
    return result;
  }

  /**
   * 兼容解析存储中的用户信息：
   * - JSON 字符串 → 解析为对象（解析失败时返回空对象，绝不抛异常）
   * - 已是对象（历史数据） → 原样返回
   * - null/undefined → 空对象
   */
  private parseStoredUser(value: Record<string, Object> | string | null): Record<string, Object> {
    if (value === null || value === undefined) {
      return {} as Record<string, Object>;
    }
    if (typeof value === 'string') {
      try {
        return JSON.parse(value as string) as Record<string, Object>;
      } catch (e) {
        return {} as Record<string, Object>;
      }
    }
    return value;
  }

  async isAuthenticated(): Promise<boolean> {
    return this.isLoggedIn();
  }

  async isLoggedIn(): Promise<boolean> {
    const user: AuthUser | null = await this.getCurrentUser();
    return user !== null;
  }

  async logout(): Promise<void> {
    await this.storage.remove(AUTH_KEYS.USER);
    await this.storage.remove(AUTH_KEYS.TOKEN);
    await this.storage.remove(AUTH_KEYS.REFRESH_TOKEN);
    await this.storage.remove(AUTH_KEYS.EXPIRES_AT);
    this.network.clearAuthToken();
  }

  // ============== 内部通用认证流程 ==============
  private async doAuth(url: string, body: Object, fallbackMsg: string): Promise<AuthResponse> {
    const resp = await this.network.post<LoomaAuthRaw>(url, body);
    if (resp.success && resp.data) {
      const data: LoomaAuthRaw = resp.data;
      const authUser: AuthUser = this.mapAuthUser(data);
      await this.saveAuth(authUser);
      this.network.setAuthToken(authUser.token);
      const okResp: AuthResponse = { success: true, data: authUser };
      return okResp;
    }
    const errResp: AuthResponse = { success: false, error: resp.error?.message || fallbackMsg };
    return errResp;
  }

  private mapAuthUser(data: LoomaAuthRaw): AuthUser {
    const exp: number = Date.now() + (data.expires_in || 86400) * 1000;
    const result: AuthUser = {
      user: data.user as Record<string, Object>,
      token: data.access_token,
      refreshToken: data.refresh_token || '',
      expiresAt: exp
    };
    return result;
  }

  private async saveAuth(authUser: AuthUser): Promise<void> {
    await this.storage.set(AUTH_KEYS.USER, JSON.stringify(authUser.user) as string);
    await this.storage.set(AUTH_KEYS.TOKEN, authUser.token);
    await this.storage.set(AUTH_KEYS.REFRESH_TOKEN, authUser.refreshToken);
    await this.storage.set(AUTH_KEYS.EXPIRES_AT, String(authUser.expiresAt));
  }
}
