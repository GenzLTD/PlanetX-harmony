/**
 * PlanetX 星际人格测试页 — 品牌层对齐版
 *
 * UI 层替换为 Figma 情绪板组件（PlanetHero / OptionItem / QuizProgressBar / PrimaryCTA）
 * 业务逻辑（特质计数 / Top2 人格计算 / 后端同步）不变
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { promptAction } from '@kit.ArkUI';
import { GameApi } from '../shared-core/api/gameApi';
import type { GameProfile } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';
import { PlanetHero } from '../components/PlanetHero';
import { OptionItem } from '../components/OptionItem';
import { QuizProgressBar } from '../components/QuizProgressBar';
import { PrimaryCTA } from '../components/PrimaryCTA';
import { AppTabBar } from '../components/AppTabBar';

// ──── PlanetX 题库（与 shared-core/src/constants/quiz.ts 一致）────

interface QuizOption {
  text: string;
  /** TraitKey: social | introvert | growth | wanderer | planner | action | thinker | creative | balance | leader | perfectionist | supporter */
  trait: string;
}

interface QuizQuestion {
  /** 题目文本 */
  q: string;
  options: QuizOption[];
}

interface PersonalityResult {
  name: string;
  emoji: string;
  tagline: string;
  desc: string;
  traits: string[];
}

// ──── 8 道测评题（单真源 · S0-3）────

