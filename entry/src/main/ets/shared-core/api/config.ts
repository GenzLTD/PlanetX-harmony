/**
 * API 客户端配置
 * 后端: Looma（与 Mac ServBay api.servbay.host → :5200 同一进程）
 * 鸿蒙真机/模拟器不能用 127.0.0.1 或 *.servbay.host（那是本机浏览器 DNS）。
 * 云端源：https://api.szbolent.com（腾讯云 CN 106）。
 * 本地验收源由仓库根 local-gateway.env 在编译期注入，默认应对准本机 looma :5200。
 * 终端机联调才把该地址改成 :3333。
 *
 * 联调开关不写在源码里。仓库根 local-gateway.env（不提交）或同名环境变量
 * 在 hvigor 编译时注入 BuildProfile；.ts 不能 import BuildProfile，
 * 相关常量在 ./gatewayProfile.ets（USE_LOCAL_GATEWAY / LOCAL_GATEWAY_ORIGIN）。
 * 设备上的实际地址仍可由设置页 Preferences 覆盖。
 */

export interface ApiClientConfig {
  baseUrl: string;
  timeout: number;
  defaultHeaders: Record<string, string>;
}

/**
 * 招聘会场景开关，必须与后端 JOBFAIR_ENABLED 一致。
 * 默认关闭：母舰不出现招聘会专区，星途 Tab 保持原来的岗位页。
 */
export const JOBFAIR_ENABLED = true;

/** 云端生产源（CN 106） */
export const CLOUD_BASE = 'https://api.szbolent.com';

const LOOMA_BASE = CLOUD_BASE;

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
