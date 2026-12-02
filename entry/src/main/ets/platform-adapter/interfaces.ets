/**
 * 平台适配器接口定义
 * 定义跨平台适配器的统一接口
 */

import type { ApiResponse, RequestOptions, AuthResponse, AuthUser, SmsSendCodeResult } from './platform-types';

/**
 * 网络适配器接口
 */
export interface INetworkAdapter {
  /**
   * 发起请求
   */
  request<T>(url: string, options?: RequestOptions): Promise<ApiResponse<T>>;

  /**
   * GET 请求
   */
  get<T>(url: string, params?: Record<string, Object>): Promise<ApiResponse<T>>;

  /**
   * POST 请求
   */
  post<T>(url: string, data?: Object): Promise<ApiResponse<T>>;

  /**
   * PUT 请求
   */
  put<T>(url: string, data?: Object): Promise<ApiResponse<T>>;

  /**
   * DELETE 请求
   */
  delete<T>(url: string): Promise<ApiResponse<T>>;

  /**
   * 文件上传
   */
  upload<T>(url: string, formData: Object): Promise<ApiResponse<T>>;

  /**
   * 设置认证 Token
   */
  setAuthToken(token: string): void;

  /**
   * 清除认证 Token
   */
  clearAuthToken(): void;
}

/**
 * 存储适配器接口
 */
export interface IStorageAdapter {
  /**
   * 获取数据
   */
  get<T>(key: string): Promise<T | null>;

  /**
   * 设置数据
   */
  set<T>(key: string, value: T): Promise<void>;

  /**
   * 删除数据
   */
  remove(key: string): Promise<void>;

  /**
   * 清空所有数据
   */
  clear(): Promise<void>;

  /**
   * 获取所有键
   */
  getAllKeys(): Promise<string[]>;

  /**
   * 检查键是否存在
   */
  has(key: string): Promise<boolean>;
}

/**
 * 认证适配器接口
 */
export interface IAuthAdapter {
  /**
   * 邮箱登录
   */
  loginWithEmail(email: string, password: string): Promise<AuthResponse>;

  /**
   * 邮箱注册
   */
  register(email: string, password: string, name?: string): Promise<AuthResponse>;

  /**
   * 华为账号登录
   */
  loginWithHuawei(authorizationCode: string, email?: string, password?: string): Promise<AuthResponse>;

  /**
   * 短信验证码登录/注册（招聘会 US1）
   * @param phone 手机号
   * @param code 验证码
   * @param region cn | hmt_overseas
   */
  loginWithSms(phone: string, code: string, region?: string): Promise<AuthResponse>;

  /**
   * 发送短信验证码（招聘会 US1）
   */
  sendSmsCode(phone: string, region?: string): Promise<SmsSendCodeResult>;

  /**
   * 登出
   */
  logout(): Promise<void>;

  /**
   * 获取当前用户
   */
  getCurrentUser(): Promise<AuthUser | null>;

  /**
   * 刷新 Token
   */
  refreshToken(): Promise<AuthResponse>;

  /**
   * 检查是否已登录
   */
  isAuthenticated(): Promise<boolean>;

  /**
   * 检查登录状态（便捷方法）
   */
  isLoggedIn(): Promise<boolean>;
}

/**
 * 设备适配器接口
 */
export interface IDeviceAdapter {
  /**
   * 获取设备信息
   */
  getDeviceInfo(): Promise<DeviceInfo>;

  /**
   * 获取网络状态
   */
  getNetworkStatus(): Promise<NetworkStatus>;

  /**
   * 获取屏幕信息
   */
  getScreenInfo(): Promise<ScreenInfo>;
}

/**
 * 设备信息
 */
export interface DeviceInfo {
  brand: string;
  model: string;
  systemVersion: string;
  apiVersion: number;
  deviceId: string;
}

/**
 * 网络状态
 */
export interface NetworkStatus {
  connected: boolean;
  type: 'wifi' | 'cellular' | 'ethernet' | 'unknown' | 'none';
}

/**
 * 屏幕信息
 */
export interface ScreenInfo {
  width: number;
  height: number;
  density: number;
  scale: number;
}
