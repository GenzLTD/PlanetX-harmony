/**
 * ProfileArchivePage — 星际档案（身份域出口落地页 / B1 最小成长记录面）
 * Layer 0 人格面：个人宣言 + 价值观标签 + 兴趣标签（PPI 全量 50+50 标签库），
 *   以 identity_snapshot 事件入 timeline 流——每次保存留一版，回顾→重构可回看。
 * 成长记录面：GET /v1/timeline 消费 + 手写补录（项目经历/本周记录/职业抉择）。
 * 身份主体：当前 looma 登录用户（JWT）；不接 Supabase 共识网络。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import { TimelineApi } from '../shared-core/api/timelineApi';
import type { TimelineEvent } from '../shared-core/types/timeline';
import { VALUE_TAGS, INTEREST_TAGS, TagOption } from '../shared-core/data/TagLibrary';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 手写补录三分类（后端 EVENT_KIND_MANUAL 除 identity_snapshot 外） */
const RECORD_KINDS: string[][] = [
  ['project_record', '📦'],
  ['check_in', '🗓'],
  ['career_decision', '🧭']
];

/** 事件 kind → 展示名（对齐后端 _L1_KIND_LABELS + 手写类） */
const KIND_LABELS: Record<string, string> = {
  'initial_hypothesis': '起始画像',
  'quiz_completed': '职业画像初测',
  'project_record': '项目经历',
  'check_in': '本周记录',
  'share_authorized': '授权分享',
  'match_scan': '匹配扫描',
  'resume_ingest': '简历沉淀',
  'interaction_log': '对话沉淀',
  'mission_completed': '任务完成',
  'learning_activity': '学习行为',
  'identity_snapshot': '身份重构',
  'career_decision': '职业抉择'
};

/** 记一笔：底部弹层（CustomDialog 自动避让键盘，保存键不被遮挡） */
@CustomDialog
struct AddRecordDialog {
  controller?: CustomDialogController;
  @State kind: string = 'project_record';
  @State title: string = '';
  @State summary: string = '';
  onSave: (kind: string, title: string, summary: string) => void = () => {};

  private kindLabel(kind: string): string {
    if (kind === 'project_record') {
      return Res.get($r('app.string.pa_kind_project'));
    }
    if (kind === 'check_in') {
      return Res.get($r('app.string.pa_kind_checkin'));
    }
    return Res.get($r('app.string.pa_kind_decision'));
  }

  build() {
    Column({ space: Spacing.SpaceMD }) {
      Text($r('app.string.pa_add_record'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .margin({ top: Spacing.SpaceML })

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(RECORD_KINDS, (item: string[]) => {
          Text(`${item[1]} ${this.kindLabel(item[0])}`)
            .fontSize(Typography.FontCaption)
            .fontColor(this.kind === item[0] ? Color.White : Colors.TextSecondary)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .backgroundColor(this.kind === item[0] ? Colors.Brand : Colors.BgPage)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ right: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
            .onClick(() => {
              this.kind = item[0];
            })
        }, (item: string[]) => item[0])
      }
      .width('100%')

      TextInput({ placeholder: Res.get($r('app.string.pa_record_title_hint')) })
        .height(44)
        .fontSize(Typography.FontBody)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusSM)
        .onChange((value: string) => {
          this.title = value;
        })
      TextArea({ placeholder: Res.get($r('app.string.pa_record_summary_hint')) })
        .height(64)
        .fontSize(Typography.FontBody)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusSM)
        .onChange((value: string) => {
          this.summary = value;
        })

      Row({ space: Spacing.SpaceSM }) {
        Button($r('app.string.pa_cancel'))
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextSecondary)
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusMD)
          .layoutWeight(1)
          .onClick(() => {
            this.controller?.close();
          })
        Button($r('app.string.pa_record_save'))
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightBold)
          .backgroundColor(Colors.Brand)
          .borderRadius(Spacing.RadiusMD)
          .layoutWeight(1)
          .onClick(() => {
            if (!this.title.trim()) {
              this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_record_title_empty')), duration: 1500 });
              return;
            }
            this.onSave(this.kind, this.title.trim(), this.summary.trim());
          })
      }
      .width('100%')
      .margin({ bottom: Spacing.SpaceML })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
    .backgroundColor(Colors.BgCard)
    .borderRadius({ topLeft: Spacing.RadiusXL, topRight: Spacing.RadiusXL })
  }
}

