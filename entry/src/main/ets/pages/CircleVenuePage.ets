/**
 * 围坐会场页（壳层，对齐 iOS CircleVenueView）
 *
 * 只做壳：用已登录 JWT 经云端 /v1/auth/bridge（target: circle）换
 * circle_token，在 Web 组件里打开云端现成的 /circle/ 会场页；票以
 * document-start 脚本注入页面 sessionStorage（gfcc_circle_token），
 * 不出现在 URL。围坐内核（入场/席位/拍板句/attest/晋升/解散/嵌套圈）
 * 全在云端会场，本端不实现、不重做。
 *
 * origin 钉死 CLOUD_BASE（决策 2026-12-15）：本地联调时本地 JWT 到
 * 云端换票被拒 → 展示失败态「还进不了会场」，属预期行为。
 */
import { router } from '@kit.ArkUI';
import { http } from '@kit.NetworkKit';
import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter } from '../platform-adapter/interfaces';
import type { AuthUser } from '../platform-adapter/platform-types';
import { Res } from '../common/Res';
import { CLOUD_BASE } from '../shared-core/api/config';

/** 换票成功响应（HTTP 200） */
interface CircleBridgeOkResponse {
  circle_token?: string;
}

/** 换票失败响应（4xx/5xx，取 message 展示） */
interface CircleBridgeErrResponse {
  message?: string;
  error?: string;
}

@Entry
@Component
struct CircleVenuePage {
  @State circleToken: string = '';
  @State failMessage: string = '';
  @State isExchanging: boolean = true;
  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    this.exchangeTicket();
  }

  /** 用已登录 JWT 到云端换会场票；票格式不合法视同失败（与 iOS 同一校验） */
  async exchangeTicket(): Promise<void> {
    // 1. 取已登录 JWT（登录时由 HarmonyAuthAdapter 持有）
    let jwt: string = '';
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      const authAdapter: IAuthAdapter = adapters.auth;
      const curUser: AuthUser | null = await authAdapter.getCurrentUser();
      if (curUser && curUser.token.length > 0) {
        jwt = curUser.token;
      }
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      this.failWith(`读取登录态失败：${e.message}`);
      return;
    }
    if (jwt.length === 0) {
      this.failWith(Res.get($r('app.string.circle_need_login')));
      return;
    }

    // 2. 云端换票：POST /v1/auth/bridge {target: "circle"}
    const client: http.HttpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': `Bearer ${jwt}`
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify({ 'target': 'circle' } as Record<string, string>),
        connectTimeout: 15000,
        readTimeout: 15000
      };
      const resp: http.HttpResponse = await client.request(`${CLOUD_BASE}/v1/auth/bridge`, options);
      const bodyText: string = typeof resp.result === 'string' ? resp.result : JSON.stringify(resp.result);

      if (resp.responseCode === 200) {
        const parsed: CircleBridgeOkResponse = JSON.parse(bodyText) as CircleBridgeOkResponse;
        const token: string = parsed.circle_token ?? '';
        // 与 iOS 同一格式校验：三段 HS256 JWT
        const tokenOk: boolean = /^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(token);
        if (tokenOk) {
          this.circleToken = token;
          this.isExchanging = false;
          return;
        }
        this.failWith(Res.get($r('app.string.circle_no_ticket')));
        return;
      }

      // 非 200：取服务端 message 展示（如云端 401「user not found」）
      let reason: string = `HTTP ${resp.responseCode}`;
      try {
        const errParsed: CircleBridgeErrResponse = JSON.parse(bodyText) as CircleBridgeErrResponse;
        if (errParsed.message && errParsed.message.length > 0) {
          reason = errParsed.message;
        }
      } catch (parseErr) {
        // 非 JSON 响应，保留状态码文案
      }
      this.failWith(reason);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      this.failWith(`${Res.get($r('app.string.circle_network_error'))}：${e.message}`);
    } finally {
      client.destroy();
    }
  }

  private failWith(message: string): void {
    this.failMessage = message;
    this.isExchanging = false;
  }

  build() {
    Column() {
      // 顶栏
      Row() {
        Text('←')
          .fontSize(22)
          .fontColor('#111827')
          .onClick(() => {
            router.back();
          })
        Text(Res.get($r('app.string.circle_venue_title')))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor('#111827')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Blank()
          .width(22)
      }
      .width('100%')
      .height(56)
      .padding({ left: 18, right: 18 })
      .backgroundColor('#FFFFFF')

      // 三态：会场 / 失败 / 换票中
      if (this.circleToken !== '') {
        Web({ src: `${CLOUD_BASE}/circle/`, controller: this.webController })
          .javaScriptOnDocumentStart([{
            script: `sessionStorage.setItem('gfcc_circle_token', '${this.circleToken}');`,
            scriptRules: ['*']
          }])
          .domStorageAccess(true)
          .width('100%')
          .layoutWeight(1)
      } else if (this.failMessage !== '') {
        Column({ space: 12 }) {
          Text('🎪')
            .fontSize(44)
          Text(Res.get($r('app.string.circle_entry_failed')))
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor('#111827')
          Text(this.failMessage)
            .fontSize(13)
            .fontColor('#9CA3AF')
            .textAlign(TextAlign.Center)
            .padding({ left: 40, right: 40 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Column({ space: 12 }) {
          LoadingProgress()
            .width(32)
            .height(32)
            .color('#6B7280')
          Text(Res.get($r('app.string.circle_exchanging')))
            .fontSize(14)
            .fontColor('#6B7280')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F9FAFB')
  }
}
