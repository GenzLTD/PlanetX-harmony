/**
 * 六域之门 — Navigator 六域入口（PLANETX_SIX_DOMAIN_TERMINAL_ROLLOUT 切片 0）
 * 六扇门：职业/身份/诗/信任/自我/迷雾。锁定态显示迷雾遮罩而非隐藏。
 * 域名与 icon/color 与后端 DOMAIN_CONTENT 逐字对齐。
 */

import { Colors, Spacing, Typography } from '../theme';
import { Res } from '../common/Res';

interface DomainGateItem {
  name: string;
  icon: string;
  color: string;
  emotionArc: string;
  unlocked: boolean;
}

/** 已解锁域名单（逐切片放开：切片 0 职业域、切片 1 诗域、切片 2 身份域、切片 3 自我域、切片 4 信任域、切片 5 迷雾域——六域全开） */
const UNLOCKED_DOMAINS: string[] = ['职业域', '诗域', '身份域', '信任域', '自我域', '迷雾域'];

function buildGates(): DomainGateItem[] {
  const raw: string[][] = [
    ['职业域', '💼', '#4ecdc4', '焦虑→希望'],
    ['身份域', '🪪', '#ff6b6b', '回顾→重构'],
    ['诗域', '📜', '#f9ca24', '孤独→共鸣'],
    ['信任域', '⚖️', '#a29bfe', '怀疑→确认'],
    ['自我域', '🪞', '#fd79a8', '困惑→认知'],
    ['迷雾域', '🌫️', '#636e72', '迷失→探索']
  ];
  const gates: DomainGateItem[] = [];
  for (const item of raw) {
    gates.push({
      name: item[0],
      icon: item[1],
      color: item[2],
      emotionArc: item[3],
      unlocked: UNLOCKED_DOMAINS.indexOf(item[0]) >= 0
    });
  }
  return gates;
}

@Entry
@Component
struct DomainGatePage {
  @State gates: DomainGateItem[] = buildGates();

  build() {
    Column() {
      this.buildHeader()
      Scroll() {
        Column() {
          this.buildGateGrid()
          this.buildQuizEntry()
        }
        .width('100%')
        .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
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

  @Builder
  buildHeader() {
    Row() {
      Text('‹')
        .fontSize(26)
        .fontColor(Colors.TextPrimary)
        .onClick(() => this.getUIContext().getRouter().back())
      Column() {
        Text($r('app.string.gate_title'))
          .fontSize(Typography.FontHeading)
          .fontWeight(Typography.WeightBold)
          .fontColor(Colors.TextPrimary)
        Text($r('app.string.gate_subtitle'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMS })
    }
    .width('100%')
    .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceLG, bottom: Spacing.SpaceMD })
  }

  @Builder
  buildGateGrid() {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
      ForEach(this.gates, (gate: DomainGateItem) => {
        Column() {
          Text(gate.icon)
            .fontSize(40)
            .opacity(gate.unlocked ? 1 : 0.35)
          Text(gate.name)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(gate.unlocked ? Colors.TextPrimary : Colors.TextTertiary)
            .margin({ top: Spacing.SpaceMS })
          Text(gate.emotionArc)
            .fontSize(Typography.FontCaption)
            .fontColor(gate.unlocked ? Colors.TextSecondary : Colors.TextTertiary)
            .margin({ top: 2 })
          Text(gate.unlocked ? '✦' : $r('app.string.gate_locked'))
            .fontSize(Typography.FontSmall)
            .fontColor(gate.color)
            .margin({ top: Spacing.SpaceMS })
        }
        .width('48%')
        .padding({ top: Spacing.SpaceLG, bottom: Spacing.SpaceLG })
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusLG)
        .border({ width: gate.unlocked ? 1.5 : 1, color: gate.unlocked ? gate.color : Colors.BorderLight })
        .shadow({
          radius: 12,
          color: '#0F182431',
          offsetX: 0,
          offsetY: 3
        })
        .margin({ top: Spacing.SpaceMS })
        .onClick(() => this.openGate(gate))
      })
    }
    .width('100%')
  }

  @Builder
  buildQuizEntry() {
    Row() {
      Text('🧠')
        .fontSize(24)
      Column() {
        Text($r('app.string.game_entry_quiz_title'))
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
        Text($r('app.string.game_entry_quiz_sub'))
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: Spacing.SpaceMD })

      Text('›')
        .fontSize(18)
        .fontColor(Colors.TextTertiary)
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusLG)
    .margin({ top: Spacing.SpaceLG })
    .onClick(() => {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/QuizGamePage' });
    })
  }

  private openGate(gate: DomainGateItem): void {
    if (!gate.unlocked) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.gate_locked')), duration: 1500 });
      return;
    }
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/NarrativeDomainPage',
      params: { 'domain': gate.name, 'color': gate.color, 'icon': gate.icon }
    });
  }
}
