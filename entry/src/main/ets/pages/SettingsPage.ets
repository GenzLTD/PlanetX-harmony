/**
 * SettingsPage — 设置页（首版：本地网关地址运行时配置）
 *
 * - 展示当前生效 API 源与编译期联调开关状态；
 * - USE_LOCAL_GATEWAY=true 时可修改本地网关地址（存 Preferences，
 *   重启应用后生效），替换旧的硬编码 IP 方案；
 * - false 时地址只读展示，发布形态的开关语义另行决策。
 */



import { common } from '@kit.AbilityKit';
import { GatewayConfig } from '../platform-adapter/GatewayConfig';
import { USE_LOCAL_GATEWAY, LOCAL_GATEWAY_ORIGIN } from '../shared-core/api/gatewayProfile';
import { CLOUD_BASE } from '../shared-core/api/config';
import { Res } from '../common/Res';

@Entry
@Component
struct SettingsPage {
  @State gatewayInput: string = LOCAL_GATEWAY_ORIGIN;
  @State effectiveBase: string = '';
  @State hasOverride: boolean = false;
  @State switchNote: Resource = $r('app.string.settings_gateway_switch_off');
  private context: common.Context | null = null;

  aboutToAppear(): void {
    this.context = this.getUIContext().getHostContext() ?? null;
    this.switchNote = USE_LOCAL_GATEWAY
      ? $r('app.string.settings_gateway_switch_on')
      : $r('app.string.settings_gateway_switch_off');
    this.refresh();
  }

  async refresh(): Promise<void> {
    if (!this.context) {
      return;
    }
    const base: string = await GatewayConfig.resolveBaseUrl(this.context);
    this.effectiveBase = base;
    const override: string | null = await GatewayConfig.getLocalGatewayOrigin(this.context);
    this.hasOverride = override !== null;
    this.gatewayInput = override !== null ? override : LOCAL_GATEWAY_ORIGIN;
  }

  isValidOrigin(origin: string): boolean {
    return origin.startsWith('http://') || origin.startsWith('https://');
  }

  async handleSave(): Promise<void> {
    if (!this.context) {
      return;
    }
    const origin: string = this.gatewayInput.trim();
    if (!this.isValidOrigin(origin)) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_gateway_invalid_toast'), duration: 2000 });
      return;
    }
    await GatewayConfig.setLocalGatewayOrigin(this.context, origin);
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_gateway_saved_toast'), duration: 2500 });
    await this.refresh();
  }

  async handleReset(): Promise<void> {
    if (!this.context) {
      return;
    }
    await GatewayConfig.clearLocalGatewayOrigin(this.context);
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_gateway_cleared_toast'), duration: 2500 });
    await this.refresh();
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Text($r('app.string.settings_back'))
          .fontSize(15)
          .fontColor($r('app.color.harmony_blue'))
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
        Blank()
        Text($r('app.string.settings_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1F2937')
        Blank()
        Row().width(44)
      }
      .width('100%')
      .height(48)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')

      Scroll() {
        Column() {
          // 当前 API 源
          Column() {
            Text($r('app.string.settings_api_source_label'))
              .fontSize(13)
              .fontColor('#9CA3AF')
              .width('100%')
            Text(this.effectiveBase)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1F2937')
              .width('100%')
              .margin({ top: 6 })
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(14)
          .margin({ left: 20, right: 20, top: 16 })

          // 开关状态说明
          Column() {
            Text(this.switchNote)
              .fontSize(13)
              .fontColor('#6B7280')
              .width('100%')
              .lineHeight(20)
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(14)
          .margin({ left: 20, right: 20, top: 12 })

          // 本地网关地址编辑
          Column() {
            Text($r('app.string.settings_gateway_section_title'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1F2937')
              .width('100%')

            TextInput({ text: this.gatewayInput, placeholder: $r('app.string.settings_gateway_input_hint') })
              .fontSize(14)
              .height(46)
              .width('100%')
              .margin({ top: 12 })
              .onChange((value: string) => {
                this.gatewayInput = value;
              })

            Text($r('app.string.settings_gateway_restart_note'))
              .fontSize(12)
              .fontColor('#9CA3AF')
              .width('100%')
              .margin({ top: 8 })

            Row({ space: 12 }) {
              Button($r('app.string.settings_gateway_save'))
                .fontSize(14)
                .fontColor('#FFFFFF')
                .backgroundColor($r('app.color.harmony_blue'))
                .borderRadius(10)
                .height(42)
                .layoutWeight(1)
                .onClick(() => {
                  this.handleSave();
                })

              Button($r('app.string.settings_gateway_reset'))
                .fontSize(14)
                .fontColor('#4B5563')
                .backgroundColor('#F3F4F6')
                .borderRadius(10)
                .height(42)
                .layoutWeight(1)
                .onClick(() => {
                  this.handleReset();
                })
            }
            .width('100%')
            .margin({ top: 16 })

            if (this.hasOverride) {
              Text($r('app.string.settings_gateway_override_active'))
                .fontSize(12)
                .fontColor('#D97706')
                .width('100%')
                .margin({ top: 10 })
            }
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(14)
          .margin({ left: 20, right: 20, top: 12 })
          .alignItems(HorizontalAlign.Start)
        }
        .padding({ bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }
}