const QUIZ_QUESTIONS: QuizQuestion[] = [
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

// ──── 人格映射表（与 shared-core/src/constants/personality.ts 一致）────

const getPersonality = (key: string): PersonalityResult | undefined => {
  if (key === 'creative_social') {
    return {
      name: '星云艺术家', emoji: '🎨',
      tagline: '创造力 + 感染力 = 你的超能力',
      desc: '你天生会讲故事。在团队里你是灵感的源头，你的想法总能点燃别人的热情。适合创意、内容、品牌向的工作。',
      traits: ['创造力爆表', '社交引力', '直觉驱动'],
    };
  }
  if (key === 'creative_thinker') {
    return {
      name: '黑洞程序员', emoji: '💻',
      tagline: '思维深度穿透事件视界',
      desc: '你对世界的理解超越表面。安静、深邃、逻辑严密。适合技术、研发、数据分析向的工作。',
      traits: ['深度思考', '逻辑严谨', '独立作战'],
    };
  }
  if (key === 'social_action') {
    return {
      name: '超新星领航员', emoji: '⭐',
      tagline: '你的能量可以点亮整个星系',
      desc: '你是人群中的太阳。行动力+社交力让你成为天然的Leader。适合管理、销售、创业向的工作。',
      traits: ['天然领袖', '行动力MAX', '感染力强'],
    };
  }
  if (key === 'social_supporter') {
    return {
      name: '双星星系守护者', emoji: '🌓',
      tagline: '你的存在就是别人的安全感',
      desc: '你是团队的粘合剂。善解人意、温暖可靠。适合HR、客服、教育、心理咨询向的工作。',
      traits: ['共情力强', '可靠后盾', '温暖磁场'],
    };
  }
  if (key === 'growth_balance') {
    return {
      name: '脉冲星修行者', emoji: '✨',
      tagline: '持续进化，但从不透支自己',
      desc: '你追求成长但不盲从。节奏感是你最强的武器。适合需要持续深耕的专业领域。',
      traits: ['长期主义', '自我节奏', '持续进化'],
    };
  }
  if (key === 'wanderer_balance') {
    return {
      name: '暗物质漫游者', emoji: '🌌',
      tagline: '你的自由就是你的引力',
      desc: '你不急着定义自己。在探索中你会找到属于自己的独特轨道。适合自由职业、跨界领域。',
      traits: ['自由灵魂', '跨界思维', '不被定义'],
    };
  }
  return undefined;
};

// 特质 fallback 映射
const getFallbackPersonality = (trait: string): PersonalityResult => {
  if (trait === 'creative' || trait === 'social') return getPersonality('creative_social')!;
  if (trait === 'thinker') return getPersonality('creative_thinker')!;
  if (trait === 'action') return getPersonality('social_action')!;
  if (trait === 'growth') return getPersonality('growth_balance')!;
  if (trait === 'wanderer') return getPersonality('wanderer_balance')!;
  return getPersonality('creative_social')!; // default
};

// ──── 特质计数 + 人格计算（与 shared-core/src/utils/quiz.ts computePersonality 一致）────

interface TraitCount {
  key: string;
  count: number;
}

/** 对 traitCounts 按计数降序排列，取 Top2 组合查找人格 */
function computePersonality(traitCounts: Map<string, number>): PersonalityResult {
  const entries: TraitCount[] = [];
  traitCounts.forEach((count: number, key: string) => {
    entries.push({ key, count });
  });
  // 冒泡排序（降序）
  for (let i = 0; i < entries.length; i++) {
    for (let j = i + 1; j < entries.length; j++) {
      if (entries[j].count > entries[i].count) {
        const tmp: TraitCount = entries[i];
        entries[i] = entries[j];
        entries[j] = tmp;
      }
    }
  }
  const topTwo: string[] = [];
  for (let i = 0; i < Math.min(2, entries.length); i++) {
    topTwo.push(entries[i].key);
  }
  const key: string = topTwo[0] + '_' + topTwo[1];
  const result: PersonalityResult | undefined = getPersonality(key);
  if (result !== undefined) {
    return result;
  }
  return getFallbackPersonality(topTwo[0]);
}

// ──── 页面状态 ────

@Entry
@Component
struct GamePage {
  // ── 适配器 / API ──
  private gameApi: GameApi | null = null;

  // ── 页面模式：hub（母舰中枢）| quiz（人格测评）| result（测评结果）──
  @State mode: string = 'hub';

  // ── Hub：游戏档案（人格 + XP + 舰队）──
  @State profile: GameProfile | null = null;
  @State profileLoading: boolean = true;

  // ── 测评状态 ──
  @State step: number = 0;
  @State total: number = QUIZ_QUESTIONS.length;
  @State currentQuestion: QuizQuestion = QUIZ_QUESTIONS[0];
  @State progress: boolean[] = new Array(QUIZ_QUESTIONS.length).fill(false);
  @State answered: boolean = false; // 当前题目是否已答（防止重复点击）
  @State quizFinished: boolean = false;

  // ── 特质追踪 ──
  private traitCounts: Map<string, number> = new Map();

  // ── 结果状态 ──
  @State resultName: string = '';
  @State resultEmoji: string = '';
  @State resultTagline: string = '';
  @State resultDesc: string = '';
  @State resultTraits: string[] = [];

  // ── 加载状态 ──
  @State loading: boolean = false;
  @State submitLoading: boolean = false;
  /** 当前题选中的选项下标，-1 表示未选 */
  @State selectedIndex: number = -1;
  @State selectedTrait: string = '';

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式
    }
    this.loadProfile();

    // 从匹配页引导跳转：直接进入人格测评
    const params = router.getParams() as Record<string, Object>;
    if (params && params['startQuiz'] === true) {
      this.mode = 'quiz';
    }
  }

  // ── Hub：加载游戏档案 ──

  private loadProfile(): void {
    if (this.gameApi === null) {
      this.profileLoading = false;
      return;
    }
    this.profileLoading = true;
    this.gameApi.getProfile().then((resp) => {
      if (resp.success && resp.data) {
        this.profile = resp.data;
      }
      this.profileLoading = false;
    }).catch(() => {
      this.profileLoading = false;
    });
  }

  private resetQuiz(): void {
    this.step = 0;
    this.total = QUIZ_QUESTIONS.length;
    this.currentQuestion = QUIZ_QUESTIONS[0];
    this.progress = new Array(QUIZ_QUESTIONS.length).fill(false);
    this.answered = false;
    this.quizFinished = false;
    this.traitCounts = new Map();
    this.selectedIndex = -1;
    this.selectedTrait = '';
    this.resultName = '';
    this.resultEmoji = '';
    this.resultTagline = '';
    this.resultDesc = '';
    this.resultTraits = [];
  }

  // ── 答题处理（先选后点「下一题」，对齐元服务稿） ──

  private selectOption(idx: number, trait: string): void {
    if (this.answered) {
      return;
    }
    this.selectedIndex = idx;
    this.selectedTrait = trait;
  }

  private confirmAnswer(): void {
    if (this.answered || this.selectedIndex < 0 || this.selectedTrait.length === 0) {
      return;
    }
    this.answered = true;

    const cur: number = this.traitCounts.get(this.selectedTrait) ?? 0;
    this.traitCounts.set(this.selectedTrait, cur + 1);

    const newProgress: boolean[] = [...this.progress];
    newProgress[this.step] = true;
    this.progress = newProgress;

    this.goNext();
  }

  private goNext(): void {
    const nextStep: number = this.step + 1;
    if (nextStep < QUIZ_QUESTIONS.length) {
      this.step = nextStep;
      this.currentQuestion = QUIZ_QUESTIONS[nextStep];
      this.answered = false;
      this.selectedIndex = -1;
      this.selectedTrait = '';
    } else {
      this.finishQuiz();
    }
  }

  private finishQuiz(): void {
    const personality: PersonalityResult = computePersonality(this.traitCounts);
    this.resultName = personality.name;
    this.resultEmoji = personality.emoji;
    this.resultTagline = personality.tagline;
    this.resultDesc = personality.desc;
    this.resultTraits = personality.traits;
    this.quizFinished = true;
    this.mode = 'result';

    // 同步到后端
    this.syncPersonality(personality);
  }

  // ── 后端同步 ──

  private syncPersonality(p: PersonalityResult): void {
    if (this.gameApi === null) {
      return;
    }
    const payload: Record<string, Object> = {
      'personality_type': p.name,
      'personality_detail': p.tagline + ' | ' + p.desc,
    };
    this.gameApi.profileSync(payload).then((resp) => {
      if (resp.success) {
        // 首次完成人格任务 +10 XP（409 already_completed 静默忽略）
        return this.gameApi!.completeMission('personality');
      }
      return null;
    }).then((missionResp) => {
      // 刷新 hub 档案（XP / 等级 / 人格）
      this.loadProfile();
      if (missionResp !== null && missionResp.success && missionResp.data) {
        promptAction.showToast({ message: `🎉 任务完成 +${missionResp.data.xp_earned} XP`, duration: 2000 });
      }
    }).catch(() => {
      this.loadProfile();
    });
  }

  // ── 返回母舰中枢 ──

  private goBack(): void {
    this.mode = 'hub';
    this.loadProfile();
  }

  // ── 分享文案（匹配小程序 getShareTextMini）──

  private getShareText(): string {
    return `🪐 我的星际人格是「${this.resultName}」！\n"${this.resultTagline}"\n\n👉 测测你的是什么星球身份？`;
  }

  private copyShareText(): void {
    promptAction.showToast({ message: '已复制分享文案', duration: 1500 });
  }

  // ── UI: 构建（浅色元服务风格） ──

  build() {
    Column() {
      if (this.mode === 'hub') {
        this.buildHub()
      } else if (this.quizFinished) {
        this.buildResult()
      } else {
        this.buildQuiz()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 母舰中枢：档案卡 + 功能入口 ──

  @Builder
  buildHub() {
    Column() {
      Scroll() {
        Column() {
          // 顶部标题
          Row() {
            Column() {
              Text('母舰')
                .fontSize(Typography.FontDisplay)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextPrimary)
              Text('你的星际档案与冒险')
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextTertiary)
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

          // 档案卡
          this.buildProfileCard()

          // 功能入口
          this.buildFeatureEntries()
        }
        .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      AppTabBar({ current: 'hub' })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildProfileCard() {
    Column() {
      if (this.profileLoading) {
        Column() {
          LoadingProgress()
            .size({ width: 36, height: 36 })
            .color(Colors.HarmonyBlue)
        }
        .width('100%')
        .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
        .alignItems(HorizontalAlign.Center)
      } else if (this.profile !== null && this.profile.personality_type.length > 0) {
        // 已有人格：展示人格 + XP 等级
        Row() {
          Text(this.getPersonalityEmoji(this.profile.personality_type))
            .fontSize(44)

          Column() {
            Text(this.profile.personality_type)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
            Text(`Lv.${this.profile.level} · ${this.profile.xp} XP`)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: Spacing.SpaceMD })

          Text('重新测试')
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
            .onClick(() => {
              this.startPersonalityQuiz();
            })
        }
        .width('100%')

        // XP 进度条
        Column() {
          Row() {
            Text(`距下一级还需 ${this.getXpToNextLabel()} XP`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
            Blank()
            Text(`信号传播 ${this.profile.spread_count} 人`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
          }
          .width('100%')

          Progress({ value: this.getXpProgress(), total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(8)
            .color(Colors.HarmonyBlue)
            .backgroundColor(Colors.BgTertiary)
            .borderRadius(4)
            .margin({ top: 6 })
        }
        .width('100%')
        .margin({ top: Spacing.SpaceMD })
      } else {
        // 尚未测评：引导 CTA
        Column() {
          Text('🪐')
            .fontSize(40)
          Text('还未觉醒你的星际人格')
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })
          Text('8 道题，1 分钟，找到你的星球身份')
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: 4 })

          Button('开始星际人格测评')
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
            .onClick(() => {
              this.startPersonalityQuiz();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({
      radius: 16,
      color: '#0F182431',
      offsetX: 0,
      offsetY: 4
    })
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildFeatureEntries() {
    Column({ space: Spacing.SpaceMD }) {
      this.featureEntry('🧠', '星海答题', 'HarmonyOS 知识挑战，答题赚经验', 'pages/QuizGamePage')
      this.featureEntry('🚀', '我的舰队', '创建或加入舰队，结识星际伙伴', 'pages/FleetPage')
      this.featureEntry('💫', '星域匹配', '按人格互补，1:1 匹配你的星际搭档', 'pages/MatchPage')
    }
    .width('100%')
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
  }

  @Builder
  featureEntry(emoji: string, title: string, subtitle: string, targetUrl: string) {
    Row() {
      Text(emoji)
        .fontSize(28)

      Column() {
        Text(title)
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text(subtitle)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMD })

      Text('›')
        .fontSize(20)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({
      radius: 16,
      color: '#0F182431',
      offsetX: 0,
      offsetY: 4
    })
    .onClick(() => {
      router.pushUrl({ url: targetUrl });
    })
  }

  /** 进入本地人格测评（重置答题状态） */
  private startPersonalityQuiz(): void {
    this.resetQuiz();
    this.mode = 'quiz';
  }

  /** 人格类型 → emoji */
  private getPersonalityEmoji(personalityType: string): string {
    if (personalityType === '星云艺术家') {
      return '🎨';
    }
    if (personalityType === '黑洞程序员') {
      return '💻';
    }
    if (personalityType === '超新星领航员') {
      return '⭐';
    }
    if (personalityType === '双星星系守护者') {
      return '🌓';
    }
    if (personalityType === '脉冲星修行者') {
      return '✨';
    }
    if (personalityType === '暗物质漫游者') {
      return '🌌';
    }
    return '🪐';
  }

  /** 等级公式与后端一致：level = floor(sqrt(xp/100)) + 1 */
  private getXpToNextLabel(): string {
    if (this.profile === null) {
      return '100';
    }
    const nextLevelTotalXp: number = this.profile.level * this.profile.level * 100;
    const remain: number = nextLevelTotalXp - this.profile.xp;
    return remain > 0 ? remain.toString() : '0';
  }

  /** 当前等级内 XP 进度（0-100） */
  private getXpProgress(): number {
    if (this.profile === null) {
      return 0;
    }
    const prevLevelTotalXp: number = (this.profile.level - 1) * (this.profile.level - 1) * 100;
    const nextLevelTotalXp: number = this.profile.level * this.profile.level * 100;
    const span: number = nextLevelTotalXp - prevLevelTotalXp;
    if (span <= 0) {
      return 0;
    }
    const gained: number = this.profile.xp - prevLevelTotalXp;
    const pct: number = Math.floor(gained * 100 / span);
    if (pct < 0) {
      return 0;
    }
    if (pct > 100) {
      return 100;
    }
    return pct;
  }

  // ── 测评界面（品牌层对齐版）──

  @Builder
  buildQuiz() {
    Column() {
      // 星球品牌主视觉（替代旧灰底头部）
      PlanetHero({ imageUrl: $r('app.media.icon') })

      // 进度条（鸿蒙蓝渐变）
      QuizProgressBar({
        current: this.step + 1,
        total: this.total
      })

      // 题目卡片
      Column() {
        Text(this.currentQuestion.q)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(26)
          .width('100%')
          .padding(16)

        // 选项列表
        // 注：不可用 ForEach + 下标 key —— 题目切换时 key（"0"~"3"）不变，
        // ArkUI 会复用旧子组件导致选项停留在第 1 题；直连子组件随父状态正常刷新。
        Column({ space: 10 }) {
          OptionItem({
            label: this.getOptionLabel(0, this.currentQuestion.options[0].text),
            isSelected: this.selectedIndex === 0,
            onTap: () => {
              if (!this.answered) {
                this.selectOption(0, this.currentQuestion.options[0].trait);
              }
            }
          })
          OptionItem({
            label: this.getOptionLabel(1, this.currentQuestion.options[1].text),
            isSelected: this.selectedIndex === 1,
            onTap: () => {
              if (!this.answered) {
                this.selectOption(1, this.currentQuestion.options[1].trait);
              }
            }
          })
          OptionItem({
            label: this.getOptionLabel(2, this.currentQuestion.options[2].text),
            isSelected: this.selectedIndex === 2,
            onTap: () => {
              if (!this.answered) {
                this.selectOption(2, this.currentQuestion.options[2].trait);
              }
            }
          })
          OptionItem({
            label: this.getOptionLabel(3, this.currentQuestion.options[3].text),
            isSelected: this.selectedIndex === 3,
            onTap: () => {
              if (!this.answered) {
                this.selectOption(3, this.currentQuestion.options[3].trait);
              }
            }
          })
        }
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 16 })
      }
      .width('92%')
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)
      .shadow({
        radius: 16,
        color: '#0F182431',
        offsetX: 0,
        offsetY: 4
      })
      .margin({ top: 12 })

      Blank()

      // 底部 CTA（单一焦点，选中后从灰变鸿蒙蓝）
      PrimaryCTA({
        label: this.step + 1 >= this.total ? '查看结果' : '下一题',
        canActivate: this.selectedIndex >= 0 && !this.answered,
        onConfirm: () => {
          this.confirmAnswer();
        }
      })
        .margin({ bottom: 16 })

      // 返回按钮（轻量）
      Row() {
        Text('← 返回')
          .fontSize(13)
          .fontColor(Colors.TextTertiary)
          .onClick(() => {
            this.goBack();
          })
      }
      .width('92%')
      .justifyContent(FlexAlign.Center)
      .padding({ bottom: 32 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  /**
   * 将选项序号 + 文本拼为 label，例如 'A 积极解决'
   */
  private getOptionLabel(idx: number, text: string): string {
    const letters: string[] = ['A', 'B', 'C', 'D'];
    return (letters[idx] ?? '?') + ' ' + text;
  }

  // ── 结果界面（品牌色对齐版）──

  @Builder
  buildResult() {
    Scroll() {
      Column() {
        Row() {
          Text('← 返回')
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .onClick((): void => {
              this.goBack();
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD })
        .margin({ top: Spacing.SpaceMD, bottom: Spacing.SpaceML })

        Column() {
          Text(this.resultEmoji)
            .fontSize(56)
            .margin({ bottom: Spacing.SpaceMS })

          Text(this.resultName)
            .fontSize(Typography.FontDisplay)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .lineHeight(Typography.LineDisplay)
            .margin({ bottom: Spacing.SpaceSM })

          Text(this.resultTagline)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .margin({ bottom: Spacing.SpaceLG })

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(this.resultTraits, (tag: string) => {
              Text(tag)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.Purple)
                .backgroundColor(Colors.TagPurpleBg)
                .borderRadius(Spacing.RadiusCapsule)
                .padding({
                  left: Spacing.SpaceMS,
                  right: Spacing.SpaceMS,
                  top: 5,
                  bottom: 5
                })
                .margin({ left: 4, right: 4, bottom: 8 })
            }, (tag: string): string => tag)
          }
          .width('100%')
          .margin({ bottom: Spacing.SpaceLG })

          Text(this.resultDesc)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .margin({ bottom: Spacing.SpaceLG })

          Column() {
            Text(this.resultEmoji).fontSize(40).margin({ bottom: 4 })
            Text(this.resultName)
              .fontSize(Typography.FontSubtitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .margin({ bottom: 4 })
            Text('PlanetX · 星际人格认证')
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
          }
          .width('100%')
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusLG)
          .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
          .margin({ bottom: Spacing.SpaceLG })

          // 主按钮 — 鸿蒙蓝主 CTA
          Button('复制分享文案')
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .shadow({
              radius: 10,
              color: '#40007DFF',
              offsetX: 0,
              offsetY: 4
            })
            .margin({ bottom: Spacing.SpaceSM })
            .onClick((): void => {
              this.copyShareText();
            })

          Button('重新测试')
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontColor(Colors.HarmonyBlue)
            .backgroundColor(Colors.BgPage)
            .borderRadius(Spacing.RadiusCapsule)
            .border({ width: 1.5, color: Colors.HarmonyBlue })
            .onClick((): void => {
              this.resetQuiz();
            })
        }
        .width('100%')
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .padding({
          top: Spacing.SpaceXL,
          bottom: Spacing.SpaceLG,
          left: Spacing.SpaceML,
          right: Spacing.SpaceML
        })
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({
          radius: 16,
          color: '#0F182431',
          offsetX: 0,
          offsetY: 4
        })

        Text('数据可同步至 PlanetX 完整版')
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
          .margin({ top: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
  }
}
