/**
 * 我的收藏页（对标 706）
 *
 * POST /v1/favorites      → 取消收藏（幂等切换）
 * GET  /v1/favorites      → 收藏列表（fav_type 过滤：job | company）
 *
 * 岗位/企业分类 Tab、列表、取消收藏、跳转详情、空状态。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { FAVORITES } from '../shared-core/api/endpoints';

// ── 后端原始响应（宽松可选字段，页面负责归一化） ──

interface FavItemRaw {
  id?: string;
  fav_type?: string;
  target_id?: string;
  title?: string;
  subtitle?: string;
  created_at?: string;
}

interface FavListRawResp {
  favorites?: FavItemRaw[];
  total?: number;
}

interface FavToggleRawResp {
  favorited?: boolean;
}

// ── 页内模型 ──

interface FavRow {
  id: string;
  favType: string;
  targetId: string;
  title: string;
  subtitle: string;
  createdAt: string;
}

// ── 请求体 ──

interface FavToggleBody {
  fav_type: string;
  target_id: string;
}

@Entry
@Component
struct FavoritesPage {
  @State isLoggedIn: boolean = true;
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State activeTab: string = 'job';
  @State rows: FavRow[] = [];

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
      this.errorMsg = Res.get($r('app.string.jf_load_fail'));
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      const resp: ApiResponse<FavListRawResp> =
        await this.networkAdapter.get<FavListRawResp>(FAVORITES.LIST + '?fav_type=' + this.activeTab);
      if (resp.success && resp.data && resp.data.favorites) {
        const rows: FavRow[] = [];
        const rawList: FavItemRaw[] = resp.data.favorites;
        for (let i = 0; i < rawList.length; i++) {
          const f: FavItemRaw = rawList[i];
          rows.push({
            id: f.id ? f.id : '',
            favType: f.fav_type ? f.fav_type : '',
            targetId: f.target_id ? f.target_id : '',
            title: f.title ? f.title : '',
            subtitle: f.subtitle ? f.subtitle : '',
            createdAt: f.created_at ? f.created_at : ''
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

  // ==================== 交互 ====================

  switchTab(tab: string): void {
    if (this.activeTab === tab) {
      return;
    }
    this.activeTab = tab;
    this.loadList();
  }

  /** 跳转详情：岗位 → 岗位详情；企业 → 母舰岗位页（企业岗位钻取） */
  goDetail(row: FavRow): void {
    if (row.favType === 'job') {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/JobDetailPage',
        params: { 'job_id': row.targetId as Object } as Record<string, Object>
      });
    } else {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/JobFairJobsPage',
        params: { 'company_id': row.targetId as Object, 'company_name': row.title as Object } as Record<string, Object>
      });
    }
  }

  /** 取消收藏（幂等切换） */
  async unfavorite(row: FavRow): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const body: FavToggleBody = { fav_type: row.favType, target_id: row.targetId };
      const resp: ApiResponse<FavToggleRawResp> =
        await this.networkAdapter.post<FavToggleRawResp>(FAVORITES.TOGGLE, body);
      if (resp.success && resp.data && resp.data.favorited === false) {
        const next: FavRow[] = [];
        for (let i = 0; i < this.rows.length; i++) {
          if (this.rows[i].id !== row.id) {
            next.push(this.rows[i]);
          }
        }
        this.rows = next;
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_unfav_ok')), duration: 1500 });
      } else {
        const errMsg: string = resp.error ? resp.error.message : '';
        this.getUIContext().getPromptAction().showToast({
          message: errMsg.length > 0 ? errMsg : Res.get($r('app.string.jf_load_fail')),
          duration: 2000
        });
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_load_fail')), duration: 2000 });
    }
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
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

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：我的收藏 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_fav_title'))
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
            iconText: '⭐',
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
      } else {
        // ── 岗位 / 企业 分类 Tab ──
        Row() {
          Text($r('app.string.jf_fav_tab_jobs'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.activeTab === 'job' ? Typography.WeightBold : Typography.WeightNormal)
            .fontColor(this.activeTab === 'job' ? Colors.TextInverse : Colors.TextSecondary)
            .backgroundColor(this.activeTab === 'job' ? Colors.HarmonyBlue : Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.switchTab('job');
            })
          Text($r('app.string.jf_fav_tab_companies'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.activeTab === 'company' ? Typography.WeightBold : Typography.WeightNormal)
            .fontColor(this.activeTab === 'company' ? Colors.TextInverse : Colors.TextSecondary)
            .backgroundColor(this.activeTab === 'company' ? Colors.HarmonyBlue : Colors.BgCard)
            .borderRadius(Spacing.RadiusCapsule)
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .margin({ left: Spacing.SpaceSM })
            .onClick(() => {
              this.switchTab('company');
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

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
        } else if (this.errorMsg.length > 0) {
          Column() {
            EmptyState({
              iconText: '⚠️',
              titleText: this.errorMsg,
              actionLabel: Res.get($r('app.string.jf_btn_retry')),
              onAction: () => {
                this.loadList();
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.rows.length === 0) {
          Column() {
            EmptyState({
              iconText: '⭐',
              titleText: Res.get($r('app.string.jf_fav_empty')),
              actionLabel: this.activeTab === 'job' ? Res.get($r('app.string.jf_jobs_title'))
                : Res.get($r('app.string.jf_companies_title')),
              onAction: () => {
                if (this.activeTab === 'job') {
                  this.getUIContext().getRouter().pushUrl({ url: 'pages/JobFairJobsPage' });
                } else {
                  this.getUIContext().getRouter().pushUrl({ url: 'pages/CompanyListPage' });
                }
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          // ── 收藏列表 ──
          Scroll() {
            Column() {
              ForEach(this.rows, (row: FavRow) => {
                Row() {
                  Column() {
                    Text(row.title)
                      .fontSize(Typography.FontBody)
                      .fontWeight(Typography.WeightMedium)
                      .fontColor(Colors.TextPrimary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (row.subtitle.length > 0) {
                      Text(row.subtitle)
                        .fontSize(Typography.FontCaption)
                        .fontColor(Colors.TextTertiary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .margin({ top: Spacing.SpaceXS })
                    }
                    if (this.formatDate(row.createdAt).length > 0) {
                      Text(this.formatDate(row.createdAt))
                        .fontSize(Typography.FontSmall)
                        .fontColor(Colors.TextTertiary)
                        .margin({ top: Spacing.SpaceXS })
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  // 取消收藏
                  Text($r('app.string.jf_remove_entry'))
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextTertiary)
                    .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 4, bottom: 4 })
                    .onClick(() => {
                      this.unfavorite(row);
                    })
                }
                .width('100%')
                .padding(Spacing.SpaceMD)
                .backgroundColor(Colors.BgCard)
                .borderRadius(Spacing.RadiusLG)
                .margin({ bottom: Spacing.SpaceMS })
                .onClick(() => {
                  this.goDetail(row);
                })
              }, (row: FavRow) => row.id)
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
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
