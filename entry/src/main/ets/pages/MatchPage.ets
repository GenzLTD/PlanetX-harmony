/**
 * 星域匹配 — 舰队内 1:1 人格匹配 + 双向共识
 *
 * 前置：已登录（JWT）、已有人格（profile-sync）、已在舰队（或已解锁广域扫描）。
 * POST /v1/game/match              匹配（人格互补优先，落库待确认共识）
 * POST /v1/game/match/acknowledge  双向共识确认 { consensus_id, action }
 * GET  /v1/game/match/consensus    待处理 / 已验证共识列表
 * POST /v1/game/mission-complete   共识 verified 后完成 match 任务领 XP
 */
import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GameApi } from '../shared-core/api/gameApi';
import type { GameProfile, FleetMatchResponse, MatchConsensusItem } from '../shared-core/types/game';
import { Colors, Spacing, Typography } from '../theme';

@Entry
@Component
struct MatchPage {
  private gameApi: GameApi | null = null;

  // ── 前置档案 ──
  @State profile: GameProfile | null = null;
  @State guardLoading: boolean = true;

  // ── 匹配 ──
  @State matchResult: FleetMatchResponse | null = null;
  @State matching: boolean = false;
  @State missionCompleting: boolean = false;
  @State missionDone: boolean = false;

  // ── 共识 ──
  @State pendingList: MatchConsensusItem[] = [];
  @State verifiedList: MatchConsensusItem[] = [];
  @State consensusLoading: boolean = true;
  @State acknowledgingId: string = '';

  aboutToAppear(): void {
    try {
      const adapters = PlatformAdapterFactory.getAdapters();
      this.gameApi = new GameApi(adapters.network);
    } catch (_) {
      // 离线模式
    }
    this.loadConsensus();
  }

  /** 从测评返回时 aboutToAppear 不会重跑，前置卡要在这里刷新 */
  onPageShow(): void {
    this.loadGuard();
  }

  /** 加载前置档案：人格 / 舰队 / 是否已完成 match 任务 */
  private loadGuard(): void {
    if (this.gameApi === null) {
      this.guardLoading = false;
      return;
    }
    this.guardLoading = true;
    this.gameApi.getProfile().then((resp) => {
      if (resp.success && resp.data) {
        this.profile = resp.data;
        this.missionDone = resp.data.missions_completed.indexOf('match') >= 0;
      }
      this.guardLoading = false;
    }).catch(() => {
      this.guardLoading = false;
    });
  }

  /** 加载共识列表 */
  private loadConsensus(): void {
    if (this.gameApi === null) {
      this.consensusLoading = false;
      return;
    }
    this.consensusLoading = true;
    this.gameApi.listMatchConsensus().then((resp) => {
      if (resp.success && resp.data) {
        this.pendingList = resp.data.pending;
        this.verifiedList = resp.data.verified;
      }
      this.consensusLoading = false;
    }).catch(() => {
      this.consensusLoading = false;
    });
  }

  // ── 匹配 ──

  private startMatch(): void {
    if (this.gameApi === null || this.matching) {
      return;
    }
    this.matching = true;
    this.gameApi.match().then((resp) => {
      this.matching = false;
      if (!resp.success || !resp.data) {
        this.handleMatchError(resp.error?.code ?? '', resp.error?.message ?? '匹配失败，请重试');
        return;
      }
      this.matchResult = resp.data;
      // 匹配会落库新的待确认共识，刷新共识列表
      this.loadConsensus();
    }).catch(() => {
      this.matching = false;
      promptAction.showToast({ message: '网络错误，请重试' });
    });
  }

  private handleMatchError(code: string, fallbackMsg: string): void {
    if (code === 'personality_required') {
      promptAction.showToast({ message: '请先完成星际人格测评' });
      router.pushUrl({ url: 'pages/PersonalityQuizPage', params: { 'source': 'match' } });
      return;
    }
    if (code === 'fleet_required') {
      promptAction.showToast({ message: '请先加入或创建舰队' });
      router.pushUrl({ url: 'pages/FleetPage' });
      return;
    }
    if (code === 'fleet_too_small') {
      promptAction.showToast({ message: '舰队内暂无其他成员，先邀请伙伴入队吧' });
      return;
    }
    promptAction.showToast({ message: fallbackMsg });
  }

