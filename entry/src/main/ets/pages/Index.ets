/**
 * 启动页 — 轻色元服务风格（情绪板）
 * 平台初始化完成后检查登录态，决定首屏去向
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter } from '../platform-adapter/interfaces';
import { Colors, Spacing, Typography } from '../theme';

@Entry
@Component
struct Index {
  @State statusText: string = '正在初始化...';
  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    this.bootstrap();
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

      // 🔐 检查登录态：已登录 → 首页，未登录 → 登录页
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
    Column() {
      Column() {
        // 品牌色块代替 emoji，符合元服务轻量气质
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

        Text('元服务')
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

        Text('—— 无需安装，即用即走 ——')
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
          .margin({ top: Spacing.SpaceLG })
      }
      .margin({ bottom: 80 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
