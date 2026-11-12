/**
 * LmLoading - 加载状态组件
 *
 * 支持全屏覆盖和行内两种模式
 * 可自定义加载文案
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Component
export struct LmLoading {
  /** 是否显示 */
  @Prop visible: boolean = true;
  /** 加载文字 */
  @Prop message: string = Res.get($r('app.string.lmload_message'));
  /** 是否全屏覆盖模式 */
  @Prop isOverlay: boolean = false;
  /** 加载图标大小 */
  @Prop iconSize: number = 32;

  build() {
    if (!this.visible) {
      // 返回空节点
      Stack() {}
      return;
    }

    if (this.isOverlay) {
      // 全屏遮罩模式
      Stack() {
        Column({ space: Spacing.SpaceMD }) {
          LoadingProgress()
            .width(this.iconSize)
            .height(this.iconSize)
            .color(Colors.Accent);

          if (this.message) {
            Text(this.message)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary);
          }
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('rgba(255, 255, 255, 0.9)')
    } else {
      // 行内模式
      Column({ space: Spacing.SpaceMD }) {
        LoadingProgress()
          .width(this.iconSize)
          .height(this.iconSize)
          .color(Colors.Accent);

        if (this.message) {
          Text(this.message)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary);
        }
      }
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
    }
  }
}
