/**
 * 裂变码（invite_codes）类型 — 对齐 looma /v1/referral 契约
 * 「同一张裂变码」纪律：出口分享复用用户既有 referral 码，不每次新建。
 */

export interface ReferralCodeResponse {
  code: string;
  purpose: string;
  tier_grant: string;
}

export interface ReferralCodeItem {
  code: string;
  tier_grant: string;
  used_by?: string;
  used_at?: string;
  created_at: string;
  purpose: string;
}

export interface ReferralCodesResponse {
  codes: ReferralCodeItem[];
}

/**
 * 裂变网络看板（/v1/referral/graph）类型 — 对齐 looma GET /v1/referral/graph 契约
 * 口径纪律：度 = 核销链中间人数；只算已核销边；实测 BFS 非估算。
 */

export interface ReferralGraphNode {
  user_id: string;
  name: string;
  via_code?: string;
  via_inviter?: string;
  used_at?: string;
}

export interface ReferralGraphDegrees {
  one: ReferralGraphNode[];
  two: ReferralGraphNode[];
  three: ReferralGraphNode[];
}

export interface ReferralGraphFunnel {
  codes_created: number;
  codes_redeemed: number;
  codes_unredeemed: number;
  redemptions: number;
  redeem_rate: number;
}

export interface ReferralGraphHub {
  user_id: string;
  name: string;
  brought_count: number;
}

export interface ReferralGraphMeta {
  coverage: string;
  measured: boolean;
  max_depth: number;
}

export interface ReferralGraphResponse {
  root_user_id: string;
  upstream: ReferralGraphNode[];
  degrees: ReferralGraphDegrees;
  funnel: ReferralGraphFunnel;
  hub?: ReferralGraphHub;
  meta: ReferralGraphMeta;
}
