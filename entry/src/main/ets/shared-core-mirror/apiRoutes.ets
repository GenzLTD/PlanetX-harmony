/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * API 路由常量（ArkTS 兼容）
 * 文件名: apiRoutes.ets
 */

// ──── /v1/auth ────

export const AUTH_REGISTER: string = '/v1/auth/register';
export const AUTH_LOGIN: string = '/v1/auth/login';
export const AUTH_WECHAT: string = '/v1/auth/wechat';
export const AUTH_GOOGLE: string = '/v1/auth/google';
export const AUTH_HUAWEI: string = '/v1/auth/huawei';
export const AUTH_BIND: string = '/v1/auth/bind';
export const AUTH_PROFILE: string = '/v1/auth/profile';
export const AUTH_REFRESH: string = '/v1/auth/refresh';
export const AUTH_BRIDGE: string = '/v1/auth/bridge';

// ──── /v1/quota ────

export const QUOTA: string = '/v1/quota';

// ──── /v1/game ────

export const GAME_PROFILE_SYNC: string = '/v1/game/profile-sync';
export const GAME_PROFILE: string = '/v1/game/profile';
export const GAME_MISSION_COMPLETE: string = '/v1/game/mission-complete';
export const GAME_MATCH: string = '/v1/game/match';
export const GAME_MATCH_ACK: string = '/v1/game/match/acknowledge';
export const GAME_MATCH_CONSENSUS: string = '/v1/game/match/consensus';
export const GAME_FLEET_CREATE: string = '/v1/game/fleet/create';
export const GAME_FLEET_JOIN: string = '/v1/game/fleet/join';
export const GAME_FLEET_MINE: string = '/v1/game/fleet/mine';
export const GAME_FLEET_LEAVE: string = '/v1/game/fleet/leave';
export const GAME_QUIZ_START: string = '/v1/game/start';
export const GAME_QUIZ_ANSWER: string = '/v1/game/answer';
export const GAME_QUIZ_RESULT: string = '/v1/game/result';
export const GAME_QUIZ_HISTORY: string = '/v1/game/history';

// ──── /v1/referral ────

export const REFERRAL_CREATE: string = '/v1/referral/create';
export const REFERRAL_USE: string = '/v1/referral/use';
export const REFERRAL_MY_CODES: string = '/v1/referral/my-codes';
export const REFERRAL_PROFILE_VIEW: string = '/v1/referral/profile-view';

// ──── /v1/enterprise ────

export const ENTERPRISE_CREATE: string = '/v1/enterprise/create';
export const ENTERPRISE_JOIN: string = '/v1/enterprise/join';
export const ENTERPRISE_PROFILE: string = '/v1/enterprise/profile';
export const ENTERPRISE_CANDIDATES: string = '/v1/enterprise/candidates';
export const ENTERPRISE_CANDIDATE: string = '/v1/enterprise/candidate';
export const ENTERPRISE_CANDIDATES_ADD: string = '/v1/enterprise/candidates/add';
export const ENTERPRISE_CANDIDATES_IMPORT_SHARE: string = '/v1/enterprise/candidates/import-share';
export const ENTERPRISE_CONTACT_SALES: string = '/v1/enterprise/contact-sales';

// ──── /v1/job-posts ────

export const JOB_POSTS: string = '/v1/job-posts';
export const JOB_POST: string = '/v1/job-posts';

// ──── /v1/ask ────

export const ASK: string = '/v1/ask';

// ──── /v1/feedback ────

export const FEEDBACK_RATE: string = '/v1/feedback/rate';
export const FEEDBACK_LAST_QUERY: string = '/v1/feedback/last-query';
export const FEEDBACK_MICRO: string = '/v1/feedback/micro';

// ──── /v1/jobs ────

export const JOBS_LIST: string = '/v1/jobs/list';
export const JOBS_MATCH: string = '/v1/jobs/match';
export const JOBS_UPLOAD: string = '/v1/jobs/upload';
export const JOBS_PARSE: string = '/v1/jobs/parse';
export const JOBS_ROOT: string = '/v1/jobs';
export const JOBS_SEARCH: string = '/v1/jobs/search';
export const JOBS_RECOMMEND: string = '/v1/jobs/recommend';
export const JOBS_DETAIL: string = '/v1/jobs';

// ──── /v1/resume ────

export const RESUME_PARSE: string = '/v1/resume/parse';
export const RESUME_UPLOAD: string = '/v1/resume/upload';
export const RESUME_IMPROVE: string = '/v1/resume/improve';
export const RESUME_LIST: string = '/v1/resume/list';
export const RESUME_ANALYSIS: string = '/v1/resume/analysis';
export const RESUME_DELETE: string = '/v1/resume';

// ──── /v1/reports ────

export const REPORTS_GENERATE: string = '/v1/reports/generate';
export const REPORTS_LIST: string = '/v1/reports/list';

// ──── /v1/match-reports ────

export const MATCH_REPORTS: string = '/v1/match-reports';

// ──── /v1/payment ────

