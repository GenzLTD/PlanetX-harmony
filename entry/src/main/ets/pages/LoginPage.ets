/**
 * 登录页 — 邮箱登录/注册 + 华为账号一键登录（默认）；短信验证码登录代码保留
 * （招聘会 US1，对标 691；提审版 LOGIN_SMS_ENABLED=false 时短信 Tab 不渲染，US2）
 *
 * 短信模式：粤聚英才品牌头 + 手机号验证码登录标题 + 大陆/港澳台身份切换 +
 * 手机号/验证码表单 + 获取验证码 60s 倒计时 + 「登录 / 注册」+
 * 「验证码30分钟有效，重新获取后旧验证码失效」提示 + 「取消并返回」。
 * 邮箱模式：保留既有邮箱登录/注册 + 华为账号一键登录（零回归）。
 */

import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { authentication } from '@kit.AccountKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter, INetworkAdapter } from '../platform-adapter/interfaces';
import type { AuthResponse, SmsSendCodeResult } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { JobFairConsent } from '../common/JobFairConsent';
import { IdentityStore } from '../common/IdentityStore';
import { UrlSafety, UrlSafetyResult, UrlSafetyVerdict } from '../security/UrlSafety';

const PRIVACY_URL = 'https://genz.ltd/legal/privacy.html';
const TERMS_URL = 'https://genz.ltd/legal/terms.html';
const HUAWEI_RED = '#DB2D35';
const COUNTDOWN_SECONDS = 60;

/**
 * 提审版短信登录编译期门（US2）：false 时短信登录 Tab 不渲染、默认落在邮箱 Tab。
 * 短信登录相关方法、路由、状态代码全部保留，招聘会场景需要时改回 true 即可恢复。
 */
const LOGIN_SMS_ENABLED = false;

