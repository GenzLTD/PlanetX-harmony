/**
 * Config.ets — AI 流式对话端点配置（PlanetX）
 *
 * - 填入 DeepSeek API Key 后，问答页（AiChatPage）自动切换为流式输出；
 * - 密钥留空时回退到后端 /v1/ask 非流式接口，问答功能不受影响；
 * - 请勿将密钥提交到公开仓库或打入发布包。
 */

export class Config {
  /** DeepSeek API Key，留空则问答页走后端 /v1/ask */
  static readonly DEEPSEEK_API_KEY: string = ''; // ← 在此填入 DeepSeek API Key

  static readonly DEEPSEEK_BASE_URL: string = 'https://api.deepseek.com';

  /** Chat Completions 模型名，如 deepseek-chat / deepseek-reasoner */
  static readonly DEEPSEEK_MODEL: string = 'deepseek-chat';

  /** SSE 读超时（毫秒）：深度思考模型可能 10~60s 才开始输出 */
  static readonly SSE_TIMEOUT: number = 300000;

  static get hasApiKey(): boolean {
    return Config.DEEPSEEK_API_KEY.length > 0;
  }
}
