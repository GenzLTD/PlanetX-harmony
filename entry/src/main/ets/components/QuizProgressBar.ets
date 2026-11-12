/**
 * QuizProgressBar — 答题进度条
 *
 * 鸿蒙蓝→青色渐变填充轨道，百分比/题号双标注
 * 400ms EaseInOut 过渡动画
 */
import {
  BluePrimary,
  ProgressTrackBg,
  createProgressGradient,
  ProgressHeight,
  TextSecondary
} from '../tokens/BrandTokens';

@Component
export struct QuizProgressBar {
  @Prop current: number = 1;
  @Prop total: number = 10;

  build() {
    Column({ space: 8 }) {
      // 题号 + 百分比
      Row() {
        Text($r('app.string.qprog_counter', String(this.current), String(this.total)))
          .fontSize(13)
          .fontColor(TextSecondary)

        Blank()

        Text(`${this.getProgressPercent()}%`)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(BluePrimary)
      }
      .width('100%')

      // 进度条轨道
      Row() {
        // 已完成段 — 鸿蒙蓝
        Row()
          .width(`${this.getProgressFraction() * 100}%`)
          .height(ProgressHeight)
          .borderRadius(ProgressHeight / 2)
          .linearGradient(createProgressGradient())
          .animation({ duration: 400, curve: Curve.EaseInOut })
      }
      .width('100%')
      .height(ProgressHeight)
      .borderRadius(ProgressHeight / 2)
      .backgroundColor(ProgressTrackBg)
    }
    .width('92%')
    .padding({ top: 16, bottom: 8 })
  }

  private getProgressFraction(): number {
    if (this.total <= 0) return 0;
    return Math.min(this.current / this.total, 1);
  }

  private getProgressPercent(): number {
    return Math.round(this.getProgressFraction() * 100);
  }
}
