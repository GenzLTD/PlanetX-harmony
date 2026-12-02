/**
 * FilterChips — 线上线下参会计数筛选胶囊（T006）
 *
 * 对标 704/705：「线上线下参会 N」「仅线上参会 N」两枚胶囊互斥切换。
 * 选中态：蓝字 + 浅蓝底 + 蓝描边；未选中态：灰字 + 白底 + 浅描边。
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Component
export struct FilterChips {
  /** 线上线下参会计数 */
  @Prop onlineOfflineCount: number = 0;
  /** 仅线上参会计数 */
  @Prop onlineOnlyCount: number = 0;
  /** 当前选中：online_offline | online_only */
  @Prop selected: string = 'online_offline';
  /** 切换回调 */
  onSelectedChange?: (attendance: string) => void;

  /** 生成胶囊文案（含计数） */
  private chipLabel(attendance: string): string {
    if (attendance === 'online_only') {
      return Res.getf($r('app.string.jf_filter_online_only'), this.onlineOnlyCount.toString());
    }
    return Res.getf($r('app.string.jf_filter_online_offline'), this.onlineOfflineCount.toString());
  }

  private isPicked(attendance: string): boolean {
    return this.selected === attendance;
  }

  private select(attendance: string): void {
    if (this.selected === attendance) {
      return; // 互斥切换：点击已选项不动作
    }
    if (this.onSelectedChange) {
      this.onSelectedChange(attendance);
    }
  }

  build() {
    Row({ space: Spacing.SpaceSM }) {
      Text(this.chipLabel('online_offline'))
        .fontSize(Typography.FontCaption)
        .fontWeight(this.isPicked('online_offline') ? Typography.WeightMedium : Typography.WeightNormal)
        .fontColor(this.isPicked('online_offline') ? Colors.HarmonyBlue : Colors.TextSecondary)
        .backgroundColor(this.isPicked('online_offline') ? Colors.TagBlueBg : Colors.BgCard)
        .borderRadius(Spacing.RadiusCapsule)
        .border({
          width: 1,
          color: this.isPicked('online_offline') ? Colors.HarmonyBlue : Colors.BorderLight
        })
        .padding({
          left: Spacing.SpaceMD,
          right: Spacing.SpaceMD,
          top: Spacing.SpaceSM,
          bottom: Spacing.SpaceSM
        })
        .onClick(() => this.select('online_offline'))

      Text(this.chipLabel('online_only'))
        .fontSize(Typography.FontCaption)
        .fontWeight(this.isPicked('online_only') ? Typography.WeightMedium : Typography.WeightNormal)
        .fontColor(this.isPicked('online_only') ? Colors.HarmonyBlue : Colors.TextSecondary)
        .backgroundColor(this.isPicked('online_only') ? Colors.TagBlueBg : Colors.BgCard)
        .borderRadius(Spacing.RadiusCapsule)
        .border({
          width: 1,
          color: this.isPicked('online_only') ? Colors.HarmonyBlue : Colors.BorderLight
        })
        .padding({
          left: Spacing.SpaceMD,
          right: Spacing.SpaceMD,
          top: Spacing.SpaceSM,
          bottom: Spacing.SpaceSM
        })
        .onClick(() => this.select('online_only'))
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}
