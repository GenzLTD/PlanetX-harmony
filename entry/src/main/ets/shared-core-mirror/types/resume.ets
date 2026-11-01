/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * 类型定义 — ArkTS 兼容
 * 源文件: types/resume.ts
 */

export interface ResumeExperience {
  company: string;
  title: string;
  start_date?: string;
  end_date?: string;
  description?: string;
}

export interface ResumeEducation {
  school: string;
  degree: string;
  field?: string;
  start_date?: string;
  end_date?: string;
}

export interface ResumeProject {
  name: string;
  description?: string;
  url?: string;
}

export interface ParsedResume {
  name?: string;
  email?: string;
  phone?: string;
  summary?: string;
  skills?: string[];
  experiences?: ResumeExperience[];
  education?: ResumeEducation[];
  projects?: ResumeProject[];
  languages?: string[];
  certifications?: string[];
  raw?: Record<string, any>;
}

export interface Job {
  id: string;
  title: string;
  company: string;
  location?: string;
  salary_range?: string;
  description?: string;
  requirements?: string[];
  tags?: string[];
  posted_at?: string;
  url?: string;
}

export interface GapItem {
  skill: string;
  current_level: string;
  required_level: string;
  gap: string;
  suggestion: string;
  estimated_effort: string;
  priority: string | "low";
}

export interface JobMatchItem {
  job_id: string;
  title: string;
  company: string;
  location: string;
  salary_range: string;
  /** JD text used for scoring (persisted as jd_snapshot on save) */
  description?: string;
  jd_snapshot?: string;
  /** Multi-dimension scores (来自 Tatha 评分引擎 11 维度) */
  scores: JobMatchScore;
  /** 一句话匹配摘要 */
  reason: string;
  matched_skills?: string[];
  missing_skills?: string[];
  fit_bullets?: string[];
  gap_analysis?: GapItem[];
  improvement_plan?: string;
  /** Attached at report-save time from in-session credit check */
  credit_snapshot?: Record<string, unknown>;
}

export interface JobMatchRequest {
  resume_text: string;
}

export interface JobMatchResponse {
  matches: JobMatchItem[];
  total_evaluated: number;
}

export interface JobMatchScore {
  overall: number;
  background_match: number;
  skills_overlap: number;
  experience_relevance: number;
  seniority: number;
  language_requirement: number;
  company_score: number;
  salary_match: number;
  location_match: number;
  culture_workload_match: number;
  summary: string;
  keywords: string[];
  fit_bullets: string[];
  missing_skills?: string[];
  gap_analysis?: GapItem[];
  improvement_plan?: string;
}

export interface ParsedJob {
  id?: string;
  title: string;
  company: string;
  location?: string;
  salary_range?: string;
  description?: string;
  requirements?: string[];
  responsibilities?: string[];
  tags?: string[];
  seniority_level?: string;
  employment_type?: string;
  remote_policy?: string;
  source?: string;
  posted_at?: string;
  url?: string;
}

export interface JobUploadResult {
  parsed: ParsedJob  | null;
  markdown: string;
  filename: string;
  job_id: string  | null;
  error?: string;
}

export interface CreditAnalysis {
  entity_name?: string;
  report_type?: string;
  summary?: string;
}

export interface CheckCompanyRequest {
  company_name: string;
  location?: string;
  industry?: string;
}

export interface QccCompanyInfo {
  name: string;
  legal_person: string;
  registered_capital: string;
  established_date: string;
  credit_code: string;
  status: string;
  industry: string;
  address: string;
  business_scope: string;
}

export interface QccRiskData {
  level: string;           // 低风险 / 中风险 / 高风险
  summary: string;
  count: number;
  items: Array<Record<string, string>>;
}

export interface QccOperationData {
  summary: string;
}

export interface CreditExtended {
  source: string;
  company: QccCompanyInfo;
  risk: QccRiskData;
  operation: QccOperationData;
  executives: Array<Record<string, string>>;
  ipr: Array<Record<string, string>>;
  history: Array<Record<string, string>>;
  legal_cases: Array<Record<string, string>>;
}

export interface CheckCompanyResponse {
  extracted: CreditAnalysis;
  extended?: CreditExtended;
  source?: string;
  warning?: string;
}

export interface ResumeUploadResult {
  extracted: ParsedResume  | null;
  markdown: string;
  filename: string;
  resume_id: string  | null;
  error?: string;
}

export interface ResumeListItem {
  id: string;
  title: string;
  filename: string;
  file_size: number;
  uploaded_at: string;
  extracted: ParsedResume;
}

export interface ResumeListResponse {
  resumes: ResumeListItem[];
  total: number;
}

export interface ResumeAnalysisResult {
  overall_score: number;
  strengths: string[];
  weaknesses: string[];
  suggestions: string[];
  matched_roles: string[];
  summary: string;
}

export interface ResumeAnalysisResponse {
  resume_id: string;
  title: string;
  extracted: ParsedResume;
  analysis: ResumeAnalysisResult  | null;
}

