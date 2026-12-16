/**
 * Job合伙人仪表盘 — 对接 /v1/job-posts 后端
 *
 * 端点清单：
 *   GET    /v1/job-posts          ✅ 列表 → response.job_posts[]
 *   POST   /v1/job-posts          ✅ 发布
 *   PUT    /v1/job-posts/:id      ✅ 编辑
 *   DELETE /v1/job-posts/:id      ✅ 删除
 *   GET    /v1/job-posts/:id/matches ✅ 匹配候选人 → response.matches[].candidate
 *
 * 注意：
 *   - GET /v1/job-posts/:id 不存在于后端，需从列表 result 中 find() 取详情
 *   - 候选人数量在 /matches 接口的 response.total 中，不在 job_post 对象里
 *   - 后端字段：id, title, company, description, requirements, status,
 *     user_id, created_at, updated_at
 */

import { Res } from '../common/Res';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter, INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';

// ---- 数据类型 ----

/** 后端 /v1/job-posts 实际返回字段 */
interface PartnerJob {
  id: string;
  title: string;
  company: string;
  description?: string;
  requirements?: string[];
  status: string;       // active | paused | closed
  user_id?: string;
  created_at: string;
  updated_at?: string;
}

@Entry
@Component
struct PartnerDashboardPage {
  @State userName: string = '';
  @State userTier: string = 'free';
  @State jobs: PartnerJob[] = [];
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State isLoggedIn: boolean = false;
  @State isFreeUser: boolean = true;

  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  // ==================== 派生统计 ====================

  calcActiveCount(): number {
    return this.jobs.filter(j => j.status === 'active').length;
  }

