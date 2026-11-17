/**
 * API 客户端配置
 * 后端: Looma（与 Mac ServBay api.servbay.host → :5200 同一进程）
 * 鸿蒙真机/模拟器不能用 127.0.0.1 或 *.servbay.host（那是本机浏览器 DNS）。
 * 与小程序、iOS 相同，走 https://api.szbolent.com（腾讯云 CN 106）。
 * 本机联调可临时改成 http://<en0>:5200，不要把局域网地址留在这份默认配置里。
 */

export interface ApiClientConfig {
  baseUrl: string;
  timeout: number;
  defaultHeaders: Record<string, string>;
}

const LOOMA_BASE = 'https://api.szbolent.com';

export const DEFAULT_CONFIG: ApiClientConfig = {
  baseUrl: LOOMA_BASE,
  timeout: 90000, // 海外 AI 对话可能 >30s
  defaultHeaders: {
    'Content-Type': 'application/json',
    'Accept': 'application/json'
  }
};

// API 端点类型定义（保留兼容）
interface AuthEndpoints {
  login: string;
  register: string;
  logout: string;
  refresh: string;
  me: string;
}

interface UserEndpoints {
  profile: string;
  update: string;
  avatar: string;
}

export interface ApiEndpoints {
  auth: AuthEndpoints;
  users: UserEndpoints;
}

export const DEFAULT_ENDPOINTS: ApiEndpoints = {
  auth: {
    login: '/v1/auth/login',
    register: '/v1/auth/register',
    logout: '/v1/auth/logout',
    refresh: '/v1/auth/refresh',
    me: '/v1/auth/profile'
  },
  users: {
    profile: '/v1/users/profile',
    update: '/v1/users/update',
    avatar: '/v1/users/avatar'
  }
};

// 向后兼容别名
export const API_ENDPOINTS = DEFAULT_ENDPOINTS;
