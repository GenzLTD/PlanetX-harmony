/**
 * 个人服务记录页（对标 706）
 *
 * GET /v1/service-records → 匹配/评分/优化/预约记录倒序列表 + 空状态
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { SERVICE_RECORDS } from '../shared-core/api/endpoints';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface RecordRaw {
  id?: string;
  record_type?: string;
  summary?: string;
  created_at?: string;
}

interface RecordListRawResp {
  records?: RecordRaw[];
  total?: number;
}

// ── 页内模型 ──

interface RecordRow {
  id: string;
  recordType: string;
  summary: string;
  createdAt: string;
}

@Entry
@Component
struct ServiceRecordsPage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State rows: RecordRow[] = [];

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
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
    this.loadList();
  }

  // ==================== 数据加载 ====================

  async loadList(): Promise<void> {
    if (this.networkAdapter === null) {
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    try {
      const resp: ApiResponse<RecordListRawResp> =
        await this.networkAdapter.get<RecordListRawResp>(SERVICE_RECORDS.LIST);
      if (resp.success && resp.data && resp.data.records) {
        const rows: RecordRow[] = [];
        const rawList: RecordRaw[] = resp.data.records;
        for (let i = 0; i < rawList.length; i++) {
          const r: RecordRaw = rawList[i];
          rows.push({
            id: r.id ? r.id : '',
            recordType: r.record_type ? r.record_type : '',
            summary: r.summary ? r.summary : '',
            createdAt: r.created_at ? r.created_at : ''
          });
        }
        this.rows = rows;
      } else {
        this.rows = [];
      }
    } catch (e) {
      this.rows = [];
    } finally {
      this.isLoading = false;
    }
  }

  // ==================== 展示辅助 ====================

  /** 记录类型中文标签 */
  private typeLabel(recordType: string): string {
    if (recordType === 'match') {
      return Res.get($r('app.string.jf_record_type_match'));
    }
    if (recordType === 'score') {
      return Res.get($r('app.string.jf_record_type_score'));
    }
    if (recordType === 'improve') {
      return Res.get($r('app.string.jf_record_type_improve'));
    }
    if (recordType === 'appointment') {
      return Res.get($r('app.string.jf_record_type_appointment'));
    }
    return recordType;
  }

  /** 记录类型图标 */
  private typeIcon(recordType: string): string {
    if (recordType === 'match') {
      return '🎯';
    }
    if (recordType === 'score') {
      return '📊';
    }
    if (recordType === 'improve') {
      return '✨';
    }
    if (recordType === 'appointment') {
      return '📅';
    }
    return '📄';
  }

  private formatDateTime(dateStr: string): string {
    if (!dateStr) {
      return '';
    }
    try {
      const d: Date = new Date(dateStr.replace(' ', 'T'));
      const m: number = d.getMonth() + 1;
      const day: number = d.getDate();
      const hh: number = d.getHours();
      const mm: number = d.getMinutes();
      return `${d.getFullYear()}-${m.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')} ` +
        `${hh.toString().padStart(2, '0')}:${mm.toString().padStart(2, '0')}`;
    } catch (e) {
      return dateStr;
    }
  }

  // ==================== 导航 ====================

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：个人服务记录 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_records_title'))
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
            iconText: '📋',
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
      } else if (this.rows.length === 0) {
        Column() {
          EmptyState({
            iconText: '📋',
            titleText: Res.get($r('app.string.jf_records_empty')),
            actionLabel: Res.get($r('app.string.jf_menu_jobs')),
            onAction: () => {
              this.getUIContext().getRouter().pushUrl({ url: 'pages/JobFairJobsPage' });
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // ── 记录倒序列表 ──
        Scroll() {
          Column() {
            ForEach(this.rows, (row: RecordRow) => {
              Row() {
                Column() {
                  Text(this.typeIcon(row.recordType))
                    .fontSize(22)
                }
                .width(44)
                .height(44)
                .borderRadius(Spacing.RadiusMD)
                .backgroundColor(Colors.TagBlueBg)
                .justifyContent(FlexAlign.Center)

                Column() {
                  Text(this.typeLabel(row.recordType))
                    .fontSize(Typography.FontBody)
                    .fontWeight(Typography.WeightMedium)
                    .fontColor(Colors.TextPrimary)
                  if (row.summary.length > 0) {
                    Text(row.summary)
                      .fontSize(Typography.FontCaption)
                      .fontColor(Colors.TextSecondary)
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .margin({ top: Spacing.SpaceXS })
                  }
                  if (this.formatDateTime(row.createdAt).length > 0) {
                    Text(this.formatDateTime(row.createdAt))
                      .fontSize(Typography.FontSmall)
                      .fontColor(Colors.TextTertiary)
                      .margin({ top: Spacing.SpaceXS })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .margin({ left: Spacing.SpaceMD })
              }
              .width('100%')
              .padding(Spacing.SpaceMD)
              .backgroundColor(Colors.BgCard)
              .borderRadius(Spacing.RadiusLG)
              .margin({ bottom: Spacing.SpaceMS })
            }, (row: RecordRow) => row.id)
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
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
