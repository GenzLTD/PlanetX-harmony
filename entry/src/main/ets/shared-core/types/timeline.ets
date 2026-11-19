/**
 * 职业时间线类型 — 对齐 looma /v1/timeline 契约（contracts/timeline.v1.json）
 */

export interface TimelineEvent {
  id: string;
  user_id: string;
  event_kind: string;
  occurred_at: string;
  recorded_at: string;
  source_system: string;
  source_ref: string;
  title: string;
  summary: string;
  payload: Record<string, Object>;
  signal_quality: string;
  confidence: number;
  weight_role: string;
  visibility: string;
  status: string;
}

export interface TimelineListResponse {
  items: TimelineEvent[];
  next_cursor: string | null;
  count: number;
}

/** 身份域 Layer 0 快照 payload（identity_snapshot 事件的 payload 结构） */
export interface IdentitySnapshotPayload {
  manifesto: string;
  value_tags: string[];
  interest_tags: string[];
}
