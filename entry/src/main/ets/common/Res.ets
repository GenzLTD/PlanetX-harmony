/**
 * Res.ets — 逻辑代码中读取字符串资源 + 语言判断
 *
 * build() 内直接用 $r('app.string.<key>')；
 * 赋值给 @State / 变量、拼接动态内容时用 Res.get($r('app.string.<key>'))。
 * EntryAbility.onCreate 里先调用 Res.init(this.context)。
 */
import { common } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';

export class Res {
  private static context: common.Context | null = null;

  static init(context: common.Context): void {
    Res.context = context;
  }

  /** 取纯文本资源 */
  static get(res: Resource): string {
    const ctx = Res.context;
    if (!ctx) {
      return '';
    }
    return ctx.resourceManager.getStringSync(res.id);
  }

  /** 取带占位符（%s/%d）的资源并填 1~3 个参数 */
  static getf(res: Resource, arg1: string, arg2?: string, arg3?: string): string {
    const ctx = Res.context;
    if (!ctx) {
      return '';
    }
    if (arg2 === undefined) {
      return ctx.resourceManager.getStringSync(res.id, arg1);
    }
    if (arg3 === undefined) {
      return ctx.resourceManager.getStringSync(res.id, arg1, arg2);
    }
    return ctx.resourceManager.getStringSync(res.id, arg1, arg2, arg3);
  }

  /** 当前系统语言是否中文（题库等数据集语言选择用） */
  static isZh(): boolean {
    return i18n.System.getSystemLanguage().startsWith('zh');
  }
}
