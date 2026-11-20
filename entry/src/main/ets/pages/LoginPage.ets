/**
 * 登录页 — 邮箱登录/注册（浅色元服务风格）
 */
import { router } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { authentication } from '@kit.AccountKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter } from '../platform-adapter/interfaces';
import type { AuthResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { IdentityStore } from '../common/IdentityStore';
import { UrlSafety, UrlSafetyResult, UrlSafetyVerdict } from '../security/UrlSafety';

const PRIVACY_URL = 'https://genz.ltd/legal/privacy.html';
const TERMS_URL = 'https://genz.ltd/legal/terms.html';
const HUAWEI_RED = '#DB2D35';

@Entry
@Component
struct LoginPage {
  @State email: string = '';
  @State password: string = '';
  @State name: string = '';
  @State isRegisterMode: boolean = false;
  @State isLoading: boolean = false;
  @State isHuaweiLoading: boolean = false;
  @State errorMsg: string = '';
  @State successMsg: string = '';

  private authAdapter: IAuthAdapter | null = null;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    if (adapters) {
      this.authAdapter = adapters.auth;
    }
  }

  build() {
    Column() {
      Row() {
        Button($r('app.string.login_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.HarmonyBlue)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            router.replaceUrl({ url: 'pages/GamePage' });
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, top: Spacing.SpaceMS })

      Column() {
        Text(this.isRegisterMode ? $r('app.string.login_title_register') : $r('app.string.login_title_login'))
          .fontSize(Typography.FontDisplay)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(Typography.LineDisplay)
          .margin({ top: Spacing.SpaceXL, bottom: Spacing.SpaceSM })

        Text(this.isRegisterMode ? $r('app.string.login_subtitle_register') : $r('app.string.login_subtitle_login'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .lineHeight(Typography.LineBody)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })

      Column() {
        if (this.isRegisterMode) {
          TextInput({ placeholder: $r('app.string.login_placeholder_name'), text: this.name })
            .width('100%')
            .height(Spacing.InputHeight)
            .fontSize(Typography.FontTitle)
            .backgroundColor(Colors.BgPage)
            .borderRadius(Spacing.RadiusMD)
            .margin({ top: Spacing.SpaceXL })
            .onChange((value: string) => {
              this.name = value;
            })
        }

        TextInput({ placeholder: $r('app.string.login_placeholder_email'), text: this.email })
          .width('100%')
          .height(Spacing.InputHeight)
          .fontSize(Typography.FontTitle)
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusMD)
          .type(InputType.Email)
          .margin({ top: Spacing.SpaceMD })
          .onChange((value: string) => {
            this.email = value;
          })

        TextInput({ placeholder: $r('app.string.login_placeholder_password'), text: this.password })
          .width('100%')
          .height(Spacing.InputHeight)
          .fontSize(Typography.FontTitle)
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusMD)
          .type(InputType.Password)
          .margin({ top: Spacing.SpaceMS })
          .onChange((value: string) => {
            this.password = value;
          })

        if (this.errorMsg) {
          Text(this.errorMsg)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.Danger)
            .margin({ top: Spacing.SpaceMS })
            .width('100%')
        }

        if (this.successMsg) {
          Text(this.successMsg)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.Success)
            .margin({ top: Spacing.SpaceMS })
            .width('100%')
        }

        Button(this.isLoading ? $r('app.string.login_btn_processing') : (this.isRegisterMode ? $r('app.string.login_btn_register') : $r('app.string.login_btn_login')))
          .width('100%')
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .enabled(!this.isLoading)
          .margin({ top: Spacing.SpaceLG })
          .onClick(() => {
            this.handleSubmit();
          })

        Row() {
          Text(this.isRegisterMode ? $r('app.string.login_has_account') : $r('app.string.login_no_account'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)

          Text(this.isRegisterMode ? $r('app.string.login_btn_login') : $r('app.string.login_btn_register'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.HarmonyBlue)
            .fontWeight(Typography.WeightMedium)
            .onClick(() => {
              this.isRegisterMode = !this.isRegisterMode;
              this.errorMsg = '';
              this.successMsg = '';
            })
        }
        .margin({ top: Spacing.SpaceML })
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })

      // 华为账号一键登录
      Column() {
        Row() {
          Divider()
            .strokeWidth(1)
            .color(Colors.BorderLight)
            .layoutWeight(1)
          Text($r('app.string.login_or'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextTertiary)
          Divider()
            .strokeWidth(1)
            .color(Colors.BorderLight)
            .layoutWeight(1)
        }
        .width('80%')
        .margin({ top: Spacing.SpaceLG })

        Button(this.isHuaweiLoading ? $r('app.string.login_btn_huawei_authorizing') : $r('app.string.login_btn_huawei_login'))
          .width('100%')
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Color.White)
          .backgroundColor(HUAWEI_RED)
          .borderRadius(Spacing.RadiusCapsule)
          .enabled(!this.isHuaweiLoading && !this.isLoading)
          .margin({ top: Spacing.SpaceMD })
          .onClick(() => {
            this.handleHuaweiLogin();
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })

      Blank()

      // 隐私政策 / 服务条款可点击（提审硬要求）
      Text() {
        Span($r('app.string.login_terms_prefix'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
        Span($r('app.string.login_terms_of_service'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.HarmonyBlue)
          .onClick((): void => {
            this.openExternalUrl(TERMS_URL);
          })
        Span($r('app.string.login_terms_and'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
        Span($r('app.string.login_privacy_policy'))
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.HarmonyBlue)
          .onClick((): void => {
            this.openExternalUrl(PRIVACY_URL);
          })
      }
      .margin({ bottom: Spacing.SpaceML })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgCard)
  }

  private async openExternalUrl(url: string): Promise<void> {
    // 打开浏览器前进行外链安全检测（防钓鱼/防恶意）
    const result: UrlSafetyResult = await UrlSafety.check(url);
    if (result.verdict === UrlSafetyVerdict.RISK) {
      AlertDialog.show({
        title: $r('app.string.login_url_risk_title'),
        message: Res.getf($r('app.string.login_url_risk_message'), result.threatLabel, url),
        primaryButton: {
          value: $r('app.string.login_dialog_got_it'),
          action: (): void => {
          }
        }
      });
      return;
    }
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      ctx.openLink(url);
    } catch (_e) {
      // 打开失败不阻断登录
    }
  }

  async handleSubmit(): Promise<void> {
    this.errorMsg = '';
    this.successMsg = '';

    if (!this.email || this.email.trim().length === 0) {
      this.errorMsg = Res.get($r('app.string.login_err_email_required'));
      return;
    }
    if (!this.password || this.password.length < 8) {
      this.errorMsg = Res.get($r('app.string.login_err_password_short'));
      return;
    }
    if (this.isRegisterMode && !this.name.trim()) {
      this.errorMsg = Res.get($r('app.string.login_err_name_required'));
      return;
    }

    if (!this.authAdapter) {
      this.errorMsg = Res.get($r('app.string.login_err_auth_not_ready'));
      return;
    }

    this.isLoading = true;

    try {
      const response: AuthResponse = this.isRegisterMode
        ? await this.authAdapter.register(this.email.trim(), this.password, this.name.trim())
        : await this.authAdapter.loginWithEmail(this.email.trim(), this.password);

      if (response.success) {
        this.successMsg = this.isRegisterMode ? Res.get($r('app.string.login_success_register')) : Res.get($r('app.string.login_success_login'));
        setTimeout(() => {
          this.enterApp();
        }, 1000);
      } else {
        this.errorMsg = response.error || Res.get($r('app.string.login_err_operation_failed'));
      }
    } catch (error) {
      this.errorMsg = Res.get($r('app.string.login_err_server_unreachable'));
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 华为账号一键登录 — 调用 Account Kit 获取 authorizationCode
   * 然后通过后端 /v1/auth/huawei 完成认证
   */
  /**
   * 登录完成后的去向（镜像小程序 enter.ts）：
   * 无星际身份先进引导页选择，否则直接进母舰。
   */
  private async enterApp(): Promise<void> {
    const ctx = getContext(this);
    const identity: string = await IdentityStore.load(ctx);
    if (identity.length === 0) {
      router.replaceUrl({ url: 'pages/OnboardingPage' });
    } else {
      router.replaceUrl({ url: 'pages/GamePage' });
    }
  }

  async handleHuaweiLogin(): Promise<void> {
    this.errorMsg = '';
    this.successMsg = '';

    if (!this.authAdapter) {
      this.errorMsg = Res.get($r('app.string.login_err_auth_not_ready'));
      return;
    }

    this.isHuaweiLoading = true;

    try {
      // 1. 拉起华为账号授权页面
      const loginRequest = new authentication.HuaweiIDProvider().createLoginWithHuaweiIDRequest();
      loginRequest.forceLogin = true;
      loginRequest.state = util.generateRandomUUID();

      const controller = new authentication.AuthenticationController(getContext(this));
      const response = await controller.executeRequest(loginRequest) as authentication.LoginWithHuaweiIDResponse;

      const authorizationCode = response.data?.authorizationCode;
      if (!authorizationCode) {
        this.errorMsg = Res.get($r('app.string.login_err_no_auth_code'));
        return;
      }

      // 2. 将 authorizationCode 发送给后端换取 JWT
      this.isLoading = true;
      const authResponse = await this.authAdapter.loginWithHuawei(
        authorizationCode,
        this.email.trim(),
        this.password
      );

      if (authResponse.success) {
        this.successMsg = Res.get($r('app.string.login_success_huawei'));
        setTimeout(() => {
          this.enterApp();
        }, 1000);
      } else {
        this.errorMsg = authResponse.error || Res.get($r('app.string.login_err_huawei_login_failed'));
      }
    } catch (error) {
      const err = error as BusinessError;
      if (err.code === 1001502012 || err.code === 1001502002) {
        // 1001502012 用户取消授权 / 1001502002 应用未授权，不展示错误
        this.errorMsg = '';
      } else if (err.code === 1001502003) {
        this.errorMsg = Res.get($r('app.string.login_err_huawei_config_missing'));
      } else if (err.code === 1001500001) {
        this.errorMsg = Res.get($r('app.string.login_err_huawei_cert_mismatch'));
      } else if (err.code === 1001502005 || err.code === 1001600001) {
        this.errorMsg = Res.get($r('app.string.login_err_network'));
      } else {
        this.errorMsg = Res.getf($r('app.string.login_err_hw_fail'), `${err.code}`, `${err.message}`);
      }
    } finally {
      this.isHuaweiLoading = false;
      this.isLoading = false;
    }
  }
}
