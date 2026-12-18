/**
 * 智能撮合页（fair_match.v1）— 一份简历匹配全部在招岗位
 *
 * 对接后端端点（contracts/jobs/fair_match.v1.json）:
 *   POST /v1/jobs/match  → { resume_id, top_n, city?, attendance? }
 *   无 job_id/job_description 即撮合模式：L0 硬过滤 → L1 预排 → L2 LLM top-K → L3 现场重排
 *   响应 { report_id, matches[], total_evaluated, funnel }，报告服务端落库可回读。
 *
 * 游客 401 → 引导登录；403 consent_required → 引导授权后重试一次；
 * 400 no_jobs / 空结果 → 空态提示放宽条件。
 */

import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import type { INetworkAdapter, IAuthAdapter } from '../platform-adapter/interfaces';
import type { ApiResponse } from '../platform-adapter/platform-types';
import { ResumeApi } from '../shared-core/api/resumeApi';
import type { ResumeListItem, ResumeListResponse } from '../shared-core/types/resume';
import { JobFairConsent } from '../common/JobFairConsent';
import { JOBS } from '../shared-core/api/endpoints';
import { Res } from '../common/Res';

// ──── 数据类型（与 fair_match.v1.json 契约对齐）────

/** 差距分析单项 */
interface FairGapRaw {
  skill?: string;
  gap?: string;
  suggestion?: string;
}

/** 单岗打分结构 */
interface FairScoreRaw {
  overall?: number;
  summary?: string;
  fit_bullets?: string[];
  gap_analysis?: FairGapRaw[];
  improvement_plan?: string;
}

/** 单条撮合结果（契约 FairMatchItem） */
interface FairMatchItemRaw {
  rank?: number;
  job_id?: string;
  title?: string;
  company?: string;
  location?: string;
  salary_range?: string;
  scores?: FairScoreRaw;
  fit_bullets?: string[];
  gap_analysis?: FairGapRaw[];
  improvement_plan?: string;
}

/** 漏斗计数（单调不增） */
interface FairFunnelRaw {
  hard_filtered?: number;
  pre_ranked?: number;
  llm_scored?: number;
}

/** POST /v1/jobs/match 撮合模式响应 */
interface FairMatchResponse {
  report_id?: string;
  matches?: FairMatchItemRaw[];
  total_evaluated?: number;
  funnel?: FairFunnelRaw;
}

/** 渲染用归一化卡片 */
interface FairMatchCard {
  key: string;
  rank: number;
  title: string;
  company: string;
  location: string;
  salary: string;
  scorePct: number;
  reasons: string[];
  gaps: string[];
  plan: string[];
}

interface SeekingChoice {
  key: string;
  name: string;
}

const FAIR_TOP_N: number = 20;

@Entry
@Component
struct FairMatchPage {
  @State pageLoading: boolean = true;
  @State isLoggedIn: boolean = false;
  @State resumes: ResumeListItem[] = [];
  @State selectedResumeId: string = '';
  @State cityText: string = '';
  @State attendanceSel: string = '';
  @State isMatching: boolean = false;
  @State seekingWindow: string = '';
  @State seekingChoices: SeekingChoice[] = [{ key: 'personal', name: '个人求职期' }];
  @State cards: FairMatchCard[] = [];
  @State resultShown: boolean = false;
  @State resultEmptyMsg: string = '';
  @State funnelSummaryText: string = '';
  @State funnelDetailText: string = '';
  @State reportIdText: string = '';
  @State expandedCardKey: string = '';

  private networkAdapter: INetworkAdapter | null = null;
  private authAdapter: IAuthAdapter | null = null;
  private resumeApi: ResumeApi | null = null;

