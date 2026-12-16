/**
 * 星际人格结果页
 *
 * 参数：
 *   type   人格显示名（星云艺术家 / 黑洞程序员 / 超新星领航员 / 双星星系守护者 / 脉冲星修行者 / 暗物质漫游者）
 *          未传时回落到 GET /v1/game/profile 的 personality_type
 *   source 调用方：hub | match | fleet。重测沿用这个值，返回按钮才和栈下的页面一致。
 *          retake 只兼容旧页，按钮仍写「回到母舰」。
 *
 * 文案按显示名查 personality/personalityBank，不解析 personality_detail
 * （鸿蒙存 `tagline | desc` 拼接串，iOS 存 JSON，两端格式不同）。
 */


import { pasteboard } from '@kit.BasicServicesKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import type { GameProfile } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';
import { buildShareText, findPersonalityByName, getPersonalityEmoji } from '../personality/personalityBank';
import type { PersonalityResult } from '../personality/personalityBank';

@Entry
@Component
struct PersonalityResultPage {
  @State resultName: string = '';
  @State resultEmoji: string = '🪐';
  @State resultTagline: string = '';
  @State resultDesc: string = '';
  @State resultTraits: string[] = [];
  @State source: string = 'hub';
  @State loading: boolean = false;
  @State missing: boolean = false;

