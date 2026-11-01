/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * 类型定义 — ArkTS 兼容
 * 源文件: types/game.ts
 */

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
  identity?: string;
  personality_type: string;
  personality_detail: string;
  xp: number;
  level: number;
  missions_completed: number;
  total_mission_xp: number;
  updated_at: string;
}

export interface ProfileSyncRequest {
  personality_type?: string;
  personality_detail?: string;
  identity?: string;
}

export interface MissionCompleteRequest {
  mission_id: MissionId;
  xp_reward?: number;
}

export interface MissionCompleteResponse {
  message: string;
  mission_id: MissionId;
  xp_earned: number;
  total_xp: number;
  level: number;
}

export interface MatchSpreadHint {
  show_share_cta: boolean;
  message: string  | null;
  spread_count: number;
  spread_target: number;
}

export interface MatchConsensusItem {
  id: string;
  candidate_name: string;
  match_score: number;
  status: ConsensusStatus;
  is_incoming: boolean;
}

export interface MatchConsensusListResponse {
  pending: MatchConsensusItem[];
  verified: MatchConsensusItem[];
}

export interface FleetMatchCandidate {
  user_id: string;
  name: string;
  personality_type: string;
  personality_emoji: string;
  match_score: number;
  reason: string;
  /** complementary | random | candidate */
  match_mode?: string;
}

export interface FleetMatchResponse {
  matched: boolean;
  match: FleetMatchCandidate;
  self: {
    user_id: string;
    personality_type: string;
    personality_emoji: string;
  };
  fleet_id: string;
  fleet_name: string;
  candidates_considered: number;
  /** 阶段二：共识阈值（默认 85） */
  consensus_threshold?: number;
  consensus_status?: ConsensusStatus;
  consensus_passed?: boolean;
  can_complete_mission?: boolean;
  pending_consensus_id?: string  | null;
  spread_hint?: MatchSpreadHint;
}

export interface Fleet {
  id: string;
  name: string;
  captain_id: string;
  description?: string;
  member_count: number;
  created_at: string;
}

export interface FleetMember {
  user_id: string;
  name: string;
  role: string;
  joined_at: string;
}

export interface CreateFleetRequest {
  name: string;
  description?: string;
}

export interface JoinFleetRequest {
  fleet_id: string;
}

export interface FleetResponse {
  id: string;
  name: string;
  captain_id: string;
  description?: string;
  member_count: number;
  created_at: string;
}

export interface MyFleetResponse {
  fleet?: Fleet;
  members?: FleetMember[];
  member_count: number;
  message?: string;
}

export interface QuizGameOption {
  id: string;
  text: string;
  value: number;
}

export interface QuizGameQuestion {
  id: string;
  text: string;
  type: string;
  order: number;
  options: QuizGameOption[];
}

export interface QuizStartResponse {
  session_id: string;
  questions: QuizGameQuestion[];
  total: number;
}

export interface QuizAnswerRequest {
  session_id: string;
  question_id: string;
  option_ids: string[];
}

export interface QuizAnswerResponse {
  correct: boolean;
  score: number;
  explanation: string;
  completed: boolean;
  next_question?: QuizGameQuestion;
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
  completed_at: string  | null;
}

export interface QuizHistoryResponse {
  sessions: QuizHistoryItem[];
  total: number;
}

