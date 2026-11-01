/**
 * 类型定义 — 从 shared-core-mirror 迁入
 * 源文件: types/game.ts
 */

export type TraitKey = string;
export type MissionId = string;

export interface QuizOption {
  label: string;
  value: string;
  trait: TraitKey;
  weight?: number;
}

export interface QuizQuestion {
  id: string;
  text: string;
  options: QuizOption[];
}

export interface Mission {
  id: MissionId;
  name: string;
  description: string;
  xp_reward: number;
  completed?: boolean;
  completed_at?: string;
}

export interface GameProfile {
  id: string;
  user_id: string;
  personality_type: string;
  personality_detail: string;
  xp: number;
  level: number;
  missions: Mission[];
}

export interface MissionCompleteResponse {
  mission_id: MissionId;
  xp_earned: number;
  total_xp: number;
  new_level: number;
}

export interface FleetMatchItem {
  id: string;
  name: string;
  personality_type: string;
  level: number;
  avatar?: string;
}

export interface FleetMatchResponse {
  matches: FleetMatchItem[];
}

export interface FleetMember {
  id: string;
  name: string;
  personality_type: string;
  level: number;
  avatar?: string;
  joined_at: string;
}

export interface FleetResponse {
  id: string;
  name: string;
  members: FleetMember[];
  created_at: string;
}

export interface MyFleetResponse {
  fleet: FleetResponse | null;
}

export interface QuizStartResponse {
  session_id: string;
  questions: QuizQuestion[];
}

export interface QuizAnswerResponse {
  correct: boolean;
  xp_earned: number;
  explanation?: string;
}

export interface QuizResultResponse {
  session_id: string;
  correct_count: number;
  total_count: number;
  xp_earned: number;
  total_xp: number;
  new_level: number;
}

export interface QuizHistoryItem {
  id: string;
  session_id: string;
  correct_count: number;
  total_count: number;
  xp_earned: number;
  completed_at: string;
}

export interface QuizHistoryResponse {
  history: QuizHistoryItem[];
}

// ──── API Payloads ────

export interface MissionCompletePayload {
  mission_id: string;
}

export interface CreateFleetPayload {
  name: string;
}

export interface JoinFleetPayload {
  fleet_id: string;
}

export interface AnswerQuizPayload {
  session_id: string;
  question_id: string;
  answer: string;
}

export interface JoinFleetResponse {
  fleet: FleetResponse;
}

export interface LeaveFleetResponse {
  left: boolean;
}
