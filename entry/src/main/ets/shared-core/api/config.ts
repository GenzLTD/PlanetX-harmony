/**
 * API 客户端配置
 * 后端: Looma（与 Mac ServBay api.servbay.host → :5200 同一进程）
 * 鸿蒙真机/模拟器不能用 127.0.0.1 或 *.servbay.host（那是本机浏览器 DNS）。
 * 云端源：https://api.szbolent.com（腾讯云 CN 106）。
 * 本地联调源：栈主机网关 http://<栈主机en0>:3333（api-gateway，非 looma :5200 直连）。
 *
 * 联调开关纪律（与小程序 packages/miniprogram/utils/config.ts 的
 * USE_LOCAL_GATEWAY 同一套）：本机临时把 USE_LOCAL_GATEWAY 改 true，
 * 收工提交前改回 false —— 不要把局域网地址留在默认配置里。
 */

export interface ApiClientConfig {
  baseUrl: string;
  timeout: number;
  defaultHeaders: Record<string, string>;
}

/** 本地联调开关：true → 本地网关源；false → 云端生产源 */
export const USE_LOCAL_GATEWAY = false;

/**
 * 招聘会场景开关，必须与后端 JOBFAIR_ENABLED 一致。
 * 默认关闭：母舰不出现招聘会专区，星途 Tab 保持原来的岗位页。
 */
export const JOBFAIR_ENABLED = false;

/** 栈主机（ServBay Mac）网关入口，端口固定 3333；此值仅为兜底默认，
 *  实际联调地址可在设置页（SettingsPage → GatewayConfig）运行时修改，
 *  存 Preferences（local_gateway_origin），重启应用后生效——不再硬编码 IP */
export const LOCAL_GATEWAY_ORIGIN = 'http://192.168.3.96:3333';

/** 云端生产源（CN 106） */
export const CLOUD_BASE = 'https://api.szbolent.com';

const LOOMA_BASE = USE_LOCAL_GATEWAY ? LOCAL_GATEWAY_ORIGIN : CLOUD_BASE;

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
