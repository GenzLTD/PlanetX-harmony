/**
 * TrustGraphPage — 裂变网络看板（信任域出口落地页 / 六度分隔 · 诚实可视化）
 * 数据源：GET /v1/referral/graph（真实核销边：invite_redemptions ⋈ invite_codes）。
 * 口径纪律写进界面：度 = 核销链中间人数（BFS 实测非估算）；
 *   未核销码与核销率并排（Milgram 未送达链的诚实传统）；
 *   覆盖范围 = PlanetX 裂变网络，非全人类；
 *   每条边可核验（哪张码、何时核销）；hub 只在个人网络内统计。
 * 空图是主态：漏斗卡主角化，不放假数据。
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import { ReferralApi } from '../shared-core/api/referralApi';
import type { ReferralGraphResponse, ReferralGraphNode } from '../shared-core/types/referral';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 信任域主题色（对齐 DOMAIN_CONTENT 信任域 ⚖️ #a29bfe 怀疑→确认） */
const TRUST_COLOR: string = '#a29bfe';

@Entry
@Component
struct TrustGraphPage {
  @State phase: string = 'loading'; // loading | need_login | error | ready
  @State errorMsg: string = '';
  @State graph: ReferralGraphResponse | null = null;

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private referralApi: ReferralApi | null = null;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.referralApi = new ReferralApi(this.networkAdapter);
    this.loadGraph();
  }

  private async loadGraph(): Promise<void> {
    this.phase = 'loading';
    try {
      const loggedIn: boolean = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      if (!loggedIn) {
        this.phase = 'need_login';
        return;
      }
      if (!this.referralApi) {
        this.phase = 'error';
        this.errorMsg = Res.get($r('app.string.tg_error'));
        return;
      }
      const resp = await this.referralApi.graph();
      if (!resp.success || !resp.data) {
        this.phase = 'error';
        this.errorMsg = (resp.error ? resp.error.message : '') || Res.get($r('app.string.tg_error'));
        return;
      }
      this.graph = resp.data;
      this.phase = 'ready';
    } catch (error) {
      this.phase = 'error';
      this.errorMsg = Res.get($r('app.string.tg_error'));
    }
  }

  private shortDate(raw: string): string {
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  /** 树上是否一个节点都没有（上游不算下游树） */
  private hasTreeNodes(): boolean {
    if (!this.graph) {
      return false;
    }
    const d = this.graph.degrees;
    return d.one.length + d.two.length + d.three.length > 0;
  }

  build() {
    Column() {
      this.buildHeader()
      if (this.phase === 'loading') {
        this.buildLoading()
      } else if (this.phase === 'need_login') {
        this.buildNeedLogin()
      } else if (this.phase === 'error') {
        this.buildError()
      } else {
        Scroll() {
          Column({ space: Spacing.SpaceMD }) {
            this.buildMeasureCard()
            this.buildFunnelCard()
            this.buildTreeCard()
            if (this.graph && this.graph.hub) {
              this.buildHubCard()
            }
            this.buildFooterEcho()
          }
          .width('100%')
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceSM, bottom: Spacing.SpaceXL })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildHeader() {
    Row() {
      Text('‹')
        .fontSize(26)
        .fontColor(Colors.TextPrimary)
        .onClick(() => router.back())
      Column() {
        Text($r('app.string.tg_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text($r('app.string.tg_subtitle'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMS })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceLG, bottom: Spacing.SpaceMD })
  }

  @Builder
  buildLoading() {
    Column({ space: Spacing.SpaceML }) {
      LoadingProgress()
        .size({ width: 44, height: 44 })
        .color(TRUST_COLOR)
      Text($r('app.string.tg_loading'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildNeedLogin() {
    Column({ space: Spacing.SpaceML }) {
      Text('⚖️')
        .fontSize(56)
      Text($r('app.string.ndp_need_login_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
      Text($r('app.string.ndp_need_login_desc'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextTertiary)
        .textAlign(TextAlign.Center)
      Button($r('app.string.ndp_go_login'))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(Colors.Brand)
        .width('60%')
        .onClick(() => {
          router.pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  @Builder
  buildError() {
    Column({ space: Spacing.SpaceML }) {
      Text('⚠️')
        .fontSize(48)
      Text(this.errorMsg || Res.get($r('app.string.tg_error')))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextSecondary)
        .textAlign(TextAlign.Center)
      Button($r('app.string.ndp_retry'))
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontBody)
        .fontWeight(Typography.WeightBold)
        .backgroundColor(Colors.Brand)
        .width('60%')
        .onClick(() => {
          this.loadGraph();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
  }

  /** 口径卡：把统计纪律原样写进界面（防「六度」话术滑坡） */
  @Builder
  buildMeasureCard() {
    Column({ space: Spacing.SpaceXS }) {
      Text($r('app.string.tg_measure_title'))
        .fontSize(Typography.FontSmall)
        .fontWeight(Typography.WeightBold)
        .fontColor(TRUST_COLOR)
        .width('100%')
      Text($r('app.string.tg_measure_degree'))
        .fontSize(Typography.FontSmall)
        .fontColor(Colors.TextTertiary)
        .lineHeight(18)
        .width('100%')
      Text($r('app.string.tg_measure_coverage'))
        .fontSize(Typography.FontSmall)
        .fontColor(Colors.TextTertiary)
        .lineHeight(18)
        .width('100%')
      Text($r('app.string.tg_measure_real'))
        .fontSize(Typography.FontSmall)
        .fontColor(Colors.TextTertiary)
        .lineHeight(18)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMS, bottom: Spacing.SpaceMS })
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  @Builder
  buildFunnelStat(num: number, label: Resource) {
    Column({ space: 2 }) {
      Text(num.toString())
        .fontSize(Typography.FontHeading)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
      Text(label)
        .fontSize(Typography.FontSmall)
        .fontColor(Colors.TextTertiary)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  /** 漏斗卡：发出/核销/未核销并排——空图态的主角 */
  @Builder
  buildFunnelCard() {
    Column({ space: Spacing.SpaceMD }) {
      Text($r('app.string.tg_funnel_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')

      if (this.graph) {
        Row() {
          this.buildFunnelStat(this.graph.funnel.codes_created, $r('app.string.tg_stat_created'))
          this.buildFunnelStat(this.graph.funnel.redemptions, $r('app.string.tg_stat_redemptions'))
          this.buildFunnelStat(this.graph.funnel.codes_unredeemed, $r('app.string.tg_stat_unredeemed'))
        }
        .width('100%')

        Text($r('app.string.tg_stat_rate', Math.round(this.graph.funnel.redeem_rate * 100)))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextSecondary)
          .width('100%')

        if (this.graph.funnel.codes_created === 0) {
          Text($r('app.string.tg_funnel_zero'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .lineHeight(22)
            .width('100%')
        } else if (this.graph.funnel.redemptions === 0) {
          Text($r('app.string.tg_funnel_empty'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .lineHeight(22)
            .width('100%')
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  @Builder
  buildNodeRow(node: ReferralGraphNode, depthBadge: string) {
    Column({ space: 2 }) {
      Row({ space: Spacing.SpaceSM }) {
        Text(depthBadge)
          .fontSize(Typography.FontSmall)
          .fontColor(TRUST_COLOR)
          .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 2, bottom: 2 })
          .backgroundColor(TRUST_COLOR + '1A')
          .borderRadius(Spacing.RadiusSM)
        Text(node.name)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextPrimary)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')

      if (node.via_code && node.used_at) {
        // 每条边可核验：哪张码、何时核销（Oracle of Bacon 模式）
        Text($r('app.string.tg_via_code', node.via_code, this.shortDate(node.used_at)))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
          .width('100%')
      }
      if (node.via_inviter) {
        Text($r('app.string.tg_via_inviter', node.via_inviter))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
  }

  /** 裂变树卡：上游 + 1°/2°/3° 分层（度 = 核销链中间人数） */
  @Builder
  buildTreeCard() {
    Column({ space: Spacing.SpaceXS }) {
      Text($r('app.string.tg_tree_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
        .margin({ bottom: Spacing.SpaceXS })

      // 上游：你核销了谁的码
      if (this.graph && this.graph.upstream.length > 0) {
        Text($r('app.string.tg_upstream_title'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextSecondary)
          .width('100%')
          .margin({ top: Spacing.SpaceXS })
        ForEach(this.graph.upstream, (node: ReferralGraphNode) => {
          this.buildNodeRow(node, '⬆')
        }, (node: ReferralGraphNode) => `up-${node.user_id}`)
      } else {
        Text($r('app.string.tg_upstream_empty'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .width('100%')
          .margin({ top: Spacing.SpaceXS })
      }

      Divider()
        .color(Colors.BorderLight)
        .margin({ top: Spacing.SpaceSM, bottom: Spacing.SpaceSM })

      if (this.graph && this.hasTreeNodes()) {
        if (this.graph.degrees.one.length > 0) {
          Text($r('app.string.tg_degree_one', this.graph.degrees.one.length))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .width('100%')
          ForEach(this.graph.degrees.one, (node: ReferralGraphNode) => {
            this.buildNodeRow(node, '1°')
          }, (node: ReferralGraphNode) => `one-${node.user_id}`)
        }
        if (this.graph.degrees.two.length > 0) {
          Text($r('app.string.tg_degree_two', this.graph.degrees.two.length))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .width('100%')
            .margin({ top: Spacing.SpaceXS })
          ForEach(this.graph.degrees.two, (node: ReferralGraphNode) => {
            this.buildNodeRow(node, '2°')
          }, (node: ReferralGraphNode) => `two-${node.user_id}`)
        }
        if (this.graph.degrees.three.length > 0) {
          Text($r('app.string.tg_degree_three', this.graph.degrees.three.length))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
            .width('100%')
            .margin({ top: Spacing.SpaceXS })
          ForEach(this.graph.degrees.three, (node: ReferralGraphNode) => {
            this.buildNodeRow(node, '3°')
          }, (node: ReferralGraphNode) => `three-${node.user_id}`)
        }
      } else {
        // 空树主态：不放假数据
        Text($r('app.string.tg_tree_empty'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .lineHeight(22)
          .width('100%')
          .padding({ top: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
  }

  /** hub 卡：个人网络内的枢纽（≥2 才出现；不做全站排行） */
  @Builder
  buildHubCard() {
    Column({ space: Spacing.SpaceXS }) {
      Text($r('app.string.tg_hub_title'))
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .width('100%')
      if (this.graph && this.graph.hub) {
        Text($r('app.string.tg_hub_desc', this.graph.hub.name, this.graph.hub.brought_count))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .lineHeight(22)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .border({ width: 1, color: TRUST_COLOR + '33' })
  }

  /** 页脚回声：迷雾域钩子（Kleinfeld 结论：链存在，链短，hub 重要——≤6 步是推断） */
  @Builder
  buildFooterEcho() {
    Text($r('app.string.tg_footer_echo'))
      .fontSize(Typography.FontSmall)
      .fontColor(Colors.TextTertiary)
      .textAlign(TextAlign.Center)
      .lineHeight(18)
      .width('100%')
      .padding({ top: Spacing.SpaceML })
  }
}
