/**
 * 个人中心页
 * 展示用户信息 + 功能菜单（简历/问答配额/报告/设置）
 */


import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter, INetworkAdapter } from '../platform-adapter/interfaces';
import type { AuthUser, ApiResponse } from '../platform-adapter/platform-types';
import { AppTabBar } from '../components/AppTabBar';
import { Res } from '../common/Res';

// 后端 /v1/auth/profile 返回扁平用户对象
interface ProfileResponse {
  id: string;
  email: string;
  name: string;
  tier: string;
  role: string;
  created_at?: string;
  is_early_adopter?: boolean;
}

interface ResumeTotalResponse {
  total: number;
}

interface QuotaRecord {
  resource: string;
  daily_limit: number;
  used: number;
}

interface QuotaResponse {
  records: QuotaRecord[];
  tier: string;
}

interface ReportsTotalResponse {
  reports: Object[];
  total: number;
}

interface MenuItem {
  icon: string;
  label: string;
  route: string;
  badge?: string;
}

@Entry
@Component
struct ProfilePage {
  @State userName: string = Res.get($r('app.string.profile_user_default'));
  @State userEmail: string = '';
  @State userTier: string = 'free';
  @State resumeCount: number = 0;
  @State askRemaining: number = 0;
  @State reportCount: number = 0;
  @State isLoading: boolean = true;
  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  private menuItems: MenuItem[] = [
    { icon: '📄', label: Res.get($r('app.string.profile_menu_resume')), route: 'pages/ResumePage' },
    { icon: '💎', label: Res.get($r('app.string.profile_menu_pricing')), route: 'pages/PricingPage' },
    { icon: '📊', label: Res.get($r('app.string.profile_menu_reports')), route: '' },
    { icon: '🤖', label: Res.get($r('app.string.profile_menu_ai')), route: 'pages/AiChatPage' },
    { icon: '🎪', label: Res.get($r('app.string.profile_menu_circle')), route: 'pages/CircleVenuePage' },
    { icon: '🛡️', label: Res.get($r('app.string.profile_menu_legal')), route: 'pages/LegalPage' },
    { icon: '📡', label: Res.get($r('app.string.profile_menu_device_link')), route: 'pages/DeviceLinkPage' },
    { icon: '⚙️', label: Res.get($r('app.string.profile_menu_settings')), route: 'pages/SettingsPage' },
  ];

  aboutToAppear(): void {
    this.init();
  }

  async init(): Promise<void> {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.authAdapter = adapters.auth;
    this.networkAdapter = adapters.network;

    this.isLoading = true;
    try {
      // 1. 获取已登录用户
      if (this.authAdapter) {
        const curUser: AuthUser | null = await this.authAdapter.getCurrentUser();
        if (curUser && curUser.user) {
          const u: Record<string, Object> = curUser.user;
          this.userName = (u['name'] as string) || (u['email'] as string) || Res.get($r('app.string.profile_user_default'));
          this.userEmail = (u['email'] as string) || '';
          this.userTier = (u['tier'] as string) || 'free';
        }
      }

      // 2. 拉取服务端 Profile（后端返回扁平对象：id/email/name/tier/...）
      if (this.networkAdapter) {
        const response: ApiResponse<ProfileResponse> =
          await this.networkAdapter.get<ProfileResponse>('/v1/auth/profile');
        if (response.success && response.data) {
          const p: ProfileResponse = response.data;
          this.userName = p.name || this.userName;
          this.userEmail = p.email || this.userEmail;
          this.userTier = p.tier || this.userTier;
        }

        // 3. 统计数据：简历数 / 今日问答余量 / 报告数
        await this.refreshStats();
      }
    } catch (_e) {
      // 用本地缓存的用户信息兜底，避免停在加载中
    } finally {
      this.isLoading = false;
    }
  }

  /** 拉取统计数据（简历数 / 问答余量 / 报告数）；返回本页时由 onPageShow 重复调用以同步计数 */
  async refreshStats(): Promise<void> {
    if (!this.networkAdapter) {
      return;
    }

    const resumeResp: ApiResponse<ResumeTotalResponse> =
      await this.networkAdapter.get<ResumeTotalResponse>('/v1/resume/list');
    if (resumeResp.success && resumeResp.data) {
      this.resumeCount = resumeResp.data.total || 0;
    }

    const quotaResp: ApiResponse<QuotaResponse> =
      await this.networkAdapter.get<QuotaResponse>('/v1/quota');
    if (quotaResp.success && quotaResp.data) {
      const records: QuotaRecord[] = quotaResp.data.records || [];
      for (let i = 0; i < records.length; i++) {
        if (records[i].resource === 'ask') {
          const remaining: number = (records[i].daily_limit || 0) - (records[i].used || 0);
          this.askRemaining = remaining > 0 ? remaining : 0;
          break;
        }
      }
    }

    const reportsResp: ApiResponse<ReportsTotalResponse> =
      await this.networkAdapter.get<ReportsTotalResponse>('/v1/reports/list');
    if (reportsResp.success && reportsResp.data) {
      this.reportCount = reportsResp.data.total || 0;
    }
  }

  onPageShow(): void {
    // 从简历页等子页返回时刷新统计（首次进入由 init 兜底，此时 networkAdapter 可能未就绪）
    this.refreshStats();
  }

  handleLogout(): void {
    if (this.authAdapter) {
      this.authAdapter.logout();
    }
    this.getUIContext().getRouter().replaceUrl({ url: 'pages/Index' });
  }

