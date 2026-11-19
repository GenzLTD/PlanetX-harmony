/**
 * T 空间画像（叙事化 MBTI）类型 — 对齐 tatha POST /v1/mbti 契约
 * 分析器诚实纪律：三态 ok/partial/insufficient；partial 不附花语职业；
 * insufficient 显式声明「未产出类型」，不填任何猜测值。
 */

/** 职业匹配（仅 status=ok 附带；partial/insufficient 为 null） */
export interface MbtiCareerMatch {
  suitable_careers: string[];
  work_style: string[];
  strengths: string[];
  growth_areas: string[];
}

/** POST /v1/mbti 响应（evaluate_text 全量） */
export interface MbtiAnalysis {
  status: string; // ok | partial | insufficient
  undetermined_axes: string[]; // 如 ['E/I', 'T/F']；insufficient 为全四轴
  insufficient_reason?: string; // text_too_short | no_keyword_signal | all_axes_tied
  mbti_type: string; // 完整四字母 / 含 X / 'XXXX'
  mbti_confidence: number;
  flower_personality: string; // ok 为花语名，其余为「待分析」
  flower_traits: string[];
  emotional_tone: string;
  communication_style: string;
  keywords: string[];
  mbti_indicators: Record<string, number>; // E/I/S/N/T/F/J/P → 0-100（同轴共分母）
  career_match?: MbtiCareerMatch; // 仅 ok 有值
}

/** GET /v1/narrative/engine/emergent-strategies 响应 */
export interface EmergentStrategiesResponse {
  strategies: string[]; // 如 ['mbti_rejector']
}
