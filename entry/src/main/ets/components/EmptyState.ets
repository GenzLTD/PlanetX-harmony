/**
 * EmptyState — 通用空状态组件（T007）
 *
 * 场景：附件简历回形针空态、无收藏、无记录、列表无数据等。
 * 结构：图标（符号字符占位）+ 标题 + 说明（可选）+ 引导按钮（可选）。
 */

import { Colors, Spacing, Typography } from '../theme';

@Component
export struct EmptyState {
  /** 图标符号（emoji/字符占位，如 '📎'、'⭐'、'📭'） */
  @Prop iconText: string = '📭';
  /** 标题文案 */
  @Prop titleText: string = '';
  /** 说明文案（可选，空串不渲染） */
  @Prop descText: string = '';
  /** 引导按钮文案（可选，空串不渲染） */
  @Prop actionLabel: string = '';
  /** 引导按钮回调 */
  onAction?: () => void;

  build() {
    Column({ space: Spacing.SpaceSM }) {
      Text(this.iconText)
        .fontSize(48)
        .lineHeight(56)
        .textAlign(TextAlign.Center)

      Text(this.titleText)
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightMedium)
        .fontColor(Colors.TextPrimary)
        .textAlign(TextAlign.Center)

      if (this.descText.length > 0) {
        Text(this.descText)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .textAlign(TextAlign.Center)
          .lineHeight(Typography.LineCaption)
      }

      if (this.actionLabel.length > 0) {
        Button(this.actionLabel)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .height(40)
          .padding({ left: Spacing.SpaceXL, right: Spacing.SpaceXL })
          .margin({ top: Spacing.SpaceSM })
          .onClick(() => {
            if (this.onAction) {
              this.onAction();
            }
          })
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({
      left: Spacing.SpaceXL,
      right: Spacing.SpaceXL,
      top: Spacing.Space3XL,
      bottom: Spacing.Space3XL
    })
  }
}
