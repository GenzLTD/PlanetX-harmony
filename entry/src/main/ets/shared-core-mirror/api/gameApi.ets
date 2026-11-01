/**
 * ⚠️ 自动生成 — 请勿手动编辑！
 * 同步自 @looma/shared-core/src/
 * 生成时间: 2026-08-05 06:14:37
 * 生成脚本: scripts/sync-shared-core.mjs
 */

/**
 * GameApi — ArkTS 兼容
 * 源自 createApi.ts → createGameApi()
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { GameProfile, MissionCompleteResponse, FleetMatchResponse, MatchConsensusListResponse, FleetResponse, MyFleetResponse, QuizStartResponse, QuizAnswerResponse, QuizResultResponse, QuizHistoryResponse } from '../types/game';

export class GameApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Sync personality test result to backend */
  profileSync(payload: Record<string, Object>): Promise<ApiResponse<GameProfile>> {
    return this.client.post<GameProfile>(R.GAME_PROFILE_SYNC, payload);
  }

  /** Get current game profile (XP + level + personality) */
  profile(params: Record<string, Object>): Promise<ApiResponse<GameProfile>> {
    return this.client.get<GameProfile>(R.GAME_PROFILE, params);
  }

  /** Complete a mission and earn XP */
  missionComplete(payload: Record<string, Object>): Promise<ApiResponse<MissionCompleteResponse>> {
    return this.client.post<MissionCompleteResponse>(R.GAME_MISSION_COMPLETE, payload);
  }

  /** Fleet 1:1 personality match (PlanetX domain) */
  match(payload: Record<string, Object>): Promise<ApiResponse<FleetMatchResponse>> {
    return this.client.post<FleetMatchResponse>(R.GAME_MATCH, payload);
  }

  /** 双向共识确认（阶段二） */
  acknowledgeConsensus(payload: Record<string, Object>): Promise<ApiResponse<{ status: string; consensus_status?: string }>> {
    return this.client.post<{ status: string; consensus_status?: string }>(R.GAME_MATCH_ACK, payload);
  }

  /** 待办 / 已验证共识列表（阶段二） */
  listConsensus(params: Record<string, Object>): Promise<ApiResponse<MatchConsensusListResponse>> {
    return this.client.get<MatchConsensusListResponse>(R.GAME_MATCH_CONSENSUS, params);
  }

  /** Create a new fleet */
  createFleet(payload: Record<string, Object>): Promise<ApiResponse<FleetResponse>> {
    return this.client.post<FleetResponse>(R.GAME_FLEET_CREATE, payload);
  }

  /** Join an existing fleet */
  joinFleet(payload: Record<string, Object>): Promise<ApiResponse<{ message: string; fleet_id: string; fleet_name: string; captain_id: string; member_count: number }>> {
    return this.client.post<{ message: string; fleet_id: string; fleet_name: string; captain_id: string; member_count: number }>(R.GAME_FLEET_JOIN, payload);
  }

  /** Get current user's fleet */
  myFleet(params: Record<string, Object>): Promise<ApiResponse<MyFleetResponse>> {
    return this.client.get<MyFleetResponse>(R.GAME_FLEET_MINE, params);
  }

  /** Leave current fleet */
  leaveFleet(): Promise<ApiResponse<{ message: string }>> {
    return this.client.post<{ message: string }>(R.GAME_FLEET_LEAVE);
  }

  /** Start a new quiz session */
  quizStart(): Promise<ApiResponse<QuizStartResponse>> {
    return this.client.post<QuizStartResponse>(R.GAME_QUIZ_START);
  }

  /** Submit an answer for the current question */
  quizAnswer(payload: Record<string, Object>): Promise<ApiResponse<QuizAnswerResponse>> {
    return this.client.post<QuizAnswerResponse>(R.GAME_QUIZ_ANSWER, payload);
  }

  /** Get quiz result by session_id */
  quizResult(sessionId: string): Promise<ApiResponse<QuizResultResponse>> {
    const params: Record<string, Object> = { 'session_id': sessionId };
    return this.client.get<QuizResultResponse>(R.GAME_QUIZ_RESULT, params);
  }

  /** Get user's quiz history */
  quizHistory(params: Record<string, Object>): Promise<ApiResponse<QuizHistoryResponse>> {
    return this.client.get<QuizHistoryResponse>(R.GAME_QUIZ_HISTORY, params);
  }

}
