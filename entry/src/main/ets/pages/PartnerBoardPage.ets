/**
 * 合伙人看板。只读 GET /v1/job-posts。
 * 免费档 forbidden 时沿用付费关闭说明。不提供发布、候选人和例子职位。
 */
import { router } from '@kit.ArkUI';
import { Res } from '../common/Res';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';

interface JobPostRaw {
  id: string;
  title: string;
  company: string;
  status: string;
}

interface JobPostListBody {
  job_posts: JobPostRaw[];
  count: number;
  limit?: number;
}

interface JobPostRow {
  id: string;
  title: string;
  company: string;
  statusLabel: string;
}

@Entry
@Component
struct PartnerBoardPage {
  @State phase: string = 'loading';
  @State summary: string = '';
  @State errorMsg: string = '';
  @State posts: JobPostRow[] = [];
  private networkAdapter: INetworkAdapter | null = null;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.loadPosts();
  }

  statusText(status: string): string {
    if (status === 'active') {
      return Res.get($r('app.string.pboard_status_active'));
    }
    if (status === 'closed') {
      return Res.get($r('app.string.pboard_status_closed'));
    }
    if (status === 'draft') {
      return Res.get($r('app.string.pboard_status_draft'));
    }
    return '';
  }

  async loadPosts(): Promise<void> {
    this.phase = 'loading';
    this.errorMsg = '';
    this.posts = [];
    if (!this.networkAdapter) {
      this.phase = 'error';
      this.errorMsg = Res.get($r('app.string.pboard_load_failed'));
      return;
    }
    const response: ApiResponse<JobPostListBody> =
      await this.networkAdapter.get<JobPostListBody>('/v1/job-posts');
    if (response.success && response.data) {
      const body: JobPostListBody = response.data;
      const incoming: JobPostRaw[] = body.job_posts || [];
      const mapped: JobPostRow[] = [];
      for (let i = 0; i < incoming.length; i++) {
        const raw: JobPostRaw = incoming[i];
        const id: string = raw.id || '';
        if (id.length === 0) {
          continue;
        }
        const titleRaw: string = (raw.title || '').trim();
        const row: JobPostRow = {
          id: id,
          title: titleRaw.length > 0 ? titleRaw : Res.get($r('app.string.pboard_unnamed_job')),
          company: (raw.company || '').trim(),
          statusLabel: this.statusText(raw.status || '')
        };
        mapped.push(row);
      }
      const count: number = typeof body.count === 'number' ? body.count : mapped.length;
      if (typeof body.limit === 'number') {
        this.summary = Res.getf($r('app.string.pboard_summary_with_limit'), count.toString(), body.limit.toString());
      } else {
        this.summary = Res.getf($r('app.string.pboard_summary'), count.toString());
      }
      this.posts = mapped;
      this.phase = 'ready';
      return;
    }
    const code: string = response.error ? response.error.code : '';
    if (code === 'forbidden') {
      this.phase = 'forbidden';
      return;
    }
    this.phase = 'error';
    this.errorMsg = response.error ? response.error.message : Res.get($r('app.string.pboard_load_failed'));
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.pboard_back'))
          .fontSize(15)
          .fontColor('#6B3FA0')
          .onClick(() => {
            router.back();
          })
        Blank()
        Text($r('app.string.pboard_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1F2937')
        Blank()
        Row().width(56)
      }
      .width('100%')
      .height(48)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')

      if (this.phase === 'loading') {
        Column() {
          LoadingProgress().width(36).height(36)
          Text($r('app.string.pboard_loading')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.phase === 'forbidden') {
        Column() {
          Text($r('app.string.pboard_forbidden_title'))
            .fontSize(16)
            .fontColor('#6B7280')
            .width('100%')
          Text($r('app.string.pboard_forbidden_desc'))
            .fontSize(14)
            .fontColor('#6B7280')
            .margin({ top: 12 })
            .width('100%')
          Text($r('app.string.pboard_forbidden_hint'))
            .fontSize(14)
            .fontColor('#374151')
            .margin({ top: 16 })
            .padding(16)
            .backgroundColor('#FFFFFF')
            .borderRadius(14)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(20)
        .layoutWeight(1)
      } else if (this.phase === 'error') {
        Text(this.errorMsg)
          .fontSize(14)
          .fontColor('#F59E0B')
          .padding(20)
      } else {
        Scroll() {
          Column() {
            Text(this.summary)
              .fontSize(14)
              .fontColor('#6B7280')
              .width('100%')
            if (this.posts.length === 0) {
              Text($r('app.string.pboard_empty'))
                .fontSize(15)
                .fontColor('#374151')
                .width('100%')
                .padding(16)
                .margin({ top: 12 })
                .backgroundColor('#FFFFFF')
                .borderRadius(14)
            }
            if (this.posts.length > 0) {
              ForEach(this.posts, (post: JobPostRow) => {
                Column() {
                  Text(post.title)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#1F2937')
                    .width('100%')
                  if (post.company.length > 0) {
                    Text(post.company)
                      .fontSize(13)
                      .fontColor('#6B7280')
                      .margin({ top: 4 })
                      .width('100%')
                  }
                  if (post.statusLabel.length > 0) {
                    Text(post.statusLabel)
                      .fontSize(12)
                      .fontColor('#10B981')
                      .margin({ top: 6 })
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
                .padding(16)
                .margin({ top: 12 })
                .backgroundColor('#FFFFFF')
                .borderRadius(14)
              }, (post: JobPostRow) => post.id)
            }
            Text($r('app.string.pboard_footer_note'))
              .fontSize(12)
              .fontColor('#9CA3AF')
              .margin({ top: 16 })
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(20)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }
}
