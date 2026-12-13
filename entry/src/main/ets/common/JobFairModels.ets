/**
 * JobFairModels.ets — 招聘会服务共享数据模型（ArkTS interface）
 *
 * 覆盖 plan.md 数据模型：岗位/企业/收藏/在线简历/附件简历/评分/预约/
 * 服务记录/反馈；全部 Jf 前缀避免跨文件声明合并冲突。
 * 与后端契约（looma-zervi-dev jobfair 路由）对齐，页面负责响应→模型映射。
 */

/** 线上线下参会计数 */
export interface JfAttendanceCounts {
  online_offline: number;
  online_only: number;
}

/** 岗位条目（对标 705） */
export interface JfJobItem {
  id: string;
  title: string;
  salary: string;
  companyName: string;
  location: string;
  tags: string[];
  /** 岗位描述（≤4000 字，匹配时组装 JD 文本用） */
  description: string;
  /** 任职要求 */
  requirements: string[];
  /** online_offline | online_only | ''（未知） */
  attendance: string;
  boothNo: string;
  companyId: string;
  favorite: boolean;
  applied: boolean;
}

/** 岗位列表响应（/v1/jobs/list、/v1/companies/{id}/jobs） */
export interface JfJobListResp {
  jobs: JfJobItem[];
  counts: JfAttendanceCounts;
  total: number;
  page: number;
  size: number;
  has_more: boolean;
}

/** 企业条目（对标 704） */
export interface JfCompanyItem {
  id: string;
  name: string;
  boothNo: string;
  industry: string;
  city: string;
  /** online_offline | online_only */
  attendance: string;
  jobCount: number;
  favorite: boolean;
}

/** 企业列表响应（/v1/companies） */
export interface JfCompanyListResp {
  companies: JfCompanyItem[];
  counts: JfAttendanceCounts;
  total: number;
  page: number;
  size: number;
}

/** 在线简历 — 基本信息 */
export interface JfResumeBasics {
  name: string;
  phone: string;
  email: string;
  gender: string;
  birthYear: string;
  city: string;
  education: string;
}

/** 工作经历条目 */
export interface JfWorkExperience {
  company: string;
  role: string;
  startDate: string;
  endDate: string;
  content: string;
}

/** 项目经历条目 */
export interface JfProjectExperience {
  name: string;
  role: string;
  content: string;
}

/** 教育经历条目 */
export interface JfEducationEntry {
  school: string;
  degree: string;
  major: string;
  period: string;
}

/** 证书荣誉条目 */
export interface JfCertificateEntry {
  name: string;
  note: string;
}

/** 在线简历结构化文档 */
export interface JfOnlineResumeDoc {
  basics: JfResumeBasics;
  summary: string;
  workExperiences: JfWorkExperience[];
  projectExperiences: JfProjectExperience[];
  educations: JfEducationEntry[];
  certificates: JfCertificateEntry[];
}

/** 在线简历读取响应 */
export interface JfOnlineResumeResp {
  doc: JfOnlineResumeDoc;
  lastSavedAt: string;
}

/** 附件简历元数据（/v1/resume/list 条目） */
export interface JfAttachmentResume {
  id: string;
  fileName: string;
  fileType: string;
  fileSize: number;
  parseStatus: string;
  uploadedAt: string;
}

/** 评分维度 */
export interface JfScoreDimension {
  name: string;
  score: number;
  comment: string;
}

/** 评分结果（/v1/resume/score） */
export interface JfScoreResult {
  score: number;
  dimensions: JfScoreDimension[];
  suggestions: string[];
}

/** 预约场次（/v1/appointments/sessions 条目） */
export interface JfAppointmentSession {
  id: string;
  venue: string;
  date: string;
  timeSlot: string;
  capacity: number;
  remaining: number;
  deadline: string;
  /** open | closed */
  status: string;
}

/** 我的预约记录（/v1/appointments/mine） */
export interface JfAppointmentRecord {
  id: string;
  role: string;
  sessionId: string;
  sessionLabel: string;
  submittedAt: string;
}

/** 收藏记录（/v1/favorites 条目） */
export interface JfFavoriteRecord {
  favType: string;
  targetId: string;
  title: string;
  subtitle: string;
  createdAt: string;
}

/** 服务记录（/v1/service-records 条目） */
export interface JfServiceRecord {
  id: string;
  recordType: string;
  summary: string;
  createdAt: string;
}

/** 收藏切换响应（POST /v1/favorites） */
export interface JfFavoriteToggleResp {
  favorited: boolean;
}

/** 收藏切换请求体（POST /v1/favorites） */
export interface JfFavoriteToggleBody {
  fav_type: string;
  target_id: string;
}

/** 投递请求体（POST /v1/application，复用既有端点） */
export interface JfApplicationBody {
  resume_id: string;
  job_id: string;
}

/** 投递响应（POST /v1/application） */
export interface JfApplicationResp {
  already_exists: boolean;
}