  private gameApi: GameApi | null = null;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式：只能读参数
    }

    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      const src: string = (params['source'] as string) || '';
      if (src.length > 0) {
        this.source = src;
      }
      const type: string = (params['type'] as string) || '';
      if (type.length > 0) {
        this.apply(type);
        return;
      }
    }
    this.loadProfileType();
  }

  /** 按显示名填文案；查不到表就只显示名字 + 中性 emoji */
  private apply(name: string): void {
    this.resultName = name;
    const p: PersonalityResult | undefined = findPersonalityByName(name);
    if (p !== undefined) {
      this.resultEmoji = p.emoji;
      this.resultTagline = p.tagline;
      this.resultDesc = p.desc;
      this.resultTraits = p.traits;
      this.missing = false;
    } else {
      this.resultEmoji = getPersonalityEmoji(name);
      this.resultTagline = '';
      this.resultDesc = '';
      this.resultTraits = [];
      this.missing = name.length === 0;
    }
  }

  /** 未带 type：从后端档案补 */
  private loadProfileType(): void {
    if (this.gameApi === null) {
      this.missing = true;
      return;
    }
    this.loading = true;
    this.gameApi.getProfile().then((resp) => {
      this.loading = false;
      if (resp.success && resp.data) {
        const profile: GameProfile = resp.data;
        if ((profile.personality_type ?? '').length > 0) {
          this.apply(profile.personality_type);
          return;
        }
      }
      this.missing = true;
    }).catch(() => {
      this.loading = false;
      this.missing = true;
    });
  }

  private getShareText(): string {
    return buildShareText(this.resultName, this.resultTagline);
  }

  /** 真正写入剪贴板（此前只弹 toast，什么都没复制） */
  private copyShareText(): void {
    if (this.resultName.length === 0) {
      return;
    }
    const text: string = this.getShareText();
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.result_copy_success'), duration: 1500 });
    }).catch((_error: BusinessError) => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.result_copy_failed'), duration: 2000 });
    });
  }

  /** 主按钮文案由调用方决定，动作一律 back */
  private getBackLabel(): ResourceStr {
    if (this.source === 'match') {
      return $r('app.string.result_back_match');
    }
    if (this.source === 'fleet') {
      return $r('app.string.result_back_fleet');
    }
    return $r('app.string.result_back_hub');
  }

  /**
   * 重新测试：换掉本页进入测评，进度清空，调用方留在栈下。
   * source 沿用进入本页时的调用方。写成 retake 会让按钮变成「回到母舰」，
   * back() 却回到匹配或舰队。
   */
  private retake(): void {
    AppStorage.setOrCreate('px_personality_step', 0);
    AppStorage.setOrCreate('px_personality_counts', '{}');
    this.getUIContext().getRouter().replaceUrl({
      url: 'pages/PersonalityQuizPage',
      params: { 'source': this.callerSource() }
    });
  }

  private callerSource(): string {
    if (this.source === 'match' || this.source === 'fleet' || this.source === 'hub') {
      return this.source;
    }
    return 'hub';
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Text($r('app.string.result_back'))
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .onClick((): void => {
              this.getUIContext().getRouter().back();
            })
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD })
        .margin({ top: Spacing.SpaceMD, bottom: Spacing.SpaceML })

        if (this.loading) {
          Column() {
            LoadingProgress()
              .size({ width: 36, height: 36 })
              .color(Colors.HarmonyBlue)
            Text($r('app.string.result_loading'))
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: Spacing.SpaceSM })
          }
          .width('100%')
          .padding({ top: Spacing.SpaceXXL, bottom: Spacing.SpaceXXL })
          .alignItems(HorizontalAlign.Center)
        } else if (this.missing) {
          Column() {
            Text('🪐')
              .fontSize(56)
              .margin({ bottom: Spacing.SpaceMS })
            Text($r('app.string.result_missing_title'))
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .margin({ bottom: Spacing.SpaceSM })
            Text($r('app.string.result_missing_hint'))
              .fontSize(Typography.FontBody)
              .fontColor(Colors.TextSecondary)
              .margin({ bottom: Spacing.SpaceLG })
            Button($r('app.string.result_back_hub'))
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .onClick((): void => {
                this.getUIContext().getRouter().back();
              })
          }
          .width('100%')
          .padding(Spacing.SpaceML)
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusXL)
          .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .alignItems(HorizontalAlign.Center)
        } else {
          Column() {
            Text(this.resultEmoji)
              .fontSize(56)
              .margin({ bottom: Spacing.SpaceMS })

            Text(this.resultName)
              .fontSize(Typography.FontDisplay)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextPrimary)
              .lineHeight(Typography.LineDisplay)
              .margin({ bottom: Spacing.SpaceSM })

            if (this.resultTagline.length > 0) {
              Text(this.resultTagline)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextSecondary)
                .lineHeight(Typography.LineBody)
                .margin({ bottom: Spacing.SpaceLG })
            }

            if (this.resultTraits.length > 0) {
              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
                ForEach(this.resultTraits, (tag: string) => {
                  Text(tag)
                    .fontSize(Typography.FontCaption)
                    .fontColor(Colors.Purple)
                    .backgroundColor(Colors.TagPurpleBg)
                    .borderRadius(Spacing.RadiusCapsule)
                    .padding({
                      left: Spacing.SpaceMS,
                      right: Spacing.SpaceMS,
                      top: 5,
                      bottom: 5
                    })
                    .margin({ left: 4, right: 4, bottom: 8 })
                }, (tag: string): string => tag)
              }
              .width('100%')
              .margin({ bottom: Spacing.SpaceLG })
            }

            if (this.resultDesc.length > 0) {
              Text(this.resultDesc)
                .fontSize(Typography.FontBody)
                .fontColor(Colors.TextSecondary)
                .lineHeight(Typography.LineBody)
                .margin({ bottom: Spacing.SpaceLG })
            }

            // 分享卡
            Column() {
              Text(this.resultEmoji).fontSize(40).margin({ bottom: 4 })
              Text(this.resultName)
                .fontSize(Typography.FontSubtitle)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextPrimary)
                .margin({ bottom: 4 })
              Text($r('app.string.result_share_brand'))
                .fontSize(Typography.FontCaption)
                .fontColor(Colors.TextTertiary)
            }
            .width('100%')
            .backgroundColor(Colors.BgPage)
            .borderRadius(Spacing.RadiusLG)
            .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
            .margin({ bottom: Spacing.SpaceLG })

            // 主 CTA：复制分享文案（写入剪贴板）
            Button($r('app.string.result_copy_share'))
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.TextInverse)
              .backgroundColor(Colors.HarmonyBlue)
              .borderRadius(Spacing.RadiusCapsule)
              .shadow({
                radius: 10,
                color: '#40007DFF',
                offsetX: 0,
                offsetY: 4
              })
              .margin({ bottom: Spacing.SpaceSM })
              .onClick((): void => {
                this.copyShareText();
              })

            Button($r('app.string.result_retake'))
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontTitle)
              .fontColor(Colors.HarmonyBlue)
              .backgroundColor(Colors.BgPage)
              .borderRadius(Spacing.RadiusCapsule)
              .border({ width: 1.5, color: Colors.HarmonyBlue })
              .margin({ bottom: Spacing.SpaceSM })
              .onClick((): void => {
                this.retake();
              })

            Button(this.getBackLabel())
              .width('100%')
              .height(Spacing.ButtonHeight)
              .fontSize(Typography.FontTitle)
              .fontColor(Colors.TextSecondary)
              .backgroundColor(Colors.BgCard)
              .borderRadius(Spacing.RadiusCapsule)
              .border({ width: 1, color: Colors.BorderDefault })
              .onClick((): void => {
                this.getUIContext().getRouter().back();
              })
          }
          .width('100%')
          .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })
          .padding({
            top: Spacing.SpaceXL,
            bottom: Spacing.SpaceLG,
            left: Spacing.SpaceML,
            right: Spacing.SpaceML
          })
          .backgroundColor(Colors.BgCard)
          .borderRadius(Spacing.RadiusXL)
          .shadow({
            radius: 16,
            color: '#0F182431',
            offsetX: 0,
            offsetY: 4
          })

          Text($r('app.string.result_sync_hint'))
            .fontSize(Typography.FontSmall)
            .fontColor(Colors.TextTertiary)
            .margin({ top: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }
}
