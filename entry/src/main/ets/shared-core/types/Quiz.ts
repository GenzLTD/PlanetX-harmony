/**
 * 人格测试相关类型定义
 */

// 问题类型
export type QuestionType = 'single' | 'multiple' | 'scale' | 'text';

// 测试问题
export interface QuizQuestion {
  id: string;
  text: string;
  type: QuestionType;
  options?: QuizOption[];
  required: boolean;
  order: number;
}

// 选项
export interface QuizOption {
  id: string;
  text: string;
  value: number;
  label?: string;
}

// 用户答案
export interface QuizAnswer {
  questionId: string;
  optionIds?: string[];
  textValue?: string;
  scaleValue?: number;
}

// 测试结果
export interface QuizResult {
  id: string;
  userId: string;
  profileType: string;
  scores: Record<string, number>;
  insights: string[];
  recommendations: string[];
  completedAt: string;
}

// 测试会话
export interface QuizSession {
  id: string;
  quizId: string;
  userId: string;
  answers: QuizAnswer[];
  currentQuestionIndex: number;
  startedAt: string;
  completedAt?: string;
}
