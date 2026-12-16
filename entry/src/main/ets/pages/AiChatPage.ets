/**
 * AI 助手对话页 — HarmonyOS 对齐
 *
 * 对接后端端点（looma 契约，与小程序 / iOS / -deveco 一致）:
 *   POST /v1/ask  → { answer, intent, intent_confidence, sources }
 *   429 配额超限  → { error: "quota_exceeded", message }
 *
 * 2026-11-14 改判：原先按 Tatha 中央大脑契约发 { message } 读 { intent, result.message }，
 * 但四端里只有本棵树是这个契约，小程序/iOS/-deveco 都是 { query } → answer。
 * 网关 /v1/ask 已改回 looma :5200（api-gateway/src/main.rs 路由表），故此处对齐多数派。
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.6 规范实现
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { AppTabBar } from '../components/AppTabBar';
import { SseClient, SseCallbacks } from '../services/SseClient';
import { Config } from '../common/Config';
import { Res } from '../common/Res';
import { JobFairContent } from '../common/JobFairContent';

// ──── 类型定义 ────

interface ChatMessage {
  role: 'user' | 'assistant';
  content: string;
  intent?: string;
  sources?: ChatSource[];
}

interface ChatSource {
  title: string;
  url?: string;
}

interface AskRequest {
  query: string;
}

interface AskResponse {
  answer: string;
  intent?: string;
  intent_confidence?: number;
  sources?: ChatSource[];
}

@Entry
@Component
struct AiChatPage {
  @State messages: ChatMessage[] = [];
  @State inputText: string = '';
  @State isLoading: boolean = false;
  @State isSending: boolean = false;
  @State isLoggedIn: boolean = false;
  @State quotaRemaining: boolean = true;
  /** 首次提问后隐藏快捷问题（对标 700） */
  @State showQuickQuestions: boolean = true;

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private listScroller: Scroller = new Scroller();

  // ── 职业指导会话预设（对标 700，US10） ──

  /** 快捷问题（读 JobFairContent 配置，至少 4 条） */
  private readonly quickQuestions: string[] = JobFairContent.CAREER_QUICK_QUESTIONS;

  private readonly welcomeMsg: ChatMessage = {
    role: 'assistant',
    content: Res.get($r('app.string.jf_chat_welcome')),
  };

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.init();
  }

  aboutToDisappear(): void {
    // 页面退出时中断未完成的流式请求
    SseClient.abort();
  }

  async init(): Promise<void> {
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (_) {
        this.isLoggedIn = false;
      }
    }
    this.messages = [this.welcomeMsg];
  }

  // ── 发送消息 ──

  async sendMessage(): Promise<void> {
    const text: string = this.inputText.trim();
    if (!text || this.isSending || !this.networkAdapter) {
      return;
    }

    // 添加用户消息
    this.messages = [...this.messages, { role: 'user', content: text }];
    this.inputText = '';
    this.isSending = true;
    this.showQuickQuestions = false;
    this.scrollChatToBottom();

    if (Config.hasApiKey) {
      // 流式模式：DeepSeek SSE 直连，逐字输出
      await this.sendViaSse(text);
    } else {
      // 非流式模式：走后端 /v1/ask
      await this.sendViaBackend(text);
    }

    this.isSending = false;
  }

  async sendViaSse(text: string): Promise<void> {
    // 添加空占位 assistant 消息，流式 token 逐字追加
    this.messages = [...this.messages, { role: 'assistant', content: '' }];

    const systemPrompt: string = '你是 PlanetX 职场 AI 助手。你的职责是：'
      + '1. 解答职业成长、简历优化、面试准备相关问题；'
      + '2. 提供职业规划与行业选择建议；'
      + '3. 解释职场与招聘术语。请用简体中文简洁、专业地回答。';

    const callbacks: SseCallbacks = {
      onToken: (token: string): void => {
        this.appendAssistantToken(token);
      },
      onDone: (_fullText: string): void => {
      },
      onError: (error: Error): void => {
        this.replaceLastAssistant(`❌ ${error.message}`);
      }
    };

    await SseClient.streamChat(systemPrompt, text, callbacks);
  }

  async sendViaBackend(text: string): Promise<void> {
    // 添加占位 assistant 消息
    const placeHolder: ChatMessage = { role: 'assistant', content: '' };
    this.messages = [...this.messages, placeHolder];

    try {
      const body: AskRequest = { query: text };
      let resp: ApiResponse<AskResponse> =
        await this.networkAdapter!.post<AskResponse>('/v1/ask', body);

      // 后端 /v1/ask 挂 require_consent("ask_rag")：
      // 未授权时返回 403 consent_required，引导用户授权后重试一次
      if (!resp.success && resp.error && resp.error.code === 'consent_required') {
        const granted: boolean = await this.grantAskConsent();
        if (granted) {
          resp = await this.networkAdapter!.post<AskResponse>('/v1/ask', body);
        } else {
          this.replaceLastAssistant(Res.get($r('app.string.chat_consent_required_msg')));
          return;
        }
      }

      if (resp.success && resp.data) {
        // 替换占位消息（looma 契约：回复文案在 answer，sources 一并带回）
        const newMsgs: ChatMessage[] = [...this.messages];
        newMsgs[newMsgs.length - 1] = {
          role: 'assistant',
          content: this.buildReplyText(resp.data),
          intent: resp.data.intent,
          sources: resp.data.sources,
        };
        this.messages = newMsgs;
        this.scrollChatToBottom();
      } else {
        // 错误处理
        const errMsg: string = resp.error?.message || Res.get($r('app.string.chat_request_failed'));
        this.replaceLastAssistant(`❌ ${errMsg}`);

        // looma 配额超限：429 {error: "quota_exceeded", message}
        if (resp.error?.code === 'quota_exceeded') {
          this.quotaRemaining = false;
        }
      }
    } catch (_) {
      this.replaceLastAssistant(Res.get($r('app.string.chat_network_error')));
    }
  }

  /**
   * 从 looma AskResponse 提取展示文案。
   * 取 answer；缺失时兜底「（无回答）」。
   */
  buildReplyText(data: AskResponse): string {
    const answer: string | undefined = data.answer;
    if (answer !== undefined && answer.length > 0) {
      return answer;
    }
    return Res.get($r('app.string.chat_no_reply'));
  }

  /**
   * 引导用户授权「AI 知识库问答」（scope: ask_rag）。
   * 返回 true 表示授权成功，可重试原请求。
   */
  async grantAskConsent(): Promise<boolean> {
    if (!this.networkAdapter) {
      return false;
    }
    const dialog = await this.getUIContext().getPromptAction().showDialog({
      title: $r('app.string.chat_consent_dialog_title'),
      message: $r('app.string.chat_consent_dialog_message'),
      buttons: [
        { text: $r('app.string.chat_consent_dialog_cancel'), color: '#6B7280' },
        { text: $r('app.string.chat_consent_dialog_confirm'), color: '#2563EB' }
      ]
    });
    if (dialog.index !== 1) {
      return false;
    }
    const grantBody: Record<string, Object> = { 'scope': 'ask_rag' };
    const grant: ApiResponse<Record<string, Object>> =
      await this.networkAdapter.post<Record<string, Object>>('/v1/compliance/consent/grant', grantBody);
    return grant.success;
  }

  // ── 流式消息更新 ──

  /**
   * 消息列表滚动到底部（延迟到布局刷新后执行，确保滚到新增内容）。
   */
  scrollChatToBottom(): void {
    setTimeout(() => {
      this.listScroller.scrollEdge(Edge.Bottom);
    }, 50);
  }

  appendAssistantToken(token: string): void {
    if (this.messages.length === 0) {
      return;
    }
    const newMsgs: ChatMessage[] = [...this.messages];
    const last: ChatMessage = newMsgs[newMsgs.length - 1];
    newMsgs[newMsgs.length - 1] = { role: 'assistant', content: last.content + token };
    this.messages = newMsgs;
  }

  replaceLastAssistant(content: string): void {
    if (this.messages.length === 0) {
      return;
    }
    const newMsgs: ChatMessage[] = [...this.messages];
    newMsgs[newMsgs.length - 1] = { role: 'assistant', content: content };
    this.messages = newMsgs;
    this.scrollChatToBottom();
  }

  // ── 导航 ──

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  /** 点击快捷问题即发送（复用 /v1/ask 链路，US10） */
  sendQuickQuestion(question: string): void {
    if (this.isSending) {
      return;
    }
    this.inputText = question;
    this.sendMessage();
  }

  // ── 构建 ──

  build() {
    Column() {
      // 顶部导航
      this.buildHeader();

      // 职业指导标题区
      this.buildTitleZone();

      // 配额提示
      if (!this.quotaRemaining) {
        Row() {
          Text($r('app.string.chat_quota_exhausted'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.Brand)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }
        .width('100%')
        .backgroundColor(Colors.TagBrandBg)
      }

      // 消息列表
      this.buildMessageList();

      // 快捷问题按钮组（首次提问前展示，对标 700）
      if (this.showQuickQuestions) {
        this.buildQuickQuestions();
      }

      // 底部输入区
      this.buildInputBar();

      AppTabBar({ current: 'ask' })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildHeader() {
    Row() {
      Text($r('app.string.chat_back'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.Purple)
        .onClick(() => { this.goBack(); })

      Blank()

      Text($r('app.string.jf_chat_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.TextPrimary)

      Blank()

      Row().width(56)
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor(Colors.BgCard)
  }

  /** 职业指导标题区：大号标题 + 副标题（对标 700 页面标题区） */
  @Builder
  buildTitleZone() {
    Column() {
      Text($r('app.string.jf_chat_title'))
        .fontSize(Typography.FontHeading)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.TextPrimary)
      Text($r('app.string.jf_chat_subtitle'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextSecondary)
        .margin({ top: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 16, top: 12, bottom: 4 })
  }

  /** 快捷问题按钮组（读 JobFairContent，点击即发送，对标 700） */
  @Builder
  buildQuickQuestions() {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.quickQuestions, (question: string) => {
        Text(question)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.HarmonyBlue)
          .backgroundColor(Colors.TagBlueBg)
          .borderRadius(16)
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .margin({ right: 8, bottom: 8 })
          .onClick(() => {
            this.sendQuickQuestion(question);
          })
      }, (question: string) => question)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8 })
  }

  @Builder
  buildMessageList() {
    List({ scroller: this.listScroller }) {
      ForEach(this.messages, (msg: ChatMessage, index: number) => {
        ListItem() {
          Column() {
            // 角色标签
            Row() {
              Text(msg.role === 'user' ? $r('app.string.chat_role_user') : $r('app.string.chat_role_ai'))
                .fontSize(Typography.FontCaption)
                .fontColor(msg.role === 'user' ? Colors.Purple : Colors.Success)
                .fontWeight(FontWeight.Medium)
                .margin({ bottom: 4 })
            }
            .width('100%')
            .justifyContent(msg.role === 'user' ? FlexAlign.End : FlexAlign.Start)

            // 消息气泡
            Column() {
              Text(msg.content.length > 0 ? msg.content : Res.get($r('app.string.chat_thinking')))
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextPrimary)
                .lineHeight(22)
                .width('100%')

              // 意图标签
              if (msg.intent && msg.intent !== 'unknown') {
                Row() {
                  Text('🎯 ' + msg.intent)
                    .fontSize(Typography.FontSmall)
                    .fontColor(Colors.TextSecondary)
                    .backgroundColor(Colors.BgTertiary)
                    .borderRadius(6)
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .margin({ top: 8 })
                }
              }

              // 引用来源
              if (msg.sources && msg.sources.length > 0) {
                Column() {
                  Text($r('app.string.chat_sources_title'))
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextTertiary)
                    .fontWeight(FontWeight.Medium)
                    .margin({ top: 10, bottom: 4 })

                  ForEach(msg.sources, (src: ChatSource) => {
                     Text(src.title || src.url || Res.get($r('app.string.chat_source_unknown')))
                      .fontSize(Typography.FontCaption)
                      .fontColor(Colors.Purple)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .margin({ top: 2 })
                  })
                }
                .width('100%')
              }
            }
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .backgroundColor(msg.role === 'user' ? Colors.TagBlueBg : Colors.BgCard)
            .borderRadius(12)
            .border({
              width: 1,
              color: msg.role === 'user' ? Colors.TagBlueBg : Colors.Divider
            })
            .constraintSize({ maxWidth: '80%' })
          }
          .width('100%')
          .alignItems(msg.role === 'user' ? HorizontalAlign.End : HorizontalAlign.Start)
          .padding({
            left: msg.role === 'user' ? '25%' : 0,
            right: msg.role === 'user' ? 0 : '25%',
          })
          .margin({ bottom: 16 })
        }
      })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 12 })
    .scrollBar(BarState.Off)
  }

  @Builder
  buildInputBar() {
    Row() {
      TextInput({ placeholder: $r('app.string.jf_chat_input_placeholder'), text: this.inputText })
        .fontSize(Typography.FontBody)
        .height(44)
        .layoutWeight(1)
        .backgroundColor(Colors.BgCard)
        .borderRadius(22)
        .padding({ left: 16, right: 16 })
        .border({ width: 1, color: Colors.Divider })
        .onChange((value: string) => {
          this.inputText = value;
        })
        .onSubmit(() => {
          this.sendMessage();
        })

      Button($r('app.string.chat_btn_send'))
        .fontSize(Typography.FontBody)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.TextInverse)
        .backgroundColor(this.isSending ? Colors.TextTertiary : Colors.Purple)
        .borderRadius(22)
        .height(44)
        .width(64)
        .margin({ left: 10 })
        .enabled(!this.isSending)
        .onClick(() => {
          this.sendMessage();
        })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .backgroundColor(Colors.BgCard)
    .shadow({ radius: 8, color: '#00000008', offsetY: -2 })
  }
}
