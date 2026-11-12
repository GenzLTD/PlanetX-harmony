/**
 * LmButton - 通用按钮组件
 *
 * 支持四种样式变体：primary（主按钮）、secondary（次按钮）、outline（描边）、text（文字）
 * 支持三种尺寸：sm、md、lg
 * 支持加载态、禁用态和图标
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

/** 按钮样式 */
export type ButtonVariant = 'primary' | 'secondary' | 'outline' | 'text';
/** 按钮尺寸 */
export type ButtonSize = 'sm' | 'md' | 'lg';

@Component
export struct LmButton {
  /** 按钮文字 */
  @Prop label: string = Res.get($r('app.string.lmbtn_label'));
  /** 样式变体 */
  @Prop variant: ButtonVariant = 'primary';
  /** 按钮尺寸 */
  @Prop buttonSize: ButtonSize = 'md';
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否加载中 */
  @Prop loading: boolean = false;
  /** 是否撑满宽度 */
  @Prop fullWidth: boolean = true;
  /** 点击回调 */
  onTap?: () => void;

  /** 根据变体获取背景色 — primary 用鸿蒙蓝（主 CTA）；橙留给选中/点缀 */
  private getBgColor(): string {
    if (this.disabled) {
      return Colors.BgTertiary;
    }
    switch (this.variant) {
      case 'primary':
        return Colors.HarmonyBlue;
      case 'secondary':
        return Colors.BgPage;
      case 'outline':
        return Colors.BgCard;
      case 'text':
        return 'transparent';
      default:
        return Colors.HarmonyBlue;
    }
  }

  /** 根据变体获取文字色 */
  private getTextColor(): string {
    if (this.disabled) {
      return Colors.TextTertiary;
    }
    switch (this.variant) {
      case 'primary':
        return Colors.TextInverse;
      case 'secondary':
        return Colors.TextPrimary;
      case 'outline':
        return Colors.HarmonyBlue;
      case 'text':
        return Colors.HarmonyBlue;
      default:
        return Colors.TextInverse;
    }
  }

  /** 根据尺寸获取高度 */
  private getHeight(): number {
    switch (this.buttonSize) {
      case 'sm':
        return 36;
      case 'md':
        return Spacing.ButtonHeight;
      case 'lg':
        return 56;
      default:
        return Spacing.ButtonHeight;
    }
  }

  /** 根据尺寸获取字号 */
  private getFontSize(): number {
    switch (this.buttonSize) {
      case 'sm':
        return Typography.FontCaption;
      case 'md':
        return Typography.FontBody;
      case 'lg':
        return Typography.FontSubtitle;
      default:
        return Typography.FontBody;
    }
  }

  build() {
    Button() {
      Row({ space: Spacing.SpaceSM }) {
        if (this.loading) {
          LoadingProgress()
            .width(Typography.FontBody)
            .height(Typography.FontBody)
            .color(this.getTextColor());
        }

        Text(this.label)
          .fontSize(this.getFontSize())
          .fontWeight(Typography.WeightMedium)
          .fontColor(this.getTextColor());
      }
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
    }
    .type(ButtonType.Normal)
    .borderRadius(Spacing.RadiusCapsule)
    .backgroundColor(this.getBgColor())
    .height(this.getHeight())
    .width(this.fullWidth ? '100%' : undefined)
    .enabled(!this.disabled && !this.loading)
    .border(
      this.variant === 'outline'
        ? { width: 1, color: this.disabled ? Colors.BorderLight : Colors.HarmonyBlue }
        : { width: 0 }
    )
    .onClick(() => {
      if (this.onTap) {
        this.onTap();
      }
    })
  }
}
