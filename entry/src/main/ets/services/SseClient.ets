/**
 * SseClient.ets — SSE 流式对话客户端（DeepSeek 直连）
 *
 * 对接 DeepSeek Chat Completions API：
 *   POST https://api.deepseek.com/v1/chat/completions
 *   Body: { model, messages: [{role, content}], stream: true }
 *   响应: SSE data: {"choices":[{"delta":{"content":"..."}}]} ... data: [DONE]
 *
 * 使用方式：
 *   1. 在 common/Config.ets 中填入 DEEPSEEK_API_KEY
 *   2. 调用 SseClient.streamChat(systemPrompt, userMessage, { onToken, onDone, onError })
 */

import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { Config } from '../common/Config';

export interface SseCallbacks {
  onToken: (token: string) => void;
  onDone: (fullText: string) => void;
  onError: (error: Error) => void;
}

export enum SseState {
  CONNECTING = 'connecting',
  STREAMING = 'streaming',
  DONE = 'done',
  ERROR = 'error'
}

interface ChatMessagePayload {
  role: string;
  content: string;
}

interface ChatCompletionBody {
  model: string;
  messages: ChatMessagePayload[];
  stream: boolean;
}

export class SseClient {
  private static activeRequest: http.HttpRequest | null = null;

  /**
   * 发起 SSE 流式对话请求。
   * @param systemPrompt 系统提示词（角色设定，由调用方传入）
   * @param userMessage 用户消息
   * @param callbacks 流式回调（onToken 增量 / onDone 完成 / onError 失败）
   */
  static async streamChat(
    systemPrompt: string,
    userMessage: string,
    callbacks: SseCallbacks
  ): Promise<void> {
    if (!Config.hasApiKey) {
      callbacks.onError(new Error('AI 密钥未配置，请在 common/Config.ets 中填入 DEEPSEEK_API_KEY'));
      return;
    }

    const req: http.HttpRequest = http.createHttp();
    SseClient.activeRequest = req;

    let fullText: string = '';
    let buffer: string = '';
    let hasError: boolean = false;
    let finished: boolean = false;

    const finish = (state: SseState, errorMessage: string): void => {
      if (finished) {
        return;
      }
      finished = true;
      if (state === SseState.ERROR) {
        callbacks.onError(new Error(errorMessage));
      } else {
        callbacks.onDone(fullText);
      }
    };

    const textDecoderOptions: util.TextDecoderOptions = {
      fatal: false,
      ignoreBOM: true
    };
    const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', textDecoderOptions);

    req.on('headersReceive', (header: Object) => {
      try {
        const record: Record<string, Object> = header as Record<string, Object>;
        const responseCode: number = (record['responseCode'] as number) || 0;
        if (responseCode >= 400) {
          hasError = true;
          finish(SseState.ERROR, `HTTP ${responseCode}: AI 服务拒绝请求`);
          req.destroy();
          return;
        }
      } catch (_e) {
        // 响应头解析失败不阻断流
      }
    });

    req.on('dataReceive', (data: ArrayBuffer) => {
      if (hasError || finished) {
        return;
      }
      try {
        const chunk: string = decoder.decodeToString(new Uint8Array(data), { stream: true });
        buffer += chunk;

        const events: string[] = buffer.split('\n\n');
        buffer = events.pop() || '';

        for (const event of events) {
          const trimmed: string = event.trim();
          if (!trimmed) {
            continue;
          }
          const lines: string[] = trimmed.split('\n');
          for (const line of lines) {
            if (!line.startsWith('data:')) {
              continue;
            }
            const jsonStr: string = line.substring(5).trim();
            if (jsonStr === '[DONE]') {
              finish(SseState.DONE, '');
              return;
            }
            SseClient.consumeDataLine(jsonStr, (token: string) => {
              fullText += token;
              callbacks.onToken(token);
            }, (errMsg: string) => {
              hasError = true;
              finish(SseState.ERROR, errMsg);
            });
            if (hasError || finished) {
              return;
            }
          }
        }
      } catch (err) {
        console.error(`[SseClient] parse error: ${JSON.stringify(err)}`);
      }
    });

    req.on('dataEnd', () => {
      if (hasError || finished) {
        return;
      }
      // 兜底：流结束时处理 buffer 中残留的最后一个事件
      const lastLine: string = buffer.trim();
      if (lastLine.startsWith('data:')) {
        const jsonStr: string = lastLine.substring(5).trim();
        if (jsonStr !== '[DONE]') {
          SseClient.consumeDataLine(jsonStr, (token: string) => {
            fullText += token;
            callbacks.onToken(token);
          }, (_errMsg: string) => {
          });
        }
      }
      if (!fullText && lastLine.length > 0 && !lastLine.startsWith('data:')) {
        // 收到非 SSE 格式响应，可能是错误 JSON
        try {
          const parsed: Record<string, Object> = JSON.parse(lastLine) as Record<string, Object>;
          const errObj: Object | undefined = parsed['error'];
          if (errObj !== undefined) {
            hasError = true;
            finish(SseState.ERROR, ((errObj as Record<string, Object>)['message'] as string) || 'AI 服务错误');
            return;
          }
        } catch (_e) {
          // 非 JSON，按正常结束处理
        }
      }
      finish(SseState.DONE, '');
    });

    try {
      const sysMsg: ChatMessagePayload = { role: 'system', content: systemPrompt };
      const userMsg: ChatMessagePayload = { role: 'user', content: userMessage };
      const chatBody: ChatCompletionBody = {
        model: Config.DEEPSEEK_MODEL,
        messages: [sysMsg, userMsg],
        stream: true
      };
      const body: string = JSON.stringify(chatBody);

      req.requestInStream(`${Config.DEEPSEEK_BASE_URL}/v1/chat/completions`, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${Config.DEEPSEEK_API_KEY}`,
          'Accept': 'text/event-stream'
        },
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 30000,
        readTimeout: Config.SSE_TIMEOUT,
        usingProtocol: http.HttpProtocol.HTTP1_1
      }).catch((err: BusinessError) => {
        hasError = true;
        finish(SseState.ERROR, `AI 请求失败: ${err.message}`);
        SseClient.activeRequest = null;
      });
    } catch (err) {
      hasError = true;
      const errorMsg: string = err instanceof Error ? err.message : JSON.stringify(err);
      finish(SseState.ERROR, errorMsg);
      SseClient.activeRequest = null;
    }
  }

  /**
   * 解析单条 data: 行，提取增量 token 或错误。
   */
  private static consumeDataLine(
    jsonStr: string,
    onToken: (token: string) => void,
    onError: (message: string) => void
  ): void {
    try {
      const parsed: Record<string, Object> = JSON.parse(jsonStr) as Record<string, Object>;
      const errObj: Object | undefined = parsed['error'];
      if (errObj !== undefined) {
        onError(((errObj as Record<string, Object>)['message'] as string) || 'AI 服务错误');
        return;
      }
      const choices: Object | undefined = parsed['choices'];
      if (choices === undefined || !Array.isArray(choices) || (choices as Object[]).length === 0) {
        return;
      }
      const firstChoice: Record<string, Object> = (choices as Object[])[0] as Record<string, Object>;
      const delta: Object | undefined = firstChoice['delta'];
      if (delta !== undefined) {
        const content: string = ((delta as Record<string, Object>)['content'] as string) || '';
        if (content.length > 0) {
          onToken(content);
        }
      }
    } catch (_parseErr) {
      // 跳过无法解析的行
    }
  }

  /** 中断当前 SSE 连接 */
  static abort(): void {
    if (SseClient.activeRequest !== null) {
      SseClient.activeRequest.off('headersReceive');
      SseClient.activeRequest.off('dataReceive');
      SseClient.activeRequest.off('dataEnd');
      SseClient.activeRequest.destroy();
      SseClient.activeRequest = null;
    }
  }
}
