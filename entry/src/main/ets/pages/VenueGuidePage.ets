/**
 * 场馆导览页（对标 694/695，US11）
 *
 * - 1号馆/2号馆切换卡
 * - 平面图：捏合缩放 + 拖拽手势、缩放比例指示（如 100%）、
 *   +/− 缩放控制条、全屏模式与「关闭全屏」
 * - 分区标签区（各地市招聘展区/产业专区/综合服务区，点击高亮定位）
 * - 企业位置定位占位入口（展位信息待公布）
 *
 * 数据读 JobFairContent（场馆/分区/占位平面图资源）。
 */
import { router, promptAction } from '@kit.ArkUI';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { JobFairContent } from '../common/JobFairContent';
import type { JfVenueHall, JfVenueZone } from '../common/JobFairContent';
import { ExternalLinkDialog } from '../components/ExternalLinkDialog';

/** 缩放范围 */
const MIN_SCALE = 1;
const MAX_SCALE = 3;
/** 单次拖拽最大偏移（vp），随缩放比例放大 */
const MAX_PAN = 220;

@Entry
@Component
struct VenueGuidePage {
  @State activeHallIdx: number = 0;
  @State imageScale: number = 1;
  @State imageOffsetX: number = 0;
  @State imageOffsetY: number = 0;
  @State isFullscreen: boolean = false;
  @State selectedZoneId: string = '';

  private halls: JfVenueHall[] = JobFairContent.HALLS;
  /** 捏合/拖拽手势起始值（非渲染状态） */
  private pinchStartScale: number = 1;
  private panStartX: number = 0;
  private panStartY: number = 0;

  aboutToAppear(): void {
  }

  /** 当前馆平面图标题：1号馆平面图 */
  getPlanTitle(): string {
    const hall: JfVenueHall = this.halls[this.activeHallIdx];
    return Res.getf($r('app.string.jf_plan_title'), hall.hallName);
  }

  clamp(value: number, min: number, max: number): number {
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }

  /** 切馆：复位缩放与偏移 */
  switchHall(idx: number): void {
    if (idx === this.activeHallIdx) {
      return;
    }
    this.activeHallIdx = idx;
    this.imageScale = 1;
    this.imageOffsetX = 0;
    this.imageOffsetY = 0;
    this.selectedZoneId = '';
  }

  /** 缩放按钮 ± */
  adjustScale(delta: number): void {
    this.imageScale = this.clamp(this.imageScale + delta, MIN_SCALE, MAX_SCALE);
    if (this.imageScale <= 1) {
      this.imageOffsetX = 0;
      this.imageOffsetY = 0;
    }
  }

  resetView(): void {
    this.imageScale = 1;
    this.imageOffsetX = 0;
    this.imageOffsetY = 0;
  }

  /** 点击分区标签：高亮定位（再次点击取消） */
  selectZone(zone: JfVenueZone): void {
    if (this.selectedZoneId === zone.zoneId) {
      this.selectedZoneId = '';
    } else {
      this.selectedZoneId = zone.zoneId;
      this.resetView();
    }
  }

  /** 企业位置定位占位入口（展位信息待公布） */
  locateCompany(): void {
    promptAction.showToast({
      message: $r('app.string.jf_location_placeholder'),
      duration: 1500
    });
  }

  goBack(): void {
    if (this.isFullscreen) {
      this.isFullscreen = false;
      return;
    }
    router.back();
  }

