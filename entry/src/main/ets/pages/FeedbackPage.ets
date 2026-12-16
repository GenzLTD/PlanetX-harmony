/**
 * 意见反馈页（对标 706）
 *
 * POST /v1/feedback → 文本输入（长度校验）+ 提交成功提示 + 空内容拦截
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { EmptyState } from '../components/EmptyState';
import { FEEDBACK } from '../shared-core/api/endpoints';

/** 客户端长度上限（与后端 _MAX_CONTENT_CHARS 对齐） */
const MAX_CONTENT_CHARS: number = 1000;

// ── 后端原始响应 ──

interface FeedbackRespRaw {
  success?: boolean;
  feedback_id?: string;
}

// ── 请求体 ──

interface FeedbackBody {
  content: string;
}

@Entry
@Component
struct FeedbackPage {
  @State isLoggedIn: boolean = true;
  @State content: string = '';
  @State isSubmitting: boolean = false;
  @State submitted: boolean = false;

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ==================== 生命周期 ====================

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
  }

  onPageShow(): void {
    this.checkLogin();
  }

  async checkLogin(): Promise<void> {
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (e) {
        this.isLoggedIn = false;
      }
    }
  }

  // ==================== 提交 ====================

  async submit(): Promise<void> {
    // 空内容拦截
    if (this.content.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_feedback_empty')), duration: 2000 });
      return;
    }
    // 长度校验
    if (this.content.length > MAX_CONTENT_CHARS) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_feedback_too_long')), duration: 2000 });
      return;
    }
    if (this.networkAdapter === null || this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    try {
      const body: FeedbackBody = { content: this.content.trim() };
      const resp: ApiResponse<FeedbackRespRaw> =
        await this.networkAdapter.post<FeedbackRespRaw>(FEEDBACK.SUBMIT, body);
      if (resp.success) {
        this.submitted = true;
        this.content = '';
        this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_feedback_ok')), duration: 2000 });
      } else {
        const errCode: string = resp.error ? resp.error.code : '';
        if (errCode === 'payload_too_large') {
          this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_feedback_too_long')), duration: 2500 });
        } else {
          const errMsg: string = resp.error ? resp.error.message : '';
          this.getUIContext().getPromptAction().showToast({
            message: errMsg.length > 0 ? errMsg : Res.get($r('app.string.jf_feedback_empty')),
            duration: 2500
          });
        }
      }
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.jf_load_fail')), duration: 2500 });
    } finally {
      this.isSubmitting = false;
    }
  }

  // ==================== 导航 ====================

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  // ==================== 构建 ====================

  build() {
    Column() {
      // ── 顶部标题：意见反馈 ──
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Colors.TextPrimary)
          .onClick(() => {
            this.goBack();
          })
        Text($r('app.string.jf_feedback_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(' ')
          .fontSize(26)
          .visibility(Visibility.None)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({
        left: Spacing.SpaceML,
        right: Spacing.SpaceML,
        top: Spacing.SpaceMS,
        bottom: Spacing.SpaceSM
      })

      if (!this.isLoggedIn) {
        Column() {
          EmptyState({
            iconText: '💬',
            titleText: Res.get($r('app.string.resume_login_required')),
            descText: Res.get($r('app.string.resume_login_hint')),
            actionLabel: Res.get($r('app.string.resume_go_login')),
            onAction: () => {
              this.goLogin();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.submitted) {
        // ── 提交成功态 ──
        Column() {
          Text('✅')
            .fontSize(56)
          Text($r('app.string.jf_feedback_ok'))
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceMD })
          Text($r('app.string.jf_back'))
            .fontSize(Typography.FontBody)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .height(Spacing.ButtonHeight)
            .width('60%')
            .textAlign(TextAlign.Center)
            .margin({ top: Spacing.SpaceXL })
            .onClick(() => {
              this.goBack();
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
      } else {
        // ── 反馈输入 ──
        Scroll() {
          Column() {
            Column({ space: Spacing.SpaceSM }) {
              TextArea({ text: this.content, placeholder: Res.get($r('app.string.jf_feedback_hint')) })
                .height(160)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextPrimary)
                .placeholderColor(Colors.TextTertiary)
                .backgroundColor(Colors.BgPage)
                .borderRadius(Spacing.RadiusMD)
                .padding(Spacing.SpaceSM)
                .maxLength(MAX_CONTENT_CHARS)
                .onChange((v: string) => {
                  this.content = v;
                })
              Row() {
                Blank()
                Text(this.content.length.toString() + ' / ' + MAX_CONTENT_CHARS.toString())
                  .fontSize(Typography.FontSmall)
                  .fontColor(Colors.TextTertiary)
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(Spacing.SpaceMD)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusLG)

            // ── 提交 ──
            Text(this.isSubmitting ? Res.get($r('app.string.home_loading')) : Res.get($r('app.string.jf_submit')))
              .fontSize(Typography.FontBody)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .height(Spacing.ButtonHeight)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: Spacing.SpaceLG })
              .onClick(() => {
                this.submit();
              })
          }
          .width('100%')
          .padding({
            left: Spacing.SpaceMD,
            right: Spacing.SpaceMD,
            top: Spacing.SpaceSM,
            bottom: Spacing.SpaceXL
          })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
