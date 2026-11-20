/**
 * 引导页 — 星际身份选择（镜像小程序 pages/onboarding）
 *
 * 登录完成后无身份先进本页（enter 语义），选择后：
 * 1) IdentityStore 落盘 + AppStorage 内存态；
 * 2) best-effort 同步后端（仅提交 identity，避免空 personality_type 盖掉真实测评结果）；
 * 3) replaceUrl 进母舰。
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import { IdentityStore } from '../common/IdentityStore';
import { Colors, Spacing, Typography } from '../theme';

/** 身份选项卡视图模型 */
class IdentityCard {
  type: string;
  emoji: string;
  title: string;
  desc: string;
  tag: string;

  constructor(type: string, emoji: string, title: string, desc: string, tag: string) {
    this.type = type;
    this.emoji = emoji;
    this.title = title;
    this.desc = desc;
    this.tag = tag;
  }
}

/** 三种星际身份 — 与小程序 CARDS + IDENTITY_LABELS 同源 */
const ONBOARDING_CARDS: IdentityCard[] = [
  new IdentityCard('explorer', '🚀', '星际探索者',
    '正在寻找新的职业星球 · 渴望找到属于自己的轨道', '最多人选择'),
  new IdentityCard('captain', '👨\u200d✈️', '舰队舰长',
    '组建你的3人舰队 · 带领船员探索未知星域', '组队模式'),
  new IdentityCard('wanderer', '🌌', '星际漫游者',
    '不着急着陆 · 先在各个星球间随意漂流看看', '佛系模式')
];

@Entry
@Component
struct OnboardingPage {
  @State saving: boolean = false;
  private gameApi: GameApi | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式：仅本地保存身份
    }
  }

  private async onSelect(card: IdentityCard): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;

    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      await IdentityStore.save(ctx, card.type);
    }
    AppStorage.setOrCreate('px_identity', card.type);

    if (this.gameApi !== null) {
      const payload: Record<string, Object> = { 'identity': card.type };
      try {
        await this.gameApi.profileSync(payload);
      } catch (_) {
        // 同步失败不阻断：本地身份已落盘，下次档案同步兜底
      }
    }

    router.replaceUrl({ url: 'pages/GamePage' });
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          // 品牌标头
          Row() {
            Text('Planet')
              .fontSize(Typography.FontHeading)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
            Text('X')
              .fontSize(Typography.FontHeading)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.Brand)
          }
          .margin({ top: Spacing.Space3XL })

          Text($r('app.string.onboarding_slogan'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .letterSpacing(3)
            .margin({ top: Spacing.SpaceSM })

          Text($r('app.string.onboarding_lead'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .textAlign(TextAlign.Center)
            .margin({ top: Spacing.SpaceMD, left: Spacing.SpaceML, right: Spacing.SpaceML })

          Text($r('app.string.onboarding_ask'))
            .fontSize(Typography.FontDisplay)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceXL, bottom: Spacing.SpaceMD })

          ForEach(ONBOARDING_CARDS, (card: IdentityCard) => {
            Column() {
              Text(card.emoji)
                .fontSize(28)

              Text(card.title)
                .fontSize(Typography.FontSubtitle)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextPrimary)
                .margin({ top: Spacing.SpaceSM })

              Text(card.desc)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextTertiary)
                .lineHeight(Typography.LineBody)
                .margin({ top: Spacing.SpaceSM })

              Text(card.tag)
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.HarmonyBlue)
                .backgroundColor(Colors.HarmonyBlueSoft)
                .borderRadius(Spacing.RadiusCapsule)
                .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 3, bottom: 3 })
                .margin({ top: Spacing.SpaceMD })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(Spacing.SpaceML)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusLG)
            .border({ width: 1, color: Colors.BorderLight })
            .margin({ bottom: Spacing.SpaceMD })
            .onClick(() => {
              this.onSelect(card);
            })
          }, (card: IdentityCard) => card.type)

          if (this.saving) {
            LoadingProgress()
              .width(24)
              .height(24)
              .color(Colors.HarmonyBlue)
              .margin({ top: Spacing.SpaceSM })
          }
        }
        .width('100%')
        .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, bottom: Spacing.Space3XL })
        .alignItems(HorizontalAlign.Center)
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
}
