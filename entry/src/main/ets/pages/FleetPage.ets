/**
 * 我的舰队 — 舰队管理
 *
 * GET  /v1/game/fleet/mine   查询所在舰队（含成员）
 * POST /v1/game/fleet/create 建队（成为舰长，返回邀请码）
 * POST /v1/game/fleet/join   凭舰队 ID 或 8 位邀请码入队
 * POST /v1/game/fleet/leave  退出（舰长不可退出，需解散）
 */


import { pasteboard } from '@kit.BasicServicesKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import type { FleetInfo, FleetMember } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

@Entry
@Component
struct FleetPage {
  private gameApi: GameApi | null = null;

  // ── 我的舰队 ──
  @State fleet: FleetInfo | null = null;
  @State members: FleetMember[] = [];
  @State teamSize: number = 0;
  @State myUserId: string = '';
  @State loading: boolean = true;

  // ── 创建 / 加入 ──
  @State fleetName: string = '';
  @State joinCode: string = '';
  @State creating: boolean = false;
  @State joining: boolean = false;
  @State leaving: boolean = false;

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式
    }
    this.loadMyFleet();
    this.loadMyUserId();
  }

  /** 取当前用户 ID（判定舰长身份用） */
  private loadMyUserId(): void {
    if (this.gameApi === null) {
      return;
    }
    this.gameApi.getProfile().then((resp) => {
      if (resp.success && resp.data) {
        this.myUserId = resp.data.user_id;
      }
    }).catch(() => {
    });
  }

  private loadMyFleet(): void {
    if (this.gameApi === null) {
      this.loading = false;
      return;
    }
    this.loading = true;
    this.gameApi.getMyFleet().then((resp) => {
      if (resp.success && resp.data) {
        this.fleet = resp.data.fleet;
        this.teamSize = resp.data.team_size;
        const loaded: FleetMember[] = resp.data.members ?? [];
        this.members = loaded;
      }
      this.loading = false;
    }).catch(() => {
      this.loading = false;
    });
  }

  // ── 创建舰队 ──

  private createFleet(): void {
    if (this.gameApi === null) {
      return;
    }
    const name: string = this.fleetName.trim();
    if (name.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_name_required') });
      return;
    }
    if (name.length > 50) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_name_too_long') });
      return;
    }
    this.creating = true;
    this.gameApi.createFleet(name).then((resp) => {
      this.creating = false;
      if (!resp.success) {
        if (resp.error?.code === 'already_in_fleet') {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_already_in_fleet') });
          this.loadMyFleet();
        } else {
          this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.fleet_toast_create_failed')) });
        }
        return;
      }
      this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.fleet_toast_created'), name, resp.data?.invite_code ?? ''), duration: 3000 });
      this.fleetName = '';
      this.loadMyFleet();
    }).catch(() => {
      this.creating = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_network_error') });
    });
  }

  // ── 加入舰队 ──

  private joinFleet(): void {
    if (this.gameApi === null) {
      return;
    }
    const code: string = this.joinCode.trim();
    if (code.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_join_code_required') });
      return;
    }
    this.joining = true;
    this.gameApi.joinFleet(code).then((resp) => {
      this.joining = false;
      if (!resp.success) {
        if (resp.error?.code === 'not_found') {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_invite_not_found') });
        } else if (resp.error?.code === 'already_in_fleet') {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_already_in_fleet') });
          this.loadMyFleet();
        } else {
          this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.fleet_toast_join_failed')) });
        }
        return;
      }
      this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.fleet_toast_joined'), resp.data?.fleet_name ?? '') });
      this.joinCode = '';
      this.loadMyFleet();
    }).catch(() => {
      this.joining = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_network_error') });
    });
  }

  // ── 退出舰队 ──

  private async confirmLeave(): Promise<void> {
    if (this.gameApi === null || this.fleet === null || this.leaving) {
      return;
    }
    const dialog = await this.getUIContext().getPromptAction().showDialog({
      title: $r('app.string.fleet_leave_fleet'),
      message: Res.getf($r('app.string.fleet_dialog_leave_message'), this.fleet.name),
      buttons: [
        { text: $r('app.string.fleet_dialog_cancel'), color: '#6B7280' },
        { text: $r('app.string.fleet_dialog_leave'), color: '#EF4444' }
      ]
    });
    if (dialog.index !== 1) {
      return;
    }
    this.leaving = true;
    this.gameApi.leaveFleet().then((resp) => {
      this.leaving = false;
      if (!resp.success) {
        if (resp.error?.code === 'captain_cannot_leave') {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_captain_cannot_leave') });
        } else {
          this.getUIContext().getPromptAction().showToast({ message: resp.error?.message || Res.get($r('app.string.fleet_toast_leave_failed')) });
        }
        return;
      }
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_left') });
      this.loadMyFleet();
    }).catch(() => {
      this.leaving = false;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.fleet_toast_network_error') });
    });
  }

  // ── 复制邀请码 ──

  private copyInviteCode(): void {
    const fleet: FleetInfo | null = this.fleet;
    if (fleet === null) {
      return;
    }
    const inviteCode: string = fleet.invite_code;
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, inviteCode);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.fleet_toast_copied'), inviteCode) });
    }).catch((_error: BusinessError) => {
      this.getUIContext().getPromptAction().showToast({ message: Res.getf($r('app.string.fleet_toast_invite_code'), inviteCode) });
    });
  }

  private goBack(): void {
    this.getUIContext().getRouter().back();
  }

  build() {
    Column() {
      // 顶部导航
      Row() {
        Text($r('app.string.fleet_back'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .onClick(() => {
            this.goBack();
          })
        Blank()
        Text($r('app.string.fleet_title'))
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Blank()
        Text(' ')
          .fontSize(Typography.FontBody)
      }
      .width('100%')
      .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD, bottom: Spacing.SpaceSM })

      Scroll() {
        Column() {
          if (this.loading) {
            Column() {
              LoadingProgress()
                .size({ width: 36, height: 36 })
                .color(Colors.HarmonyBlue)
            }
            .width('100%')
            .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
            .alignItems(HorizontalAlign.Center)
          } else if (this.fleet !== null) {
            this.buildMyFleet()
          } else {
            this.buildNoFleet()
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Colors.BgPage)
  }

  // ── 已在舰队：舰队详情 ──

  @Builder
  buildMyFleet() {
    Column({ space: Spacing.SpaceMD }) {
      // 舰队卡
      Column() {
        Text('🚀')
          .fontSize(40)
        Text(this.fleet?.name ?? '')
          .fontSize(Typography.FontDisplay)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .margin({ top: Spacing.SpaceSM })
        Text(Res.getf($r('app.string.fleet_member_line'), `${this.teamSize}`, this.isCaptain() ? Res.get($r('app.string.fleet_role_captain')) : Res.get($r('app.string.fleet_role_member'))))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 4 })

        // 邀请码
        Row() {
          Column() {
            Text($r('app.string.fleet_invite_code_label'))
              .fontSize(Typography.FontSmall)
              .fontColor(Colors.TextTertiary)
            Text(this.fleet?.invite_code ?? '')
              .fontSize(Typography.FontTitle)
              .fontWeight(Typography.WeightBold)
              .fontColor(Colors.Purple)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button($r('app.string.fleet_btn_copy'))
            .height(36)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.Purple)
            .borderRadius(18)
            .onClick(() => {
              this.copyInviteCode();
            })
        }
        .width('100%')
        .padding(Spacing.SpaceMD)
        .backgroundColor(Colors.TagPurpleBg)
        .borderRadius(Spacing.RadiusLG)
        .margin({ top: Spacing.SpaceML })
      }
      .width('100%')
      .padding(Spacing.SpaceML)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)
      .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
      .alignItems(HorizontalAlign.Center)
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

      // 成员列表
      Column() {
        Text($r('app.string.fleet_members_title'))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .margin({ bottom: Spacing.SpaceSM })

        ForEach(this.members, (member: FleetMember) => {
          Row() {
            Text('👨‍🚀')
              .fontSize(24)
            Column() {
              Text(this.getMemberName(member))
                .fontSize(Typography.FontBody)
                .fontWeight(Typography.WeightBold)
                .fontColor(Colors.TextPrimary)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            .margin({ left: Spacing.SpaceMD })

            if (this.isCaptainOf(member)) {
              Text($r('app.string.fleet_role_captain'))
                .fontSize(Typography.FontSmall)
                .fontColor(Colors.Warning)
                .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                .backgroundColor(Colors.BgTertiary)
                .borderRadius(10)
            }
          }
          .width('100%')
          .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
          .border({ width: { bottom: 1 }, color: Colors.Divider })
        }, (member: FleetMember): string => member.id)
      }
      .width('100%')
      .padding(Spacing.SpaceML)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)
      .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
      .alignItems(HorizontalAlign.Start)
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD })

      // 退出
      Button(this.leaving ? $r('app.string.fleet_btn_leaving') : $r('app.string.fleet_leave_fleet'))
        .width('100%')
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontTitle)
        .fontColor(Colors.Danger)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusCapsule)
        .border({ width: 1.5, color: Colors.Danger })
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
        .onClick(() => {
          this.confirmLeave();
        })
    }
    .width('100%')
  }

  // ── 无舰队：创建 / 加入 ──

  @Builder
  buildNoFleet() {
    Column({ space: Spacing.SpaceMD }) {
      // 创建
      Column() {
        Text('🛠️')
          .fontSize(36)
        Text($r('app.string.fleet_create_title'))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .margin({ top: Spacing.SpaceSM })
        Text($r('app.string.fleet_create_hint'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 4 })

        TextInput({ placeholder: $r('app.string.fleet_create_placeholder'), text: this.fleetName })
          .width('100%')
          .height(44)
          .fontSize(Typography.FontBody)
          .backgroundColor(Colors.BgSurface)
          .borderRadius(Spacing.RadiusLG)
          .margin({ top: Spacing.SpaceML })
          .onChange((value: string) => {
            this.fleetName = value;
          })

        Button(this.creating ? $r('app.string.fleet_btn_creating') : $r('app.string.fleet_btn_create'))
          .width('100%')
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.HarmonyBlue)
          .borderRadius(Spacing.RadiusCapsule)
          .margin({ top: Spacing.SpaceMD })
          .enabled(!this.creating)
          .onClick(() => {
            this.createFleet();
          })
      }
      .width('100%')
      .padding(Spacing.SpaceML)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)
      .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
      .alignItems(HorizontalAlign.Center)
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

      // 加入
      Column() {
        Text('🤝')
          .fontSize(36)
        Text($r('app.string.fleet_join_title'))
          .fontSize(Typography.FontSubtitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
          .margin({ top: Spacing.SpaceSM })
        Text($r('app.string.fleet_join_hint'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 4 })

        TextInput({ placeholder: $r('app.string.fleet_join_placeholder'), text: this.joinCode })
          .width('100%')
          .height(44)
          .fontSize(Typography.FontBody)
          .backgroundColor(Colors.BgSurface)
          .borderRadius(Spacing.RadiusLG)
          .margin({ top: Spacing.SpaceML })
          .onChange((value: string) => {
            this.joinCode = value;
          })

        Button(this.joining ? $r('app.string.fleet_btn_joining') : $r('app.string.fleet_btn_join'))
          .width('100%')
          .height(Spacing.ButtonHeight)
          .fontSize(Typography.FontTitle)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextInverse)
          .backgroundColor(Colors.Purple)
          .borderRadius(Spacing.RadiusCapsule)
          .margin({ top: Spacing.SpaceMD })
          .enabled(!this.joining)
          .onClick(() => {
            this.joinFleet();
          })
      }
      .width('100%')
      .padding(Spacing.SpaceML)
      .backgroundColor(Colors.BgCard)
      .borderRadius(Spacing.RadiusXL)
      .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
      .alignItems(HorizontalAlign.Center)
      .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
    }
    .width('100%')
  }

  /** 是否舰长 */
  private isCaptain(): boolean {
    return this.fleet !== null && this.fleet.captain_id === this.myUserId;
  }

  private isCaptainOf(member: FleetMember): boolean {
    return this.fleet !== null && member.user_id === this.fleet.captain_id;
  }

  private getMemberName(member: FleetMember): string {
    const name: string = member.name ?? '';
    if (name.length > 0) {
      return name;
    }
    return Res.getf($r('app.string.fleet_member_fallback_name'), member.user_id.substring(0, 4));
  }
}
