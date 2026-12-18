/**
 * 招聘会岗位列表（对标 705）。从母舰专区进入，不是星途 Tab。
 *
 * GET  /v1/jobs/list              → 全量岗位（attendance 筛选 + 计数 + 分页）
 * GET  /v1/jobs/search            → 关键词搜索
 * GET  /v1/companies/{id}/jobs    → 企业岗位联动（company 模式，T016 入口）
 * POST /v1/favorites              → 收藏切换（未登录引导登录）
 * POST /v1/application            → 投递（复用既有端点；无简历引导、重复投递提示）
 * 失败降级：错误态 + 重试，不白屏。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { JobFairConsent } from '../common/JobFairConsent';
import { FilterChips } from '../components/FilterChips';
import { EmptyState } from '../components/EmptyState';
import { JobCard } from '../components/JobCard';
import type {
  JfJobItem,
  JfFavoriteToggleBody,
  JfFavoriteToggleResp,
  JfApplicationBody,
  JfApplicationResp
} from '../common/JobFairModels';
import { JOBS, COMPANIES, FAVORITES, APPLICATION, RESUME } from '../shared-core/api/endpoints';
import type { ResumeListResponse } from '../shared-core/types/resume';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface JobRawRow {
  id: string;
  title: string;
  company: string;
  location?: string;
  salary?: string;
  salary_range?: string;
  tags?: string[];
  description?: string;
  requirements?: string[];
  attendance?: string;
  boothNo?: string;
  booth_no?: string;
  companyId?: string;
  company_id?: string;
  favorite?: boolean;
  applied?: boolean;
}

interface CountsRaw {
  online_offline?: number;
  online_only?: number;
}

interface JobListRawResp {
  jobs?: JobRawRow[];
  counts?: CountsRaw;
  total?: number;
  page?: number;
  page_size?: number;
  has_more?: boolean;
}

/** 每页条数 */
const PAGE_SIZE = 20;

@Entry
@Component
struct JobFairJobsPage {
  @State jobRows: JfJobItem[] = [];
  @State countsOnlineOffline: number = 0;
  @State countsOnlineOnly: number = 0;
  @State selectedAttendance: string = 'online_offline';
  @State isLoading: boolean = true;
  @State isLoadingMore: boolean = false;
  @State hasMore: boolean = false;
  @State errorMsg: string = '';
  @State keyword: string = '';
  @State isLoggedIn: boolean = false;
  /** 企业岗位联动模式（CompanyListPage 带入 company_id/company_name） */
  @State companyFilterName: string = '';

