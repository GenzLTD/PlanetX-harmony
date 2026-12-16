/**
 * 法务页 — 隐私政策 / 用户协议 / 授权管理 / 账号注销
 * （镜像小程序 pages/legal；提审要求：完整政策可读、撤权可点、注销流程可验证）
 *
 * 红线：未登录（或未授权）不发起合规网络请求 — 授权区降级为静态说明。
 * 注销走服务端真实闭环：POST /v1/account/delete（带 JWT）→ 清本机会话 → 回登录页。
 */


import { pasteboard } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { IAuthAdapter, INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import {
  LegalInfo,
  LEGAL_PRIVACY_FULL,
  LEGAL_TERMS_SUMMARY,
  CONSENT_SCOPE_LABELS,
  REVOCABLE_SCOPES
} from '../shared-core/constants/LegalConstants';
import { Colors, Spacing, Typography } from '../theme';

/** 合规状态响应体：GET /v1/compliance/consent/status */
interface ConsentStatusResponse {
  status?: Record<string, boolean>;
}

/** 注销响应体：POST /v1/account/delete */
interface DeleteAccountResponse {
  ok?: boolean;
  deleted?: boolean;
}

/** 授权行视图模型 */
class ScopeRow {
  scope: string;
  label: string;
  granted: boolean;

  constructor(scope: string, label: string, granted: boolean) {
    this.scope = scope;
    this.label = label;
    this.granted = granted;
  }
}

const CONSENT_STATUS_URL = '/v1/compliance/consent/status';
const CONSENT_REVOKE_URL = '/v1/compliance/consent/revoke';
const ACCOUNT_DELETE_URL = '/v1/account/delete';

@Entry
@Component
struct LegalPage {
  @State scopes: ScopeRow[] = [];
  @State scopesLoading: boolean = false;
  @State loggedIn: boolean = false;
  private authAdapter: IAuthAdapter | null = null;
  private networkAdapter: INetworkAdapter | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.authAdapter = adapters.auth;
      this.networkAdapter = adapters.network;
    } catch (_) {
      // 离线：授权区显示静态说明
    }
    this.refreshScopes();
  }

  /** 拉取授权状态；未登录不发请求（AGC：同意/登录前零网络） */
  private async refreshScopes(): Promise<void> {
    let isLoggedIn: boolean = false;
    if (this.authAdapter) {
      try {
        isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (_) {
        isLoggedIn = false;
      }
    }
    this.loggedIn = isLoggedIn;
    this.scopes = this.buildRows(false);
    if (!isLoggedIn || this.networkAdapter === null) {
      return;
    }
    this.scopesLoading = true;
    try {
      const resp: ApiResponse<ConsentStatusResponse> =
        await this.networkAdapter.get<ConsentStatusResponse>(CONSENT_STATUS_URL);
      if (resp.success && resp.data && resp.data.status) {
        const map: Record<string, boolean> = resp.data.status;
        const rows: ScopeRow[] = [];
        for (let i = 0; i < REVOCABLE_SCOPES.length; i++) {
          const scope: string = REVOCABLE_SCOPES[i];
          rows.push(new ScopeRow(scope, CONSENT_SCOPE_LABELS[scope] ?? scope, map[scope] === true));
        }
        this.scopes = rows;
      }
    } catch (_) {
      // 拉取失败：保持「未授权」展示
    }
    this.scopesLoading = false;
  }

  private buildRows(allGranted: boolean): ScopeRow[] {
    const rows: ScopeRow[] = [];
    for (let i = 0; i < REVOCABLE_SCOPES.length; i++) {
      const scope: string = REVOCABLE_SCOPES[i];
      rows.push(new ScopeRow(scope, CONSENT_SCOPE_LABELS[scope] ?? scope, allGranted));
    }
    return rows;
  }

  /** 撤回单项授权（二次确认） */
  private handleRevoke(row: ScopeRow): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.legal_revoke_confirm_title'),
      message: $r('app.string.legal_revoke_confirm_msg', row.label),
      buttons: [
        {
          value: $r('app.string.legal_cancel'),
          action: (): void => {
          }
        },
        {
          value: $r('app.string.legal_revoke'),
          fontColor: Colors.Danger,
          action: (): void => {
            this.doRevoke(row);
          }
        }
      ]
    });
  }

  private async doRevoke(row: ScopeRow): Promise<void> {
    if (this.networkAdapter === null) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_offline'), duration: 2000 });
      return;
    }
    const payload: Record<string, Object> = { 'scope': row.scope };
    try {
      const resp: ApiResponse<Object> =
        await this.networkAdapter.post<Object>(CONSENT_REVOKE_URL, payload);
      if (resp.success) {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_revoked'), duration: 1500 });
        await this.refreshScopes();
      } else {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_revoke_failed'), duration: 2000 });
      }
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_revoke_failed'), duration: 2000 });
    }
  }

  /** 复制运营联系邮箱 */
  private handleCopyContact(): void {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, LegalInfo.OPERATOR_CONTACT);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_copied'), duration: 1500 });
    }).catch(() => {
      // 复制失败不阻断
    });
  }

  /**
   * 注销账号（二次确认）：调服务端 POST /v1/account/delete 真实注销
   * → 清本机会话 → 回登录页；失败 toast；401（会话失效/账号已不存在）清本地回登录页。
   */
  private handleDeleteAccount(): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.legal_delete_confirm_title'),
      message: $r('app.string.legal_delete_confirm_msg'),
      buttons: [
        {
          value: $r('app.string.legal_cancel'),
          action: (): void => {
          }
        },
        {
          value: $r('app.string.legal_delete_confirm_ok'),
          fontColor: Colors.Danger,
          action: (): void => {
            this.doDeleteAccount();
          }
        }
      ]
    });
  }

  private async doDeleteAccount(): Promise<void> {
    if (this.networkAdapter === null) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_offline'), duration: 2000 });
      return;
    }
    let resp: ApiResponse<DeleteAccountResponse> | null = null;
    try {
      resp = await this.networkAdapter.post<DeleteAccountResponse>(ACCOUNT_DELETE_URL);
    } catch (_) {
      resp = null;
    }
    if (resp !== null && resp.success) {
      // 注销成功：清本机会话 → 提示 → 回登录页
      await this.clearLocalSession();
      this.getUIContext().showAlertDialog({
        title: $r('app.string.legal_delete_done_title'),
        message: $r('app.string.legal_delete_done_msg'),
        buttons: [
          {
            value: $r('app.string.legal_delete_done_ok'),
            action: (): void => {
              this.getUIContext().getRouter().replaceUrl({ url: 'pages/LoginPage' });
            }
          }
        ]
      });
      return;
    }
    const errCode: string = resp !== null && resp.error !== undefined ? resp.error.code : '';
    if (errCode === 'unauthorized') {
      // 会话已失效（账号已在服务端注销/令牌过期）：顺带清本地回登录页
      await this.clearLocalSession();
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_delete_session_expired'), duration: 2000 });
      this.getUIContext().getRouter().replaceUrl({ url: 'pages/LoginPage' });
      return;
    }
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.legal_toast_delete_failed'), duration: 2000 });
  }

  /** 清本机会话（登录态、令牌缓存），尽力而为不阻断 */
  private async clearLocalSession(): Promise<void> {
    if (this.authAdapter === null) {
      return;
    }
    try {
      await this.authAdapter.logout();
    } catch (_) {
      // 清理失败不阻断注销主流程
    }
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Text($r('app.string.settings_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.HarmonyBlue)
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
        Blank()
        Text($r('app.string.legal_title'))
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
          // ── 隐私政策 ──
          this.buildSectionTitle($r('app.string.legal_privacy_h1'))
          Text(`运营主体 ${LegalInfo.OPERATOR_NAME} · ${LegalInfo.OPERATOR_CONTACT}`)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceSM })
          Text(`ICP：${LegalInfo.OPERATOR_ICP}`)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXS })
          Text(`注册地址：${LegalInfo.OPERATOR_ADDRESS}`)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXS })
          Text(LEGAL_PRIVACY_FULL)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .margin({ top: Spacing.SpaceMD })

          // ── 用户协议 ──
          this.buildSectionTitle($r('app.string.legal_terms_h2'))
          Text(LEGAL_TERMS_SUMMARY)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .lineHeight(Typography.LineBody)
            .margin({ top: Spacing.SpaceSM })

          // ── 授权管理 ──
          this.buildSectionTitle($r('app.string.legal_consent_h2'))
          Text(this.loggedIn
            ? $r('app.string.legal_consent_hint')
            : $r('app.string.legal_login_hint'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceSM })
          if (this.scopesLoading) {
            Text($r('app.string.legal_loading_scopes'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceSM })
          }
          ForEach(this.scopes, (row: ScopeRow) => {
            Row() {
              Column() {
                Text(row.label)
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.TextPrimary)
                Text(row.granted
                  ? $r('app.string.legal_granted')
                  : $r('app.string.legal_not_granted'))
                  .fontSize(Typography.FontCaption)
                  .fontColor(row.granted ? Colors.Success : Colors.TextTertiary)
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (row.granted && this.loggedIn) {
                Text($r('app.string.legal_revoke'))
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.Danger)
                  .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
                  .borderRadius(Spacing.RadiusMD)
                  .border({ width: 1, color: Colors.Danger })
                  .onClick(() => {
                    this.handleRevoke(row);
                  })
              }
            }
            .width('100%')
            .padding({ top: Spacing.SpaceMS, bottom: Spacing.SpaceMS })
            .border({ width: { bottom: 0.5 }, color: Colors.Divider })
          }, (row: ScopeRow) => `${row.scope}-${row.granted}`)

          // ── 账号注销 ──
          this.buildSectionTitle($r('app.string.legal_delete_h2'))
          Text($r('app.string.legal_delete_hint'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .lineHeight(Typography.LineCaption)
            .margin({ top: Spacing.SpaceSM })

          Button($r('app.string.legal_delete_btn'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.Danger)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusMD)
            .border({ width: 1, color: Colors.Danger })
            .margin({ top: Spacing.SpaceMD })
            .onClick(() => {
              this.handleDeleteAccount();
            })

          Button($r('app.string.legal_copy_btn'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.HarmonyBlue)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusMD)
            .border({ width: 1, color: Colors.HarmonyBlue })
            .margin({ top: Spacing.SpaceSM })
            .onClick(() => {
              this.handleCopyContact();
            })

          // ── 页脚 ──
          Text(`© ${LegalInfo.OPERATOR_NAME} | ${LegalInfo.OPERATOR_ICP}`)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceXL, bottom: Spacing.SpaceMD })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: Spacing.SpaceML, right: Spacing.SpaceML, top: Spacing.SpaceMD })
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
  buildSectionTitle(title: Resource) {
    Text(title)
      .fontSize(Typography.FontSubtitle)
      .fontWeight(Typography.WeightBold)
      .fontColor(Colors.TextPrimary)
      .margin({ top: Spacing.SpaceXL })
  }
}
