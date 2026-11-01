/**
 * LmInput - 通用输入框组件
 *
 * 支持标签、占位符、错误提示、密码模式、清除按钮
 * 内置表单验证反馈
 */

import { Colors, Spacing, Typography } from '../theme';

@Component
export struct LmInput {
  /** 输入值（双向绑定） */
  @Link value: string;
  /** 标签文字 */
  @Prop label: string = '';
  /** 占位符 */
  @Prop placeholder: string = '';
  /** 输入类型 */
  @Prop inputType: InputType = InputType.Normal;
  /** 错误信息 */
  @Prop error: string = '';
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 最大长度 */
  @Prop maxLength: number = -1;
  /** 值变化回调 */
  onChange?: (value: string) => void;

  build() {
    Column({ space: Spacing.SpaceXS }) {
      // 标签
      if (this.label) {
        Text(this.label)
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextSecondary)
          .fontWeight(Typography.WeightMedium)
          .alignSelf(ItemAlign.Start)
      }

      // 输入框
      TextInput({ placeholder: this.placeholder, text: this.value })
        .type(this.inputType)
        .width('100%')
        .height(Spacing.InputHeight)
        .fontSize(Typography.FontBody)
        .fontColor(this.disabled ? Colors.TextTertiary : Colors.TextPrimary)
        .placeholderColor(Colors.TextTertiary)
        .backgroundColor(Colors.BgPage)
        .borderRadius(Spacing.RadiusMD)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .enabled(!this.disabled)
        .maxLength(this.maxLength)
        .border({
          width: 1,
          color: this.error ? Colors.Danger : Colors.BorderDefault,
          radius: Spacing.RadiusMD
        })
        .onChange((value: string) => {
          this.value = value;
          if (this.onChange) {
            this.onChange(value);
          }
        })

      // 错误提示
      if (this.error) {
        Text(this.error)
          .fontSize(Typography.FontSmall)
          .fontColor(Colors.Danger)
          .alignSelf(ItemAlign.Start)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