@Entry
@Component
struct ProfileArchivePage {
  @State phase: string = 'loading'; // loading | need_login | error | ready
  @State errorMsg: string = '';
  // Layer 0 人格面
  @State manifesto: string = '';
  @State selectedValueTags: string[] = [];
  @State selectedInterestTags: string[] = [];
  @State isSavingSnapshot: boolean = false;
  // 成长记录面
  @State events: TimelineEvent[] = [];

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private timelineApi: TimelineApi | null = null;
  private scroller: Scroller = new Scroller();
  private addDialogController: CustomDialogController = new CustomDialogController({
    builder: AddRecordDialog({
      onSave: (kind: string, title: string, summary: string) => {
        this.saveRecord(kind, title, summary);
      }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Bottom
  });

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.timelineApi = new TimelineApi(this.networkAdapter);
    this.loadArchive();
  }

  /** 登录检查 → 并行载入时间线 + 最新身份快照回填 */
  private async loadArchive(): Promise<void> {
    this.phase = 'loading';
    try {
      const loggedIn: boolean = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      if (!loggedIn) {
        this.phase = 'need_login';
        return;
      }
      if (!this.timelineApi) {
        this.phase = 'error';
        this.errorMsg = Res.get($r('app.string.pa_error'));
        return;
      }
      const listResp = await this.timelineApi.list(undefined, 50);
      if (!listResp.success || !listResp.data) {
        this.phase = 'error';
        this.errorMsg = (listResp.error ? listResp.error.message : '') || Res.get($r('app.string.pa_error'));
        return;
      }
      this.events = listResp.data.items;
      // 最新身份快照回填（无快照 = 首次重构，留白）
      const snapResp = await this.timelineApi.list('identity_snapshot', 1);
      if (snapResp.success && snapResp.data && snapResp.data.items.length > 0) {
        this.prefillSnapshot(snapResp.data.items[0]);
      }
      this.phase = 'ready';
    } catch (error) {
      this.phase = 'error';
      this.errorMsg = Res.get($r('app.string.pa_error'));
    }
  }

  /** 从 identity_snapshot 事件回填 Layer 0（payload 对齐 PPI layer0 字段） */
  private prefillSnapshot(event: TimelineEvent): void {
    const payload: Record<string, Object> = event.payload;
    if (!payload) {
      return;
    }
    const manifesto: Object | undefined = payload['manifesto'];
    if (typeof manifesto === 'string') {
      this.manifesto = manifesto;
    }
    const valueTags: Object | undefined = payload['value_tags'];
    if (Array.isArray(valueTags)) {
      this.selectedValueTags = this.toStrList(valueTags);
    }
    const interestTags: Object | undefined = payload['interest_tags'];
    if (Array.isArray(interestTags)) {
      this.selectedInterestTags = this.toStrList(interestTags);
    }
  }

  private toStrList(raw: Object[]): string[] {
    const out: string[] = [];
    for (const item of raw) {
      if (typeof item === 'string') {
        out.push(item);
      }
    }
    return out;
  }

  private hasValueTag(label: string): boolean {
    return this.selectedValueTags.indexOf(label) >= 0;
  }

  private hasInterestTag(label: string): boolean {
    return this.selectedInterestTags.indexOf(label) >= 0;
  }

  private toggleValueTag(label: string): void {
    const idx: number = this.selectedValueTags.indexOf(label);
    if (idx >= 0) {
      this.selectedValueTags.splice(idx, 1);
    } else {
      this.selectedValueTags.push(label);
    }
  }

  private toggleInterestTag(label: string): void {
    const idx: number = this.selectedInterestTags.indexOf(label);
    if (idx >= 0) {
      this.selectedInterestTags.splice(idx, 1);
    } else {
      this.selectedInterestTags.push(label);
    }
  }

  /** 保存这一版的我 → identity_snapshot 入流（多次重构各留一版） */
  private async saveSnapshot(): Promise<void> {
    if (!this.manifesto.trim()) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_snapshot_empty')), duration: 1500 });
      return;
    }
    if (!this.timelineApi) {
      return;
    }
    this.isSavingSnapshot = true;
    try {
      const resp = await this.timelineApi.saveIdentitySnapshot(
        this.manifesto.trim(), this.selectedValueTags, this.selectedInterestTags);
      if (resp.success) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_snapshot_saved')), duration: 2000 });
        await this.loadArchive();
        this.scrollToGrowth();
      } else {
        this.getUIContext().getPromptAction().showToast({ message: (resp.error ? resp.error.message : '') || Res.get($r('app.string.pa_error')), duration: 2000 });
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_error')), duration: 2000 });
    }
    this.isSavingSnapshot = false;
  }

