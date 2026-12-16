/**
 * 母舰页（GamePage）
 *
 * 星际档案（人格 / XP / 舰队）+ 三个功能入口（星海答题 / 舰队 / 星域匹配）。
 * 人格测评在 pages/PersonalityQuizPage，结果在 pages/PersonalityResultPage。
 * 本页是路由栈里的 tab 根页，打开这两页用 pushUrl。
 * 招聘会专区（US3）：JOBFAIR_ENABLED 编译门 + /v1/app-config/jobfair 远程开关，
 * 拉取失败/关闭/超时一律不渲染（fail-safe 隐藏），标题/副标题用配置返回值。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { GameApi } from '../shared-core/api/gameApi';
import type { GameProfile } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';
import { AppTabBar } from '../components/AppTabBar';
import { getPersonalityEmoji } from '../personality/personalityBank';
import { JobFairContent } from '../common/JobFairContent';
import { JOBFAIR_ENABLED } from '../shared-core/api/config';
import { ExternalLinkDialog } from '../components/ExternalLinkDialog';

/** 招聘会专区远程配置响应：GET /v1/app-config/jobfair */
interface JobFairConfigResponse {
  enabled?: boolean;
  title?: string;
  subtitle?: string;
  updated_at?: string;
}

const JOBFAIR_CONFIG_URL = '/v1/app-config/jobfair';