  private async loadSeekingWindows(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const resp: ApiResponse<Record<string, Object>> =
        await this.networkAdapter.get<Record<string, Object>>('/v1/jobs/seeking/windows');
      if (!resp.success || resp.data === undefined) {
        return;
      }
      const raw: Object | undefined = resp.data['windows'];
      if (!(raw instanceof Array)) {
        return;
      }
      const choices: SeekingChoice[] = [];
      for (let i = 0; i < raw.length; i++) {
        const item = raw[i] as Record<string, Object>;
        const name = `${item['name'] ?? ''}`;
        const eventId = `${item['event_id'] ?? ''}`;
        if (name.length === 0 || name === 'undefined' || name === 'null') {
          continue;
        }
        choices.push({ key: eventId.length > 0 && eventId !== 'undefined' && eventId !== 'null' ? eventId : 'personal', name });
      }
      if (choices.length > 0) {
        this.seekingChoices = choices;
      }
    } catch (_) {
    }
  }

  private async openSeeking(): Promise<void> {
    if (this.networkAdapter === null || this.seekingWindow.length === 0) {
      return;
    }
    const body: Record<string, Object> = {};
    if (this.seekingWindow !== 'personal') {
      body['event_id'] = this.seekingWindow;
    }
    try {
      await this.networkAdapter.post<Object>('/v1/jobs/seeking/start', body);
    } catch (_) {
    }
  }

  private async closeSeeking(): Promise<void> {
    if (this.networkAdapter === null) {
      return;
    }
    try {
      const body: Record<string, Object> = {};
      await this.networkAdapter.post<Object>('/v1/jobs/seeking/stop', body);
    } catch (_) {
    }
  }

  aboutToDisappear(): void {
    this.closeSeeking();
  }

  aboutToAppear(): void {
    const adapters = PlatformAdapterFactory.getAdapters();
    this.networkAdapter = adapters.network;
    this.authAdapter = adapters.auth;
    this.resumeApi = new ResumeApi(adapters.network);
    this.init();
  }

  async init(): Promise<void> {
    this.pageLoading = true;
    if (this.authAdapter) {
      try {
        this.isLoggedIn = await this.authAdapter.isLoggedIn();
      } catch (_) {
        this.isLoggedIn = false;
      }
    }
    if (this.isLoggedIn) {
      await this.loadResumes();
      await this.loadSeekingWindows();
    }
    this.pageLoading = false;
  }

  async loadResumes(): Promise<void> {
    if (!this.resumeApi) {
      return;
    }
    try {
      const resp: ApiResponse<ResumeListResponse> = await this.resumeApi.list();
      if (resp.success && resp.data) {
        this.resumes = resp.data.resumes || [];
        if (this.resumes.length > 0 && this.selectedResumeId.length === 0) {
          this.selectedResumeId = this.resumes[0].id;
        }
      }
    } catch (_) {
      // 简历列表加载失败不阻断筛选输入
    }
  }

  goBack(): void {
    this.getUIContext().getRouter().back();
  }

  goLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/LoginPage' });
  }

  goUploadResume(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/ResumePage' });
  }

  selectAttendance(attendance: string): void {
    this.attendanceSel = attendance;
  }

  /** 发起撮合（consent_required 引导授权后重试一次） */
  async startFairMatch(): Promise<void> {
    if (this.isMatching) {
      return;
    }
    if (this.selectedResumeId.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.fair_need_resume')), duration: 2000 });
      return;
    }
    if (this.seekingWindow.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请先选择个人求职期或一场招聘会', duration: 2000 });
      return;
    }
    if (this.networkAdapter === null) {
      return;
    }
    this.isMatching = true;
    this.resultEmptyMsg = '';
    const adapter: INetworkAdapter | null = this.networkAdapter;
    if (adapter === null) {
      this.isMatching = false;
      return;
    }
    try {
      let resp: ApiResponse<FairMatchResponse> = await this.postFairRequest(adapter);
      if (!resp.success && resp.error && resp.error.code === 'consent_required') {
        const granted: boolean = await JobFairConsent.ensureJobseekerConsent(adapter);
        if (granted) {
          resp = await this.postFairRequest(adapter);
        }
      }
      this.applyFairResponse(resp);
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({ message: Res.get($r('app.string.fair_failed')), duration: 2500 });
    } finally {
      this.isMatching = false;
    }
  }

  private async postFairRequest(adapter: INetworkAdapter): Promise<ApiResponse<FairMatchResponse>> {
    const body: Record<string, Object> = {
      'resume_id': this.selectedResumeId,
      'top_n': FAIR_TOP_N
    };
    const city: string = this.cityText.trim();
    if (city.length > 0) {
      body['city'] = city;
    }
    if (this.attendanceSel.length > 0) {
      body['attendance'] = this.attendanceSel;
    }
    await this.openSeeking();
    return adapter.post<FairMatchResponse>(JOBS.MATCH, body);
  }

  /** 归一化响应：结果卡片 / 漏斗文案 / 空态提示 */
  private applyFairResponse(resp: ApiResponse<FairMatchResponse>): void {
    if (!resp.success || !resp.data) {
      const code: string = resp.error?.code ?? '';
      const message: string = resp.error?.message ?? '';
      if (code === 'no_jobs') {
        this.cards = [];
        this.resultShown = true;
        this.resultEmptyMsg = Res.get($r('app.string.fair_result_empty'));
        this.funnelSummaryText = '';
        this.funnelDetailText = '';
        this.reportIdText = '';
        return;
      }
      this.resultShown = false;
      this.getUIContext().getPromptAction().showToast({
        message: message.length > 0 ? message : Res.get($r('app.string.fair_failed')),
        duration: 2500
      });
      return;
    }
    const data: FairMatchResponse = resp.data;
    const rawItems: FairMatchItemRaw[] = data.matches ?? [];
    this.cards = this.buildCards(rawItems);
    this.resultShown = true;
    this.expandedCardKey = this.cards.length > 0 ? this.cards[0].key : '';
    this.reportIdText = data.report_id ?? '';
    const totalEvaluated: number = data.total_evaluated ?? this.cards.length;
    this.funnelSummaryText = Res.getf($r('app.string.fair_funnel_summary'),
      totalEvaluated.toString(), this.cards.length.toString());
    const funnel: FairFunnelRaw = data.funnel ?? {};
    this.funnelDetailText = Res.getf($r('app.string.fair_funnel_detail'),
      (funnel.hard_filtered ?? totalEvaluated).toString(),
      (funnel.pre_ranked ?? 0).toString(),
      (funnel.llm_scored ?? totalEvaluated).toString());
    this.resultEmptyMsg = this.cards.length === 0 ? Res.get($r('app.string.fair_result_empty')) : '';
  }

  private buildCards(rawItems: FairMatchItemRaw[]): FairMatchCard[] {
    const out: FairMatchCard[] = [];
    for (const raw of rawItems) {
      const scores: FairScoreRaw = raw.scores ?? {};
      const jobId: string = raw.job_id ?? '';
      const title: string = (raw.title ?? '').trim();
      if (jobId.length === 0 && title.length === 0) {
        continue;
      }
      const gaps: FairGapRaw[] = scores.gap_analysis ?? raw.gap_analysis ?? [];
      out.push({
        key: `${raw.rank ?? (out.length + 1)}_${jobId}`,
        rank: raw.rank ?? (out.length + 1),
        title: title.length > 0 ? title : jobId,
        company: raw.company ?? '',
        location: raw.location ?? '',
        salary: raw.salary_range ?? '',
        scorePct: Math.max(0, Math.min(100, Math.round(scores.overall ?? 0))),
        reasons: this.collectReasons(scores, raw),
        gaps: this.formatGapLines(gaps),
        plan: this.formatPlanLines(scores.improvement_plan ?? raw.improvement_plan ?? '')
      });
    }
    return out;
  }

  private collectReasons(scores: FairScoreRaw, raw: FairMatchItemRaw): string[] {
    const bullets: string[] =
      (scores.fit_bullets && scores.fit_bullets.length > 0) ? scores.fit_bullets : (raw.fit_bullets ?? []);
    if (bullets.length > 0) {
      return bullets;
    }
    const summary: string = (scores.summary ?? '').trim();
    return summary.length > 0 ? [summary] : [];
  }

  private formatGapLines(gaps: FairGapRaw[]): string[] {
    const lines: string[] = [];
    for (const gap of gaps) {
      const skill: string = (gap.skill ?? '').trim();
      if (skill.length === 0) {
        continue;
      }
      const gapText: string = (gap.gap ?? '').trim();
      const tip: string = (gap.suggestion ?? '').trim();
      let line: string = skill;
      if (gapText.length > 0) {
        line += '：' + gapText;
      }
      if (tip.length > 0) {
        line += '（建议：' + tip + '）';
      }
      lines.push(line);
    }
    return lines;
  }

  private formatPlanLines(plan: string): string[] {
    const lines: string[] = [];
    const rawLines: string[] = plan.split('\n');
    for (const rawLine of rawLines) {
      let line: string = rawLine.trim();
      if (line.length === 0) {
        continue;
      }
      line = line.replace(/^#+\s*/, '')
        .replace(/^[-*]\s*/, '')
        .replace(/^\d+[.、)]\s*/, '')
        .replace(/\*\*/g, '')
        .trim();
      if (line.length > 0) {
        lines.push(line);
      }
    }
    return lines;
  }

  toggleCardExpand(cardKey: string): void {
    this.expandedCardKey = this.expandedCardKey === cardKey ? '' : cardKey;
  }

  // ── 构建 ──

  build() {
    Column() {
      this.buildHeader()

      if (this.pageLoading) {
        this.buildLoading()
      } else if (!this.isLoggedIn) {
        this.buildLoginPrompt()
      } else {
        Scroll() {
          Column() {
            this.buildIntroSection()
            this.buildResumeSection()
            this.buildFilterSection()
            this.buildActionSection()
            if (this.resultShown) {
              this.buildResultSection()
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 16, right: 16, top: 12, bottom: 24 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F4F6')
  }

  @Builder
  buildHeader() {
    Row() {
      Text($r('app.string.resume_back'))
        .fontSize(15)
        .fontColor($r('app.color.harmony_blue'))
        .onClick(() => {
          this.goBack();
        })

      Blank()

      Text($r('app.string.fair_match_title'))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2937')

      Blank()

      Row().width(40) // 占位保持标题居中
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor('#FFFFFF')
  }

  @Builder
  buildLoading() {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.harmony_blue'))
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildLoginPrompt() {
    Column() {
      Text('🤝').fontSize(56)
      Text($r('app.string.resume_login_required')).fontSize(16).fontColor('#374151').margin({ top: 10 })
      Text($r('app.string.resume_login_hint')).fontSize(13).fontColor('#9CA3AF').margin({ top: 4 })

      Button($r('app.string.resume_go_login'))
        .fontSize(15)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(12)
        .height(44)
        .width(160)
        .margin({ top: 20 })
        .onClick(() => {
          this.goLogin();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildIntroSection() {
    Column() {
      Text($r('app.string.fair_match_subtitle'))
        .fontSize(13)
        .fontColor('#6B7280')
        .lineHeight(20)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(14)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
  }

  @Builder
  buildResumeSection() {
    Column() {
      Text($r('app.string.jd_match_step_resume'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')
        .margin({ top: 16 })

      if (this.resumes.length === 0) {
        Column() {
          Text($r('app.string.jd_match_no_resumes'))
            .fontSize(14)
            .fontColor('#374151')
          Text($r('app.string.jd_match_no_resumes_hint'))
            .fontSize(12)
            .fontColor('#9CA3AF')
            .margin({ top: 4 })

          Button($r('app.string.jd_match_go_upload'))
            .fontSize(14)
            .backgroundColor($r('app.color.harmony_blue'))
            .fontColor('#FFFFFF')
            .borderRadius(10)
            .height(36)
            .padding({ left: 20, right: 20 })
            .margin({ top: 12 })
            .onClick(() => {
              this.goUploadResume();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 8 })
      } else {
        ForEach(this.resumes, (item: ResumeListItem) => {
          Row() {
            Column() {
              Text(item.title || item.filename || Res.get($r('app.string.resume_unnamed')))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1F2937')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text(item.uploaded_at.slice(0, 10))
                .fontSize(12)
                .fontColor('#9CA3AF')
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(this.selectedResumeId === item.id ? '✓' : '')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .textAlign(TextAlign.Center)
              .width(24)
              .height(24)
              .borderRadius(12)
              .backgroundColor(this.selectedResumeId === item.id ? '#2563EB' : '#E5E7EB')
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .border({
            width: 1.5,
            color: this.selectedResumeId === item.id ? '#2563EB' : '#FFFFFF'
          })
          .margin({ top: 8 })
          .onClick(() => {
            this.selectedResumeId = item.id;
          })
        }, (item: ResumeListItem): string => item.id)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildFilterSection() {
    Column() {
      Text($r('app.string.fair_step_filter'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')
        .margin({ top: 16 })

      TextInput({ text: this.cityText, placeholder: $r('app.string.fair_city_hint') })
        .fontSize(14)
        .fontColor('#1F2937')
        .placeholderColor('#9CA3AF')
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .height(42)
        .margin({ top: 8 })
        .onChange((value: string) => {
          this.cityText = value;
        })

      Row({ space: 8 }) {
        this.buildAttendanceChip('', $r('app.string.fair_attendance_any'))
        this.buildAttendanceChip('online_offline', $r('app.string.fair_attendance_offline'))
        this.buildAttendanceChip('online_only', $r('app.string.fair_attendance_online'))
      }
      .margin({ top: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildAttendanceChip(attendance: string, label: Resource) {
    Text(label)
      .fontSize(13)
      .fontColor(this.attendanceSel === attendance ? '#FFFFFF' : '#374151')
      .backgroundColor(this.attendanceSel === attendance ? '#2563EB' : '#FFFFFF')
      .borderRadius(16)
      .height(34)
      .padding({ left: 16, right: 16 })
      .border({
        width: 1,
        color: this.attendanceSel === attendance ? '#2563EB' : '#E5E7EB'
      })
      .onClick(() => {
        this.selectAttendance(attendance);
      })
  }

  @Builder
  buildActionSection() {
    Column() {
      Row({ space: 8 }) {
        ForEach(this.seekingChoices, (item: SeekingChoice) => {
          Text(this.seekingWindow === item.key ? `${item.name} · 已选` : item.name)
            .fontSize(13)
            .fontColor(this.seekingWindow === item.key ? '#FFFFFF' : '#374151')
            .backgroundColor(this.seekingWindow === item.key ? '#2563EB' : '#FFFFFF')
            .borderRadius(16)
            .height(34)
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              this.seekingWindow = item.key;
            })
        }, (item: SeekingChoice) => item.key)
      }
      .margin({ top: 12 })

      Button(this.isMatching ? $r('app.string.fair_matching') : $r('app.string.fair_btn_start'))
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .backgroundColor($r('app.color.harmony_blue'))
        .fontColor('#FFFFFF')
        .borderRadius(22)
        .height(44)
        .width('100%')
        .margin({ top: 20 })
        .enabled(!this.isMatching && this.selectedResumeId.length > 0)
        .onClick(() => {
          this.startFairMatch();
        })

      if (this.isMatching) {
        Row() {
          LoadingProgress()
            .width(18)
            .height(18)
            .color('#9CA3AF')
          Text($r('app.string.fair_matching'))
            .fontSize(12)
            .fontColor('#9CA3AF')
            .margin({ left: 6 })
        }
        .margin({ top: 8 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildResultSection() {
    Column() {
      Text($r('app.string.fair_result_title'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#374151')
        .margin({ top: 20 })

      if (this.resultEmptyMsg.length > 0) {
        Column() {
          Text('🔍').fontSize(36)
          Text(this.resultEmptyMsg)
            .fontSize(13)
            .fontColor('#6B7280')
            .textAlign(TextAlign.Center)
            .margin({ top: 8 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding(20)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 8 })
      } else {
        Column() {
          if (this.funnelSummaryText.length > 0) {
            Text(this.funnelSummaryText)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor('#1F2937')
          }
          if (this.funnelDetailText.length > 0) {
            Text(this.funnelDetailText)
              .fontSize(12)
              .fontColor('#9CA3AF')
              .margin({ top: 4 })
          }
          if (this.reportIdText.length > 0) {
            Text(Res.get($r('app.string.fair_report_saved')))
              .fontSize(12)
              .fontColor('#059669')
              .margin({ top: 4 })
          }
          Text($r('app.string.fair_expand_hint'))
            .fontSize(11)
            .fontColor('#9CA3AF')
            .margin({ top: 4 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(14)
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ top: 8 })

        ForEach(this.cards, (card: FairMatchCard) => {
          this.buildMatchCard(card)
        }, (card: FairMatchCard): string => card.key)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildMatchCard(card: FairMatchCard) {
    Column() {
      Row() {
        Text('#' + card.rank)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .textAlign(TextAlign.Center)
          .width(32)
          .height(32)
          .borderRadius(16)
          .backgroundColor(card.rank <= 3 ? '#F59E0B' : '#94A3B8')

        Column() {
          Text(card.title)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Row() {
            if (card.company.length > 0) {
              Text(card.company)
                .fontSize(12)
                .fontColor('#6B7280')
                .maxLines(1)
            }
            if (card.location.length > 0) {
              Text(' · ' + card.location)
                .fontSize(12)
                .fontColor('#6B7280')
                .maxLines(1)
            }
          }
          .margin({ top: 2 })

          if (card.salary.length > 0) {
            Text(card.salary)
              .fontSize(12)
              .fontColor('#059669')
              .margin({ top: 2 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 10 })

        Column() {
          Text(card.scorePct + '%')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.harmony_blue'))
          Text($r('app.string.jd_match_score_unit'))
            .fontSize(10)
            .fontColor('#9CA3AF')
        }
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.expandedCardKey === card.key) {
        Divider()
          .color('#F3F4F6')
          .margin({ top: 10, bottom: 8 })

        this.buildCardSection($r('app.string.jd_match_reasons'), card.reasons, '#059669')
        this.buildCardSection($r('app.string.jd_match_gaps'), card.gaps, '#D97706')
        this.buildCardSection($r('app.string.jd_match_suggestions'), card.plan, '#2563EB')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(14)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .margin({ top: 8 })
    .onClick(() => {
      this.toggleCardExpand(card.key);
    })
  }

  @Builder
  buildCardSection(title: Resource, lines: string[], tone: string) {
    if (lines.length > 0) {
      Column() {
        Text(title)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(tone)

        ForEach(lines, (line: string, idx: number) => {
          Text(`· ${line}`)
            .fontSize(12)
            .fontColor('#374151')
            .lineHeight(18)
            .margin({ top: 3 })
        }, (line: string, idx: number): string => `${idx}_${line}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .margin({ top: 6 })
    }
  }
}