  // ── 共识确认 ──

  private acknowledge(consensusId: string, action: string): void {
    if (this.gameApi === null || this.acknowledgingId.length > 0) {
      return;
    }
    this.acknowledgingId = consensusId;
    this.gameApi.matchAcknowledge(consensusId, action).then((resp) => {
      this.acknowledgingId = '';
      if (!resp.success || !resp.data) {
        promptAction.showToast({ message: resp.error?.message || '操作失败' });
        return;
      }
      if (action === 'reject') {
        promptAction.showToast({ message: '已拒绝该共识' });
      } else if (resp.data.status === 'verified') {
        promptAction.showToast({ message: '🎉 双向共识达成！可完成匹配任务领 XP' });
      } else {
        promptAction.showToast({ message: '已确认，等待对方回应' });
      }
      this.loadConsensus();
    }).catch(() => {
      this.acknowledgingId = '';
      promptAction.showToast({ message: '网络错误，请重试' });
    });
  }

  // ── 完成匹配任务 ──

  private completeMatchMission(): void {
    if (this.gameApi === null || this.missionCompleting) {
      return;
    }
    this.missionCompleting = true;
    // 后端种子期约定：match 任务固定奖励 50 XP（game_routes._MATCH_MISSION_XP）
    this.gameApi.completeMission('match', 50).then((resp) => {
      this.missionCompleting = false;
      if (!resp.success || !resp.data) {
        const code: string = resp.error?.code ?? '';
        if (code === 'already_completed') {
          this.missionDone = true;
          promptAction.showToast({ message: '任务已完成过啦' });
        } else if (code === 'consensus_required') {
          promptAction.showToast({ message: '需先达成双向共识' });
        } else {
          promptAction.showToast({ message: resp.error?.message || '任务提交失败' });
        }
        return;
      }
      this.missionDone = true;
      promptAction.showToast({ message: `🎉 匹配任务完成 +${resp.data.xp_earned} XP`, duration: 2500 });
      this.loadGuard();
    }).catch(() => {
      this.missionCompleting = false;
      promptAction.showToast({ message: '网络错误，请重试' });
    });
  }

  private goBack(): void {
    router.back();
  }

  /** 共识状态 → 中文提示 */
  private getConsensusLabel(status: string): string {
    if (status === 'consensus_verified') {
      return '双向共识已确认 ✅';
    }
    if (status === 'consensus_passed') {
      return '契合度达标，等待对方确认';
    }
    if (status === 'consensus_weak') {
      return '契合度偏弱，建议邀请更多舰员';
    }
    if (status === 'consensus_failed') {
      return '契合度未达共识阈值';
    }
    return status;
  }

