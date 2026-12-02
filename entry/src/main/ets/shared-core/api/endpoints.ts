/**
 * API 端点定义 — 与 Looma 后端 Flask Blueprint 严格对齐
 * 后端 Blueprint 前缀:
 *   /v1/auth, /v1/jobs, /v1/job-posts, /v1/resume, /v1/game,
 *   /v1/credit, /v1/reports, /v1/ask, /v1/companies, /v1/favorites,
 *   /v1/appointments, /v1/service-records, /v1/feedback
 */

export const AUTH = {
  LOGIN:        '/v1/auth/login',
  REGISTER:     '/v1/auth/register',
  WECHAT:       '/v1/auth/wechat',
  HUAWEI:       '/v1/auth/huawei',
  BIND:         '/v1/auth/bind',
  PROFILE:      '/v1/auth/profile',
  REFRESH:      '/v1/auth/refresh',
  BRIDGE:       '/v1/auth/bridge',
} as const;

export const JOBS = {
  LIST:         '/v1/jobs',
  SEARCH:       '/v1/jobs/search',
  DETAIL:       '/v1/jobs/',        // + :job_id
  RECOMMEND:    '/v1/jobs/recommend',
  MATCH:        '/v1/jobs/match',
} as const;

export const RESUME = {
  UPLOAD:       '/v1/resume/upload',
  PARSE:        '/v1/resume/parse',
  ANALYSIS:     '/v1/resume/analysis',
  IMPROVE:      '/v1/resume/improve',  // POST {resume_text, focus} AI 润色/优化
  LIST:         '/v1/resume/list',
  DELETE:       '/v1/resume/',      // + :resume_id
} as const;

export const GAME = {
  START:        '/v1/game/start',
  ANSWER:       '/v1/game/answer',
  RESULT:       '/v1/game/result',
  HISTORY:      '/v1/game/history',
} as const;

export const CREDIT = {
  ANALYZE:              '/v1/credit/analyze',
  CHECK_COMPANY:        '/v1/credit/check-company',
  CHECK_COMPANY_DETAIL: '/v1/credit/check-company/detail',
} as const;

export const REPORTS = {
  GENERATE:     '/v1/reports/generate',
  STATUS:       '/v1/reports/status/',   // + :report_id
  DOWNLOAD:     '/v1/reports/download/',  // + :report_id
  LIST:         '/v1/reports/list',
} as const;

export const ASK = {
  QUERY:        '/v1/ask',
  // STREAM / HISTORY 后端未实现（looma 只有 POST /v1/ask，2026-11-14 实测 404），
  // 且全仓无调用方；留着会让契约看起来比实际更大。待后端支持 SSE / 历史后再加回。
} as const;

export const JOB_POSTS = {
  LIST:         '/v1/job-posts',
  DETAIL:       '/v1/job-posts/',       // + :id
  MATCHES:      '/v1/job-posts/',       // + :id + '/matches'
} as const;

// ===== 招聘会服务（jobfair-ui-alignment）端点 =====

/** 短信验证码登录（US1） */
export const SMS_AUTH = {
  SEND_CODE:    '/v1/auth/sms/send-code',
  LOGIN:        '/v1/auth/sms/login',
} as const;

/** 参会企业（US3） */
export const COMPANIES = {
  LIST:         '/v1/companies',
  JOBS:         '/v1/companies/',      // + :company_id + '/jobs'
} as const;

/** 收藏（US2/US3/US9） */
export const FAVORITES = {
  TOGGLE:       '/v1/favorites',       // POST 幂等切换
  LIST:         '/v1/favorites',       // GET fav_type 可选过滤
} as const;

/** 投递（US2，复用既有端点） */
export const APPLICATION = {
  SUBMIT:       '/v1/application',     // POST {resume_id, job_id}
} as const;

/** 在线简历（US4/US8） */
export const ONLINE_RESUME = {
  GET:          '/v1/resume/online',   // GET 读取
  SAVE:         '/v1/resume/online',   // PUT 全量保存
  SCORE:        '/v1/resume/score',    // POST source: online|attachment
} as const;

/** 参会预约（US7） */
export const APPOINTMENTS = {
  SESSIONS:     '/v1/appointments/sessions',
  BOOK:         '/v1/appointments',    // POST 报名
  MINE:         '/v1/appointments/mine',
} as const;

/** 服务记录（US9） */
export const SERVICE_RECORDS = {
  LIST:         '/v1/service-records', // GET type 过滤可选
} as const;

/** 意见反馈（US9） */
export const FEEDBACK = {
  SUBMIT:       '/v1/feedback',        // POST
} as const;
