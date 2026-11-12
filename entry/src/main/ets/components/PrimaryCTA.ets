/**
 * PrimaryCTA — 主按钮组件（单一强焦点）
 *
 * 状态对立：
 * - 禁用态：灰底 + 灰字 + 无投影 + 不可点击
 * - 可用态：鸿蒙蓝主 CTA + 白字 + 蓝色轻投影 + 可点击
 * - 过渡：300ms EaseOut 动画
 */
import {
  RadiusButton,
  BtnDisabledBg,
  BtnDisabledText,
  BtnEnabledBg,
  BtnEnabledText,
  ShadowCTA
} from '../tokens/BrandTokens';
import { Res } from '../common/Res';

@Component
export struct PrimaryCTA {
  @Prop label: string = Res.get($r('app.string.cta_next'));
  @Prop canActivate: boolean = false;
  onConfirm?: () => void;

  build() {
    Button(this.label)
      .width('86%')
      .height(48)
      .fontSize(16)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.canActivate ? BtnEnabledText : BtnDisabledText)
      .backgroundColor(this.canActivate ? BtnEnabledBg : BtnDisabledBg)
      .borderRadius(RadiusButton)
      .enabled(this.canActivate)
      .shadow(this.canActivate ? ShadowCTA : {
        radius: 0,
        color: '#00000000',
        offsetX: 0,
        offsetY: 0
      })
      .onClick(() => {
        if (this.canActivate && this.onConfirm) {
          this.onConfirm();
        }
      })
      .animation({ duration: 300, curve: Curve.EaseOut })
  }
}
