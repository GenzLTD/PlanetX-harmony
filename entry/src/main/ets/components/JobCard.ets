/**
 * JobCard — 岗位卡片组件（T009）
 *
 * 对标 705：职位名 / 薪资 / 企业 / 标签（学历、企业所在地）
 * + 底部「企业位置 / 收藏 / 投递简历」操作组，收藏态与已投递态视觉反馈。
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Component
export struct JobCard {
  @Prop jobId: string = '';
  @Prop jobTitle: string = '';
  @Prop salary: string = '';
  @Prop companyName: string = '';
  @Prop location: string = '';
  @Prop tags: string[] = [];
  /** online_offline | online_only | '' */
  @Prop attendance: string = '';
  @Prop boothNo: string = '';
  @Prop favorite: boolean = false;
  @Prop applied: boolean = false;

  /** 卡片点击（进岗位详情） */
  onTap?: (jobId: string) => void;
  /** 岗位匹配（组装 JD 文本进 JdMatchPage） */
  onMatch?: (jobId: string) => void;
  /** 收藏/取消收藏 */
  onFavorite?: (jobId: string) => void;
  /** 投递简历 */
  onApply?: (jobId: string) => void;
  /** 企业位置 */
  onLocation?: (jobId: string) => void;

  private isFavPicked(): boolean {
    return this.favorite;
  }

  private isApplyDone(): boolean {
    return this.applied;
  }

  /** 仅线上参会角标是否展示 */
  private showOnlineOnlyBadge(): boolean {
    return this.attendance === 'online_only';
  }

  build() {
    Column() {
      // ── 职位名 + 仅线上角标 ──
      Row() {
        Text(this.jobTitle)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .lineHeight(Typography.LineTitle)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        if (this.showOnlineOnlyBadge()) {
          Text($r('app.string.jf_online_only_label'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.Cyan)
            .backgroundColor(Colors.BgCard)
            .borderRadius(Spacing.RadiusSM)
            .border({ width: 1, color: Colors.Cyan })
            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
            .margin({ left: Spacing.SpaceSM })
        }
      }
      .width('100%')

      // ── 薪资 ──
      if (this.salary.length > 0) {
        Text(this.salary)
          .fontSize(Typography.FontBody)
          .fontWeight(Typography.WeightMedium)
          .fontColor(Colors.Brand)
          .margin({ top: Spacing.SpaceXS })
      }

      // ── 企业 · 展位 ──
      Row() {
        Text(this.companyName)
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        if (this.boothNo.length > 0) {
          Text(Res.getf($r('app.string.jf_company_booth'), this.boothNo))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .margin({ left: Spacing.SpaceSM })
        }
      }
      .width('100%')
      .margin({ top: Spacing.SpaceXS })

      // ── 标签行 ──
      Row() {
        ForEach(this.tags, (tag: string) => {
          Text(tag)
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.HarmonyBlue)
            .backgroundColor(Colors.TagBlueBg)
            .borderRadius(Spacing.RadiusSM)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            .margin({ right: 6 })
        }, (tag: string) => tag)
      }
      .width('100%')
      .margin({ top: Spacing.SpaceSM })

      // ── 操作按钮组：企业位置 / 收藏 / 投递简历 ──
      Row() {
        Row({ space: Spacing.SpaceXS }) {
          Text('📍')
            .fontSize(Typography.FontCaption)
          Text($r('app.string.jf_job_location'))
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextSecondary)
        }
        .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 6, bottom: 6 })
        .borderRadius(Spacing.RadiusCapsule)
        .backgroundColor(Colors.BgPage)
        .onClick(() => {
          if (this.onLocation) {
            this.onLocation(this.jobId);
          }
        })

        Row({ space: Spacing.SpaceXS }) {
          Text(this.isFavPicked() ? '⭐' : '☆')
            .fontSize(Typography.FontCaption)
          Text(this.isFavPicked() ? $r('app.string.jf_job_favorited') : $r('app.string.jf_job_favorite'))
            .fontSize(Typography.FontCaption)
            .fontColor(this.isFavPicked() ? Colors.Brand : Colors.TextSecondary)
        }
        .padding({ left: Spacing.SpaceSM, right: Spacing.SpaceSM, top: 6, bottom: 6 })
        .borderRadius(Spacing.RadiusCapsule)
        .backgroundColor(this.isFavPicked() ? Colors.TagBrandBg : Colors.BgPage)
        .margin({ left: Spacing.SpaceSM })
        .onClick(() => {
          if (this.onFavorite) {
            this.onFavorite(this.jobId);
          }
        })

        Blank()

        if (this.onMatch) {
          Text($r('app.string.jf_btn_match'))
            .fontSize(Typography.FontCaption)
            .fontWeight(Typography.WeightMedium)
            .fontColor(Colors.HarmonyBlue)
            .backgroundColor(Colors.TagBlueBg)
            .borderRadius(Spacing.RadiusCapsule)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .margin({ right: Spacing.SpaceSM })
            .onClick(() => {
              if (this.onMatch) {
                this.onMatch(this.jobId);
              }
            })
        }

        Text(this.isApplyDone() ? $r('app.string.jf_job_applied') : $r('app.string.jf_job_apply'))
          .fontSize(Typography.FontCaption)
          .fontWeight(Typography.WeightMedium)
          .fontColor(this.isApplyDone() ? Colors.TextTertiary : Colors.HarmonyBlue)
          .backgroundColor(this.isApplyDone() ? Colors.BgTertiary : Colors.TagBlueBg)
          .borderRadius(Spacing.RadiusCapsule)
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
          .onClick(() => {
            if (this.onApply) {
              this.onApply(this.jobId);
            }
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: Spacing.SpaceMD })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Spacing.SpaceMD)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .onClick(() => {
      if (this.onTap) {
        this.onTap(this.jobId);
      }
    })
  }
}
