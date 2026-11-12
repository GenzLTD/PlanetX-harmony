/**
 * 8 道星际人格测评题 — 测评页独用（中英双语数据集）
 *
 * 与 planetx-miniprogram/packages/shared-core/src/constants/quiz.ts 人工对齐，
 * 这次不合并三份题库（ADR 0001）。人格表在 personalityBank.ets。
 * 中英题库题数与 trait 分配严格一致，仅文案不同；按系统语言经 getQuizQuestions() 选择。
 */

import { Res } from '../common/Res';

export interface QuizOption {
  text: string;
  /** TraitKey: social | introvert | growth | wanderer | planner | action | thinker | creative | balance | leader | perfectionist | supporter */
  trait: string;
}

export interface QuizQuestion {
  /** 题目文本 */
  q: string;
  options: QuizOption[];
}

export const QUIZ_QUESTIONS: QuizQuestion[] = [
  {
    q: '周末的下午，你最想做什么？',
    options: [
      { text: '约朋友去新开的咖啡店打卡', trait: 'social' },
      { text: '一个人在家看剧/打游戏', trait: 'introvert' },
      { text: '去报名学一个新技能', trait: 'growth' },
      { text: '随便逛逛，走到哪算哪', trait: 'wanderer' },
    ],
  },
  {
    q: '面对一个全新的任务，你的第一反应是？',
    options: [
      { text: '先做个计划再开始', trait: 'planner' },
      { text: '直接上手，边做边调整', trait: 'action' },
      { text: '先问问做过的人的经验', trait: 'social' },
      { text: '先想清楚这个任务值不值得做', trait: 'thinker' },
    ],
  },
  {
    q: '工作中让你最不爽的是什么？',
    options: [
      { text: '重复无聊的任务', trait: 'creative' },
      { text: '不被理解/不被认可', trait: 'social' },
      { text: '没有成长空间', trait: 'growth' },
      { text: '996没自己的生活', trait: 'balance' },
    ],
  },
  {
    q: '如果加入一个团队项目，你希望扮演什么角色？',
    options: [
      { text: '出主意的那个人', trait: 'creative' },
      { text: '把大家组织起来的人', trait: 'leader' },
      { text: '把细节做完美的人', trait: 'perfectionist' },
      { text: '谁需要帮忙就去帮谁', trait: 'supporter' },
    ],
  },
  {
    q: '朋友心情不好找你倾诉，你通常会？',
    options: [
      { text: '认真听完，给具体建议', trait: 'thinker' },
      { text: '一起吐槽，情绪共鸣最重要', trait: 'social' },
      { text: '拉TA出去散心转换心情', trait: 'action' },
      { text: '分享一首诗或一首歌', trait: 'creative' },
    ],
  },
  {
    q: '看到朋友圈都在刷某个热点，你会？',
    options: [
      { text: '马上加入讨论', trait: 'social' },
      { text: '先自己查资料搞清楚再发言', trait: 'thinker' },
      { text: '有点烦，划过去不看', trait: 'introvert' },
      { text: '做成一个梗图发出去', trait: 'creative' },
    ],
  },
  {
    q: '最近一次让你感到"我太牛了"是因为？',
    options: [
      { text: '解决了一个棘手的技术问题', trait: 'thinker' },
      { text: '帮一个朋友度过了难关', trait: 'supporter' },
      { text: '完成了一件拖延很久的事', trait: 'action' },
      { text: '创造了一个让自己满意的作品', trait: 'creative' },
    ],
  },
  {
    q: '你对"内卷"的态度是？',
    options: [
      { text: '不卷不行，但想卷得聪明一点', trait: 'planner' },
      { text: '找到自己的节奏，不跟别人比', trait: 'balance' },
      { text: '换条赛道，不挤同一个独木桥', trait: 'creative' },
      { text: '找到志同道合的人一起对抗', trait: 'social' },
    ],
  },
];

/** 英文题库 — 题数、题序、trait 分配与中文版严格一致 */
const QUIZ_QUESTIONS_EN: QuizQuestion[] = [
  {
    q: 'What would you most want to do on a weekend afternoon?',
    options: [
      { text: 'Check out a new coffee shop with friends', trait: 'social' },
      { text: 'Binge shows or play games at home alone', trait: 'introvert' },
      { text: 'Sign up to learn a new skill', trait: 'growth' },
      { text: 'Wander around with no plan', trait: 'wanderer' },
    ],
  },
  {
    q: 'When facing a brand-new task, your first instinct is to…',
    options: [
      { text: 'Make a plan before starting', trait: 'planner' },
      { text: 'Dive in and adjust as you go', trait: 'action' },
      { text: 'Ask someone with experience first', trait: 'social' },
      { text: 'Think about whether it is worth doing', trait: 'thinker' },
    ],
  },
  {
    q: 'What frustrates you most at work?',
    options: [
      { text: 'Repetitive, boring tasks', trait: 'creative' },
      { text: 'Not being understood or appreciated', trait: 'social' },
      { text: 'No room to grow', trait: 'growth' },
      { text: 'No life outside of work', trait: 'balance' },
    ],
  },
  {
    q: 'In a team project, which role would you want?',
    options: [
      { text: 'The idea person', trait: 'creative' },
      { text: 'The one who organizes everyone', trait: 'leader' },
      { text: 'The one who perfects the details', trait: 'perfectionist' },
      { text: 'The one who helps wherever needed', trait: 'supporter' },
    ],
  },
  {
    q: 'When a friend comes to you upset, you usually…',
    options: [
      { text: 'Listen carefully and offer practical advice', trait: 'thinker' },
      { text: 'Rant together — emotional resonance first', trait: 'social' },
      { text: 'Take them out to clear their head', trait: 'action' },
      { text: 'Share a poem or a song', trait: 'creative' },
    ],
  },
  {
    q: 'When everyone is buzzing about a trending topic, you…',
    options: [
      { text: 'Jump right into the discussion', trait: 'social' },
      { text: 'Research it yourself before weighing in', trait: 'thinker' },
      { text: 'Feel annoyed and scroll past', trait: 'introvert' },
      { text: 'Turn it into a meme', trait: 'creative' },
    ],
  },
  {
    q: 'The last time you felt "I am amazing" was when…',
    options: [
      { text: 'You cracked a tricky technical problem', trait: 'thinker' },
      { text: 'You helped a friend through a hard time', trait: 'supporter' },
      { text: 'You finally finished something you had been putting off', trait: 'action' },
      { text: 'You created something you were proud of', trait: 'creative' },
    ],
  },
  {
    q: 'How do you feel about hyper-competition?',
    options: [
      { text: 'You have to compete, but you want to do it smart', trait: 'planner' },
      { text: 'Find your own rhythm and stop comparing', trait: 'balance' },
      { text: 'Switch lanes instead of fighting on the same bridge', trait: 'creative' },
      { text: 'Find like-minded people to push back together', trait: 'social' },
    ],
  },
];

/** 当前语言题库（中文系统 → 中文题，英文系统 → 英文题） */
export function getQuizQuestions(): QuizQuestion[] {
  return Res.isZh() ? QUIZ_QUESTIONS : QUIZ_QUESTIONS_EN;
}