@Entry
@Component
struct GamePage {
  private gameApi: GameApi | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  @State profile: GameProfile | null = null;
  @State profileLoading: boolean = true;
  /** 招聘会专区远程配置（US3）：null = 未拉到/关闭/失败，专区一律隐藏（fail-safe） */
  @State jobfairConfig: JobFairConfigResponse | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
      this.networkAdapter = adapters.network;
    } catch (_) {
      // 离线模式
    }
  }

  /** 从结果页返回时刷新档案。首次进入也会走到这里。 */
  onPageShow(): void {
    this.loadProfile();
    this.loadJobfairConfig();
  }

  /** 异步拉取招聘会专区远程开关；不阻塞首帧，失败/关闭/超时一律不渲染专区 */
  private loadJobfairConfig(): void {
    if (this.networkAdapter === null) {
      this.jobfairConfig = null;
      return;
    }
    this.networkAdapter.get<JobFairConfigResponse>(JOBFAIR_CONFIG_URL).then((resp: ApiResponse<JobFairConfigResponse>) => {
      const data: JobFairConfigResponse | undefined = resp.success ? resp.data : undefined;
      if (data !== undefined && data.enabled === true) {
        this.jobfairConfig = data;
      } else {
        this.jobfairConfig = null;
      }
    }).catch(() => {
      this.jobfairConfig = null;
    });
  }

  private loadProfile(): void {
    if (this.gameApi === null) {
      this.profileLoading = false;
      return;
    }
    if (this.profile === null) {
      this.profileLoading = true;
    }
    this.gameApi.getProfile().then((resp) => {
      if (resp.success && resp.data) {
        this.profile = resp.data;
      }
      this.profileLoading = false;
    }).catch(() => {
      this.profileLoading = false;
    });
  }

  /** 已有人格：压结果页。不带换栈，返回仍是母舰。 */
  private openResult(name: string): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/PersonalityResultPage',
      params: { 'type': name, 'source': 'hub' }
    });
  }

  /**
   * 压测评页。fresh 为真时先清空断点（档案卡「重新测试」）。
   * 空档案上的「开始测评」不清理，杀进程后的进度还在。
   */
  private openQuiz(fresh: boolean): void {
    if (fresh) {
      AppStorage.setOrCreate('px_personality_step', 0);
      AppStorage.setOrCreate('px_personality_counts', '{}');
    }
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/PersonalityQuizPage',
      params: { 'source': 'hub' }
    });
  }

  build() {
    Column() {
      this.buildHub()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildHub() {
    Column() {
      Scroll() {
        Column() {
          Row() {
            Column() {
              Text($r('app.string.game_title'))
                .fontSize(Typography.FontDisplay)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextPrimary)
              Text($r('app.string.game_subtitle'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextTertiary)
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

          this.buildProfileCard()

          if (JOBFAIR_ENABLED && this.jobfairConfig !== null) {
            this.buildJobFairZone()
          }

          this.buildFeatureEntries()
        }
        .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

      AppTabBar({ current: 'hub' })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildProfileCard() {
    Column() {
      if (this.profileLoading) {
        Column() {
          LoadingProgress()
            .size({ width: 36, height: 36 })
            .color(Colors.HarmonyBlue)
        }
        .width('100%')
        .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
        .alignItems(HorizontalAlign.Center)
      } else if (this.profile !== null && (this.profile.personality_type ?? '').length > 0) {
        Row() {
          Text(getPersonalityEmoji(this.profile.personality_type))
            .fontSize(44)

          Column() {
            Text(this.profile.personality_type)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
            Text(`Lv.${this.profile.level} · ${this.profile.xp} XP`)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: Spacing.SpaceMD })

          Text($r('app.string.game_view_result'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
        }
        .width('100%')
        .onClick(() => {
          this.openResult(this.profile === null ? '' : this.profile.personality_type);
        })

        Row() {
          Blank()
          Text($r('app.string.game_retake'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.HarmonyBlue)
            .onClick(() => {
              this.openQuiz(true);
            })
        }
        .width('100%')
        .margin({ top: Spacing.SpaceSM })

        Column() {
          Row() {
            Text($r('app.string.game_xp_to_next', this.getXpToNextLabel()))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
            Blank()
            Text($r('app.string.game_spread_count', this.profile.spread_count))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
          }
          .width('100%')

          Progress({ value: this.getXpProgress(), total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(8)
            .color(Colors.HarmonyBlue)
            .backgroundColor(Colors.BgTertiary)
            .borderRadius(4)
            .margin({ top: 6 })
        }
        .width('100%')
        .margin({ top: Spacing.SpaceMD })
      } else {
        Column() {
          Text('🪐')
            .fontSize(40)
          Text($r('app.string.game_quiz_empty_title'))
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })
          Text($r('app.string.game_quiz_empty_sub'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: 4 })

          Button($r('app.string.game_btn_start_quiz'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
            .onClick(() => {
              this.openQuiz(false);
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({
      radius: 16,
      color: '#0F182431',
      offsetX: 0,
      offsetY: 4
    })
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
    .alignItems(HorizontalAlign.Start)
  }

  // ==================== 招聘会服务专区（对标 693） ====================

  /**
   * 「招聘会服务」专区入口卡：参会预约 / 场馆导览 / 人才政策 / 岗位匹配 / 参会企业直达。
   * ExternalLinkDialog 接入点（T035）：小程序等外部跳链入口统一经
   * JobFairContent 跳链配置位弹出 ExternalLinkDialog，URL 空串时提示「链接配置中」。
   */
  @Builder
  buildJobFairZone() {
    Column() {
      Text(this.jobfairZoneTitle())
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: Spacing.SpaceSM })

      if (this.jobfairZoneSubtitle().length > 0) {
        Text(this.jobfairZoneSubtitle())
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .width('100%')
          .alignSelf(ItemAlign.Start)
          .margin({ bottom: Spacing.SpaceSM })
      }

      this.zoneEntry('📅', $r('app.string.jf_zone_appointment'), $r('app.string.jf_zone_appointment_desc'), 'pages/AppointmentPage')
      this.zoneEntry('💼', $r('app.string.jf_zone_jobs'), $r('app.string.jf_zone_jobs_desc'), 'pages/JobFairJobsPage')
      this.zoneEntry('🏢', $r('app.string.jf_zone_companies'), $r('app.string.jf_zone_companies_desc'), 'pages/CompanyListPage')
      this.zoneEntry('🗺', $r('app.string.jf_zone_venue'), $r('app.string.jf_zone_venue_desc'), 'pages/VenueGuidePage')
      this.zoneEntry('📜', $r('app.string.jf_zone_policy'), $r('app.string.jf_zone_policy_desc'), 'pages/TalentPolicyPage')

      // 外部跳链入口（T035/US13）：统一经 JobFairContent 配置位弹 ExternalLinkDialog，
      // URL 空串 → 点「允许」提示「链接配置中」
      this.zoneLinkEntry('🏛️', 'shenzhen_hr')
      this.zoneLinkEntry('🧭', 'venue_navigation')
    }
    .width('100%')
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceLG })
    .alignItems(HorizontalAlign.Start)
  }

  /** 外部跳链入口卡：点击弹 ExternalLinkDialog（即将打开“XX”小程序 取消/允许） */
  @Builder
  zoneLinkEntry(emoji: string, linkKey: string) {
    Row() {
      Text(emoji)
        .fontSize(22)

      Text(JobFairContent.getLink(linkKey).displayName)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })

      Text('›')
        .fontSize(18)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding({
      left: Spacing.SpaceMD,
      right: Spacing.SpaceMD,
      top: Spacing.SpaceSM,
      bottom: Spacing.SpaceSM
    })
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusMD)
    .margin({ bottom: Spacing.SpaceSM })
    .onClick(() => {
      ExternalLinkDialog.show(linkKey);
    })
  }

  @Builder
  zoneEntry(emoji: string, title: Resource, desc: Resource, targetUrl: string) {
    Row() {
      Text(emoji)
        .fontSize(22)

      Column() {
        Text(title)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text(desc)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMD })

      Text('›')
        .fontSize(18)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding({
      left: Spacing.SpaceMD,
      right: Spacing.SpaceMD,
      top: Spacing.SpaceSM,
      bottom: Spacing.SpaceSM
    })
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusMD)
    .margin({ bottom: Spacing.SpaceSM })
    .onClick(() => {
      this.getUIContext().getRouter().pushUrl({ url: targetUrl });
    })
  }

  @Builder
  buildFeatureEntries() {
    Column({ space: Spacing.SpaceMD }) {
      this.featureEntry('🚪', $r('app.string.game_entry_gate_title'), $r('app.string.game_entry_gate_sub'), 'pages/DomainGatePage')
      this.featureEntry('🪪', $r('app.string.game_entry_archive_title'), $r('app.string.game_entry_archive_sub'), 'pages/ProfileArchivePage')
      this.featureEntry('🕸', $r('app.string.game_entry_graph_title'), $r('app.string.game_entry_graph_sub'), 'pages/TrustGraphPage')
      this.featureEntry('🚀', $r('app.string.game_entry_fleet_title'), $r('app.string.game_entry_fleet_sub'), 'pages/FleetPage')
      this.featureEntry('💫', $r('app.string.game_entry_match_title'), $r('app.string.game_entry_match_sub'), 'pages/MatchPage')
    }
    .width('100%')
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
  }

  @Builder
  featureEntry(emoji: string, title: Resource, subtitle: Resource, targetUrl: string) {
    Row() {
      Text(emoji)
        .fontSize(28)

      Column() {
        Text(title)
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text(subtitle)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMD })

      Text('›')
        .fontSize(20)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({
      radius: 16,
      color: '#0F182431',
      offsetX: 0,
      offsetY: 4
    })
    .onClick(() => {
      this.getUIContext().getRouter().pushUrl({ url: targetUrl });
    })
  }

  /** 专区标题：远程配置非空时用配置值，否则回退本地资源文案 */
  private jobfairZoneTitle(): string | Resource {
    const cfg: JobFairConfigResponse | null = this.jobfairConfig;
    if (cfg !== null && cfg.title !== undefined && cfg.title.length > 0) {
      return cfg.title;
    }
    return $r('app.string.jf_service_zone_title');
  }

  /** 专区副标题：远程配置无值时返回空串（不渲染该行） */
  private jobfairZoneSubtitle(): string {
    const cfg: JobFairConfigResponse | null = this.jobfairConfig;
    if (cfg !== null && cfg.subtitle !== undefined) {
      return cfg.subtitle;
    }
    return '';
  }

  /** 等级公式与后端一致：level = floor(sqrt(xp/100)) + 1 */
  private getXpToNextLabel(): string {
    if (this.profile === null) {
      return '100';
    }
    const nextLevelTotalXp: number = this.profile.level * this.profile.level * 100;
    const remain: number = nextLevelTotalXp - this.profile.xp;
    return remain > 0 ? remain.toString() : '0';
  }

  /** 当前等级内 XP 进度（0-100） */
  private getXpProgress(): number {
    if (this.profile === null) {
      return 0;
    }
    const prevLevelTotalXp: number = (this.profile.level - 1) * (this.profile.level - 1) * 100;
    const nextLevelTotalXp: number = this.profile.level * this.profile.level * 100;
    const span: number = nextLevelTotalXp - prevLevelTotalXp;
    if (span <= 0) {
      return 0;
    }
    const gained: number = this.profile.xp - prevLevelTotalXp;
    const pct: number = Math.floor(gained * 100 / span);
    if (pct < 0) {
      return 0;
    }
    if (pct > 100) {
      return 100;
    }
    return pct;
  }
}
