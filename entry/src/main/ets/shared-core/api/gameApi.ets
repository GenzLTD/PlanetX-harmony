/**
 * GameApi — 从 shared-core-mirror 迁入
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { GameProfile, ProfileSyncResponse, MissionCompleteResponse, FleetMatchResponse, FleetResponse, MyFleetResponse, QuizStartResponse, QuizAnswerResponse, QuizResultResponse, QuizHistoryResponse, JoinFleetResponse, LeaveFleetResponse, MatchAcknowledgeResponse, MatchConsensusResponse, MissionCompletePayload, CreateFleetPayload, JoinFleetPayload, AnswerQuizPayload } from '../types/game';

export class GameApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Sync personality test result to backend — 返回精简回执 {message, personality_type, identity, xp, level} */
  profileSync(payload: Record<string, Object>): Promise<ApiResponse<ProfileSyncResponse>> {
    return this.client.post<ProfileSyncResponse>(R.GAME_PROFILE_SYNC, payload);
  }

  /** Get current game profile */
  getProfile(): Promise<ApiResponse<GameProfile>> {
    return this.client.get<GameProfile>(R.GAME_PROFILE);
  }

  /** Complete a mission — 可选 xp_reward（后端默认 10；match 种子期约定 50） */
  completeMission(missionId: string, xpReward?: number): Promise<ApiResponse<MissionCompleteResponse>> {
    const payload: MissionCompletePayload = { mission_id: missionId, xp_reward: xpReward ?? 10 };
    return this.client.post<MissionCompleteResponse>(R.GAME_MISSION_COMPLETE, payload);
  }

  /** Match with other players — 后端为 POST /v1/game/match */
  match(): Promise<ApiResponse<FleetMatchResponse>> {
    return this.client.post<FleetMatchResponse>(R.GAME_MATCH);
  }

  /** 双向共识确认 — POST /v1/game/match/acknowledge { consensus_id, action: accept|reject } */
  matchAcknowledge(consensusId: string, action: string): Promise<ApiResponse<MatchAcknowledgeResponse>> {
    const payload: Record<string, Object> = { 'consensus_id': consensusId, 'action': action };
    return this.client.post<MatchAcknowledgeResponse>(R.GAME_MATCH_ACKNOWLEDGE, payload);
  }

  /** 列出待处理 / 已验证共识 — GET /v1/game/match/consensus */
  listMatchConsensus(): Promise<ApiResponse<MatchConsensusResponse>> {
    return this.client.get<MatchConsensusResponse>(R.GAME_MATCH_CONSENSUS);
  }

  /** Create a fleet */
  createFleet(name: string): Promise<ApiResponse<FleetResponse>> {
    const payload: CreateFleetPayload = { name };
    return this.client.post<FleetResponse>(R.GAME_FLEET_CREATE, payload);
  }

  /** Join an existing fleet */
  joinFleet(fleetId: string): Promise<ApiResponse<JoinFleetResponse>> {
    const payload: JoinFleetPayload = { fleet_id: fleetId };
    return this.client.post<JoinFleetResponse>(R.GAME_FLEET_JOIN, payload);
  }

  /** Get my fleet */
  getMyFleet(): Promise<ApiResponse<MyFleetResponse>> {
    return this.client.get<MyFleetResponse>(R.GAME_FLEET_MINE);
  }

  /** Leave current fleet */
  leaveFleet(): Promise<ApiResponse<LeaveFleetResponse>> {
    return this.client.post<LeaveFleetResponse>(R.GAME_FLEET_LEAVE);
  }

  /** Start a quiz session */
  startQuiz(): Promise<ApiResponse<QuizStartResponse>> {
    return this.client.post<QuizStartResponse>(R.GAME_QUIZ_START);
  }

  /** Answer a quiz question — 后端要求 { session_id, question_id, option_ids: [] } */
  answerQuiz(sessionId: string, questionId: string, optionIds: string[]): Promise<ApiResponse<QuizAnswerResponse>> {
    const payload: AnswerQuizPayload = { session_id: sessionId, question_id: questionId, option_ids: optionIds };
    return this.client.post<QuizAnswerResponse>(R.GAME_QUIZ_ANSWER, payload);
  }

  /** Get quiz result for a completed session — 后端为 GET /v1/game/result?session_id= */
  getQuizResult(sessionId: string): Promise<ApiResponse<QuizResultResponse>> {
    const params: Record<string, Object> = { 'session_id': sessionId };
    return this.client.get<QuizResultResponse>(R.GAME_QUIZ_RESULT, params);
  }

  /** Get quiz history */
  getQuizHistory(): Promise<ApiResponse<QuizHistoryResponse>> {
    return this.client.get<QuizHistoryResponse>(R.GAME_QUIZ_HISTORY);
  }
}