export const PAYMENT_PLANS: string = '/v1/payment/plans';
export const PAYMENT_STATUS: string = '/v1/payment/status';
export const PAYMENT_UPGRADE: string = '/v1/payment/upgrade';
export const PAYMENT_PROVIDERS: string = '/v1/payment/providers';
export const PAYMENT_CHECKOUT: string = '/v1/payment/checkout';
export const PAYMENT_WECHAT_ORDER: string = '/v1/payment/wechat/order';
export const PAYMENT_WECHAT_NOTIFY: string = '/v1/payment/wechat/notify';
export const HUAWEI_IAP_NOTIFY: string = '/v1/payment/huawei/notify';
export const HUAWEI_IAP_VERIFY: string = '/v1/payment/huawei/verify';

// ──── /v1/credit ────

export const CREDIT_ANALYZE: string = '/v1/credit/analyze';
export const CREDIT_CHECK_COMPANY: string = '/v1/credit/check-company';
export const CREDIT_CHECK_COMPANY_DETAIL: string = '/v1/credit/check-company/detail';

// ──── /v1/poetry ────

export const POETRY_SEARCH: string = '/v1/poetry/search';
export const POETRY_BROWSE: string = '/v1/poetry/browse';
export const POETRY_RANDOM: string = '/v1/poetry/random';
export const POETRY_STATS: string = '/v1/poetry/stats';
export const POETRY_AUTHORS: string = '/v1/poetry/authors';
export const POETRY_CHALLENGE_CURRENT: string = '/v1/poetry/challenge/current';
export const POETRY_CHALLENGE_ENTRIES: string = '/v1/poetry/challenge/entries';

// ──── /health ────

export const HEALTH: string = '/health';

// ──── /v1/narrative ────

export const NARRATIVE_START: string = '/v1/narrative/start';
export const NARRATIVE_EVENT: string = '/v1/narrative/event';
export const NARRATIVE_END: string = '/v1/narrative/end';
export const NARRATIVE_FEEDBACK: string = '/v1/narrative/feedback';
export const NARRATIVE_STATS: string = '/v1/narrative/stats';
export const ACT1_INIT: string = '/v1/narrative/engine/act1/init';
export const ACT1_STATE: string = '/v1/narrative/engine/act1/state';
export const ACT1_ADVANCE: string = '/v1/narrative/engine/act1/advance';
export const ACT1_CHOICE: string = '/v1/narrative/engine/act1/choice';
export const ACT1_RESET: string = '/v1/narrative/engine/act1/reset';
export const ACT1_CONTENT: string = '/v1/narrative/engine/act1/content';

// ──── /v1/analytics ────

export const ANALYTICS_EVENTS: string = '/v1/analytics/events';
export const ANALYTICS_FUNNEL: string = '/v1/analytics/funnel';

// ──── /v1/timeline ────

export const TIMELINE: string = '/v1/timeline';
export const TIMELINE_EVENTS: string = '/v1/timeline/events';
export const TIMELINE_GROWTH: string = '/v1/timeline/growth';
export const TIMELINE_BACKFILL: string = '/v1/timeline/bridge/backfill';
export const TIMELINE_EXPORT: string = '/v1/timeline/export';
export const TIMELINE_DELETE_ME: string = '/v1/timeline/me';

// ──── /v1/push ────

export const HUAWEI_PUSH_REGISTER: string = '/v1/push/huawei/register';
export const HUAWEI_PUSH_UNREGISTER: string = '/v1/push/huawei/unregister';
export const HUAWEI_PUSH_SEND: string = '/v1/push/huawei/send';
export const HUAWEI_PUSH_BATCH: string = '/v1/push/huawei/batch';

// ──── /v1/card ────

export const HUAWEI_CARD: string = '/v1/card';
export const HUAWEI_CARD_BATCH: string = '/v1/card/batch';

// ──── /v1/trust ────

export const TRUST_ATTESTATIONS: string = '/v1/trust/attestations';
export const TRUST_REFRESH: string = '/v1/trust/refresh';
export const TRUST_SHARE_CODE: string = '/v1/trust/share-code';
export const TRUST_SHARE_CODES: string = '/v1/trust/share-codes';
export const TRUST_AUDIT_LOG: string = '/v1/trust/audit-log';
export const TRUST_VERIFY: string = '/v1/trust/verify';
export const TRUST_PUBLIC_KEY: string = '/v1/trust/.well-known/public-key';

// ──── /v1/compliance ────

export const COMPLIANCE_CONSENT_GRANT: string = '/v1/compliance/consent/grant';
export const COMPLIANCE_CONSENT_REVOKE: string = '/v1/compliance/consent/revoke';
export const COMPLIANCE_CONSENT_STATUS: string = '/v1/compliance/consent/status';
export const COMPLIANCE_CONSENT_REQUIRED: string = '/v1/compliance/consent/required';

// ──── /v1/admin ────

export const ADMIN_STATS: string = '/v1/admin/stats';
export const ADMIN_FUNNEL: string = '/v1/admin/funnel';
export const ADMIN_NARRATIVE: string = '/v1/admin/narrative';
export const ADMIN_HEALTH: string = '/v1/admin/health';

