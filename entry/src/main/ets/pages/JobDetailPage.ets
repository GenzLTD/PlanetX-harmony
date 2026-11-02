/**
 * 岗位详情页
 * 接收路由参数 job_id，调用 /v1/jobs/:job_id 展示详情
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { AntiPeepGuard, canUseAntiPeep } from '../security/AntiPeepGuard';

// 岗位详情数据类型
interface JobDetail {
  id: string;
  title: string;
  company: string;
  location: string;
  salary?: string;
  tags?: string[];
  description?: string;
  requirements?: string[];
  match_score?: number;
  posted_at?: string;
  company_logo?: string;
}

interface JobDetailResponse {
  job: JobDetail;
}

@Entry
@Component
struct JobDetailPage {
  @State job: JobDetail | null = null;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State antiPeepSupported: boolean = false;
  @State antiPeepProtected: boolean = false;
  private networkAdapter: INetworkAdapter | null = null;
  private jobId: string = '';
  private antiPeepGuard: AntiPeepGuard = new AntiPeepGuard();

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    this.jobId = (params['job_id'] as string) || '';
    this.attachAntiPeepGuard();
    this.init();
  }

  aboutToDisappear(): void {
    this.antiPeepGuard.detach();
  }

  // 薪资与职位详情属敏感信息：挂载系统防窥守卫
  attachAntiPeepGuard(): void {
    this.antiPeepSupported = canUseAntiPeep();
    if (this.antiPeepSupported) {
      this.antiPeepGuard.attach(getContext(this), (active: boolean): void => {
        this.antiPeepProtected = active;
      });
    }
  }

  async init(): Promise<void> {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;

    if (!this.jobId) {
      this.errorMsg = '缺少岗位ID';
      this.isLoading = false;
      return;
    }

    try {
      const response: ApiResponse<JobDetailResponse> =
        await this.networkAdapter.get<JobDetailResponse>(`/v1/jobs/${this.jobId}`);
      if (response.success && response.data) {
        this.job = response.data.job;
      } else {
        this.errorMsg = response.error?.message || '加载失败';
      }
    } catch (e) {
      const msg = (e instanceof Error) ? e.message : '网络请求失败';
      this.errorMsg = msg;
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      // 顶部导航栏
      Row() {
        Button({ type: ButtonType.Circle }) {
          Text('←').fontSize(20)
        }
        .width(36).height(36)
        .backgroundColor(Color.Transparent)
        .onClick(() => router.back())

        Text('岗位详情')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        // 占位保持居中
        Row().width(36).height(36)
      }
      .width('100%')
      .height(48)
      .padding({ left: 12, right: 12 })

      // 防窥状态指示
      this.buildPrivacyBanner()

      // 加载态
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(36).height(36).color($r('app.color.harmony_blue'))
          Text('加载中...').fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      // 错误态
      else if (this.errorMsg && !this.job) {
        Column() {
          Text('😵').fontSize(48)
          Text(this.errorMsg).fontSize(15).fontColor('#6B7280').margin({ top: 12 })
          Button('重试').margin({ top: 16 }).onClick(() => {
            this.isLoading = true;
            this.errorMsg = '';
            this.init();
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      // 正常态
      else if (this.job) {
        Scroll() {
          Column() {
            this.buildJobCard()
            this.buildDescription()
          }
          .padding(20)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)

        this.buildBottomBar()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F9FAFB')
  }

  @Builder
  buildPrivacyBanner() {
    if (this.antiPeepSupported) {
      Row() {
        Text(this.antiPeepProtected ? '🔒 防窥保护已开启' : '🛡 防窥保护待命中')
          .fontSize(11)
          .fontColor(this.antiPeepProtected ? '#22C55E' : '#9CA3AF')
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#F9FAFB')
    }
  }

  @Builder
  buildJobCard() {
    Column() {
      Row() {
        // Logo 占位
        Row() {
          Text((this.job!.company || '?').charAt(0))
            .fontSize(24).fontColor('#FFFFFF')
        }
        .width(48).height(48)
        .borderRadius(12)
        .backgroundColor($r('app.color.harmony_blue'))
        .justifyContent(FlexAlign.Center)

        Column() {
          Text(this.job!.title)
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2937')
          Text(this.job!.company)
            .fontSize(14).fontColor('#6B7280').margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
        .layoutWeight(1)

        if (this.job!.match_score) {
          Text(`${this.job!.match_score}%`)
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#10B981')
        }
      }

      Row() {
        Text(`📍 ${this.job!.location}`).fontSize(13).fontColor('#9CA3AF')
        if (this.job!.salary) {
          Text(`💰 ${this.job!.salary}`).fontSize(13).fontColor('#9CA3AF').margin({ left: 16 })
        }
        if (this.job!.posted_at) {
          Text(`📅 ${this.job!.posted_at}`).fontSize(13).fontColor('#9CA3AF').margin({ left: 16 })
        }
      }
      .margin({ top: 16 })
      .width('100%')

      if (this.job!.tags && this.job!.tags.length > 0) {
        Row() {
          ForEach(this.job!.tags, (tag: string) => {
            Text(tag)
              .fontSize(12)
              .fontColor($r('app.color.harmony_blue'))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .backgroundColor('#EEF2FF')
              .borderRadius(8)
          }, (tag: string) => tag)
        }
        .margin({ top: 14 })
      }
    }
    .width('100%')
    .padding(20)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
  }

  @Builder
  buildDescription() {
    Column() {
      Text('职位描述')
        .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2937')

      if (this.job!.description) {
        Text(this.job!.description)
          .fontSize(14).fontColor('#4B5563').lineHeight(22).margin({ top: 10 })
      }

      if (this.job!.requirements && this.job!.requirements.length > 0) {
        Text('任职要求')
          .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1F2937')
          .margin({ top: 20 })

        Column() {
          ForEach(this.job!.requirements, (req: string, idx: number) => {
            Row() {
              Text(`${idx + 1}. ${req}`)
                .fontSize(14).fontColor('#4B5563').lineHeight(22)
            }
            .margin({ top: 6 })
          })
        }
        .margin({ top: 8 })
      }
    }
    .width('100%')
    .padding(20)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .margin({ top: 16 })
  }

  @Builder
  buildBottomBar() {
    Row() {
      Button('❤ 收藏')
        .fontSize(14)
        .backgroundColor('#F3F4F6')
        .fontColor('#374151')
        .borderRadius(12)
        .height(44)
        .width(100)

      Button('立即投递')
        .fontSize(15).fontWeight(FontWeight.Bold)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .layoutWeight(1)
        .margin({ left: 12 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 8, color: '#00000010', offsetY: -2 })
  }
}
