/**
 * 候选人列表 — 匹配某个职位的候选人
 *
 * 对接后端端点:
 *   GET /v1/job-posts/:id/matches → { job_post, matches, total }
 *
 * 按 HARMONY_FRONTEND_ALIGNMENT.md §3.7 规范实现
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { AntiPeepGuard, canUseAntiPeep } from '../security/AntiPeepGuard';
import { Res } from '../common/Res';

// ──── 类型定义 ────

interface CandidateItem {
  id: string;
  user_id: string;
  name: string;
  email?: string;
  profile_data?: ProfileData;
  status: string;
  created_at: string;
}

interface ProfileData {
  personality_type?: string;
  xp?: number;
  level?: number;
  personality_detail?: object;
}

interface MatchItem {
  candidate: CandidateItem;
  match_score: number;
}

interface JobPostInfo {
  id: string;
  title: string;
  description?: string;
  requirements?: string[];
  location?: string;
  salary?: string;
  status: string;
  created_at: string;
}

interface MatchesResponse {
  job_post: JobPostInfo;
  matches: MatchItem[];
  total: number;
}

@Entry
@Component
struct CandidateListPage {
  @State jobPost: JobPostInfo | null = null;
  @State matches: MatchItem[] = [];
  @State isLoading: boolean = true;
  @State errorMsg: string = '';
  @State antiPeepSupported: boolean = false;
  @State antiPeepProtected: boolean = false;
  private networkAdapter: INetworkAdapter | null = null;
  private jobId: string = '';
  private antiPeepGuard: AntiPeepGuard = new AntiPeepGuard();

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params) {
      this.jobId = (params['job_id'] as string) || '';
    }
    this.attachAntiPeepGuard();
    this.init();
  }

  aboutToDisappear(): void {
    this.antiPeepGuard.detach();
  }

  // 候选人信息属敏感数据：挂载系统防窥守卫
  attachAntiPeepGuard(): void {
    this.antiPeepSupported = canUseAntiPeep();
    if (this.antiPeepSupported) {
      const guardCtx = this.getUIContext().getHostContext();
      if (guardCtx === undefined) {
        return;
      }
      this.antiPeepGuard.attach(guardCtx, (active: boolean): void => {
        this.antiPeepProtected = active;
      });
    }
  }

  async init(): Promise<void> {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;

    if (!this.jobId) {
      this.errorMsg = Res.get($r('app.string.cand_missing_id'));
      this.isLoading = false;
      return;
    }

    await this.loadMatches();
  }

  async loadMatches(): Promise<void> {
    if (!this.networkAdapter) {
      this.isLoading = false;
      return;
    }

    try {
      const resp: ApiResponse<MatchesResponse> =
        await this.networkAdapter.get<MatchesResponse>(`/v1/job-posts/${this.jobId}/matches`);

      if (resp.success && resp.data) {
        this.jobPost = resp.data.job_post;
        this.matches = resp.data.matches || [];
      } else {
        this.errorMsg = resp.error?.message || Res.get($r('app.string.cand_load_failed'));
      }
    } catch (_) {
      this.errorMsg = Res.get($r('app.string.cand_network_error'));
    } finally {
      this.isLoading = false;
    }
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  @Builder
  buildPrivacyBanner() {
    if (this.antiPeepSupported) {
      Row() {
        Text(this.antiPeepProtected ? $r('app.string.cand_peep_on') : $r('app.string.cand_peep_standby'))
          .fontSize(11)
          .fontColor(this.antiPeepProtected ? '#22C55E' : '#9CA3AF')
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#FFFFFF')
    }
  }

  // ── 格式化 ──

  formatScore(score: number): string {
    return Math.round(score * 100) + '%';
  }

  getScoreColor(score: number): string {
    if (score >= 0.8) { return '#10B981'; }
    if (score >= 0.6) { return '#F59E0B'; }
    return '#EF4444';
  }

  getPersonalityType(data?: ProfileData): string {
    return data?.personality_type || Res.get($r('app.string.cand_not_tested'));
  }

  // ── 构建 ──

  build() {
    Column() {
      this.buildHeader();

      this.buildPrivacyBanner();

      if (this.isLoading) {
        Column() {
          LoadingProgress().width(36).height(36).color($r('app.color.harmony_blue'))
          Text($r('app.string.cand_loading')).fontSize(14).fontColor('#9CA3AF').margin({ top: 12 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.errorMsg) {
        Column() {
          Text('😵').fontSize(48)
          Text(this.errorMsg).fontSize(15).fontColor('#6B7280').margin({ top: 12 })
          Button($r('app.string.cand_retry')).margin({ top: 16 }).onClick(() => {
            this.isLoading = true;
            this.errorMsg = '';
            this.init();
          })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.matches.length === 0) {
        Column() {
          Text('📋').fontSize(48)
          Text($r('app.string.cand_empty_title')).fontSize(16).fontColor('#374151').margin({ top: 8 })
          Text($r('app.string.cand_empty_hint')).fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        this.buildMatchList()
      }
    }
    .width('100%').height('100%').backgroundColor('#F3F4F6')
  }

  @Builder
  buildHeader() {
    Column() {
      Row() {
        Text($r('app.string.cand_back'))
          .fontSize(15).fontColor($r('app.color.harmony_blue'))
          .onClick(() => { this.goBack(); })
        Blank()
        Text($r('app.string.cand_title'))
          .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1F2937')
        Blank()
        Row().width(56)
      }
      .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })

      if (this.jobPost) {
        Row() {
          Text('📌 ' + this.jobPost.title)
            .fontSize(14).fontColor('#4B5563').fontWeight(FontWeight.Medium)
          Blank()
          Text(Res.getf($r('app.string.cand_match_count'), String(this.matches.length)))
            .fontSize(13).fontColor('#9CA3AF')
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 10 })
      }
    }
    .width('100%').backgroundColor('#FFFFFF')
  }

  @Builder
  buildMatchList() {
    List() {
      ForEach(this.matches, (item: MatchItem, index: number) => {
        ListItem() {
          this.buildMatchCard(item)
        }
        .margin({ bottom: 12 })
      })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 12 })
    .scrollBar(BarState.Off)
  }

  @Builder
  buildMatchCard(item: MatchItem) {
    Column() {
      Row() {
        // 头像占位
        Row() {
          Text((item.candidate.name || '?').charAt(0))
            .fontSize(20).fontColor('#FFFFFF')
        }
        .width(44).height(44)
        .borderRadius(22)
        .backgroundColor($r('app.color.harmony_blue'))
        .justifyContent(FlexAlign.Center)

        // 基本信息
        Column() {
          Text(item.candidate.name || Res.get($r('app.string.cand_fallback_name')))
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1F2937')

          Row() {
            Text(this.getPersonalityType(item.candidate.profile_data))
              .fontSize(12)
              .fontColor('#7C3AED')
              .backgroundColor('#EDE9FE')
              .borderRadius(4)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })

            if (item.candidate.profile_data?.level) {
              Text('Lv.' + item.candidate.profile_data.level)
                .fontSize(12)
                .fontColor('#9CA3AF')
                .margin({ left: 8 })
            }
          }
          .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 12 })

        // 匹配分数
        Column() {
          Text(this.formatScore(item.match_score))
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.getScoreColor(item.match_score))

          Text($r('app.string.cand_match_score'))
            .fontSize(11)
            .fontColor('#9CA3AF')
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
  }
}
