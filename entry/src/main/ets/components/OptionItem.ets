/**
 * OptionItem — 答题选项组件
 *
 * 选中态：品牌橙描边(1.5vp) + 浅橙填充 + 圆角标识高亮
 * 默认态：灰色描边(1vp) + 白色底
 * 过渡：200ms EaseOut 动画
 */
import {
  RadiusInner,
  OptionBgNormal,
  OptionBgSelected,
  OptionBorderNormal,
  OptionBorderSelected,
  OptionTextNormal,
  OptionTextSelected,
  OptionKeyMuted,
  OrangePlanetX,
  OrangeLight,
  BgSurface
} from '../tokens/BrandTokens';

@Component
export struct OptionItem {
  @Prop label: string = '';
  @Prop isSelected: boolean = false;
  @Prop disabled: boolean = false;
  onTap?: () => void;

  /**
   * 从 label 提取选项字母（如 'A 积极解决' → 'A'）
   */
  private getLetter(): string {
    return this.label.length > 0 ? this.label[0] : '';
  }

  /**
   * 从 label 提取选项正文（如 'A 积极解决' → ' 积极解决'）
   */
  private getBody(): string {
    return this.label.substring(1);
  }

  build() {
    Row() {
      // 选项字母标识（圆形）
      Text(this.getLetter())
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.isSelected ? OrangePlanetX : OptionKeyMuted)
        .width(32)
        .height(32)
        .borderRadius(16)
        .backgroundColor(this.isSelected ? OrangeLight : BgSurface)
        .textAlign(TextAlign.Center)

      // 选项正文
      Text(this.getBody())
        .fontSize(15)
        .fontColor(this.isSelected ? OptionTextSelected : OptionTextNormal)
        .margin({ left: 12 })
        .layoutWeight(1)
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 16 })
    .backgroundColor(this.isSelected ? OptionBgSelected : OptionBgNormal)
    .border({
      width: this.isSelected ? 1.5 : 1,
      color: this.isSelected ? OptionBorderSelected : OptionBorderNormal
    })
    .borderRadius(RadiusInner)
    .onClick(() => {
      if (!this.disabled && this.onTap) {
        this.onTap();
      }
    })
    .animation({ duration: 200, curve: Curve.EaseOut })
  }
}
