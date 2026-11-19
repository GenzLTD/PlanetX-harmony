/**
 * 六域叙事（Act 1）类型 — 对齐 looma /v1/narrative 契约
 */

export interface NarrativeDomainInfo {
  name: string;
  icon: string;
  color: string;
  emotion_arc: string;
}

export interface NarrativeStartResponse {
  session_id: string;
  domain: string;
}

export interface Act1ChoiceOption {
  index: number;
  label: string;
}

export interface Act1SessionState {
  session_id: string;
  user_id: string;
  domain: string;
  domain_info?: NarrativeDomainInfo;
  step: number;
  step_label: string;
  step_desc: string;
  chosen_option?: number;
  cross_chosen?: number;
  has_cross_domain: boolean;
  completed: boolean;
  remaining_steps: number;
}

export interface Act1StepResponse {
  step: number;
  label: string;
  desc?: string;
  domain?: string;
  narrative?: string;
  navigator_line?: string;
  navigator_confidence?: number;
  choices?: Act1ChoiceOption[];
  choice_index?: number;
  has_cross_domain?: boolean;
  completed?: boolean;
  imprint_name?: string;
  consequence?: string;
  cross_domain_offer?: boolean;
  error?: string;
}

export interface Act1ChoiceResponse {
  step: number;
  chosen_option?: number;
  imprint_name?: string;
  imprint_axis?: string;
  imprint_points?: number;
  consequence?: string;
  narrative?: string;
  is_cross_choice?: boolean;
  error?: string;
}

export interface NarrativeEndResponse {
  ok: boolean;
  session_id: string;
  status: string;
}

export interface NarrativeEventResponse {
  ok: boolean;
  session_id: string;
  event_type: string;
}
