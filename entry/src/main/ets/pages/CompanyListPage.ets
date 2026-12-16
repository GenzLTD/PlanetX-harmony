/**
 * 参会企业列表（对标 704）
 *
 * GET  /v1/companies               → 名称/展位号搜索 + attendance 筛选 + 计数 + 分页
 * POST /v1/favorites               → 收藏切换（未登录引导登录）
 * 企业点击 → JobFairJobsPage（company_id/company_name 路由参数，招聘会岗位列表）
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
import { CompanyCard } from '../components/CompanyCard';
import type {
  JfCompanyItem,
  JfFavoriteToggleBody,
  JfFavoriteToggleResp
} from '../common/JobFairModels';
import { COMPANIES, FAVORITES } from '../shared-core/api/endpoints';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface CompanyRawRow {
  id: string;
  name: string;
  boothNo?: string;
  booth_no?: string;
  industry?: string;
  city?: string;
  attendance?: string;
  jobCount?: number;
  job_count?: number;
  favorite?: boolean;
}

interface CompanyCountsRaw {
  online_offline?: number;
  online_only?: number;
}

interface CompanyListRawResp {
  companies?: CompanyRawRow[];
  counts?: CompanyCountsRaw;
  total?: number;
  page?: number;
  page_size?: number;
  has_more?: boolean;
}

/** 每页条数 */
const PAGE_SIZE = 20;

@Entry
@Component
struct CompanyListPage {
  @State companyRows: JfCompanyItem[] = [];
  @State countsOnlineOffline: number = 0;
  @State countsOnlineOnly: number = 0;
  @State selectedAttendance: string = 'online_offline';
  @State isLoading: boolean = true;
  @State isLoadingMore: boolean = false;
  @State hasMore: boolean = false;
  @State errorMsg: string = '';
  @State keyword: string = '';
  @State isLoggedIn: boolean = false;

