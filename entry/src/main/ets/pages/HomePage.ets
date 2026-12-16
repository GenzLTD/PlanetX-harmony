/**
 * 星途 — 职位库 GET /v1/jobs/list，简历从这里进入。
 * 失败时只显示错误，不塞例子职位。
 */
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { AppTabBar } from '../components/AppTabBar';

// 岗位数据类型
interface JobItem {
  id: string;
  title: string;
  company: string;
  location: string;
  salary?: string;
  salary_range?: string;
  tags?: string[];
  match_score?: number;
}

interface JobListResponse {
  jobs: JobItem[];
  total: number;
}

interface PaginationParams {
  page: number;
  size: number;
}

@Entry
@Component
struct HomePage {
  @State jobs: JobItem[] = [];
  @State isLoading: boolean = true;
  @State errorMsg: string = '';

  private networkAdapter: INetworkAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
  }

  /** onPageShow 在首次进入与返回时都会触发 */
  onPageShow(): void {
    this.init();
  }

  async init(): Promise<void> {
    this.isLoading = true;
    this.errorMsg = '';

    try {
      await this.loadJobs();
    } catch (_e) {
      this.errorMsg = Res.get($r('app.string.home_error_load_retry'));
    } finally {
      this.isLoading = false;
    }
  }

  // ==================== 数据加载 ====================

  async loadJobs(): Promise<void> {
    this.isLoading = true;
    this.errorMsg = '';

    if (!this.networkAdapter) {
      this.jobs = [];
      this.errorMsg = Res.get($r('app.string.home_error_load_failed'));
      this.isLoading = false;
      return;
    }

    const response: ApiResponse<JobListResponse> =
      await this.networkAdapter.get<JobListResponse>('/v1/jobs/list');

    if (response.success && response.data && response.data.jobs) {
      const incoming: JobItem[] = response.data.jobs;
      const mapped: JobItem[] = [];
      for (let i = 0; i < incoming.length; i++) {
        const job: JobItem = incoming[i];
        const salaryText: string = job.salary && job.salary.length > 0 ? job.salary : (job.salary_range || '');
        const row: JobItem = {
          id: job.id || '',
          title: job.title || Res.get($r('app.string.home_job_unnamed')),
          company: job.company || '',
          location: job.location || '',
          salary: salaryText,
          tags: job.tags,
          match_score: job.match_score
        };
        if (row.id.length > 0) {
          mapped.push(row);
        }
      }
      this.jobs = mapped;
      this.errorMsg = '';
    } else {
      this.jobs = [];
      this.errorMsg = response.error ? response.error.message : Res.get($r('app.string.home_error_load_failed'));
    }
    this.isLoading = false;
  }

  // ==================== 导航 ====================

  goJobDetail(jobId: string): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/JobDetailPage',
      params: { 'job_id': jobId as Object } as Record<string, Object>
    });
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      Row() {
        Text('PlanetX')
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)

        Text($r('app.string.home_badge_assessment'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.Brand)
          .backgroundColor(Colors.TagBrandBg)
          .borderRadius(Spacing.RadiusSM)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .margin({ left: Spacing.SpaceSM })
      }
      .width('100%')
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMS,
        bottom: Spacing.SpaceSM
      })
      .backgroundColor(Colors.BgCard)

      Column() {
        Text($r('app.string.home_title'))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(Typography.LineSubtitle)

        Text($r('app.string.home_subtitle'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .lineHeight(Typography.LineBody)
          .margin({ top: Spacing.SpaceXS })

        Row({ space: Spacing.SpaceSM }) {
          Button($r('app.string.home_btn_resume'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.Brand)
            .borderRadius(Spacing.RadiusCapsule)
            .height(36)
            .padding({ left: Spacing.SpaceLG, right: Spacing.SpaceLG })
            .onClick(() => {
              this.getUIContext().getRouter().pushUrl({ url: 'pages/ResumePage' });
            })

          Button($r('app.string.home_btn_jd_match'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.Brand)
            .backgroundColor(Colors.TagBrandBg)
            .borderRadius(Spacing.RadiusCapsule)
            .height(36)
            .padding({ left: Spacing.SpaceLG, right: Spacing.SpaceLG })
            .onClick(() => {
              this.getUIContext().getRouter().pushUrl({ url: 'pages/JdMatchPage' });
            })
        }
        .margin({ top: Spacing.SpaceMS })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMD,
        bottom: Spacing.SpaceMD
      })
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceSM })
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)

      if (this.isLoading) {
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
      }

      if (this.errorMsg.length > 0) {
        Text(this.errorMsg)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.Warning)
          .padding({ left: Spacing.SpaceML, top: Spacing.SpaceSM })
      }

      if (!this.isLoading && this.jobs.length === 0 && this.errorMsg.length === 0) {
        Text($r('app.string.home_empty_hint'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .padding({ left: Spacing.SpaceML, top: Spacing.SpaceSM })
      }

      if (!this.isLoading) {
        Row() {
          Text($r('app.string.home_section_jobs'))
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
        }
        .width('100%')
        .padding({
          left: Spacing.SpaceML,
          right: Spacing.SpaceML,
          top: Spacing.SpaceMD,
          bottom: Spacing.SpaceSM
        })
      }

      if (!this.isLoading && this.jobs.length > 0) {
        List() {
          ForEach(this.jobs, (job: JobItem) => {
            ListItem() {
              Column() {
                Row() {
                  Column() {
                    Text(job.title)
                      .fontSize(Typography.FontTitle)
                      .fontWeight(Typography.WeightBold)
                      .fontColor(Colors.TextPrimary)
                      .lineHeight(Typography.LineTitle)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })

                    Text(job.company + '  ·  ' + job.location)
                      .fontSize(Typography.FontCaption)
                      .fontColor(Colors.TextTertiary)
                      .margin({ top: Spacing.SpaceXS })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  if (job.match_score) {
                    Text(job.match_score.toString() + '%')
                      .fontSize(Typography.FontSubtitle)
                      .fontWeight(Typography.WeightBold)
                      .fontColor(Colors.HarmonyBlue)
                  }
                }
                .width('100%')

                if (job.salary) {
                  Text(job.salary)
                    .fontSize(Typography.FontBody)
                    .fontColor(Colors.Brand)
                    .fontWeight(Typography.WeightMedium)
                    .margin({ top: Spacing.SpaceSM })
                }

                if (job.tags && job.tags.length > 0) {
                  Row() {
                    ForEach(job.tags, (tag: string) => {
                      Text(tag)
                        .fontSize(Typography.FontSmall)
                        .fontColor(Colors.HarmonyBlue)
                        .backgroundColor(Colors.TagBlueBg)
                        .borderRadius(Spacing.RadiusSM)
                        .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                        .margin({ right: 6 })
                    })
                  }
                  .width('100%')
                  .margin({ top: Spacing.SpaceSM })
                }
              }
              .width('100%')
              .padding(Spacing.SpaceMD)
              .backgroundColor(Colors.BgCard)
              .borderRadius(Spacing.RadiusLG)
            }
            .margin({ bottom: Spacing.SpaceMS })
            .onClick(() => this.goJobDetail(job.id))
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
      }

      AppTabBar({ current: 'career' })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

}
