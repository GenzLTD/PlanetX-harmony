/**
 * CompanyCard — 企业卡片组件（T010）
 *
 * 对标 704：首字图标 / 企业名 / 行业·城市标签 / 展位岗位信息 / 收藏 / 位置操作。
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Component
export struct CompanyCard {
  @Prop companyId: string = '';
  @Prop companyName: string = '';
  @Prop boothNo: string = '';
  @Prop industry: string = '';
  @Prop city: string = '';
  /** online_offline | online_only */
  @Prop attendance: string = '';
  @Prop jobCount: number = 0;
  @Prop favorite: boolean = false;

  /** 卡片点击（进该企业岗位列表） */
  onTap?: (companyId: string) => void;
  /** 收藏/取消收藏 */
  onFavorite?: (companyId: string) => void;
  /** 企业位置 */
  onLocation?: (companyId: string) => void;

  /** 企业名首字（圆形图标占位） */
  private firstChar(): string {
    if (this.companyName.length === 0) {
      return '企';
    }
    return this.companyName[0];
  }

  private isFavPicked(): boolean {
    return this.favorite;
  }

  build() {
    Row({ space: Spacing.SpaceMD }) {
      // ── 首字图标 ──
      Text(this.firstChar())
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.HarmonyBlue)
        .backgroundColor(Colors.TagBlueBg)
        .textAlign(TextAlign.Center)
        .width(44)
        .height(44)
        .borderRadius(Spacing.RadiusFull)

      // ── 企业信息主体 ──
      Column({ space: Spacing.SpaceXS }) {
        Text(this.companyName)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row() {
          if (this.industry.length > 0) {
            Text(this.industry)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.HarmonyBlue)
              .backgroundColor(Colors.TagBlueBg)
              .borderRadius(Spacing.RadiusSM)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .margin({ right: 6 })
          }
          if (this.city.length > 0) {
            Text(this.city)
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.HarmonyBlue)
              .backgroundColor(Colors.TagBlueBg)
              .borderRadius(Spacing.RadiusSM)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          }
        }
        .width('100%')

        Row() {
          if (this.boothNo.length > 0) {
            Text(Res.getf($r('app.string.jf_company_booth'), this.boothNo))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextSecondary)
          }
          Text(Res.getf($r('app.string.jf_company_jobs_count'), this.jobCount.toString()))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ left: this.boothNo.length > 0 ? Spacing.SpaceMD : 0 })
        }
        .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // ── 右侧操作列 ──
      Column({ space: Spacing.SpaceMS }) {
        Text(this.isFavPicked() ? '⭐' : '☆')
          .fontSize(Typography.FontSubtitle)
          .fontColor(this.isFavPicked() ? Colors.Brand : Colors.TextTertiary)
          .onClick(() => {
            if (this.onFavorite) {
              this.onFavorite(this.companyId);
            }
          })

        Row({ space: Spacing.SpaceXS }) {
          Text('📍')
            .fontSize(Typography.FontCaption)
          Text($r('app.string.jf_job_location'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
        }
        .onClick(() => {
          if (this.onLocation) {
            this.onLocation(this.companyId);
          }
        })
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding(Spacing.SpaceMD)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .onClick(() => {
      if (this.onTap) {
        this.onTap(this.companyId);
      }
    })
  }
}
