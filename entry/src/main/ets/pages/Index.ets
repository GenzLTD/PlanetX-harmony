/**
 * 启动页 — 轻色简洁风格（情绪板）
 * 平台初始化完成后检查登录态，决定首屏去向
 * 首启隐私门：未同意《隐私政策》前不发任何网络请求（AGC 提审硬要求）
 */
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter } from '../platform-adapter/interfaces';
import { UrlSafety, UrlSafetyResult, UrlSafetyVerdict } from '../security/UrlSafety';
import { PrivacyStore } from '../security/PrivacyStore';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

const PRIVACY_URL = 'https://genz.ltd/legal/privacy.html';
const TERMS_URL = 'https://genz.ltd/legal/terms.html';

@Entry
@Component
struct Index {
  @State statusText: string = Res.get($r('app.string.idx_status_initializing'));
  @State showPrivacyGate: boolean = false;
  @StorageLink('px_privacy_agreed') privacyAgreed: boolean = false;
  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    if (this.privacyAgreed) {
      this.bootstrap();
    } else {
      this.statusText = Res.get($r('app.string.idx_status_wait_privacy'));
      this.showPrivacyGate = true;
    }
  }

  /** 同意隐私政策：状态经 @StorageLink 写回 AppStorage，并经 PrivacyStore（preferences）落盘 */
  private onAgree(): void {
    this.privacyAgreed = true;
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      PrivacyStore.saveAgreed(ctx);
    }
    this.showPrivacyGate = false;
    this.bootstrap();
  }

  /** 不同意：退出应用，不收集任何信息 */
  private onDecline(): void {
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      (ctx as common.UIAbilityContext).terminateSelf();
    }
  }

  private async openExternalUrl(url: string): Promise<void> {
    // 打开浏览器前进行外链安全检测（防钓鱼/防恶意）
    const result: UrlSafetyResult = await UrlSafety.check(url);
    if (result.verdict === UrlSafetyVerdict.RISK) {
      return;
    }
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.openLink(url);
    } catch (_e) {
      // 打开失败不阻断
    }
  }

  async bootstrap(): Promise<void> {
    try {
      this.statusText = Res.get($r('app.string.idx_status_connecting'));

      let retries = 0;
      while (true) {
        try {
          const adapters = PlatformAdapterFactory.getAdapters();
          this.authAdapter = adapters.auth;
          break;
        } catch (e) {
          await new Promise<void>(r => setTimeout(r, 200));
          retries++;
          if (retries >= 30) {
            this.statusText = Res.get($r('app.string.idx_status_timeout_offline'));
            setTimeout(() => { router.replaceUrl({ url: 'pages/GamePage' }); }, 800);
            return;
          }
        }
      }

      this.statusText = Res.get($r('app.string.idx_status_loaded'));

      // 检查登录态：已登录 → 首页，未登录 → 登录页
      const isLoggedIn = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      const targetPage = isLoggedIn ? 'pages/GamePage' : 'pages/LoginPage';

      setTimeout(() => {
        router.replaceUrl({ url: targetPage });
      }, 500);
    } catch (error) {
      this.statusText = Res.getf($r('app.string.idx_status_init_failed'), String(error));
      setTimeout(() => {
        router.replaceUrl({ url: 'pages/GamePage' });
      }, 2000);
    }
  }

  build() {
    Stack() {
      Column() {
        Column() {
          // 品牌色块代替 emoji，简洁轻量
          Row()
            .width(64)
            .height(64)
            .borderRadius(Spacing.RadiusLG)
            .backgroundColor(Colors.TagPurpleBg)
            .border({ width: 2, color: Colors.Purple })

          Text('PlanetX')
            .fontSize(Typography.FontDisplay)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .lineHeight(Typography.LineDisplay)
            .margin({ top: Spacing.SpaceMD })

          Text($r('app.string.idx_badge_assessment'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.Brand)
            .backgroundColor(Colors.TagBrandBg)
            .borderRadius(Spacing.RadiusSM)
            .padding({
              left: Spacing.SpaceSM,
              right: Spacing.SpaceSM,
              top: 2,
              bottom: 2
            })
            .margin({ top: Spacing.SpaceSM })

          Text($r('app.string.idx_slogan'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .lineHeight(Typography.LineBody)
            .margin({ top: Spacing.SpaceMS })
        }
        .margin({ top: 160 })
        .alignItems(HorizontalAlign.Center)

        Blank()

        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(Colors.HarmonyBlue)

          Text(this.statusText)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceMD })
        }
        .margin({ bottom: 80 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Colors.BgPage)

      // 首启隐私门：同意前不进入任何业务流程
      if (this.showPrivacyGate) {
        Column() {
          Column() {
            Text($r('app.string.idx_privacy_title'))
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)

            Text() {
              Span($r('app.string.idx_privacy_body_lead'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
              Span($r('app.string.idx_privacy_terms'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.HarmonyBlue)
                .onClick((): void => {
                  this.openExternalUrl(TERMS_URL);
                })
              Span($r('app.string.idx_privacy_and'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
              Span($r('app.string.idx_privacy_policy'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.HarmonyBlue)
                .onClick((): void => {
                  this.openExternalUrl(PRIVACY_URL);
                })
              Span($r('app.string.idx_privacy_body_tail'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
            }
            .lineHeight(Typography.LineBody)
            .margin({ top: Spacing.SpaceMD })

            Button($r('app.string.idx_btn_agree'))
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .margin({ top: Spacing.SpaceLG })
              .onClick(() => {
                this.onAgree();
              })

            Button($r('app.string.idx_btn_decline'))
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextTertiary)
              .backgroundColor(Color.Transparent)
              .borderRadius(Spacing.RadiusCapsule)
              .margin({ top: Spacing.SpaceSM })
              .onClick(() => {
                this.onDecline();
              })

            Text($r('app.string.idx_privacy_decline_note'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceMS })
          }
          .width('86%')
          .padding({
            left: Spacing.SpaceML,
            right: Spacing.SpaceML,
            top: Spacing.SpaceLG,
            bottom: Spacing.SpaceLG
          })
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusLG)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('rgba(0,0,0,0.45)')
      }
    }
    .width('100%')
    .height('100%')
  }
}
