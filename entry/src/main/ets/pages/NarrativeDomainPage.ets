/**
 * NarrativeDomainPage — 通用域叙事走廊（Act 1）
 * 一个页面驱动六域：domain/color/icon 由路由参数传入。
 * 流程：登录检查 → /start → /act1/init → auto advance → 渲染循环。
 * 选择步守卫：choices 非空时必须落子才能继续；choice 后渲染 consequence。
 * 完成页：出口按切片 §4 落位（切片 0 职业域 = T-space 定价页 openLink）。
 */

import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import { NarrativeApi } from '../shared-core/api/narrativeApi';
import { ReferralApi } from '../shared-core/api/referralApi';
import type { NarrativeDomainInfo, Act1SessionState, Act1StepResponse, Act1ChoiceResponse, Act1ChoiceOption } from '../shared-core/types/narrative';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 切片 0 职业域出口：T-space 定价页（试点归因纪律：token 不进 URL） */
const TSPACE_PRICING_URL: string = 'https://tspace.genz.ltd/pricing?src=planetx_domain&region=CN&domain=';

/** 取文本首个非空行（诗签回声行用） */
function firstNonEmptyLine(text: string): string {
  const parts: string[] = text.split('\n');
  for (const line of parts) {
    const trimmed: string = line.trim();
    if (trimmed.length > 0) {
      return trimmed;
    }
  }
  return '';
}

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
  // 诗签（切片 1 诗域出口）：选择即定格，不被后续步进清空
  @State lastChoiceLabel: string = '';
  @State ticketImprint: string = '';
  @State ticketEcho: string = '';
  @State campaignCode: string = '';
  @State isSharing: boolean = false;

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private narrativeApi: NarrativeApi | null = null;
  private referralApi: ReferralApi | null = null;
  private sessionId: string = '';
  private startedAt: number = 0;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.narrativeApi = new NarrativeApi(this.networkAdapter);
    this.referralApi = new ReferralApi(this.networkAdapter);
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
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
      if (this.domain === '诗域') {
        this.ensureCampaignCode();
      }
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
  private async makeChoice(index: number, label: string): Promise<void> {
    if (this.isBusy || !this.narrativeApi || !this.sessionId) {
      return;
    }
    this.isBusy = true;
    this.lastChoiceLabel = label;
    try {
      const resp = await this.narrativeApi.act1Choice(this.sessionId, index);
      if (!resp.success || !resp.data) {
        this.getUIContext().getPromptAction().showToast({ message: (resp.error ? resp.error.message : '') || Res.get($r('app.string.ndp_error')), duration: 2000 });
        this.isBusy = false;
        return;
      }
      this.applyChoice(resp.data);
      this.isBusy = false;
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.ndp_error')), duration: 2000 });
      this.isBusy = false;
    }
  }

  private applyChoice(resp: Act1ChoiceResponse): void {
    const consequence: string = resp.consequence || '';
    if (consequence) {
      // 渲染选择后果，choices 清空，「继续」推进下一拍
      this.choices = [];
      this.lastConsequence = consequence;
      this.ticketEcho = firstNonEmptyLine(consequence);
      if (resp.imprint_name) {
        this.lastImprint = resp.imprint_name;
        this.ticketImprint = resp.imprint_name;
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
      this.lastChoiceLabel = '';
      this.ticketImprint = '';
      this.ticketEcho = '';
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
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.openLink(url);
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.ndp_exit_failed')), duration: 2000 });
    }
  }

  /** 「同一张裂变码」：复用既有 referral 码，没有才新建 */
  private async ensureCampaignCode(): Promise<void> {
    if (this.campaignCode || !this.referralApi) {
      return;
    }
    try {
      const mine = await this.referralApi.myCodes();
      if (mine.success && mine.data) {
        for (const item of mine.data.codes) {
          if (item.purpose === 'referral') {
            this.campaignCode = item.code;
            return;
          }
        }
      }
      const created = await this.referralApi.createCode('referral');
      if (created.success && created.data) {
        this.campaignCode = created.data.code;
      }
    } catch (error) {
      // 裂变码获取失败不阻断诗签展示，分享时再兜底
    }
  }

  /** 诗签分享文本（campaign 归因在文末） */
  private buildShareText(): string {
    const title: string = Res.get($r('app.string.pt_title'));
    const imprintLabel: string = Res.get($r('app.string.ndp_imprint'));
    const footer: string = Res.get($r('app.string.pt_brand_footer'));
    const codeLabel: string = Res.get($r('app.string.pt_invite_code'));
    const lines: string[] = [
      `📜 ${title} · PlanetX`,
      '',
      `「${this.lastChoiceLabel}」`,
      ''
    ];
    if (this.ticketImprint) {
      lines.push(`${imprintLabel} · ${this.ticketImprint}`);
      lines.push('');
    }
    lines.push(`—— ${footer}`);
    if (this.campaignCode) {
      lines.push(`${codeLabel} ${this.campaignCode}`);
    }
    return lines.join('\n');
  }

  /** 切片 1 诗域出口：诗签截图 + 系统分享面板（带 campaign 归因） */
  private async sharePoetryTicket(): Promise<void> {
    if (this.isSharing) {
      return;
    }
    this.isSharing = true;
    try {
      await this.ensureCampaignCode();
      // share_attempt 事件：domain 用刚走完的域，campaign 同一张裂变码
      if (this.narrativeApi && this.sessionId) {
        const meta: Record<string, Object> = { 'campaign': this.campaignCode, 'channel': 'poetry_ticket' };
        this.narrativeApi.logEvent(this.sessionId, 'share_attempt', this.domain, this.ticketImprint, meta).catch(() => {
        });
      }
      // 诗签卡截图 → PNG
      const pixelMap: image.PixelMap = await this.getUIContext().getComponentSnapshot().get('poetry_ticket');
      const packer: image.ImagePacker = image.createImagePacker();
      const packOpts: image.PackingOption = { format: 'image/png', quality: 100 };
      const buffer: ArrayBuffer = await packer.packToData(pixelMap, packOpts);
      packer.release();
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const path: string = `${ctx.cacheDir}/poetry_ticket_${Date.now()}.png`;
      const file = fileIo.openSync(path, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, buffer);
      fileIo.closeSync(file);
      // 系统分享面板：文本 + 诗签图片
      const shareText: string = this.buildShareText();
      const data = new systemShare.SharedData({
        utd: utd.UniformDataType.PLAIN_TEXT,
        title: Res.get($r('app.string.pt_title')),
        content: shareText
      });
      data.addRecord({
        utd: utd.UniformDataType.IMAGE,
        title: Res.get($r('app.string.pt_title')),
        uri: fileUri.getUriFromPath(path)
      });
      const controller = new systemShare.ShareController(data);
      controller.on('dismiss', () => {
      });
      await controller.show(ctx, { anchor: 'share_poetry_btn' });
      this.isSharing = false;
    } catch (error) {
      this.isSharing = false;
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pt_share_failed')), duration: 2000 });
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
        .onClick(() => this.getUIContext().getRouter().back())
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
          this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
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
                this.makeChoice(option.index, option.label);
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

  /** 切片 1 诗域出口：诗签（域主题色 + 诗选内容 + 裂变码） */
  @Builder
  buildPoetryTicket() {
    Column() {
      // 诗签卡（分享截图源）
      Column({ space: Spacing.SpaceMS }) {
        Row() {
          Text(this.domainIcon)
            .fontSize(18)
          Text($r('app.string.pt_title'))
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ left: Spacing.SpaceXS })
          Blank()
          Text(this.emotionArc)
            .fontSize(Typography.FontSmall)
            .fontColor(this.domainColor)
        }
        .width('100%')

        Divider()
          .color(Colors.BorderLight)

        Text(`「${this.lastChoiceLabel}」`)
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(26)
          .width('100%')

        if (this.ticketEcho) {
          Text(this.ticketEcho)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .width('100%')
        }

        if (this.ticketImprint) {
          Text(`${Res.get($r('app.string.ndp_imprint'))} · ${this.ticketImprint}`)
            .fontSize(Typography.FontSmall)
            .fontColor(this.domainColor)
            .padding({ left: Spacing.SpaceMS, right: Spacing.SpaceMS, top: 2, bottom: 2 })
            .backgroundColor(this.domainColor + '1A')
            .borderRadius(Spacing.RadiusSM)
            .alignSelf(ItemAlign.Start)
        }

        Divider()
          .color(Colors.BorderLight)

        Row() {
          if (this.campaignCode) {
            Text(`${Res.get($r('app.string.pt_invite_code'))} ${this.campaignCode}`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextSecondary)
          } else {
            Text($r('app.string.pt_code_loading'))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
          }
          Blank()
          Text($r('app.string.pt_brand_footer'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextTertiary)
        }
        .width('100%')
      }
      .id('poetry_ticket')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Spacing.SpaceML)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusLG)
      .border({ width: 1.5, color: this.domainColor })
      .shadow({
        radius: 12,
        color: '#0F182431',
        offsetX: 0,
        offsetY: 3
      })

      Button($r('app.string.pt_share'))
        .id('share_poetry_btn')
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .backgroundColor(this.domainColor)
        .borderRadius(Spacing.RadiusMD)
        .width('100%')
        .margin({ top: Spacing.SpaceML })
        .enabled(!this.isSharing)
        .onClick(() => {
          this.sharePoetryTicket();
        })
    }
    .width('100%')
    .margin({ top: Spacing.SpaceML })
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
        if (this.ticketImprint) {
          Text(`${Res.get($r('app.string.ndp_imprint'))} ${this.ticketImprint}`)
            .fontSize(Typography.FontBody)
            .fontColor(this.domainColor)
            .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, top: Spacing.SpaceXS, bottom: Spacing.SpaceXS })
            .backgroundColor(this.domainColor + '1A')
            .borderRadius(Spacing.RadiusSM)
        }
        if (this.domain === '诗域') {
          this.buildPoetryTicket()
        } else if (this.domain === '身份域') {
          // 切片 2 身份域出口：星际档案（Layer 0 人格面 + B1 成长记录面）
          Button($r('app.string.ndp_exit_identity'))
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .backgroundColor(Colors.Brand)
            .borderRadius(Spacing.RadiusMD)
            .width('100%')
            .margin({ top: Spacing.SpaceML })
            .onClick(() => {
              this.getUIContext().getRouter().pushUrl({ url: 'pages/ProfileArchivePage' });
            })
        } else if (this.domain === '信任域') {
          // 切片 4 信任域出口：裂变网络看板（真实核销边 · 六度分隔诚实可视化）
          Column({ space: Spacing.SpaceXS }) {
            Button($r('app.string.ndp_exit_trust'))
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .backgroundColor(this.domainColor)
              .borderRadius(Spacing.RadiusMD)
              .width('100%')
              .margin({ top: Spacing.SpaceML })
              .onClick(() => {
                this.getUIContext().getRouter().pushUrl({ url: 'pages/TrustGraphPage' });
              })
            Text($r('app.string.ndp_exit_trust_sub'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .textAlign(TextAlign.Center)
              .lineHeight(18)
          }
          .width('100%')
        } else if (this.domain === '自我域') {
          // 切片 3 自我域出口：T 空间画像（叙事化 MBTI，与 QuizGamePage 双入口并存）
          Column({ space: Spacing.SpaceXS }) {
            Button($r('app.string.ndp_exit_self'))
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .backgroundColor(this.domainColor)
              .borderRadius(Spacing.RadiusMD)
              .width('100%')
              .margin({ top: Spacing.SpaceML })
              .onClick(() => {
                this.getUIContext().getRouter().pushUrl({ url: 'pages/TSquarePortraitPage' });
              })
            Text($r('app.string.ndp_exit_self_sub'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .textAlign(TextAlign.Center)
              .lineHeight(18)
          }
          .width('100%')
        } else if (this.domain === '迷雾域') {
          // 切片 5 迷雾域出口：无出口——「但迷雾没有出口」是设计不是缺失；
          // 无出口、无试用、无分享，只有叙事本身
          Column({ space: Spacing.SpaceXS }) {
            Text($r('app.string.ndp_mist_echo'))
              .fontSize(Typography.FontSubtitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(this.domainColor)
              .textAlign(TextAlign.Center)
              .lineHeight(26)
              .padding({ top: Spacing.SpaceML })
            Text($r('app.string.ndp_mist_echo_sub'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .textAlign(TextAlign.Center)
              .lineHeight(18)
          }
          .width('100%')
        } else {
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
        }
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
            this.getUIContext().getRouter().back();
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, bottom: Spacing.SpaceXL })
    }
    .width('100%')
    .layoutWeight(1)
  }
}
