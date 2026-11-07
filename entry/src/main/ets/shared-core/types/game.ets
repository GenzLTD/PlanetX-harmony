/**
 * 类型定义 — 从 shared-core-mirror 迁入
 * 源文件: types/game.ts
 */

export type TraitKey = string;
export type MissionId = string;

/** 后端 MOCK_QUIZ_QUESTIONS 的选项结构：{ id, text, value } */
export interface QuizOption {
  id: string;
  text: string;
  value: number;
}

/** 后端 /v1/game/start 返回的题目结构 */
export interface QuizQuestion {
  id: string;
  text: string;
  type: string;
  order: number;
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

/** 后端 GET /v1/game/profile 实际返回结构 */
export interface GameProfile {
  id: string | null;
  user_id: string;
  identity: string;
  personality_type: string;
  personality_detail: string;
  xp: number;
  level: number;
  xp_to_next: number;
  total_mission_xp: number;
  missions_completed: MissionId[];
  team_size: number;
  spread_count: number;
  fleet: Record<string, Object> | null;
  fleet_members: string[];
  updated_at: string | null;
}

/** POST /v1/game/profile-sync 实际返回结构（精简回执，非完整 profile） */
export interface ProfileSyncResponse {
  message: string;
  personality_type: string;
  identity: string;
  xp: number;
  level: number;
}

export interface MissionCompleteResponse {
  message: string;
  mission_id: MissionId;
  xp_earned: number;
  total_xp: number;
  level: number;
}

/** POST /v1/game/match 命中的候选玩家 */
export interface FleetMatchCandidate {
  user_id: string;
  name: string;
  personality_type: string;
  personality_emoji: string;
  match_score: number;
  reason: string;
}

/** POST /v1/game/match 的传播提示结构（spread_hint） */
export interface SpreadHint {
  show_share_cta: boolean;
  message: string | null;
  spread_count: number;
  spread_target: number;
  wide_scan_unlocked: boolean;
}

/** POST /v1/game/match 实际返回结构（1:1 匹配 + 共识状态） */
export interface FleetMatchResponse {
  matched: boolean;
  match: FleetMatchCandidate;
  self: Record<string, Object>;
  fleet_id: string | null;
  fleet_name: string | null;
  candidates_considered: number;
  match_mode: string;
  consensus_threshold: number;
  consensus_status: string;
  consensus_passed: boolean;
  can_complete_mission: boolean;
  pending_consensus_id: string | null;
  spread_hint: SpreadHint | null;
}

/** 后端 fleet 记录（fleet/create、fleet/join、fleet/mine 中 fleet 对象的公共结构） */
export interface FleetInfo {
  id: string;
  name: string;
  captain_id: string;
  description: string;
  invite_code: string;
  created_at?: string;
}

/** POST /v1/game/fleet/create 返回结构 */
export interface FleetResponse {
  id: string;
  name: string;
  captain_id: string;
  description: string;
  invite_code: string;
  member_count: number;
  team_size: number;
  created_at: string;
}

/** 舰队成员行（GET /v1/game/fleet/mine 的 members 元素） */
export interface FleetMember {
  id: string;
  fleet_id: string;
  user_id: string;
  joined_at: string;
  name: string | null;
  email: string | null;
}

/** GET /v1/game/fleet/mine 返回结构 */
export interface MyFleetResponse {
  fleet: FleetInfo | null;
  members?: FleetMember[];
  team_size: number;
  fleet_members: string[];
  member_count?: number;
  message?: string;
}

export interface QuizStartResponse {
  session_id: string;
  questions: QuizQuestion[];
  total: number;
}

export interface QuizAnswerResponse {
  correct: boolean;
  score: number;
  explanation: string;
  completed: boolean;
  next_question?: QuizQuestion;
}

export interface QuizResultResponse {
  session_id: string;
  total_score: number;
  total_questions: number;
  correct_count: number;
  result_type: string;
  insights: string[];
}

export interface QuizHistoryItem {
  id: string;
  total_score: number;
  total_questions: number;
  correct_count: number;
  result_type: string;
  status: string;
  created_at: string;
  completed_at: string | null;
}

export interface QuizHistoryResponse {
  sessions: QuizHistoryItem[];
  total: number;
}

// ──── API Payloads ────

export interface MissionCompletePayload {
  mission_id: string;
  xp_reward: number;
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
  option_ids: string[];
}

/** POST /v1/game/fleet/join 返回结构 */
export interface JoinFleetResponse {
  message: string;
  fleet: FleetInfo;
  fleet_id: string;
  fleet_name: string;
  captain_id: string;
  team_size: number;
  fleet_members: string[];
  member_count: number;
}

/** POST /v1/game/fleet/leave 返回结构 */
export interface LeaveFleetResponse {
  message: string;
}

/** POST /v1/game/match/acknowledge 返回结构 */
export interface MatchAcknowledgeResponse {
  consensus_id: string;
  status: string;
  consensus_status: string;
  match_score: number;
  initiator_id: string;
  candidate_id: string;
  verified_at: string | null;
}

/** GET /v1/game/match/consensus 列表元素 */
export interface MatchConsensusItem {
  id: string;
  candidate_name: string;
  match_score: number;
  status: string;
  is_incoming: boolean;
}

/** GET /v1/game/match/consensus 返回结构 */
export interface MatchConsensusResponse {
  pending: MatchConsensusItem[];
  verified: MatchConsensusItem[];
}
