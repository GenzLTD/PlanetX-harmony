/**
 * AI 助手对话页 — HarmonyOS 对齐
 *
 * 对接后端端点:
 *   POST /v1/ask  → { answer, intent, intent_confidence, sources }
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.6 规范实现
 */
import { router } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { Colors, Spacing, Typography } from '../theme';
import { AppTabBar } from '../components/AppTabBar';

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
  intent: string;
  intent_confidence: number;
  sources: ChatSource[];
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

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;

  // ── 欢迎消息 ──

  private readonly welcomeMsg: ChatMessage = {
    role: 'assistant',
    content: '你好！我是 PlanetX AI 助手 🤖\n\n我可以帮你：\n• 搜索和推荐岗位\n• 分析你的简历\n• 回答职业发展问题\n• 解释行业术语\n\n直接向我提问吧！',
  };

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.init();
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

    // 添加占位 assistant 消息
    const placeHolder: ChatMessage = { role: 'assistant', content: '...' };
    this.messages = [...this.messages, placeHolder];

    try {
      const body: AskRequest = { query: text };
      const resp: ApiResponse<AskResponse> =
        await this.networkAdapter.post<AskResponse>('/v1/ask', body);

      if (resp.success && resp.data) {
        // 替换占位消息
        const newMsgs: ChatMessage[] = [...this.messages];
        newMsgs[newMsgs.length - 1] = {
          role: 'assistant',
          content: resp.data.answer || '（无回答）',
          intent: resp.data.intent,
          sources: resp.data.sources,
        };
        this.messages = newMsgs;

        // 检查配额
        if (resp.data.intent === 'quota_exceeded') {
          this.quotaRemaining = false;
        }
      } else {
        // 错误处理
        const errMsg: string = resp.error?.message || '请求失败，请重试';
        const newMsgs: ChatMessage[] = [...this.messages];
        newMsgs[newMsgs.length - 1] = { role: 'assistant', content: `❌ ${errMsg}` };
        this.messages = newMsgs;

        if (resp.error?.code === 'quota_exceeded') {
          this.quotaRemaining = false;
        }
      }
    } catch (_) {
      const newMsgs: ChatMessage[] = [...this.messages];
      newMsgs[newMsgs.length - 1] = { role: 'assistant', content: '❌ 网络错误，请检查连接后重试' };
      this.messages = newMsgs;
    } finally {
      this.isSending = false;
    }
  }

  // ── 导航 ──

  goBack(): void {
    router.back();
  }

  // ── 构建 ──

  build() {
    Column() {
      // 顶部导航
      this.buildHeader();

      // 配额提示
      if (!this.quotaRemaining) {
        Row() {
          Text('⚠️ 今日配额已用完，明天再来吧')
            .fontSize(Typography.FontBody)
            .fontColor(Colors.Brand)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }
        .width('100%')
        .backgroundColor(Colors.TagBrandBg)
      }

      // 消息列表
      this.buildMessageList();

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
      Text('← 返回')
        .fontSize(Typography.FontBody)
        .fontColor(Colors.Purple)
        .onClick(() => { this.goBack(); })

      Blank()

      Text('问答')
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

  @Builder
  buildMessageList() {
    List() {
      ForEach(this.messages, (msg: ChatMessage, index: number) => {
        ListItem() {
          Column() {
            // 角色标签
            Row() {
              Text(msg.role === 'user' ? '👤 你' : '🤖 AI')
                .fontSize(Typography.FontCaption)
                .fontColor(msg.role === 'user' ? Colors.Purple : Colors.Success)
                .fontWeight(FontWeight.Medium)
                .margin({ bottom: 4 })
            }
            .width('100%')
            .justifyContent(msg.role === 'user' ? FlexAlign.End : FlexAlign.Start)

            // 消息气泡
            Column() {
              Text(msg.content)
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
                  Text('📚 参考来源')
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.TextTertiary)
                    .fontWeight(FontWeight.Medium)
                    .margin({ top: 10, bottom: 4 })

                  ForEach(msg.sources, (src: ChatSource) => {
                    Text(src.title || src.url || '未知来源')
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
      TextInput({ placeholder: '输入你的问题...', text: this.inputText })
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

      Button('发送')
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
