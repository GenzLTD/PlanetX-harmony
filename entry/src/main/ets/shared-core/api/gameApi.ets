/**
 * GameApi — 从 shared-core-mirror 迁入
 */

import type { INetworkAdapter } from '../../platform-adapter/interfaces';
import type { ApiResponse } from '../../platform-adapter/platform-types';
import * as R from '../apiRoutes';
import type { GameProfile, MissionCompleteResponse, FleetMatchResponse, FleetResponse, MyFleetResponse, QuizStartResponse, QuizAnswerResponse, QuizResultResponse, QuizHistoryResponse, JoinFleetResponse, LeaveFleetResponse, MissionCompletePayload, CreateFleetPayload, JoinFleetPayload, AnswerQuizPayload } from '../types/game';

export class GameApi {
  private client: INetworkAdapter;

  constructor(client: INetworkAdapter) {
    this.client = client;
  }

  /** Sync personality test result to backend */
  profileSync(payload: Record<string, Object>): Promise<ApiResponse<GameProfile>> {
    return this.client.post<GameProfile>(R.GAME_PROFILE_SYNC, payload);
  }

  /** Get current game profile */
  getProfile(): Promise<ApiResponse<GameProfile>> {
    return this.client.get<GameProfile>(R.GAME_PROFILE);
  }

  /** Complete a mission */
  completeMission(missionId: string): Promise<ApiResponse<MissionCompleteResponse>> {
    const payload: MissionCompletePayload = { mission_id: missionId };
    return this.client.post<MissionCompleteResponse>(R.GAME_MISSION_COMPLETE, payload);
  }

  /** Match with other players */
  match(): Promise<ApiResponse<FleetMatchResponse>> {
    return this.client.get<FleetMatchResponse>(R.GAME_MATCH);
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

  /** Answer a quiz question */
  answerQuiz(sessionId: string, questionId: string, answer: string): Promise<ApiResponse<QuizAnswerResponse>> {
    const payload: AnswerQuizPayload = { session_id: sessionId, question_id: questionId, answer };
    return this.client.post<QuizAnswerResponse>(R.GAME_QUIZ_ANSWER, payload);
  }

  /** Get quiz result for a completed session */
  getQuizResult(sessionId: string): Promise<ApiResponse<QuizResultResponse>> {
    return this.client.get<QuizResultResponse>(`${R.GAME_QUIZ_RESULT}/${sessionId}`);
  }

  /** Get quiz history */
  getQuizHistory(): Promise<ApiResponse<QuizHistoryResponse>> {
    return this.client.get<QuizHistoryResponse>(R.GAME_QUIZ_HISTORY);
  }
}
