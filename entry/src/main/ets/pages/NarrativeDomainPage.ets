/**
 * NarrativeDomainPage — 通用域叙事走廊（Act 1）
 * 一个页面驱动六域：domain/color/icon 由路由参数传入。
 * 流程：登录检查 → /start → /act1/init → auto advance → 渲染循环。
 * 选择步守卫：choices 非空时必须落子才能继续；choice 后渲染 consequence。
 * 完成页：出口按切片 §4 落位（切片 0 职业域 = T-space 定价页 openLink）。
 */
import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import { NarrativeApi } from '../shared-core/api/narrativeApi';
import type { NarrativeDomainInfo, Act1SessionState, Act1StepResponse, Act1ChoiceResponse, Act1ChoiceOption } from '../shared-core/types/narrative';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 切片 0 职业域出口：T-space 定价页（试点归因纪律：token 不进 URL） */
const TSPACE_PRICING_URL: string = 'https://tspace.genz.ltd/pricing?src=planetx_domain&region=CN&domain=';

@Entry
@Component
struct NarrativeDomainPage {
  @State phase: string = 'loading'; // loading | need_login | error | walk | done
  @State domain: string = '';
  @State domainColor: string = '#4ecdc4';
  @State domainIcon: string = '💼';
  @State emotionArc: string = '';
  @State step: number = 0;
  @State totalSteps: number = 11;
  @State stepLabel: string = '';
  @State stepDesc: string = '';
  @State narrative: string = '';
  @State navigatorLine: string = '';
  @State navigatorConfidence: number = -1;
  @State choices: Act1ChoiceOption[] = [];
  @State lastImprint: string = '';
  @State lastConsequence: string = '';
  @State isBusy: boolean = false;
  @State errorMsg: string = '';

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private narrativeApi: NarrativeApi | null = null;
  private sessionId: string = '';
  private startedAt: number = 0;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.narrativeApi = new NarrativeApi(this.networkAdapter);
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      this.domain = (params['domain'] as string) || '';
      this.domainColor = (params['color'] as string) || this.domainColor;
      this.domainIcon = (params['icon'] as string) || this.domainIcon;
    }
    if (!this.domain) {
      this.phase = 'error';
      this.errorMsg = Res.get($r('app.string.ndp_error_no_domain'));
      return;
    }
    this.enterDomain();
  }

  /** 登录检查 → start → act1Init → auto advance 第一拍 */
  private async enterDomain(): Promise<void> {
    this.phase = 'loading';
    this.startedAt = Date.now();
    try {
      const loggedIn: boolean = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      if (!loggedIn) {
        this.phase = 'need_login';
        return;
      }
      if (!this.narrativeApi) {
        this.phase = 'error';
        this.errorMsg = Res.get($r('app.string.ndp_error'));
        return;
      }
      const startResp = await this.narrativeApi.start(this.domain);
      if (!startResp.success || !startResp.data) {
        this.phase = 'error';
        this.errorMsg = (startResp.error ? startResp.error.message : '') || Res.get($r('app.string.ndp_error'));
        return;
      }
      this.sessionId = startResp.data.session_id;
      const initState = await this.narrativeApi.act1Init(this.sessionId, this.domain);
      if (!initState.success || !initState.data) {
        this.phase = 'error';
        this.errorMsg = (initState.error ? initState.error.message : '') || Res.get($r('app.string.ndp_error'));
        return;
      }
      this.applyDomainInfo(initState.data);
      this.phase = 'walk';
      await this.advance();
    } catch (error) {
      this.phase = 'error';
      this.errorMsg = Res.get($r('app.string.ndp_error'));
    }
  }

  private applyDomainInfo(state: Act1SessionState): void {
    this.totalSteps = state.has_cross_domain ? 11 : 7;
    const info: NarrativeDomainInfo | undefined = state.domain_info;
    if (info) {
      this.emotionArc = info.emotion_arc;
    }
  }

  /** 推进一拍并渲染 */
  private async advance(): Promise<void> {
    if (this.isBusy || !this.narrativeApi || !this.sessionId) {
      return;
    }
    this.isBusy = true;
    try {
      const resp = await this.narrativeApi.act1Advance(this.sessionId);
      if (!resp.success || !resp.data) {
        this.errorMsg = (resp.error ? resp.error.message : '') || Res.get($r('app.string.ndp_error'));
        this.isBusy = false;
        return;
      }
      this.renderStep(resp.data);
      this.isBusy = false;
    } catch (error) {
      this.errorMsg = Res.get($r('app.string.ndp_error'));
      this.isBusy = false;
    }
  }

  private renderStep(resp: Act1StepResponse): void {
    this.lastConsequence = '';
    this.lastImprint = '';
    if (resp.completed) {
      this.phase = 'done';
      this.markSessionEnd(true);
      return;
    }
    this.step = resp.step;
    this.stepLabel = resp.label;
    this.stepDesc = resp.desc || '';
    this.narrative = resp.narrative || '';
    this.navigatorLine = resp.navigator_line || '';
    this.navigatorConfidence = resp.navigator_confidence !== undefined ? resp.navigator_confidence : -1;
    const next: Act1ChoiceOption[] = [];
    if (resp.choices) {
      for (const option of resp.choices) {
        next.push(option);
      }
    }
    this.choices = next;
  }

  /** 落子：step 3 域内 / step 7 诗域 */
  private async makeChoice(index: number): Promise<void> {
    if (this.isBusy || !this.narrativeApi || !this.sessionId) {
      return;
    }
    this.isBusy = true;
    try {
      const resp = await this.narrativeApi.act1Choice(this.sessionId, index);
      if (!resp.success || !resp.data) {
        promptAction.showToast({ message: (resp.error ? resp.error.message : '') || Res.get($r('app.string.ndp_error')), duration: 2000 });
        this.isBusy = false;
        return;
      }
      this.applyChoice(resp.data);
      this.isBusy = false;
    } catch (error) {
      promptAction.showToast({ message: Res.get($r('app.string.ndp_error')), duration: 2000 });
      this.isBusy = false;
    }
  }

  private applyChoice(resp: Act1ChoiceResponse): void {
    const consequence: string = resp.consequence || '';
    if (consequence) {
      // 渲染选择后果，choices 清空，「继续」推进下一拍
      this.choices = [];
      this.lastConsequence = consequence;
      if (resp.imprint_name) {
        this.lastImprint = resp.imprint_name;
      }
      if (resp.step !== undefined) {
        this.step = resp.step;
      }
      this.navigatorLine = '';
      this.navigatorConfidence = -1;
      return;
    }
    // 无 consequence（异常路径）：直接推进兜底
    this.advance();
  }

  /** 重走：reset 到 step 0 再推进第一拍 */
  private async restart(): Promise<void> {
    if (this.isBusy || !this.narrativeApi || !this.sessionId) {
      return;
    }
    this.isBusy = true;
    try {
      await this.narrativeApi.act1Reset(this.sessionId);
      this.choices = [];
      this.lastConsequence = '';
      this.lastImprint = '';
      this.startedAt = Date.now();
      this.phase = 'walk';
      this.isBusy = false;
      await this.advance();
    } catch (error) {
      this.errorMsg = Res.get($r('app.string.ndp_error'));
      this.isBusy = false;
    }
  }

  /** 收口会话（fire-and-forget，失败不阻断完成页） */
  private async markSessionEnd(completed: boolean): Promise<void> {
    if (!this.narrativeApi || !this.sessionId) {
      return;
    }
    const duration: number = this.startedAt > 0 ? (Date.now() - this.startedAt) / 1000 : 0;
    try {
      await this.narrativeApi.end(this.sessionId, completed, duration);
    } catch (error) {
      // 收口失败不影响叙事完成
    }
  }

  /** 切片 0 职业域出口：T-space 定价页（token 不进 URL，归因走 query） */
  private openExit(): void {
    const url: string = TSPACE_PRICING_URL + encodeURIComponent(this.domain);
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      ctx.openLink(url);
    } catch (error) {
      promptAction.showToast({ message: Res.get($r('app.string.ndp_exit_failed')), duration: 2000 });
    }
  }

  build() {
    Column() {
      this.buildHeader()
      if (this.phase === 'loading') {
        this.buildLoading()
      } else if (this.phase === 'need_login') {
        this.buildNeedLogin()
      } else if (this.phase === 'error') {
        this.buildError()
      } else if (this.phase === 'walk') {
        this.buildWalk()
      } else {
        this.buildDone()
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
        .onClick(() => router.back())
      Text(`${this.domainIcon} ${this.domain}`)
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceXS })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.emotionArc) {
        Text(this.emotionArc)
          .fontSize(Typography.FontCaption)
          .fontColor(this.domainColor)
          .padding({ left: Spacing.SpaceMS, right: Spacing.SpaceMS, top: 2, bottom: 2 })
          .backgroundColor(this.domainColor + '1A')
          .borderRadius(Spacing.RadiusSM)
      }
    }
    .width('100%')
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceLG, bottom: Spacing.SpaceSM })
  }

  @Builder
  buildLoading() {
    Column({ space: Spacing.SpaceMS }) {
      LoadingProgress()
        .size({ width: 40, height: 40 })
        .color(this.domainColor)
      Text($r('app.string.ndp_loading'))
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
      Text(this.domainIcon)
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
          router.pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  @Builder
  buildError() {
    Column({ space: Spacing.SpaceML }) {
      Text('⚠️')
        .fontSize(48)
      Text(this.errorMsg || Res.get($r('app.string.ndp_error')))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextSecondary)
        .textAlign(TextAlign.Center)
      Button($r('app.string.ndp_retry'))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(Colors.Brand)
        .width('60%')
        .onClick(() => {
          this.enterDomain();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  @Builder
  buildWalk() {
    Column() {
      // 进度条 + 步标签
      Column({ space: Spacing.SpaceXS }) {
        Row() {
          Text(this.stepLabel)
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
          Blank()
          Text(`${this.step}/${this.totalSteps}`)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
        }
        .width('100%')
        if (this.stepDesc) {
          Text(this.stepDesc)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .width('100%')
        }
        Progress({ value: this.step, total: this.totalSteps })
          .color(this.domainColor)
          .width('100%')
          .height(4)
          .margin({ top: Spacing.SpaceXS })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })

      // 叙事滚动区
      Scroll() {
        Column({ space: Spacing.SpaceML }) {
          if (this.navigatorLine) {
            this.buildNavigatorCard()
          }
          Text(this.lastConsequence ? this.lastConsequence : this.narrative)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextPrimary)
            .lineHeight(28)
            .width('100%')
          if (this.lastImprint) {
            Text(`${Res.get($r('app.string.ndp_imprint'))} ${this.lastImprint}`)
              .fontSize(Typography.FontSmall)
              .fontColor(this.domainColor)
              .padding({ left: Spacing.SpaceMS, right: Spacing.SpaceMS, top: 4, bottom: 4 })
              .backgroundColor(this.domainColor + '1A')
              .borderRadius(Spacing.RadiusSM)
              .alignSelf(ItemAlign.Start)
          }
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceML, bottom: Spacing.SpaceML })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      // 底部操作区
      Column({ space: Spacing.SpaceMS }) {
        if (this.choices.length > 0) {
          ForEach(this.choices, (option: Act1ChoiceOption) => {
            Button(option.label)
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightMedium)
              .fontColor(Colors.TextPrimary)
              .backgroundColor(Colors.BgCard)
              .borderRadius(Spacing.RadiusMD)
              .width('100%')
              .onClick(() => {
                this.makeChoice(option.index);
              })
          }, (option: Act1ChoiceOption) => `choice-${option.index}`)
        } else {
          Button($r('app.string.ndp_continue'))
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .backgroundColor(this.domainColor)
            .borderRadius(Spacing.RadiusMD)
            .width('100%')
            .enabled(!this.isBusy)
            .onClick(() => {
              this.advance();
            })
        }
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMS, bottom: Spacing.SpaceML })
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  buildNavigatorCard() {
    Column({ space: Spacing.SpaceXS }) {
      Row() {
        Text('🧭')
          .fontSize(16)
        Text($r('app.string.ndp_navigator'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
          .margin({ left: Spacing.SpaceXS })
        Blank()
        if (this.navigatorConfidence >= 0) {
          Text(`${Math.round(this.navigatorConfidence * 100)}%`)
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextTertiary)
        }
      }
      .width('100%')
      Text(this.navigatorLine)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextSecondary)
        .lineHeight(24)
        .width('100%')
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildDone() {
    Scroll() {
      Column({ space: Spacing.SpaceML }) {
        Text(this.domainIcon)
          .fontSize(64)
          .margin({ top: Spacing.SpaceXL })
        Text($r('app.string.ndp_done_title'))
          .fontSize(Typography.FontDisplay)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .textAlign(TextAlign.Center)
        Text($r('app.string.ndp_done_desc', this.domain))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .textAlign(TextAlign.Center)
          .lineHeight(24)
        if (this.lastImprint) {
          Text(`${Res.get($r('app.string.ndp_imprint'))} ${this.lastImprint}`)
            .fontSize(Typography.FontBody)
            .fontColor(this.domainColor)
            .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, top: Spacing.SpaceXS, bottom: Spacing.SpaceXS })
            .backgroundColor(this.domainColor + '1A')
            .borderRadius(Spacing.RadiusSM)
        }
        // 切片 0 职业域出口：T-space 定价页
        Button($r('app.string.ndp_exit_career'))
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightBold)
          .backgroundColor(Colors.Brand)
          .borderRadius(Spacing.RadiusMD)
          .width('100%')
          .margin({ top: Spacing.SpaceML })
          .onClick(() => {
            this.openExit();
          })
        Button($r('app.string.ndp_restart'))
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextPrimary)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusMD)
          .width('100%')
          .onClick(() => {
            this.restart();
          })
        Button($r('app.string.ndp_back_gate'))
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextTertiary)
          .backgroundColor(Color.Transparent)
          .width('100%')
          .onClick(() => {
            router.back();
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, bottom: Spacing.SpaceXL })
    }
    .width('100%')
    .layoutWeight(1)
  }
}
