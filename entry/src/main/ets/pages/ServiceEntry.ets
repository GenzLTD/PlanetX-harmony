/**
 * ServiceEntryPage — 负一屏风格入口页
 *
 * 保留系统语境：搜索条 / 小艺建议 / 元服务徽章 /「即用即走」
 * 单一强 CTA：「立即测试」胶囊按钮
 */
import { router } from '@kit.ArkUI';
import {
  RadiusCard,
  RadiusButton,
  BluePrimary,
  ShadowCTA,
  SearchBg,
  SearchTextColor,
  SearchHeight,
  createPageGradient,
  BlurStyleCard,
  TextPrimary,
  TextSecondary,
  TextTertiary,
  TextInverse
} from '../tokens/BrandTokens';
import { AvatarStack } from '../components/PlanetHero';
import { Res } from '../common/Res';

@Entry
@Component
struct ServiceEntryPage {
  build() {
    Column() {
      // ── ① 搜索条区域 ──
      this.buildSearchBar()

      // ── ② 小艺建议区 ──
      this.buildXiaoYiSuggestion()

      // ── ③ 星球主视觉 + 元服务卡片 ──
      this.buildPlanetCard()

      Blank()

      // ── ④ 「即用即走」口令 ──
      this.buildInstantFooter()
    }
    .width('100%')
    .height('100%')
    .linearGradient(createPageGradient())
    .padding({ bottom: 16 })
  }

  @Builder
  buildSearchBar() {
    Row() {
      // 搜索图标（用系统符号替代）
      Text('🔍')
        .fontSize(16)

      Text($r('app.string.sentry_search_hint'))
        .fontSize(15)
        .fontColor(SearchTextColor)
        .layoutWeight(1)
        .margin({ left: 8 })
    }
    .width('92%')
    .height(SearchHeight)
    .backgroundColor(SearchBg)
    .borderRadius(SearchHeight / 2)
    .padding({ left: 16, right: 16 })
    .margin({ top: 12, bottom: 16 })
  }

  @Builder
  buildXiaoYiSuggestion() {
    Row({ space: 8 }) {
      // 小艺头像占位
      Circle()
        .width(20)
        .height(20)
        .fill(BluePrimary)

      Text($r('app.string.sentry_xiaoyi_suggestion'))
        .fontSize(13)
        .fontColor(TextSecondary)

      Text($r('app.string.sentry_suggestion_text'))
        .fontSize(13)
        .fontColor(BluePrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)

      // 箭头（用文本替代）
      Text('›')
        .fontSize(18)
        .fontColor(TextTertiary)
    }
    .width('92%')
    .padding({ top: 8, bottom: 8 })
  }

  @Builder
  buildPlanetCard() {
    Stack() {
      // 毛玻璃底座（半透明白保留系统玻璃感）
      Column()
        .width('92%')
        .height(200)
        .borderRadius(RadiusCard)
        .backgroundColor('#99FFFFFF')
        .backgroundBlurStyle(BlurStyleCard)

      // 内容层
      Column() {
        // 第一行：元服务徽章 + 头像堆叠
        Row() {
          Badge({
            value: Res.get($r('app.string.sentry_badge')),
            style: {
              badgeColor: BluePrimary,
              badgeSize: 14,
              color: TextInverse,
              fontSize: 10
            }
          }) {
            Text('')
              .width(0)
              .height(0)
          }

          Blank()

          AvatarStack({ count: 4, label: Res.get($r('app.string.sentry_avatar_label')) })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12 })

        Blank()

        // 底部标题 + CTA
        Row() {
          Column({ space: 4 }) {
            Text($r('app.string.sentry_title'))
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(TextPrimary)

            Text($r('app.string.sentry_subtitle'))
              .fontSize(13)
              .fontColor(TextTertiary)
          }
          .alignItems(HorizontalAlign.Start)

          Blank()

          // 强 CTA — 鸿蒙蓝（系统服务主操作）
          Button($r('app.string.sentry_btn_start'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(BluePrimary)
            .borderRadius(RadiusButton)
            .padding({ left: 20, right: 20 })
            .height(40)
            .fontColor(TextInverse)
            .shadow(ShadowCTA)
            .onClick(() => {
              router.pushUrl({ url: 'pages/GamePage' });
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 16 })
      }
      .width('92%')
      .height(200)
    }
    .margin({ top: 20 })
  }

  @Builder
  buildInstantFooter() {
    Row() {
      // 对勾符号
      Text('✓')
        .fontSize(14)
        .fontColor(BluePrimary)

      Text($r('app.string.sentry_footer_fast'))
        .fontSize(12)
        .fontColor(BluePrimary)
        .margin({ left: 4 })

      Text($r('app.string.sentry_footer_secure'))
        .fontSize(12)
        .fontColor(TextTertiary)
        .margin({ left: 8 })
    }
    .margin({ top: 16 })
    .padding({ bottom: 24 })
  }
}