  /** TODO: 候选人总数需调 /matches 接口，当前返回 0 占位 */
  calcTotalCandidates(): number {
    return 0;
  }

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    this.init();
  }

  async init(): Promise<void> {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.authAdapter = adapters.auth;
    this.networkAdapter = adapters.network;

    if (this.authAdapter) {
      this.isLoggedIn = await this.authAdapter.isLoggedIn();
      if (this.isLoggedIn) {
        const curUser = await this.authAdapter.getCurrentUser();
        if (curUser && curUser.user) {
          const userObj: Record<string, Object> = curUser.user;
          this.userName = (userObj['name'] as string) || (userObj['email'] as string) || Res.get($r('app.string.pdash_default_name'));
          this.userTier = (userObj['tier'] as string) || 'free';
          this.isFreeUser = (this.userTier === 'free');
        }
      }
    }

    if (this.isFreeUser) {
      this.isLoading = false;
      return; // free 用户不调接口，直接展示升级引导
    }

    await this.loadData();
  }

  // ==================== 数据加载 — /v1/job-posts ====================

  async loadData(): Promise<void> {
    this.isLoading = true;
    this.errorMsg = '';

    if (!this.networkAdapter) {
      this.isLoading = false;
      return;
    }

    try {
      const response: ApiResponse<Record<string, Object>> =
        await this.networkAdapter.get<Record<string, Object>>('/v1/job-posts', {
          'page': 1 as Object,
          'size': 20 as Object
        });

      if (response.success && response.data) {
        // 后端实际 key: response.data.job_posts[]
        const rawItems = response.data['job_posts'] as Array<Record<string, Object>> || [];
        const mapped: PartnerJob[] = [];
        for (let i = 0; i < rawItems.length; i++) {
          const item: Record<string, Object> = rawItems[i];
          mapped.push({
            id: (item['id'] as string) || '',
            title: (item['title'] as string) || '',
            company: (item['company'] as string) || '',
            description: (item['description'] as string) || undefined,
            requirements: (item['requirements'] as string[]) || undefined,
            status: (item['status'] as string) || 'active',
            user_id: (item['user_id'] as string) || undefined,
            created_at: (item['created_at'] as string) || '',
            updated_at: (item['updated_at'] as string) || undefined
          } as PartnerJob);
        }
        this.jobs = mapped;
      }
    } catch (_e) {
      this.errorMsg = Res.get($r('app.string.pdash_load_error_retry'));
      // Mock fallback
      const m1: PartnerJob = { id: '1', title: '前端开发工程师', company: '示例公司', status: 'active', created_at: '2026-07-01' };
      const m2: PartnerJob = { id: '2', title: '产品经理', company: '示例公司', status: 'active', created_at: '2026-07-05' };
      const m3: PartnerJob = { id: '3', title: 'UI 设计师', company: '示例公司', status: 'paused', created_at: '2026-06-20' };
      this.jobs = [m1, m2, m3];
    }

    this.isLoading = false;
  }

  // ==================== 操作 ====================

  goJobDetail(jobId: string): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/JobDetailPage',
      params: { 'job_id': jobId as Object } as Record<string, Object>
    });
  }

  goCandidates(jobId: string): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/CandidateListPage',
      params: { 'job_id': jobId as Object } as Record<string, Object>
    });
  }

  goCreateJob(): void {
    if (this.isFreeUser) {
      return;
    }
    this.getUIContext().getRouter().pushUrl({ url: 'pages/JobManagePage' });
  }

  getStatusLabel(status: string): string {
    if (status === 'active') return Res.get($r('app.string.pdash_status_active'));
    if (status === 'paused') return Res.get($r('app.string.pdash_status_paused'));
    return Res.get($r('app.string.pdash_status_closed'));
  }

  getStatusColor(status: string): string {
    if (status === 'active') return '#10B981';
    if (status === 'paused') return '#F59E0B';
    return '#6B7280';
  }

  getTierLabel(): string {
    if (this.userTier === 'pro') return Res.get($r('app.string.pdash_tier_pro'));
    if (this.userTier === 'supporter') return Res.get($r('app.string.pdash_tier_supporter'));
    return '';
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // 顶部标题
      Row() {
        Text($r('app.string.pdash_title'))
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.harmony_blue'))
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 8 })
      .backgroundColor('#ffffff')

      // 加载态
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40).color($r('app.color.harmony_blue'))
          Text($r('app.string.pdash_loading')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isFreeUser) {
        // Free 用户 — 升级引导
        this.buildUpgradeGuide()
      } else {
        // 错误提示
        if (this.errorMsg.length > 0) {
          Row() {
            Text(this.errorMsg)
              .fontSize(13)
              .fontColor('#EF4444')
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 8, bottom: 4 })
          .onClick(() => this.loadData())
        }

        // 数据概览卡片
        this.buildOverviewCard()

        // 职位列表标题 + 发布按钮
        Row() {
          Text($r('app.string.pdash_my_jobs'))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')

          Blank()

          Button($r('app.string.pdash_publish_job'))
            .fontSize(13)
            .backgroundColor($r('app.color.harmony_blue'))
            .borderRadius(20)
            .height(34)
            .padding({ left: 16, right: 16 })
            .onClick(() => this.goCreateJob())
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 16, bottom: 10 })

        // 职位列表
        if (this.jobs.length > 0) {
          List() {
            ForEach(this.jobs, (job: PartnerJob) => {
              ListItem() {
                this.buildJobCard(job)
              }
              .margin({ bottom: 12 })
            })
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 16, right: 16 })
        } else {
          Column() {
            Text('📭').fontSize(48)
            Text($r('app.string.pdash_no_jobs')).fontSize(15).fontColor('#9CA3AF').margin({ top: 8 })
            Button($r('app.string.pdash_post_first_job'))
              .fontSize(14)
              .backgroundColor($r('app.color.harmony_blue'))
              .borderRadius(20)
              .height(40)
              .margin({ top: 16 })
              .onClick(() => this.goCreateJob())
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildOverviewCard() {
    Column() {
      Row() {
        Column() {
          Text(this.userName)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')

          Text(this.getTierLabel())
            .fontSize(12)
            .fontColor($r('app.color.harmony_blue'))
            .backgroundColor('#EEF2FF')
            .borderRadius(4)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            .margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      // 统计数据
      Row() {
        Column() {
          Text(this.jobs.length.toString())
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.harmony_blue'))
          Text($r('app.string.pdash_stat_published'))
            .fontSize(12)
            .fontColor('#6B7280')
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Center)
        .layoutWeight(1)

        // 分割线
        Column()
          .width(1)
          .height(40)
          .backgroundColor('#E5E7EB')

        Column() {
          Text(this.calcTotalCandidates().toString())
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#10B981')
          Text($r('app.string.pdash_stat_candidates'))
            .fontSize(12)
            .fontColor('#6B7280')
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Center)
        .layoutWeight(1)

        Column()
          .width(1)
          .height(40)
          .backgroundColor('#E5E7EB')

        Column() {
          Text(this.calcActiveCount().toString())
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#F59E0B')
          Text($r('app.string.pdash_stat_active'))
            .fontSize(12)
            .fontColor('#6B7280')
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Center)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 20 })
    }
    .width('100%')
    .padding(20)
    .backgroundColor('#ffffff')
    .borderRadius(14)
    .margin({ left: 16, right: 16, top: 14 })
  }

  @Builder
  buildJobCard(job: PartnerJob) {
    Column() {
      Row() {
        Column() {
          Text(job.title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2937')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Row() {
            Text(job.company)
              .fontSize(12)
              .fontColor('#9CA3AF')

            Text(this.getStatusLabel(job.status))
              .fontSize(11)
              .fontColor(this.getStatusColor(job.status))
              .backgroundColor(this.getStatusColor(job.status) + '18')
              .borderRadius(4)
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .margin({ left: 8 })
          }
          .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        // 候选人入口
        Text('👥')
          .fontSize(20)
          .onClick(() => this.goCandidates(job.id))
      }
      .width('100%')

      // 快捷操作行
      Row() {
        Text($r('app.string.pdash_view_candidates'))
          .fontSize(13)
          .fontColor($r('app.color.harmony_blue'))
          .onClick(() => this.goCandidates(job.id))

        Blank()

        Text($r('app.string.pdash_edit'))
          .fontSize(13)
          .fontColor('#3B82F6')
      }
      .width('100%')
      .margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#ffffff')
    .borderRadius(12)
  }

  @Builder
  buildUpgradeGuide() {
    Column() {
      Scroll() {
        Column() {
          // 顶部引导
          Text('🚀')
            .fontSize(56)
            .margin({ top: 32 })

          Text($r('app.string.pdash_upgrade_title'))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')
            .margin({ top: 16 })

          Text($r('app.string.pdash_upgrade_subtitle'))
            .fontSize(14)
            .fontColor('#6B7280')
            .margin({ top: 8 })

          // 功能对比
          Column() {
            this.buildFeatureRow('📝', $r('app.string.pdash_feature_post'), $r('app.string.pdash_tag_supporter_up'))
            this.buildFeatureRow('👥', $r('app.string.pdash_feature_candidates'), $r('app.string.pdash_tag_supporter_up'))
            this.buildFeatureRow('📊', $r('app.string.pdash_feature_analytics'), $r('app.string.pdash_tag_pro_only'))
            this.buildFeatureRow('🔔', $r('app.string.pdash_feature_notify'), $r('app.string.pdash_tag_pro_only'))
            this.buildFeatureRow('📈', $r('app.string.pdash_feature_saas'), $r('app.string.pdash_tag_contact'))
          }
          .width('100%')
          .padding(20)
          .backgroundColor('#ffffff')
          .borderRadius(14)
          .margin({ top: 24, left: 20, right: 20 })

          // CTA 按钮
          Button($r('app.string.pdash_upgrade_cta'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .backgroundColor($r('app.color.harmony_blue'))
            .borderRadius(12)
            .height(48)
            .width('100%')
            .margin({ top: 24 })

          Button($r('app.string.pdash_enterprise_cta'))
            .fontSize(14)
            .fontColor($r('app.color.harmony_blue'))
            .backgroundColor('#EEF2FF')
            .borderRadius(12)
            .height(44)
            .width('100%')
            .margin({ top: 12 })
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 40 })
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildFeatureRow(icon: string, label: Resource, tag: Resource) {
    Row() {
      Text(icon).fontSize(20)
      Text(label)
        .fontSize(15)
        .fontColor('#374151')
        .margin({ left: 10 })
        .layoutWeight(1)
      Text(tag)
        .fontSize(11)
        .fontColor($r('app.color.harmony_blue'))
        .backgroundColor('#EEF2FF')
        .borderRadius(4)
        .padding({ left: 8, right: 8, top: 2, bottom: 2 })
    }
    .width('100%')
    .height(44)
    .border({ width: { bottom: 0.5 }, color: '#F3F4F6' })
    .padding({ left: 4, right: 4 })
  }
}
