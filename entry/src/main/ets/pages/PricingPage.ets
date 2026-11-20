/**
 * 定价页 — 会员套餐说明（镜像小程序 pages/pricing）
 *
 * 不调 /v1/payment/plans（生产区域守卫返回 403）：
 * 套餐来自本地静态副本（shared-core/constants/StaticPaymentPlans.ets ← payment.v1.json CN）。
 * 本版本不开放付费：结算关闭，无模拟支付路径。
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter, INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import {
  STATIC_CN_PLANS,
  TIER_LABELS,
  buildPricingCards,
  PricingCard
} from '../shared-core/constants/StaticPaymentPlans';
import { Colors, Spacing, Typography } from '../theme';

/** 后端 /v1/auth/profile 返回扁平用户对象 */
interface PricingProfileResponse {
  id: string;
  email: string;
  name: string;
  tier: string;
}

/** 套餐是否开放付费 — 方案 2：真实商户 + 应用内支付通道就绪前恒关 */
const PAYMENTS_CLOSED: boolean = true;

@Entry
@Component
struct PricingPage {
  @State currentTier: string = 'free';
  @State cards: PricingCard[] = [];
  @State loading: boolean = true;
  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.authAdapter = adapters.auth;
      this.networkAdapter = adapters.network;
    } catch (_) {
      // 离线：展示静态套餐，当前档位按 free
    }
    this.loadPlans();
  }

  private async loadPlans(): Promise<void> {
    let tier: string = 'free';
    try {
      if (this.authAdapter) {
        const curUser = await this.authAdapter.getCurrentUser();
        if (curUser !== null && curUser.user) {
          const u: Record<string, Object> = curUser.user;
          const localTier = u['tier'] as string;
          if (typeof localTier === 'string' && localTier.length > 0) {
            tier = localTier;
          }
        }
      }
      if (this.networkAdapter) {
        const response: ApiResponse<PricingProfileResponse> =
          await this.networkAdapter.get<PricingProfileResponse>('/v1/auth/profile');
        if (response.success && response.data && response.data.tier) {
          tier = response.data.tier;
        }
      }
    } catch (_) {
      // 网络失败：保持本地档位
    }
    this.currentTier = tier;
    this.cards = buildPricingCards(STATIC_CN_PLANS, tier, PAYMENTS_CLOSED);
    this.loading = false;
  }

  private getCurrentTierLabel(): string {
    return TIER_LABELS[this.currentTier] ?? this.currentTier;
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Text($r('app.string.settings_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.HarmonyBlue)
          .onClick(() => {
            router.back();
          })
        Blank()
        Text($r('app.string.pricing_title'))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Blank()
        Row().width(44)
      }
      .width('100%')
      .height(48)
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
      .backgroundColor(Colors.BgCard)

      Scroll() {
        Column() {
          // 当前档位
          Row() {
            Text($r('app.string.pricing_current'))
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextTertiary)
            Text(this.getCurrentTierLabel())
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightMedium)
              .fontColor(Colors.HarmonyBlue)
            Text($r('app.string.pricing_closed_badge'))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.Warning)
              .backgroundColor(Colors.TagBrandBg)
              .borderRadius(Spacing.RadiusSM)
              .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 2, bottom: 2 })
              .margin({ left: Spacing.SpaceSM })
          }
          .margin({ top: Spacing.SpaceLG })

          // 关闭付费说明
          Text($r('app.string.pricing_closed_hint'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .backgroundColor(Colors.BgSurface)
            .borderRadius(Spacing.RadiusMD)
            .border({ width: 1, color: Colors.BorderLight })
            .padding(Spacing.SpaceMD)
            .margin({ top: Spacing.SpaceMD, left: Spacing.SpaceML, right: Spacing.SpaceML })
            .alignSelf(ItemAlign.Stretch)

          if (this.loading) {
            Column() {
              LoadingProgress()
                .width(32)
                .height(32)
                .color(Colors.HarmonyBlue)
            }
            .margin({ top: Spacing.Space3XL })
          } else {
            // 套餐卡片
            ForEach(this.cards, (card: PricingCard) => {
              this.buildPlanCard(card)
            }, (card: PricingCard) => card.tier)

            // 页脚
            Text($r('app.string.pricing_footer_1'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceLG })
            Text($r('app.string.pricing_footer_2'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceXS })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.Space3XL })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildPlanCard(card: PricingCard) {
    Column() {
      Stack({ alignContent: Alignment.TopEnd }) {
        // 推荐角标（pro 且非当前档）
        if (card.tier === 'pro' && !card.isCurrent) {
          Text($r('app.string.pricing_pro_badge'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.Purple)
            .borderRadius(Spacing.RadiusSM)
            .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 2, bottom: 2 })
        }
        Column() {
          if (card.isCurrent) {
            Text($r('app.string.pricing_current_badge'))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.HarmonyBlue)
              .backgroundColor(Colors.HarmonyBlueSoft)
              .borderRadius(Spacing.RadiusSM)
              .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 2, bottom: 2 })
              .alignSelf(ItemAlign.Start)
          }

          Text(card.name)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(card.tier === 'pro' ? Colors.Purple : Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })

          Text(card.price)
            .fontSize(Typography.FontHeading)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })

          ForEach(card.features, (feat: string) => {
            Row() {
              Text('✓')
                .fontSize(Typography.FontBody)
                .fontColor(Colors.HarmonyBlue)
              Text(feat)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextSecondary)
                .margin({ left: Spacing.SpaceSM })
            }
            .width('100%')
            .margin({ top: Spacing.SpaceSM })
          }, (feat: string) => feat)

          Button(card.buttonText)
            .width('100%')
            .height(Spacing.ButtonHeight - 8)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(card.disabled ? Colors.TextTertiary : Colors.TextInverse)
            .backgroundColor(card.disabled ? Colors.BgTertiary : Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusMD)
            .margin({ top: Spacing.SpaceLG })
            .onClick(() => {
              this.handleUpgrade(card);
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding(Spacing.SpaceMD)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .border({
      width: card.tier === 'pro' ? 1.5 : 1,
      color: card.tier === 'pro' ? Colors.Purple : Colors.BorderLight
    })
    .margin({ top: Spacing.SpaceMD })
    .alignSelf(ItemAlign.Stretch)
  }

  private handleUpgrade(card: PricingCard): void {
    if (card.disabled) {
      return;
    }
    // 本版本不开放付费；真实商户 + 应用内支付就绪后另行接线
  }
}