  /** 手写补录一笔成长记录（弹层回调：成功后关弹层并滚到列表） */
  private async saveRecord(kind: string, title: string, summary: string): Promise<void> {
    if (!this.timelineApi) {
      return;
    }
    try {
      const resp = await this.timelineApi.createEvent(kind, title, summary);
      if (resp.success) {
        this.addDialogController.close();
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_record_saved')), duration: 1500 });
        await this.loadArchive();
        this.scrollToGrowth();
      } else {
        this.getUIContext().getPromptAction().showToast({ message: (resp.error ? resp.error.message : '') || Res.get($r('app.string.pa_error')), duration: 2000 });
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.pa_error')), duration: 2000 });
    }
  }

  private kindLabel(kind: string): string {
    return KIND_LABELS[kind] || '成长';
  }

  private kindIcon(kind: string): string {
    if (kind === 'identity_snapshot') {
      return '🪪';
    }
    if (kind === 'check_in') {
      return '🗓';
    }
    if (kind === 'career_decision') {
      return '🧭';
    }
    if (kind === 'project_record') {
      return '📦';
    }
    if (kind === 'quiz_completed') {
      return '🧠';
    }
    if (kind === 'learning_activity') {
      return '📖';
    }
    return '✦';
  }

  private shortDate(iso: string): string {
    return iso.length >= 10 ? iso.substring(0, 10) : iso;
  }

  /** 保存后滚到成长记录区（Layer 0 百标签区长，新记录在页面下方） */
  private scrollToGrowth(): void {
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 100);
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
      } else {
        Scroll(this.scroller) {
          Column() {
            this.buildLayer0()
            this.buildGrowth()
          }
          .width('100%')
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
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
        Text($r('app.string.pa_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text($r('app.string.pa_subtitle'))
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
        .color(Colors.Brand)
      Text($r('app.string.pa_loading'))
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
      Text('🪪')
        .fontSize(56)
      Text($r('app.string.pa_need_login_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
      Text($r('app.string.pa_need_login_desc'))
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
      Text(this.errorMsg || Res.get($r('app.string.pa_error')))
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
          this.loadArchive();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  @Builder
  buildLayer0() {
    Column() {
      Text($r('app.string.pa_layer0_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
      Text($r('app.string.pa_layer0_sub'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: 2 })

      Text($r('app.string.pa_manifesto_label'))
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightMedium)
        .fontColor(Colors.TextSecondary)
        .margin({ top: Spacing.SpaceML })
        .alignSelf(ItemAlign.Start)
      TextArea({ text: this.manifesto, placeholder: Res.get($r('app.string.pa_manifesto_hint')) })
        .height(96)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextPrimary)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusSM)
        .margin({ top: Spacing.SpaceSM })
        .onChange((value: string) => {
          this.manifesto = value;
        })

      Text($r('app.string.pa_value_tags_label'))
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightMedium)
        .fontColor(Colors.TextSecondary)
        .margin({ top: Spacing.SpaceML })
        .alignSelf(ItemAlign.Start)
      Text($r('app.string.pa_tags_hint'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: 2 })
        .alignSelf(ItemAlign.Start)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(VALUE_TAGS, (tag: TagOption) => {
          Text(tag.label)
            .fontSize(Typography.FontCaption)
            .fontColor(this.hasValueTag(tag.label) ? Color.White : Colors.TextSecondary)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .backgroundColor(this.hasValueTag(tag.label) ? Colors.Brand : Colors.BgPage)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ right: Spacing.SpaceSM, top: Spacing.SpaceSM })
            .onClick(() => {
              this.toggleValueTag(tag.label);
            })
        }, (tag: TagOption) => tag.label)
      }
      .width('100%')
      .margin({ top: Spacing.SpaceXS })

      Text($r('app.string.pa_interest_tags_label'))
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightMedium)
        .fontColor(Colors.TextSecondary)
        .margin({ top: Spacing.SpaceML })
        .alignSelf(ItemAlign.Start)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(INTEREST_TAGS, (tag: TagOption) => {
          Text(tag.label)
            .fontSize(Typography.FontCaption)
            .fontColor(this.hasInterestTag(tag.label) ? Color.White : Colors.TextSecondary)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .backgroundColor(this.hasInterestTag(tag.label) ? Colors.Brand : Colors.BgPage)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ right: Spacing.SpaceSM, top: Spacing.SpaceSM })
            .onClick(() => {
              this.toggleInterestTag(tag.label);
            })
        }, (tag: TagOption) => tag.label)
      }
      .width('100%')
      .margin({ top: Spacing.SpaceXS })

      Button($r('app.string.pa_save_snapshot'))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(Colors.Brand)
        .borderRadius(Spacing.RadiusMD)
        .width('100%')
        .margin({ top: Spacing.SpaceML })
        .enabled(!this.isSavingSnapshot)
        .onClick(() => {
          this.saveSnapshot();
        })
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  @Builder
  buildGrowth() {
    Column() {
      Row() {
        Column() {
          Text($r('app.string.pa_growth_title'))
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
          Text($r('app.string.pa_growth_sub'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text($r('app.string.pa_add_record'))
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.Brand)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
          .backgroundColor(Colors.TagBrandBg)
          .borderRadius(Spacing.RadiusCapsule)
          .onClick(() => {
            this.addDialogController.open();
          })
      }
      .width('100%')
      .margin({ bottom: Spacing.SpaceMD })

      if (this.events.length === 0) {
        Text($r('app.string.pa_growth_empty'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .textAlign(TextAlign.Center)
          .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
          .width('100%')
      } else {
        ForEach(this.events, (event: TimelineEvent) => {
          Row({ space: Spacing.SpaceMD }) {
            Text(this.kindIcon(event.event_kind))
              .fontSize(22)
            Column({ space: 2 }) {
              Row({ space: Spacing.SpaceSM }) {
                Text(this.kindLabel(event.event_kind))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.Brand)
                  .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 2, bottom: 2 })
                  .backgroundColor(Colors.TagBrandBg)
                  .borderRadius(Spacing.RadiusSM)
                Text(this.shortDate(event.occurred_at))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextTertiary)
              }
              Text(event.title)
                .fontSize(Typography.FontBody)
                .fontWeight(Typography.WeightMedium)
                .fontColor(Colors.TextPrimary)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 2 })
              if (event.summary) {
                Text(event.summary)
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextSecondary)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 2 })
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width('100%')
          .padding(Spacing.SpaceML)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusMD)
          .margin({ top: Spacing.SpaceSM })
        }, (event: TimelineEvent) => event.id)
      }
    }
    .width('100%')
    .margin({ top: Spacing.SpaceML })
    .id('pa_growth')
  }
}
