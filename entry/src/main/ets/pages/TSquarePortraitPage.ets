/**
 * TSquarePortraitPage — T 空间画像（自我域出口 / 叙事化 MBTI 结果页）
 * 数据源：POST /v1/mbti（tatha 三态）+ GET /v1/narrative/engine/emergent-strategies。
 * 诚实纪律：三态降级不硬凑——ok 出类型花语四维张力职业；partial 只出已定轴；
 *   insufficient 只说「还没照出形状」。partial/insufficient 不显示花语职业。
 * 拒绝者回声卡：涌现策略含 mbti_rejector 时置顶（隐藏路径叙事接住）。
 * 结果留页不留档：不写 game_profiles/timeline，本页是一次照镜子。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import { MbtiApi } from '../shared-core/api/mbtiApi';
import type { MbtiAnalysis, MbtiCareerMatch } from '../shared-core/types/mbti';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 自我域主题色（对齐 DOMAIN_CONTENT 自我域 🪞 #fd79a8 困惑→认知） */
const SELF_COLOR: string = '#fd79a8';

/** 对齐 tatha MIN_TEXT_LENGTH=20：不足门槛前端先提示 */
const MIN_TEXT_LENGTH: number = 20;

@Entry
@Component
struct TSquarePortraitPage {
  @State phase: string = 'loading'; // loading | need_login | error | ready
  @State errorMsg: string = '';
  @State isRejector: boolean = false;
  @State inputText: string = '';
  @State isAnalyzing: boolean = false;
  @State analysis: MbtiAnalysis | null = null;
  @State resultError: string = '';

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private mbtiApi: MbtiApi | null = null;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.mbtiApi = new MbtiApi(this.networkAdapter);
    this.loadEcho();
  }

  /** 登录检查 + 涌现策略（拒绝者回声卡数据源） */
  private async loadEcho(): Promise<void> {
    this.phase = 'loading';
    try {
      const loggedIn: boolean = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      if (!loggedIn) {
        this.phase = 'need_login';
        return;
      }
      if (this.mbtiApi) {
        const resp = await this.mbtiApi.emergentStrategies();
        if (resp.success && resp.data) {
          this.isRejector = resp.data.strategies.indexOf('mbti_rejector') >= 0;
        }
      }
      this.phase = 'ready';
    } catch (error) {
      // 回声卡加载失败不阻断画像输入
      this.isRejector = false;
      this.phase = 'ready';
    }
  }

  /** 自述 → /v1/mbti 三态画像（≥20 字门槛前端先拦） */
  private async runAnalyze(): Promise<void> {
    if (this.isAnalyzing || !this.mbtiApi) {
      return;
    }
    const text: string = this.inputText.trim();
    if (text.length < MIN_TEXT_LENGTH) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.sp_input_too_short')), duration: 2000 });
      return;
    }
    this.isAnalyzing = true;
    this.resultError = '';
    try {
      const resp = await this.mbtiApi.analyze(text);
      if (!resp.success || !resp.data) {
        this.resultError = (resp.error ? resp.error.message : '') || Res.get($r('app.string.sp_analyze_failed'));
        this.isAnalyzing = false;
        return;
      }
      this.analysis = resp.data;
      this.isAnalyzing = false;
      this.scroller.scrollEdge(Edge.Bottom);
    } catch (error) {
      this.resultError = Res.get($r('app.string.sp_analyze_failed'));
      this.isAnalyzing = false;
    }
  }

  /** 四维百分比安全读取（缺键/未分析回退 50） */
  private indicator(letter: string): number {
    if (this.analysis) {
      const raw: number | undefined = this.analysis.mbti_indicators[letter];
      if (raw !== undefined) {
        return raw;
      }
    }
    return 50;
  }

  private isStatusOk(): boolean {
    return this.analysis !== null && this.analysis.status === 'ok';
  }

  build() {
    Column() {
      this.buildHeader()
      if (this.phase === 'loading') {
        this.buildLoading()
      } else if (this.phase === 'need_login') {
        this.buildNeedLogin()
      } else {
        Scroll(this.scroller) {
          Column({ space: Spacing.SpaceMD }) {
            if (this.isRejector) {
              this.buildRejectorCard()
            }
            this.buildInputCard()
            if (this.resultError) {
              Text(this.resultError)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextSecondary)
                .textAlign(TextAlign.Center)
                .width('100%')
                .padding({ top: Spacing.SpaceXS, bottom: Spacing.SpaceXS })
            }
            if (this.analysis) {
              this.buildResultCard()
            }
            this.buildFooter()
          }
          .width('100%')
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceSM, bottom: Spacing.SpaceXL })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildHeader() {
    Row() {
      Text('‹')
        .fontSize(26)
        .fontColor(Colors.TextPrimary)
        .onClick(() => this.getUIContext().getRouter().back())
      Column() {
        Text($r('app.string.sp_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text($r('app.string.sp_subtitle'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMS })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceLG, bottom: Spacing.SpaceMD })
  }

  @Builder
  buildLoading() {
    Column({ space: Spacing.SpaceML }) {
      LoadingProgress()
        .size({ width: 44, height: 44 })
        .color(SELF_COLOR)
      Text($r('app.string.sp_loading'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildNeedLogin() {
    Column({ space: Spacing.SpaceML }) {
      Text('🪞')
        .fontSize(56)
      Text($r('app.string.ndp_need_login_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
      Text($r('app.string.ndp_need_login_desc'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
        .textAlign(TextAlign.Center)
      Button($r('app.string.ndp_go_login'))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(Colors.Brand)
        .width('60%')
        .onClick(() => {
          this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  /** 拒绝者回声卡（mbti_rejector 触发后置顶——隐藏路径叙事接住） */
  @Builder
  buildRejectorCard() {
    Column({ space: Spacing.SpaceXS }) {
      Text($r('app.string.sp_rejector_title'))
        .fontSize(Typography.FontSmall)
        .fontWeight(Typography.WeightBold)
        .fontColor(SELF_COLOR)
        .width('100%')
      Text($r('app.string.sp_rejector_body'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextSecondary)
        .lineHeight(24)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMS, bottom: Spacing.SpaceMS })
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .border({ width: 1, color: SELF_COLOR + '33' })
  }

  /** 自述输入卡：TextArea + 分析按钮（≥20 字门槛对齐 MIN_TEXT_LENGTH） */
  @Builder
  buildInputCard() {
    Column({ space: Spacing.SpaceMS }) {
      Text($r('app.string.sp_input_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      TextArea({ text: this.inputText, placeholder: Res.get($r('app.string.sp_input_placeholder')) })
        .height(110)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextPrimary)
        .placeholderColor(Colors.TextTertiary)
        .caretColor(SELF_COLOR)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusMD)
        .width('100%')
        .onChange((value: string) => {
          this.inputText = value;
        })
      Text($r('app.string.sp_input_hint'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .width('100%')
      Button(this.isAnalyzing ? Res.get($r('app.string.sp_analyzing')) : Res.get($r('app.string.sp_analyze')))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(SELF_COLOR)
        .borderRadius(Spacing.RadiusMD)
        .width('100%')
        .enabled(!this.isAnalyzing)
        .onClick(() => {
          this.runAnalyze();
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  /** 画像结果卡三态分发（诚实纪律：不硬凑类型） */
  @Builder
  buildResultCard() {
    if (this.analysis) {
      if (this.analysis.status === 'ok') {
        this.buildOkResult()
      } else if (this.analysis.status === 'partial') {
        this.buildPartialResult()
      } else {
        this.buildInsufficientResult()
      }
    }
  }

  /** ok：类型大字 + 置信度 + 花语 + traits + 四维 + 张力 + 职业方向 */
  @Builder
  buildOkResult() {
    Column({ space: Spacing.SpaceMD }) {
      Text($r('app.string.sp_result_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')

      Text(this.analysis ? this.analysis.mbti_type : '')
        .fontSize(Typography.FontDisplay)
        .fontWeight(Typography.WeightBold)
        .fontColor(SELF_COLOR)
        .width('100%')
        .textAlign(TextAlign.Center)
      if (this.analysis) {
        Text($r('app.string.sp_confidence', Math.round(this.analysis.mbti_confidence * 100)))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .width('100%')
          .textAlign(TextAlign.Center)

        // 花语（只挂在完整四字母类型上）
        Text(`🌸 ${this.analysis.flower_personality}`)
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .width('100%')
          .textAlign(TextAlign.Center)
        if (this.analysis.flower_traits.length > 0) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(this.analysis.flower_traits, (trait: string) => {
              Text(trait)
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextSecondary)
                .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 3, bottom: 3 })
                .backgroundColor(Colors.BgPage)
                .borderRadius(Spacing.RadiusSM)
                .margin(3)
            }, (trait: string) => `trait-${trait}`)
          }
          .width('100%')
        }

        Divider()
          .color(Colors.BorderLight)

        this.buildDimsSection()

        // 张力卡：strengths ↔ growth_areas 对置（可见类型与张力）
        this.buildTensionSection(this.analysis.career_match)

        // 职业方向（ok 才有 career_match）
        if (this.analysis.career_match) {
          this.buildCareerSection(this.analysis.career_match)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  /** partial：已定轴 + X 说明，不显示花语职业 */
  @Builder
  buildPartialResult() {
    Column({ space: Spacing.SpaceMS }) {
      Text($r('app.string.sp_partial_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      if (this.analysis) {
        Text(this.analysis.mbti_type)
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(SELF_COLOR)
          .width('100%')
          .textAlign(TextAlign.Center)
        Text($r('app.string.sp_undetermined', this.analysis.undetermined_axes.join('、')))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      Text($r('app.string.sp_partial_desc'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
        .lineHeight(22)
        .width('100%')
      this.buildDimsSection()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  /** insufficient：只说「还没照出形状」+ 引导语 */
  @Builder
  buildInsufficientResult() {
    Column({ space: Spacing.SpaceMS }) {
      Text('🪞')
        .fontSize(48)
        .width('100%')
        .textAlign(TextAlign.Center)
      Text($r('app.string.sp_insufficient_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
        .textAlign(TextAlign.Center)
      Text($r('app.string.sp_insufficient_desc'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
        .lineHeight(22)
        .width('100%')
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  /** 四维双色条（mbti_indicators 百分比，同轴共分母） */
  @Builder
  buildAxisBar(axisLabel: Resource, leftLetter: string, rightLetter: string) {
    Column({ space: Spacing.SpaceXS }) {
      Text(axisLabel)
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .width('100%')
      Row({ space: Spacing.SpaceSM }) {
        Text(`${leftLetter} ${Math.round(this.indicator(leftLetter))}%`)
          .fontSize(Typography.FontSmall)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Row() {
          Row()
            .width(`${this.indicator(leftLetter)}%`)
            .height(6)
            .backgroundColor(SELF_COLOR)
          Row()
            .layoutWeight(1)
            .height(6)
            .backgroundColor(Colors.BorderLight)
        }
        .layoutWeight(1)
        .height(6)
        .borderRadius(3)
        .clip(true)
        Text(`${rightLetter} ${Math.round(this.indicator(rightLetter))}%`)
          .fontSize(Typography.FontSmall)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextTertiary)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildDimsSection() {
    Column({ space: Spacing.SpaceMS }) {
      Text($r('app.string.sp_dims_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      this.buildAxisBar($r('app.string.sp_axis_ei'), 'E', 'I')
      this.buildAxisBar($r('app.string.sp_axis_sn'), 'S', 'N')
      this.buildAxisBar($r('app.string.sp_axis_tf'), 'T', 'F')
      this.buildAxisBar($r('app.string.sp_axis_jp'), 'J', 'P')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 张力卡：你的力量 ↔ 成长方向 对置 */
  @Builder
  buildTensionSide(title: Resource, items: string[], strong: boolean) {
    Column({ space: Spacing.SpaceXS }) {
      Text(title)
        .fontSize(Typography.FontCaption)
        .fontWeight(Typography.WeightBold)
        .fontColor(strong ? SELF_COLOR : Colors.TextTertiary)
        .width('100%')
      ForEach(items, (item: string) => {
        Text(item)
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextSecondary)
          .lineHeight(20)
          .width('100%')
      }, (item: string) => `${strong ? 's' : 'g'}-${item}`)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildTensionSection(match: MbtiCareerMatch | undefined) {
    Column({ space: Spacing.SpaceMS }) {
      Text($r('app.string.sp_tension_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      if (match) {
        Row({ space: Spacing.SpaceML }) {
          this.buildTensionSide($r('app.string.sp_strengths'), match.strengths, true)
          this.buildTensionSide($r('app.string.sp_growth'), match.growth_areas, false)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 职业方向：适合方向 chips + 工作风格 */
  @Builder
  buildCareerSection(match: MbtiCareerMatch) {
    Column({ space: Spacing.SpaceMS }) {
      Divider()
        .color(Colors.BorderLight)
      Text($r('app.string.sp_career_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(match.suitable_careers, (career: string) => {
          Text(career)
            .fontSize(Typography.FontSmall)
            .fontColor(SELF_COLOR)
            .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 3, bottom: 3 })
            .backgroundColor(SELF_COLOR + '1A')
            .borderRadius(Spacing.RadiusSM)
            .margin(3)
        }, (career: string) => `career-${career}`)
      }
      .width('100%')
      if (match.work_style.length > 0) {
        Text(`${Res.get($r('app.string.sp_work_style'))}：${match.work_style.join('、')}`)
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .lineHeight(22)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 页脚：留页不留档声明 */
  @Builder
  buildFooter() {
    Text($r('app.string.sp_footer'))
      .fontSize(Typography.FontSmall)
      .fontColor(Colors.TextTertiary)
      .textAlign(TextAlign.Center)
      .lineHeight(18)
      .width('100%')
      .padding({ top: Spacing.SpaceML })
  }
}
