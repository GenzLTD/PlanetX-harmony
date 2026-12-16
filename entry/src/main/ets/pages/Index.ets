/**
 * 启动页（splash）— 平台初始化 + 首启隐私门
 *
 * 隐私门对齐小程序 pages/splash（P-01）：
 * - 完整运营主体元信息 + 隐私摘要滚动区；
 * - 双勾选：阅读并同意《隐私政策》 + 年满 14 周岁（P-02）；
 * - 未同意前不发任何网络请求（AGC 提审硬要求）。
 * 平台初始化完成后检查登录态与星际身份，决定首屏去向（enter 语义）。
 */


import { common } from '@kit.AbilityKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter } from '../platform-adapter/interfaces';
import { PrivacyStore } from '../security/PrivacyStore';
import { IdentityStore } from '../common/IdentityStore';
import { LegalInfo, LEGAL_PRIVACY_SUMMARY } from '../shared-core/constants/LegalConstants';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Entry
@Component
struct Index {
  @State statusText: string = Res.get($r('app.string.idx_status_initializing'));
  @State showPrivacyGate: boolean = false;
  @State privacyChecked: boolean = false;
  @State ageChecked: boolean = false;
  @StorageLink('px_privacy_agreed') privacyAgreed: boolean = false;
  @StorageLink('px_age_confirmed') ageConfirmed: boolean = false;
  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      PrivacyStore.loadAgeConfirmed(ctx).then((confirmed: boolean) => {
        this.ageConfirmed = confirmed;
        this.ageChecked = confirmed;
        this.enterFlow();
      });
    } else {
      this.enterFlow();
    }
  }

  /** 隐私 + 年龄双确认通过才进业务流；否则弹门 */
  private enterFlow(): void {
    if (this.privacyAgreed && this.ageConfirmed) {
      this.bootstrap();
    } else {
      this.statusText = Res.get($r('app.string.idx_status_wait_privacy'));
      this.showPrivacyGate = true;
    }
  }

  private onTogglePrivacy(): void {
    this.privacyChecked = !this.privacyChecked;
  }

  private onToggleAge(): void {
    this.ageChecked = !this.ageChecked;
  }

  /** 同意并继续：双勾选校验 → 双持久化 → 进业务流 */
  private onAgree(): void {
    if (!this.privacyChecked) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.idx_toast_need_privacy'), duration: 2500 });
      return;
    }
    if (!this.ageChecked) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.idx_toast_need_age'), duration: 2500 });
      return;
    }
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      PrivacyStore.saveAgreed(ctx);
      PrivacyStore.saveAgeConfirmed(ctx);
    }
    this.privacyAgreed = true;
    this.ageConfirmed = true;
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

  /** 打开站内法务页（完整政策/用户协议；未登录时授权区降级为静态说明） */
  private openLegalPage(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LegalPage' });
  }

  /** 登录后去向：无星际身份先进引导页，否则进母舰（镜像小程序 enter.ts） */
  private async resolveLoggedInTarget(): Promise<string> {
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      const identity: string = await IdentityStore.load(ctx);
      if (identity.length === 0) {
        return 'pages/OnboardingPage';
      }
    }
    return 'pages/GamePage';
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
            setTimeout(() => { this.getUIContext().getRouter().replaceUrl({ url: 'pages/GamePage' }); }, 800);
            return;
          }
        }
      }

      this.statusText = Res.get($r('app.string.idx_status_loaded'));

      // 检查登录态：已登录 → 引导页或母舰，未登录 → 登录页
      const isLoggedIn = this.authAdapter ? await this.authAdapter.isLoggedIn() : false;
      const targetPage = isLoggedIn ? await this.resolveLoggedInTarget() : 'pages/LoginPage';

      setTimeout(() => {
        this.getUIContext().getRouter().replaceUrl({ url: targetPage });
      }, 500);
    } catch (error) {
      this.statusText = Res.getf($r('app.string.idx_status_init_failed'), String(error));
      setTimeout(() => {
        this.getUIContext().getRouter().replaceUrl({ url: 'pages/GamePage' });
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
        .margin({ top: 120 })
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

      // 首启隐私门：双确认前不进入任何业务流程
      if (this.showPrivacyGate) {
        Column() {
          Column() {
            Text($r('app.string.idx_privacy_title'))
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)

            // 运营主体元信息
            Text(`运营主体 ${LegalInfo.OPERATOR_NAME} · ${LegalInfo.OPERATOR_CONTACT}`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceSM })
            Text(`ICP ${LegalInfo.OPERATOR_ICP}`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
              .margin({ top: 2 })
            Text(`注册地址 ${LegalInfo.OPERATOR_ADDRESS}`)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
              .margin({ top: 2 })

            // 隐私摘要滚动区
            Scroll() {
              Text(LEGAL_PRIVACY_SUMMARY)
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.TextSecondary)
                .lineHeight(Typography.LineCaption)
            }
            .constraintSize({ maxHeight: 140 })
            .width('100%')
            .backgroundColor(Colors.BgSurface)
            .borderRadius(Spacing.RadiusMD)
            .padding(Spacing.SpaceMD)
            .margin({ top: Spacing.SpaceMD })
            .scrollBar(BarState.Auto)
            .align(Alignment.Top)

            // 勾选 1：阅读并同意隐私政策
            Row() {
              Row() {
                if (this.privacyChecked) {
                  Text('✓')
                    .fontSize(13)
                    .fontWeight(Typography.WeightBold)
                    .fontColor(Colors.TextInverse)
                }
              }
              .width(20)
              .height(20)
              .borderRadius(4)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.privacyChecked ? Colors.HarmonyBlue : Color.Transparent)
              .border({
                width: this.privacyChecked ? 0 : 1.5,
                color: Colors.BorderDefault
              })

              Text($r('app.string.idx_privacy_check_label'))
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextPrimary)
                .margin({ left: Spacing.SpaceMD })
            }
            .width('100%')
            .margin({ top: Spacing.SpaceLG })
            .onClick(() => {
              this.onTogglePrivacy();
            })

            // 勾选 2：年满 14 周岁
            Row() {
              Row() {
                if (this.ageChecked) {
                  Text('✓')
                    .fontSize(13)
                    .fontWeight(Typography.WeightBold)
                    .fontColor(Colors.TextInverse)
                }
              }
              .width(20)
              .height(20)
              .borderRadius(4)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.ageChecked ? Colors.HarmonyBlue : Color.Transparent)
              .border({
                width: this.ageChecked ? 0 : 1.5,
                color: Colors.BorderDefault
              })

              Text($r('app.string.idx_age_check_label'))
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextPrimary)
                .margin({ left: Spacing.SpaceMD })
            }
            .width('100%')
            .margin({ top: Spacing.SpaceSM })
            .onClick(() => {
              this.onToggleAge();
            })

            // 阅读完整隐私政策（站内法务页）
            Text($r('app.string.idx_privacy_full_link'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.HarmonyBlue)
              .margin({ top: Spacing.SpaceMD })
              .onClick(() => {
                this.openLegalPage();
              })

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
        .backgroundColor('rgba(24,36,49,0.45)')
      }
    }
    .width('100%')
    .height('100%')
  }
}
