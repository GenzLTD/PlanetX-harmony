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