  build() {
    Stack() {
      Column() {
        // 顶部导航
        this.buildHeader()

        Scroll() {
          Column() {
            // 场馆位置信息
            this.buildVenueInfo()

            // 1号馆/2号馆切换卡
            this.buildHallSwitcher()

            // 平面图（缩放/拖拽）
            this.buildPlanArea(false)

            // 分区标签区
            this.buildZoneSection()

            // 企业位置定位占位入口
            this.buildLocateEntry()

            // 到场导航外部跳链入口（T035/US13，URL 配置位空串占位）
            this.buildNavEntry()
          }
          .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')

      // 全屏模式遮罩（对标 695：关闭全屏 + 缩放比例 + 平面图）
      if (this.isFullscreen) {
        this.buildFullscreenOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  @Builder
  buildHeader() {
    Row() {
      Text($r('app.string.jf_back'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.HarmonyBlue)
        .onClick(() => {
          this.goBack();
        })

      Blank()

      Text($r('app.string.jf_venue_title'))
        .fontSize(Typography.FontSubtitle)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.TextPrimary)

      Blank()

      Row().width(48)
    }
    .width('100%')
    .height(48)
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
    .backgroundColor(Colors.BgCard)
  }

  /** 场馆位置信息 */
  @Builder
  buildVenueInfo() {
    Column() {
      Text($r('app.string.jf_venue_location'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: Spacing.SpaceMD })
      Text(JobFairContent.VENUE_NAME)
        .fontSize(Typography.FontTitle)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.TextPrimary)
        .margin({ top: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 1号馆/2号馆切换卡（对标 694：选中蓝色边框与背景） */
  @Builder
  buildHallSwitcher() {
    Row({ space: Spacing.SpaceSM }) {
      ForEach(this.halls, (hall: JfVenueHall, idx: number) => {
        Text(hall.hallName)
          .fontSize(Typography.FontBody)
          .fontWeight(idx === this.activeHallIdx ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(idx === this.activeHallIdx ? Colors.HarmonyBlue : Colors.TextSecondary)
          .padding({ left: 20, right: 20, top: 8, bottom: 8 })
          .borderRadius(18)
          .backgroundColor(idx === this.activeHallIdx ? Colors.TagBlueBg : Colors.BgCard)
          .border({
            width: 1,
            color: idx === this.activeHallIdx ? Colors.HarmonyBlue : Colors.BorderLight
          })
          .onClick(() => {
            this.switchHall(idx);
          })
      }, (hall: JfVenueHall) => hall.hallId)
    }
    .width('100%')
    .margin({ top: Spacing.SpaceMD })
  }

  /**
   * 平面图区域。
   * fullscreen=true 时用于全屏遮罩（无卡片边框）。
   */
  @Builder
  buildPlanArea(fullscreen: boolean) {
    Stack({ alignContent: Alignment.BottomStart }) {
      // 平面图（捏合缩放 + 拖拽）
      Image(this.halls[this.activeHallIdx].hallImage)
        .objectFit(ImageFit.Contain)
        .width('100%')
        .height('100%')
        .scale({
          x: this.imageScale,
          y: this.imageScale
        })
        .translate({
          x: this.imageOffsetX,
          y: this.imageOffsetY
        })
        .gesture(
          GestureGroup(GestureMode.Parallel,
            PinchGesture({ fingers: 2 })
              .onActionStart(() => {
                this.pinchStartScale = this.imageScale;
              })
              .onActionUpdate((event: GestureEvent) => {
                this.imageScale = this.clamp(this.pinchStartScale * event.scale, MIN_SCALE, MAX_SCALE);
              })
              .onActionEnd(() => {
                if (this.imageScale <= 1) {
                  this.imageOffsetX = 0;
                  this.imageOffsetY = 0;
                }
              }),
            PanGesture({ fingers: 1 })
              .onActionStart(() => {
                this.panStartX = this.imageOffsetX;
                this.panStartY = this.imageOffsetY;
              })
              .onActionUpdate((event: GestureEvent) => {
                const limit: number = MAX_PAN * this.imageScale;
                this.imageOffsetX = this.clamp(this.panStartX + event.offsetX, -limit, limit);
                this.imageOffsetY = this.clamp(this.panStartY + event.offsetY, -limit, limit);
              })
          )
        )
        .onClick(() => {
          // 单击复位（缩放后）
          if (this.imageScale > 1) {
            this.resetView();
          }
        })

      // 缩放比例指示器（左下角胶囊，对标 695：100%）
      Text(`${Math.round(this.imageScale * 100)}%`)
        .fontSize(Typography.FontSmall)
        .fontColor(Colors.TextInverse)
        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .borderRadius(11)
        .backgroundColor('#66000000')
        .margin(Spacing.SpaceSM)

      // 缩放控制条（右侧垂直浮动，对标 694/695）
      Column({ space: 8 }) {
        Text('+')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(Colors.TextPrimary)
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(17)
          .backgroundColor(Colors.BgCard)
          .onClick(() => {
            this.adjustScale(0.25);
          })

        Text('−')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(Colors.TextPrimary)
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(17)
          .backgroundColor(Colors.BgCard)
          .onClick(() => {
            this.adjustScale(-0.25);
          })

        if (!fullscreen) {
          Text($r('app.string.jf_btn_fullscreen'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.HarmonyBlue)
            .padding({ left: 8, right: 8, top: 6, bottom: 6 })
            .borderRadius(12)
            .backgroundColor(Colors.BgCard)
            .onClick(() => {
              this.isFullscreen = true;
            })
        }
      }
      .position({ x: '88%', y: '50%' })
    }
    .width('100%')
    .height(fullscreen ? '100%' : 260)
    .borderRadius(fullscreen ? 0 : Spacing.RadiusMD)
    .backgroundColor(fullscreen ? '#F1F3F5' : Colors.BgCard)
    .clip(true)
    .margin({ top: Spacing.SpaceMD })
  }

  /** 全屏模式遮罩（对标 695：关闭全屏 + 平面图 + 缩放比例） */
  @Builder
  buildFullscreenOverlay() {
    Stack() {
      // 平面图（全屏）
      this.buildPlanArea(true)

      // 顶部标题与关闭全屏
      Row() {
        Text(this.getPlanTitle())
          .fontSize(Typography.FontBody)
          .fontWeight(FontWeight.Medium)
          .fontColor(Colors.TextPrimary)

        Blank()

        Text($r('app.string.jf_close_fullscreen'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.HarmonyBlue)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor(Colors.BgCard)
          .onClick(() => {
            this.isFullscreen = false;
          })
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 10, bottom: 10 })
      .position({ x: 0, y: 0 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F3F5')
  }

  /** 分区标签区（各地市招聘展区/产业专区，点击高亮定位） */
  @Builder
  buildZoneSection() {
    Column() {
      // 分组标题：1号馆=各地市招聘展区；2号馆=产业专区
      Text(this.activeHallIdx === 0 ? $r('app.string.jf_zone_cities') : $r('app.string.jf_zone_industry'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: Spacing.SpaceLG, bottom: Spacing.SpaceSM })

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.halls[this.activeHallIdx].zones, (zone: JfVenueZone) => {
          Text(zone.zoneName)
            .fontSize(Typography.FontCaption)
            .fontColor(this.selectedZoneId === zone.zoneId ? Colors.TextInverse : Colors.TextSecondary)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(16)
            .backgroundColor(this.selectedZoneId === zone.zoneId ? Colors.HarmonyBlue : Colors.BgCard)
            .border({
              width: 1,
              color: this.selectedZoneId === zone.zoneId ? Colors.HarmonyBlue : Colors.BorderLight
            })
            .margin({ right: Spacing.SpaceSM, bottom: Spacing.SpaceSM })
            .onClick(() => {
              this.selectZone(zone);
            })
        }, (zone: JfVenueZone) => zone.zoneId)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 企业位置定位占位入口（展位信息待公布） */
  @Builder
  buildLocateEntry() {
    Row() {
      Column() {
        Text($r('app.string.jf_find_booth'))
          .fontSize(Typography.FontBody)
          .fontWeight(FontWeight.Medium)
          .fontColor(Colors.TextPrimary)
        Text($r('app.string.jf_location_placeholder'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('›')
        .fontSize(20)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding(Spacing.SpaceMD)
    .borderRadius(Spacing.RadiusMD)
    .backgroundColor(Colors.BgCard)
    .margin({ top: Spacing.SpaceLG })
    .onClick(() => {
      this.locateCompany();
    })
  }

  /** 到场导航外部跳链入口（经 JobFairContent 配置位弹 ExternalLinkDialog） */
  @Builder
  buildNavEntry() {
    Row() {
      Text('🧭').fontSize(18)
      Text(JobFairContent.getLink('venue_navigation').displayName)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextPrimary)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })
      Text('›')
        .fontSize(20)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding(Spacing.SpaceMD)
    .borderRadius(Spacing.RadiusMD)
    .backgroundColor(Colors.BgCard)
    .margin({ top: Spacing.SpaceSM })
    .onClick(() => {
      ExternalLinkDialog.show('venue_navigation');
    })
  }
}
