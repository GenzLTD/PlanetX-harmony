/**
 * ExternalLinkDialog — 跳链确认弹窗（T008，US13）
 *
 * 对标 702/703：弹「即将打开“XX”小程序」+ 取消/允许；
 * 跳链目标一律读 JobFairContent 配置位（FR-003：禁止硬编码 URL）。
 * URL 未配置（空串）时点「允许」提示「链接配置中」。
 */

import { UIContext } from '@kit.ArkUI';
import { JobFairContent } from '../common/JobFairContent';
import type { JfExternalLink } from '../common/JobFairContent';
import { Res } from '../common/Res';
import { Colors } from '../theme';

export class ExternalLinkDialog {
  /** 按跳链配置位标识弹确认框 */
  static show(linkKey: string): void {
    const link: JfExternalLink = JobFairContent.getLink(linkKey);
    const title: string = Res.getf($r('app.string.jf_link_dialog_title'), link.displayName);
    const uiContext: UIContext | undefined = UIContext.getLastFocusedUIContext();
    if (uiContext === undefined) {
      return; // 无前台 UI 实例时静默放弃弹窗
    }

    // 对标 702/703：单行提示文字 + 取消/允许双按钮（AlertDialog 按钮形态要求 message 必填）
    uiContext.showAlertDialog({
      message: title,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: Res.get($r('app.string.jf_btn_cancel')),
        fontColor: Colors.TextSecondary,
        action: () => {
          // 取消：关闭弹窗不跳转
        }
      },
      secondaryButton: {
        value: Res.get($r('app.string.jf_btn_allow')),
        fontColor: Colors.HarmonyBlue,
        action: () => {
          ExternalLinkDialog.open(link);
        }
      }
    });
  }

  /** 允许后执行跳转；URL 未配置提示「链接配置中」 */
  private static open(link: JfExternalLink): void {
    if (link.url.length === 0) {
      const uiContext: UIContext | undefined = UIContext.getLastFocusedUIContext();
      if (uiContext === undefined) {
        return;
      }
      uiContext.getPromptAction().showToast({
        message: Res.get($r('app.string.jf_link_not_ready')),
        duration: 2000
      });
      return;
    }
    // URL 配置后接入实际跳转；本期空串占位（FR-003）
  }
}
