/**
 * 类型定义 — 从 shared-core-mirror 迁入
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
}

export interface ResumeParseResponse {
  resume: ParsedResume;
}

export interface ResumeUploadResult {
  id: string;
  url: string;
}

export interface ResumeListItem {
  id: string;
  filename: string;
  uploaded_at: string;
  status: string;
  title?: string;
  file_size?: number;
  extracted?: ParsedResume;
}

export interface ResumeListResponse {
  resumes: ResumeListItem[];
}

export interface ResumeAnalysisResponse {
  score: number;
  strengths: string[];
  improvements: string[];
  summary: string;
}

export interface ResumeDeleteResponse {
  deleted: boolean;
}
