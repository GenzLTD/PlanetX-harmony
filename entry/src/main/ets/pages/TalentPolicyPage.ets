/**
 * 人才政策页（对标 701，US12）
 *
 * - 头部：TALENT POLICY / 广东21个地市人才政策 / 副标题 / 统计文案
 * - 21 地市列表：左「码」图标 + 城市名 + 「二维码」标签 + 箭头
 * - 点击地市弹窗展示该地市二维码（占位资源）
 * - 页脚提示；外部跳链入口统一走 JobFairContent 配置位（US13，T035）
 *
 * 数据读 JobFairContent.POLICY_CITIES（广东 21 地市）。
 */
import { router } from '@kit.ArkUI';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';
import { JobFairContent } from '../common/JobFairContent';
import type { JfPolicyCity } from '../common/JobFairContent';
import { ExternalLinkDialog } from '../components/ExternalLinkDialog';

/** 地市二维码弹窗（占位二维码资源） */
@CustomDialog
struct PolicyQrDialog {
  controller: CustomDialogController;
  private cityName: string = '';
  private qrResource: Resource = $r('app.media.qr_placeholder');

  build() {
    Column() {
      // 标题：%s人才政策
      Text(Res.getf($r('app.string.jf_policy_dialog_title'), this.cityName))
        .fontSize(Typography.FontTitle)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.TextPrimary)

      // 占位二维码
      Image(this.qrResource)
        .width(180)
        .height(180)
        .objectFit(ImageFit.Contain)
        .borderRadius(Spacing.RadiusMD)
        .margin({ top: Spacing.SpaceLG })

      // 提示
      Text($r('app.string.jf_policy_qr_hint'))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: Spacing.SpaceMD })

      // 关闭按钮
      Button($r('app.string.jf_btn_confirm'))
        .fontSize(Typography.FontBody)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.TextInverse)
        .backgroundColor(Colors.HarmonyBlue)
        .borderRadius(Spacing.RadiusMD)
        .height(40)
        .width('100%')
        .margin({ top: Spacing.SpaceLG })
        .onClick(() => {
          this.controller.close();
        })
    }
    .padding({ left: Spacing.SpaceLG, right: Spacing.SpaceLG, top: Spacing.SpaceLG, bottom: Spacing.SpaceLG })
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .width('86%')
  }
}

@Entry
@Component
struct TalentPolicyPage {
  @State cities: JfPolicyCity[] = JobFairContent.POLICY_CITIES;

  private qrDialogController: CustomDialogController | null = null;

  aboutToAppear(): void {
  }

  /** 点击地市：弹窗展示该地市二维码（占位资源） */
  openCityQr(city: JfPolicyCity): void {
    this.qrDialogController = new CustomDialogController({
      builder: PolicyQrDialog({
        cityName: city.cityName,
        qrResource: city.qrResource
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true
    });
    this.qrDialogController.open();
  }

  /** 外部跳链入口（US13，T035）：统一走 JobFairContent 配置位 */
  openTalentPort(): void {
    ExternalLinkDialog.show('gba_talent_port');
  }

  goBack(): void {
    router.back();
  }

  build() {
    Column() {
      // 顶部导航
      this.buildHeader()

      Scroll() {
        Column() {
          // 头部信息区
          this.buildHero()

          // 21 地市列表
          this.buildCityList()

          // 页脚提示
          this.buildFooter()

          // 外部跳链入口（粤港澳大湾区广东人才港）
          this.buildTalentPortEntry()
        }
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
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

      Text($r('app.string.jf_zone_policy'))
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

  /** 头部信息区：TALENT POLICY / 广东21个地市人才政策 / 副标题 / 统计 */
  @Builder
  buildHero() {
    Column() {
      Text($r('app.string.jf_policy_header'))
        .fontSize(Typography.FontCaption)
        .fontWeight(FontWeight.Medium)
        .fontColor(Colors.HarmonyBlue)
        .margin({ top: Spacing.SpaceLG })

      Text($r('app.string.jf_policy_title'))
        .fontSize(Typography.FontHeading)
        .fontWeight(FontWeight.Bold)
        .fontColor(Colors.TextPrimary)
        .margin({ top: 4 })

      Text($r('app.string.jf_policy_subtitle'))
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextSecondary)
        .margin({ top: Spacing.SpaceSM })

      // 统计文案：共 N 个地市 · 二维码入口 N 个（对标 701）
      Text(Res.getf($r('app.string.jf_policy_stat'),
        `${this.cities.length}`, `${this.cities.length}`))
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: Spacing.SpaceXS })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 21 地市列表：绿色「码」图标 + 城市名 + 「二维码」标签 + 箭头 */
  @Builder
  buildCityList() {
    Column() {
      ForEach(this.cities, (city: JfPolicyCity, idx: number) => {
        Row() {
          // 左侧绿色「码」字图标
          Text($r('app.string.jf_policy_code'))
            .fontSize(Typography.FontCaption)
            .fontWeight(FontWeight.Medium)
            .fontColor(Colors.TextInverse)
            .width(30)
            .height(30)
            .textAlign(TextAlign.Center)
            .borderRadius(8)
            .backgroundColor('#10B981')

          // 城市名
          Text(city.cityName)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextPrimary)
            .layoutWeight(1)
            .margin({ left: Spacing.SpaceMD })

          // 「二维码」标签
          Text($r('app.string.jf_policy_qr_tag'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextSecondary)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(10)
            .backgroundColor(Colors.BgPage)
            .margin({ right: Spacing.SpaceSM })

          // 右箭头
          Text('›')
            .fontSize(20)
            .fontColor(Colors.TextTertiary)
        }
        .width('100%')
        .height(56)
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
        .onClick(() => {
          this.openCityQr(city);
        })

        if (idx < this.cities.length - 1) {
          Divider()
            .color(Colors.BorderLight)
            .strokeWidth(0.5)
            .margin({ left: 54 })
        }
      }, (city: JfPolicyCity) => city.cityName)
    }
    .width('100%')
    .borderRadius(Spacing.RadiusMD)
    .backgroundColor(Colors.BgCard)
    .margin({ top: Spacing.SpaceLG })
  }

  /** 页脚提示 */
  @Builder
  buildFooter() {
    Text($r('app.string.jf_policy_footer'))
      .fontSize(Typography.FontCaption)
      .fontColor(Colors.TextTertiary)
      .width('100%')
      .textAlign(TextAlign.Center)
      .margin({ top: Spacing.SpaceMD })
  }

  /** 外部跳链入口：粤港澳大湾区广东人才港（URL 配置位空串 → 链接配置中） */
  @Builder
  buildTalentPortEntry() {
    Row() {
      Text('🏛️').fontSize(18)
      Text(JobFairContent.getLink('gba_talent_port').displayName)
        .fontSize(Typography.FontBody)
        .fontColor(Colors.TextPrimary)
        .layoutWeight(1)
        .margin({ left: Spacing.SpaceMD })
      Text('›')
        .fontSize(20)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .height(56)
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
    .borderRadius(Spacing.RadiusMD)
    .backgroundColor(Colors.BgCard)
    .margin({ top: Spacing.SpaceLG })
    .onClick(() => {
      this.openTalentPort();
    })
  }
}
