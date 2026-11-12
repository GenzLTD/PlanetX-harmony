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
import { Colors, Spacing, Typography } from '../theme';

const PRIVACY_URL = 'https://genz.ltd/legal/privacy.html';
const TERMS_URL = 'https://genz.ltd/legal/terms.html';

@Entry
@Component
struct Index {
  @State statusText: string = '正在初始化...';
  @State showPrivacyGate: boolean = false;
  @StorageLink('px_privacy_agreed') privacyAgreed: boolean = false;
  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    if (this.privacyAgreed) {
      this.bootstrap();
    } else {
      this.statusText = '等待隐私协议确认';
      this.showPrivacyGate = true;
    }
  }

  /** 同意隐私政策：状态经 @StorageLink 写回 AppStorage 并由 PersistentStorage 落盘 */
  private onAgree(): void {
    this.privacyAgreed = true;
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
      this.statusText = '正在连接服务...';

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
            this.statusText = '初始化超时，进入离线模式';
            setTimeout(() => { router.replaceUrl({ url: 'pages/GamePage' }); }, 800);
            return;
          }
        }
      }

      this.statusText = '加载完成';

      // 检查登录态：已登录 → 首页，未登录 → 登录页
      const isLoggedIn = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      const targetPage = isLoggedIn ? 'pages/GamePage' : 'pages/LoginPage';

      setTimeout(() => {
        router.replaceUrl({ url: targetPage });
      }, 500);
    } catch (error) {
      this.statusText = '初始化失败: ' + String(error);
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

          Text('职场测评')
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

          Text('3分钟测试，解锁职场潜能')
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
            Text('欢迎使用 PlanetX')
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)

            Text() {
              Span('我们非常重视你的个人信息与隐私保护。使用本应用前，请阅读并同意')
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
              Span('《服务条款》')
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.HarmonyBlue)
                .onClick((): void => {
                  this.openExternalUrl(TERMS_URL);
                })
              Span('与')
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
              Span('《隐私政策》')
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.HarmonyBlue)
                .onClick((): void => {
                  this.openExternalUrl(PRIVACY_URL);
                })
              Span('。我们仅会依据隐私政策收集必要的信息（如账号邮箱、简历资料、测试答案），用于提供人格测评与求职服务。')
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextTertiary)
            }
            .lineHeight(Typography.LineBody)
            .margin({ top: Spacing.SpaceMD })

            Button('同意并继续')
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

            Button('不同意')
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

            Text('不同意并退出，应用不会收集你的任何信息')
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