  getTierLabel(tier: string): string {
    if (tier === 'supporter') return Res.get($r('app.string.profile_tier_supporter'));
    if (tier === 'pro' || tier === 'premium') return Res.get($r('app.string.profile_tier_pro'));
    if (tier === 'enterprise') return Res.get($r('app.string.profile_tier_enterprise'));
    return Res.get($r('app.string.profile_tier_free'));
  }

  getTierColor(tier: string): string {
    if (tier === 'premium') return '#F59E0B';
    if (tier === 'enterprise') return '#8B5CF6';
    return '#9CA3AF';
  }

  build() {
    Column() {
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(36).height(36).color($r('app.color.harmony_blue'))
          Text($r('app.string.profile_loading')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column() {
            // 用户卡片
            this.buildUserCard()

            // 快捷入口
            this.buildQuickActions()

            // 菜单列表
            this.buildMenuList()

            this.buildPartnerGroup()

            // 退出登录
            this.buildLogoutButton()
          }
          .padding({ top: 0, bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }

      AppTabBar({ current: 'profile' })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildUserCard() {
    Column() {
      // 头像
      Row() {
        Text(this.userName.charAt(0))
          .fontSize(28)
          .fontColor('#FFFFFF')
      }
      .width(72).height(72)
      .borderRadius(36)
      .backgroundColor($r('app.color.harmony_blue'))
      .justifyContent(FlexAlign.Center)

      Text(this.userName)
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1F2937')
        .margin({ top: 14 })

      Text(this.userEmail)
        .fontSize(13).fontColor('#9CA3AF')
        .margin({ top: 4 })

      Text(this.getTierLabel(this.userTier))
        .fontSize(12).fontWeight(FontWeight.Medium)
        .fontColor(this.getTierColor(this.userTier))
        .padding({ left: 14, right: 14, top: 4, bottom: 4 })
        .backgroundColor(this.getTierColor(this.userTier) + '18')
        .borderRadius(20)
        .margin({ top: 10 })
    }
    .width('100%')
    .padding({ top: 40, bottom: 28 })
    .backgroundColor('#FFFFFF')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  buildQuickActions() {
    Row() {
      this.buildStatItem($r('app.string.profile_stat_resume'), this.resumeCount)
      this.buildDivider()
      this.buildStatItem($r('app.string.profile_stat_ask'), this.askRemaining)
      this.buildDivider()
      this.buildStatItem($r('app.string.profile_stat_report'), this.reportCount)
    }
    .width('100%')
    .height(88)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
    .margin({ left: 20, right: 20, top: 16 })
    .justifyContent(FlexAlign.SpaceAround)
  }

  @Builder
  buildStatItem(label: Resource, value: number) {
    Column() {
      Text(`${value}`)
        .fontSize(22).fontWeight(FontWeight.Bold).fontColor('#1F2937')
      Text(label)
        .fontSize(12).fontColor('#9CA3AF').margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  buildDivider() {
    Divider()
      .vertical(true)
      .height(32)
      .color('#E5E7EB')
      .strokeWidth(1)
  }

  @Builder
  buildMenuList() {
    Column() {
      ForEach(this.menuItems, (item: MenuItem, idx: number) => {
        Row() {
          Text(item.icon).fontSize(20)
          Text(item.label)
            .fontSize(15).fontColor('#374151')
            .layoutWeight(1)
            .margin({ left: 12 })

          if (item.badge && item.badge !== '0') {
            Text(item.badge)
              .fontSize(11).fontColor('#FFFFFF')
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .backgroundColor('#EF4444')
              .borderRadius(10)
              .margin({ right: 4 })
          }

          Text('›')
            .fontSize(20).fontColor('#D1D5DB')
        }
        .width('100%')
        .height(52)
        .padding({ left: 18, right: 18 })
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          if (item.route) {
            this.getUIContext().getRouter().pushUrl({ url: item.route });
          } else {
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.profile_toast_coming', item.label), duration: 1500 });
          }
        })

        if (idx < this.menuItems.length - 1) {
          Divider()
            .color('#F3F4F6')
            .strokeWidth(0.5)
            .margin({ left: 52 })
        }
      }, (item: MenuItem) => item.label)
    }
    .width('100%')
    .borderRadius(14)
    .margin({ left: 20, right: 20, top: 16 })
  }

  @Builder
  buildPartnerGroup() {
    Column() {
      Text($r('app.string.profile_partner_title'))
        .fontSize(13)
        .fontColor('#9CA3AF')
        .width('100%')
        .margin({ left: 24, right: 20, top: 18, bottom: 8 })

      Row() {
        Text('🤝').fontSize(20)
        Text($r('app.string.profile_partner_jobs'))
          .fontSize(15)
          .fontColor('#374151')
          .layoutWeight(1)
          .margin({ left: 12 })
        Text('›')
          .fontSize(20)
          .fontColor('#D1D5DB')
      }
      .width('100%')
      .height(52)
      .padding({ left: 18, right: 18 })
      .backgroundColor('#FFFFFF')
      .borderRadius(14)
      .margin({ left: 20, right: 20 })
      .onClick(() => {
        this.getUIContext().getRouter().pushUrl({ url: 'pages/PartnerBoardPage' });
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildLogoutButton() {
    Button($r('app.string.profile_logout'))
      .fontSize(15)
      .fontColor('#EF4444')
      .backgroundColor('#FFFFFF')
      .borderRadius(14)
      .height(50)
      .width('100%')
      .margin({ left: 20, right: 20, top: 24 })
      .onClick(() => this.handleLogout())
  }
}