  private companyFilterId: string = '';
  private pageNum: number = 1;
  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;

    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      const cid = params['company_id'] as string;
      const cname = params['company_name'] as string;
      if (typeof cid === 'string') {
        this.companyFilterId = cid;
      }
      if (typeof cname === 'string') {
        this.companyFilterName = cname;
      }
    }
  }

  /** onPageShow 在首次进入 + 返回（登录/详情返回）时都会触发，刷新收藏/投递状态位 */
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
    this.loadJobs(true);
  }

  // ==================== 数据加载 ====================

  async loadJobs(reset: boolean): Promise<void> {
    if (this.networkAdapter === null) {
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    if (reset) {
      this.pageNum = 1;
      this.isLoading = true;
      this.errorMsg = '';
    } else {
      if (this.isLoadingMore || !this.hasMore) {
        return;
      }
      this.pageNum = this.pageNum + 1;
      this.isLoadingMore = true;
    }

    const params: Record<string, Object> = {
      'scene': 'jobfair',
      'attendance': this.selectedAttendance,
      'page': this.pageNum,
      'page_size': PAGE_SIZE
    };
    const kw: string = this.keyword.trim();
    let url: string = JOBS.LIST;
    if (this.companyFilterId.length > 0) {
      url = COMPANIES.JOBS + this.companyFilterId + '/jobs';
      if (kw.length > 0) {
        params['q'] = kw;
      }
    } else if (kw.length > 0) {
      url = JOBS.SEARCH;
      params['q'] = kw;
    }

    try {
      const response: ApiResponse<JobListRawResp> =
        await this.networkAdapter.get<JobListRawResp>(url, params);

      if (response.success && response.data) {
        const rawRows: JobRawRow[] = response.data.jobs || [];
        const mapped: JfJobItem[] = [];
        for (let i = 0; i < rawRows.length; i++) {
          const item: JfJobItem | null = this.mapJobRow(rawRows[i]);
          if (item !== null) {
            mapped.push(item);
          }
        }
        if (reset) {
          this.jobRows = mapped;
        } else {
          this.jobRows = this.jobRows.concat(mapped);
        }

        const countsRaw: CountsRaw | undefined = response.data.counts;
        this.countsOnlineOffline =
          countsRaw && typeof countsRaw.online_offline === 'number' ? countsRaw.online_offline : 0;
        this.countsOnlineOnly =
          countsRaw && typeof countsRaw.online_only === 'number' ? countsRaw.online_only : 0;
        this.hasMore = response.data.has_more === true;
        this.errorMsg = '';
      } else {
        if (reset) {
          this.jobRows = [];
          this.hasMore = false;
        } else {
          this.pageNum = this.pageNum - 1;
        }
        this.errorMsg = response.error ? response.error.message : Res.get($r('app.string.jf_load_fail'));
      }
    } catch (e) {
      if (reset) {
        this.jobRows = [];
        this.hasMore = false;
      } else {
        this.pageNum = this.pageNum - 1;
      }
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
    } finally {
      this.isLoading = false;
      this.isLoadingMore = false;
    }
  }

  /** 后端宽松行 → 严格 JfJobItem；无 id 丢弃 */
  private mapJobRow(raw: JobRawRow): JfJobItem | null {
    const id: string = raw.id || '';
    if (id.length === 0) {
      return null;
    }
    return {
      id: id,
      title: raw.title || Res.get($r('app.string.home_job_unnamed')),
      salary: raw.salary || raw.salary_range || '',
      companyName: raw.company || '',
      location: raw.location || '',
      tags: raw.tags || [],
      description: raw.description || '',
      requirements: raw.requirements || [],
      attendance: raw.attendance || '',
      boothNo: raw.boothNo || raw.booth_no || '',
      companyId: raw.companyId || raw.company_id || '',
      favorite: raw.favorite === true,
      applied: raw.applied === true
    };
  }

  private findJob(jobId: string): JfJobItem | null {
    for (let i = 0; i < this.jobRows.length; i++) {
      if (this.jobRows[i].id === jobId) {
        return this.jobRows[i];
      }
    }
    return null;
  }

  private cloneJob(row: JfJobItem, favorite: boolean, applied: boolean): JfJobItem {
    return {
      id: row.id,
      title: row.title,
      salary: row.salary,
      companyName: row.companyName,
      location: row.location,
      tags: row.tags,
      description: row.description,
      requirements: row.requirements,
      attendance: row.attendance,
      boothNo: row.boothNo,
      companyId: row.companyId,
      favorite: favorite,
      applied: applied
    };
  }

  /** 替换行（V1 状态：重建数组触发刷新） */
  private replaceJobRow(updated: JfJobItem): void {
    const next: JfJobItem[] = [];
    for (let i = 0; i < this.jobRows.length; i++) {
      if (this.jobRows[i].id === updated.id) {
        next.push(updated);
      } else {
        next.push(this.jobRows[i]);
      }
    }
    this.jobRows = next;
  }

  // ==================== 交互 ====================

  /** 搜索：关键词提交（空关键词 = 恢复全量） */
  search(): void {
    this.loadJobs(true);
  }

  /** 切换线上线下筛选 */
  selectAttendance(attendance: string): void {
    if (this.selectedAttendance === attendance) {
      return;
    }
    this.selectedAttendance = attendance;
    this.loadJobs(true);
  }

  /** 筛选按钮：快捷选择参会方式（与 FilterChips 同步） */
  openFilterDialog(): void {
    this.getUIContext().showAlertDialog({
      title: Res.get($r('app.string.jf_btn_filter')),
      message: Res.get($r('app.string.jf_filter_dialog_message')),
      primaryButton: {
        value: Res.getf($r('app.string.jf_filter_online_offline'), this.countsOnlineOffline.toString()),
        action: (): void => {
          this.selectAttendance('online_offline');
        }
      },
      secondaryButton: {
        value: Res.getf($r('app.string.jf_filter_online_only'), this.countsOnlineOnly.toString()),
        action: (): void => {
          this.selectAttendance('online_only');
        }
      }
    });
  }

  /** 匹配按钮：进入 JD 智能匹配（AI 岗位匹配入口） */
  goMatch(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/JdMatchPage' });
  }

  /**
   * 岗位级匹配（复用星途链路 JobDetailPage.benchmarkThisJob 模式）：
   * 把该岗位组装成 JD 文本，带入 JdMatchPage 预填 → 选简历 → /v1/jobs/match。
   */
  matchJob(jobId: string): void {
    const row: JfJobItem | null = this.findJob(jobId);
    if (row === null) {
      return;
    }
    const lines: string[] = [row.title];
    if (row.description.length > 0) {
      lines.push(row.description);
    }
    if (row.requirements.length > 0) {
      lines.push('任职要求：');
      row.requirements.forEach((req: string, idx: number) => {
        lines.push(`${idx + 1}. ${req}`);
      });
    }
    if (row.description.length === 0 && row.requirements.length === 0) {
      // 列表未带描述：退化为无预填的通用匹配入口
      this.goMatch();
      return;
    }
    this.getUIContext().getRouter().pushUrl({ url: 'pages/JdMatchPage', params: { jdText: lines.join('\n') } });
  }

  /** 收藏切换（未登录引导登录） */
  async toggleFavorite(jobId: string): Promise<void> {
    if (!this.isLoggedIn) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_fav_need_login')), duration: 2000 });
      this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
      return;
    }
    if (this.networkAdapter === null) {
      return;
    }
    const row: JfJobItem | null = this.findJob(jobId);
    if (row === null) {
      return;
    }
    const body: JfFavoriteToggleBody = { fav_type: 'job', target_id: jobId };
    const resp: ApiResponse<JfFavoriteToggleResp> =
      await this.networkAdapter.post<JfFavoriteToggleResp>(FAVORITES.TOGGLE, body);
    if (resp.success && resp.data) {
      this.replaceJobRow(this.cloneJob(row, resp.data.favorited, row.applied));
    } else if (resp.error) {
      // 403 consent_required：引导授权 jobseeker_core 后重试一次
      if (resp.error.code === 'consent_required') {
        const granted: boolean = await JobFairConsent.ensureJobseekerConsent(this.networkAdapter);
        if (granted) {
          const retry: ApiResponse<JfFavoriteToggleResp> =
            await this.networkAdapter.post<JfFavoriteToggleResp>(FAVORITES.TOGGLE, body);
          if (retry.success && retry.data) {
            this.replaceJobRow(this.cloneJob(row, retry.data.favorited, row.applied));
          } else if (retry.error) {
            this.getUIContext().getPromptAction().showToast({ message: retry.error.message, duration: 2000 });
          }
        }
      } else {
        this.getUIContext().getPromptAction().showToast({ message: resp.error.message, duration: 2000 });
      }
    }
  }

  /** 投递（复用 /v1/application；无简历引导上传、重复投递提示） */
  async applyJob(jobId: string): Promise<void> {
    if (!this.isLoggedIn) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_need_login')), duration: 2000 });
      this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
      return;
    }
    const row: JfJobItem | null = this.findJob(jobId);
    if (row === null) {
      return;
    }
    if (row.applied) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_dup')), duration: 2000 });
      return;
    }
    if (this.networkAdapter === null) {
      return;
    }

    // 1. 取我的简历列表（取第一份投递；无简历 → 引导上传）
    const listResp: ApiResponse<ResumeListResponse> =
      await this.networkAdapter.get<ResumeListResponse>(RESUME.LIST);
    if (!listResp.success || !listResp.data || !listResp.data.resumes || listResp.data.resumes.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_need_resume')), duration: 2000 });
      this.getUIContext().getRouter().pushUrl({ url: 'pages/ResumePage' });
      return;
    }
    const resumeId: string = listResp.data.resumes[0].id;

    // 2. 提交投递
    const body: JfApplicationBody = { resume_id: resumeId, job_id: jobId };
    const resp: ApiResponse<JfApplicationResp> =
      await this.networkAdapter.post<JfApplicationResp>(APPLICATION.SUBMIT, body);
    if (resp.success && resp.data) {
      if (resp.data.already_exists) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_dup')), duration: 2000 });
      } else {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_ok')), duration: 1500 });
      }
      this.replaceJobRow(this.cloneJob(row, row.favorite, true));
    } else if (resp.error && resp.error.code === 'consent_required') {
      const granted: boolean = await JobFairConsent.ensureApplicationConsent(this.networkAdapter);
      if (granted) {
        const retry: ApiResponse<JfApplicationResp> =
          await this.networkAdapter.post<JfApplicationResp>(APPLICATION.SUBMIT, body);
        if (retry.success && retry.data) {
          if (retry.data.already_exists) {
            this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_dup')), duration: 2000 });
          } else {
            this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_apply_ok')), duration: 1500 });
          }
          this.replaceJobRow(this.cloneJob(row, row.favorite, true));
        } else if (retry.error) {
          this.getUIContext().getPromptAction().showToast({ message: retry.error.message, duration: 2000 });
        }
      }
    } else if (resp.error) {
      this.getUIContext().getPromptAction().showToast({ message: resp.error.message, duration: 2000 });
    }
  }

  /** 企业位置（占位：T031 场馆导览承接，当前提示待公布） */
  showLocationPlaceholder(jobId: string): void {
    this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_location_placeholder')), duration: 2000 });
  }

  goJobDetail(jobId: string): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/JobDetailPage',
      params: { 'job_id': jobId as Object } as Record<string, Object>
    });
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：岗位匹配（企业模式下显示企业名 + 返回） ──
      Row() {
        if (this.companyFilterName.length > 0) {
          Text('‹')
            .fontSize(26)
            .fontColor(Colors.TextPrimary)
            .onClick(() => this.getUIContext().getRouter().back())
        }
        Text(this.companyFilterName.length > 0 ? this.companyFilterName : Res.get($r('app.string.jf_jobs_title')))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.companyFilterName.length > 0) {
          Text(' ')
            .fontSize(26)
            .visibility(Visibility.None)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMS,
        bottom: Spacing.SpaceSM
      })

      // ── 搜索行：输入框 + 筛选 + 匹配 ──
      Row({ space: Spacing.SpaceSM }) {
        TextInput({ text: this.keyword, placeholder: Res.get($r('app.string.jf_jobs_search_hint')) })
          .layoutWeight(1)
          .height(40)
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextPrimary)
          .placeholderColor(Colors.TextTertiary)
          .placeholderFont({ size: Typography.FontBody })
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusCapsule)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .onChange((value: string) => {
            this.keyword = value;
          })
          .onSubmit(() => {
            this.search();
          })

        Text($r('app.string.jf_btn_filter'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusCapsule)
          .border({ width: 1, color: Colors.BorderLight })
          .height(40)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .onClick(() => {
            this.openFilterDialog();
          })

        Text($r('app.string.jf_btn_match'))
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .height(40)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .onClick(() => {
            this.goMatch();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })

      // ── 线上线下计数筛选 ──
      Column() {
        FilterChips({
          onlineOfflineCount: this.countsOnlineOffline,
          onlineOnlyCount: this.countsOnlineOnly,
          selected: this.selectedAttendance,
          onSelectedChange: (attendance: string) => {
            this.selectAttendance(attendance);
          }
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({
        left: Spacing.SpaceMD,
        right: Spacing.SpaceMD,
        top: Spacing.SpaceSM,
        bottom: Spacing.SpaceSM
      })

      // ── 智能撮合入口（fair_match.v1：一份简历匹配全部岗位） ──
      Row() {
        Text('🤝')
          .fontSize(24)
        Column() {
          Text($r('app.string.fair_match_title'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
          Text($r('app.string.fair_match_subtitle'))
            .fontSize(11)
            .fontColor(Colors.TextTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })

        Text('›')
          .fontSize(22)
          .fontColor(Colors.TextTertiary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Spacing.SpaceMD,
        right: Spacing.SpaceMD,
        top: Spacing.SpaceSM,
        bottom: Spacing.SpaceSM
      })
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceSM })
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusMD)
      .onClick(() => {
        this.getUIContext().getRouter().pushUrl({ url: 'pages/FairMatchPage' });
      })

      // ── 内容区：加载 / 错误 / 空态 / 列表 ──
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

      if (!this.isLoading && this.errorMsg.length > 0) {
        Column() {
          EmptyState({
            iconText: '⚠️',
            titleText: this.errorMsg,
            actionLabel: Res.get($r('app.string.jf_btn_retry')),
            onAction: () => {
              this.loadJobs(true);
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }

      if (!this.isLoading && this.errorMsg.length === 0 && this.jobRows.length === 0) {
        Column() {
          EmptyState({
            iconText: '📭',
            titleText: Res.get($r('app.string.jf_jobs_empty'))
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }

      if (!this.isLoading && this.jobRows.length > 0) {
        List({ space: Spacing.SpaceMS }) {
          ForEach(this.jobRows, (job: JfJobItem) => {
            ListItem() {
              JobCard({
                jobId: job.id,
                jobTitle: job.title,
                salary: job.salary,
                companyName: job.companyName,
                location: job.location,
                tags: job.tags,
                attendance: job.attendance,
                boothNo: job.boothNo,
                favorite: job.favorite,
                applied: job.applied,
                onTap: (jobId: string) => {
                  this.goJobDetail(jobId);
                },
                onMatch: (jobId: string) => {
                  this.matchJob(jobId);
                },
                onFavorite: (jobId: string) => {
                  this.toggleFavorite(jobId);
                },
                onApply: (jobId: string) => {
                  this.applyJob(jobId);
                },
                onLocation: (jobId: string) => {
                  this.showLocationPlaceholder(jobId);
                }
              })
            }
            // key 携带收藏/投递态：ForEach 对 key 未变的项不重建不同步 @Prop，
            // 收藏/投递切换后必须变更 key 才能刷新 JobCard（V1 ForEach 行为）
          }, (job: JfJobItem) => job.id + (job.favorite ? ':fav' : '') + (job.applied ? ':app' : ''))

          if (this.isLoadingMore) {
            ListItem() {
              Row({ space: Spacing.SpaceSM }) {
                LoadingProgress()
                  .width(20)
                  .height(20)
                  .color(Colors.HarmonyBlue)
                Text($r('app.string.jf_load_more'))
                  .fontSize(Typography.FontCaption)
                  .fontColor(Colors.TextTertiary)
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding({ top: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .onReachEnd(() => {
          this.loadJobs(false);
        })
      }

    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