  private pageNum: number = 1;
  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
  }

  /** onPageShow 首次进入 + 返回（登录后返回）都触发，刷新收藏位 */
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
    this.loadCompanies(true);
  }

  // ==================== 数据加载 ====================

  async loadCompanies(reset: boolean): Promise<void> {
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
      'attendance': this.selectedAttendance,
      'page': this.pageNum,
      'page_size': PAGE_SIZE
    };
    const kw: string = this.keyword.trim();
    if (kw.length > 0) {
      params['q'] = kw;
    }

    try {
      const response: ApiResponse<CompanyListRawResp> =
        await this.networkAdapter.get<CompanyListRawResp>(COMPANIES.LIST, params);

      if (response.success && response.data) {
        const rawRows: CompanyRawRow[] = response.data.companies || [];
        const mapped: JfCompanyItem[] = [];
        for (let i = 0; i < rawRows.length; i++) {
          const item: JfCompanyItem | null = this.mapCompanyRow(rawRows[i]);
          if (item !== null) {
            mapped.push(item);
          }
        }
        if (reset) {
          this.companyRows = mapped;
        } else {
          this.companyRows = this.companyRows.concat(mapped);
        }

        const countsRaw: CompanyCountsRaw | undefined = response.data.counts;
        this.countsOnlineOffline =
          countsRaw && typeof countsRaw.online_offline === 'number' ? countsRaw.online_offline : 0;
        this.countsOnlineOnly =
          countsRaw && typeof countsRaw.online_only === 'number' ? countsRaw.online_only : 0;
        this.hasMore = response.data.has_more === true;
        this.errorMsg = '';
      } else {
        if (reset) {
          this.companyRows = [];
          this.hasMore = false;
        } else {
          this.pageNum = this.pageNum - 1;
        }
        this.errorMsg = response.error ? response.error.message : Res.get($r('app.string.jf_load_fail'));
      }
    } catch (e) {
      if (reset) {
        this.companyRows = [];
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

  /** 后端宽松行 → 严格 JfCompanyItem；无 id 丢弃 */
  private mapCompanyRow(raw: CompanyRawRow): JfCompanyItem | null {
    const id: string = raw.id || '';
    if (id.length === 0) {
      return null;
    }
    return {
      id: id,
      name: raw.name || '',
      boothNo: raw.boothNo || raw.booth_no || '',
      industry: raw.industry || '',
      city: raw.city || '',
      attendance: raw.attendance || 'online_offline',
      jobCount: raw.jobCount !== undefined ? raw.jobCount : (raw.job_count !== undefined ? raw.job_count : 0),
      favorite: raw.favorite === true
    };
  }

  private findCompany(companyId: string): JfCompanyItem | null {
    for (let i = 0; i < this.companyRows.length; i++) {
      if (this.companyRows[i].id === companyId) {
        return this.companyRows[i];
      }
    }
    return null;
  }

  private cloneCompany(row: JfCompanyItem, favorite: boolean): JfCompanyItem {
    return {
      id: row.id,
      name: row.name,
      boothNo: row.boothNo,
      industry: row.industry,
      city: row.city,
      attendance: row.attendance,
      jobCount: row.jobCount,
      favorite: favorite
    };
  }

  /** 替换行（V1 状态：重建数组触发刷新） */
  private replaceCompanyRow(updated: JfCompanyItem): void {
    const next: JfCompanyItem[] = [];
    for (let i = 0; i < this.companyRows.length; i++) {
      if (this.companyRows[i].id === updated.id) {
        next.push(updated);
      } else {
        next.push(this.companyRows[i]);
      }
    }
    this.companyRows = next;
  }

  // ==================== 交互 ====================

  /** 搜索：名称/展位号关键词提交 */
  search(): void {
    this.loadCompanies(true);
  }

  /** 切换线上线下筛选 */
  selectAttendance(attendance: string): void {
    if (this.selectedAttendance === attendance) {
      return;
    }
    this.selectedAttendance = attendance;
    this.loadCompanies(true);
  }

  /** 收藏切换（未登录引导登录） */
  async toggleFavorite(companyId: string): Promise<void> {
    if (!this.isLoggedIn) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_fav_need_login')), duration: 2000 });
      this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
      return;
    }
    if (this.networkAdapter === null) {
      return;
    }
    const row: JfCompanyItem | null = this.findCompany(companyId);
    if (row === null) {
      return;
    }
    const body: JfFavoriteToggleBody = { fav_type: 'company', target_id: companyId };
    const resp: ApiResponse<JfFavoriteToggleResp> =
      await this.networkAdapter.post<JfFavoriteToggleResp>(FAVORITES.TOGGLE, body);
    if (resp.success && resp.data) {
      this.replaceCompanyRow(this.cloneCompany(row, resp.data.favorited));
    } else if (resp.error) {
      // 403 consent_required：引导授权 jobseeker_core 后重试一次
      if (resp.error.code === 'consent_required') {
        const granted: boolean = await JobFairConsent.ensureJobseekerConsent(this.networkAdapter);
        if (granted) {
          const retry: ApiResponse<JfFavoriteToggleResp> =
            await this.networkAdapter.post<JfFavoriteToggleResp>(FAVORITES.TOGGLE, body);
          if (retry.success && retry.data) {
            this.replaceCompanyRow(this.cloneCompany(row, retry.data.favorited));
          } else if (retry.error) {
            this.getUIContext().getPromptAction().showToast({ message: retry.error.message, duration: 2000 });
          }
        }
      } else {
        this.getUIContext().getPromptAction().showToast({ message: resp.error.message, duration: 2000 });
      }
    }
  }

  /** 企业位置（占位：T031 场馆导览承接） */
  showLocationPlaceholder(companyId: string): void {
    this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_location_placeholder')), duration: 2000 });
  }

  /** 企业点击 → 该企业在本场招聘会的岗位列表 */
  goCompanyJobs(companyId: string): void {
    const row: JfCompanyItem | null = this.findCompany(companyId);
    const name: string = row !== null ? row.name : '';
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/JobFairJobsPage',
      params: {
        'company_id': companyId as Object,
        'company_name': name as Object
      } as Record<string, Object>
    });
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：参会企业 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => this.goBack())
        Text($r('app.string.jf_companies_title'))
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

      // ── 搜索行：名称/展位号输入 + 搜索 ──
      Row({ space: Spacing.SpaceSM }) {
        TextInput({ text: this.keyword, placeholder: Res.get($r('app.string.jf_companies_search_hint')) })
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

        Text($r('app.string.jf_btn_search'))
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .height(40)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .onClick(() => {
            this.search();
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
              this.loadCompanies(true);
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }

      if (!this.isLoading && this.errorMsg.length === 0 && this.companyRows.length === 0) {
        Column() {
          EmptyState({
            iconText: '🏢',
            titleText: Res.get($r('app.string.jf_companies_empty'))
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }

      if (!this.isLoading && this.companyRows.length > 0) {
        List({ space: Spacing.SpaceMS }) {
          ForEach(this.companyRows, (company: JfCompanyItem) => {
            ListItem() {
              CompanyCard({
                companyId: company.id,
                companyName: company.name,
                boothNo: company.boothNo,
                industry: company.industry,
                city: company.city,
                attendance: company.attendance,
                jobCount: company.jobCount,
                favorite: company.favorite,
                onTap: (companyId: string) => {
                  this.goCompanyJobs(companyId);
                },
                onFavorite: (companyId: string) => {
                  this.toggleFavorite(companyId);
                },
                onLocation: (companyId: string) => {
                  this.showLocationPlaceholder(companyId);
                }
              })
            }
            // key 携带收藏态：ForEach 对 key 未变的项不重建不同步 @Prop（V1 行为）
          }, (company: JfCompanyItem) => company.id + (company.favorite ? ':fav' : ''))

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
          this.loadCompanies(false);
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
