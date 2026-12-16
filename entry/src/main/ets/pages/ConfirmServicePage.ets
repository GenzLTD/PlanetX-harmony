/**
 * 确认服务页（对标 696 / 699 / 707）
 *
 * 标题按服务类型切换：「匹配岗位 · 在线简历」/「简历评分 · 在线简历」；
 * 简历来源卡片（输入来源 / 状态 / 切换）→ bindSheet「选择简历」半屏弹层；
 * 评分服务带「评分 / 优化」分段切换；
 * 主按钮「确认并开始匹配 / 确认并开始评分」，空简历拦截引导；
 * 辅助按钮「查看在线简历 / 查看附件简历」。
 *
 * 参数：service: 'match' | 'score'；source: 'online' | 'attachment'（可选，默认 online）。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { ONLINE_RESUME, RESUME } from '../shared-core/api/endpoints';
import type { ResumeListItem, ResumeListResponse } from '../shared-core/types/resume';

// ── 在线简历状态（宽松可选字段） ──

interface OnlineBasicsRaw {
  name?: string;
  phone?: string;
}

interface OnlineDocRaw {
  basics?: OnlineBasicsRaw;
  summary?: string;
}

interface OnlineRespRaw {
  doc?: OnlineDocRaw | null;
  last_saved_at?: string | null;
}

@Entry
@Component
struct ConfirmServicePage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State service: string = 'match';
  @State source: string = 'online';
  @State sheetOpen: boolean = false;
  // 在线简历状态
  @State onlineFilled: boolean = false;
  @State onlineSavedAt: string = '';
  // 附件简历状态
  @State attachmentCount: number = 0;
  @State attachmentName: string = '';
  @State attachmentSavedAt: string = '';

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      const svc = params['service'] as string;
      if (svc === 'score') {
        this.service = 'score';
      }
      const src = params['source'] as string;
      if (src === 'attachment') {
        this.source = 'attachment';
      }
    }
  }

  onPageShow(): void {
    this.refresh();
  }

  async refresh(): Promise<void> {
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (e) {
        this.isLoggedIn = false;
      }
    }
    if (!this.isLoggedIn) {
      this.isLoading = false;
      return;
    }
    this.loadStatus();
  }

  // ==================== 数据加载 ====================

  async loadStatus(): Promise<void> {
    if (this.networkAdapter === null) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    // 并行拉取在线简历与附件列表状态
    const onlineTask: Promise<void> = this.loadOnlineStatus();
    const attachmentTask: Promise<void> = this.loadAttachmentStatus();
    await onlineTask;
    await attachmentTask;
    this.isLoading = false;
  }

  private async loadOnlineStatus(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const resp: ApiResponse<OnlineRespRaw> =
        await this.networkAdapter.get<OnlineRespRaw>(ONLINE_RESUME.GET);
      if (resp.success && resp.data) {
        const doc: OnlineDocRaw | null | undefined = resp.data.doc;
        let filled: boolean = false;
        if (doc) {
          const basics: OnlineBasicsRaw | undefined = doc.basics;
          const nameFilled: boolean = !!(basics && basics.name && basics.name.length > 0);
          const summaryFilled: boolean = !!(doc.summary && doc.summary.length > 0);
          filled = nameFilled || summaryFilled;
        }
        this.onlineFilled = filled;
        this.onlineSavedAt = resp.data.last_saved_at ? this.formatDate(resp.data.last_saved_at) : '';
      } else {
        this.onlineFilled = false;
        this.onlineSavedAt = '';
      }
    } catch (e) {
      this.onlineFilled = false;
      this.onlineSavedAt = '';
    }
  }

  private async loadAttachmentStatus(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const resp: ApiResponse<ResumeListResponse> =
        await this.networkAdapter.get<ResumeListResponse>(RESUME.LIST);
      if (resp.success && resp.data && resp.data.resumes) {
        const list: ResumeListItem[] = resp.data.resumes;
        this.attachmentCount = list.length;
        if (list.length > 0) {
          this.attachmentName = list[0].title ? list[0].title : list[0].filename;
          this.attachmentSavedAt = this.formatDate(list[0].uploaded_at);
        } else {
          this.attachmentName = '';
          this.attachmentSavedAt = '';
        }
      } else {
        this.attachmentCount = 0;
        this.attachmentName = '';
        this.attachmentSavedAt = '';
      }
    } catch (e) {
      this.attachmentCount = 0;
      this.attachmentName = '';
      this.attachmentSavedAt = '';
    }
  }

  // ==================== 状态派生 ====================

  /** 当前所选来源是否已有简历内容（空简历拦截） */
  private sourceReady(): boolean {
    if (this.source === 'attachment') {
      return this.attachmentCount > 0;
    }
    return this.onlineFilled;
  }

  /** 来源卡片状态行 */
  private sourceStatusText(): string {
    if (this.source === 'attachment') {
      if (this.attachmentCount > 0 && this.attachmentSavedAt.length > 0) {
        return Res.getf($r('app.string.jf_source_status_saved'), this.attachmentSavedAt);
      }
      return Res.get($r('app.string.jf_source_status_empty'));
    }
    if (this.onlineFilled && this.onlineSavedAt.length > 0) {
      return Res.getf($r('app.string.jf_source_status_saved'), this.onlineSavedAt);
    }
    return Res.get($r('app.string.jf_source_status_empty'));
  }

  /** 来源卡片主标题 */
  private sourceTitle(): string {
    if (this.source === 'attachment') {
      if (this.attachmentName.length > 0) {
        return this.attachmentName;
      }
      return Res.get($r('app.string.jf_source_attachment'));
    }
    return Res.get($r('app.string.jf_source_online'));
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) {
      return '';
    }
    try {
      const d: Date = new Date(dateStr);
      const m: number = d.getMonth() + 1;
      const day: number = d.getDate();
      return `${d.getFullYear()}-${m.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}`;
    } catch (e) {
      return dateStr.length > 10 ? dateStr.substring(0, 10) : dateStr;
    }
  }

  // ==================== 交互 ====================

  /** 切换来源：半屏弹层选择简历 */
  openSheet(): void {
    this.sheetOpen = true;
  }

  selectSource(next: string): void {
    this.source = next;
    this.sheetOpen = false;
  }

  /** 评分服务的分段切换：优化 → ResumeScorePage（优化段） */
  goOptimizeSegment(): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/ResumeScorePage',
      params: { 'segment': 'improve' as Object, 'source': this.source as Object } as Record<string, Object>
    });
  }

  /** 主按钮：确认并开始匹配 / 评分（空简历拦截） */
  confirmStart(): void {
    if (!this.sourceReady()) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_confirm_need_resume')), duration: 2500 });
      return;
    }
    if (this.service === 'score') {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/ResumeScorePage',
        params: { 'segment': 'score' as Object, 'source': this.source as Object } as Record<string, Object>
      });
    } else {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/JdMatchPage' });
    }
  }

  goOnlineResume(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/OnlineResumePage' });
  }

  goAttachmentResume(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/AttachmentResumePage' });
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：确认服务 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_confirm_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(' ')
          .fontSize(26)
          .visibility(Visibility.None)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMS,
        bottom: Spacing.SpaceSM
      })

      if (!this.isLoggedIn) {
        Column() {
          EmptyState({
            iconText: '📄',
            titleText: Res.get($r('app.string.resume_login_required')),
            descText: Res.get($r('app.string.resume_login_hint')),
            actionLabel: Res.get($r('app.string.resume_go_login')),
            onAction: () => {
              this.goLogin();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(40)
            .height(40)
            .color(Colors.HarmonyBlue)
          Text($r('app.string.home_loading'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceMS })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column() {
            // ── 标题：匹配岗位 · 在线简历 / 简历评分 · 在线简历 ──
            Text(this.service === 'score' ? Res.get($r('app.string.jf_confirm_score_title'))
              : Res.get($r('app.string.jf_confirm_match_title')))
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .width('100%')
              .margin({ top: Spacing.SpaceMS })

            // 副标题：这次使用在线简历
            Text($r('app.string.jf_confirm_subtitle'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .width('100%')
              .margin({ top: Spacing.SpaceXS })

            // ── 评分 / 优化 分段切换（仅评分服务，对标 699/707） ──
            if (this.service === 'score') {
              Row() {
                Text($r('app.string.jf_tab_score'))
                  .fontSize(Typography.FontCaption)
                  .fontWeight(Typography.WeightMedium)
                  .fontColor(Colors.TextInverse)
                  .backgroundColor(Colors.HarmonyBlue)
                  .borderRadius(Spacing.RadiusCapsule)
                  .padding({ left: Spacing.SpaceLG, right: Spacing.SpaceLG, top: 6, bottom: 6 })
                Text($r('app.string.jf_tab_optimize'))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextSecondary)
                  .backgroundColor(Colors.BgCard)
                  .borderRadius(Spacing.RadiusCapsule)
                  .padding({ left: Spacing.SpaceLG, right: Spacing.SpaceLG, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.goOptimizeSegment();
                  })
              }
              .width('100%')
              .margin({ top: Spacing.SpaceMD })
            }

            // ── 输入来源卡片 ──
            Column() {
              Text($r('app.string.jf_source_label'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextSecondary)
                .width('100%')

              Row() {
                Column() {
                  Text('📄')
                    .fontSize(24)
                }
                .width(44)
                .height(44)
                .borderRadius(Spacing.RadiusMD)
                .backgroundColor(Colors.TagBlueBg)
                .justifyContent(FlexAlign.Center)

                Column() {
                  Text(this.sourceTitle())
                    .fontSize(Typography.FontBody)
                    .fontWeight(Typography.WeightMedium)
                    .fontColor(Colors.TextPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.sourceStatusText())
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextTertiary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .margin({ top: Spacing.SpaceXS })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .margin({ left: Spacing.SpaceMD })

                Text($r('app.string.jf_btn_switch'))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.HarmonyBlue)
                  .backgroundColor(Colors.TagBlueBg)
                  .borderRadius(Spacing.RadiusCapsule)
                  .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
                  .onClick(() => {
                    this.openSheet();
                  })
              }
              .width('100%')
              .margin({ top: Spacing.SpaceSM })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(Spacing.SpaceMD)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusLG)
            .margin({ top: Spacing.SpaceML })

            // ── 主按钮：确认并开始匹配 / 确认并开始评分 ──
            Text(this.service === 'score' ? Res.get($r('app.string.jf_confirm_start_score'))
              : Res.get($r('app.string.jf_confirm_start_match')))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .height(Spacing.ButtonHeight)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: Spacing.SpaceXL })
              .onClick(() => {
                this.confirmStart();
              })

            // ── 辅助按钮：查看在线简历 / 查看附件简历 ──
            Row({ space: Spacing.SpaceMD }) {
              Text($r('app.string.jf_btn_view_online'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.HarmonyBlue)
                .backgroundColor(Colors.BgCard)
                .borderRadius(Spacing.RadiusCapsule)
                .border({ width: 1, color: Colors.HarmonyBlue })
                .height(40)
                .layoutWeight(1)
                .textAlign(TextAlign.Center)
                .onClick(() => {
                  this.goOnlineResume();
                })

              Text($r('app.string.jf_btn_view_attachment'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.HarmonyBlue)
                .backgroundColor(Colors.BgCard)
                .borderRadius(Spacing.RadiusCapsule)
                .border({ width: 1, color: Colors.HarmonyBlue })
                .height(40)
                .layoutWeight(1)
                .textAlign(TextAlign.Center)
                .onClick(() => {
                  this.goAttachmentResume();
                })
            }
            .width('100%')
            .margin({ top: Spacing.SpaceMD })
          }
          .width('100%')
          .padding({
            left: Spacing.SpaceMD,
            right: Spacing.SpaceMD,
            top: Spacing.SpaceSM,
            bottom: Spacing.SpaceXL
          })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .bindSheet($$this.sheetOpen, this.sheetBuilder(), {
          height: SheetSize.MEDIUM,
          dragBar: true
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 选择简历半屏弹层 ──
  @Builder
  sheetBuilder() {
    Column() {
      Text($r('app.string.jf_sheet_select_resume'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

      // 在线简历条目
      Row() {
        Column() {
          Text('📝')
            .fontSize(22)
        }
        .width(40)
        .height(40)
        .borderRadius(Spacing.RadiusMD)
        .backgroundColor(Colors.TagBlueBg)
        .justifyContent(FlexAlign.Center)

        Column() {
          Text($r('app.string.jf_source_online'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextPrimary)
          Text(this.onlineFilled && this.onlineSavedAt.length > 0
            ? Res.getf($r('app.string.jf_source_status_saved'), this.onlineSavedAt)
            : Res.get($r('app.string.jf_source_status_empty')))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXS })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })

        if (this.source === 'online') {
          Text('✓')
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.HarmonyBlue)
        }
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMS, bottom: Spacing.SpaceMS })
      .borderRadius(Spacing.RadiusLG)
      .backgroundColor(Colors.BgCard)
      .margin({ top: Spacing.SpaceXS })
      .onClick(() => {
        this.selectSource('online');
      })

      // 附件简历条目
      Row() {
        Column() {
          Text('📎')
            .fontSize(22)
        }
        .width(40)
        .height(40)
        .borderRadius(Spacing.RadiusMD)
        .backgroundColor(Colors.TagBlueBg)
        .justifyContent(FlexAlign.Center)

        Column() {
          Text(this.attachmentName.length > 0 ? this.attachmentName : Res.get($r('app.string.jf_source_attachment')))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.attachmentCount > 0 && this.attachmentSavedAt.length > 0
            ? Res.getf($r('app.string.jf_source_status_saved'), this.attachmentSavedAt)
            : Res.get($r('app.string.jf_source_status_empty')))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXS })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })

        if (this.source === 'attachment') {
          Text('✓')
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.HarmonyBlue)
        }
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMS, bottom: Spacing.SpaceMS })
      .borderRadius(Spacing.RadiusLG)
      .backgroundColor(Colors.BgCard)
      .margin({ top: Spacing.SpaceXS })
      .onClick(() => {
        this.selectSource('attachment');
      })

      // 提示：还没有上传附件简历
      Text($r('app.string.jf_sheet_no_attachment'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .width('100%')
        .margin({ top: Spacing.SpaceMD })

      // 取消
      Text($r('app.string.jf_btn_cancel'))
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightMedium)
        .fontColor(Colors.TextSecondary)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusCapsule)
        .border({ width: 1, color: Colors.BorderLight })
        .height(Spacing.ButtonHeight)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: Spacing.SpaceLG })
        .onClick(() => {
          this.sheetOpen = false;
        })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
    .backgroundColor(Colors.BgPage)
  }
}
