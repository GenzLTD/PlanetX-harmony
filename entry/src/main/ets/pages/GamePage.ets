/**
 * 母舰中枢页（GamePage）
 *
 * 职责：星际档案（人格 / XP / 舰队）+ 三个功能入口（星海答题 / 舰队 / 星域匹配）。
 * ① 阶段人格测评的答题态仍留在本页（mode='quiz'）；答完 8 题后先把 mode 复位 'hub'，
 * 再 pushUrl 到 pages/PersonalityResultPage —— 本页是路由栈里的 tab 根页，此处不能 replaceUrl。
 * 结果 UI 已全部迁走，本页不再有任何结果展示。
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
import { computePersonality, getPersonalityEmoji } from '../personality/personalityBank';
import type { PersonalityResult } from '../personality/personalityBank';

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

// ──── 人格表 / 特质计算：已移至 personality/personalityBank.ets ────
// 母舰页与结果页共用同一份，结果页按显示名查文案。
// ──── 页面状态 ────

@Entry
@Component
struct GamePage {
  // ── 适配器 / API ──
  private gameApi: GameApi | null = null;

  // ── 页面模式：hub（母舰中枢）| quiz（人格测评答题态，② 阶段将被抽成独立页）──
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

  // ── 特质追踪 ──
  private traitCounts: Map<string, number> = new Map();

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

    // 从匹配页引导跳转：直接进入人格测评（② 拆页后连同 startQuiz 一并删除）
    const params = router.getParams() as Record<string, Object>;
    if (params && params['startQuiz'] === true) {
      this.mode = 'quiz';
    }
  }

  /**
   * 结果页「重新测试」返回本页时置了 px_personality_retake 标记：
   * ① 阶段没有独立测评页，回到母舰后由这里接管，清进度并直接进答题态。
   */
  onPageShow(): void {
    const retake: boolean = AppStorage.get<boolean>('px_personality_retake') ?? false;
    if (retake) {
      AppStorage.setOrCreate('px_personality_retake', false);
      this.clearProgressKeys();
      this.startPersonalityQuiz();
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
    this.traitCounts = new Map();
    this.selectedIndex = -1;
    this.selectedTrait = '';
  }

  /** 清空断点续答键（键在 EntryAbility 用 PersistentStorage 挂载，② 起由测评页读写） */
  private clearProgressKeys(): void {
    AppStorage.setOrCreate('px_personality_step', 0);
    AppStorage.setOrCreate('px_personality_counts', '{}');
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

  /**
   * 答完 8 题：同步 → 任务奖励 → 清进度 → 复位 hub → pushUrl 压结果页。
   *
   * 顺序按 ADR 0001 ①：先让后端拿到 personality_type，再跳；
   * 同步即使失败也要走 onDone —— 不能因为网络抖动把用户卡在最后一题。
   */
  private finishQuiz(): void {
    const personality: PersonalityResult = computePersonality(this.traitCounts);
    this.submitLoading = true;
    this.syncPersonality(personality, () => {
      this.submitLoading = false;
      this.clearProgressKeys();
      this.openResult(personality.name);
    });
  }

  /**
   * 复位到 hub 后再压结果页。
   *
   * GamePage 是 router 栈里的 tab 根页（Index 与 AppTabBar 都用 replaceUrl 进来），
   * 所以这里只能 pushUrl；压栈后本页仍在下面，不复位 mode 用户返回时就是半截答题界面。
   */
  private openResult(name: string): void {
    this.resetQuiz();
    this.mode = 'hub';
    router.pushUrl({
      url: 'pages/PersonalityResultPage',
      params: { 'type': name, 'source': 'hub' }
    });
  }

  // ── 后端同步 ──

  private syncPersonality(p: PersonalityResult, onDone: () => void): void {
    if (this.gameApi === null) {
      onDone();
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
      onDone();
    }).catch(() => {
      this.loadProfile();
      onDone();
    });
  }

  // ── 返回母舰中枢 ──

  private goBack(): void {
    this.mode = 'hub';
    this.loadProfile();
  }

  // ── UI: 构建（浅色元服务风格） ──

  build() {
    Stack() {
      Column() {
        if (this.mode === 'hub') {
          this.buildHub()
        } else {
          this.buildQuiz()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.BgPage)

      // 提交中：盖住最后一题，等同步落地再压结果页
      if (this.submitLoading) {
        Column() {
          LoadingProgress()
            .size({ width: 36, height: 36 })
            .color(Colors.HarmonyBlue)
          Text('正在生成你的星际人格…')
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceSM })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#CCFFFFFF')
      }
    }
    .width('100%')
    .height('100%')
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
        // 已有人格：展示人格 + XP 等级；整行可点进结果页
        Row() {
          Text(getPersonalityEmoji(this.profile.personality_type))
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

          Text('查看结果 ›')
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
        }
        .width('100%')
        .onClick(() => {
          this.openResult(this.profile === null ? '' : this.profile.personality_type);
        })

        Row() {
          Blank()
          Text('重新测试')
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
            .onClick(() => {
              this.startPersonalityQuiz();
            })
        }
        .width('100%')
        .margin({ top: Spacing.SpaceSM })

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
}