@Entry
@Component
struct LoginPage {
  // 登录默认走邮箱。短信是某一场招聘会的入场方式，不作为全站默认。
  @State loginMode: string = 'email';
  // ── 短信模式状态 ──
  @State region: string = 'cn';
  @State phone: string = '';
  @State smsCode: string = '';
  @State countdown: number = 0;
  @State isCodeSending: boolean = false;
  // ── 邮箱模式状态 ──
  @State email: string = '';
  @State password: string = '';
  @State name: string = '';
  @State isRegisterMode: boolean = false;
  @State isHuaweiLoading: boolean = false;
  // ── 共享状态 ──
  @State isLoading: boolean = false;
  @State errorMsg: string = '';
  @State successMsg: string = '';

  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;
  private countdownTimer: number = -1;

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    if (adapters) {
      this.authAdapter = adapters.auth;
      this.networkAdapter = adapters.network;
    }
  }

  aboutToDisappear(): void {
    this.stopCountdown();
  }

  // ==================== 校验 ====================

  private isValidPhone(): boolean {
    const digits: string = this.phone.replace(/[\s-]/g, '');
    if (this.region === 'cn') {
      return /^1\d{10}$/.test(digits);
    }
    return /^\+?\d{6,20}$/.test(digits);
  }

  private isValidSmsCode(): boolean {
    return this.smsCode.trim().length === 6;
  }

  // ==================== 倒计时 ====================

  private startCountdown(): void {
    this.countdown = COUNTDOWN_SECONDS;
    this.countdownTimer = setInterval(() => {
      if (this.countdown > 0) {
        this.countdown -= 1;
      }
      if (this.countdown <= 0) {
        this.stopCountdown();
      }
    }, 1000);
  }

  private stopCountdown(): void {
    if (this.countdownTimer >= 0) {
      clearInterval(this.countdownTimer);
      this.countdownTimer = -1;
    }
    if (this.countdown < 0) {
      this.countdown = 0;
    }
  }

  /** 获取验证码按钮文案 */
  private codeBtnLabel(): string {
    if (this.countdown > 0) {
      return Res.getf($r('app.string.jf_resend_in'), this.countdown.toString());
    }
    return Res.get($r('app.string.jf_get_code'));
  }

  // ==================== 短信登录 ====================

  private async handleSendCode(): Promise<void> {
    this.errorMsg = '';
    if (!this.isValidPhone()) {
      this.errorMsg = Res.get($r('app.string.jf_phone_invalid'));
      return;
    }
    if (this.countdown > 0 || this.isCodeSending) {
      return; // 防抖
    }
    if (!this.authAdapter) {
      this.errorMsg = Res.get($r('app.string.login_err_auth_not_ready'));
      return;
    }

    this.isCodeSending = true;
    try {
      const result: SmsSendCodeResult = await this.authAdapter.sendSmsCode(this.phone.trim(), this.region);
      if (result.success) {
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_code_sent')), duration: 1500 });
        this.startCountdown();
        // 开发通道：本地/联调环境回带验证码，自动填入便于验收（FR-012）
        if (result.devCode && result.devCode.length > 0) {
          this.smsCode = result.devCode;
        }
      } else {
        this.errorMsg = result.error || Res.get($r('app.string.jf_code_send_limit'));
      }
    } catch (_error) {
      this.errorMsg = Res.get($r('app.string.jf_network_error'));
    } finally {
      this.isCodeSending = false;
    }
  }

  private async handleSmsLogin(): Promise<void> {
    this.errorMsg = '';
    this.successMsg = '';

    if (!this.isValidPhone()) {
      this.errorMsg = Res.get($r('app.string.jf_phone_invalid'));
      return;
    }
    if (!this.isValidSmsCode()) {
      this.errorMsg = Res.get($r('app.string.jf_code_wrong'));
      return;
    }
    if (!this.authAdapter) {
      this.errorMsg = Res.get($r('app.string.login_err_auth_not_ready'));
      return;
    }

    this.isLoading = true;
    try {
      const response: AuthResponse =
        await this.authAdapter.loginWithSms(this.phone.trim(), this.smsCode.trim(), this.region);
      if (response.success) {
        this.successMsg = Res.get($r('app.string.login_success_login'));
        // 招聘会个人化端点均要求 jobseeker_core 授权（PIPL 单独同意）：
        // 登录成功后一次性引导授权，用户拒绝不阻塞进入应用
        if (this.networkAdapter) {
          await JobFairConsent.guideAfterLogin(this.networkAdapter);
        }
        setTimeout(() => {
          this.enterApp();
        }, 500);
      } else {
        // 验证码错误/过期统一提示，不跳转
        this.errorMsg = response.error || Res.get($r('app.string.jf_code_wrong'));
      }
    } catch (_error) {
      this.errorMsg = Res.get($r('app.string.login_err_server_unreachable'));
    } finally {
      this.isLoading = false;
    }
  }

  // ==================== 邮箱登录（既有逻辑保留） ====================

  private async openExternalUrl(url: string): Promise<void> {
    // 打开浏览器前进行外链安全检测（防钓鱼/防恶意）
    const result: UrlSafetyResult = await UrlSafety.check(url);
    if (result.verdict === UrlSafetyVerdict.RISK) {
      this.getUIContext().showAlertDialog({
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
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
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

      const controller = new authentication.AuthenticationController(this.getUIContext().getHostContext() as common.UIAbilityContext);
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

  /**
   * 登录完成后的去向（镜像小程序 enter.ts）：
   * 无星际身份先进引导页选择，否则直接进母舰。
   */
  private async enterApp(): Promise<void> {
    const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
    const identity: string = hostCtx !== undefined ? await IdentityStore.load(hostCtx) : '';
    if (identity.length === 0) {
      this.getUIContext().getRouter().replaceUrl({ url: 'pages/OnboardingPage' });
    } else {
      this.getUIContext().getRouter().replaceUrl({ url: 'pages/GamePage' });
    }
  }

  // ==================== 构建 ====================

  @Builder
  SegmentedRegion() {
    Row() {
      Text($r('app.string.jf_region_cn'))
        .fontSize(Typography.FontBody)
        .fontWeight(this.region === 'cn' ? Typography.WeightMedium : Typography.WeightNormal)
        .fontColor(this.region === 'cn' ? Colors.HarmonyBlue : Colors.TextSecondary)
        .textAlign(TextAlign.Center)
        .height(36)
        .layoutWeight(1)
        .backgroundColor(this.region === 'cn' ? Colors.TagBlueBg : Colors.BgCard)
        .borderRadius({ topLeft: Spacing.RadiusCapsule, bottomLeft: Spacing.RadiusCapsule })
        .border({ width: 1, color: this.region === 'cn' ? Colors.HarmonyBlue : Colors.BorderLight })
        .onClick(() => {
          this.region = 'cn';
        })

      Text($r('app.string.jf_region_hmt'))
        .fontSize(Typography.FontBody)
        .fontWeight(this.region === 'hmt_overseas' ? Typography.WeightMedium : Typography.WeightNormal)
        .fontColor(this.region === 'hmt_overseas' ? Colors.HarmonyBlue : Colors.TextSecondary)
        .textAlign(TextAlign.Center)
        .height(36)
        .layoutWeight(1)
        .backgroundColor(this.region === 'hmt_overseas' ? Colors.TagBlueBg : Colors.BgCard)
        .borderRadius({ topRight: Spacing.RadiusCapsule, bottomRight: Spacing.RadiusCapsule })
        .border({ width: 1, color: this.region === 'hmt_overseas' ? Colors.HarmonyBlue : Colors.BorderLight })
        .onClick(() => {
          this.region = 'hmt_overseas';
        })
    }
    .width('100%')
    .margin({ top: Spacing.SpaceLG })
  }

  @Builder
  SmsLoginForm() {
    Column() {
      // 品牌头 + 标题
      Column() {
        Text($r('app.string.jf_login_brand'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.HarmonyBlue)
          .fontWeight(Typography.WeightMedium)

        Text($r('app.string.jf_login_title'))
          .fontSize(Typography.FontDisplay)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(Typography.LineDisplay)
          .margin({ top: Spacing.SpaceSM })

        Text($r('app.string.jf_login_first_hint'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .lineHeight(Typography.LineBody)
          .margin({ top: Spacing.SpaceXS })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .margin({ top: Spacing.SpaceXL })

      // 身份切换
      this.SegmentedRegion()

      // 手机号
      Text($r('app.string.jf_label_phone'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextSecondary)
        .width('100%')
        .margin({ top: Spacing.SpaceLG })

      TextInput({ placeholder: this.region === 'cn' ? '13808835745' : '85212345678', text: this.phone })
        .width('100%')
        .height(Spacing.InputHeight)
        .fontSize(Typography.FontTitle)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusMD)
        .type(InputType.PhoneNumber)
        .margin({ top: Spacing.SpaceSM })
        .onChange((value: string) => {
          this.phone = value;
        })

      // 验证码
      Text($r('app.string.jf_label_code'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextSecondary)
        .width('100%')
        .margin({ top: Spacing.SpaceMD })

      Row() {
        TextInput({ placeholder: $r('app.string.jf_code_placeholder'), text: this.smsCode })
          .height(Spacing.InputHeight)
          .fontSize(Typography.FontTitle)
          .backgroundColor(Colors.BgPage)
          .borderRadius(Spacing.RadiusMD)
          .type(InputType.Number)
          .layoutWeight(1)
          .margin({ top: Spacing.SpaceSM })
          .onChange((value: string) => {
            this.smsCode = value;
          })

        Button(this.codeBtnLabel())
          .fontSize(Typography.FontCaption)
          .fontWeight(Typography.WeightMedium)
          .fontColor(this.countdown > 0 ? Colors.TextTertiary : Colors.HarmonyBlue)
          .backgroundColor(Colors.TagBlueBg)
          .borderRadius(Spacing.RadiusCapsule)
          .height(36)
          .enabled(this.countdown <= 0 && !this.isCodeSending)
          .margin({ left: Spacing.SpaceSM, top: Spacing.SpaceSM })
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .onClick(() => {
            this.handleSendCode();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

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

      // 登录 / 注册
      Button(this.isLoading ? $r('app.string.login_btn_processing') : $r('app.string.jf_login_register_btn'))
        .width('100%')
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextInverse)
        .backgroundColor(Colors.HarmonyBlue)
        .borderRadius(Spacing.RadiusCapsule)
        .enabled(!this.isLoading)
        .margin({ top: Spacing.SpaceXL })
        .onClick(() => {
          this.handleSmsLogin();
        })

      // 有效期提示
      Text($r('app.string.jf_code_validity_hint'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .lineHeight(Typography.LineCaption)
        .margin({ top: Spacing.SpaceMS })
        .width('100%')

      // 取消并返回
      Text($r('app.string.jf_cancel_and_back'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.HarmonyBlue)
        .margin({ top: Spacing.SpaceXL })
        .onClick(() => {
          this.getUIContext().getRouter().back();
        })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })
  }

  @Builder
  EmailLoginForm() {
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
    }
    .width('100%')
    .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })
  }

  build() {
    Column() {
      Row() {
        Button($r('app.string.login_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.HarmonyBlue)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, top: Spacing.SpaceMS })

      // 登录方式分段：短信 / 邮箱（提审版 LOGIN_SMS_ENABLED=false 时不渲染，仅邮箱登录）
      if (LOGIN_SMS_ENABLED) {
        Row() {
          Text($r('app.string.jf_login_tab_sms'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.loginMode === 'sms' ? Typography.WeightMedium : Typography.WeightNormal)
            .fontColor(this.loginMode === 'sms' ? Colors.HarmonyBlue : Colors.TextSecondary)
            .textAlign(TextAlign.Center)
            .height(36)
            .layoutWeight(1)
            .backgroundColor(this.loginMode === 'sms' ? Colors.TagBlueBg : Colors.BgCard)
            .borderRadius({ topLeft: Spacing.RadiusCapsule, bottomLeft: Spacing.RadiusCapsule })
            .border({ width: 1, color: this.loginMode === 'sms' ? Colors.HarmonyBlue : Colors.BorderLight })
            .onClick(() => {
              this.loginMode = 'sms';
              this.errorMsg = '';
              this.successMsg = '';
            })

          Text($r('app.string.jf_login_tab_email'))
            .fontSize(Typography.FontBody)
            .fontWeight(this.loginMode === 'email' ? Typography.WeightMedium : Typography.WeightNormal)
            .fontColor(this.loginMode === 'email' ? Colors.HarmonyBlue : Colors.TextSecondary)
            .textAlign(TextAlign.Center)
            .height(36)
            .layoutWeight(1)
            .backgroundColor(this.loginMode === 'email' ? Colors.TagBlueBg : Colors.BgCard)
            .borderRadius({ topRight: Spacing.RadiusCapsule, bottomRight: Spacing.RadiusCapsule })
            .border({ width: 1, color: this.loginMode === 'email' ? Colors.HarmonyBlue : Colors.BorderLight })
            .onClick(() => {
              this.loginMode = 'email';
              this.errorMsg = '';
              this.successMsg = '';
            })
        }
        .width('100%')
        .margin({ top: Spacing.SpaceSM })
      }

      Scroll() {
        Column() {
          if (LOGIN_SMS_ENABLED && this.loginMode === 'sms') {
            this.SmsLoginForm()
          } else {
            this.EmailLoginForm()
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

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
}