  build() {
    Column() {
      // 顶部导航
      Row() {
        Text('← 返回')
          .fontSize(Typography.FontBody)
          .fontColor(Colors.TextSecondary)
          .onClick(() => {
            this.goBack();
          })
        Blank()
        Text('星域匹配')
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
          if (this.guardLoading) {
            Column() {
              LoadingProgress()
                .size({ width: 36, height: 36 })
                .color(Colors.HarmonyBlue)
            }
            .width('100%')
            .padding({ top: Spacing.SpaceXL, bottom: Spacing.SpaceXL })
            .alignItems(HorizontalAlign.Center)
          } else {
            this.buildGuardOrMatch()
            this.buildConsensusSection()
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

  // ── 前置检查 + 匹配主区 ──

  @Builder
  buildGuardOrMatch() {
    Column() {
      // 前置：人格
      if (this.profile !== null && this.profile.personality_type.length === 0) {
        this.buildGuardCard('🪐', '先完成星际人格测评', '匹配以人格互补为规则，先觉醒你的星球身份', '去测评', () => {
          router.pushUrl({ url: 'pages/PersonalityQuizPage', params: { 'source': 'match' } });
        })
      } else if (this.profile !== null && this.profile.fleet === null) {
        // 前置：舰队
        this.buildGuardCard('🚀', '先加入或创建舰队', '匹配在你的舰队成员中进行，先找到你的星际伙伴', '去舰队', () => {
          router.pushUrl({ url: 'pages/FleetPage' });
        })
      } else {
        // 就绪：匹配卡
        Column() {
          Text('💫')
            .fontSize(44)
          Text('人格互补 · 1:1 匹配')
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })
          if (this.profile !== null) {
            Text(`我的人格：${this.profile.personality_type} · 舰队 ${this.teamSizeLabel()}`)
              .fontSize(Typography.FontCaption)
              .fontColor(Colors.TextTertiary)
              .margin({ top: 4 })
          }

          Button(this.matching ? '扫描中…' : (this.matchResult === null ? '开始匹配' : '重新匹配'))
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.HarmonyBlue)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
            .enabled(!this.matching)
            .opacity(this.matching ? 0.6 : 1)
            .onClick(() => {
              this.startMatch();
            })
        }
        .width('100%')
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
        .alignItems(HorizontalAlign.Center)
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })

        // 匹配结果
        if (this.matchResult !== null && this.matchResult.matched) {
          this.buildMatchResult()
        }
      }
    }
    .width('100%')
  }

  private teamSizeLabel(): string {
    if (this.profile === null) {
      return '—';
    }
    return `${this.profile.team_size} 人`;
  }

  @Builder
  buildGuardCard(emoji: string, title: string, subtitle: string, buttonLabel: string, onJump: () => void) {
    Column() {
      Text(emoji)
        .fontSize(44)
      Text(title)
        .fontSize(Typography.FontSubtitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextPrimary)
        .margin({ top: Spacing.SpaceSM })
      Text(subtitle)
        .fontSize(Typography.FontCaption)
        .fontColor(Colors.TextTertiary)
        .margin({ top: 4 })
        .textAlign(TextAlign.Center)

      Button(buttonLabel)
        .width('100%')
        .height(Spacing.ButtonHeight)
        .fontSize(Typography.FontTitle)
        .fontWeight(Typography.WeightBold)
        .fontColor(Colors.TextInverse)
        .backgroundColor(Colors.HarmonyBlue)
        .borderRadius(Spacing.RadiusCapsule)
        .margin({ top: Spacing.SpaceML })
        .onClick(() => {
          onJump();
        })
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
    .alignItems(HorizontalAlign.Center)
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
  }

  // ── 匹配结果卡 ──

  @Builder
  buildMatchResult() {
    Column() {
      if (this.matchResult !== null) {
        Text('为你找到最佳星际搭档')
          .fontSize(Typography.FontCaption)
          .fontColor(Colors.TextTertiary)
          .margin({ bottom: Spacing.SpaceMD })

        // 对方卡
        Column() {
          Text(this.matchResult.match.personality_emoji)
            .fontSize(48)
          Text(this.matchResult.match.name)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ top: Spacing.SpaceSM })
          Text(this.matchResult.match.personality_type)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.Purple)
            .margin({ top: 2 })

          // 契合度
          Text(`契合度 ${this.matchResult.match.match_score} 分`)
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.HarmonyBlue)
            .margin({ top: Spacing.SpaceML })
          Text(this.matchResult.match.reason)
            .fontSize(Typography.FontBody)
            .fontColor(Colors.TextSecondary)
            .textAlign(TextAlign.Center)
            .margin({ top: Spacing.SpaceSM })

          // 共识状态
          Text(this.getConsensusLabel(this.matchResult.consensus_status))
            .fontSize(Typography.FontBody)
            .fontColor(this.matchResult.consensus_status === 'consensus_verified' ? Colors.Success : Colors.Warning)
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .backgroundColor(Colors.BgSurface)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.HarmonyBlueSoft)
        .borderRadius(Spacing.RadiusXL)

        // spread hint
        if (this.matchResult.spread_hint !== null && this.matchResult.spread_hint.message !== null) {
          Text(this.matchResult.spread_hint.message)
            .fontSize(Typography.FontCaption)
            .fontColor(Colors.TextTertiary)
            .textAlign(TextAlign.Center)
            .margin({ top: Spacing.SpaceMD })
        }

        // 完成任务
        if (this.matchResult.can_complete_mission && !this.missionDone) {
          Button(this.missionCompleting ? '提交中…' : '完成匹配任务 +50 XP')
            .width('100%')
            .height(Spacing.ButtonHeight)
            .fontSize(Typography.FontTitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextInverse)
            .backgroundColor(Colors.Success)
            .borderRadius(Spacing.RadiusCapsule)
            .margin({ top: Spacing.SpaceML })
            .enabled(!this.missionCompleting)
            .onClick(() => {
              this.completeMatchMission();
            })
        } else if (this.missionDone) {
          Text('✅ 匹配任务已完成')
            .fontSize(Typography.FontBody)
            .fontColor(Colors.Success)
            .margin({ top: Spacing.SpaceML })
            .padding({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: 6, bottom: 6 })
            .backgroundColor(Colors.BgSurface)
            .borderRadius(Spacing.RadiusCapsule)
        }
      }
    }
    .width('100%')
    .padding(Spacing.SpaceML)
    .backgroundColor(Colors.BgCard)
    .borderRadius(Spacing.RadiusXL)
    .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
    .alignItems(HorizontalAlign.Center)
    .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD })
  }

  // ── 共识区：待确认 + 已验证 ──

  @Builder
  buildConsensusSection() {
    Column() {
      if (this.consensusLoading) {
        Column() {
          LoadingProgress()
            .size({ width: 24, height: 24 })
            .color(Colors.HarmonyBlue)
        }
        .width('100%')
        .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
        .alignItems(HorizontalAlign.Center)
      } else if (this.pendingList.length > 0 || this.verifiedList.length > 0) {
        Column() {
          Text('匹配共识')
            .fontSize(Typography.FontSubtitle)
            .fontWeight(Typography.WeightBold)
            .fontColor(Colors.TextPrimary)
            .margin({ bottom: Spacing.SpaceSM })

          ForEach(this.pendingList, (item: MatchConsensusItem) => {
            Column() {
              Row() {
                Column() {
                  Text(`${item.is_incoming ? '收到' : '发起'}匹配 · ${item.candidate_name}`)
                    .fontSize(Typography.FontBody)
                    .fontWeight(Typography.WeightBold)
                    .fontColor(Colors.TextPrimary)
                  Text(`契合度 ${item.match_score} 分 · 待确认`)
                    .fontSize(Typography.FontSmall)
                    .fontColor(Colors.Warning)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')

              Row({ space: Spacing.SpaceMD }) {
                Button('拒绝')
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.Danger)
                  .backgroundColor(Colors.BgCard)
                  .borderRadius(19)
                  .border({ width: 1, color: Colors.Danger })
                  .enabled(this.acknowledgingId.length === 0)
                  .onClick(() => {
                    this.acknowledge(item.id, 'reject');
                  })
                Button('接受')
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(Typography.FontBody)
                  .fontColor(Colors.TextInverse)
                  .backgroundColor(Colors.HarmonyBlue)
                  .borderRadius(19)
                  .enabled(this.acknowledgingId.length === 0)
                  .onClick(() => {
                    this.acknowledge(item.id, 'accept');
                  })
              }
              .width('100%')
              .margin({ top: Spacing.SpaceMD })
            }
            .width('100%')
            .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
            .border({ width: { bottom: 1 }, color: Colors.Divider })
          }, (item: MatchConsensusItem): string => item.id)

          ForEach(this.verifiedList, (item: MatchConsensusItem) => {
            Row() {
              Column() {
                Text(`已确认 · ${item.candidate_name}`)
                  .fontSize(Typography.FontBody)
                  .fontWeight(Typography.WeightBold)
                  .fontColor(Colors.TextPrimary)
                Text(`契合度 ${item.match_score} 分`)
                  .fontSize(Typography.FontSmall)
                  .fontColor(Colors.TextSecondary)
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('✅')
                .fontSize(18)
            }
            .width('100%')
            .padding({ top: Spacing.SpaceMD, bottom: Spacing.SpaceMD })
            .border({ width: { bottom: 1 }, color: Colors.Divider })
          }, (item: MatchConsensusItem): string => item.id)
        }
        .width('100%')
        .padding(Spacing.SpaceML)
        .backgroundColor(Colors.BgCard)
        .borderRadius(Spacing.RadiusXL)
        .shadow({ radius: 16, color: '#0F182431', offsetX: 0, offsetY: 4 })
        .alignItems(HorizontalAlign.Start)
        .margin({ left: Spacing.SpaceMD, right: Spacing.SpaceMD, top: Spacing.SpaceMD, bottom: Spacing.SpaceXL })
      }
    }
    .width('100%')
  }
}
