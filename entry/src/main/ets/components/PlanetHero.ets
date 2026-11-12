/**
 * PlanetHero — 星球3D品牌主视觉组件
 *
 * 替代纯灰底问卷头，用光晕+星球插画建立品牌记忆点
 * 注意：Circle.blur() 会产生方形模糊边缘，需外套 Column + clip 裁剪为圆
 */
import {
  AvatarColors,
  TextTertiary,
  TextInverse
} from '../tokens/BrandTokens';
import { Res } from '../common/Res';

@Component
export struct PlanetHero {
  @Prop imageUrl: Resource = $r('app.media.icon');
  @Prop heroHeight: number = 220;

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 橙色光晕背景（外圈）— 用 Column + clip 裁剪模糊
      Column()
        .width(200)
        .height(200)
        .borderRadius(100)
        .clip(true)
        .backgroundColor('#4DFF7B32')
        .blur(60)

      // 蓝色光晕背景（内圈）
      Column()
        .width(140)
        .height(140)
        .borderRadius(70)
        .clip(true)
        .backgroundColor('#33007DFF')
        .blur(40)

      // 3D 星球插画（替换为实际设计资源）
      Image(this.imageUrl)
        .width(120)
        .height(120)
        .objectFit(ImageFit.Contain)
    }
    .width('100%')
    .height(this.heroHeight)
  }
}

/**
 * AvatarStack — 头像堆叠组件
 *
 * 负间距 Row 实现堆叠效果，传达「多人已参与」的社会认同
 */
@Component
export struct AvatarStack {
  @Prop count: number = 4;
  @Prop label: string = Res.get($r('app.string.hero_avatar_label'));
  private avatarSize: number = 28;
  private overlapSpacing: number = -8;

  build() {
    Row({ space: this.overlapSpacing }) {
      ForEach(new Array<number>(this.count), (_: number, index: number) => {
        Circle()
          .width(this.avatarSize)
          .height(this.avatarSize)
          .fill(AvatarColors[index % AvatarColors.length])
          .border({ width: 1.5, color: TextInverse })
      })

      Text(this.label)
        .fontSize(11)
        .fontColor(TextTertiary)
        .margin({ left: 12 - this.overlapSpacing })
    }
  }
}
