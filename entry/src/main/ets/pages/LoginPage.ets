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
        Button('← 返回')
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
        Text(this.isRegisterMode ? '注册 PlanetX' : '欢迎回来')
          .fontSize(Typography.FontDisplay)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(Typography.LineDisplay)
          .margin({ top: Spacing.SpaceXL, bottom: Spacing.SpaceSM })

        Text(this.isRegisterMode ? '创建你的求职账号' : '登录后同步人格与求职数据')
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextTertiary)
          .lineHeight(Typography.LineBody)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML })

      Column() {
        if (this.isRegisterMode) {
          TextInput({ placeholder: '姓名', text: this.name })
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

        TextInput({ placeholder: '邮箱地址', text: this.email })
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

        TextInput({ placeholder: '密码（至少8位）', text: this.password })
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

        Button(this.isLoading ? '处理中...' : (this.isRegisterMode ? '注册' : '登录'))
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
          Text(this.isRegisterMode ? '已有账号？' : '还没有账号？')
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextTertiary)

          Text(this.isRegisterMode ? '登录' : '注册')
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
          Text('  或  ')
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextTertiary)
          Divider()
            .strokeWidth(1)
            .color(Colors.BorderLight)
            .layoutWeight(1)
        }
        .width('80%')
        .margin({ top: Spacing.SpaceLG })

        Button(this.isHuaweiLoading ? '授权中...' : '华为账号登录')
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
        Span('登录即表示你同意 PlanetX ')
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
        Span('服务条款')
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.HarmonyBlue)
          .onClick((): void => {
            this.openExternalUrl(TERMS_URL);
          })
        Span(' 和 ')
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.TextTertiary)
        Span('隐私政策')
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
        title: '链接安全提醒',
        message: `安全检测发现该链接存在风险（${result.threatLabel}），已阻止打开。\n${url}`,
        primaryButton: {
          value: '知道了',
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
      this.errorMsg = '请输入邮箱地址';
      return;
    }
    if (!this.password || this.password.length < 8) {
      this.errorMsg = '密码至少需要8个字符';
      return;
    }
    if (this.isRegisterMode && !this.name.trim()) {
      this.errorMsg = '请输入你的姓名';
      return;
    }

    if (!this.authAdapter) {
      this.errorMsg = '认证服务未初始化，请重启应用';
      return;
    }

    this.isLoading = true;

    try {
      const response: AuthResponse = this.isRegisterMode
        ? await this.authAdapter.register(this.email.trim(), this.password, this.name.trim())
        : await this.authAdapter.loginWithEmail(this.email.trim(), this.password);

      if (response.success) {
        this.successMsg = this.isRegisterMode ? '注册成功！正在返回...' : '登录成功！正在返回...';
        setTimeout(() => {
          router.replaceUrl({ url: 'pages/GamePage' });
        }, 1000);
      } else {
        this.errorMsg = response.error || '操作失败，请重试';
      }
    } catch (error) {
      this.errorMsg = '无法连接服务器 (后端可能未启动)';
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 华为账号一键登录 — 调用 Account Kit 获取 authorizationCode
   * 然后通过后端 /v1/auth/huawei 完成认证
   */
  async handleHuaweiLogin(): Promise<void> {
    this.errorMsg = '';
    this.successMsg = '';

    if (!this.authAdapter) {
      this.errorMsg = '认证服务未初始化，请重启应用';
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
        this.errorMsg = '授权失败，未能获取授权码';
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
        this.successMsg = '华为账号登录成功！';
        setTimeout(() => {
          router.replaceUrl({ url: 'pages/GamePage' });
        }, 1000);
      } else {
        this.errorMsg = authResponse.error || '华为登录失败';
      }
    } catch (error) {
      const err = error as BusinessError;
      if (err.code === 1001502012 || err.code === 1001502002) {
        // 1001502012 用户取消授权 / 1001502002 应用未授权，不展示错误
        this.errorMsg = '';
      } else if (err.code === 1001502003) {
        this.errorMsg = '华为账号应用配置缺失（client_id 未配置或 Profile 无效），请在 AGC 检查';
      } else if (err.code === 1001500001) {
        this.errorMsg = '应用签名证书指纹校验失败，请在 AGC 配置证书指纹';
      } else if (err.code === 1001502005 || err.code === 1001600001) {
        this.errorMsg = '网络错误，请检查网络后重试';
      } else {
        this.errorMsg = `华为授权失败 (${err.code}: ${err.message})`;
      }
    } finally {
      this.isHuaweiLoading = false;
      this.isLoading = false;
    }
  }
}
